class_name LashableProp
extends RigidBody3D
## Physical prop that can be lashed, kicked and slid into (Launchable contract on a RigidBody3D). Own LocalTime clock.
## Launched props carry the launch tags; a launched prop that hits an enemy / dummy hurts it by weight class
## (PropCatalog: LIGHT staggers, MEDIUM knocks down, HEAVY kills) with tag `prop_impact` + `prop_<weight>`.
## `prop_kind` (PropCatalog) picks a real model + convex collision + mass + surface sound; breakable kinds (wooden crates,
## cardboard) splinter into pooled debris (PropDebris) on a hard hit, on an enemy, or from bullets, and come back after
## `respawn_time`. Without a kind (subclasses: grenade, cabinet door) the legacy `size` box body is used.
## A plain `LashableProp.new()` defaults to the long wooden crate.

const DEFAULT_KIND := &"crate_wood_long"
const HIT_SPEED := 5.0        ## m/s (own clock) a launched prop needs to hurt what it hits
const BREAK_SPEED := 9.0      ## m/s hard impact that splinters a launched breakable prop
const SELF_PATH := "res://game/combat/lashable_prop.gd"

@export var prop_kind: StringName = &""
@export var respawn_time := 12.0   ## s until a broken prop is back at its spawn (<= 0: never)

var local_time: LocalTime
var tuning: CombatTuning
var tags: Array = []
var target_radius := 0.5
var size := Vector3(0.8, 0.8, 0.8)
var color := Color(0.55, 0.42, 0.28)
var weight: int = PropCatalog.Weight.MEDIUM
var surface: StringName = &"wood"
var breakable := false
var health := 0.0
var broken := false
var hits := 0                 ## enemies / dummies hurt by this prop (tests, HUD)
var _launched := false
var _calm := 0.0
var _prev_vel := Vector3.ZERO
var _pending: Array = []
var _home: Transform3D
var _hit_ids := {}
var _sfx_cd := 0.0
var _half := Vector3(0.4, 0.4, 0.4)   ## half extents of the visual (debris volume)
var _max_health := 0.0

const NET_CALLS: Array[StringName] = [&"net_hit", &"net_launch", &"net_break", &"net_blast"]

func _ready() -> void:
	_home = transform  # Respawn relative to the owning room, even after an origin shift.
	NetProp.bind(self, [&"broken"], _show_state, true)
	tuning = load("res://game/data/default_combat.tres")
	add_to_group(Launch.PROP_GROUP)
	local_time = LocalTime.new()
	local_time.name = "LocalTime"
	add_child(local_time)
	collision_layer = 1
	collision_mask = 1 | 8 | 16
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = false                  # only after it has come to rest, see _physics_process
	sleeping_state_changed.connect(func() -> void: set_physics_process(not sleeping))
	continuous_cd = true
	if prop_kind == &"" and get_script() != null and (get_script() as Script).resource_path == SELF_PATH:
		prop_kind = DEFAULT_KIND
	if PropCatalog.has(prop_kind):
		_build_model(PropCatalog.get_def(prop_kind))
	else:
		_build_body()

## Guest who came later.
func _show_state() -> void:
	if broken != visible:
		return
	if broken:
		broken = false
		shatter()
	else:
		visible = true
		collision_layer = 1
		add_to_group(Launch.PROP_GROUP)

func net_hit(amount: float, packed: Dictionary, who: Node) -> void:
	apply_hit(amount, NetProp.unpack(packed, who))

func net_launch(vel: Vector3, info: Dictionary, _who: Node) -> void:
	if vel.is_finite():
		Launch.launch(self, vel.limit_length(60.0), {"tags": info.get("tags", []), "source": info.get("source", "")})

func net_break(vel: Vector3) -> void:
	shatter(vel)

func net_blast() -> void:
	pass

## Real model from PropCatalog: the glb's convex collision is re-parented into this body, visual centred on the origin.
func _build_model(def: Dictionary) -> void:
	mass = def["mass"]
	weight = def["weight"]
	surface = def["surface"]
	breakable = def["breakable"]
	_max_health = def["health"]
	health = _max_health
	add_to_group(&"surface_" + String(surface))
	var ps := load(def["model"]) as PackedScene
	if ps == null:
		push_warning("prop model missing: %s" % def["model"])
		_build_body()
		return
	var model := ps.instantiate() as Node3D
	model.name = "Model"
	PropMats.style_environment(model)
	var aabb := AABB()
	var first := true
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var bb := mi.transform * mi.mesh.get_aabb()
		aabb = bb if first else aabb.merge(bb)
		first = false
	var center := aabb.get_center()
	for sb in model.find_children("*", "StaticBody3D", true, false):
		for cs in sb.get_children():
			if cs is CollisionShape3D:
				var own := CollisionShape3D.new()
				own.shape = (cs as CollisionShape3D).shape
				own.transform = Transform3D(Basis.IDENTITY, -center) * (sb as Node3D).transform * (cs as Node3D).transform
				add_child(own)
		sb.get_parent().remove_child(sb)
		sb.free()
	if get_children().filter(func(c: Node) -> bool: return c is CollisionShape3D).is_empty():
		var cs := CollisionShape3D.new()
		match def.get("shape", &"box"):
			&"cylinder":
				var tube := CylinderShape3D.new()
				tube.radius = minf(aabb.size.x, aabb.size.z) * 0.5
				tube.height = aabb.size.y
				cs.shape = tube
			&"sphere":
				var ball := SphereShape3D.new()
				ball.radius = aabb.size.y * 0.5
				cs.shape = ball
			_:
				var box := BoxShape3D.new()
				box.size = aabb.size
				cs.shape = box
		add_child(cs)
	model.position = -center
	add_child(model)
	size = aabb.size
	_half = aabb.size * 0.5
	target_radius = clampf(aabb.size.length() * 0.4, 0.3, 0.9)

## Legacy body for subclasses without a model (grenade, cabinet door override this).
func _build_body() -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mi.material_override = mat
	add_child(mi)
	target_radius = size.length() * 0.35
	_half = size * 0.5

func effective_gravity() -> float:
	return Launch.gravity() * tuning.ragdoll_gravity

var _rested := false   ## normal clock, not launched, no contact left: the body may sleep, and asleep it costs nothing

func is_launched() -> bool:
	return _launched

func is_suspended() -> bool:
	return local_time.has_effect(&"suspend")

func aim_point() -> Vector3:
	return global_position

func launch(vel: Vector3, info: Dictionary = {}) -> void:
	if broken:
		return
	if NetShare.guest() and has_meta(&"net_hash"):
		NetShare.ask(self, &"net_launch", [vel, {"tags": info.get("tags", []), "source": str(info.get("source", ""))}])
		return                         # the host moves it, this copy follows
	tags = Launch.merge_tags(tags, info.get("tags", []))
	_wake()
	_launched = true
	_calm = 0.0
	_hit_ids.clear()
	local_time.clear(&"suspend")
	local_time.scale = local_time.target_scale()
	set_meta(&"lt_prev", local_time.scale)
	linear_velocity = vel * local_time.scale
	angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 4.0 * local_time.scale

## In flight, in slow motion or held, a prop must not fall asleep in the air.
func _wake() -> void:
	can_sleep = false
	sleeping = false
	set_physics_process(true)

## On the hook: it never comes to rest in the air.
func keep_flying() -> void:
	_launched = true
	_calm = 0.0
	_wake()

## The same enemy may be hit again.
func hit_again(victim: Node) -> void:
	_hit_ids.erase(victim.get_instance_id())

## Driven against something solid by the hook. The contact itself no longer shows the full speed.
func slam(speed: float, dir: Vector3) -> void:
	_contact_fx(self, -dir, speed, global_position + dir * _half.length() * 0.6)
	hard_impact(speed)
	if breakable and not broken and speed >= BREAK_SPEED:
		shatter(dir * speed * 0.3)

func suspend(duration: float) -> void:
	_wake()
	local_time.push(&"suspend", tuning.lash_hold_scale, duration)
	linear_velocity += Launch.hold_impulse(linear_velocity, local_time.scale, tuning)   # keeps the yank direction (momentum)

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var s := maxf(local_time.scale, 0.05) if local_time != null else 1.0
	for i in state.get_contact_count():
		var n := state.get_contact_local_normal(i)
		_pending.append([state.get_contact_collider_object(i), n, absf(_prev_vel.dot(n)) / s, _prev_vel, state.get_contact_collider_position(i)])
	_prev_vel = state.linear_velocity

func _physics_process(dt: float) -> void:
	_sfx_cd = maxf(0.0, _sfx_cd - dt)
	var susp := local_time.has_effect(&"suspend")
	local_time.sync_body(self, tuning.ragdoll_gravity * (0.12 if susp else 1.0), 0.0, 1.0 if susp else 0.0)
	for c in _pending:
		_contact_fx(c[0], c[1], c[2], c[4])
		_on_contact(c[0], c[1], c[2], c[3])
		if broken:
			break
	_pending.clear()
	if _launched and not susp and linear_velocity.length() < 1.5:
		_calm += dt
		if _calm > 0.5:
			_launched = false
			tags = []
	elif linear_velocity.length() >= 1.5:
		_calm = 0.0
	var rested := _sfx_cd <= 0.0 and not susp and local_time.scale == 1.0 and not _launched and not broken
	if rested != _rested:
		_rested = rested
		can_sleep = rested

func _on_contact(col: Object, _n: Vector3, speed: float, vel: Vector3) -> void:
	if col == null or not is_instance_valid(col):
		return
	if _launched and speed > HIT_SPEED:
		var v := victim_of(col)
		if v != null:
			hit_victim(v, speed, vel)
		if col is Node and (col as Node).has_method("on_impact"):
			(col as Node).call("on_impact", speed, {"tags": tags, "dir": vel.normalized(), "point": global_position})
	# Light clutter (a dropped gun, a splinter, a scrap) gives way: only its share of the blow counts, or a crate swung low bursts on the first rifle on the floor.
	if col is RigidBody3D and not col is LashableProp:
		speed *= (col as RigidBody3D).mass / ((col as RigidBody3D).mass + mass)
	hard_impact(speed)
	if breakable and not broken and _launched and speed >= BREAK_SPEED:
		shatter(vel)

## The enemy / dummy a contact belongs to (body, ragdoll bone or hitbox), or null.
static func victim_of(col: Object) -> Node:
	var d := TargetDummy._dummy_of(col)
	if d != null:
		return d
	var n := col as Node
	for i in 6:
		if n == null:
			return null
		if n is Hitbox and (n as Hitbox).damageable != null:
			return (n as Hitbox).damageable.get_parent()
		if n.is_in_group(&"enemy") and n.get("damageable") is Damageable:
			return n
		n = n.get_parent()
	return null

## Extra tags for a hit by this prop (subclasses: fixture_drop, sheet_metal, ...).
func hit_tags() -> Array:
	return []

## Hurts `victim` once per flight. LIGHT staggers (damage only), MEDIUM/HEAVY knock it down first (ragdoll, then damage
## so the kill carries the launch); standing dummies are always knocked over (training targets).
func hit_victim(victim: Node, speed: float, vel: Vector3) -> void:
	var id := victim.get_instance_id()
	if _hit_ids.has(id):
		return
	var dm: Variant = victim.get("damageable")
	if not dm is Damageable or not (dm as Damageable).alive:
		return
	_hit_ids[id] = true
	hits += 1
	var t := Launch.merge_tags(tags, Launch.merge_tags(["prop_impact", PropCatalog.WEIGHT_TAG[weight]], hit_tags()))
	var k := clampf(speed / 10.0, 0.6, 1.6)
	var dmg: float = PropCatalog.DAMAGE[weight] * k * float(PropCatalog.get_def(prop_kind).get("harm", 1.0))
	var dir := vel.normalized() if vel.length() > 0.1 else -global_basis.z
	var point := Launch.point_of(victim as Node3D) if victim is Node3D else global_position
	var knock := weight >= PropCatalog.Weight.MEDIUM or (victim is TargetDummy and (victim as TargetDummy).mode == TargetDummy.Mode.STAND)
	if knock and not Launch.is_launched(victim):
		Launch.launch(victim, dir * speed * 0.7 + Vector3(0, 3.0, 0), {"tags": t, "source": "prop"})
	(dm as Damageable).take_damage(dmg, {"source": "prop", "dir": dir, "point": point, "impulse": 0.0, "tags": t})
	_knock_sound(point, 4.0)
	HazardKit.fx(get_tree(), "dust", point, -dir, 1.2)
	linear_velocity *= 0.55   # the body absorbs the blow
	if breakable and not broken:
		shatter(vel)          # crates burst on the target (shield breaker)

## Override: reaction to a hard hit against anything.
func hard_impact(_speed: float) -> void:
	pass

func on_impact(speed: float, info: Dictionary) -> void:
	if breakable and not broken and speed >= BREAK_SPEED:
		shatter(info.get("dir", Vector3.ZERO) * speed * 0.3)

## Bullets: breakables lose health (splinter at 0), everything gets a shove and surface fx.
func apply_hit(amount: float, info: Dictionary = {}) -> bool:
	if broken:
		return false
	var p: Vector3 = info.get("point", global_position)
	var n: Vector3 = info.get("normal", Vector3.UP)
	var dir: Vector3 = info.get("dir", -n)
	EnemyFx.surface(get_tree().current_scene, self, p, n)
	HazardKit.fx(get_tree(), "splinter" if surface == &"wood" else ("spark" if surface == &"metal" else "dust"), p, n, 0.6)
	if not freeze:
		apply_impulse(dir * clampf(amount * 0.08, 0.5, 6.0) * mass * 0.25, p - global_position)
	if breakable and _max_health > 0.0:
		health -= amount
		if health <= 0.0:
			shatter(dir * 3.0)
			return true
	_play(PropCatalog.SURFACE_SFX.get(surface, &"prop_wood_hit"), p, -6.0)
	return false

## Splinters the prop: debris burst, sound, dust; body disabled until respawn.
func shatter(vel := Vector3.ZERO) -> void:
	if broken:
		return
	if NetShare.online() and has_meta(&"net_hash"):
		NetShare.tell(self, &"net_break", [vel])
	broken = true
	var def := PropCatalog.get_def(prop_kind)
	var kind: StringName = def.get("debris", &"wood")
	var pool := PropDebris.get_pool(get_tree())
	if pool != null and kind != &"":
		var xf := Transform3D(global_basis.scaled(_half), global_position)
		pool.burst(kind, xf, vel, 10 if kind == &"wood" else 7)
	_play(&"prop_wood_break" if surface == &"wood" else &"prop_card_hit", global_position, 4.0)
	HazardKit.fx(get_tree(), "dust", global_position, Vector3.UP, 1.6)
	HazardKit.fx(get_tree(), "splinter", global_position, Vector3.UP, 1.0)
	HazardKit.noise(get_tree(), global_position, 14.0)
	remove_from_group(Launch.PROP_GROUP)
	visible = false
	set_deferred(&"freeze", true)
	set_deferred(&"collision_layer", 0)
	set_deferred(&"collision_mask", 0)
	_launched = false
	tags = []
	if respawn_time > 0.0 and not NetShare.guest():
		get_tree().create_timer(respawn_time, false, true).timeout.connect(_restore)

func _restore() -> void:
	if not is_inside_tree():
		return
	transform = _home
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	local_time.clear_all()
	local_time.scale = 1.0
	set_meta(&"lt_prev", 1.0)
	_pending.clear()
	_prev_vel = Vector3.ZERO
	health = _max_health
	broken = false
	add_to_group(Launch.PROP_GROUP)
	reset_physics_interpolation()
	collision_layer = 1
	collision_mask = 1 | 8 | 16
	freeze = false
	visible = true

## Impact sound + particles for hard contacts (rate limited).
func _contact_fx(col: Object, n: Vector3, speed: float, at: Vector3) -> void:
	if speed < 2.5 or _sfx_cd > 0.0 or prop_kind == &"" or col == null:
		return
	_sfx_cd = 0.12
	var db := clampf((speed - 2.5) * 1.2, 0.0, 10.0) - 8.0
	_knock_sound(at, db)
	if speed > 5.0:
		var kind := "spark" if surface == &"metal" else ("splinter" if surface == &"wood" else "dust")
		HazardKit.fx(get_tree(), kind, at, n, clampf(speed / 10.0, 0.4, 1.4))

func _knock_sound(at: Vector3, db: float) -> void:
	var own: StringName = PropCatalog.get_def(prop_kind).get("sound", &"")
	if own != &"" and Sfx.exists(own) and is_inside_tree():
		Sfx.play_at(self, at, own, &"", 0.08, db)
	else:
		_play(PropCatalog.SURFACE_SFX.get(surface, &"prop_wood_hit"), at, db)

func _play(base: StringName, at: Vector3, db := 0.0) -> void:
	if is_inside_tree():
		Sfx.play_at(self, at, PropCatalog.sfx(base), &"hit_body", 0.08, db)
