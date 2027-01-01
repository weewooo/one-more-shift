extends RefCounted
## What the hits of the Rivet Arc and the Furnace 8 do beyond their bullets, in every mode. Damageable stays the only owner of damage and
## kills. The host (or the solo player) decides: after_hit() is called for his own shots and for the ones a guest claims. Everybody sees
## it through show(), which hangs on the damage event of the body, so the other PC needs no message of its own.
const Bolt := preload("res://game/fx/spark_bolt.gd")
const PATCH := "res://game/fx/flame_patch.gd"
const AILMENT := "res://game/enemies/kiln_ailment.gd"
const ARC := &"chain_spark"
const FIRE := &"hot_pellets"
const WET: Array[String] = ["live_puddle", "transformer"]
const FUEL: Array[String] = ["gas_tank", "car_alarm"]
static var tune := preload("res://game/data/kiln_tuning.gd").new()

static func secondary(gun: WeaponDef, effect: StringName, tier: int, point: Vector3, dir: Vector3, by: Variant = null) -> Dictionary:
	# Do not replay a headshot, point-blank bonus, last round, airborne target
	# or pellet count from the original shot on another target or a later tick.
	var info := {"weapon": gun, "player_shot": true, "source": String(effect),
		"kiln_secondary": true, "kiln_effect": effect, "kiln_tier": clampi(tier, 0, 2),
		"point": point, "dir": dir, "normal": -dir, "impulse": 0.0, "tags": [String(effect)]}
	if is_instance_valid(by):
		info["attacker"] = by
	return info

## One call per bullet, or per target of a pellet volley. A guest only sees it at once here, the host does the rest.
static func after_hit(target: Node, info: Dictionary) -> void:
	if not is_instance_valid(target) or not target is Rifleman or not target.is_inside_tree() or target.is_queued_for_deletion():
		return
	if not info.get("player_shot", false) or not info.has("health_before"):
		return
	var lights: bool = info.get("kiln_lights", false)      # the flames on the floor caught him
	if info.get("kiln_secondary", false) and not lights:
		return
	var actor := target as Rifleman
	var gun := info.get("weapon") as WeaponDef
	var effect := StringName(info.get("kiln_effect", &""))
	if gun == null or effect == &"":
		return
	if actor.puppet != null:
		show(actor, info)
		return
	var tier := clampi(int(info.get("kiln_tier", 0)), 0, 2)
	var by: Variant = info.get("attacker")
	if effect == ARC:
		var from: Vector3 = info.get("point", actor.aim_point())
		_conduct(actor, info)
		var out: Array[Rifleman] = [actor]
		for i in tune.arc_jumps:
			# A lethal primary impact is still conductive. Never select its corpse.
			var victim := _nearest(out, from, tune.arc_range[tier])
			if victim == null:
				break
			out.append(victim)
			var end := victim.aim_point()
			var arc := secondary(gun, effect, tier, end, from.direction_to(end), by)
			arc["arc"] = from - end
			from = end
			victim.damageable.take_damage(tune.arc_damage[tier], arc)
	elif effect == FIRE:
		of(actor).ignite(gun, tier, by, 1 if lights else 0)

## Called by the body for every damage it takes, on both PCs.
static func show(actor: Rifleman, info: Dictionary) -> void:
	var effect := StringName(info.get("kiln_effect", &""))
	if effect == ARC:
		if info.get("arc") is Vector3:
			var end: Vector3 = info.get("point", actor.aim_point())
			Bolt.strike(actor.get_parent() as Node3D, end + info["arc"], end, 0.10, 0.36)
			Sfx.play_at(actor, end, &"kiln_arc_jump", &"kiln_arc_impact", 0.08)
		of(actor).shock()
	elif effect == FIRE:
		var ticks: bool = info.get("kiln_secondary", false) and not info.get("kiln_lights", false)
		of(actor).blaze(tune.burn_interval * 1.6 if ticks else tune.burn_seconds())

## The state of this body, made with the first hit.
static func of(actor: Rifleman) -> Node3D:
	var n := actor.get_node_or_null(^"KilnAilment") as Node3D
	if n == null:
		n = (load(AILMENT) as GDScript).new()
		n.name = "KilnAilment"
		actor.add_child(n)
	return n

## Muzzle side of a shot: the bolt to where it went, the breath of the furnace. `ends` = where bullet or pellets stopped, `misses` = the
## ones on world geometry as [point, normal].
static func fired(holder: Node3D, gun: WeaponDef, ends: PackedVector3Array, misses: Array) -> void:
	if gun.id != &"kiln_arc" and gun.id != &"kiln_scatter":
		return
	var world := holder.get_tree().current_scene as Node3D
	if world == null:
		return
	if gun.id == &"kiln_scatter":
		_scorch(holder, world, gun, misses)
	var fx := holder.get_node_or_null(^"/root/FxDirector")
	var cam := holder.get_viewport().get_camera_3d()
	if fx == null or not fx.visuals or fx.muzzle == null or cam == null:
		return
	var muzzle: Vector3 = fx.muzzle.muzzle_position(cam)
	if gun.id == &"kiln_arc":
		if not ends.is_empty():
			Bolt.strike(world, muzzle, ends[0], 0.045, 0.16)
	elif not bool(FxQuality.read_setting(&"flash_reduction")):
		FlamePuff.burst(world, muzzle - cam.global_basis.z * 0.5, -cam.global_basis.z, 0.7, 11.0)

## Pellets on floor and walls. All that fell close together burn as one fire, only on something flat: on a wall they just flare up.
static func _scorch(holder: Node3D, world: Node3D, gun: WeaponDef, misses: Array) -> void:
	var fires: Array[Vector3] = []
	var walls := 0
	for m: Array in misses:
		var p: Vector3 = m[0]
		if (m[1] as Vector3).y > 0.7:
			if not fires.any(func(o: Vector3) -> bool: return o.distance_to(p) < 0.9) and fires.size() < 2:
				fires.append(p)
				load(PATCH).light(world, p, gun, holder.get("player"))
		elif walls < 3:
			walls += 1
			FlamePuff.burst(world, p + m[1] * 0.08, ((m[1] as Vector3) + Vector3.UP).normalized(), 0.55, 1.6)

static func _nearest(taken: Array[Rifleman], origin: Vector3, radius: float) -> Rifleman:
	var candidates: Array[Rifleman] = []
	var distances := {}
	for node in taken[0].get_tree().get_nodes_in_group(&"enemy"):
		var other := node as Rifleman
		if not other or other in taken or other.is_queued_for_deletion() or other.is_dead():
			continue
		if other.is_rising() and other.hunt.depth > 1.2:
			continue
		var d := origin.distance_squared_to(other.aim_point())
		if d > radius * radius:
			continue
		candidates.append(other)
		distances[other] = d
	candidates.sort_custom(func(a: Rifleman, b: Rifleman) -> bool: return distances[a] < distances[b])
	var space := taken[0].get_world_3d().direct_space_state
	for i in mini(candidates.size(), tune.max_los_queries):
		var other := candidates[i]
		var query := PhysicsRayQueryParameters3D.create(origin, other.aim_point(), 1)
		query.hit_from_inside = true
		if space.intersect_ray(query).is_empty():
			return other
	return null

## Current in a body that stands in water or at a transformer sets that off, with its own rules and its own deaths.
static func _conduct(actor: Rifleman, info: Dictionary) -> void:
	for trap in actor.get_tree().get_nodes_in_group(&"hazard"):
		if trap is TrapHazard and trap.hazard_type in WET:
			var near: bool = trap.global_position.distance_to(actor.global_position) < tune.conduct
			if trap is LivePuddleHazard:
				near = LivePuddleHazard.in_water(trap.to_local(actor.global_position)) and absf(trap.to_local(actor.global_position).y) < 0.5
			if near:
				_trip(trap, info)

## Fire next to a red barrel or a gas tank.
static func kindle(at: Vector3, tree: SceneTree, info: Dictionary) -> void:
	for barrel in tree.get_nodes_in_group(&"explosive"):
		if barrel is ExplosiveBarrel and barrel.damageable.alive and barrel.global_position.distance_to(at) < tune.fuse:
			barrel.apply_hit(barrel.damageable.max_health * 2.0, info.duplicate())
	for trap in tree.get_nodes_in_group(&"hazard"):
		if trap is TrapHazard and trap.hazard_type in FUEL and trap.global_position.distance_to(at) < tune.fuse + 0.6:
			_trip(trap, info)

static func _trip(trap: Node, info: Dictionary) -> void:
	for part in trap.get_children():
		if part is HazardTrigger and part.armed:
			part.apply_hit(1.0, {"source": info.source if info.has("source") else "player", "player_shot": true, "tags": [], "point": part.global_position,
				"dir": info.get("dir", Vector3.UP), "normal": Vector3.UP})
			return
