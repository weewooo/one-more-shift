class_name EnemyAnim
extends RefCounted
## Animation set-up of a Mixamo-skeleton enemy: processed clip library (loop flags, horizontal root motion locked) and the
## AnimationTree: locomotion blend space (idle / walk / strafe / run / walk back) -> upper-body aim layer -> fire one-shot ->
## hit-reaction one-shot -> state transition (combat / getup / death / cover). Driven manually with advance(dt * LocalTime scale).

const PREFIX := "mixamorig_"
const LOOPS := ["idle", "aim_idle", "fire", "walk", "walk_back", "strafe_l", "strafe_r", "run", "crouch_walk", "kneel_idle",
		"cover_idle", "fall_idle", "fall_flail"]
const HITS := ["hit_front", "hit_left", "hit_right", "hit_head", "hit_head_back", "hit_back_ground"]
## Head direction (x, z in model space) of each getup clip at t = 0: where the head lies relative to the hips.
const GETUP_HEAD := {&"getup_back": Vector2(-0.12, 0.99), &"getup_front": Vector2(0.02, -1.0)}

static var _libs := {}   ## model path -> AnimationLibrary
static var _speeds := {} ## model path -> {clip: authored root velocity (m/s, model space, forward = -Z)}
## Locomotion clips the blend space is laid out with, at their authored root velocity (motion matching lite).
const LOCO := [&"walk", &"run", &"walk_back", &"strafe_l", &"strafe_r"]
const FALLBACK_SPEED := {&"walk": Vector3(0, 0, -1.16), &"run": Vector3(0, 0, -3.0), &"walk_back": Vector3(0, 0, 0.96),
		&"strafe_l": Vector3(-2.6, 0, 0), &"strafe_r": Vector3(3.1, 0, 0)}
const MAX_RATE := 1.8   ## fastest playback when the body moves faster than a clip was authored for

var tree: AnimationTree
var hit_anim: AnimationNodeAnimation
var death_anim: AnimationNodeAnimation
var lib: AnimationLibrary
var state_node: AnimationNodeTransition
var _pos := Vector2.ZERO
var _rate := 1.0
var _aim := 0.0
var _blend_sent := false
var clip_vel := {}       ## clip -> authored root velocity (m/s, model space)
var stride_vel := {}     ## velocity of one full stride per run cycle, used by the blend space
var ref_speed := 3.0     ## authored run speed: blend position 1.0

## Processed clips for a model (cached): duplicates with loop mode set and hips x/z locked to the body origin.
static func library_for(path: String, src: AnimationPlayer, hips_track: NodePath) -> AnimationLibrary:
	if _libs.has(path):
		return _libs[path]
	var out := AnimationLibrary.new()
	var speeds := {}
	for nm in src.get_animation_list():
		var a: Animation = src.get_animation(nm).duplicate()
		a.loop_mode = Animation.LOOP_LINEAR if LOOPS.has(String(nm)) else Animation.LOOP_NONE
		if not String(nm).begins_with("death"):
			var t := a.find_track(hips_track, Animation.TYPE_POSITION_3D)
			if t >= 0 and LOCO.has(nm) and a.track_get_key_count(t) > 1 and a.length > 0.0:
				var d: Vector3 = a.track_get_key_value(t, a.track_get_key_count(t) - 1) - a.track_get_key_value(t, 0)
				speeds[nm] = Vector3(d.x, 0.0, d.z) / a.length
			for k in a.track_get_key_count(t) if t >= 0 else 0:
				var v: Vector3 = a.track_get_key_value(t, k)
				a.track_set_key_value(t, k, Vector3(0.0, v.y, 0.0))
		out.add_animation(nm, a)
	_speeds[path] = speeds
	_libs[path] = out
	return out

## Build the tree under `model` (the glb root, so the clip track paths "Armature/Skeleton3D:..." resolve).
func build(model: Node3D, skeleton: Skeleton3D, library: AnimationLibrary, getup_speed: float) -> void:
	lib = library
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	tree.add_animation_library("", library)
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace2D.new()
	clip_vel = FALLBACK_SPEED.duplicate()
	for k in _libs:
		if _libs[k] == library:
			for c in _speeds[k]:
				if (_speeds[k][c] as Vector3).length() > 0.3:
					clip_vel[c] = _speeds[k][c]
	ref_speed = (clip_vel[&"run"] as Vector3).length()
	loco.min_space = Vector2(-1.25, -1.25)
	loco.max_space = Vector2(1.25, 1.25)
	loco.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED
	loco.sync = true
	loco.add_blend_point(_anim(&"idle"), Vector2(0, 0), -1, &"idle")
	# The source clips start on the same foot, but their durations differ by more than 2x.
	# Match gait phase before mixing poses and place each point by distance per cycle.
	var cycle := length_of(&"run")
	for c in LOCO:
		var gait := _anim(c)
		gait.use_custom_timeline = true
		gait.timeline_length = cycle
		gait.stretch_time_scale = true
		gait.loop_mode = Animation.LOOP_LINEAR
		var v: Vector3 = clip_vel[c] * (length_of(c) / cycle)
		stride_vel[c] = v
		loco.add_blend_point(gait, Vector2(v.x, -v.z) / ref_speed, -1, c)
	bt.add_node(&"Loco", loco)
	bt.add_node(&"LocoRate", AnimationNodeTimeScale.new())
	bt.connect_node(&"LocoRate", 0, &"Loco")
	var upper: Array[NodePath] = _upper_body(model, skeleton)
	bt.add_node(&"AimAnim", _anim(&"aim_idle"))
	var aim := AnimationNodeBlend2.new()
	_filter(aim, upper)
	bt.add_node(&"Aim", aim)
	bt.add_node(&"FireAnim", _anim(&"fire"))
	var fire := AnimationNodeOneShot.new()
	fire.fadein_time = 0.03
	fire.fadeout_time = 0.08
	_filter(fire, upper)
	bt.add_node(&"Fire", fire)
	hit_anim = _anim(&"hit_front")
	bt.add_node(&"HitAnim", hit_anim)
	bt.add_node(&"HitScale", AnimationNodeTimeScale.new())
	bt.connect_node(&"HitScale", 0, &"HitAnim")
	var hit := AnimationNodeOneShot.new()
	hit.fadein_time = 0.045
	hit.fadeout_time = 0.16
	_filter(hit, upper)
	bt.add_node(&"Hit", hit)
	var st := AnimationNodeTransition.new()
	st.input_count = 7
	var names := [&"combat", &"getup_back", &"getup_front", &"death", &"cover", &"fall", &"kneel"]
	for i in names.size():
		st.set_input_name(i, String(names[i]))
	st.xfade_time = 0.15
	state_node = st
	bt.add_node(&"State", st)
	bt.add_node(&"GetupBackAnim", _anim(&"getup_back"))
	bt.add_node(&"GetupFrontAnim", _anim(&"getup_front"))
	bt.add_node(&"GetupBackScale", AnimationNodeTimeScale.new())
	bt.add_node(&"GetupFrontScale", AnimationNodeTimeScale.new())
	death_anim = _anim(&"death_back")
	bt.add_node(&"DeathAnim", death_anim)
	bt.add_node(&"CoverAnim", _anim(&"cover_idle"))
	bt.add_node(&"FallAnim", _anim(&"fall_flail"))
	bt.add_node(&"KneelAnim", _anim(&"kneel_idle" if library.has_animation(&"kneel_idle") else &"cover_idle"))
	bt.connect_node(&"Aim", 0, &"LocoRate")
	bt.connect_node(&"Aim", 1, &"AimAnim")
	bt.connect_node(&"Fire", 0, &"Aim")
	bt.connect_node(&"Fire", 1, &"FireAnim")
	bt.connect_node(&"Hit", 0, &"Fire")
	bt.connect_node(&"Hit", 1, &"HitScale")
	bt.connect_node(&"GetupBackScale", 0, &"GetupBackAnim")
	bt.connect_node(&"GetupFrontScale", 0, &"GetupFrontAnim")
	bt.connect_node(&"State", 0, &"Hit")
	bt.connect_node(&"State", 1, &"GetupBackScale")
	bt.connect_node(&"State", 2, &"GetupFrontScale")
	bt.connect_node(&"State", 3, &"DeathAnim")
	bt.connect_node(&"State", 4, &"CoverAnim")
	bt.connect_node(&"State", 5, &"FallAnim")
	bt.connect_node(&"State", 6, &"KneelAnim")
	bt.connect_node(&"output", 0, &"State")
	tree.tree_root = bt
	_blend_sent = false
	model.add_child(tree)
	tree.active = true
	tree.set("parameters/GetupBackScale/scale", getup_speed)
	tree.set("parameters/GetupFrontScale/scale", getup_speed)
	tree.set("parameters/Aim/blend_amount", 0.0)

## Same start as after build(), for a body that is used again. The tree's own parameters are restored by EnemyKit.
func reset() -> void:
	hit_anim.animation = &"hit_front"
	death_anim.animation = &"death_back"
	state_node.xfade_time = 0.15
	_pos = Vector2.ZERO
	_rate = 1.0
	_aim = 0.0
	_blend_sent = false
	# The state node picks its first input only once in its life. Back at "none" it would give no pose at all, and the reused
	# body stands in the bind pose. Works only while the tree is outside the scene, inside these values are read only.
	tree.set("parameters/State/current_index", 0)
	tree.set("parameters/State/current_state", "combat")

static func _anim(nm: StringName) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = nm
	return a

static func _filter(node: AnimationNode, paths: Array[NodePath]) -> void:
	node.filter_enabled = true
	for p in paths:
		node.set_filter_path(p, true)

## Track paths of every bone from Spine up (spine, neck, head, shoulders, arms, fingers).
static func _upper_body(model: Node3D, sk: Skeleton3D) -> Array[NodePath]:
	var out: Array[NodePath] = []
	var spine := sk.find_bone(PREFIX + "Spine")
	var base := str(model.get_path_to(sk))
	for i in sk.get_bone_count():
		var j := i
		while j >= 0 and j != spine:
			j = sk.get_bone_parent(j)
		if j == spine:
			out.append(NodePath("%s:%s" % [base, sk.get_bone_name(i)]))
	return out

# ---------------------------------------------------------------- runtime control

func advance(dt: float) -> void:
	if tree.active:
		tree.advance(dt)

## Returns the eased shoulder weight so the procedural aim follows the same pose.
func set_locomotion(local_vel: Vector3, aimed: bool, dt: float, turn_rate := 0.0) -> float:
	var b := blend_for(local_vel, stride_vel, ref_speed, turn_rate)
	# Follow the body closely so the feet stop with it (a slow follow keeps stepping after the body halted = skating);
	# slowing down / stopping is tracked faster than speeding up.
	var slowing := (b[0] as Vector2).length() < _pos.length() - 0.01
	var k := 1.0 - exp(-(30.0 if slowing else 16.0) * dt)
	# Keep advancing every clip. Only avoid resending identical blend inputs.
	var pos := _pos.lerp(b[0], k)
	var rate := lerpf(_rate, b[1], 1.0 - exp(-18.0 * dt))
	var aim := move_toward(_aim, 1.0 if aimed else 0.0, dt * (6.0 if aimed else 10.0))
	var weight := smoothstep(0.0, 1.0, aim)
	if not _blend_sent or pos != _pos:
		tree.set(&"parameters/Loco/blend_position", pos)
		_pos = pos
	if not _blend_sent or rate != _rate:
		tree.set(&"parameters/LocoRate/scale", rate)
		_rate = rate
	if not _blend_sent or aim != _aim:
		tree.set(&"parameters/Aim/blend_amount", weight)
		_aim = aim
	_blend_sent = true
	return weight

func fire() -> void:
	tree.set("parameters/Fire/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

## `strength` 0..1: harder hits snap the flinch in faster (quick attack) so it reads as an impact, light ones play softer.
func play_hit(clip: StringName, strength := 0.5) -> void:
	hit_anim.animation = clip
	tree.set("parameters/HitScale/scale", lerpf(0.9, 1.5, clampf(strength, 0.0, 1.0)))
	tree.set("parameters/Hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func end_hit() -> void:
	tree.set("parameters/Hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)

func to_state(s: StringName) -> void:
	if state_node != null:   # death blends in slower: the pose melts from the fight stance into the fall, no pop
		state_node.xfade_time = 0.3 if s == &"death" else (0.45 if current_state().begins_with("getup") else 0.15)
	tree.set("parameters/State/transition_request", String(s))

func current_state() -> String:
	return str(tree.get("parameters/State/current_state"))

func play_death(clip: StringName) -> void:
	death_anim.animation = clip
	to_state(&"death")

func length_of(clip: StringName) -> float:
	return lib.get_animation(clip).length if lib.has_animation(clip) else 0.0

## The bullet travels in body space. Rear torso and lower-body hits use the directional
## springs alone because the library's hit_back_ground clip is a full fall.
static func hit_clip(local_dir: Vector3, region: StringName) -> StringName:
	match region:
		&"head":
			return &"hit_head_back" if local_dir.z < -0.5 else &"hit_head"
		&"l_arm":
			return &"hit_left"
		&"r_arm":
			return &"hit_right"
		&"legs", &"hips":
			return &""
	if absf(local_dir.x) > absf(local_dir.z):
		return &"hit_left" if local_dir.x > 0.0 else &"hit_right"
	return &"" if local_dir.z < 0.0 else &"hit_front"

## Motion matching lite: blend position for a body velocity (body frame, forward = -Z) so that the blended clips move
## the feet as fast as the body (points use the stride at a common cadence). Faster than a clip was authored for:
## stay on the hull and speed up playback (capped). Turning on the spot: a small sideways step instead of foot skating.
## Returns [blend position, playback rate].
static func blend_for(local_vel: Vector3, vel: Dictionary, ref: float, turn_rate := 0.0) -> Array:
	var v := Vector2(local_vel.x, -local_vel.z)
	var speed := v.length()
	if speed < 0.25:
		var step := clampf(-turn_rate * 0.22, -0.35, 0.35) if absf(turn_rate) > 1.0 else 0.0
		return [Vector2(step, 0.0), 1.0]
	var d := v / speed
	var fwd: float = (vel[&"run"] as Vector3).length() if d.y >= 0.0 else (vel[&"walk_back"] as Vector3).length()
	var side: float = (vel[&"strafe_r"] as Vector3).length() if d.x >= 0.0 else (vel[&"strafe_l"] as Vector3).length()
	# The blend hull has straight edges. Beyond it speed up the cycle, especially on diagonals.
	var lateral := absf(d.x) / maxf(side, 0.1)
	var reach := 1.0 / (lateral + absf(d.y) / maxf(fwd, 0.1))
	var walk := minf(fwd, (vel[&"walk"] as Vector3).length())
	var stride := 1.0 / (lateral + absf(d.y) / maxf(walk, 0.1))
	# Slow a full step before mixing in idle. A half-idle pose drags the swinging boot.
	var on := clampf(speed, stride * minf(speed, 1.0), reach)
	return [d * on / maxf(ref, 0.1), clampf(speed / on, 0.5, MAX_RATE)]

## Death clip for a killing hit travelling `local_dir` (body frame): headshots snap back, hits from the front fall
## backward, from behind fall forward, the rest crumple (rifle drop) or fall backward at random.
static func death_clip(local_dir: Vector3, head: bool, rng_u: float) -> StringName:
	if head:
		return &"death_headshot"
	if local_dir.z > 0.4:
		return &"death_back" if rng_u < 0.6 else &"death_rifle"
	if local_dir.z < -0.4:
		return &"death_forward"
	return &"death_rifle" if rng_u < 0.5 else &"death_back"
