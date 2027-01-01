class_name InfectedAnim
extends EnemyAnim
## Plays the keyed zombie moves (InfectedMoves) directly on the skeleton, without an AnimationTree. Same interface as EnemyAnim, so
## Rifleman and the co-op Husk use it the same way. Layers: gait or idle -> one act (strike, hit, alert) on the whole body or on
## the trunk while the legs keep running -> a full pose (knee, get up, death, window, ground) that replaces both.
## Everything personal comes from the equipment seed, so both co-op clients see the same zombie move the same way.

const Tuning := preload("res://game/data/enemies/infected_motion.gd")
static var TUNE: Tuning = preload("res://game/data/enemies/infected_motion.tres")
const Hunt := preload("res://game/enemies/infected_hunt.gd")
const COUNT := InfectedMoves.COUNT
const FPS := InfectedMoves.FPS
## Bones that still move on far bodies: hips, spine, head, upper and lower arms and legs.
const FAR_BONES: PackedInt32Array = [0, 1, 3, 5, 7, 8, 11, 12, 14, 15, 16, 18, 19, 20]
const LEGS: PackedInt32Array = [14, 15, 18, 19]
const TRUNK_FROM := 1
const TRUNK_TO := 14
## Speed classes of docs/MODES.md, all motion capture (blender/oms_zombie_anim/takes.py). A zombie keeps one gait per class for life. The
## slot walks through the list, so zombies that come one after the other never share one. In a list of even length the second half is the
## faster one: whoever does not fit his gait takes its partner half a list further on, which no neighbour can have either.
## The first one of shamble and walk holds both arms out: the owner wants that rarely, so its partner fits nearly every speed.
const CLASSES := [
	[&"shamble_zombie", &"shamble_limp", &"shamble_bent", &"shamble_drag", &"shamble_drunk", &"shamble_angry", &"shamble_sway", &"shamble_rush"],
	[&"walk_heavy", &"walk_slack", &"walk_lope", &"walk_slack", &"walk_lope", &"walk_stoop", &"walk_rush", &"walk_stoop"],
	[&"jog_long", &"jog_low", &"jog_hard", &"jog_fall"],
	[&"sprint_drive", &"sprint_claw", &"sprint_loose"],
]
const BOSS := [[&"boss_walk"], [&"boss_walk"], [&"boss_run"], [&"boss_run"]]
const IDLES := [&"idle_sway", &"idle_slump", &"idle_tilt", &"idle_twitch", &"idle_clutch", &"idle_shift"]
const FACE_UP := [&"death_back", &"death_head", &"death_blast"]
## Legacy clip names of the callers -> own moves.
const HITS_OF := {&"hit_front": [&"hit_chest", &"hit_gut"], &"hit_head": [&"hit_head"], &"hit_head_back": [&"hit_head"],
	&"hit_left": [&"hit_side"], &"hit_right": [&"hit_side"], &"hit_back_ground": [&"hit_behind"]}
const DEATHS_OF := {&"death_headshot": [&"death_head", &"death_crumple"], &"death_back": [&"death_back", &"death_spin"],
	&"death_forward": [&"death_reach", &"death_crumple"], &"death_rifle": [&"death_knees", &"death_spin"]}

enum Full { NONE, KNEEL, GETUP, DEATH, ENTRY, DROP }

var seed_value := 0
var role := &"infected"
var moves: InfectedMoves
var rig: InfectedMoves.Rig
var skeleton: Skeleton3D
var mirrored := false        ## left-handed twin: limp, lead arm and lean on the other side
var gaits := []              ## one move per speed class
var goal := 0.0              ## m/s it wants to run, decides between the two gaits its slot offers
var slot := 0                ## place in the pattern of looks, neighbours never share one
var size := 1.0              ## height of this body, the caller scales the model with it
var pace := 0                ## speed class it moves in now
var idle := &"idle_sway"
var idle_rate := 1.0
var detail := 0              ## 0 full, 1 no in-between frames, 2 fewer bones
var phase := 0.0             ## of the step cycle, 0 = first foot lands
var planted := 3             ## feet keyed to stand still right now: bit 1 left, bit 2 right
var playing := &""           ## move that currently leads (tests, QA)

var _vel := Vector3.ZERO
var _speed := 0.0
var _heading := 0.0
var _turn := 0.0
var _idle_t := 0.0
var _moving := false
var _full := Full.NONE
var _full_clip: InfectedMoves.Clip
var _full_t := 0.0
var _full_rate := 1.0
var _entry_hold := 0
var _entry_shift := Vector3.ZERO   ## keyed path minus real path of the root
var _act: InfectedMoves.Clip
var _act_name := &""
var _act_t := 0.0
var _act_rate := 1.0
var _act_in := 0.1
var _act_trunk := false
var _act_mix := 0.0
var _attack := false         ## the act is a strike whose wind-up follows the damage timer
var _last_wind := 0.0
var _strikes := 0
var _hits := 0
var _stagger := 0
var _aware := false
var _limp := 0.0             ## -1 left leg is bad, 1 right
var _legs_gone := false
var born_low := false        ## crawls with all his limbs (EnemyInjury.born_low)
var _leg_left := false       ## which leg is missing (both: _no_legs)
var _no_legs := false
var _no_left := false
var _no_right := false
var _lie: InfectedMoves.Clip
var _lie_yaw := 0.0
var _lie_t := -1.0
var _state := &"combat"
var _out: Array[Quaternion] = []
var _hip := Vector3.ZERO
var _snap: Array[Quaternion] = []
var _snap_hip := Vector3.ZERO
var _snap_t := 0.0
var _snap_len := 0.0
var _lean: Array[Quaternion] = []   ## spine2, neck, left arm, right arm
var _dead := 0               ## upper arm (place in BONES) that hangs and only swings along, 0 = none
var _hang: Array[Quaternion] = []
var _gait: InfectedMoves.Clip
var _gait_name := &""
var _gait_side := false
var _first_step := false     ## just started to move: the first step goes on from the way it stood
var _rise_total := 0.0
var _tear_total := 0.0
var _acc := 0.0
var _skip := 0

static var _spawned := 0
static var _stiff := {}      ## clip -> how far its arms, chest and knees turn over one cycle by themselves
var _loose: Array[Vector2] = []    ## turn and speed of what hangs on him: arms, elbows, head, each a spring
var _landed := 0             ## feet that stood in the last frame
var _luck: PackedFloat32Array = []     ## his own measures for what hangs on him, drawn once: hash() per frame and joint costs more than all springs
var _axes := {}              ## bone * 4 + 0 right, 1 up, 2 ahead: that axis of the body in front of the joint; + 3 up behind it (elbow)
var _straight := {}          ## knee -> its turn with a straight leg
var _down: Array[Vector3] = []         ## where each thigh points, in its own space
var _waver_phase := 0.0

## Running number for zombies whose id is a hash (solo): a group then shows every look once before one comes back.
static func next_slot() -> int:
	_spawned += 1
	return _spawned

func _init(id := 0, kind := &"infected", place := -1) -> void:
	seed_value = id
	role = kind
	slot = place if place >= 0 else absi(id)

## Personal tempo, 0.9 to 1.1, for whoever sets the speed. Same on both clients.
static func pace_of(id: int) -> float:
	return lerpf(0.9, 1.1, float(hash(id * 7919 + 11 * 104729) % 9973) / 9973.0)

## Deterministic 0..1 from the zombie's seed.
func roll(salt: int) -> float:
	return float(hash(seed_value * 7919 + salt * 104729) % 9973) / 9973.0

func build(model: Node3D, sk: Skeleton3D, _library: AnimationLibrary, getup_speed: float) -> void:
	skeleton = sk
	moves = InfectedMoves.shared()
	rig = InfectedMoves.rig_of(sk)
	_full_rate = getup_speed
	# Whoever has the same gait in the pack has it on the other side (4 places on, the partner) or with a dead arm (8 places on).
	# Posture, height, pace and step are personal on top.
	mirrored = (slot / 4 + slot) % 2 == 1
	gaits = []
	if role != &"infected_elite":
		size = lerpf(TUNE.size_least, TUNE.size_most, roll(12))
		_dead = [0, 7, 11][slot / 8 % 3]
	idle = &"boss_idle" if role == &"infected_elite" else IDLES[(slot + slot / 6) % IDLES.size()]
	idle_rate = lerpf(TUNE.idle_slowest, TUNE.idle_fastest, roll(10))
	phase = roll(3)
	_idle_t = roll(4) * 6.0
	var tilt := deg_to_rad(TUNE.tilt_deg)
	for spec: Array in [[3, 5, 0.6], [4, 7, 1.0]]:
		var turn := Quaternion(Vector3.FORWARD, (roll(spec[1]) - 0.5) * 2.0 * tilt * spec[2]) \
				* Quaternion(Vector3.RIGHT, (roll(spec[1] + 1) - 0.5) * tilt * spec[2])
		_lean.append(rig.post[spec[0]].inverse() * turn * rig.post[spec[0]])
	for spec: Array in [[7, 20, 1.0], [11, 22, -1.0]]:
		var swing := deg_to_rad(TUNE.arm_deg)
		var turn := Quaternion(Vector3.RIGHT, (roll(spec[1]) - 0.4) * 2.0 * swing) * Quaternion(Vector3.FORWARD, spec[2] * roll(spec[1] + 1) * swing * 0.6)
		_lean.append(rig.post[spec[0]].inverse() * turn * rig.post[spec[0]])
	if _dead > 0:
		_hang = moves.clip(rig, &"idle_slump").rot.slice(_dead, _dead + 3)
	_luck = [lerpf(0.7, 1.3, roll(31)), lerpf(0.7, 1.3, roll(32)), lerpf(0.65, 1.2, roll(33)), lerpf(0.65, 1.2, roll(34)), 0.0, roll(41) * TAU,
			lerpf(0.88, 1.12, roll(36)), lerpf(0.88, 1.12, roll(37)), lerpf(0.88, 1.12, roll(38)), lerpf(0.88, 1.12, roll(39)), lerpf(0.88, 1.12, roll(40))]
	_waver_phase = roll(43) * TAU
	for b: int in [3, 5, 7, 11]:
		for k in 3:
			_axes[b * 4 + k] = (rig.pre[b] * [Vector3.RIGHT, Vector3.UP, Vector3.FORWARD][k]).normalized()
	for b: int in [8, 12]:
		_axes[b * 4 + 3] = (rig.post[b].inverse() * Vector3.UP).normalized()
	for b: int in [15, 19]:
		_straight[b] = (rig.pre[b] * rig.post[b]).normalized()
		_down.append(rig.post[b - 1].inverse() * Vector3.DOWN)
	_out.resize(COUNT)
	_snap.resize(COUNT)
	# Callers switch `tree.active`. The node itself never evaluates anything. A body from the pool already has one.
	tree = model.get_node_or_null(^"InfectedTree") as AnimationTree
	if tree == null:
		tree = AnimationTree.new()
		tree.name = "InfectedTree"
		tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		tree.active = false
		model.add_child(tree)
	tree.active = true
	_locomotion(0.0)
	_write()

# ---------------------------------------------------------------- what the owner tells us

func set_locomotion(local_vel: Vector3, _aimed: bool, dt: float, turn_rate := 0.0) -> float:
	_vel = local_vel.slide(Vector3.UP)
	_turn = turn_rate
	_follow(dt)
	return 0.0

func _follow(dt: float) -> void:
	var k := 1.0 - exp(-TUNE.follow * dt)
	var speed := _vel.length()
	var angle := 0.0
	var ease := k * 0.4
	if speed > 0.3:
		angle = atan2(-_vel.x, -_vel.z)
		ease = k * 0.6
		if absf(angle) > 1.75:      # pushed or stepping backwards: the same steps in reverse
			angle = wrapf(angle + PI, -PI, PI)
			speed = -speed
	_speed = lerpf(_speed, speed, k)
	var limit := deg_to_rad(TUNE.warp_deg)
	_heading = lerpf(_heading, clampf(angle, -limit, limit), ease)

## Reads everything the pose depends on from a solo zombie. Call once before advance().
func sync(e: Rifleman) -> void:
	goal = e.config.run_speed
	born_low = e.injury.born_low
	wounds(e.trauma, not born_low)
	if e.brain.aware and not _aware:
		_aware = true
		if _full == Full.NONE and _act == null and (role == &"infected_elite" or roll(9) < TUNE.alert_chance):
			act(&"boss_roar" if role == &"infected_elite" else &"alert", true)
	attack(e._melee_t, e.config.melee_windup)
	var kind := int(e.react.stagger_kind)
	if kind != _stagger:
		_stagger = kind
		if kind == EnemyReact.Stagger.STUMBLE and not e.react.shot and (e.global_basis.inverse() * e._stumble_dir).z > 0.0:
			act(&"stumble_back", false, moves.length_of(&"stumble_back") / maxf(e.config.stumble_time * 1.5, 0.3))

## The whole frame of a co-op zombie: gait from its real travel, strike, wounds, entrances and level of detail.
func tick_husk(h: Node3D, travel: Vector3, dt: float) -> void:
	goal = h.config.run_speed
	_acc += dt
	_skip -= 1
	var step := _acc
	_vel = h.global_basis.inverse() * travel.slide(Vector3.UP) / maxf(dt, 0.001)
	attack(h.windup, h.config.melee_windup)
	if _skip > 0:
		_follow(dt)
		return
	_acc = 0.0
	_skip = _husk_period(h)
	var wound: Variant = h.get(&"trauma")
	if wound is EnemyTrauma:
		wounds(wound)
	_follow(step)
	var code: int = int(h.get(&"entry")) if h.guest and h.get(&"entry") != null else entry_code(h)
	if code > 200:
		tear((code - 200) / 55.0)
	elif code > 100:
		# This body slides up in a straight line. Put it where the keyed climb has it.
		var t := (code - 100) / 100.0
		_pose_entry(&"rise", t, Vector3.UP * (1.7 * (1.0 - t) - Hunt.rise_depth(t)))
	elif code > 0:
		var t := code / 100.0
		var keyed := climb_path(t)
		_pose_entry(&"window_climb", t, Vector3(0.0, keyed.y - 1.15 * sin(PI * t), 2.3 * t - keyed.x))
	advance(step)

## One byte that tells a guest which entrance a co-op zombie is in: 1..100 over the sill, 101..200 out of the ground,
## 201..255 tearing boards.
func entry_code(h: Node3D) -> int:
	var rising := _left(h, &"rise_left")
	var tearing := _left(h, &"tear_left") if h.vault > 0.0 else 0.0
	_rise_total = maxf(_rise_total, rising) if rising > 0.0 else 0.0
	_tear_total = maxf(_tear_total, tearing) if tearing > 0.0 else 0.0
	if rising > 0.0:
		return 101 + roundi(99.0 * (1.0 - rising / _rise_total))
	if h.vault <= 0.0:
		return 0
	var gate: Variant = h.get(&"gate")
	if tearing > 0.0 and is_instance_valid(gate) and gate.boards > 0:
		return 201 + roundi(54.0 * (1.0 - tearing / _tear_total))
	return 1 + roundi(99.0 * (1.0 - clampf(h.vault / h.config.vault_time, 0.0, 1.0)))

static func _left(h: Node3D, timer: StringName) -> float:
	var value: Variant = h.get(timer)
	return value if value is float else 0.0

## Way of the root through a window (forward, up), the curve window_climb was keyed on. Same as infected_hunt.advance.
static func climb_path(t: float, far := 2.3, sill := 0.9) -> Vector2:
	var y := 1.13 * smoothstep(0.0, 0.48, t)
	y += (far - y) * smoothstep(0.38, 0.94, t)
	return Vector2(y, (sill - 0.39) * smoothstep(0.23, 0.53, t) * (1.0 - smoothstep(0.61, 0.88, t)))

func _husk_period(h: Node3D) -> int:
	detail = 0
	var cam := h.get_viewport().get_camera_3d()
	if cam == null:
		return 1
	var at := h.global_position + Vector3.UP
	var d := cam.global_position.distance_to(at)
	if d > 3.0 and not cam.is_position_in_frustum(at) and not cam.is_position_in_frustum(at + Vector3.UP * 0.8):
		detail = 2
		return 6
	if d < TUNE.near_m:
		return 1
	detail = 1 if d < TUNE.mid_m else 2
	return 2 if d < TUNE.mid_m else 4

## `fall` false: the body is on the floor already (it comes out of the ragdoll), so the keyed fall is left out.
func wounds(t: EnemyTrauma, fall := true) -> void:
	var gait := &"crawl" if born_low else t.gait()
	_no_left = t.is_severed(&"arm_l")
	_no_right = t.is_severed(&"arm_r")
	_limp = -1.0 if gait == &"limp_l" else (1.0 if gait == &"limp_r" else 0.0)
	if gait == &"crawl":
		_leg_left = t.is_severed(&"leg_l")
		_no_legs = _leg_left and t.is_severed(&"leg_r")
	if (gait == &"crawl") != _legs_gone:
		_legs_gone = not _legs_gone
		_end_act()
		if _legs_gone and fall and (_full == Full.NONE or _full == Full.KNEEL):
			_begin_full(Full.DROP, &"fall_leg", _leg_left)
		elif _full == Full.NONE:
			_snapshot(TUNE.drop_time)

## `left` = seconds until the damage, `windup` = its full length. The strike's contact frame meets left = 0.
func attack(left: float, windup: float) -> void:
	if left > 0.0:
		if not _attack or _last_wind <= 0.0:
			_begin_strike()
		if _act == null:
			return
		_act_t = _act.impact * (1.0 - clampf(left / maxf(windup, 0.05), 0.0, 1.0))
	elif _last_wind > 0.0 and _attack:
		if _last_wind > 0.12:
			_end_act()          # called off (staggered, knocked down)
		else:
			_act_t = _act.impact
			_attack = false
	_last_wind = maxf(left, 0.0)

func _begin_strike() -> void:
	_strikes += 1
	var pick := roll(40 + _strikes)
	var move := &"swipe"
	var armless := _no_left and _no_right
	var running := absf(_speed) > 2.2
	if _legs_gone:
		move = &"bite_low" if armless or pick < 0.35 else &"claw_low"
	elif armless:
		move = &"bite_lunge"
	elif running:
		move = &"run_swipe"
	elif role == &"infected_elite":
		move = &"boss_slam" if pick < 0.5 else &"swipe"
	elif _no_left or _no_right:
		move = &"swipe_one"
	elif pick < 0.30:
		move = &"lunge"
	elif pick < 0.45:
		move = &"bite"
	var left_hand := roll(80 + _strikes) < 0.5
	if _no_right:
		left_hand = true
	elif _no_left:
		left_hand = false
	act(move, running and not _legs_gone, 1.0, left_hand)
	_attack = _act != null

## The boss's shock wave. `time` runs from the warning, the fists land at `windup`.
func slam(time: float, windup: float) -> void:
	if _act_name != &"boss_slam":
		act(&"boss_slam", false, 1.0, mirrored)
	if _act == null:
		return
	_attack = false
	_act_t = _act.impact * minf(1.0, time / windup) + maxf(0.0, time - windup)

func fire() -> void:
	pass

## Flinch of a living zombie. Same arguments as death_name.
static func hit_name(local_dir: Vector3, region: StringName, force := 0.3, blast := false, speed := 0.0) -> StringName:
	if region == &"legs":
		return &"hit_leg"
	if blast and force > 0.55 and local_dir.z > 0.35:
		return &"hit_blast"
	if speed > 2.6 and region != &"head":
		return &"hit_run"
	if region == &"hips":
		return &"hit_gut"
	if local_dir.z < -0.4:
		return &"hit_behind"
	var known := EnemyAnim.hit_clip(local_dir, region)
	return known if known != &"" else &"hit_behind"

func play_hit(clip: StringName, strength := 0.5, left := false) -> void:
	if _full != Full.NONE or _attack and strength < 0.6:
		return
	_hits += 1
	var set_of: Array = HITS_OF.get(clip, [clip])
	var other := left or clip == &"hit_left"
	if clip == &"hit_leg" and not left:
		other = _limp < 0.0 if not is_zero_approx(_limp) else roll(120 + _hits) < 0.5
	act(set_of[_hits % set_of.size()], absf(_speed) > 0.8, lerpf(0.9, 1.25, clampf(strength, 0.0, 1.0)), other)
	_act_in = TUNE.hit_in

func end_hit() -> void:
	pass        # hits end on their own with a swing back into the gait

func to_state(s: StringName) -> void:
	if s == _state:
		return
	_state = s
	match s:
		&"kneel":
			_begin_full(Full.KNEEL, &"knee", _limp < 0.0 or (is_zero_approx(_limp) and mirrored))
		&"getup_back", &"getup_front":
			_begin_full(Full.GETUP, s, mirrored)
		&"combat":
			if _full == Full.KNEEL:
				var t := maxf(_full_t, 0.62)       # push up from the hand
				var clip := _full_clip
				_full = Full.NONE
				_act = clip
				_act_name = &"knee"
				_act_t = t
				_act_rate = 1.0
				_act_in = 0.0
				_act_trunk = false
				_attack = false
			elif _full != Full.NONE:
				_full = Full.NONE
				_snapshot(TUNE.fade)

## Death move for a killing shot, for the shared table of all enemies. `local_dir` = travel of the bullet in the body frame (z > 0 = from
## the front), `region` as in EnemyLook.region_of, `force` 0..1, `blast` = shotgun or explosion close by, `speed` m/s, `worn` = many small
## hits before.
static func death_name(local_dir: Vector3, region: StringName, force: float, blast: bool, speed: float, worn: bool) -> StringName:
	if region == &"legs":
		return &"death_leg"
	if blast and force > 0.55 and local_dir.z > 0.35:
		return &"death_blast"
	if speed > 2.6 and local_dir.z > -0.35:
		return &"death_run"
	if region == &"head":
		return &"death_head"
	if local_dir.z < -0.4:
		return &"death_behind"
	if absf(local_dir.x) > 0.55 or region == &"l_arm" or region == &"r_arm":
		return &"death_spin"
	if worn:
		return &"death_many"
	return &"death_gut" if region == &"hips" or force > 0.3 else &"death_crumple"

func hits_taken() -> int:
	return _hits

## Seconds into a death move at which the ragdoll should own the body.
func hand_over(move: StringName) -> float:
	var i := moves.names.find(move)
	return moves.info[i * 5 + 3] if i >= 0 else 0.0

func current_state() -> String:
	return String(_state)

## Takes a name of EnemyAnim or an own one. `left` = the shot hit the left side.
func play_death(clip: StringName, left := false) -> void:
	var set_of: Array = DEATHS_OF.get(clip, [clip])
	var move: StringName = set_of[int(roll(17) * set_of.size())]
	if _legs_gone:
		move = &"death_crumple"
	# The keyed wounds are on the right side. Without a side the zombie falls its own way.
	_begin_death(move, mirrored if DEATHS_OF.has(clip) else left)

func _begin_death(move: StringName, left := false) -> void:
	_state = &"death"
	_begin_full(Full.DEATH, move, left)
	_lie_t = 0.0
	_lie = moves.clip(rig, &"getup_back" if FACE_UP.has(move) else &"getup_front", left)
	_lie_yaw = 0.0
	if move == &"death_spin":
		_lie_yaw = deg_to_rad(-116.0 if left else 116.0)
	_snapshot(0.12)

func length_of(clip: StringName) -> float:
	return moves.length_of(clip)

## Out of the ground, `t` 0..1. The caller sinks the model by its own depth curve.
## `recoil` 0..1 throws the trunk back when a bullet hits the climber.
func rise(t: float, recoil := 0.0) -> void:
	_pose_entry(&"rise", t)
	_sample(_full_clip, _full_t, 0, COUNT)
	if recoil > 0.0:
		_out[1] *= rig.post[1].inverse() * Quaternion(Vector3.RIGHT, 0.32 * recoil) * rig.post[1]
		_out[4] *= rig.post[4].inverse() * Quaternion(Vector3.RIGHT, 0.2 * recoil) * rig.post[4]
	_write()

## Over the sill, `t` 0..1.
func climb(t: float) -> void:
	_pose_entry(&"window_climb", t)
	_sample(_full_clip, _full_t, 0, COUNT)
	_write()

## One board per loop, `t` 0..1: the board gives at 0.
func tear(t: float) -> void:
	_pose_entry(&"window_tear", fposmod(t, 1.0))

func _pose_entry(move: StringName, t: float, shift := Vector3.ZERO) -> void:
	var c := moves.clip(rig, move, mirrored)
	if _full_clip != c or _full != Full.ENTRY:
		if _full == Full.ENTRY or _entry_hold > 0:
			_snapshot(0.18)
		_full = Full.ENTRY
		_full_clip = c
		playing = move
		_act = null
	_full_t = clampf(t, 0.0, 1.0) * c.length
	_entry_hold = 2
	_entry_shift = shift

# ---------------------------------------------------------------- acts

## Plays a move once over the gait. `trunk` leaves hips and legs to the gait.
func act(move: StringName, trunk: bool, rate := 1.0, other := false) -> void:
	if _full != Full.NONE or moves.length_of(move) <= 0.0:
		return
	if _act != null and _act_mix > 0.05:
		_snapshot(0.12)
	_act = moves.clip(rig, move, other)
	_act_name = move
	_act_t = 0.0
	_act_rate = rate
	_act_in = TUNE.act_in
	_act_trunk = trunk
	_attack = false

func _end_act() -> void:
	if _act != null:
		_snapshot(TUNE.act_out)
	_act = null
	_act_name = &""
	_act_mix = 0.0
	_attack = false

func _begin_full(kind: Full, move: StringName, other: bool) -> void:
	if moves.length_of(move) <= 0.0:
		move = {Full.DEATH: &"death_crumple", Full.GETUP: &"getup_back"}.get(kind, &"knee")
	_act = null
	_act_name = &""
	_attack = false
	_full = kind
	_full_clip = moves.clip(rig, move, other)
	_full_t = 0.0
	playing = move
	if kind != Full.GETUP:
		_snapshot(TUNE.fade if kind != Full.KNEEL else 0.1)
	else:
		_snap_t = 0.0

func _snapshot(seconds: float) -> void:
	for b in COUNT:
		_snap[b] = _out[b]
	_snap_hip = _hip
	_snap_t = seconds
	_snap_len = seconds

# ---------------------------------------------------------------- one frame

func advance(dt: float) -> void:
	if not tree.active:
		return
	if _full == Full.ENTRY:
		_entry_hold -= 1
		if _entry_hold <= 0:
			_full = Full.NONE
			_snapshot(TUNE.fade)
	_snap_t = maxf(0.0, _snap_t - dt)
	if _full != Full.NONE:
		if _full != Full.ENTRY:
			_full_t += dt * (_full_rate if _full == Full.GETUP else 1.0)
			if _full == Full.KNEEL:
				_full_t = minf(_full_t, 0.62)
		_sample(_full_clip, _full_t, 0, COUNT)
		if _full == Full.ENTRY:
			_hip += _entry_shift
		elif _full == Full.DEATH and _full_t > _full_clip.length:
			_settle(dt)
		elif _full == Full.DROP and _full_t >= _full_clip.length:
			_full = Full.NONE      # lies in the first frame of the crawl
			phase = 0.0
			_snapshot(TUNE.fade)
	else:
		_locomotion(dt)
		if _act != null:
			_advance_act(dt)
	_write()

func _advance_act(dt: float) -> void:
	if not _attack:
		_act_t += dt * _act_rate
	if _act_t >= _act.length:
		_act = null
		_act_name = &""
		_act_mix = 0.0
		return
	if not _act_trunk and absf(_speed) > 0.9 and not _attack and _act_t > _act.impact:
		_act_trunk = true          # it walks on: give the legs back to the gait
		_blend(_act, _act_t, _act_mix, 0, COUNT)      # from the pose shown last, the gait alone would jump up from the knee
		_snapshot(0.16)
	var w := 1.0 if _act_in <= 0.0 else smoothstep(0.0, _act_in, _act_t)
	_act_mix = w * (1.0 - smoothstep(_act.length - TUNE.act_out, _act.length, _act_t))
	playing = _act_name
	_blend(_act, _act_t, _act_mix, TRUNK_FROM if _act_trunk else 0, TRUNK_TO if _act_trunk else COUNT)

func _locomotion(dt: float) -> void:
	var v := absf(_speed)
	var go := v > TUNE.move_from * (0.6 if _moving else 1.0)
	if go != _moving:
		_moving = go
		_first_step = go
		_snapshot(TUNE.fade)
		if _act == null and dt > 0.0 and role != &"infected_elite" and not _legs_gone:
			act(&"start" if go else &"stop", true)
	if _legs_gone:
		_step(_crawl(v), _no_left if _no_left or _no_right else _leg_left, dt)
		return
	if not _moving:
		var rate := absf(_turn)
		if rate > TUNE.turn_from:
			var step := moves.clip(rig, &"turn", _turn < 0.0)
			_idle_t += dt * clampf(rate / TUNE.turn_nominal, 0.7, 2.4)
			playing = &"turn"
			_sample(step, _idle_t, 0, COUNT)
		else:
			var rest := moves.clip(rig, idle, mirrored)
			_idle_t += dt * idle_rate
			playing = idle
			_sample(rest, _idle_t, 0, COUNT)
			_waver()
		_personal()
		return
	# A class starts a little above the point where the slower one ends, so that nobody flickers between two gaits.
	while pace < 3 and v > TUNE.class_from[pace] + TUNE.class_slack:
		pace += 1
	while pace > 0 and v < TUNE.class_from[pace - 1] - TUNE.class_slack:
		pace -= 1
	var move := _own_gait()
	var side := mirrored
	if not is_zero_approx(_limp) and v < TUNE.limp_until:
		side = _limp < 0.0      # the recorded bad leg is the right one
		move = &"shamble_limp"
	_step(move, side, dt)
	if absf(_heading) > 0.01:
		# Hips and feet travel where the body really goes, the chest keeps facing the prey.
		_out[0] = Quaternion(Vector3.UP, _heading) * _out[0]
		_out[1] = _out[1] * (rig.post[1].inverse() * Quaternion(Vector3.UP, -_heading * 0.8) * rig.post[1])
		_hip = rig.hip + Quaternion(Vector3.UP, _heading) * (_hip - rig.hip)
	_heavy_legs()
	_personal()
	if detail < 2 and dt > 0.0:
		_dangle(dt)

## Between two strikes he stands before his prey: some of the recorded idles hardly move there. He sways and breathes on top of them.
func _waver() -> void:
	if role == &"infected_elite" or detail >= 2:
		return
	var t := _idle_t
	var own := _waver_phase
	_out[3] = Quaternion(_axes[12], 0.075 * sin(t * 2.1 + own)) * Quaternion(_axes[14], 0.05 * sin(t * 1.3 + own + 1.0)) * _out[3]
	_out[5] = Quaternion(_axes[20], 0.11 * sin(t * 2.7 + own + 0.6)) * Quaternion(_axes[21], 0.13 * sin(t * 1.7 + own + 2.0)) * _out[5]
	_out[7] = Quaternion(_axes[28], 0.12 * sin(t * 2.3 + own + 1.4)) * _out[7]
	_out[11] = Quaternion(_axes[44], 0.12 * sin(t * 1.9 + own + 3.1)) * _out[11]

## The runners behind the walks and jogs lift their heels like healthy people. The dead drag them: whatever a knee bends beyond the limit of
## its class counts less, but only while the leg trails behind: on its way past the other one the foot needs the room, or it would scrape.
func _heavy_legs() -> void:
	var limit: float = TUNE.knee_from[pace]
	if limit <= 0.0 or role == &"infected_elite":
		return
	for b: int in [15, 19]:
		var straight: Quaternion = _straight[b]
		var size := straight.angle_to(_out[b])
		if size <= limit:
			continue
		var behind := 1.0 - smoothstep(-0.45, -0.1, _thigh(b - 1))
		if behind > 0.0:
			_out[b] = straight.slerp(_out[b], (limit + (size - limit) * lerpf(1.0, TUNE.knee_share, behind)) / size)

## Swing of a thigh, rad, ahead of the body = positive.
func _thigh(b: int) -> float:
	var way := (_out[b] * _down[0 if b == 14 else 1]) * rig.pre[b]      # q * v turns, v * q turns back
	return atan2(-way.z, -way.y)

## Farthest turn of a bone from its first frame over the whole clip, rad.
static func _range(c: InfectedMoves.Clip, b: int) -> float:
	var most := 0.0
	for f in c.frames:
		most = maxf(most, c.rot[b].angle_to(c.rot[f * COUNT + b]))
	return most

## Nothing that hangs on a walking corpse holds still: arms swing against the legs and come late, elbows later, the head drops with every
## step. The recordings keep what they have, only what is missing up to the measure of the class is added, so an arm that swings already
## stays as it is and one that was laid out like a board comes alive. All from the legs drawn now and the seed: the same on both PCs.
func _dangle(dt: float) -> void:
	if role == &"infected_elite":
		return
	if _loose.is_empty():
		_loose.resize(5)
	var has: PackedFloat32Array = _stiff.get(_gait, PackedFloat32Array())
	if has.is_empty():
		for b: int in [7, 11, 3]:
			has.append(_range(_gait, b))
		_stiff[_gait] = has
	var step := clampf((_thigh(18) - _thigh(14)) * 1.15, -1.0, 1.0)      # 1 = right leg ahead
	var swing: float = TUNE.arm_swing[pace]
	var down := planted & ~_landed
	_landed = planted
	var jolt: float = TUNE.step_jolt[pace] if down != 0 else 0.0
	var n := maxi(1, ceili(dt / 0.017))
	var h := dt / n
	for i in 2:
		var bone := 7 + i * 4
		var own := swing * _luck[2 + i]
		if bone == _dead:
			own *= 1.25
		else:
			own = maxf(own * 0.2, own - has[i])
		var arm := _spring(_loose[i] - Vector2(0.0, jolt * 0.35), own * (step if i == 0 else -step), TUNE.loose_rate[0] * _luck[6 + i], 0.5, n, h)
		var lag := clampf(arm.x / maxf(own, 0.05), -1.0, 1.0) * TUNE.elbow_swing * (0.5 if bone == _dead else 1.0)
		var elbow := _spring(_loose[2 + i], lag, TUNE.loose_rate[1] * _luck[8 + i], 0.5, n, h)
		_loose[i] = arm
		_loose[2 + i] = elbow
		_out[bone] = Quaternion(_axes[bone * 4], arm.x) * _out[bone]
		var bend := maxf(0.0, TUNE.elbow_swing * 0.4 + elbow.x)
		_out[bone + 1] = _out[bone + 1] * Quaternion(_axes[bone * 4 + 7], -bend if i == 0 else bend)
	_loose[4] = _spring(_loose[4] - Vector2(0.0, jolt * _luck[int(down == 1)]), 0.0, TUNE.loose_rate[2] * _luck[10], 0.32, n, h)
	# The shoulders go against the hips, a little to the side of the leg that stands. Never more than a person's: he must not roll.
	var yaw := maxf(0.0, float(TUNE.chest_swing) - has[2]) * -step
	_out[3] = Quaternion(_axes[13], yaw) * _out[3]
	_out[5] = Quaternion(_axes[20], _loose[4].x) * Quaternion(_axes[22], sin(phase * TAU + _luck[5]) * TUNE.head_roll) * _out[5]

static func _spring(s: Vector2, goal: float, w: float, damp: float, n: int, h: float) -> Vector2:
	for k in n:
		s.y += ((goal - s.x) * w * w - s.y * 2.0 * damp * w) * h
		s.x += s.y * h
	s.x = clampf(s.x, -1.1, 1.1)
	return s

## The gait of the present class. Drawn once, at the first step, from slot and own speed; both are the same on host and guest.
func _own_gait() -> StringName:
	if gaits.is_empty():
		for kind in 4:
			var list: Array = BOSS[kind] if role == &"infected_elite" else CLASSES[kind]
			var move: StringName = list[slot % list.size()]
			var low: float = 0.0 if kind == 0 else TUNE.class_from[kind - 1]
			var high: float = INF if kind == 3 else TUNE.class_from[kind]
			if list.size() % 2 == 0 and goal > low - TUNE.class_slack and goal < high + TUNE.class_slack:
				var partner: StringName = list[(slot + list.size() / 2) % list.size()]
				var misfit := absf(log(goal / (moves.speed_of(move) * rig.size * size)))
				if misfit > TUNE.stretch and absf(log(goal / (moves.speed_of(partner) * rig.size * size))) < misfit:
					move = partner
			gaits.append(move)
	return gaits[pace]

## Phase of `c` whose legs are nearest to the pose shown now, so that a change of gait goes on with the same step.
func _same_step(c: InfectedMoves.Clip) -> float:
	var best := 0
	var most := -INF
	for f in range(0, c.frames, 2):
		var like := 0.0
		for b: int in LEGS:
			like += absf(c.rot[f * COUNT + b].dot(_out[b]))
		if like > most:
			most = like
			best = f
	return float(best) / c.frames

## Runs one gait. Its phase follows the way really travelled, so a foot that is down stays where it is.
func _step(move: StringName, side: bool, dt: float) -> void:
	if move != _gait_name or side != _gait_side or _first_step:
		if _gait_name != &"" and _snap_t <= 0.0:
			_snapshot(TUNE.change)
		if _gait_name != &"" and not _legs_gone:
			phase = _same_step(moves.clip(rig, move, side))
		_gait_name = move
		_gait_side = side
		_first_step = false
		_gait = moves.clip(rig, move, side)
	phase = fposmod(phase + clampf(_speed / (_gait.speed * size), -TUNE.max_rate, TUNE.max_rate) * dt / _gait.length, 1.0)
	playing = move
	_sample(_gait, phase * _gait.length, 0, COUNT)

func _crawl(v: float) -> StringName:
	if _no_left or _no_right:
		return &"crawl_arm"
	if _no_legs:
		return &"crawl"
	return &"crawl_rush" if v > TUNE.crawl_rush_from + (0.0 if _gait_name == &"crawl_rush" else 0.2) else &"crawl_leg"

func _personal() -> void:
	_out[3] *= _lean[0]
	_out[4] *= _lean[1]
	_out[7] *= _lean[2]
	_out[11] *= _lean[3]
	if _dead > 0 and _moving:
		_out[_dead] = _out[_dead].slerp(_hang[0], TUNE.dead_arm)      # swings from the shoulder, elbow and hand hang
		_out[_dead + 1] = _hang[1]
		_out[_dead + 2] = _hang[2]

## After a death move without a ragdoll: sink from the last pose flat to the floor and stay there.
func _settle(dt: float) -> void:
	_lie_t = minf(TUNE.lie_time, _lie_t + dt)
	var w := pow(_lie_t / TUNE.lie_time, 1.7)
	var turn := Quaternion(Vector3.UP, _lie_yaw)
	for b in COUNT:
		var q := _lie.rot[b]
		_out[b] = _out[b].slerp(turn * q if b == 0 else q, w)
	_hip.y = lerpf(_hip.y, _lie.hip[0].y, w)

func _sample(c: InfectedMoves.Clip, t: float, from: int, to: int) -> void:
	var at := t * FPS
	if c.loop:
		at = fposmod(at, float(c.frames))
	else:
		at = clampf(at, 0.0, c.frames - 1.0)
	var i := int(at)
	var j := i + 1
	if j >= c.frames:
		j = 0 if c.loop else i
	var k := at - i
	var rot := c.rot
	var out := _out
	i = mini(i, c.frames - 1)
	if from == 0:
		_hip = c.hip[i].lerp(c.hip[j], k)
		planted = c.feet[i] & c.feet[j]
	var p := i * COUNT
	var n := j * COUNT
	if detail == 0:
		for b in range(from, to):
			out[b] = rot[p + b].slerp(rot[n + b], k)
	else:
		if k > 0.5:
			p = n
		for b in range(from, to):
			out[b] = rot[p + b]

func _blend(c: InfectedMoves.Clip, t: float, w: float, from: int, to: int) -> void:
	if w <= 0.001:
		return
	if w >= 0.999:
		_sample(c, t, from, to)
		return
	var at := t * FPS
	at = fposmod(at, float(c.frames)) if c.loop else clampf(at, 0.0, c.frames - 1.0)
	var i := mini(int(at), c.frames - 1)
	var j := i + 1
	if j >= c.frames:
		j = 0 if c.loop else i
	var k := at - i
	var rot := c.rot
	var out := _out
	if from == 0:
		planted &= c.feet[i] & c.feet[j]
		_hip = _hip.lerp(c.hip[i].lerp(c.hip[j], k), w)
	var p := i * COUNT
	var n := j * COUNT
	for b in range(from, to):
		out[b] = out[b].slerp(rot[p + b].slerp(rot[n + b], k), w)

func _write() -> void:
	var out := _out
	var bone := rig.bone
	var sk := skeleton
	if _snap_t > 0.0:
		var w := smoothstep(0.0, 1.0, 1.0 - _snap_t / _snap_len)
		for b in COUNT:
			out[b] = _snap[b].slerp(out[b], w)
		_hip = _snap_hip.lerp(_hip, w)
	sk.set_bone_pose_position(bone[0], _hip)
	if detail >= 2:
		for b in FAR_BONES:
			sk.set_bone_pose_rotation(bone[b], out[b])
		return
	for b in COUNT:
		sk.set_bone_pose_rotation(bone[b], out[b])
