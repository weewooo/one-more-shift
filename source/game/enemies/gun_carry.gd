extends RefCounted
## Where the gun is while a man staggers, falls, lies, gets up and finds himself again. One rule for every long gun and pistol, no keys:
## the gun turns about the wrist of the trigger hand and never leaves it. Its goal is blended out of what is measured in this moment:
##   carry  one fist, beside the leg, muzzle down and ahead. The lower the hand, the flatter, so that the muzzle stays above the floor
##   floor  the same with the hand on the floor: flat on its side, pointing where he looks (on his back: towards the feet, beside him)
##   chest  up on the knee: the hand brings it to the shoulder, muzzle low, and the other hand takes the fore-end
##   held   the grip of the normal pose, once he is on his feet and himself again
##   loose  high in the air it follows the arm
## A damped spring with a top speed goes after the goal, then floor, wall and body push the gun out. All time is the owner's own.

const DOWN := [deg_to_rad(52.0), deg_to_rad(65.0)]     ## steepest carry: long gun, pistol
const OUT := deg_to_rad(12.0)           ## away from the leg
const LEAN := deg_to_rad(15.0)          ## the top leans inwards while carried
const LIFT := Vector2(0.10, 0.38)       ## m, wrist above the floor: lying flat .. free
const CLEAR := 0.09                     ## m the muzzle keeps above the floor while carried
const LOW_READY := [deg_to_rad(22.0), deg_to_rad(15.0)]     ## muzzle down at the chest
const ACROSS := deg_to_rad(18.0)        ## and towards the free side
const KNEE := Vector2(0.32, 0.62)       ## share of the standing hip height
const UPRIGHT := Vector2(35.0, 75.0)    ## deg of the trunk
const CATCH := [0.46, 0.55]             ## hip share at which the free hand reaches for the fore-end: from the back, from the belly
const TO_CHEST := 0.30                  ## s
const TO_FOREND := 0.28                 ## s
## [top speed of the turn deg/s, 1/s of the spring] for each part of the way
const FALLING := [430.0, 24.0]
const STAGGER := [200.0, 11.0]
const LYING := [70.0, 9.0]
const RISING := [155.0, 11.0]
const STANDING := [150.0, 10.0]
const TIP := [4.2, 1.6]                 ## m/s, fastest muzzle against the hand: falling, else
const PUSHED := 2.0                     ## m/s the floor turns the muzzle up, on top of the speed the hand comes down with: a barrel that
                                        ## rests on the floor turns just as fast as the hand falls. What is missing then lifts gun and hand
const FORESEE_HIPS := 0.32              ## s
const FORESEE := 0.26                   ## s he sees the floor coming
const BODY := [["Hips", "Neck", 0.17], ["LeftUpLeg", "LeftLeg", 0.085], ["RightUpLeg", "RightLeg", 0.085], ["LeftLeg", "LeftFoot", 0.065], ["RightLeg", "RightFoot", 0.065]]
const STEP := 0.05                      ## m one end may lie higher than the hand, otherwise the gun turns until it lies along the step
const THICK := 0.03                     ## m half a gun
const PISTOL := 0.3                     ## m, shorter ones are pistols

static var _shapes := {}                ## gun -> few corners that stand out, in the frame of the trigger hand

var live := false
var chest := 0.0                        ## 0..1 the arm brings the gun up
var second := 0.0                       ## 0..1 the free hand is on the fore-end
var turn := Quaternion.IDENTITY         ## of the gun, world
var spin := Vector3.ZERO                ## rad/s
var lift := 0.0                         ## m the gun lies above the hand, because the floor is there
var _corners := PackedVector3Array()
var _front := -0.5
var _back := 0.3
var _hand := -1
var _fore := -1
var _wrist := Vector3.ZERO              ## in the frame of the forearm
var _ground := Plane(Vector3.UP, 0.0)   ## under the hand
var _floor: Array[float] = [0.0, 0.0, 0.0]      ## height of the floor under hand, muzzle, butt
var _along := Vector3.ZERO              ## where it lies instead of where he looks, because a stair or a box is in the way
var _along_t := 0.0                     ## s until he may choose again
var _floor_goal: Array[float] = [0.0, 0.0, 0.0]      ## the same once it has got to its goal
var _goal := Quaternion.IDENTITY
var _near := false                      ## there is a floor
var _tread := Vector3.ZERO
var _tick := 0
var _last := Vector3.INF                 ## wrist one step ago
var _sink := 0.0                        ## m/s the hand moves towards the floor
var _hips := 1.0                        ## m above the floor one step ago
var _drop := 0.0                        ## m/s they come down
var _own := 0.0                         ## s the normal grip alone has been the goal
var _hip_rest := 1.0

## The gun as he holds it now. Call before the body goes physical.
func begin(e: Rifleman) -> void:
	live = false
	if e.hunt != null or e._dropped or e.config.melee_range > 0.0 or e._gun_hull.is_empty() or e._one_hand_gun():
		return
	var sk := e.skeleton
	_hand = sk.find_bone(EnemyRig.P + "RightHand")
	_fore = sk.find_bone(EnemyRig.P + "RightForeArm")
	_wrist = sk.get_bone_rest(_hand).origin
	_corners = _shape(e)
	_front = 0.0
	_back = 0.0
	for c in _corners:
		_front = minf(_front, c.z)
		_back = maxf(_back, c.z)
	turn = e._gear.global_basis.get_rotation_quaternion()
	spin = Vector3.ZERO
	lift = 0.0
	chest = 0.0
	second = 0.0
	_own = 0.0
	_last = Vector3.INF
	_sink = 0.0
	_drop = 0.0
	_hips = -1.0
	_along = Vector3.ZERO
	_tread = Vector3.ZERO
	_goal = turn
	_along_t = 0.0
	_hip_rest = sk.get_bone_global_rest(sk.find_bone(EnemyRig.P + "Hips")).origin.y
	live = true

static func _shape(e: Rifleman) -> PackedVector3Array:
	var key := [e.config.weapon, e.attachment_ids]
	if _shapes.has(key):
		return _shapes[key]
	var out := PackedVector3Array()
	for x: float in [-1.0, 0.0, 1.0]:
		for y: float in [-1.0, 0.0, 1.0]:
			for z: float in [-1.0, -0.3, 0.3, 1.0]:
				var best := Vector3.ZERO
				var most := -INF
				for p in e._gun_hull:
					var at := Vector3(p.x + x * THICK, p.y, p.z)
					var far := at.x * x + at.y * y + at.z * z
					if far > most:
						most = far
						best = at
				if not out.has(best):
					out.append(best)
	_shapes[key] = out
	return out

func _at(e: Rifleman, nm: String) -> Vector3:
	if e.physical.simulating:
		var pb: PhysicalBone3D = e.physical.by_name.get(nm)
		if pb != null:
			return pb.global_position
	return e.skeleton.to_global(e.skeleton.get_bone_global_pose(e.skeleton.find_bone(EnemyRig.P + nm)).origin)

func _wrist_now(e: Rifleman) -> Vector3:
	if e.physical.simulating:
		return (e.physical.by_name["RightForeArm"] as PhysicalBone3D).global_transform * _wrist
	return e.skeleton.to_global(e.skeleton.get_bone_global_pose(_hand).origin)

## Gun for this tick, in the hand wherever that is now.
func placed(e: Rifleman) -> Transform3D:
	var frame := Basis(turn)
	return Transform3D(frame, _wrist_now(e) + (Vector3.UP * lift if e.mode == Rifleman.Mode.RAGDOLL else Vector3.ZERO) + frame * (e.look._trigger_offset - Vector3(0, 0.04, 0)))

## After every other layer has written the arms of this frame.
func step(e: Rifleman, dt: float) -> void:
	if not live or dt <= 0.0:
		return
	if e._dead or e._dropped or e._one_hand_gun():
		live = false
		return
	_tick += 1
	var falling := e.mode == Rifleman.Mode.RAGDOLL
	var rising := e.mode == Rifleman.Mode.GETUP
	var wrist := _wrist_now(e)
	var hips := _at(e, "Hips")
	_feel_floor(e, wrist, hips)
	var n := _ground.normal
	var height := _ground.distance_to(wrist) if _near else 1.0
	if _last.is_finite():
		_sink = lerpf(_sink, clampf((_last - wrist).dot(n) / dt, 0.0, 8.0), 0.5)
	_last = wrist
	var soon := maxf(minf(height, 0.05), height - _sink * FORESEE)
	var trunk := e.trunk_frame().basis
	var front := -trunk.z
	# Upright: where the chest points. On the back: towards the feet. On the belly: beyond the head. In between: in between.
	var ahead := (front - trunk.y * front.dot(n)).slide(n)
	if not falling:
		ahead = -e.global_basis.z      # does not turn with the spine while his weight is on the hand
	ahead = ahead.slide(n).normalized() if ahead.slide(n).length() > 0.05 else (Basis(turn) * Vector3.FORWARD).slide(n).normalized()

	var size := int(-_front < PISTOL)
	var rise := maxf(0.0, maxf(_floor[1], _floor[2]) - _floor[0]) if _near else 0.0      # on a stair the next step counts
	var up := smoothstep(LIFT.x, LIFT.y, (soon if falling else height) - rise)
	var hip := _ground.distance_to(hips) if _near else _hip_rest
	_drop = lerpf(_drop, clampf((_hips - hip) / dt, 0.0, 8.0) if _hips >= 0.0 else 0.0, 0.3)
	_hips = hip
	var sunk := (hip - _drop * FORESEE_HIPS) / _hip_rest
	if falling:
		up *= smoothstep(0.45, 0.8, sunk)      # his legs give way: the gun comes level before the hand is down
	var flat := 1.0 - up
	_along_t -= dt
	if up > 0.95:
		_along = Vector3.ZERO
	elif _near and flat > 0.3 and chest < 0.5 and _along_t <= 0.0 and _rise(e, wrist, ahead if _along == Vector3.ZERO else _along) > STEP:
		_along = _choose(e, wrist, ahead, n)
		_along_t = 0.25
	if _along != Vector3.ZERO:
		ahead = ahead.rotated(n, ahead.signed_angle_to(_along, n) * smoothstep(0.0, 0.5, flat) * (1.0 - smoothstep(0.0, 1.0, chest)))
	var right := ahead.cross(n)
	var down := minf(DOWN[size], asin(clampf((soon - CLEAR) / -_front, 0.0, 1.0))) * up if not rising else 0.0
	var goal := _aimed(ahead * cos(OUT) + right * sin(OUT), n, -down, lerpf(LEAN, PI * 0.47, flat))
	var share := 1.0      # of this rule against the normal grip
	if rising:
		# From the floor straight to the chest, as soon as the hand is free of his weight. It never hangs in between.
		var tilt := rad_to_deg(trunk.y.angle_to(n))
		var free := up * (0.65 * smoothstep(KNEE.x, KNEE.y, hip / _hip_rest) + 0.35 * (1.0 - smoothstep(UPRIGHT.x, UPRIGHT.y, tilt)))
		chest = move_toward(chest, free, dt / TO_CHEST)
	elif falling:
		chest = move_toward(chest, 0.0, dt / TO_CHEST)
	else:
		share = e.after.loose()
		chest = move_toward(chest, 1.0, dt / TO_CHEST)
	var eased := smoothstep(0.0, 1.0, chest)
	if eased > 0.0 and share > 0.0:
		goal = goal.slerp(_aimed(ahead * cos(ACROSS) - right * sin(ACROSS), n, -LOW_READY[size], deg_to_rad(4.0)), eased)
	if share < 1.0:
		goal = _held(e).slerp(goal, share)
	if falling:
		var loose := smoothstep(1.15, 1.5, hip - _drop * FORESEE_HIPS) if _near else 1.0      # he comes level before he lands
		if loose > 0.0:
			var arm := (e.physical.by_name["RightForeArm"] as PhysicalBone3D).global_basis * e._fall_grip.basis
			goal = goal.slerp(arm.get_rotation_quaternion(), loose)
	if share > 0.3:
		goal = _clear_wall(e, wrist, _clear_body(e, wrist, goal, flat))
	if _near and _tread != Vector3.ZERO and flat > 0.0:
		# Keep the long axis along the tread as the hand descends past a riser.
		var across := _aimed(_tread, Vector3.UP, 0.0, PI * 0.47)
		goal = goal.slerp(across, smoothstep(0.0, 0.65, flat))
	if _near:
		goal = _clear_floor(wrist - n * (height - soon), goal, e.look._trigger_offset, 3.0, _floor_goal)[0]
	_goal = goal

	var gap := goal * turn.inverse()
	if gap.w < 0.0:
		gap = -gap
	var off := gap.get_axis() * gap.get_angle() if gap.get_angle() > 0.0005 else Vector3.ZERO
	var pace: Array = RISING if rising else STANDING
	if falling:
		pace = STAGGER if sunk > 0.6 else FALLING if height > 0.2 or hip > 0.3 * _hip_rest or _sink > 0.8 or _drop > 0.8 else LYING
	_own = _own + dt if share <= 0.0 else 0.0
	var rate: float = pace[1] + 40.0 * _own      # at the end nothing may stay behind the aim
	var most := minf(deg_to_rad(pace[0]), TIP[0 if falling else 1] / maxf(-_front, _back)) * (1.0 + minf(2.0 * _own, 1.0))
	spin = ((spin + off * rate * rate * dt) / (1.0 + 2.0 * rate * dt + rate * rate * dt * dt)).limit_length(most)
	var was := turn
	if spin.length() > 0.0005:
		turn = (Quaternion(spin.normalized(), spin.length() * dt) * turn).normalized()
	if not falling:
		wrist = _raise(e, wrist, eased * share)
	var out := [turn, 0.0]
	if _near:
		# Both together, the arm and the push of the floor, stay below one top speed.
		var grip: Vector3 = e.look._trigger_offset
		var way_floor: Array[float] = [_floor[0], maxf(_floor[1], _floor_goal[1]), _floor[2]]      # the muzzle is up before it swings over the next step
		var push := (PUSHED + _sink) / maxf(-_front, _back) * dt
		var cleared: Quaternion = _clear_floor(wrist, turn, grip, push, way_floor)[0]
		var much := was.angle_to(cleared)
		var top := maxf(most * dt, push)
		out = _clear_floor(wrist, was.slerp(cleared, top / much) if much > top else cleared, grip, 0.0, way_floor)
		if _tread != Vector3.ZERO:
			# The line between the end heights misses vertical risers. Sample
			# the actual outline after rotation instead of lifting both ends.
			out[1] = 0.0
			for corner in e._gun_hull:
				var p: Vector3 = wrist + out[0] * (corner + grip)
				var hit := e.physical._ray(p + Vector3.UP * 0.45, Vector3.DOWN, 0.46)
				if not hit.is_empty():
					out[1] = maxf(out[1], hit.position.y - p.y + 0.002)
			if falling and e.physical.simulating:
				# A stock on the step carries part of the arm's weight.
				# Brake the forearm before the wrist sinks below the grip.
				var arm := e.physical.by_name["RightForeArm"] as PhysicalBone3D
				var scale := e.local_time.scale
				var clearance := maxf(out[1], 0.13 - height)
				if clearance > 0.0:
					var target := minf(1.7, clearance * 22.0) * scale
					var speed := arm.linear_velocity
					speed.y = maxf(speed.y, move_toward(speed.y, target, 65.0 * dt * scale))
					arm.linear_velocity = speed
	turn = out[0]
	lift = move_toward(lift, out[1], dt * (1.5 if falling else 0.6)) if out[1] < lift else out[1]
	_follow(e, wrist, falling)
	_grasp(e, falling)
	if not falling:
		_support(e, dt, rising, hip, share)
	if not falling and not rising and share <= 0.0 and not e.after.live and off.length() < 0.03 and lift < 0.002:
		live = false

static func _aimed(dir: Vector3, n: Vector3, pitch: float, roll: float) -> Quaternion:
	var way := (dir * cos(pitch) + n * sin(pitch)).normalized()
	return (Basis(way, roll * -1.0) * Basis.looking_at(way, n)).get_rotation_quaternion()

## What the pose of this frame wants.
func _held(e: Rifleman) -> Quaternion:
	if e._grip_fitted:
		return (e.global_basis * e._grip_frame).get_rotation_quaternion()
	var sk := e.skeleton
	var axis := sk.global_basis * (sk.get_bone_global_pose(e._left_hand).origin - sk.get_bone_global_pose(e._right_hand).origin)
	if axis.length_squared() < 0.001:
		return turn
	return Basis.looking_at(axis, Vector3.RIGHT if absf(axis.normalized().y) > 0.98 else Vector3.UP).get_rotation_quaternion()

func _feel_floor(e: Rifleman, wrist: Vector3, hips: Vector3) -> void:
	if _tick % 2 == 0 and _near and _tread == Vector3.ZERO:
		return
	var top := maxf(wrist.y, hips.y) + 0.1
	var hit := e.physical._ray(Vector3(wrist.x, top, wrist.z), Vector3.DOWN, 2.2)
	_near = not hit.is_empty() and (hit["normal"] as Vector3).y > 0.5
	if not _near:
		return
	_ground = Plane(hit["normal"], hit["position"])
	var here: float = hit["position"].y
	_floor[0] = here
	_ends(e, wrist, turn, top, _floor)
	if _tread == Vector3.ZERO and absf(_floor[1] - _floor[2]) > STEP and _ground.normal.y > 0.98:
		var slope := Vector3.ZERO
		for axis in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var sample := e.physical._ray(wrist + axis * 0.32 + Vector3.UP * 0.6, Vector3.DOWN, 2.8)
			if not sample.is_empty() and absf(sample.position.y - here) < 0.5:
				slope += axis * (sample.position.y - here)
		if slope.length() > STEP:
			_tread = slope.cross(Vector3.UP).normalized()
			if _tread.dot(turn * Vector3.FORWARD) < 0.0:
				_tread = -_tread
	_floor_goal.assign(_floor)
	if turn.angle_to(_goal) > 0.1 and _ground.distance_to(wrist) < 0.8:
		_ends(e, wrist, _goal, top, _floor_goal)

func _ends(e: Rifleman, wrist: Vector3, q: Quaternion, top: float, into: Array[float]) -> void:
	for k in 2:
		var end := wrist + q * Vector3(0, 0, [_front, _back][k])
		var hit := e.physical._ray(Vector3(end.x, top, end.z), Vector3.DOWN, 2.2)
		into[k + 1] = hit["position"].y if not hit.is_empty() and absf(hit["position"].y - into[0]) < 0.6 else into[0]

## m the floor at the muzzle or at the butt is higher than under the hand, if the gun lay that way.
func _rise(e: Rifleman, wrist: Vector3, way: Vector3) -> float:
	var most := 0.0
	for far: float in [-_front, -_back]:
		var end := wrist + way * far
		var hit := e.physical._ray(Vector3(end.x, wrist.y + 0.5, end.z), Vector3.DOWN, 1.2)
		if not hit.is_empty():
			most = maxf(most, (hit["position"] as Vector3).y - _floor[0])
	return most

## Where it can lie flat with the smallest turn from where it is now.
func _choose(e: Rifleman, wrist: Vector3, ahead: Vector3, n: Vector3) -> Vector3:
	var now := (Basis(turn) * Vector3.FORWARD).slide(n)
	now = now.normalized() if now.length() > 0.2 else ahead
	var best := ahead
	var least := INF
	for k: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.0, -2.0]:
		var way := now.rotated(n, k)
		var cost := maxf(0.0, _rise(e, wrist, way) - 0.02) * 12.0 + absf(k) * 0.25 + way.angle_to(ahead) * 0.1
		if cost < least:
			least = cost
			best = way
	return best

## Floor under a point of the gun. On a stair the step counts, or the line over the steps where that is higher.
func _under(z: float, ground: Array[float]) -> float:
	var far := clampf(z / _front, 0.0, 1.0) if z < 0.0 else clampf(z / maxf(_back, 0.01), 0.0, 1.0)
	var end := ground[1 if z < 0.0 else 2]
	return maxf(lerpf(ground[0], end, far), end if far > 0.5 else ground[0])

## [turn that brings every corner out of the floor, m that are still missing then]
func _clear_floor(wrist: Vector3, q: Quaternion, grip: Vector3, budget: float, ground: Array[float]) -> Array:
	var missing := 0.0
	for pass_i in 4:
		var worst := 0.0
		var arm := Vector3.ZERO
		missing = 0.0
		for c in _corners:
			var a := q * (grip + c)
			var deep := _under(c.z, ground) - wrist.y - a.y
			missing = maxf(missing, deep)
			if deep > worst and a.length() > 0.12 and a.slide(Vector3.UP).length() > 0.01:
				worst = deep
				arm = a
		if worst < 0.004 or pass_i == 3 or budget <= 0.0:
			break
		var angle := minf(minf(worst / arm.slide(Vector3.UP).length(), 0.5), budget)
		budget -= angle
		q = Quaternion(arm.cross(Vector3.UP).normalized(), angle) * q
	return [q.normalized(), missing]

func _clear_wall(e: Rifleman, wrist: Vector3, q: Quaternion) -> Quaternion:
	var tip := q * Vector3(0, 0, _front)
	var hit := e.physical._ray(wrist, tip.normalized(), tip.length())
	if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.5:
		return q
	var out: Vector3 = hit["normal"]
	var deep := out.dot((hit["position"] as Vector3) - wrist - tip) + 0.03
	var axis := tip.cross(out)
	if axis.length() < 0.02 * tip.length():
		axis = tip.cross(_ground.normal)      # straight into it: along the wall
	return Quaternion(axis.normalized(), clampf(deep / tip.length(), 0.0, 1.2)) * q

## Trunk and legs as capsules, the gun as a line.
func _clear_body(e: Rifleman, wrist: Vector3, q: Quaternion, flat: float) -> Quaternion:
	for part: Array in BODY:
		if e.physical.gone.has(part[0]):
			continue
		var a := wrist + q * Vector3(0, 0, _front)
		var b := wrist + q * Vector3(0, 0, _back)
		var near := Geometry3D.get_closest_points_between_segments(a, b, _at(e, part[0]), _at(e, part[1]))
		var away := near[0] - near[1]
		var deep: float = part[2] + THICK - away.length()
		var arm := near[0] - wrist
		if deep <= 0.0 or arm.length() < 0.12:
			continue
		away -= _ground.normal * away.dot(_ground.normal) * flat      # along the floor, not up from it
		if away.length() < 0.01:
			away = arm.cross(_ground.normal)
		var axis := arm.cross(away)
		if axis.length_squared() > 1e-8:
			q = Quaternion(axis.normalized(), minf(deep / arm.length(), 0.6)) * q
	return q

## The trigger arm brings the gun to the shoulder. Returns the wrist.
func _raise(e: Rifleman, wrist: Vector3, much: float) -> Vector3:
	if much < 0.001:
		return wrist
	var sk := e.skeleton
	var frame := sk.global_basis.orthonormalized().inverse() * Basis(turn)
	var shoulder := sk.get_bone_global_pose(e.look._trigger_arm.x).origin
	var goal := shoulder + frame * (Vector3(0.008, -0.115, -e._stock_reach) - e.look._trigger_offset)
	var from := sk.get_bone_global_pose(_hand)
	e.look._reach(e.look._trigger_arm, from.origin.lerp(goal, much), from.basis.orthonormalized())
	return _wrist_now(e)

## Where the floor lifts the gun, the hand comes along: the arm bends, or (its bones belong to the physics) the wrist gives a little.
func _follow(e: Rifleman, wrist: Vector3, falling: bool) -> void:
	var sk := e.skeleton
	if falling:
		var fore := (e.physical.by_name["RightForeArm"] as PhysicalBone3D).global_basis.orthonormalized()
		# A braced grip can roll in the palm by half a hand width. Share
		# contact displacement with the wrist instead of stretching the arm.
		var palm := minf(lift * 0.5, 0.06) if _tread != Vector3.ZERO else 0.0
		sk.set_bone_pose_position(_hand, _wrist + fore.transposed() * Vector3.UP * (lift - palm))
		return
	sk.set_bone_pose_position(_hand, _wrist)
	if lift > 0.002:
		e.look._reach(e.look._trigger_arm, sk.to_local(wrist + Vector3.UP * lift), sk.get_bone_global_pose(_hand).basis.orthonormalized())

## The hand turns with the gun as far as a wrist can.
func _grasp(e: Rifleman, falling: bool) -> void:
	var sk := e.skeleton
	var fore := (e.physical.by_name["RightForeArm"] as PhysicalBone3D).global_basis.orthonormalized() if falling \
			else (sk.global_basis * sk.get_bone_global_pose(_fore).basis).orthonormalized()
	var want := (fore.transposed() * Basis(turn) * e.look._trigger_wrist).get_rotation_quaternion()
	var rest := sk.get_bone_rest(_hand).basis.get_rotation_quaternion()
	var bend := rest.angle_to(want)
	sk.set_bone_pose_rotation(_hand, want if bend < 1.5 or not falling else rest.slerp(want, 1.5 / bend))

func _support(e: Rifleman, dt: float, rising: bool, hip: float, share: float) -> void:
	var look := e.look
	var sk := e.skeleton
	var busy := look.dangling or look.brace != Vector3.ZERO or e._throw_t > 0.0 or look.holding
	if not rising:
		var hurt := e.hit_react.pose[e.hit_react.L_ARM]
		busy = busy or hurt.x + hurt.y > 0.05
	var from := sk.get_bone_global_pose(look._support_arm.z)
	var free := not rising or not _near or _ground.distance_to(sk.to_global(from.origin)) > 0.22 and hip > _hip_rest * float(CATCH[int(e._last_clip == &"getup_front")])
	second = move_toward(second, 1.0 if not busy and free and chest > 0.5 else 0.0, dt / TO_FOREND)
	if second <= 0.0:
		return
	var frame := sk.global_basis.orthonormalized().inverse() * Basis(turn)
	var grip := sk.to_local(_wrist_now(e)) + frame * look._trigger_offset
	var palm := grip + frame * (Vector3(0, 0.03, -e._support_reach) - look._support_offset)
	var much := smoothstep(0.0, 1.0, second)
	look._reach(look._support_arm, from.origin.lerp(palm, much), from.basis.orthonormalized().slerp((frame * look._support_wrist).orthonormalized(), much))
