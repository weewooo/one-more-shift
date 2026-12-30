class_name Launch
extends RefCounted
## Launchable contract helpers (see docs/DECISIONS.md M3 contract). A Launchable has `launch(vel, info)`, `suspend(duration)`,
## `is_launched()`, optionally `aim_point()`, `target_radius`, `local_time` (LocalTime). Targets are found in group "launchable",
## as owners of "aim_target" hitboxes that implement launch(), and as RigidBody3D in group "lashable" (props).
## Hit info carries `tags: Array[String]` (lash, kick, slide_kick, airborne, wallrun, grapple, slide, mantle, apex, headshot, environment:<type>, ...).

static var response := preload("res://game/data/enemies/hazard_response.gd").new()
const GROUP := &"launchable"
const PROP_GROUP := &"lashable"
const APEX_VY := 2.5   ## |vertical speed| under this after a double jump counts as the apex

const FALL_CREDIT := 3.0   ## s after a bullet in which a fall against something still belongs to that gun

## A man who was shot, falls over and dies at a wall was killed by the gun. Changes the info of that last hit. Whoever was kicked,
## pulled or blown there (`thrown`) stays a wall kill with its name and points. Infected keep their own rules, only the name changes.
static func fall_credit(info: Dictionary, shot: Dictionary, seconds: float, thrown: bool, infected := false) -> void:
	if thrown or seconds > FALL_CREDIT or not shot.get("player_shot", false):
		return
	for key: String in ["weapon", "attacker"] if infected else ["weapon", "attacker", "player_shot", "distance"]:
		if shot.has(key):
			info[key] = shot[key]
	info.erase("environment")
	info["tags"] = (shot.get("tags", []) as Array).filter(func(t: Variant) -> bool: return str(t) != "headshot")

static func gravity() -> float:
	return float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))

static func effective_gravity(n: Node, fallback_scale: float) -> float:
	return float(n.call("effective_gravity")) if n.has_method("effective_gravity") else gravity() * fallback_scale

## All current targets (deduplicated).
static func targets(tree: SceneTree) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var seen := {}
	for n in tree.get_nodes_in_group(GROUP):
		if n is Node3D and can_target(n):
			out.append(n)
			seen[n] = true
	for n in tree.get_nodes_in_group(PROP_GROUP):
		if n is Node3D and not seen.has(n):
			out.append(n)
			seen[n] = true
	for hb in tree.get_nodes_in_group(&"aim_target"):
		var d: Variant = hb.get("damageable")
		if d is Node and d.get_parent() is Node3D:
			var o := d.get_parent() as Node3D
			if o.has_method("launch") and not seen.has(o) and can_target(o):
				out.append(o)
				seen[o] = true
	return out

static func can_target(n: Node) -> bool:
	return not n.has_method("can_be_targeted") or bool(n.call("can_be_targeted"))

static func point_of(n: Node3D) -> Vector3:
	return n.call("aim_point") if n.has_method("aim_point") else n.global_position + Vector3(0, 1.0, 0)

static func radius_of(n: Node3D) -> float:
	var r: Variant = n.get("target_radius")
	return float(r) if r != null else 0.5

## Angle (deg) between `fwd` and the direction to `point`, minus the target's angular radius (never below 0).
static func aim_error_deg(origin: Vector3, fwd: Vector3, point: Vector3, radius: float) -> float:
	var to := point - origin
	var dist := maxf(to.length(), 0.001)
	var ang := rad_to_deg(fwd.angle_to(to / dist))
	return maxf(0.0, ang - rad_to_deg(atan(radius / dist)))

## Velocity that carries a body from `from` to `to` in `t` seconds under gravity `g` (positive number).
static func arc_velocity(from: Vector3, to: Vector3, t: float, g: float) -> Vector3:
	return (to - from) / t + Vector3(0.0, 0.5 * g * t, 0.0)

## Velocity a lashed target keeps on arrival: same direction as the yank (momentum is never cancelled), speed capped at
## `carry` (so it drifts readably in its slow motion instead of shooting past), plus `lift` up so it floats. Pure.
static func carry_velocity(velocity: Vector3, carry: float, lift: float) -> Vector3:
	return velocity.limit_length(carry) + Vector3.UP * lift

## Velocity change into the lash hold (world units at LocalTime `scale`). All parts receive the same change to retain
## relative limb motion. Numbers: CombatTuning.lash_carry_speed / lash_carry_lift.
static func hold_impulse(velocity: Vector3, scale: float, t: CombatTuning = null) -> Vector3:
	if t == null:
		t = load("res://game/data/default_combat.tres")
	return carry_velocity(velocity, t.lash_carry_speed * scale, t.lash_carry_lift * scale) - velocity

## Keep the actual incoming motion, including drag, in target-local seconds.
## The clock may already have advanced while physics still holds last tick’s velocity.
static func _body_scale(n: Node, root: Node) -> float:
	if n is Rifleman and n.physical._reeling:
		return 1.0
	if n is Rifleman and n.physical.corpse != null:
		return n.physical.corpse._last       # a dead body keeps its own count
	return n.physical._lt_prev if n is Rifleman else float(root.get_meta(&"lt_prev", 1.0))

static func lash_velocity(n: Node) -> Vector3:
	var root := _lash_body(n)
	if root == null:
		return Vector3.ZERO
	return (root.get("linear_velocity") as Vector3) / maxf(_body_scale(n, root), 0.001)

static func _lash_body(n: Node) -> Node:
	if n.has_method("flight_body"):
		return n.flight_body()   # one simulated body stands for the whole character (network co-op)
	if n is Rifleman:
		return n.physical.by_name.get("Hips")
	if n is TargetDummy:
		return n._parts[1] if n._parts.size() > 1 else null
	return n as RigidBody3D

static func restore_motion(n: Node, incoming: Vector3) -> void:
	var root := _lash_body(n)
	if root == null:
		return
	var delta: Vector3 = incoming * _body_scale(n, root) - root.linear_velocity
	for part in _bodies(n, root):
		part.linear_velocity += delta

static func _bodies(n: Node, root: Node) -> Array:
	if n is Rifleman:
		return n.physical.bones
	if n is TargetDummy:
		return n._parts
	return [root]

## Mass-weighted velocity of the whole body (true m/s). The hips alone also carry the tumble.
static func body_velocity(n: Node) -> Vector3:
	var root := _lash_body(n)
	if root == null:
		return Vector3.ZERO
	var sum := Vector3.ZERO
	var mass := 0.0
	for part in _bodies(n, root):
		sum += part.linear_velocity * part.mass
		mass += part.mass
	return sum / maxf(mass, 0.001) / maxf(_body_scale(n, root), 0.001)

## Adds `dv` (true m/s) to every part. Tumble and limb motion stay.
static func add_velocity(n: Node, dv: Vector3) -> void:
	var root := _lash_body(n)
	if root == null:
		return
	for part in _bodies(n, root):
		part.linear_velocity += dv * _body_scale(n, root)
	if _copy(n) != null:
		_copy(n).held()

const TORSO := ["Hips", "Spine", "Spine1", "Spine2"]

## The boot drives the torso, the limbs and head trail behind: the body folds around the hit. The mean speed stays.
static func fold(n: Node, direction: Vector3, amount: float) -> void:
	if not n is Rifleman or not n.physical.simulating or direction.is_zero_approx():
		return
	var push := direction.normalized() * amount * _body_scale(n, n)
	var core := 0.0
	var rest := 0.0
	for bone in n.physical.bones:
		if String(bone.bone_name).trim_prefix(EnemyRig.P) in TORSO:
			core += bone.mass
		else:
			rest += bone.mass
	for bone in n.physical.bones:
		var torso := String(bone.bone_name).trim_prefix(EnemyRig.P) in TORSO
		bone.linear_velocity += push if torso else -push * core / maxf(rest, 0.001)

static func hit_stop(n: Variant, duration: float, s: float) -> void:
	if not is_instance_valid(n):
		return
	var lt: Variant = n.get("local_time")
	if lt is LocalTime:
		lt.hit_stop(s, duration)

## True when `point` is within `margin` of the plane through `eye` facing `fwd` (or behind it): a lashed target has reached
## or passed the player. Pure.
static func passed_player(point: Vector3, eye: Vector3, fwd: Vector3, margin: float) -> bool:
	return (point - eye).dot(fwd) < margin

static func is_launched(n: Node) -> bool:
	return n.has_method("is_launched") and bool(n.call("is_launched"))

static func can_chain(tags: Array) -> bool:
	return CombatRules.current().throw_hits > 0 and (tags.has("kick") or tags.has("slide_kick") or tags.has("sling")) and not tags.has("dummy_collision") and not tags.has("domino_sent")

## Physical bones collide with scenery only. Sweep the fast torso against
## standing enemies too. The first solid surface blocks the transfer.
static func try_domino(source: Rifleman, hips: PhysicalBone3D, scale: float, dt: float) -> void:
	if source.puppet != null:
		return               # the host decides whom a thrown body takes along
	var tags := source.launch_tags
	if not can_chain(tags):
		return
	var v := hips.linear_velocity
	var speed := v.length() / maxf(scale, 0.05)
	if speed < source.config.impact_min_speed:
		return
	var dir := v.normalized()
	var start := hips.global_position
	var end := start + v * dt + dir * response.contact_margin
	var space := hips.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(start, end, 1 | 8)
	ray.hit_from_inside = true
	var hit := space.intersect_ray(ray)
	var graze := hit.is_empty()
	if graze:
		# Only try a shoulder-width sweep when the centre line is unobstructed.
		var side := dir.cross(Vector3.UP).normalized() * response.graze_offset
		for offset: Vector3 in [side, -side]:
			ray.to = end + offset
			hit = space.intersect_ray(ray)
			if hit.get("collider") is Rifleman:
				break
	var other := hit.get("collider") as Rifleman
	if other == null or other == source or other.mode != Rifleman.Mode.ALIVE or not other.damageable.alive:
		return
	var tuning := load("res://game/data/default_combat.tres") as CombatTuning
	var passed := merge_tags(tags, ["dummy_collision"])
	tags.append("domino_sent")
	var transfer := minf(speed, tuning.kick_speed)
	var incidence := absf(dir.dot(hit.normal)) if not hit.normal.is_zero_approx() else 1.0
	var fraction := response.glance_ratio if graze else lerpf(response.glance_ratio, 1.0, incidence)
	var amount := maxf(0.0, transfer - tuning.impact_min_speed) * tuning.impact_damage_per_mps * response.secondary_damage * fraction
	var info := {"source": "impact", "point": hit.position, "dir": dir, "impulse": 0.0, "tags": passed}
	if transfer * fraction < response.launch_threshold:
		# A glancing impact checks the stride without creating another projectile.
		var stagger := other.react.on_hit(other.config.stagger_threshold, false, false)
		other._apply_stagger(stagger, dir)
	else:
		launch(other, dir * transfer * fraction * tuning.chain_launch_factor + Vector3.UP * response.secondary_lift, info)
	other.damageable.take_damage(amount, info)

const IMPULSES := ["lash", "kick", "slide_kick"]
const MAX_FLIGHT_STEPS := 8

## A kick can carry a lash tag as context. Only an actual new launch can
## repeat a prior action. Keep the sequence on its existing flight owner.
static func _flight_tags(n: Node) -> Array:
	var history: Variant = n.get("launch_tags")
	if history == null and n is RigidBody3D:
		history = n.get("tags")
	return history if history is Array else []

static func _repeats_action(history: Array, action: String) -> bool:
	if not history.has(action):
		return false
	var last := ""
	var count := 0
	for tag in history:
		if tag in IMPULSES:
			last = str(tag)
			count += 1
	return last != action and count < MAX_FLIGHT_STEPS

## Launch a target: Launchable API, or a plain RigidBody3D.
static func launch(n: Node, vel: Vector3, info: Dictionary) -> void:
	if n.has_meta(&"net_by"):
		n.remove_meta(&"net_by")
	# A fresh impulse owns the flight. A pending lash must not reapply the previous velocity.
	if n is Node3D and n.is_inside_tree():
		for player in players(n.get_tree()):
			var lash: Variant = player.get("lash")
			if lash != null:
				lash.cancel_pull(n)
			var magnet: Variant = player.get("magnet")
			if magnet != null:
				magnet.forget(n)
	if _copy(n) != null:
		_copy(n).launched(vel, info)
		return
	if n.has_method("launch"):
		var action := str(info.get("source", ""))
		var repeated := action in IMPULSES and _repeats_action(_flight_tags(n), action)
		n.call("launch", vel, info)
		if repeated and is_instance_valid(n) and is_launched(n):
			_flight_tags(n).append(action)
	elif n is RigidBody3D:
		n.linear_velocity = vel
		n.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))

static func suspend(n: Node, duration: float) -> void:
	if _copy(n) != null:
		_copy(n).slowed(&"suspend", 1.0, duration)
	if n.has_method("suspend"):
		n.call("suspend", duration)

## Per-target slow motion on the target's own LocalTime (no-op when it has none).
static func slowmo(n: Node, id: StringName, s: float, duration: float) -> void:
	if _copy(n) != null:
		_copy(n).slowed(id, s, duration)
	var lt: Variant = n.get("local_time")
	if lt is LocalTime:
		lt.push(id, s, duration)

static func clear_slowmo(n: Node, id: StringName) -> void:
	if _copy(n) != null:
		_copy(n).slowed(id, 1.0, -1.0)
	var lt: Variant = n.get("local_time")
	if lt is LocalTime:
		lt.clear(id)

## Tags describing what the player is doing right now (contract: airborne, wallrun, grapple).
static func player_tags(player: Node) -> Array:
	var tags: Array = []
	if player == null:
		return tags
	if player is CharacterBody3D and not player.is_on_floor():
		tags.append("airborne")
	var loco: Variant = player.get("locomotion")
	if loco != null:
		if loco.is_wallrunning():
			tags.append("wallrun")
		if loco.is_grappling():
			tags.append("grapple")
		if loco.is_sliding():
			tags.append("slide")
		if loco.is_mantling():
			tags.append("mantle")
		var tun: Variant = loco.get("tuning")
		if tags.has("airborne") and tun != null and loco.air_jumps_left < tun.air_jumps and absf(player.velocity.y) < APEX_VY:
			tags.append("apex")   # double-jump peak: hanging in the air
	tags.append_array(GlassWatch.tags())
	return tags

static func merge_tags(a: Array, b: Array) -> Array:
	var out: Array = a.duplicate()
	for i in b.size():
		var t: Variant = b[i]
		if not out.has(t):
			out.append(t)
		elif t in IMPULSES and b.find(t) < i and b.slice(0, i + 1).count(t) > out.count(t):
			# A carried trajectory may itself contain a later, genuine re-yank.
			# Merging that trajectory twice must never invent another impulse.
			out.append(t)
	return out

## Guest in a network session: `n` is only a copy of the host's enemy. What this player does to it is reported there.
static func _copy(n: Node) -> RefCounted:
	return n.puppet if n is Rifleman else null

## Everybody who can throw something here: the local player and, on a host, the simulated partner.
static func players(tree: SceneTree) -> Array[Node]:
	return tree.get_nodes_in_group(&"player") + tree.get_nodes_in_group(&"net_player")

static func find_player(tree: SceneTree) -> Node:
	return tree.get_first_node_in_group(&"player")
