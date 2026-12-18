class_name EnemyFootIK
extends RefCounted
## Foot placement on slopes and stairs plus foot locking during stance and turning. Analytic two-bone IK on the Mixamo legs
## (UpLeg -> Leg -> Foot) applied after the animation pose: the planted foot is moved to the ground under it, the pelvis
## drops so the lower leg can still reach, the foot sole tilts to the ground normal. While the body turns on the spot the
## foot is pinned in the world instead of sliding with the hips. Pure helper `solve_knee` is unit tested.

const P := "mixamorig_"
const MAX_STEP := 0.32       ## m the foot may be raised or lowered
const PLANT_H := 0.1         ## foot height above the body floor that counts as planted (full weight)
const LIFT_H := 0.3          ## above this the foot follows the animation (swing phase)
const PIN_RADIUS := 0.14     ## m of horizontal correction before the foot follows the stride

var skeleton: Skeleton3D
var body: Node3D
var legs: Array = []         ## [{up, knee, foot, dy, lock, locked, w}]
var hips := -1
var pelvis := 0.0            ## smoothed pelvis drop (world metres, <= 0)
var last_drop := 0.0
var locked_feet := 0
var _last_body := Vector3.ZERO

func setup(sk: Skeleton3D, owner_body: Node3D) -> void:
	skeleton = sk
	body = owner_body
	hips = sk.find_bone(P + "Hips")
	for side in ["Left", "Right"]:
		var up := sk.find_bone(P + side + "UpLeg")
		var knee := sk.find_bone(P + side + "Leg")
		var foot := sk.find_bone(P + side + "Foot")
		if up >= 0 and knee >= 0 and foot >= 0:
			legs.append({"up": up, "knee": knee, "foot": foot, "dy": 0.0, "lock": Vector3.ZERO, "locked": false, "w": 0.0,
					"normal": Vector3.UP, "previous": Vector3.ZERO, "toe": sk.find_bone(P + side + "ToeBase")})

## Knee position of a two-bone chain: hip `h`, current knee `k`, ankle target `t`, bone lengths l1 (hip-knee), l2 (knee-ankle).
## The knee stays on the side it already bends to. Out-of-reach targets are clamped to a straight leg.
static func solve_knee(h: Vector3, k: Vector3, t: Vector3, l1: float, l2: float) -> Vector3:
	var to := t - h
	var d := clampf(to.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	if to.length() < 0.0001:
		return k
	var dir := to.normalized()
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var hgt := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var pole := (k - h) - dir * (k - h).dot(dir)
	pole = pole.normalized() if pole.length() > 0.0001 else dir.cross(Vector3.RIGHT).normalized()
	return h + dir * a + pole * hgt

func rebase_world(d: Vector3) -> void:
	_last_body -= d
	for leg in legs:
		leg["previous"] -= d
		leg["lock"] -= d

func _world(local: Vector3) -> Vector3:
	return skeleton.to_global(local)

func _gp(bone: int) -> Vector3:
	return skeleton.get_bone_global_pose(bone).origin

## Run after the animation advanced. `ground_y` = floor height of the body origin, `turning` = turning on the spot,
## `moving` = walking/running. Briefly brace both planted feet when a hit arrests a stride.
func apply(dt: float, ground_y: float, turning: bool, moving: bool, enabled: bool, bracing := false, limp := 0.0) -> void:
	if legs.is_empty() or skeleton == null:
		return
	var space := skeleton.get_world_3d().direct_space_state
	var inv := skeleton.global_basis.inverse()
	var targets: Array = []
	var lowest := 0.0
	locked_feet = 0
	var travel := body.global_position - _last_body
	travel.y = 0.0
	_last_body = body.global_position
	for leg in legs:
		var a_w := _world(_gp(leg["foot"]))
		var rel := a_w.y - ground_y
		var weight := 1.0 - smoothstep(PLANT_H, LIFT_H, rel)
		var dy := 0.0
		var normal := Vector3.UP
		if enabled:
			var q := PhysicsRayQueryParameters3D.create(a_w + Vector3(0, 0.6, 0), a_w + Vector3(0, -0.9, 0), 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				dy = clampf(hit["position"].y - ground_y, -MAX_STEP, MAX_STEP)
				normal = hit["normal"]
		leg["dy"] = lerpf(leg["dy"], dy * weight, 1.0 - exp(-14.0 * dt))
		leg["normal"] = (leg["normal"] as Vector3).lerp(normal, 1.0 - exp(-10.0 * dt)).normalized()
		leg["w"] = weight
		var tgt := a_w + Vector3(0, leg["dy"], 0)
		# A low boot can still be swinging forward. Pin only as it brakes against the floor.
		# Pin the ball of the foot so the ankle can roll through toe-off and pivot while turning.
		var contact := _world(_gp(leg["toe"])) if leg["toe"] >= 0 else a_w
		var swing: Vector3 = contact - leg["previous"]
		leg["previous"] = contact
		var planted := turning or bracing or (moving and swing.dot(travel) < travel.length_squared() * 0.5)
		if enabled and weight > 0.32 and (leg["locked"] or (planted and weight > 0.72)):
			if not leg["locked"]:
				leg["locked"] = true
				leg["lock"] = contact
			# Limit the correction instead of snapping to the animation at the old release distance.
			var offset: Vector3 = leg["lock"] - contact
			offset.y = 0.0
			offset = offset.limit_length(PIN_RADIUS)
			if not moving and not turning and not bracing:
				# Ease out the last correction when coming to rest, even if the boot never lifts.
				offset *= exp(-22.0 * dt)
				leg["locked"] = offset.length_squared() > 0.004 * 0.004
			leg["lock"] = contact + offset
			tgt += offset * smoothstep(0.32, 0.72, weight)
			if leg["locked"]:
				locked_feet += 1
		else:
			leg["locked"] = false
		targets.append(tgt)
		lowest = minf(lowest, leg["dy"])
	last_drop = lowest
	pelvis = lerpf(pelvis, minf(lowest, 0.0) if enabled else 0.0, 1.0 - exp(-10.0 * dt))
	var drop := Vector3(0, pelvis, 0)
	if enabled and not is_zero_approx(limp) and legs.size() == 2:
		# Use the actual swing phase. A loaded injured leg buckles and the
		# weight shifts to the healthy side. Keep planted feet on their targets.
		var hurt := 0 if limp < 0.0 else 1
		var ankle: Vector3 = targets[hurt]
		var healthy: Vector3 = targets[1 - hurt]
		var load_weight := smoothstep(-0.035, 0.09, healthy.y - ankle.y) if moving else 0.55
		drop -= body.global_basis.x * limp * (0.014 + 0.022 * load_weight)
		drop.y -= absf(limp) * (0.009 + 0.048 * load_weight)
		if moving and not legs[hurt]["locked"]:
			var swing := smoothstep(0.02, 0.11, ankle.y - healthy.y)
			var stride := (ankle - body.global_position).slide(Vector3.UP)
			targets[hurt] = ankle - stride.limit_length(0.085) * absf(limp) * swing
	if drop.length_squared() > 0.00000025 and hips >= 0:
		var shift := inv * drop
		skeleton.set_bone_pose_position(hips, skeleton.get_bone_pose_position(hips) + shift)
	for i in legs.size():
		var leg: Dictionary = legs[i]
		if not enabled and not leg["locked"]:
			continue
		_solve_leg(leg, targets[i])

func _solve_leg(leg: Dictionary, target_world: Vector3) -> void:
	var up: int = leg["up"]
	var knee: int = leg["knee"]
	var foot: int = leg["foot"]
	var h := _gp(up)
	var k := _gp(knee)
	var a := _gp(foot)
	var t := skeleton.to_local(target_world)
	if (t - a).length() < 0.004:
		return
	var l1 := (k - h).length()
	var l2 := (a - k).length()
	var sole := skeleton.get_bone_global_pose(foot).basis.orthonormalized()
	var nk := solve_knee(h, k, t, l1, l2)
	# upper leg: swing the thigh so the knee lands on nk
	_swing(up, k - h, nk - h)
	# lower leg: swing the shin so the ankle lands on the (clamped) target
	var k2 := _gp(knee)
	var a2 := _gp(foot)
	var reach := (t - k2)
	reach = reach.normalized() * minf(reach.length(), l2)
	_swing(knee, a2 - k2, reach)
	# Keep the animated sole angle. Bending the shin alone would drive the toe through the floor.
	var shin := skeleton.get_bone_global_pose(knee).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(foot, (shin.transposed() * sole).get_rotation_quaternion())
	# sole follows the ground normal, a little
	var n := leg["normal"] as Vector3
	if n.dot(Vector3.UP) < 0.995:
		var ns := skeleton.global_basis.inverse() * n
		var us := (skeleton.global_basis.inverse() * Vector3.UP).normalized()
		var q := Quaternion(us, ns.normalized())
		var axis := q.get_axis()
		if axis.is_finite():
			EnemyLook.rotate_bone(skeleton, foot, axis, q.get_angle() * 0.8 * float(leg["w"]))

## Rotate bone so the vector `from` (skeleton space) points along `to`.
func _swing(bone: int, from: Vector3, to: Vector3) -> void:
	if from.length() < 0.0001 or to.length() < 0.0001:
		return
	var q := Quaternion(from.normalized(), to.normalized())
	var axis := q.get_axis()
	if not axis.is_finite() or q.get_angle() < 0.0005:
		return
	EnemyLook.rotate_bone(skeleton, bone, axis, q.get_angle())
