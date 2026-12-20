extends RefCounted
## One reservation covers the whole hide / step / fire / return cycle.
## All positions are relative to the live marker so a world-origin shift cannot split the pair.
enum Phase { APPROACH, HIDE, STEP, FIRE, RETURN }
var phase := Phase.APPROACH
var offset := Vector3.ZERO
var remaining := 0.0
var stalled := 0.0
var last_delta := Vector3.ZERO
var _probe := 0.0
var _side_lock := 0.0

func reset() -> void:
	phase = Phase.APPROACH
	offset = Vector3.ZERO
	stalled = 0.0
	remaining = 0.0
	_probe = 0.0

## A distant wall behind the target is not local cover. Both shoulders of a crouched
## soldier must be screened, even against a player on a different floor.
static func shields(e: Rifleman, point: Vector3, target: Vector3) -> bool:
	var ray := target - (point + Vector3.UP * 0.91)
	var side := ray.cross(Vector3.UP).normalized() * 0.23
	var start := point + Vector3.UP * 0.91
	var near := start + ray.limit_length(2.65)
	var edge := side * (1.0 - minf(1.0, 2.65 / maxf(ray.length(), 0.001)))
	return not e.los(start, near) and not e.los(start + side, near + edge) and not e.los(start - side, near - edge)

static func _floor(e: Rifleman, point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.21, point - Vector3.UP * 0.29, 1)
	var hit := e.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and (hit.normal as Vector3).y > 0.75

## A real capsule sweep guards against thin posts and walls. A clear eye alone is
## insufficient at a doorway, so check the lower firing line and its shoulder margin.
static func exit_step(e: Rifleman, point: Vector3, target: Vector3, previous := Vector3.ZERO) -> Vector3:
	var across := (target - point).cross(Vector3.UP).normalized()
	var pose := Transform3D(Basis.IDENTITY, point + Vector3.UP * 0.065)
	var first := -1.0 if previous.dot(across) > 0.0 else 1.0
	for side: float in [first, -first]:
		for reach: float in [0.94, 1.53, 2.12]:
			var step := across * side * reach
			var edge := point + step
			if not e.los(edge + Vector3.UP * 1.6, target):
				continue
			var shoulder := edge + Vector3.UP * 1.24 - across * side * 0.21
			if not e.los(shoulder, target - Vector3.UP * 0.37):
				continue
			if e.test_move(pose, step) or not _floor(e, edge) or not _floor(e, point + step * 0.5):
				continue
			return step
	return Vector3.ZERO

func acquire(e: Rifleman, claims: Dictionary, flank := false) -> bool:
	if not e._player_ok() or not e._nav_ready() or e.config.melee_range > 0.0:
		return false
	var advancing := e._may_advance()
	if flank and not advancing:
		return false
	var origin := e.global_position
	var goal := e.brain.last_known
	var target := goal + Vector3.UP * 1.55
	var current := origin.distance_to(goal)
	var reach := 5.0 if e.brain.ducking else 15.0 if advancing else 6.5
	var choices: Array = []
	for n in e._cover_points():
		var marker := n as Node3D
		if not is_instance_valid(marker) or is_instance_valid(claims.get(marker)):
			continue
		var point := marker.global_position
		var d := point.distance_to(origin)
		var dp := point.distance_to(goal)
		if d > reach or dp < 4.0 or dp > e.config.fire_range:
			continue
		if not advancing and dp < current - 1.45:
			continue
		var angle := e.brain.angle_cost(origin, point, true) if flank else 0.0
		if not is_finite(angle):
			continue
		var score := e.cover_score(point, d, dp, current) + angle
		if marker == e._previous_cover:
			score += 4.0
		choices.append([score, marker])
	choices.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var checked := 0
	var best := INF
	var pick: Node3D
	var travel := 0.0
	for i in mini(12, choices.size()):
		if float(choices[i][0]) >= best or checked >= 4:
			break
		var marker := choices[i][1] as Node3D
		var point := marker.global_position
		if not shields(e, point, target):
			continue
		var nearest := NavigationServer3D.map_get_closest_point(e.nav.get_navigation_map(), point)
		if nearest.distance_to(point) > 0.53 or not _floor(e, point):
			continue
		var step := exit_step(e, point, target)
		if step.is_zero_approx():
			continue
		checked += 1
		var route := origin.distance_to(point)
		if route > 0.36:
			route = e._route_length(point, reach + 3.0, true)
		var occupied := false
		for slot in claims:
			if is_instance_valid(slot) and is_instance_valid(claims[slot]):
				var other := (slot as Node3D).global_position
				if point.distance_squared_to(other) < 1.44 or (point + step).distance_squared_to(other) < 0.81:
					occupied = true
					break
		if occupied:
			continue
		var cost := float(choices[i][0]) + route * 0.41 + step.length() * 0.58
		if cost < best:
			pick = marker
			offset = Vector3.ZERO
			travel = route
			best = cost
	if pick == null:
		return false
	e._cover = pick
	claims[pick] = e
	last_delta = pick.global_position - origin
	if flank:
		e.brain._go(EnemyBrain.State.COVER)
	if not e.brain.ducking:
		e.brain.state_timer = maxf(e.brain.state_timer, 3.8 + travel / maxf(2.0, e.config.run_speed * 0.75))
	return true

func _phase(e: Rifleman, next: int, duration: float) -> void:
	phase = next
	remaining = duration
	stalled = 0.0
	e._peeking = next == Phase.FIRE
	if not e._peeking:
		e._stop_burst()

func _abandon(e: Rifleman) -> void:
	e._release_cover()
	e._has_spot = false
	e.brain.state_timer = minf(e.brain.state_timer, 0.65)
	e.brain.cover_cd = maxf(e.brain.cover_cd, 1.6)

## If neither side is open, stop and look for a reachable angle on the next
## decision. Never flip a side preference on every physics frame in a narrow lane.
func evade(e: Rifleman, dt: float, toward: Vector3, advance := false) -> Vector3:
	_side_lock -= dt
	if toward.is_zero_approx() or not e.is_on_floor():
		return Vector3.ZERO
	var axis := toward.normalized()
	var side := axis.cross(Vector3.UP) * e._strafe_dir
	var bias := axis * (0.82 if advance else -0.21)
	var drift := (side + bias + e._separation() * 0.55).normalized()
	if e._safe_stride(drift):
		return drift * e.config.strafe_speed
	if _side_lock <= 0.0 and e._safe_stride(-side):
		e._strafe_dir = -e._strafe_dir
		_side_lock = 0.72
		return -side * e.config.strafe_speed
	if advance and e._safe_stride(axis):
		return axis * e.config.strafe_speed
	return Vector3.ZERO

func move(e: Rifleman, dt: float) -> Array:
	var face := e._to_player_flat()
	if not is_instance_valid(e._cover):
		e.brain.state_timer = minf(e.brain.state_timer, 0.9)
		return [evade(e, dt, face) if e.sees_player else Vector3.ZERO, face]
	var hide := e._cover.global_position
	var target := e.brain.last_known + Vector3.UP * 1.55
	if e.brain.ducking and phase in [Phase.STEP, Phase.FIRE]:
		_phase(e, Phase.RETURN, 0)
	remaining -= dt
	_probe -= dt
	if _probe <= 0.0:
		_probe = 0.42
		if not shields(e, hide, target):
			_abandon(e)
			return [Vector3.ZERO, face]
	if phase == Phase.HIDE:
		if remaining <= 0 and not e.brain.ducking:
			var step := exit_step(e, hide, target, offset)
			if step.is_zero_approx():
				_abandon(e)
				return [Vector3.ZERO, face]
			offset = step
			_phase(e, Phase.STEP, 0)
		return [Vector3.ZERO, face]
	if phase == Phase.FIRE:
		if remaining <= 0.0 or (not e.sees_player and remaining < 0.85):
			_phase(e, Phase.RETURN, 0)
		return [Vector3.ZERO, face]
	var destination := hide + offset if phase == Phase.STEP else hide
	var delta := destination - e.global_position
	var flat := delta.slide(Vector3.UP)
	if flat.length() <= 0.16 and absf(delta.y) <= 0.38:
		if phase == Phase.STEP:
			var duration := maxf(e.config.peek_time, e.config.first_warning_time + e.config.reaction_max + 0.84)
			_phase(e, Phase.FIRE, duration)
		else:
			_phase(e, Phase.HIDE, 0.42 if phase == Phase.APPROACH else 0.81)
		return [Vector3.ZERO, face]
	if delta.distance_squared_to(last_delta) > 0.03:
		last_delta = delta
		stalled = 0.0
	else:
		stalled += dt
		if stalled > 0.83 and not e.react.staggered():
			_abandon(e)
			return [Vector3.ZERO, face]
	if phase == Phase.APPROACH and (flat.length() > 0.94 or absf(delta.y) > 0.38):
		return [e._nav_vel(hide, e.config.run_speed), face]
	var velocity := flat.limit_length(e.config.strafe_speed / 5.0) * 5.0
	return [velocity, face]
