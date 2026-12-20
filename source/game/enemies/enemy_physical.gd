class_name EnemyPhysical
extends Node
## Ragdoll side of an enemy: a PhysicalBoneSimulator3D generated from the Mixamo skeleton (see EnemyRig). Owns starting and
## stopping the simulation, per-entity time (velocity rescale + gravity follow the owner's LocalTime), flailing, wall/hazard
## impact detection (speed lost along the travel direction, never the floor), settle detection and the getup pose.

signal impact(amount: float, dir: Vector3, point: Vector3, hazard: String)
signal settled()

const WATCH := ["Hips", "Spine2", "Head"]
const IMPACT_GAP_TICKS := 12
const CORPSE_LAYER := 1 << 5  ## Weapon rays only. Players and living enemies ignore these bones.
const SUSPEND_GRAVITY := 0.12     ## gravity factor while held by the lash (floats, still arcs)
const SUSPEND_LIN_DAMP := 0.0     ## no braking while held: the lash carry velocity (momentum) is kept through the slow motion

static var _active_corpses: Array[EnemyPhysical] = []
var corpse_sleeping := false
var _corpse_age := 0.0
var _supported_time := 0.0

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
var _pulse_t := 0.0               ## > 0 while a limb is partially simulated (active-ragdoll hit)
var pulse_bones: Array[StringName] = []

func setup(sk: Skeleton3D, config: EnemyConfig, local_time: LocalTime, exclude: Array = []) -> void:
	skeleton = sk
	cfg = config
	lt = local_time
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

func start(vel: Vector3, spin := 5.0) -> void:
	if simulating:
		return
	end_pulse()
	simulating = true
	age = 0.0
	grounded = 0.0
	_prev.clear()
	_lt_prev = lt.scale
	sim.influence = 1.0
	sim.physical_bones_start_simulation()
	for pb in bones:
		pb.collision_layer = EnemyRig.LAYER_RAG
		pb.collision_mask = EnemyRig.MASK_RAG
		pb.gravity_scale = cfg.ragdoll_gravity * lt.scale * lt.scale
		pb.linear_velocity = vel * lt.scale
		pb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spin * lt.scale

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
	_active_corpses.erase(self)
	_release_pin()

func stop() -> void:
	end_reel()
	_active_corpses.erase(self)
	corpse_sleeping = false
	_corpse_age = 0.0
	_supported_time = 0.0
	_release_pin()
	if not simulating:
		return
	simulating = false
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

## One response per victim per shot, including pellet volleys. Bypass
## Damageable and Events.hit to avoid score, hit markers and repeat drops.
static func hit_corpse(bone: PhysicalBone3D, hit: Dictionary, dir: Vector3, gun: WeaponDef, struck: Dictionary) -> void:
	var target := bone.get_meta(&"hazard_target", null) as Rifleman
	if not is_instance_valid(target) or not target.is_dead() or struck.has(target):
		return
	struck[target] = 1
	target.physical.wake_corpse()
	var point: Vector3 = hit.position
	target.physical.strike_bone(bone, point, dir, gun.hit_impulse * target.config.corpse_impulse)
	Sfx.play_at(target, point, &"hit_body")
	var fx := target.get_node_or_null("/root/FxDirector")
	if fx != null and fx.visuals and fx.impacts != null:
		var gore := FxQuality.gore()
		if gore <= 0.01:
			return
		var part := String(bone.bone_name).trim_prefix(EnemyRig.P)
		var info := {"point": point, "normal": hit.normal, "dir": dir, "weapon": gun,
				"hit_bone": bone.bone_name, "corpse": true,
				"zone": WeaponDef.Zone.HEAD if part == "Head" else WeaponDef.Zone.BODY}
		target.trauma.record(info, target, bone)
		fx.impacts.character_hit(target, info, gore)

## Preserve momentum and add only one bounded impulse budget per trigger pull.
## A forearm crossing the chest must receive the hit instead of the nearer spine.
func strike_bone(bone: PhysicalBone3D, point: Vector3, direction: Vector3, power: float) -> void:
	if power <= 0.0 or direction.is_zero_approx() or not direction.is_finite() or not point.is_finite():
		return
	var region := EnemyLook.region_of(String(bone.bone_name).trim_prefix(EnemyRig.P))
	var support := by_name.get("Hips" if region in [&"legs", &"hips"] else "Spine2") as PhysicalBone3D
	var share := 0.78 if region in [&"head", &"torso", &"hips"] else 0.62
	var force := direction.normalized() * lt.scale
	var budget := minf(power, cfg.fatal_impulse * 2.2)
	var local := minf(budget * share, bone.mass * cfg.impact_speed_limit)
	var offset := (point - bone.global_position).limit_length(0.2)
	bone.apply_impulse(force * local, offset)
	if support != null and not is_pinned():
		support.apply_central_impulse(force * (budget - local))

func scale_all_velocities(f: float) -> void:
	for pb in bones:
		pb.linear_velocity *= f

## Impulse at the bone nearest to `point` (shots and kicks on a body that is already physical).
func nudge(point: Vector3, dir: Vector3, impulse: float) -> void:
	var best: PhysicalBone3D = bones[0]
	for pb in bones:
		if pb.global_position.distance_to(point) < best.global_position.distance_to(point):
			best = pb
	best.apply_impulse(dir * impulse * lt.scale, point - best.global_position)
	# Only the first lethal contact transfers extra momentum. Keep all existing spin.
	if not allow_settle and age < 0.05 and impulse > 10.0 and not is_pinned():
		var extra := minf(impulse * 0.19, 3.5) * lt.scale
		if best == by_name["Head"] or best == by_name["Neck"]:
			(by_name["Head"] as PhysicalBone3D).apply_central_impulse(dir * extra)
		elif best == by_name["Spine2"] and absf((point - best.global_position).dot(torso_basis().x)) < 0.11:
			best.apply_central_impulse(dir * extra)

## Keep the physical bones and weapon layer intact. A hit makes this the newest active body.
func wake_corpse() -> void:
	_active_corpses.erase(self)
	_active_corpses.append(self)
	_corpse_age = 0.0
	_supported_time = 0.0
	if corpse_sleeping:
		corpse_sleeping = false
		for bone in bones:
			PhysicsServer3D.body_set_state(bone.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)

## Soft limit: never freeze bodies mid-flight, during a death blend or during a live get-up.
func _budget_corpse(delta: float, hips: PhysicalBone3D) -> bool:
	if corpse_sleeping:
		if PhysicsServer3D.body_get_state(hips.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING):
			return true
		wake_corpse()
	if not _active_corpses.has(self):
		_active_corpses.append(self)
	_corpse_age += delta
	if _corpse_age < maxf(cfg.corpse_sleep_delay, cfg.death_blend):
		return false
	if not floor_near and not is_pinned():
		return false
	if hips.linear_velocity.length_squared() > cfg.corpse_sleep_speed * cfg.corpse_sleep_speed:
		return false
	if _active_corpses.find(self) >= _active_corpses.size() - cfg.max_active_corpses:
		return false
	_active_corpses.erase(self)
	for bone in bones:
		PhysicsServer3D.body_set_state(bone.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, true)
	corpse_sleeping = true
	return true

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
	var hips := by_name["Hips"] as PhysicalBone3D
	if not alive and not allow_settle and _budget_corpse(delta * lt.scale, hips):
		return
	var s := lt.scale
	if _reeling and (not alive or suspended or not lt.has_effect(&"lash_reel")):
		end_reel()
	var linear_scale := 1.0 if _reeling else s
	var r := s / maxf(_lt_prev, 0.001)
	var rescale := absf(s - _lt_prev) > 0.0001
	_lt_prev = s
	var g := cfg.ragdoll_gravity * (SUSPEND_GRAVITY if suspended else 1.0) if alive else 1.0
	var settling := not alive and floor_near
	# Newest bodies stay physical even after the sleep budget is met.
	# Dissipate residual rocking only after sustained support. A drop off
	# an edge, fresh impact or active hazard response restores free motion.
	if settling and not allow_settle and not is_pinned() and finish_left <= 0.0:
		_supported_time += delta * s
	else:
		_supported_time = 0.0
	var drag := 1.0 + smoothstep(0.0, cfg.corpse_sleep_delay, _supported_time - cfg.death_blend)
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
		pb.linear_damp = maxf(catch_damp, 3.0 * drag if settling else (SUSPEND_LIN_DAMP if suspended else 0.05)) * linear_scale
		pb.angular_damp = maxf(catch_damp, 3.5 * drag if settling else (1.0 if suspended else 0.3)) * s
	age += delta * s
	if alive:
		_check_impacts(linear_scale)
	if not alive and finish_left > 0.0:
		_finish_motion(delta * s, s, hips)
	if alive and not suspended and get_parent() is Rifleman and allow_settle:
		Launch.try_domino(get_parent(), hips, linear_scale, delta)
	floor_near = _ray(hips.global_position, Vector3.DOWN, 0.55).size() > 0
	if alive and allow_settle:  # impact callbacks may already have killed the actor
		_flail_drive(delta, s, suspended)
		var slow := hips.linear_velocity.length() < 3.0 * maxf(s, 0.2)
		if allow_settle and floor_near and slow and not suspended:
			grounded += delta * maxf(s, 0.2)
		elif not floor_near:
			grounded = maxf(0.0, grounded - delta)
		if allow_settle and not suspended and age > 0.4 and (grounded >= cfg.recover_delay or age >= cfg.launch_timeout):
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
		if along < cfg.impact_min_speed:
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

# ---------------------------------------------------------------- partial ragdoll (hit limb goes physical for a moment)

## Let `bone_names` (without prefix, e.g. ["LeftArm", "LeftForeArm"]) simulate for `duration` real seconds with a shove along
## `dir`. The rest of the body keeps following the animation. Ignored while the whole body is already physical.
func pulse(bone_names: Array, dir: Vector3, impulse: float, duration: float) -> bool:
	if simulating or bone_names.is_empty() or _pulse_t > 0.0:
		return false
	var names: Array[StringName] = []
	for n in bone_names:
		names.append(StringName(EnemyRig.P + String(n)))
	sim.influence = 1.0
	sim.physical_bones_start_simulation(names)
	pulse_bones = names
	_pulse_t = duration
	for n in bone_names:
		var pb := by_name.get(String(n)) as PhysicalBone3D
		if pb == null:
			continue
		pb.collision_layer = EnemyRig.LAYER_RAG
		pb.collision_mask = EnemyRig.MASK_RAG
		pb.gravity_scale = lt.scale * lt.scale
		pb.linear_damp = 4.0
		pb.angular_damp = 4.0
		pb.apply_central_impulse(dir * impulse * lt.scale)
	return true

func pulsing() -> bool:
	return _pulse_t > 0.0

func tick_pulse(delta: float) -> void:
	if _pulse_t <= 0.0:
		return
	_pulse_t -= delta * lt.scale
	if _pulse_t <= 0.0:
		end_pulse()

func end_pulse() -> void:
	if _pulse_t <= 0.0 and pulse_bones.is_empty():
		return
	_pulse_t = 0.0
	if not simulating:
		sim.physical_bones_stop_simulation()
		for pb in bones:
			pb.collision_layer = 0
			pb.collision_mask = 0
	pulse_bones = []
