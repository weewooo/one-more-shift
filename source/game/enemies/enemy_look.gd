class_name EnemyLook
extends RefCounted
## Procedural upper-body layer applied on top of the animation each tick: look-at IK (head leads, neck and spine follow,
## the body turns last), a surprised flinch + head snap, additive per-zone hit reactions (damped springs) and the knife
## stab. Angles are radians about body axes (yaw = up, pitch = body right, positive pitch looks up, roll = body forward).
## All time comes from the owner's dt (LocalTime scaled), never Engine.time_scale.

const P := "mixamorig_"
const YAW_LIMIT := 1.3            ## total head+neck+spine yaw the layer may add
const PITCH_LIMIT := 0.55
const HEAD_SPEED := 16.0          ## 1/s: how fast the head chases its target (much quicker than the body turn)
const SPRING_K := 140.0
const SPRING_C := 15.0
## region -> [[bone, weight], ...]
const REGIONS := {
	&"head": [["Neck", 0.4], ["Head", 0.6]],
	&"torso": [["Spine", 0.4], ["Spine2", 0.6]],
	&"l_arm": [["LeftArm", 1.0]],
	&"r_arm": [["RightArm", 1.0]],
	&"hips": [["Hips", 1.0]],
}
## look split over the chain
const LOOK_CHAIN := [["Spine", 0.18], ["Spine2", 0.22], ["Neck", 0.25], ["Head", 0.35]]

var skeleton: Skeleton3D
var body: Node3D
var yaw := 0.0
var pitch := 0.0
var _spring := {}      ## region -> Vector3 (pitch, yaw, roll) displacement
var _vel := {}
var _bones := {}
var _snap := 0.0       ## extra head yaw kick that decays (surprise)
var _swinging := false ## any hit spring away from rest
# Finger joints are measured from the two rigs' aim poses, in the weapon frame.
# Preserve the cupped hand shape when a flinch pulls one elbow out of line.
var _trigger_arm: Vector3i
var _support_arm: Vector3i
var _trigger_wrist := Basis(Vector3(0, 0.978, 0.21), Vector3(0, 0.21, -0.978), Vector3.LEFT).orthonormalized()
# Cup the fore-end from below. The wrist rises behind the knuckles while
# the fingertips curl around the outer face, preserving both grip anchors.
var _support_wrist := Basis(Vector3(0.50, -0.07, 0.86), Vector3(0.86, -0.065, -0.50), Vector3(0.09, 0.99, 0.03)).orthonormalized()
var _trigger_offset: Vector3
var _support_offset: Vector3
var _leg_side := 0.0
var _leg_age := 3.0
var _guard_age := 1.2
var _guard_done := false
var holding := false          ## a serious wound keeps the free hand on it between bursts
var lame := 0.0               ## lasting limp, -1 left .. 1 right
var brace := Vector3.ZERO     ## shield handle in the body frame, zero = both hands on the gun
var dangling := false         ## the left arm hangs, the gun is held one-handed
var _wound_xy := Vector2.ZERO

func _arm_joints(side: String) -> Vector3i:
	return Vector3i(skeleton.find_bone(P + side + "Arm"), skeleton.find_bone(P + side + "ForeArm"),
			skeleton.find_bone(P + side + "Hand"))

func _swing_arm(joint: int, from: Vector3, to: Vector3) -> void:
	var axis := from.cross(to)
	if axis.length_squared() > 1e-12:
		rotate_bone(skeleton, joint, axis.normalized(), from.angle_to(to))

## Two rigid segments rotate towards the wrist without moving or scaling any bone.
func _reach(joints: Vector3i, target: Vector3, wrist: Basis) -> void:
	var shoulder := skeleton.get_bone_global_pose(joints.x).origin
	var elbow := skeleton.get_bone_global_pose(joints.y).origin
	var hand := skeleton.get_bone_global_pose(joints.z).origin
	var pole := elbow
	if joints == _support_arm:
		# Guide only the bend plane. Never lengthen an arm or move the hand target.
		var low := shoulder + _skel_axis(Vector3.DOWN) * 0.24 + _skel_axis(Vector3.LEFT) * 0.055
		pole = elbow.lerp(low, 0.58)
	var joint := EnemyFootIK.solve_knee(shoulder, pole, target, shoulder.distance_to(elbow), elbow.distance_to(hand))
	_swing_arm(joints.x, elbow - shoulder, joint - shoulder)
	elbow = skeleton.get_bone_global_pose(joints.y).origin
	hand = skeleton.get_bone_global_pose(joints.z).origin
	_swing_arm(joints.y, hand - elbow, target - elbow)
	var forearm := skeleton.get_bone_global_pose(joints.y).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(joints.z, (forearm.transposed() * wrist).get_rotation_quaternion())

## Trunk with vest and pouches in chest axes around the Spine2 bone: half widths and centre (x across, z back), measured
## from both soldier bodies by tests/qa_ai_gun_clip.gd.
const TRUNK_HALF := Vector2(0.20, 0.18)
const TRUNK_Z := -0.045
const TRUNK_Y := Vector2(-0.56, 0.2)

## Moves and turns a held gun until no hull point is inside the trunk. Works in any one space: `grip` is the trigger hand,
## `hull` the gun's outline in its own frame. `turn` = share solved by turning about the hand, the rest by pushing it forward.
static func clear_trunk(frame: Basis, grip: Vector3, chest: Vector3, axes: Basis, hull: PackedVector3Array, turn: float) -> Array:
	var ahead := -axes.z
	var inv := axes.transposed()
	for pass_i in 5:
		var worst := 0.003
		var at := Vector3.ZERO
		for h in hull:
			var p := grip + frame * h
			var q := inv * (p - chest)
			if q.y < TRUNK_Y.x or q.y > TRUNK_Y.y:
				continue
			var x := q.x / (TRUNK_HALF.x if q.y < 0.1 else 0.17)
			if absf(x) >= 1.0:
				continue
			var front := TRUNK_Z - TRUNK_HALF.y * sqrt(1.0 - x * x)
			var into := q.z - front
			if into > worst and q.z < 0.3:
				worst = into
				at = p
		if worst <= 0.003:
			break
		var share := turn
		var arm := at - grip
		var axis := arm.cross(ahead)
		if arm.length() < 0.12 or axis.length_squared() < 1e-6:
			share = 0.0
		else:
			frame = Basis(axis.normalized(), minf(0.45, worst * share / arm.length())) * frame
		grip += ahead * worst * (1.0 - share)
	return [frame.orthonormalized(), grip]

## An open-handed hit clip can turn the support arm across the chest. Guide
## the gun out of the vest before solving both wrists, using the struck torso
## rather than the actor's still upright root. Leave firing poses untouched.
func clear_vest(axis: Vector3, aimed: float) -> Vector3:
	var weight := smoothstep(0.035, 0.18, offset(&"torso").length()) * (1.0 - smoothstep(0.1, 0.55, aimed))
	if weight <= 0.0:
		return axis
	var right := skeleton.get_bone_global_pose(_trigger_arm.x).origin - skeleton.get_bone_global_pose(_support_arm.x).origin
	var up := skeleton.get_bone_global_pose(int(_bones["Spine2"])).origin - skeleton.get_bone_global_pose(int(_bones["Spine"])).origin
	var front := (skeleton.global_basis * up.cross(right)).normalized()
	var direction := axis.normalized()
	if front.length_squared() < 0.9 or direction.dot(front) >= 0.56:
		return axis
	var swing := direction.cross(front)
	if swing.length_squared() < 0.00001:
		return axis
	var angle := minf(0.82, direction.angle_to(front) - acos(0.56))
	return direction.rotated(swing.normalized(), angle * weight)

## Fit a different length of pull and fore-end for each model, in skeleton space.
## The torso and aim layers dictate the direction. At low ready the stock drops.
func fit_grip(frame_world: Basis, stock: float, support: float, aimed: float, masked: bool, hull := PackedVector3Array()) -> Basis:
	var frame := skeleton.global_basis.orthonormalized().transposed() * frame_world
	var shoulder := skeleton.get_bone_global_pose(_trigger_arm.x).origin
	var height := lerpf(-0.115, -0.021, aimed) - (0.023 if masked else 0.0)
	var grip := shoulder + frame * Vector3(0.008, height, -stock)
	if not hull.is_empty():
		# The gun goes around the vest, never through it: slung forward at rest, straight ahead when shouldered.
		var clear := clear_trunk(frame, grip, skeleton.get_bone_global_pose(int(_bones["Spine2"])).origin, _chest_axes(), hull, 0.5 * (1.0 - aimed))
		frame = clear[0]
		grip = clear[1]
		frame_world = skeleton.global_basis.orthonormalized() * frame
	_reach(_trigger_arm, grip - frame * _trigger_offset, frame * _trigger_wrist)
	if dangling:
		_hang_arm()
		return frame_world
	if brace != Vector3.ZERO:
		var held := skeleton.get_bone_global_pose(_support_arm.z).basis.orthonormalized()
		_reach(_support_arm, skeleton.to_local(body.to_global(brace)), held)
		return frame_world
	var palm := grip + frame * Vector3(0, 0.03, -support)
	_reach(_support_arm, palm - frame * _support_offset, frame * _support_wrist)
	# The trigger hand and barrel keep the solved aim through a short one-handed burst.
	if aimed >= 0.55 and _guard_age < 1.08 and body is Rifleman:
		var actor := body as Rifleman
		if actor._throw_t <= 0.0 and not actor.physical.pulsing():
			guard_wound(aimed)
	if aimed <= 0.0:
		return frame_world
	# Sight down the barrel. Keep the impact layer's head snap and independent look.
	var head := int(_bones["Head"])
	var rest := skeleton.get_bone_global_rest(head).basis.orthonormalized()
	var current := skeleton.get_bone_global_pose(head).basis.orthonormalized()
	var facing := current * rest.transposed() * _skel_axis(Vector3.FORWARD)
	var axis := facing.cross(-frame.z)
	if axis.length_squared() > 1e-8:
		var w := aimed * (1.0 - smoothstep(0.02, 0.22, offset(&"head").length()))
		var angle := minf(0.36, facing.angle_to(-frame.z)) * w
		rotate_bone(skeleton, int(_bones["Neck"]), axis.normalized(), angle * 0.4)
		rotate_bone(skeleton, head, axis.normalized(), angle * 0.6)
	return frame_world

# Animation changes poses, never the bind direction or bone indices.
var _head := -1
var _neck := -1
var _head_top := -1
var _rest_dir := Vector3.ZERO

func setup(sk: Skeleton3D, owner_body: Node3D) -> void:
	skeleton = sk
	body = owner_body
	_bones.clear()
	_head = sk.find_bone(P + "Head")
	_neck = sk.find_bone(P + "Neck")
	_head_top = sk.find_bone(P + "HeadTop_End")
	if _head >= 0 and _head_top >= 0:
		_rest_dir = (sk.get_bone_global_rest(_head_top).origin - sk.get_bone_global_rest(_head).origin).normalized()
	_trigger_arm = _arm_joints("Right")
	_support_arm = _arm_joints("Left")
	_trigger_offset = _trigger_wrist * skeleton.get_bone_rest(skeleton.find_bone(P + "RightHandMiddle1")).origin
	_support_offset = _support_wrist * skeleton.get_bone_rest(skeleton.find_bone(P + "LeftHandMiddle1")).origin
	for r in REGIONS:
		_spring[r] = Vector3.ZERO
		_vel[r] = Vector3.ZERO
		for pair in REGIONS[r]:
			_cache(pair[0])
	for pair in LOOK_CHAIN:
		_cache(pair[0])

func _cache(nm: String) -> void:
	if not _bones.has(nm):
		_bones[nm] = skeleton.find_bone(P + nm)

## Head/neck tracking: `yaw_err` / `pitch_err` = angle from the body's facing to what it looks at.
func track(dt: float, yaw_err: float, pitch_err: float, active: bool) -> void:
	var ty := clampf(yaw_err, -YAW_LIMIT, YAW_LIMIT) if active else 0.0
	var tp := clampf(pitch_err, -PITCH_LIMIT, PITCH_LIMIT) if active else 0.0
	var k := 1.0 - exp(-HEAD_SPEED * dt)
	yaw = lerpf(yaw, ty, k)
	pitch = lerpf(pitch, tp, k)
	_snap = move_toward(_snap, 0.0, dt * 2.2)

## Startled: torso recoils, head snaps toward `yaw_dir` (+/-1 side the threat is on).
func surprise(yaw_dir: float) -> void:
	_kick(&"torso", Vector3(-0.2, 0.0, 0.0))
	_kick(&"head", Vector3(0.12, 0.0, 0.0))
	_snap = 0.35 * signf(yaw_dir)

## Hit reaction on a region. `local_dir` = direction the shot travelled in the body frame (forward = -Z).
func react(region: StringName, local_dir: Vector3, strength: float) -> void:
	var hard := smoothstep(0.9, 1.8, strength)
	var lift := clampf(local_dir.y, -0.75, 0.75) * strength
	var back := local_dir.z * strength          # shot from the front travels +Z in body frame: lean back
	var side := local_dir.x * strength
	match region:
		&"head":
			_kick(&"head", Vector3(0.5 * back + 0.38 * lift, -0.8 * side, 0.3 * side))
			_kick(&"torso", Vector3((0.2 + 0.14 * hard) * back, -0.16 * hard * side, 0.08 * hard * side))
		&"l_arm":
			_kick(&"l_arm", Vector3(0.32 * back + 0.3 * lift, -0.22 * side, 0.5 * strength + 0.25 * side))
			_kick(&"torso", Vector3(0.1 * back, 0.3 * side, 0.2 * strength))
		&"r_arm":
			_kick(&"r_arm", Vector3(0.32 * back + 0.3 * lift, -0.22 * side, -0.5 * strength + 0.25 * side))
			_kick(&"torso", Vector3(0.1 * back, 0.3 * side, -0.2 * strength))
		&"hips":
			_kick(&"hips", Vector3(0.22 * back, -0.12 * side, 0.18 * side))
			_kick(&"torso", Vector3(-0.15 * back, 0.1 * side, -0.12 * side))
		&"legs":
			var buckle := _leg_side * strength
			_kick(&"hips", Vector3(0.2 * strength + 0.1 * back, 0.13 * buckle * local_dir.z, 0.2 * side + 0.18 * buckle))
			_kick(&"torso", Vector3(-0.15 * strength, 0.0, -0.13 * buckle))
		_:
			# A glancing hit on a rib twists the shoulder on the struck side.
			var lever := _wound_xy if _guard_age < 0.08 else Vector2.ZERO
			_kick(&"torso", Vector3((0.6 + lever.y) * back + 0.28 * lift, -0.6 * side - 2.4 * lever.x * back, 0.4 * side))
			var centre := hard * (1.0 - smoothstep(0.03, 0.105, absf(lever.x)))
			_kick(&"head", Vector3((0.3 + 0.16 * centre) * back, -0.13 * centre * side, 0.0))
			_kick(&"hips", Vector3(-0.12 * back, 0.0, 0.1 * side))

## Counter-rotate the pelvis through the same bounded springs as the wound.
## This does not modify the stun, stagger or locomotion timers.
func check_stride(shift: Vector3) -> void:
	if not shift.is_zero_approx():
		_kick(&"hips", -shift)
		_kick(&"torso", shift * 0.6)

## Remember the impact in chest space so the hand follows a moving, rotating torso.
## Pellets in one burst share the same recovery instead of restarting the reach.
func wound(region: StringName, bone: String, point: Vector3) -> void:
	if region == &"legs":
		var side := -1.0 if bone.begins_with("Left") else 1.0
		_leg_age = minf(_leg_age, 0.16) if side == _leg_side and _leg_age < 1.25 else 0.0
		_leg_side = side
	elif _guard_age > 1.08 and (region in [&"torso", &"hips"] or bone == "RightArm"):
		# The free hand can brace the opposite shoulder or the abdomen against the vest.
		var chest := skeleton.get_bone_global_pose(int(_bones["Spine2"])).origin
		var delta := skeleton.to_local(point) - chest
		var axes := _chest_axes()
		_wound_xy = Vector2(clampf(delta.dot(axes.x), -0.105, 0.105), clampf(delta.dot(axes.y), -0.115, 0.085))
		if region == &"hips":
			_wound_xy.y = -0.20
		elif bone == "RightArm":
			_wound_xy = Vector2(0.15, 0.065)
		_guard_age = 0.0

func _chest_axes() -> Basis:
	var across := skeleton.get_bone_global_pose(_trigger_arm.x).origin - skeleton.get_bone_global_pose(_support_arm.x).origin
	var up := skeleton.get_bone_global_pose(int(_bones["Spine2"])).origin - skeleton.get_bone_global_pose(int(_bones["Spine"])).origin
	return Basis(across, up, across.cross(up)).orthonormalized()

func clear_wounds() -> void:
	_leg_age = 3.0
	_guard_age = 1.2
	_leg_side = 0.0

func limp() -> float:
	if not is_zero_approx(lame):
		return lame
	return _leg_side * smoothstep(0.03, 0.16, _leg_age) * (1.0 - smoothstep(1.25, 2.45, _leg_age))

## Keep the free hand on a serious wound. Empty zone = let go.
func hold(zone: StringName, point := Vector3.INF) -> void:
	holding = zone != &""
	if zone == &"torso" and point.is_finite():
		var axes := _chest_axes()
		var delta := skeleton.to_local(point) - skeleton.get_bone_global_pose(int(_bones["Spine2"])).origin
		_wound_xy = Vector2(clampf(delta.dot(axes.x), -0.105, 0.105), clampf(delta.dot(axes.y), -0.20, 0.085))
	if zone == &"r_arm":
		_wound_xy = Vector2(0.15, 0.065)
	elif zone == &"hips":
		_wound_xy = Vector2(0.0, -0.20)

func _guard_weight() -> float:
	return smoothstep(0.135, 0.265, _guard_age) * (1.0 - smoothstep(0.84, 1.08, _guard_age))

func guard_wound(_aimed: float) -> void:
	if _guard_done or _guard_age <= 0.135 or _guard_age >= 1.08:
		return
	_guard_done = true
	var w := _guard_weight()
	var chest := skeleton.get_bone_global_pose(int(_bones["Spine2"])).origin
	var axes := _chest_axes()
	var palm := chest + axes * Vector3(_wound_xy.x, _wound_xy.y, -0.175)
	var hold := Basis(-axes.y, axes.x, axes.z)
	var wrist := skeleton.get_bone_global_pose(_support_arm.z)
	var target := palm - hold.y * 0.078
	_reach(_support_arm, wrist.origin.lerp(target, w), wrist.basis.orthonormalized().slerp(hold, w))

## A useless left arm swings loose beside the hip.
func _hang_arm() -> void:
	var shoulder := skeleton.get_bone_global_pose(_support_arm.x).origin
	var wrist := skeleton.get_bone_global_pose(_support_arm.z).basis.orthonormalized()
	var length := shoulder.distance_to(skeleton.get_bone_global_pose(_support_arm.y).origin) * 1.9
	var down := (_skel_axis(Vector3.DOWN) - _skel_axis(Vector3.RIGHT) * 0.16 + _skel_axis(Vector3.FORWARD) * 0.06).normalized()
	_reach(_support_arm, shoulder + down * length, Basis(Quaternion(wrist.y, down)) * wrist)

## Prone on the elbows: one arm pulls while the other reaches, the legs drag behind. `phase` advances with the distance
## covered, `push` tells which legs still help.
func crawl_pose(foot: EnemyFootIK, phase: float, push: Array) -> void:
	var right := _skel_axis(Vector3.RIGHT)
	var hip := skeleton.to_global(skeleton.get_bone_global_pose(foot.hips).origin)
	var drop := Vector3(0, 0.2 - (hip.y - body.global_position.y), 0)
	skeleton.set_bone_pose_position(foot.hips, skeleton.get_bone_pose_position(foot.hips) + skeleton.global_basis.inverse() * drop)
	rotate_bone(skeleton, foot.hips, right, -1.45)
	rotate_bone(skeleton, foot.hips, _skel_axis(Vector3.UP), 0.10 * sin(phase))
	_rot("Spine", right, 0.22)
	_rot("Spine2", right, 0.20)
	_rot("Spine2", _skel_axis(Vector3.UP), -0.22 * sin(phase))
	_rot("Neck", right, 0.42)
	_rot("Head", right, 0.38)
	for i in foot.legs.size():
		var side := -1.0 if i == 0 else 1.0
		var helps: bool = push[i]
		var bend := maxf(0.0, sin(phase + (PI if i == 0 else 0.0))) * 0.34 if helps else 0.0
		foot._solve_leg(foot.legs[i], body.to_global(Vector3(side * (0.15 + bend * 0.5), 0.10, 0.84 - bend)))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var joints := _support_arm if i == 0 else _trigger_arm
		if i == 0 and dangling:
			continue
		var swing := sin(phase + (0.0 if i == 0 else PI))
		var lift := maxf(0.0, cos(phase + (0.0 if i == 0 else PI))) * 0.13
		var palm := body.to_global(Vector3(side * 0.27, 0.07 + lift, -0.66 - 0.20 * swing))
		var wrist := skeleton.get_bone_global_pose(joints.z).basis.orthonormalized()
		var ahead := (_skel_axis(Vector3.FORWARD) - _skel_axis(Vector3.UP) * 0.15).normalized()
		_reach(joints, skeleton.to_local(palm), Basis(Quaternion(wrist.y, ahead)) * wrist)

## Hold contact through the damage frame, then let the leading hand drop.
## Work in actor space so a bent spine does not point the reach at the floor.
func infected_reach(age: float, remaining: float, rate := 5.2, hand := 1.0,
		role := &"infected", recovery := 1.0) -> void:
	var runner := role == &"infected_runner"
	var heavy := role == &"infected_elite"
	var sway := sin(age * rate)
	var slump := pow(maxf(0.0, sway * hand), 2.0)
	var pull := smoothstep(0.10, 0.36, remaining) * (1.0 - smoothstep(0.65, 1.0, remaining))
	var strike := 1.0 - smoothstep(0.04, 0.31, remaining) if remaining > 0.0 else 1.0 - smoothstep(0.055, 0.32, recovery)
	var right := _skel_axis(Vector3.RIGHT)
	var forward := _skel_axis(Vector3.FORWARD)
	var up := _skel_axis(Vector3.UP)
	_rot("Spine", right, -(0.31 if runner else 0.23) - 0.07 * slump + 0.18 * pull - 0.17 * strike)
	_turn("Spine2", Quaternion(up, hand * (0.12 - 0.52 * pull + 0.32 * strike))
			* Quaternion(forward, hand * (0.09 + 0.085 * slump + 0.16 * pull - 0.15 * strike))
			* Quaternion(right, -0.13 - 0.05 * slump + 0.07 * pull))
	# The head turns about the same axis before the neck leans sideways, as it always did.
	_rot("Neck", right, -0.1 + 0.09 * pull)
	_rot("Head", right, 0.28)
	_rot("Neck", forward, hand * 0.12)
	for joints: Vector3i in [_trigger_arm, _support_arm]:
		var side := 1.0 if joints == _trigger_arm else -1.0
		var lead := side == hand
		var clavicle := skeleton.get_bone_parent(joints.x)
		if clavicle >= 0 and String(skeleton.get_bone_name(clavicle)).ends_with("Shoulder"):
			rotate_bone(skeleton, clavicle, up, side * (0.28 - 0.21 * pull if lead else 0.14))
		var start := skeleton.get_bone_global_pose(joints.x).origin
		var spread := right * side * (0.17 if heavy else 0.09)
		var offset := forward * (0.17 - 0.11 * sway) + spread - up * (0.46 - 0.04 * sway)
		if lead:
			offset = forward * (0.49 - 0.04 * slump) + spread - up * (0.11 + 0.08 * slump)
			if runner:
				offset += forward * (0.09 * sway - 0.08) - up * 0.09
			offset = offset.lerp(right * side * 0.34 + up * 0.30 - forward * 0.08, pull)
			offset = offset.lerp(forward * 0.66 + up * 0.07 - right * side * 0.18, strike)
		var wrist := skeleton.get_bone_global_pose(joints.z).basis.orthonormalized()
		var fingers := (forward * (0.76 if lead else 0.23) - up * 0.48).normalized()
		wrist = Basis(Quaternion(wrist.y, fingers)) * wrist
		_reach(joints, start + offset, wrist)

## Pin the leading palm to the lip, fold one knee through first and absorb
## the landing on both feet. Work in the actor frame for all four wall normals.
func window_pose(foot: EnemyFootIK, lip: Vector3, t: float, lead: float) -> void:
	var fold := smoothstep(0.04, 0.35, t) * (1.0 - smoothstep(0.6, 0.86, t))
	var land := smoothstep(0.77, 0.87, t) * (1.0 - smoothstep(0.87, 1.0, t))
	var right := _skel_axis(Vector3.RIGHT)
	rotate_bone(skeleton, foot.hips, right, -0.52 * fold)
	_rot("Spine", right, -0.54 * fold - 0.32 * land)
	_rot("Spine2", right, -0.29 * fold)
	_rot("Spine2", _skel_axis(Vector3.FORWARD), -lead * fold * 0.29)
	_rot("Neck", right, 0.5 * fold)
	for i in foot.legs.size():
		var side := -1.0 if i == 0 else 1.0
		var lag := 0.095 if side != lead else 0.0
		var tuck := smoothstep(0.18 + lag, 0.4 + lag, t) * (1.0 - smoothstep(0.58 + lag, 0.78 + lag, t))
		var leg: Dictionary = foot.legs[i]
		var ankle := skeleton.get_bone_global_pose(leg.foot).origin
		var toward := 0.36 if side == lead else -0.24
		var desired := body.to_global(Vector3(side * 0.19, 0.72, -toward))
		foot._solve_leg(leg, skeleton.to_global(ankle).lerp(desired, tuck))
		var joints := _trigger_arm if i else _support_arm
		var wrist := skeleton.get_bone_global_pose(joints.z)
		var weight := smoothstep(0.02 + lag, 0.21 + lag, t) * (1.0 - smoothstep(0.5 + lag, 0.78 + lag, t))
		var palm := lip + body.global_basis * Vector3(side * 0.39, 0.08, -0.12)
		_reach(joints, wrist.origin.lerp(skeleton.to_local(palm), weight), wrist.basis.orthonormalized())

## Reach above the opening one arm at a time, brace the palms on the ground,
## then step through on the leading knee. IK targets stay fixed to the hatch
## while the skeleton moves up inside the stationary actor.
func rise_pose(foot: EnemyFootIK, t: float, lead: float, recoil: float) -> void:
	var brace := 1.0 - smoothstep(0.57, 0.96, t)
	var pull := smoothstep(0.12, 0.44, t) * brace
	var right := _skel_axis(Vector3.RIGHT)
	rotate_bone(skeleton, foot.hips, right, -0.22 * pull)
	_rot("Spine", right, -0.26 * brace - 0.43 * pull + 0.21 * recoil)
	_rot("Spine2", right, -0.2 * pull)
	_rot("Spine2", _skel_axis(Vector3.FORWARD), lead * (0.18 * brace - 0.31 * pull))
	_rot("Neck", right, 0.36 * pull + 0.16 * recoil)
	for i in foot.legs.size():
		var side := -1.0 if i == 0 else 1.0
		var lag := 0.0 if side == lead else 0.12
		var joints := _trigger_arm if i else _support_arm
		var wrist := skeleton.get_bone_global_pose(joints.z)
		var reach := smoothstep(lag, 0.12 + lag, t) * (1.0 - smoothstep(0.12 + lag, 0.29 + lag, t))
		var planted := 1.0 - smoothstep(0.46 + lag, 0.81 + lag, t)
		var palm := body.to_global(Vector3(side * 0.33, 0.07 + 0.26 * reach, -0.46 + 0.19 * reach))
		var weight := planted if side == lead else planted * smoothstep(0.02, 0.18, t)
		_reach(joints, wrist.origin.lerp(skeleton.to_local(palm), weight), wrist.basis.orthonormalized())
		var leg: Dictionary = foot.legs[i]
		var step := smoothstep(0.39 + lag, 0.59 + lag, t) * (1.0 - smoothstep(0.80, 1.0, t))
		var ankle := skeleton.to_global(skeleton.get_bone_global_pose(leg.foot).origin)
		var target := body.to_global(Vector3(side * 0.18, 0.10, -0.25 if side == lead else 0.18))
		foot._solve_leg(leg, ankle.lerp(target, step))

## Knife stab: arm swings forward, torso leans into it. `t` 0..1 over the stab.
func stab(t: float) -> void:
	var s := sin(clampf(t, 0.0, 1.0) * PI)
	_swinging = true
	_spring[&"r_arm"] = Vector3(0.9 * s, 0.0, 0.0)
	_spring[&"torso"] = Vector3(-0.28 * s, 0.0, 0.0)

func _kick(region: StringName, impulse: Vector3) -> void:
	# Pellets arriving together must not drive a joint past its natural range.
	_swinging = true
	_vel[region] = ((_vel[region] as Vector3) + impulse * 18.0).limit_length(13.0)

func step(dt: float) -> void:
	_leg_age = minf(3.0, _leg_age + dt)
	_guard_age = minf(1.2, _guard_age + dt)
	if holding:
		_guard_age = clampf(_guard_age, 0.14, 0.6)
	_guard_done = false
	if not _swinging:
		return
	# Exact damped spring solution keeps the same impact and recovery at every animation LOD.
	var decay := SPRING_C * 0.5
	var omega := sqrt(SPRING_K - decay * decay)
	var damping := exp(-decay * dt)
	var c := cos(omega * dt) * damping
	var s := sin(omega * dt) * damping / omega
	var still := true
	for r in _spring:
		var x: Vector3 = _spring[r]
		var v: Vector3 = _vel[r]
		_spring[r] = (x * (c + decay * s) + v * s).limit_length(0.9)
		_vel[r] = v * (c - decay * s) - x * (SPRING_K * s)
		still = still and (_spring[r] as Vector3).length_squared() < 1e-9 and (_vel[r] as Vector3).length_squared() < 1e-9
	if still:
		_swinging = false
		for r in _spring:
			_spring[r] = Vector3.ZERO
			_vel[r] = Vector3.ZERO

func offset(region: StringName) -> Vector3:
	return _spring.get(region, Vector3.ZERO)

func is_active() -> bool:
	if _guard_age < 1.08:
		return true
	if absf(yaw) > 0.002 or absf(pitch) > 0.002 or absf(_snap) > 0.002:
		return true
	if not _swinging:
		return false
	for r in _spring:
		if (_spring[r] as Vector3).length_squared() > 1e-6 or (_vel[r] as Vector3).length_squared() > 1e-6:
			return true
	return false

## Apply on top of the freshly advanced animation pose.
func apply() -> void:
	var up := _skel_axis(Vector3.UP)
	var right := _skel_axis(Vector3.RIGHT)
	var fwd := _skel_axis(Vector3.FORWARD)
	if _guard_age < 1.08:
		var guard := _guard_weight()
		_rot("Spine", right, -0.13 * guard)
		_rot("Spine2", fwd, clampf(_wound_xy.x * 1.55, -0.14, 0.14) * guard)
	# Turns of one bone are joined first: one pose write per bone instead of one per axis, same result.
	if absf(yaw) > 1e-5 or absf(pitch) > 1e-5 or absf(_snap) > 1e-5:
		for pair in LOOK_CHAIN:
			var w: float = pair[1]
			var yw := yaw * w + (_snap if pair[0] == "Head" else 0.0)
			_turn(pair[0], Quaternion(right, pitch * w) * Quaternion(up, yw))
	if not _swinging:
		return
	for r in REGIONS:
		var o: Vector3 = _spring[r]
		if o.length_squared() < 1e-6:
			continue
		for pair in REGIONS[r]:
			var w: float = pair[1]
			_turn(pair[0], Quaternion(fwd, o.z * w) * Quaternion(up, o.y * w) * Quaternion(right, o.x * w))

func _skel_axis(world_local: Vector3) -> Vector3:
	var b := body.global_basis * world_local
	return (skeleton.global_basis.inverse() * b).normalized()

## Rotate a bone by a turn given in skeleton space.
func _turn(nm: String, turn: Quaternion) -> void:
	var bone := int(_bones.get(nm, -1))
	if bone < 0:
		return
	var p := skeleton.get_bone_parent(bone)
	if p >= 0:
		var base := skeleton.get_bone_global_pose(p).basis.get_rotation_quaternion()
		turn = base.inverse() * turn * base
	skeleton.set_bone_pose_rotation(bone, turn * skeleton.get_bone_pose_rotation(bone))

func _rot(nm: String, axis_skel: Vector3, angle: float) -> void:
	if absf(angle) < 1e-5:
		return
	rotate_bone(skeleton, int(_bones.get(nm, -1)), axis_skel, angle)

## Rotate `bone` by `angle` about `axis_skel` (skeleton space), keeping the rest of the chain's local poses.
static func rotate_bone(sk: Skeleton3D, bone: int, axis_skel: Vector3, angle: float) -> void:
	if bone < 0:
		return
	var p := sk.get_bone_parent(bone)
	var pb := sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis.IDENTITY
	var local_axis := (pb.inverse() * axis_skel).normalized()
	sk.set_bone_pose_rotation(bone, Quaternion(local_axis, angle) * sk.get_bone_pose_rotation(bone))

## Hit region of a bone name (without the mixamo prefix).
static func region_of(bone: String) -> StringName:
	if bone.begins_with("Head") or bone.begins_with("Neck"):
		return &"head"
	if bone.begins_with("LeftArm") or bone.begins_with("LeftForeArm") or bone.begins_with("LeftHand"):
		return &"l_arm"
	if bone.begins_with("RightArm") or bone.begins_with("RightForeArm") or bone.begins_with("RightHand"):
		return &"r_arm"
	if bone == "Hips":
		return &"hips"
	if bone.contains("Leg") or bone.contains("Foot"):
		return &"legs"
	return &"torso"

## Aim correction (after the clip, look and hit layers): turns the upper spine so the weapon axis (right hand -> left
## hand, the line the prop is built along) points at `target` (world), and counter-turns the neck so the head keeps
## its own look. `weight` 0..1 fades it in and out; capped at `max_angle` so odd clip poses never twist the torso flat.
## Returns the remaining error in degrees (tests, probes).
func aim_correct(right_hand: int, left_hand: int, target: Vector3, weight: float, max_angle := 0.9) -> float:
	var spine := int(_bones.get("Spine2", -1))
	if spine < 0 or right_hand < 0 or left_hand < 0 or weight <= 0.0:
		return 0.0
	var inv := skeleton.global_transform.affine_inverse()
	var tgt := inv * target
	var err := 0.0
	for pass_i in 2:     # the hands move with the spine: a second pass removes the parallax
		var r := skeleton.get_bone_global_pose(right_hand).origin
		var axis := skeleton.get_bone_global_pose(left_hand).origin - r
		var want := tgt - r
		if axis.length_squared() < 1e-6 or want.length_squared() < 0.01:
			return 0.0
		axis = axis.normalized()
		want = want.normalized()
		err = axis.angle_to(want)
		if err < 0.002:
			break
		var rot_axis := axis.cross(want)
		if rot_axis.length_squared() < 1e-8:
			break
		var angle := minf(err, max_angle) * clampf(weight, 0.0, 1.0)
		if pass_i == 1:
			angle = minf(angle, err * clampf(weight, 0.0, 1.0))
		rot_axis = rot_axis.normalized()
		rotate_bone(skeleton, spine, rot_axis, angle)
		rotate_bone(skeleton, int(_bones.get("Neck", -1)), rot_axis, -angle)
	var r2 := skeleton.get_bone_global_pose(right_hand).origin
	var a2 := (skeleton.get_bone_global_pose(left_hand).origin - r2).normalized()
	return rad_to_deg(a2.angle_to((tgt - r2).normalized()))

## Head level (owner: "the head is inside the body"): the rifle clips pitch the head 40+ degrees onto the chest, so from the
## front it vanishes behind the shoulders. Rotates Neck and Head (same axis, 40/60) so the Head -> HeadTop_End axis never
## leans more than `max_extra_deg` away from its rest direction. Runs last; a live head hit reaction relaxes the limit so
## flinches still read. Returns the lean in degrees after the correction.
func level_head(max_extra_deg := 14.0) -> float:
	if _head < 0 or _neck < 0 or _head_top < 0:
		return 0.0
	var cur := (skeleton.get_bone_global_pose(_head_top).origin - skeleton.get_bone_global_pose(_head).origin).normalized()
	var lean := rad_to_deg(cur.angle_to(_rest_dir))
	var reaction := (_spring[&"head"] as Vector3).length()
	var limit := max_extra_deg + minf(reaction * 40.0, 18.0)   # flinches read, but the head never sinks into the shoulders
	if lean <= limit:
		return lean
	var axis := cur.cross(_rest_dir)
	if axis.length_squared() < 1e-10:
		return lean
	axis = axis.normalized()
	var ang := deg_to_rad(lean - limit)
	rotate_bone(skeleton, _neck, axis, ang * 0.4)
	rotate_bone(skeleton, _head, axis, ang * 0.6)
	return limit
