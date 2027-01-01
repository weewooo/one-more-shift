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
var peeks := 0            ## finished peeks from the current piece of cover

# A shared one-tick snapshot keeps group traversal out of the marker and
# shoulder loops. Store geometry only, never streamed nodes or reservations.
class DangerMap:
	var zones: Array[AABB] = []
	var blasts: Array[Vector4] = []
	var barrels: Array[Vector3] = []

	func add_zone(xf: Transform3D, size: Vector3, center: Vector3) -> void:
		# Expand the transformed kill zone by the space a standing shooter
		# occupies above the foot path, including a half-step safety margin.
		var box := xf * AABB(center - size * 0.5, size)
		zones.append(AABB(box.position - Vector3(0.65, 1.8, 0.65), box.size + Vector3(1.3, 1.95, 1.3)))

	func add_blast(at: Vector3, radius: float) -> void:
		blasts.append(Vector4(at.x, at.y, at.z, radius))

	func unsafe(hide: Vector3, peek: Vector3, target: Vector3) -> bool:
		for box in zones:
			if box.has_point(hide) or box.intersects_segment(hide, peek) != null:
				return true
		for blast in blasts:
			var center := Vector3(blast.x, blast.y, blast.z)
			var closest := Geometry3D.get_closest_point_to_segment(center, hide, peek)
			closest.y += clampf(center.y - closest.y, 0.0, 1.7)
			if closest.distance_squared_to(center) <= blast.w * blast.w:
				return true
		# An idle barrel is not a blast. Keep away from its casing and avoid
		# shooting past it at a distance where a stray shot endangers us.
		var muzzle := peek + Vector3.UP * 1.24
		for center in barrels:
			if peek.distance_squared_to(center) > 36.0:
				continue
			if Geometry3D.get_closest_point_to_segment(center, hide, peek).distance_squared_to(center) < 2.25:
				return true
			if Geometry3D.get_closest_point_to_segment(center, muzzle, target).distance_squared_to(center) < 0.81:
				return true
		return false

const SNAPSHOT_TICKS := 5
static var _danger: DangerMap
static var _danger_world := RID()
static var _danger_frame := -1

static func _snapshot(e: Rifleman) -> DangerMap:
	var world := e.get_world_3d().space
	var frame := Engine.get_physics_frames()
	# A few ticks of age are invisible in play and keep the group walk rare with many actors.
	if _danger != null and world == _danger_world and frame >= _danger_frame and frame - _danger_frame < SNAPSHOT_TICKS:
		return _danger
	_danger_frame = frame
	_danger_world = world
	_danger = DangerMap.new()
	# Separate budgets reserve space for live fuses even in a trap-heavy room.
	# The hazard group excludes inactive cabinets and retracted spike carriers.
	const LIMITS := {&"hazard": 64, &"explosive": 32, &"enemy_grenade": 12, &"player": 4}
	for group: StringName in LIMITS:
		var nodes := e.get_tree().get_nodes_in_group(group)
		for i in mini(nodes.size(), LIMITS[group]):
			var n := nodes[i] as Node3D
			if n == null or n.is_queued_for_deletion() or n.get_world_3d().space != world:
				continue
			match group:
				&"hazard":
					if n is EnvHazard and not n.active:
						continue
					if n is EnvHazard and n.kill_zone_size != Vector3.ZERO:
						_danger.add_zone(n.global_transform, n.kill_zone_size, n.kill_zone_offset)
					elif n.has_meta(&"hazard_owner"):
						# The press ram joins this group only during the lethal stroke.
						var press := n.get_meta(&"hazard_owner") as Node3D
						if is_instance_valid(press):
							_danger.add_zone(press.global_transform, Vector3(2.3, 3.0, 1.3), Vector3.UP * 2.1)
					else:
						_danger.add_zone(n.global_transform, Vector3.ONE, Vector3.ZERO)
				&"explosive":
					if n is ExplosiveBarrel and n.collision_layer != 0:
						var center := n.global_position + Vector3.UP * 0.5
						if n.is_launched():
							_danger.add_blast(center, n.tuning.explosion_radius)
						else:
							_danger.barrels.append(center)
				&"enemy_grenade":
					if n is EnemyGrenade:
						_danger.add_blast(n.global_position, n.tuning.explosion_radius)
				&"player":
					# Some player proxies have no grenade ability. Keep the local
					# input and view scripts out of the enemy bootstrap path.
					var grenade: Variant = n.get(&"grenade")
					if not is_instance_valid(grenade):
						continue
					var projectile: Variant = grenade.get(&"projectile")
					if is_instance_valid(projectile) and projectile.is_physics_processing() and not projectile.is_queued_for_deletion():
						_danger.add_blast(projectile.global_position, projectile.BLAST_RADIUS)
	return _danger

func reset() -> void:
	phase = Phase.APPROACH
	offset = Vector3.ZERO
	stalled = 0.0
	remaining = 0.0
	_probe = 0.0
	peeks = 0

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

## Test the entire lateral lane, including the other actor's reservation.
## Peeking on opposite sides of the same doorway is unsafe if the paths cross.
static func crowded(a: Vector3, b: Vector3, other: Vector3, other_end: Vector3) -> bool:
	var nearest := Geometry3D.get_closest_points_between_segments(a, b, other, other_end)
	return nearest[0].distance_squared_to(nearest[1]) < 0.81

static func _occupied(e: Rifleman, point: Vector3, edge: Vector3) -> bool:
	for slot in Rifleman._claimed:
		if not is_instance_valid(slot):
			continue
		var other := Rifleman._claimed[slot] as Rifleman
		if not is_instance_valid(other) or other == e or other.is_dead():
			continue
		var base := (slot as Node3D).global_position
		if point.distance_squared_to(base) < 1.44 or crowded(point, edge, base, base + other._cover_plan.offset):
			return true
	return false

## Inside the same 25-degree sector used by cover_score, favour the shoulder
## away from the closest firing angle on either side. Use the actual reserved
## edge (or an exposed shooter's location), never the hidden player's position.
static func peek_side(e: Rifleman, point: Vector3, target: Vector3, across: Vector3, previous: Vector3, keep_side: bool) -> float:
	var left := 0.0
	var right := 0.0
	if e.board != null:
		var back := across.cross(Vector3.UP)
		for member in e.board.members:
			if not is_instance_valid(member) or member == e or not member is Rifleman:
				continue
			var ally := member as Rifleman
			if ally.is_dead():
				continue
			var edge: Vector3
			if is_instance_valid(ally._cover):
				edge = ally._cover.global_position + ally._cover_plan.offset
			elif ally.sees_player:
				edge = ally.global_position
			else:
				continue
			if absf(edge.y - point.y) > 1.5:
				continue
			var lane := edge - target
			var depth := lane.dot(back)
			var lateral := lane.dot(across)
			if depth < 1.0 or absf(lateral) < 0.1:
				continue
			var pressure := 0.4663 - absf(lateral) / depth # tan(25 degrees)
			if lateral > 0.0:
				right = maxf(right, pressure)
			else:
				left = maxf(left, pressure)
	if absf(left - right) > 0.04:
		return -1.0 if right > left else 1.0
	# On arrival revalidate the reserved side. Only alternate after firing.
	var prior := previous.dot(across)
	if is_zero_approx(prior):
		return 1.0
	return signf(prior) if keep_side else -signf(prior)

## A real capsule sweep guards against thin posts and walls. A clear eye alone is
## insufficient at a doorway, so check the lower firing line and its shoulder margin.
static func exit_step(e: Rifleman, point: Vector3, target: Vector3, previous := Vector3.ZERO, keep_side := false) -> Vector3:
	var dangers := _snapshot(e)
	var across := (target - point).cross(Vector3.UP).normalized()
	var pose := Transform3D(Basis.IDENTITY, point + Vector3.UP * 0.065)
	var first := peek_side(e, point, target, across, previous, keep_side)
	for side: float in [first, -first]:
		for reach: float in [0.94, 1.53, 2.12]:
			var step := across * side * reach
			var edge := point + step
			if dangers.unsafe(point, edge, target):
				continue
			if not e.los(edge + Vector3.UP * 1.6, target):
				continue
			var shoulder := edge + Vector3.UP * 1.24 - across * side * 0.21
			if not e.los(shoulder, target - Vector3.UP * 0.37):
				continue
			if _occupied(e, point, edge) or e.test_move(pose, step) or not _floor(e, edge) or not _floor(e, point + step * 0.5):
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
	for n in e._cover_points(reach):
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
			score += 8.0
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
		var cost := float(choices[i][0]) + route * 0.41 + step.length() * 0.58
		if cost < best:
			pick = marker
			offset = step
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

## Shot at or simply known: slip to another piece of cover from the hidden position. Keeps the old one if none is better.
func relocate(e: Rifleman) -> bool:
	peeks = 0
	if not SquadBoard.navigation_slot(Engine.get_physics_frames(), true):
		return false
	var old := e._cover
	e._previous_cover = old
	if not acquire(e, Rifleman._claimed):
		return false
	Rifleman._claimed.erase(old)
	phase = Phase.APPROACH
	stalled = 0.0
	e._say(&"moving")
	return true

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
		if _snapshot(e).unsafe(hide, hide + offset, target):
			e._stop_burst()
			_abandon(e)
			return [Vector3.ZERO, face]
		if not shields(e, hide, target):
			_abandon(e)
			return [Vector3.ZERO, face]
	if phase == Phase.HIDE:
		if remaining <= 0 and not e.brain.ducking:
			var first_peek := peeks == 0 # relocate resets the counter even if we stay
			if peeks >= e.config.relocate_peeks and relocate(e):
				return [Vector3.ZERO, face]
			var step := exit_step(e, hide, target, offset, first_peek)
			if step.is_zero_approx():
				_abandon(e)
				return [Vector3.ZERO, face]
			offset = step
			_phase(e, Phase.STEP, 0)
		return [Vector3.ZERO, face]
	if phase == Phase.FIRE:
		if remaining <= 0.0 or (not e.sees_player and remaining < 0.85 and not e.brain.wants_suppress(false)):
			peeks += 1
			_phase(e, Phase.RETURN, 0)
		return [Vector3.ZERO, face]
	var destination := hide + offset if phase == Phase.STEP else hide
	var delta := destination - e.global_position
	var flat := delta.slide(Vector3.UP)
	# At elevated cover the last few centimetres can uncover the sight line.
	var arrived := flat.length() <= 0.16 and absf(delta.y) <= 0.38
	if arrived and phase == Phase.STEP and not e.los(e.eye(), target):
		arrived = flat.length() <= 0.01
	if arrived:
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
