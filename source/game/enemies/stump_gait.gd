extends RefCounted
## Walking on one foot and a stump (task LIMBS). Runs on the finished pose of a soldier or zombie and replaces legs and hips; arms and
## head stay with the clip. No nodes. Foot gone: he steps onto the stump and sinks to that side. Shin gone: the stump does not
## reach the floor, he hops on the other leg and drags it along. The phase follows the way really travelled, so the sound foot stays put.

const CUT_AT := {WoundModel.Cut.LOWER: 0.20, WoundModel.Cut.FOOT: 0.80}     ## share of the shin that is left (WoundView.CUT_AT)
const HOP_STANCE := 0.62
const STEP_STANCE := 0.60
var phase := 0.0
var weight := 0.0              ## 0..1, how much weight the stump carries now, for tests
var sole := Vector3.ZERO     ## world position the sound ankle was put on
var tip := Vector3.ZERO      ## world position of the end of the stump
var _w := 0.0
var _go := 0.0
var _way := Vector3.FORWARD  ## travel direction in the body's own axes
var _floor := 0.0
var _legs := []              ## [left, right] of {up, knee, foot}
var _hips := -1
var _spine := -1
var _stand := 0.0            ## height of the hips and of the ankle at rest, skeleton space
var _ankle := 0.0
var _sk: Skeleton3D

func setup(sk: Skeleton3D) -> void:
	_sk = sk
	_hips = sk.find_bone(EnemyRig.P + "Hips")
	_spine = sk.find_bone(EnemyRig.P + "Spine")
	for side: String in ["Left", "Right"]:
		_legs.append({"up": sk.find_bone(EnemyRig.P + side + "UpLeg"), "knee": sk.find_bone(EnemyRig.P + side + "Leg"), "foot": sk.find_bone(EnemyRig.P + side + "Foot")})
	_stand = sk.get_bone_global_rest(_hips).origin.y
	_ankle = sk.get_bone_global_rest(_legs[0].foot).origin.y

## After a fall: blend in anew.
func rest() -> void:
	_w = 0.0

## `side` = the missing one, -1 left or 1 right, `cut` a WoundModel.Cut, `local` = velocity in the body's axes (m/s), `body` stands on the floor.
func apply(dt: float, body: CollisionObject3D, side: int, cut: int, local: Vector3, probe: bool) -> void:
	var flat := local.slide(Vector3.UP)
	var speed := flat.length()
	var high := minf(_sk.get_bone_pose_position(_hips).y, _stand * 0.965)
	if high < _stand * 0.72 and speed < 0.2:      # kneeling or still getting up: the clip carries him
		_w = 0.0
		return
	_w = minf(1.0, _w + dt / 0.3)
	_go = move_toward(_go, smoothstep(0.1, 0.5, speed), dt * 5.0)
	if speed > 0.1:
		_way = _way.slerp(flat / speed, 1.0 - exp(-10.0 * dt)).normalized() if _way.dot(flat) > -0.9 * speed else flat / speed
	var hop := cut == WoundModel.Cut.LOWER
	var stride := clampf(speed * 0.40, 0.34, 0.95) if hop else clampf(speed * 0.62, 0.55, 1.25)
	phase = fposmod(phase + speed * dt / stride, 1.0)
	var size := _sk.global_basis.get_scale().y
	var turn := (_sk.global_basis.orthonormalized().inverse() * body.global_basis.orthonormalized())
	var up := Vector3.UP
	var way := turn * _way
	var ahead := turn * Vector3.FORWARD
	var good: Dictionary = _legs[0 if side > 0 else 1]
	var bad: Dictionary = _legs[1 if side > 0 else 0]
	var out := turn * Vector3(side, 0, 0)      # towards the stump
	stride /= size
	if probe:
		var from := body.global_position
		var hit := body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + up * 0.5, from - up * 0.5, 1))
		_floor = lerpf(_floor, (hit.position.y - from.y) / size if not hit.is_empty() else 0.0, 1.0 - exp(-14.0 * dt))

	# where both legs are in their cycle
	var stance := HOP_STANCE if hop else STEP_STANCE
	var along: float
	var lift := 0.0
	if phase < stance:
		along = lerpf(0.5, -0.5, phase / stance)
	else:
		var t := (phase - stance) / (1.0 - stance)
		along = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, t))
		lift = sin(t * PI) * (0.10 if hop else 0.08)
	along *= stride * stance * _go
	lift *= _go
	var q := fposmod(phase - stance + 0.14, 1.0)      # sinks onto the stump and comes up again, both over a quarter of the cycle
	weight = 0.0 if hop else smoothstep(0.0, 0.26, q) * (1.0 - smoothstep(0.34, 0.62, q)) * _go

	# hips: over the sound foot, down onto the stump
	var short := (1.0 - float(CUT_AT.get(cut, 0.8))) * _shin(bad)
	var y := high + _floor
	if hop:
		y += (cos(TAU * (phase - 0.81)) * 0.055 - 0.035) * _go
	else:
		y -= (short + _ankle) * weight
	var hips := _sk.get_bone_pose_position(_hips)
	var shift := -out * (0.055 if hop else 0.045) * (1.0 - weight) + out * 0.03 * weight
	_sk.set_bone_pose_position(_hips, hips.lerp(Vector3(hips.x, y, hips.z) + shift, _w))
	# The trunk works: it drops forward with every landing and swings over the sound leg, or falls to the side of the stump.
	var lean := 0.12 + (0.08 + 0.13 * cos(TAU * (phase - 0.22))) * _go if hop else 0.05 + 0.17 * weight
	var tilt := -0.10 + 0.13 * sin(TAU * phase) * _go if hop else 0.27 * weight - 0.05
	_turn(_spine, up.cross(ahead), lean * _w)
	_turn(_spine, ahead, tilt * side * _w)

	# sound leg
	var base := _sk.get_bone_global_pose(_hips).origin
	var foot := Vector3(base.x, _ankle + _floor + lift, base.z) - out * 0.02 + way * along
	var was := _at(good.foot)
	_chain(good, was.lerp(foot, _w), (_at(good.foot) - _at(good.knee)).length(), ahead)
	var flat_sole := _sk.get_bone_global_rest(good.foot).basis.get_rotation_quaternion()
	var push := lift * 3.0 if along < 0.0 else -lift
	var plan := Quaternion(out, push * -side) * flat_sole
	var shin := _sk.get_bone_global_pose(good.knee).basis.get_rotation_quaternion()
	var now := _sk.get_bone_pose_rotation(good.foot)
	_sk.set_bone_pose_rotation(good.foot, now.slerp(shin.inverse() * plan, _w))
	sole = _sk.to_global(_at(good.foot))

	# stump
	var hip := _at(bad.up)
	var stub := _shin(bad) * float(CUT_AT.get(cut, 0.8))
	var end: Vector3
	if hop:
		var swing := 0.20 + 0.30 * sin(TAU * (phase + 0.05)) * _go
		var knee := hip + (-up * cos(swing) + ahead * sin(swing)) * _thigh(bad)
		end = knee + (-up * 0.55 - ahead * 0.83).normalized() * stub
	else:
		# down where the sound foot flies, dragged after him close to the floor the rest of the time
		var t := fposmod(phase - stance, 1.0) / (1.0 - stance)
		var at := lerpf(0.30, -0.26, t) if t < 1.0 else lerpf(-0.26, 0.30, smoothstep(0.15, 1.0, fposmod(phase, 1.0) / stance))
		end = Vector3(hip.x, _floor + 0.015, hip.z) + way * at * stride * _go + out * 0.03
	var from_ := _at(bad.knee) + (_at(bad.foot) - _at(bad.knee)).normalized() * stub
	_chain(bad, from_.lerp(end, _w), stub, ahead)
	tip = _sk.to_global(_at(bad.knee) + (_at(bad.foot) - _at(bad.knee)).normalized() * stub)

func _at(bone: int) -> Vector3:
	return _sk.get_bone_global_pose(bone).origin

func _thigh(leg: Dictionary) -> float:
	return _sk.get_bone_rest(leg.knee).origin.length()

func _shin(leg: Dictionary) -> float:
	return _sk.get_bone_rest(leg.foot).origin.length()

## Puts the point `below` the knee on `target`. The knee always bends forward.
func _chain(leg: Dictionary, target: Vector3, below: float, ahead: Vector3) -> void:
	var h := _at(leg.up)
	var k := _at(leg.knee)
	var bend := h.lerp(target, 0.5) + ahead * 0.3
	var nk := EnemyFootIK.solve_knee(h, bend, target, (k - h).length(), below)
	_aim(leg.up, k - h, nk - h)
	k = _at(leg.knee)
	_aim(leg.knee, _at(leg.foot) - k, target - k)

func _aim(bone: int, from: Vector3, to: Vector3) -> void:
	if from.length() < 0.0001 or to.length() < 0.0001:
		return
	var q := Quaternion(from.normalized(), to.normalized())
	if q.get_axis().is_finite() and q.get_angle() > 0.0005:
		EnemyLook.rotate_bone(_sk, bone, q.get_axis(), q.get_angle())

func _turn(bone: int, axis: Vector3, angle: float) -> void:
	if bone >= 0 and absf(angle) > 0.0005:
		EnemyLook.rotate_bone(_sk, bone, axis.normalized(), angle)
