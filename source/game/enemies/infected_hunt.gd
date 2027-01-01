extends RefCounted
## Survival-only steering and authored entry motion. Hitboxes stay on the live rig.
static var TUNE := preload("res://game/modes/survival_rules.gd").TUNE
var entering := false
var rising := false
var collapse := false
var rise_duration := 1.0
var depth := 0.0
var recoil := 0.0
var _root_layer := 0
var start := Vector3.ZERO
var finish := Vector3.ZERO
var ledge := Vector3.ZERO
var elapsed := 0.0
var age := 0.0
var strike := Vector3.ZERO
var hand := 1.0
var own := -1.0         ## his place in the coming and going of his pace, from the seed
var steer_cd := 0.0
var ways: HordeWays
var bias := Vector3.ZERO
var stall_time := 0.0
var previous := Vector3.ZERO
## Set by the match after enter_window(). The zombie tears the boards off before it climbs.
var gate: Node3D
var tear_left := 0.0
var _sill := 0.9
var _outside := false   ## the climb has not ended inside yet

func begin(e: Rifleman, outside: Vector3, inside: Vector3, sill: float) -> void:
	rising = false
	start = outside
	finish = inside
	var direction := (inside - outside).slide(Vector3.UP).normalized()
	ledge = outside + direction * 1.25 + Vector3.UP * sill
	e.global_position = outside
	e.global_rotation.y = atan2(-direction.x, -direction.z)
	e.velocity = Vector3.ZERO
	e._hv = Vector3.ZERO
	e._vy = 0.0
	e._mark.hide()
	e.reset_physics_interpolation()
	entering = true
	elapsed = 0.0
	_sill = sill
	_outside = true

## True while the body is still on the outer side of its window, e.g. after a shot threw it off the sill.
func left_outside(at: Vector3) -> bool:
	return _outside and (at - ledge).dot((finish - start).slide(Vector3.UP).normalized()) < 0.45

func tearing() -> bool:
	return entering and not rising and is_instance_valid(gate) and gate.boards > 0

## Root stays on the walkable surface. The actual skinned skeleton and its bone
## colliders climb out, with a pause for the hands to catch the lip.
static func rise_depth(t: float) -> float:
	return 1.78 - 0.28 * smoothstep(0.0, 0.18, t) - 0.97 * smoothstep(0.15, 0.58, t) \
			- 0.53 * smoothstep(0.56, 0.94, t)

func begin_rise(e: Rifleman, floor_point: Vector3, target: Vector3, duration: float) -> void:
	start = floor_point
	finish = floor_point
	e.global_position = floor_point
	var toward := (target - floor_point).slide(Vector3.UP)
	if not toward.is_zero_approx():
		e.global_rotation.y = atan2(-toward.x, -toward.z)
	e.velocity = Vector3.ZERO
	e._hv = Vector3.ZERO
	e._vy = 0.0
	e._melee_t = 0.0
	e._mark.hide()
	_root_layer = e.collision_layer
	e.collision_layer = 0
	elapsed = 0.0
	rise_duration = maxf(0.1, duration)
	rising = true
	entering = true
	_pose_rise(e, 0.0, 0.001)
	e.reset_physics_interpolation()

func _pose_rise(e: Rifleman, t: float, dt: float) -> void:
	depth = maxf(0.0, rise_depth(t))
	e._model.position.y = e._model_base_y - depth
	e.anim.set_locomotion(Vector3.ZERO, false, dt, 0.0)
	e.anim.advance(dt)
	e.anim.rise(t, recoil)
	recoil = move_toward(recoil, 0.0, dt * 5.0)
	# Only expose the hit areas which actually break the surface. The floor
	# occludes the buried half of each capsule in ordinary weapon raycasts.
	var sk := e.skeleton
	for hb in e.hitboxes:
		var socket := hb.get_parent() as BoneAttachment3D
		var shape := hb.get_child(0) as CollisionShape3D
		var frame := sk.global_transform * sk.get_bone_global_pose(socket.bone_idx) * hb.transform * shape.transform
		var cap := shape.shape as CapsuleShape3D
		var top := frame.origin.y
		if cap:
			top += cap.radius + absf(frame.basis.y.y) * (cap.height * 0.5 - cap.radius)
		else:
			top += (shape.shape as SphereShape3D).radius
		var exposed := t >= 1.0 or top > e.global_position.y + 0.008
		if exposed != (hb.collision_layer != 0):
			hb.collision_layer = 2 if exposed else 0
			if exposed:
				hb.add_to_group(&"aim_target")
			else:
				hb.remove_from_group(&"aim_target")

func _finish(e: Rifleman) -> void:
	entering = false
	_outside = false
	gate = null
	if rising:
		e._model.position.y = e._model_base_y
		e.collision_layer = _root_layer
		rising = false
	e.velocity = Vector3.ZERO
	e._melee_cd = e.config.reaction_min
	e.brain.reaction_left = e.config.reaction_min

func advance(e: Rifleman, dt: float) -> void:
	if dt <= 0.0:
		return
	elapsed += dt
	if rising:
		var phase := minf(1.0, elapsed / rise_duration)
		_pose_rise(e, phase, dt)
		if phase >= 1.0:
			_finish(e)
		return
	if tearing():
		elapsed = 0.0
		age += dt
		tear_left -= dt
		if tear_left <= 0.0:
			tear_left = TUNE.tear_seconds * e.injury.tear_time()
			gate.tear()
		e.velocity = Vector3.ZERO
		e.anim.set_locomotion(Vector3.ZERO, false, dt, 0.0)
		e.anim.tear(1.0 - clampf(tear_left / (TUNE.tear_seconds * e.injury.tear_time()), 0.0, 1.0))
		e.anim.advance(dt)
		return
	var t := minf(elapsed / e.config.vault_time, 1.0)
	var dir := (finish - start).slide(Vector3.UP).normalized()
	var to_lip := smoothstep(0.0, 0.48, t)
	var push := smoothstep(0.38, 0.94, t)
	var cross_point := ledge - dir * 0.12
	var p := start.lerp(cross_point, to_lip).lerp(finish, push)
	# The body rises after the hands plant, with the feet tucked up separately.
	p.y = lerpf(start.y, finish.y, t) + (ledge.y - start.y - 0.39) * smoothstep(0.23, 0.53, t) * (1.0 - smoothstep(0.61, 0.88, t))
	e.velocity = (p - e.global_position) / maxf(dt, 0.0001)
	e.global_position = p
	e.anim.set_locomotion(Vector3.FORWARD * 1.8, false, dt, 0.0)
	e.anim.advance(dt)
	e.anim.climb(t)
	if t >= 1.0:
		_finish(e)

## Keep the path's forward component. Only move sideways if the capsule and floor
## are clear. A blocked front row yields space before the back row can pile up.
func steer(e: Rifleman, desired: Vector3, dt: float) -> Vector3:
	age += dt
	if _outside:
		if left_outside(e.global_position):
			# Thrown off the sill or knocked down in the frame: it has no floor to walk on out there, so it climbs again.
			begin(e, start, finish, _sill)
			tear_left = TUNE.tear_seconds * e.injury.tear_time()
			return Vector3.ZERO
		_outside = false
	if e._melee_t > 0.0 or e.react.staggered() or e._dodge_t > 0.0:
		return desired
	if desired.length_squared() < 0.1:
		stall_time = 0.0
		return desired
	var forward := desired.normalized()
	var side := forward.cross(Vector3.UP)
	steer_cd -= dt
	if steer_cd <= 0.0:
		steer_cd = 0.14
		bias = Vector3.ZERO
		var shift := 0.0
		for other in e.board.members:
			if other == e or not is_instance_valid(other) or other.is_dead():
				continue
			var offset: Vector3 = other.global_position - e.global_position
			if absf(offset.y) > 1.1 or offset.length_squared() > 2.56 or offset.dot(forward) < -0.15:
				continue
			var across := offset.dot(side)
			if absf(across) < 0.85:
				shift += (hand if absf(across) < 0.09 else -signf(across)) * (1.0 - absf(across) / 0.85)
		if absf(shift) > 0.08 and e._safe_stride(side * signf(shift)):
			bias = side * clampf(shift, -1.0, 1.0)
		if e.global_position.distance_squared_to(previous) < 0.015:
			stall_time += steer_cd
		else:
			stall_time = 0.0
		previous = e.global_position
		if stall_time > 0.36:
			stall_time = 0.0
			if HordeWays.off:
				e.nav.target_position = e.brain.last_known
			else:
				ways.restart()
			if not e._safe_stride(side * hand):
				hand *= -1.0
			if e._safe_stride(side * hand):
				e._dodge_dir = side * hand
				e._dodge_t = 0.24
			hand *= -1.0
	# Nobody keeps step like a machine: every one comes and goes in his own time, and his feet with him.
	if own < 0.0:
		own = fposmod(e.equipment_seed * 0.618, 1.0) * TAU if e.equipment_seed >= 0 else fposmod(e.get_instance_id() * 0.618, 1.0) * TAU
	var surge := InfectedAnim.TUNE.surge * (0.65 * sin(age * 1.35 + own) + 0.35 * sin(age * 3.1 + own * 2.3))
	return (forward + bias).normalized() * desired.length() * (1.0 + surge)
