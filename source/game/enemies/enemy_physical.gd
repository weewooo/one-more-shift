class_name EnemyPhysical
extends Node
## Ragdoll side of an enemy: a PhysicalBoneSimulator3D generated from the Mixamo skeleton (see EnemyRig). Owns starting and
## stopping the simulation, per-entity time (velocity rescale + gravity follow the owner's LocalTime), flailing, wall/hazard
## impact detection (speed lost along the travel direction, never the floor), settle detection and the getup pose.

signal impact(amount: float, dir: Vector3, point: Vector3, hazard: String)
signal settled()
signal caught()               ## a stumbling body found its balance again

const MAX_ACTIVE := 6          ## bodies with working muscles at a time. The rest keeps the cheap animated reactions.
static var _active: Array[EnemyPhysical] = []

const WATCH := ["Hips", "Spine2", "Head"]
const IMPACT_GAP_TICKS := 12
const CORPSE_LAYER := 1 << 5  ## Weapon rays only. Players and living enemies ignore these bones.
const Corpse := preload("res://game/enemies/corpse_body.gd")
const Joints := preload("res://game/enemies/rag_joints.gd")
const Struggle := preload("res://game/enemies/struggle.gd")
const Strength := preload("res://game/enemies/last_strength.gd")
const LIVING_FRICTION := 2.0      ## Nm in the joints of a thrown or stumbling body
const SUSPEND_GRAVITY := 0.12     ## gravity factor while held by the lash (floats, still arcs)
const SUSPEND_LIN_DAMP := 0.0     ## no braking while held: the lash carry velocity (momentum) is kept through the slow motion

var corpse: Corpse                ## set from death to stop()
var joints := Joints.new()
var _strength: Strength           ## a living fall that is still being caught, see tumble()
var _side := ""
var fight: Struggle                ## a living body with weak muscles after a hit, see sway()
var steady: Struggle               ## the fight he has just won, read by Rifleman._on_caught()
var gait_pose := []                ## what the gait alone wrote last, see gait_motion()
var swayed := false                ## this ragdoll began with sway(): his own feet, not a launch
var sim: PhysicalBoneSimulator3D
var bones: Array[PhysicalBone3D] = []
var by_name := {}
var cfg: EnemyConfig
var lt: LocalTime
var skeleton: Skeleton3D
var simulating := false
var age := 0.0
var grounded := 0.0
var floor_near := false
var allow_settle := true          ## false for corpses (they stay down)
var _prev := {}                   ## watched bone name -> linear velocity last tick
var _last_impact := -100
var _impact_velocity := Vector3.ZERO
var _pin := RID()
var _pin_anchor: PhysicsBody3D
var _pin_bone: PhysicalBone3D
var _bone_pivot := Vector3.ZERO
var _wall_pivot := Vector3.ZERO
var _pin_age := 0.0
var finish_kind := ""
var finish_left := 0.0
var _finish_duration := 0.0
var _flail := 0.0
var _lt_prev := 1.0
var _reeling := false
# Active ragdoll. `soft` = the body reacts to a hit instead of being thrown: it does not count as launched.
var soft := false
var tone := 0.0               ## 0..1 how hard the muscles follow the animated pose
var balance := 0.0            ## s of leg support left
var falls := false            ## the legs lose this one
var down := 0.0               ## s in pain on the floor before getting up
var fall_dir := Vector3.ZERO
var hurt_zone := &""
var gone := {}                ## bones of torn-off limbs, left out when muscles drive the body
var _weak := {}               ## bone -> muscle share while the hit limb is numb
var _balance_len := 1.0
var _struggle := 0.0

func setup(sk: Skeleton3D, config: EnemyConfig, local_time: LocalTime, exclude: Array = []) -> void:
	skeleton = sk
	cfg = config
	lt = local_time
	sim = sk.get_node_or_null("Ragdoll") as PhysicalBoneSimulator3D      # comes with a pooled body (EnemyKit)
	if sim == null:
		sim = EnemyRig.build_ragdoll(sk, self)
	var actor := get_parent() as Rifleman
	if actor != null and actor.damageable != null:
		actor.damageable.died.connect(_begin_finish)
	bones = EnemyRig.bones_of(sim)
	for pb in bones:
		by_name[String(pb.bone_name).trim_prefix(EnemyRig.P)] = pb
		# Hazard sensors can resolve a moving limb before its animated hitbox catches up.
		pb.set_meta(&"hazard_target", get_parent())
		pb.collision_layer = 0
		pb.collision_mask = 0
	for e in exclude:
		if e is CollisionObject3D:
			for pb in bones:
				pb.add_collision_exception_with(e)

## Bone names without prefix, from EnemyTrauma.missing_bones().
func lost(names: Array[String]) -> void:
	for nm in names:
		gone[nm] = true

func start(vel: Vector3, spin := 5.0) -> void:
	if simulating:
		return
	simulating = true
	age = 0.0
	grounded = 0.0
	_prev.clear()
	_lt_prev = lt.scale
	sim.influence = 1.0
	sim.physical_bones_start_simulation()
	joints.build(skeleton, by_name)
	joints.hold(LIVING_FRICTION, LIVING_FRICTION, LIVING_FRICTION)
	for pb in bones:
		pb.collision_layer = EnemyRig.LAYER_RAG
		pb.collision_mask = EnemyRig.MASK_RAG
		pb.gravity_scale = cfg.ragdoll_gravity * lt.scale * lt.scale
		pb.linear_velocity = vel * lt.scale
		pb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spin * lt.scale
		pb.reset_physics_interpolation()

## Speed and turn of every limb within the gait, body standing still: two poses of the animation 1/60 s apart. The drawn pose is put
## back untouched. Runs once, in the tick of a death.
func gait_motion(anim: EnemyAnim) -> Dictionary:
	const STEP := 1.0 / 60.0
	var out := {}
	if anim == null or anim.tree == null or not anim.tree.active:
		return out
	var kept := []
	for b in skeleton.get_bone_count():
		kept.append([skeleton.get_bone_pose_position(b), skeleton.get_bone_pose_rotation(b)])
	var frame := skeleton.global_transform
	anim.advance(0.0)
	gait_pose = []
	for b in skeleton.get_bone_count():
		gait_pose.append([skeleton.get_bone_pose_position(b), skeleton.get_bone_pose_rotation(b)])
	for nm: String in by_name:
		out[nm] = frame * skeleton.get_bone_global_pose((by_name[nm] as PhysicalBone3D).get_bone_id())
	anim.advance(STEP)
	for nm: String in by_name:
		var was: Transform3D = out[nm]
		var now := frame * skeleton.get_bone_global_pose((by_name[nm] as PhysicalBone3D).get_bone_id())
		var turn := (now.basis.orthonormalized() * was.basis.orthonormalized().inverse()).get_rotation_quaternion()
		turn = -turn if turn.w < 0.0 else turn
		var spin := turn.get_axis() * turn.get_angle() / STEP if turn.get_angle() > 0.0005 else Vector3.ZERO
		out[nm] = [((now.origin - was.origin) / STEP).limit_length(9.0), spin.limit_length(14.0)]
	for b in kept.size():
		skeleton.set_bone_pose_position(b, kept[b][0])
		skeleton.set_bone_pose_rotation(b, kept[b][1])
	return out

func carry_on(motion: Dictionary) -> void:
	for nm: String in motion:
		var pb := by_name[nm] as PhysicalBone3D
		pb.linear_velocity += motion[nm][0] * lt.scale
		pb.angular_velocity += motion[nm][1] * lt.scale

## Dead in this tick. Call after start(): pose and speed are those of the living body, or of the flight it was in.
func die(info: Dictionary) -> void:
	allow_settle = false
	soft = false
	var standing := fight if fight != null and not fight.done and fight._giving < 0.0 else null
	if standing == null:
		_drop_balance()
	fight = null
	_strength = null
	tone = 0.0         # muscles that go on working after death are what made bodies dance
	balance = 0.0
	_active.erase(self)
	end_reel()
	corpse = Corpse.new()
	corpse.begin(self, info, standing)

## Free places in the muscle budget. Dead or finished bodies give theirs back.
static func muscle_slot(who: EnemyPhysical) -> bool:
	_active = _active.filter(func(p: Variant) -> bool: return is_instance_valid(p) and p.tone > 0.0 and p.simulating)
	if _active.has(who):
		return true
	if _active.size() >= MAX_ACTIVE:
		return false
	_active.append(who)
	return true

## Would the legs hold? Pure. `force` 0..1, `leg` = the hit limb is a leg, `speed` = running speed m/s at the hit.
static func keeps_balance(force: float, leg: bool, speed: float, sturdiness: float, luck: float) -> bool:
	var load_ := force * 0.75 + (0.28 if leg else 0.0) + clampf((speed - 2.0) * 0.12, 0.0, 0.35) * (1.0 if leg else 0.4)
	return load_ < 0.35 + sturdiness * 0.6 + (luck - 0.5) * 0.25

## A hit takes over the body: momentum is kept, the shove goes in at the struck bone, muscles keep fighting.
func stumble(vel: Vector3, dir: Vector3, force: float, bone: String, fall: bool) -> void:
	start(vel, 0.0)
	joints.hold(14.0, 30.0, 30.0)      # he fights for his balance
	soft = true
	falls = fall
	tone = 0.9
	_balance_len = cfg.balance_time * (lerpf(0.3, 0.6, 1.0 - force) if fall else 1.0)
	balance = _balance_len
	down = cfg.writhe_time * (0.4 + force)
	hurt_zone = EnemyLook.region_of(bone)
	var flat := dir.slide(Vector3.UP).normalized()
	fall_dir = (flat * (0.6 + force) * 2.5 + vel.slide(Vector3.UP)).normalized()
	if fall_dir.is_zero_approx():
		fall_dir = flat
	_weak.clear()
	var struck := by_name.get(bone) as PhysicalBone3D
	if struck != null:
		_weak[bone] = 0.05
		for pair in [["UpLeg", "Leg"], ["Arm", "ForeArm"], ["Leg", "Foot"]]:
			if bone.ends_with(pair[0]):
				_weak[bone.trim_suffix(pair[0]) + pair[1]] = 0.1
	var s := lt.scale
	var push := flat * lerpf(1.2, 4.2, force) * s
	for pb in bones:
		pb.linear_velocity += push * (0.75 if hurt_zone == &"legs" else 1.0)
	if struck != null:
		struck.linear_velocity += dir.normalized() * lerpf(1.5, 5.0, force) * s
	# A chest hit folds the body around the point of impact, a leg hit takes the leg away.
	(by_name["Spine2" if hurt_zone != &"legs" else "Hips"] as PhysicalBone3D).angular_velocity += Vector3.UP.cross(flat) * lerpf(1.0, 5.0, force) * s

func _muscles(delta: float, s: float) -> void:
	var dt := delta * s
	var hips := by_name["Hips"] as PhysicalBone3D
	var floor_hit := _ray(hips.global_position, Vector3.DOWN, 1.35)
	var stand := 0.0
	if soft:
		balance = maxf(0.0, balance - dt)
		stand = smoothstep(0.0, 0.25, balance / maxf(_balance_len, 0.01)) if falls else 1.0
		if falls and balance <= 0.0:
			tone = move_toward(tone, 0.6, dt * 2.5)
		if floor_hit.is_empty():
			# Stepped over an edge: nothing to stand on any more.
			falls = true
			balance = 0.0
			stand = 0.0
			joints.hold(LIVING_FRICTION, LIVING_FRICTION, LIVING_FRICTION)
		elif not falls and hips.global_position.y - floor_hit["position"].y < 0.5:
			falls = true         # sat down hard: that is a fall, not a catch
			balance = 0.0
	for key in _weak:
		_weak[key] = move_toward(_weak[key], 1.0 if not falls else 0.3, dt * 1.6)
	var prone := soft and falls and stand <= 0.05
	var on_floor := prone and floor_near
	_struggle += dt
	var body := skeleton.global_basis.orthonormalized()
	var root := skeleton.get_bone_global_pose(hips.get_bone_id()).origin
	var pain := maxf(0.0, down + cfg.recover_delay - grounded) if on_floor else 0.0
	for pb in bones:
		if on_floor:   # a settled body ignores new velocities until it is woken
			PhysicsServer3D.body_set_state(pb.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)
		var nm := String(pb.bone_name).trim_prefix(EnemyRig.P)
		var w := 0.0 if gone.has(nm) else tone * float(_weak.get(nm, 1.0))
		if w < 0.02:
			continue
		if stand > 0.02 and (nm.ends_with("Leg") or nm.ends_with("Foot")):
			# Steps: the feet keep getting back under the pelvis instead of dragging the body over like a plank.
			var goal := hips.global_position + skeleton.global_basis * (skeleton.get_bone_global_pose(pb.get_bone_id()).origin - root)
			var step := hips.linear_velocity + (goal - pb.global_position) * 14.0 * s
			pb.linear_velocity = pb.linear_velocity.lerp(step, clampf(delta * 26.0 * w * stand, 0.0, 1.0))
		var want := Vector3.ZERO
		if on_floor and nm in ["Hips", "Spine2"]:
			# Rolls from side to side in pain, less and less.
			var roll := torso_basis().y * sin(_struggle * 2.3 + (0.5 if nm == "Hips" else 0.0)) * 5.5 * minf(1.0, pain)
			pb.angular_velocity = pb.angular_velocity.lerp(roll * s, clampf(delta * 30.0, 0.0, 1.0))
			continue
		if prone and _reach_dir(nm, on_floor) != Vector3.ZERO:
			# Hands go out towards the ground, later to the wound. Knees draw up in pain.
			want = pb.global_basis.y.normalized().cross(_reach_dir(nm, on_floor)) * 13.0
		elif prone:
			continue
		else:
			var pose := body * skeleton.get_bone_global_pose(pb.get_bone_id()).basis.orthonormalized()
			var turn := Quaternion(pose * pb.global_basis.orthonormalized().inverse())
			if turn.w < 0.0:
				turn = -turn
			var angle := turn.get_angle()
			if angle < 0.004:
				pb.angular_velocity *= 1.0 - minf(1.0, delta * 20.0 * w)
				continue
			want = turn.get_axis() * minf(angle * 16.0, 15.0)
		var spin := pb.angular_velocity.lerp(want * s, clampf(delta * (34.0 if not on_floor else 70.0) * w, 0.0, 1.0))
		if on_floor:
			# Turn about the joint, not about the middle of the limb, or the ground and the joint cancel the motion.
			pb.linear_velocity += (spin - pb.angular_velocity).cross(pb.global_basis.y.normalized() * 0.2)
		pb.angular_velocity = spin
	if stand > 0.02 and not floor_hit.is_empty():
		# The legs carry the pelvis: a spring to walking height, and steps that take the speed out.
		var rest := skeleton.to_global(skeleton.get_bone_global_pose(hips.get_bone_id()).origin).y - skeleton.global_position.y
		var sag := 0.09 if hurt_zone == &"legs" else 0.04
		var lift := clampf((floor_hit["position"].y + rest - sag - hips.global_position.y) * 11.0, -2.5, 3.0) * s
		var v := hips.linear_velocity
		v.y = lerpf(v.y, lift, clampf(delta * 40.0 * stand, 0.0, 1.0))
		var brake := 1.0 - delta * (2.6 if not falls else 0.5) * s
		hips.linear_velocity = Vector3(v.x * brake, v.y, v.z * brake)
		if not falls and balance <= 0.0:
			caught.emit()

## Direction a limb is pulled towards while falling or lying in pain. Zero = limp.
func _reach_dir(nm: String, on_floor: bool) -> Vector3:
	var side := -1.0 if nm.begins_with("Left") else 1.0
	var arm := nm.ends_with("Arm")
	if not on_floor:
		if arm:
			return (fall_dir * 0.8 + Vector3.DOWN * 0.6 + torso_basis().x * side * 0.25).normalized()
		return Vector3.ZERO
	var wave := sin(_struggle * 3.1 + side)
	if arm:
		var at := by_name.get("Hips" if hurt_zone in [&"hips", &"legs"] else "Spine2") as PhysicalBone3D
		var from := by_name[nm] as PhysicalBone3D
		return (at.global_position - from.global_position + torso_basis().y * 0.08 * wave).normalized()
	if nm.ends_with("UpLeg"):
		var b := torso_basis()
		# On the back the knees come up, on the stomach they draw in sideways.
		var lift := Vector3.UP if -b.z.y > -0.2 else b.x * side
		return (lift * (0.75 + 0.35 * wave) - b.y * (0.55 - 0.3 * wave)).normalized()
	return Vector3.ZERO

func is_pinned() -> bool:
	return _pin.is_valid()

## Measure the real separation of the two attachment points, independent of
## the current orientation of the swinging bone or a world-origin rebase.
func pin_error() -> float:
	if not is_pinned() or not is_instance_valid(_pin_bone) or not is_instance_valid(_pin_anchor):
		return INF
	return _pin_bone.to_global(_bone_pivot).distance_to(_pin_anchor.to_global(_wall_pivot))

## Capsule ends can be closer than the centre of an adjacent bone. Use the
## closest point on the medial axis so a wrist strike does not bind the chest.
static func pin_axis(xf: Transform3D, radius: float, height: float, point: Vector3) -> Vector3:
	var half_span := maxf(0.0, height * 0.5 - radius)
	var local := xf.affine_inverse() * point
	return xf * Vector3(0, clampf(local.y, -half_span, half_span), 0)

static func catch_velocity(velocity: Vector3, normal: Vector3, scale: float, caught: bool) -> Vector3:
	# Stop penetration at the catch. Unbound limbs carry a small fraction
	# of their original motion and swing down under their own weight.
	if caught:
		return Vector3.ZERO
	var tangent := velocity.slide(normal).limit_length(3.0 * scale) * 0.65
	return tangent + normal * clampf(velocity.dot(normal) * 0.16, -1.6 * scale, 0.8 * scale)

## A single joint between the struck body part and the actual trap leaves
## the remaining links free to swing. Both pivots are local to survive rebases.
func pin_to_surface(anchor: PhysicsBody3D, point: Vector3, normal: Vector3, depth: float) -> bool:
	if not simulating or is_pinned() or not is_instance_valid(anchor) or not anchor.is_inside_tree():
		return false
	if not point.is_finite() or not normal.is_finite() or normal.length_squared() < 0.001 or not is_finite(depth):
		return false
	var n := normal.normalized()
	var best: PhysicalBone3D
	var centre := Vector3.ZERO
	var best_radius := 0.0
	var nearest := INF
	for pb in bones:
		var shape := pb.get_child(0) as CollisionShape3D
		var c := shape.global_position
		var capsule := shape.shape as CapsuleShape3D
		var sphere := shape.shape as SphereShape3D
		var radius := 0.0
		if capsule:
			c = pin_axis(shape.global_transform, capsule.radius, capsule.height, point)
			radius = capsule.radius
		elif sphere:
			radius = sphere.radius
		var distance := point.distance_to(c) - radius
		# Prefer a load-bearing segment when a hand only brushes the same hook.
		if pb.mass >= 6.0:
			distance -= 0.025
		if distance < nearest:
			nearest = distance
			centre = c
			best_radius = radius
			best = pb
	if best == null or nearest > 0.85:
		return false
	var scale := maxf(lt.scale, 0.05)
	var incoming := _impact_velocity if _impact_velocity.length_squared() > 0.01 else best.linear_velocity
	var tangential := incoming.slide(n)
	# Bind inside the near surface, not the centreline. The struck limb must
	# still project beyond the solid face so weapon rays can reach it.
	var offset := (point - centre).slide(n).limit_length(best_radius * 0.38) - n * best_radius * 0.72
	# Even after a half-turn, leave the skin over the pivot outside the
	# plate. Its shortest radius is 1 - length(Vector2(0.38, 0.72)).
	var contact := point - n * clampf(depth, -0.07, best_radius * 0.14)
	_pin_anchor = anchor
	_pin_bone = best
	_bone_pivot = best.to_local(centre + offset)
	_wall_pivot = anchor.to_local(contact)
	_pin_age = 0.0
	# Align the entire chain once before creating the joint. Starting with
	# a stretched link can eject the light limb that made first contact.
	var shift := contact - (centre + offset)
	for pb in bones:
		# The broad trap box covers even the gaps between barbs. Ignore just
		# that box, keeping the floor and walls. A hanging body cannot block a run.
		pb.add_collision_exception_with(anchor)
		pb.collision_layer = CORPSE_LAYER if not allow_settle else 0
		pb.collision_mask = EnemyRig.MASK_RAG
		var pose := pb.global_transform
		pose.origin += shift
		PhysicsServer3D.body_set_state(pb.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, pose)
		pb.linear_velocity = catch_velocity(pb.linear_velocity, n, scale, pb == best)
		pb.angular_velocity = pb.angular_velocity.limit_length(5.0 * scale)
	var torque := n.cross(tangential) + offset.cross(-n) * absf(incoming.dot(n)) * 3.0
	best.angular_velocity += torque.limit_length(4.0 * scale)
	_pin = PhysicsServer3D.joint_create()
	PhysicsServer3D.joint_make_pin(_pin, best.get_rid(), _bone_pivot, anchor.get_rid(), _wall_pivot)
	anchor.tree_exiting.connect(_release_pin, CONNECT_ONE_SHOT)
	return true

func _release_pin() -> void:
	if not is_pinned():
		return
	PhysicsServer3D.free_rid(_pin)
	_pin = RID()
	if is_instance_valid(_pin_anchor):
		if _pin_anchor.tree_exiting.is_connected(_release_pin):
			_pin_anchor.tree_exiting.disconnect(_release_pin)
		for pb in bones:
			if is_instance_valid(pb):
				pb.remove_collision_exception_with(_pin_anchor)
	_pin_anchor = null
	_pin_bone = null
	_bone_pivot = Vector3.ZERO
	_wall_pivot = Vector3.ZERO
	_pin_age = 0.0

func _exit_tree() -> void:
	if corpse != null:
		corpse.end()
	joints.free_all()
	_release_pin()

func _drop_balance() -> void:
	if fight != null:
		fight.finish(false)
		fight = null
	_strength = null

func stop() -> void:
	end_reel()
	_drop_balance()
	swayed = false
	steady = null
	soft = false
	tone = 0.0
	balance = 0.0
	_active.erase(self)
	if corpse != null:
		corpse.end()
		corpse = null
	finish_left = 0.0
	finish_kind = ""
	_release_pin()
	if not simulating:
		return
	simulating = false
	joints.free_all()
	sim.physical_bones_stop_simulation()
	sim.influence = 1.0
	for pb in bones:
		pb.collision_layer = 0
		pb.collision_mask = 0

func hips_pos() -> Vector3:
	return (by_name["Hips"] as PhysicalBone3D).global_position

func aim_point() -> Vector3:
	return (by_name["Spine2"] as PhysicalBone3D).global_position

func set_floor_collision(on: bool) -> void:
	for pb in bones:
		pb.collision_mask = EnemyRig.MASK_RAG if on else 0

## Dead but still on his feet. Bullets go on through him, so he shields nobody behind him.
static func staggers(bone: PhysicalBone3D) -> bool:
	var target := bone.get_meta(&"hazard_target", null) as Rifleman
	return is_instance_valid(target) and target.physical.corpse != null and target.physical.corpse.balance != null

## Bullets into a dead body: every pellet pushes, sound and wound come once per trigger pull. Bypasses Damageable and
## Events.hit, so there is no score, hit marker or second drop.
static func hit_corpse(bone: PhysicalBone3D, hit: Dictionary, dir: Vector3, gun: WeaponDef, struck: Dictionary) -> void:
	var target := bone.get_meta(&"hazard_target", null) as Rifleman
	if not is_instance_valid(target) or not target.is_dead() or target.physical.corpse == null:
		return
	var part := String(bone.bone_name).trim_prefix(EnemyRig.P)
	var point: Vector3 = hit.position
	target.physical.corpse.strike(part, point, dir, Corpse.Push.dead(gun))
	if struck.has(target):
		return
	struck[target] = 1
	Sfx.play_at(target, point, &"hit_body")
	var fx := target.get_node_or_null("/root/FxDirector")
	if fx != null and fx.visuals and fx.impacts != null:
		var gore := FxQuality.gore()
		if gore <= 0.01:
			return
		var info := {"point": point, "normal": hit.normal, "dir": dir, "weapon": gun,
				"hit_bone": bone.bone_name, "corpse": true,
				"zone": WeaponDef.Zone.HEAD if part == "Head" else WeaponDef.Zone.BODY}
		target.trauma.record(info, target, bone)
		fx.impacts.character_hit(target, info, gore)

## A LIVING body loses the leg on `side` ("Left" or "Right") and goes down: that leg gives way, the other one holds a moment, he turns over
## the hurt side, one hand catches the fall, the trunk keeps its strength. `velocity` = his own speed in m/s. Then it settles and gets up or
## crawls like after every fall. For everybody who needs a living fall, see Rifleman.tumble().
func tumble(side: String, velocity: Vector3) -> void:
	start(velocity, 0.0)
	var hip := by_name[side + "UpLeg"] as PhysicalBone3D
	var out := (hip.global_position - (by_name["Hips"] as PhysicalBone3D).global_position).slide(Vector3.UP).normalized()
	_side = side
	_strength = Strength.new()
	_strength.start(1.5, out + velocity.slide(Vector3.UP) * 0.5)
	var turn := Vector3.UP.cross(out) * 1.6 * lt.scale
	for nm: String in ["Hips", "Spine", "Spine2", "Neck", "Head"]:
		(by_name[nm] as PhysicalBone3D).angular_velocity += turn

## A LIVING body that was hit: from now on it is a physical body with weak muscles (struggle.gd) until its strength is back (signal caught)
## or its footing is used up (`falls`). It keeps its own speed, the bullet only bends it.
func sway(own: Vector3, dir: Vector3, push: float, bone: String, point: Vector3, react: RefCounted, left: float, chance: int) -> void:
	start(own, 0.0)
	swayed = true
	down = randf_range(-0.65, -0.45) if react.get("infected") else randf_range(-0.2, 0.2)      # on top of recover_delay: s on the floor
	fight = Struggle.new()
	if not fight.begin(self, react, gait_pose, own, true, chance):
		_give_up()
		return
	fight.m.s = 0.45 + 0.55 * left      # what earlier hits have left of him
	fight.hit(bone, point, dir, push)

## The footing is gone: down over the leg he stood on, hands first.
func _give_up() -> void:
	_side = ""
	var on := fight.fall
	fight = null
	_strength = Strength.new()
	_strength.start(1.2, on)
	if not on.is_zero_approx():
		# He goes over the way he was tipping, and the legs come after.
		var turn := Vector3.UP.cross(on) * (2.6 if on.dot(torso_basis().z) > 0.4 else 0.8) * lt.scale      # ahead his own way tips him enough
		var base := hips_pos().y
		if on.dot(torso_basis().z) < 0.2:      # ahead and to the side both hands go for the floor at once
			_strength.plan = {"Left": Strength.Do.FLOOR, "Right": Strength.Do.FLOOR}
		if on.dot(torso_basis().z) > 0.4:
			# On his back one arm reaches behind him. Both would turn him over in the air.
			_strength.plan = {"Left": Strength.Do.FLOOR, "Right": Strength.Do.LIMP} if randf() < 0.5 else {"Left": Strength.Do.LIMP, "Right": Strength.Do.FLOOR}
		for nm: String in ["Hips", "Spine", "Spine2", "Neck", "Head"]:
			var pb := by_name[nm] as PhysicalBone3D
			pb.angular_velocity = pb.angular_velocity.slide(Vector3.UP) + Vector3.UP * pb.angular_velocity.y * 0.2 + turn
			pb.linear_velocity += turn.cross(Vector3.UP * (pb.global_position.y - base))
		if on.dot(torso_basis().z) > 0.4:      # and swing up
			for side: String in ["Left", "Right"]:
				for nm: String in ["UpLeg", "Leg"]:
					(by_name[side + nm] as PhysicalBone3D).angular_velocity += turn * randf_range(0.75, 1.1)

func _fight_on(delta: float) -> void:
	fight.tick(delta)
	if not fight.done:
		return
	if fight.caught:
		steady = fight
		fight = null
		caught.emit()
	else:
		_give_up()

func _tumble_on(delta: float) -> void:
	_strength.tick(self, delta)
	var t := _strength.age
	var trunk := lerpf(6.0, 60.0, 1.0 - smoothstep(0.5, 1.4, t))
	var held := lerpf(4.0, 150.0, 1.0 - smoothstep(0.12, 0.5, t))
	if _side == "":      # both legs go, a stiff one would swing him round like a door
		held = lerpf(3.0, 22.0, 1.0 - smoothstep(0.0, 0.5, t))
	joints.hold(trunk, 2.0 if _side == "Left" else held, 2.0 if _side == "Right" else held, 3.0)
	if _strength.left <= 0.0:
		_strength = null
		joints.hold(LIVING_FRICTION, LIVING_FRICTION, LIVING_FRICTION)

## A bullet in a living body that is flying or lying: the struck part jerks, the flight as a whole stays as it was.
func twitch(bone: String, dir: Vector3, push: float, point: Vector3) -> void:
	var struck := by_name.get(bone) as PhysicalBone3D
	if struck == null or dir.is_zero_approx():
		return
	if fight != null:
		fight.hit(bone, point, dir, push)
		push *= 0.5
	var jerk := dir.normalized() * minf(push / struck.mass, 5.0) * lt.scale
	var mass := 0.0
	for pb in bones:
		mass += pb.mass
	for pb in bones:
		pb.linear_velocity += (jerk if pb == struck else Vector3.ZERO) - jerk * struck.mass / mass

## Blend a short physical response after the owning trap has applied its impulse.
## No skeleton reset, position override, extra translation or per-bone timers.
func _begin_finish(info: Dictionary) -> void:
	if info.get("source") != "hazard" or not simulating:
		return
	finish_kind = str(info.get("environment", ""))
	if finish_kind == "press" and "roller" in info.get("tags", []):
		finish_kind = "roller"
	_finish_duration = Launch.response.fall_time if finish_kind == "void" else Launch.response.recoil_time
	finish_left = _finish_duration

func sync_shock(duration: float) -> void:
	if finish_kind in ["electric", "live_wire"] and finish_left > 0.0:
		_finish_duration = maxf(0.06, duration)
		finish_left = _finish_duration

static func finish_spin(kind: String, limb: String, progress: float) -> Vector3:
	return preload("res://game/enemies/hazard_pose.gd").spin(kind, limb, progress)

func _finish_motion(dt: float, scale: float, hips: PhysicalBone3D) -> void:
	var cfg_motion := Launch.response
	var progress := 1.0 - finish_left / _finish_duration
	var frame := torso_basis()
	for bone in bones:
		if bone == _pin_bone:
			continue
		var limb := String(bone.bone_name).trim_prefix(EnemyRig.P)
		var spin := finish_spin(finish_kind, limb, progress)
		if spin.is_zero_approx():
			continue
		var goal := hips.angular_velocity + frame * spin * cfg_motion.recoil_spin * scale
		bone.angular_velocity = bone.angular_velocity.lerp(goal.limit_length(cfg_motion.max_spin * scale), minf(1.0, cfg_motion.turn_rate * dt))
	finish_left = maxf(0.0, finish_left - dt)

## A lash arc is specified in world seconds. Only the bone spin, flailing
## and reaction clock run slowly while the cable owns linear transport.
func begin_reel(velocity: Vector3, factor: float, seconds: float) -> void:
	if not simulating or seconds <= 0.0:
		return
	_reeling = true
	lt.push(&"lash_reel", minf(factor, lt.target_scale()), seconds)
	_lt_prev = lt.scale
	_prev.clear()
	for pb in bones:
		pb.linear_velocity = velocity
		pb.gravity_scale = cfg.ragdoll_gravity

func end_reel() -> void:
	if not _reeling:
		return
	_reeling = false
	lt.clear(&"lash_reel")
	_prev.clear() # the change of units is not an impact
	var ratio := lt.scale / maxf(_lt_prev, 0.001)
	_lt_prev = lt.scale
	for pb in bones:
		pb.linear_velocity *= _lt_prev
		pb.angular_velocity *= ratio

## One physics step (real `delta`; this scales by the owner's LocalTime).
func tick(delta: float, alive: bool, suspended: bool) -> void:
	if not simulating:
		return
	if corpse != null:
		corpse.tick(delta)
		return
	var hips := by_name["Hips"] as PhysicalBone3D
	var s := lt.scale
	if _reeling and (not alive or suspended or not lt.has_effect(&"lash_reel")):
		end_reel()
	var linear_scale := 1.0 if _reeling else s
	var r := s / maxf(_lt_prev, 0.001)
	var rescale := absf(s - _lt_prev) > 0.0001
	_lt_prev = s
	var g := cfg.ragdoll_gravity * (SUSPEND_GRAVITY if suspended else 1.0) if alive else 1.0
	var settling := not alive and floor_near
	var catch_damp := 0.0
	if is_pinned():
		_pin_age += delta * s
		catch_damp = lerpf(1.0, 5.0, smoothstep(0.06, 0.55, _pin_age))
	for pb in bones:
		if rescale:
			if not _reeling:
				pb.linear_velocity *= r
			pb.angular_velocity *= r
		pb.gravity_scale = g * linear_scale * linear_scale
		pb.linear_damp = maxf(catch_damp, 3.0 if settling else (SUSPEND_LIN_DAMP if suspended else 0.05)) * linear_scale
		pb.angular_damp = maxf(catch_damp, 3.5 if settling else (1.0 if suspended else 0.3)) * s
	age += delta * s
	if alive:
		_check_impacts(linear_scale)
	if alive and not suspended and get_parent() is Rifleman and allow_settle:
		Launch.try_domino(get_parent(), hips, linear_scale, delta)
	floor_near = _ray(hips.global_position, Vector3.DOWN, 0.55).size() > 0
	if tone > 0.0 and not suspended and not is_pinned():
		_muscles(delta, s)
		if not simulating:
			return
	if alive and allow_settle:  # impact callbacks may already have killed the actor
		if fight != null:
			_fight_on(delta)
			if not simulating or fight != null:
				return            # he stands, no settling yet
		elif _strength != null:
			_tumble_on(delta)
		elif not soft:
			_flail_drive(delta, s, suspended)
		var slow := hips.linear_velocity.length() < 3.0 * maxf(s, 0.2)
		if allow_settle and floor_near and slow and not suspended:
			grounded += delta * maxf(s, 0.2)
		elif not floor_near:
			grounded = maxf(0.0, grounded - delta)
		if allow_settle and not suspended and age > 0.4 and (grounded >= cfg.recover_delay + (down if soft or swayed else 0.0) or age >= cfg.launch_timeout):
			settled.emit()

## Relative angular velocity (rad/s, torso frame: x right, y up, z back) a limb is driven toward while an alive enemy
## flies: arms windmill in alternation (circles about the shoulder line), legs pedal against them, the spine and head
## wobble. `phase` advances in the enemy's local time, so a lashed enemy flails in visible slow motion. Pure (tested).
static func flail_spin(bone: String, phase: float, amp: float) -> Vector3:
	var side := 0.0 if bone.begins_with("Left") else PI
	match bone.trim_prefix("Left").trim_prefix("Right"):
		"Arm":
			return Vector3(cos(phase + side) * 15.0, 0.0, sin(phase + side) * 7.0 * (1.0 if side == 0.0 else -1.0)) * amp
		"ForeArm":
			return Vector3(cos(phase + side - 0.9) * 11.0, 0.0, 0.0) * amp
		"UpLeg":
			return Vector3(cos(phase * 0.85 + side + PI) * 10.0, 0.0, 0.0) * amp
		"Leg":
			return Vector3(cos(phase * 0.85 + side + PI - 1.1) * 12.0, 0.0, 0.0) * amp
		"Spine2":
			return Vector3(sin(phase * 0.5) * 2.0, sin(phase * 0.7) * 1.5, 0.0) * amp
		"Head":
			return Vector3(sin(phase * 1.3) * 3.0, cos(phase * 0.9) * 3.0, 0.0) * amp
	return Vector3.ZERO

## Torso frame from the ragdoll itself (x = shoulder line, y = hips -> chest, z = back).
func torso_basis() -> Basis:
	var hips := (by_name["Hips"] as PhysicalBone3D).global_position
	var up := ((by_name["Spine2"] as PhysicalBone3D).global_position - hips).normalized()
	var r := (by_name["RightArm"] as PhysicalBone3D).global_position - (by_name["LeftArm"] as PhysicalBone3D).global_position
	r = (r - up * r.dot(up)).normalized()
	if not up.is_finite() or not r.is_finite() or r.length_squared() < 0.5:
		return Basis.IDENTITY
	return Basis(r, up, r.cross(up))

func _flail_drive(delta: float, s: float, suspended: bool) -> void:
	# airborne: full windmill; held by the lash: bigger and slower (the slow motion does the rest); on the floor: a weak
	# scramble until the getup starts
	var amp := cfg.flail_torque / 4.0 * (1.25 if suspended else (0.25 if floor_near else 1.0))
	var freq := 2.3 if suspended else 2.0
	_flail += delta * s * freq * TAU
	var b := torso_basis()
	var hips_w := (by_name["Hips"] as PhysicalBone3D).angular_velocity
	var k := clampf(delta * 14.0, 0.0, 1.0)
	for pb in bones:
		var nm := String(pb.bone_name).trim_prefix(EnemyRig.P)
		var rel := flail_spin(nm, _flail, amp)
		if rel == Vector3.ZERO:
			continue
		pb.angular_velocity = pb.angular_velocity.lerp(hips_w + b * rel * s, k)

func _check_impacts(s: float) -> void:
	var tick := Engine.get_physics_frames()
	for nm in WATCH:
		var pb := by_name[nm] as PhysicalBone3D
		var v := pb.linear_velocity
		var pv: Vector3 = _prev.get(nm, v)
		_prev[nm] = v
		if pv.length() < 0.5 or tick - _last_impact < IMPACT_GAP_TICKS:
			continue
		var d := pv.normalized()
		var along := d.dot(pv - v) / maxf(s, 0.05)   # true m/s lost along the travel direction
		if along < cfg.impact_min_speed or (soft and balance > 0.0):
			continue
		var hit := _ray(pb.global_position, d, 0.9)
		if hit.is_empty():
			continue
		var col: Object = hit["collider"]
		var n: Vector3 = hit["normal"]
		if col is Node and (col as Node).is_in_group(&"hazard"):
			var owner_node := (col as Node).get_meta(&"hazard_owner", col) as Node
			_last_impact = tick
			if is_instance_valid(owner_node) and owner_node.has_method("try_kill"):
				# Use the same cooldown, attribution and sensor rules as a zone hit.
				_impact_velocity = pv
				var killed := bool(owner_node.call("try_kill", get_parent(), hit["position"]))
				_impact_velocity = Vector3.ZERO
				if killed:
					return
				# A disarmed trap is just a physical surface.
			elif is_instance_valid(owner_node):
				var hz: Variant = owner_node.get("hazard_type")
				impact.emit(-1.0, d, hit["position"], str(hz) if hz != null else "hazard")
				return
		if absf(n.y) > 0.65:
			continue   # floor
		_last_impact = tick
		impact.emit((along - cfg.impact_min_speed) * cfg.impact_damage_per_mps + 1.0, d, hit["position"], "")
		return

func _ray(from: Vector3, dir: Vector3, length: float) -> Dictionary:
	var space := skeleton.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * length, 1)
	return space.intersect_ray(q)

## Where the body lies, for standing up: ground point under the hips, yaw that makes the getup clip start with the head where
## the ragdoll's head is, and which clip (on back / on stomach).
func getup_pose() -> Dictionary:
	var hips := by_name["Hips"] as PhysicalBone3D
	var p := hips.global_position
	var up: Vector3 = (by_name["Head"] as PhysicalBone3D).global_position - p
	var lr: Vector3 = (by_name["LeftUpLeg"] as PhysicalBone3D).global_position - (by_name["RightUpLeg"] as PhysicalBone3D).global_position
	var front := lr.cross(up)
	var clip := &"getup_back" if front.y > 0.0 else &"getup_front"
	var a: Vector2 = EnemyAnim.GETUP_HEAD[clip]
	var a3 := Vector3(a.x, 0.0, a.y).normalized()
	var h3 := Vector3(up.x, 0.0, up.z)
	var yaw := 0.0
	if h3.length() > 0.05:
		yaw = a3.signed_angle_to(h3.normalized(), Vector3.UP)
	var hit := _ray(p + Vector3(0, 0.5, 0), Vector3.DOWN, 4.0)
	var gy: float = hit["position"].y if not hit.is_empty() else p.y - 0.12
	return {"pos": Vector3(p.x, gy, p.z), "yaw": yaw, "clip": clip}
