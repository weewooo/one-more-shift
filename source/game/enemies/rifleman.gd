class_name Rifleman
extends CharacterBody3D
## Human rifleman (T3.1). Mixamo mercenary model, AnimationTree locomotion + aim/fire/hit layers, bone hitboxes (head = HEAD zone),
## EnemyBrain decisions, NavigationAgent3D movement between `cover_point` markers, Launchable contract (launch / suspend /
## is_launched) with a PhysicalBoneSimulator3D ragdoll, getup, death. All time goes through its own LocalTime (never Engine.time_scale).

enum Mode { ALIVE, RAGDOLL, GETUP, DYING, GONE }

signal spotted(enemy: Rifleman)
signal shot(enemy: Rifleman, from: Vector3, to: Vector3)
signal helmet_lost(enemy: Rifleman)
signal grenade_thrown(enemy: Rifleman, grenade: Node3D)
signal melee_hit(enemy: Rifleman)
signal shield_ripped(enemy: Rifleman)
signal shield_hit(enemy: Rifleman, point: Vector3)
signal crippled(enemy: Rifleman, zone: StringName)   ## a wound changed what this body can do

const COVER_GROUP := &"cover_point"
const Difficulty := preload("res://game/settings/difficulty.gd")
const EnemyParts = preload("res://game/data/enemies/enemy_attachments.gd")
const DEFAULT_CONFIG := "res://game/data/enemies/rifleman.tres"
const EYE := 1.6
const ACCEL := 14.0
const HURT_PAUSE := 1.1         ## s without a shot of his own after he was hit
const HIT_COOLDOWN := 0.55
static var _corpses: Array = []
static var _claimed := {}   ## cover marker -> enemy

@export var config: EnemyConfig
@export var variant: StringName = &"rifleman"
@export var skin_b := false           ## mercenary_b.glb variant
@export var ai_enabled := true
@export var patrol_radius := 7.0

var equipment_seed := -1
var attachment_ids: Array[String] = []
var _reload_scale := 1.0
var _base_config: EnemyConfig
var damageable: Damageable
var local_time: LocalTime
var brain: EnemyBrain
var anim: EnemyAnim
var physical: EnemyPhysical
var skeleton: Skeleton3D
var nav: NavigationAgent3D
var mode := Mode.ALIVE
var launch_tags: Array = []
var target_radius := 0.5
var hitboxes: Array[Hitbox] = []
var shots_fired := 0
var sees_player := false
var home := Vector3.ZERO
var puppet: RefCounted      ## guest of a network session: game/net/enemy_puppet.gd moves this body, no thinking

var _gear: Node3D
var _fall_grip := Transform3D.IDENTITY
var _grip_frame := Basis.IDENTITY
var _grip_fitted := false
var _grip_rest := Vector3.ZERO      ## barrel in the body frame while nothing hurts
const GRIP_SWING := 0.6             ## rad a hit may turn it from there
var _stock_reach := 0.0
var _support_reach := 0.0
var _masked_rig := false
var _tip: Node3D
var _gear_meshes: Array[MeshInstance3D] = []
var _right_hand: int
var _left_hand: int
var _model: Node3D
var _mesh: MeshInstance3D
var _player: Node3D
var _hv := Vector3.ZERO
var _vy := 0.0
var _anim_state := &"combat"
var _fire_cd := 0.0
var _burst_left := 0
var _pause := 0.0
var _aim_gap := 0.0
var _stun := 0.0
var _hit_cd := 0.0
var _strafe_dir := 1.0
var _blocked_time := 0.0
var _refresh_goal := true
var _goal_cd := 0.0
var _pending_plan := -1
var _sound_gap := 0.0
var _health_probe := 0.0
var _sight_probe := 0.0
var _hunt_sight := false
var _strafe_t := 0.0
var _repos_t := 3.0
var _spot := Vector3.ZERO
var _has_spot := false
var _cover: Node3D
var _head_bone: int
var _look_yaw := 0.0
var _previous_cover: Node3D
var _model_base_y := 0.0
var _prev_state := EnemyBrain.State.IDLE
var _patrol_t := 2.0
var _patrol_to := Vector3.ZERO
var _patrol_go := false
var _guard_entry := Vector3.ZERO
var _posted := false
var _mark: Label3D
var _dead := false
var _dead_t := 0.0
var _fade := -1.0
var _getup_t := 0.0
var _getup_len := 0.0
var _last_clip := &""
var board: SquadBoard
var waits := false           ## Push: his turn has not come yet. Noise and calls do not fetch him from his post, only who comes near or shoots at him
const WAIT_SIGHT := 11.0     ## m he sees in that time
var stays := false           ## Push: the player has left his hall. He fights from where he is and follows nobody
var look: EnemyLook
var foot: EnemyFootIK
const StumpGait := preload("res://game/enemies/stump_gait.gd")
const AMMO_HIPS := 0.45              ## m of the hips over the floor from which a dead man counts as lying
const AMMO_WAIT := 3.5               ## s at most, whatever he leans on
var _ammo_due := false
const LowCrawl := preload("res://game/enemies/low_crawl.gd")
const CRAWL_LOW := 0.50              ## rad the trunk of a crawling soldier lies lower than keyed
const CRAWL_LOW_AIM := 0.32
const LIMP_FALL_FROM := 2.3          ## m/s: a zombie this fast falls flat when a foot goes
var stump_gait: StumpGait            ## only while a foot or shin is missing
var helmet_on := false
var order := 0
var grenades_thrown := 0
var melee_strikes := 0
var last_callout: StringName = &""
var _helmet: Node3D
var _turn_hold := 0.0
const Hunt := preload("res://game/enemies/infected_hunt.gd")
var kit: EnemyKit               ## the reusable body, see EnemyKit
var hunt: Hunt
var _melee_t := 0.0
var _melee_cd := 0.0
var _throw_t := 0.0
var _throw_cd := 6.0
var _throw_to := Vector3.ZERO
var _dodge_t := 0.0
var _dodge_dir := Vector3.ZERO
var _scan_t := 0.0
var _look_pt := Vector3.ZERO
var _look_t := 0.0
var _lod_acc := 0.0
var _lod_motion := Vector3.ZERO
var _prev_yaw := 0.0
var _turn_rate := 0.0
var _step_dist := 0.0
var _face := Vector3.ZERO
var _glint: MeshInstance3D
var _tele_t := 0.0          ## > 0 while the pre-burst telegraph runs
var _tele_len := 0.0
var _warned := false        ## the first burst of an engagement has been telegraphed long and opened with a miss
var _warn_shot := false
const CoverPlan := preload("res://game/enemies/cover_plan.gd")
var _cover_plan := CoverPlan.new()
var _peeking := false
var _blind := false         ## current burst is blind fire over the cover
var trauma := preload("res://game/enemies/enemy_trauma.gd").new()
var _search_yaw := 0.0
var react: EnemyReact
const Injury := preload("res://game/enemies/enemy_injury.gd")
var injury := Injury.new()
var crawl_dist := 0.0
const WOUND_TUNE: WoundTuning = preload("res://game/data/gore/wound_tuning.tres")
var _wound_info := {}
const HitReact := preload("res://game/enemies/hit_react.gd")
const HitAfter := preload("res://game/enemies/hit_after.gd")
const GunCarry := preload("res://game/enemies/gun_carry.gd")
var gun_carry := GunCarry.new()      ## where the gun is from the first stagger until he aims again
const Push := preload("res://game/data/enemies/bullet_push.gd")
const Footing := preload("res://game/enemies/footing.gd")
var footing := Footing.new()        ## balance under fire: what is left of it
var hit_react := HitReact.new()     ## living body under fire
var after := HitAfter.new()         ## the way from the physical body back into the animation
var _pose_step := 0.0               ## s of the pose written in this tick, 0 = none
var _getup_c := 0.0                 ## s of the clip that are over
var _getup_wait := 0.0              ## a hit while he gets up holds him for a moment
var _shot_frame := -10              ## physics frame of the last bullet that hit
var _shot_info := {}
var _sidearm := 0.0           ## hand that holds the drawn sidearm: -1 left, 1 right, 0 = none
var _draw_t := -1.0           ## s until the sidearm is out
var _rounds_left := -1        ## bursts left in the gun of a man who cannot reload, -1 = enough
var _lost_gun: RigidBody3D
var _aim_dir := Vector3.ZERO  ## one-handed gun: world direction it points in
var _shot_t := 9.0            ## s since his last shot
var _prone_t := -1.0          ## s since he went down without a leg
var _ground := Vector3.UP     ## floor normal under a crawler, in his own frame
var _model_turn := Quaternion.IDENTITY
var _wound_stagger := false   ## the wound model already staggered him for the current hit
var _stumble_dir := Vector3.ZERO
var _laser: MeshInstance3D
var _drop: RigidBody3D       ## the weapon this corpse dropped (freed with the corpse)
var _dropped := false
var _last_hurt_frame := -10
var _aim_w := 0.0          ## 0..1 weight of the weapon aim correction
var aim_error_deg := 0.0   ## weapon axis vs target after the aim layer (probe / tests)
var head_lean_deg := 0.0   ## head axis lean from rest after the head-level layer (probe / tests)
var _flinch_t := 0.0
var _blast_t := 0.0          ## s until it runs from a noticed blast, < 0 = missed this one
var _blast_wait := 0.0
var _blast_scan := 0.0
var _lane_scan := 0.0
var _lane_dir := Vector3.ZERO
var _reload_probe := 0.0
const EnemyShield := preload("res://game/enemies/enemy_shield.gd")
const GunEdges := preload("res://game/enemies/gun_edges.gd")
var shield: RipPart           ## the part the hook tears off (game/combat/rip_part.gd)
var guard: EnemyShield        ## its bullet blocker
var _thrown := false
var _track := preload("res://game/enemies/enemy_aim.gd").new()
var _air := false             ## the player is swinging or jumping above the ground right now
var _air_scan := 0.0
var _air_dodge := 0.0
var _cut_scan := 0.0
var _roof := false            ## on the way to a roof post against a swinging player, or holding it (`_spot`)
var _roof_scan := 0.0
const ROOF_POSTS := 2         ## per squad
var _charge_wind := 0.0
var _charge_t := 0.0
var _charge_cd := 0.4
var _charge_dir := Vector3.ZERO
var charges := 0
var _target_scan := 0.0
var _burst_blind := false    ## current burst pins a hidden player instead of aiming at a visible one
var _search_slot := -1
var _search_leg := 0
var _search_at := Vector3.ZERO
var _search_wait := 0.0
var _stride_n := 1           ## physics ticks covered by the current update (one thought, one collision move)
var _glide := Vector3.ZERO   ## travel per tick while the rest of a folded move is played out
var _glide_yaw := 0.0
var _glide_left := 0
var _glide_scale := 1.0
var _step_wait := 0.0
static var _turn := 0        ## running number, spreads the thoughts of a group over the ticks
var _pose_frame := -1        ## rendered frame that already has a fresh pose
var _skip := 0
var _skip_dt := 0.0
var _anim_left := 0
var _bend := Vector3.ZERO    ## cached sidestep around running mates
var _bend_at := 0
var flanks_done := 0         ## diagnostics: flank routes walked to the end
var _soft_fall := false      ## physical reaction to a hit, not a launch
var _keep_mind := false      ## stumbled but stayed on its feet: keeps contact and target
var stumbles := 0
var falls := 0

const INFECTED := {
	&"infected": preload("res://game/data/enemies/infected.tres"),
	&"infected_runner": preload("res://game/data/enemies/infected_runner.tres"),
	&"infected_elite": preload("res://game/data/enemies/infected_elite.tres"),
}

## Set before the enemy enters the scene: he arrives unseen and is put together over the next frames, a part each. Whole he takes
## 3 to 7 ms. Until `built` he is in no group, feels nothing and does nothing.
var in_parts := false
var built := false
var _part := 0

func _process(_dt: float) -> void:
	if built or not _build_next():
		set_process(false)

func _ready() -> void:
	# Resolve before any mesh, loadout or brain is created. Survival cannot fall
	# through to the generic rifleman, even if an old spawn record has no variant.
	var supplied := config.role if config != null else &""
	if get_tree().get_meta(&"oms_survival", false) or String(variant).begins_with("infected") \
			or String(supplied).begins_with("infected") or (config != null and config.weapon == &"claws"):
		variant = variant if INFECTED.has(variant) else (supplied if INFECTED.has(supplied) else &"infected")
		if config == null or supplied != variant or config.weapon != &"claws" or config.melee_range <= 0.0:
			config = INFECTED[variant]
	if config == null:
		match variant:
			&"flanker":
				config = load("res://game/data/enemies/flanker.tres")
			&"heavy":
				config = load("res://game/data/enemies/heavy.tres")
			&"shotgunner":
				config = load("res://game/data/enemies/shotgunner.tres")
			&"rusher":
				config = load("res://game/data/enemies/rusher.tres")
			&"marksman":
				if equipment_seed >= 0 and equipment_seed % 2 == 1:
					config = load("res://game/data/enemies/marksman_dmr.tres")
				else:
					config = load("res://game/data/enemies/marksman.tres")
			&"shield", &"shieldbearer":
				config = load("res://game/data/enemies/shieldbearer.tres")
			&"brute":
				config = load("res://game/data/enemies/brute.tres")
			&"sentinel":
				config = load("res://game/data/enemies/sentinel.tres")
			&"grenadier":
				config = load("res://game/data/enemies/rifleman_b.tres")
			_:
				config = load(DEFAULT_CONFIG)
	if config.weapon == &"claws":
		hunt = Hunt.new()
		hunt.ways = HordeWays.new(equipment_seed if equipment_seed >= 0 else hash(position), config.run_speed)
		_refresh_goal = false
		hunt.hand = -1.0 if (equipment_seed if equipment_seed >= 0 else hash(position)) % 2 == 0 else 1.0
		hunt.age = absf(sin(float(hash(position))))
	_base_config = config
	config = _base_config.duplicate() as EnemyConfig
	if skin_b and config.role == &"rifleman":
		config.model_path = (load("res://game/data/enemies/rifleman_b.tres") as EnemyConfig).model_path
	if hunt != null:
		config.fire_range = 0.0
		config.grenade_cooldown = 0.0
		config.drop_weapon = false
		config.helmet = false
		config.laser = false
		attachment_ids.clear()
	elif DailySeed.active(get_tree()).is_empty():
		attachment_ids = EnemyParts.select_parts(config, equipment_seed if equipment_seed >= 0 else hash(position))
		_reload_scale = EnemyParts.tune(config, attachment_ids)
	home = global_position
	collision_layer = 8
	collision_mask = 1 | 8
	floor_snap_length = 0.35
	var cs := CollisionShape3D.new()
	cs.name = "Body"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	local_time = LocalTime.new()
	local_time.name = "LocalTime"
	add_child(local_time)
	damageable = Damageable.new()
	damageable.name = "Damageable"
	damageable.max_health = config.max_health
	add_child(damageable)
	damageable.damaged.connect(_on_damaged)
	damageable.died.connect(_on_died)
	nav = NavigationAgent3D.new()
	nav.name = "NavigationAgent3D"
	# The baked floor sits one cell above the collider. Keep slope waypoints within reach of the feet.
	nav.path_height_offset = 0.25
	nav.path_desired_distance = 0.6
	nav.target_desired_distance = 0.8
	nav.radius = 0.4
	nav.height = 1.8
	nav.avoidance_enabled = false
	add_child(nav)
	brain = EnemyBrain.new(config)
	react = EnemyReact.new(config)
	injury.infected = hunt != null
	injury.boss = config.role == &"infected_elite"
	injury.born_low = config.crawls
	if in_parts:
		hide()
		set_physics_process(false)
		collision_layer = 0
		return
	while _build_next():
		pass
	set_process(false)

## The next part of the body. False when he is complete.
func _build_next() -> bool:
	var _tp := GenProf.t()
	_part += 1
	match _part:
		1:
			_build_model()
			GenProf.mark("enemy.model", _tp)
		2:
			_build_gear()
			GenProf.mark("enemy.gear", _tp)
		3:
			_build_senses()
			GenProf.mark("enemy.senses", _tp)
		4:
			_build_wounds()
			GenProf.mark("enemy.wounds", _tp)
		_:
			_wake_up()
			GenProf.mark("enemy.pose", _tp)
			return false
	return true

func _build_senses() -> void:
	if config.shield:
		guard = EnemyShield.new()
		shield = guard.build(self)
		shield.ripped.connect(_on_shield_ripped)
		brain.shielded = true
	_model_base_y = _model.position.y
	_model_turn = _model.quaternion
	_head_bone = skeleton.find_bone(EnemyRig.P + "Head")
	look = EnemyLook.new()
	look.setup(skeleton, self)
	foot = EnemyFootIK.new()
	foot.setup(skeleton, self)
	hit_react.setup(skeleton, self)
	hit_react.infected = hunt != null
	footing.setup(config, hunt != null)
	hit_react.heavy = 1.8 if config.heavyweight or config.role == &"infected_elite" else (1.3 if config.role == &"heavy" else 1.0)
	_listen(true)
	board = SquadBoard.for_key(get_parent().get_instance_id() if get_parent() != null else 0)
	board.join(self)
	board.callout.connect(_on_squad_callout)
	_throw_cd = config.grenade_cooldown * 0.4
	physical = EnemyPhysical.new()
	physical.name = "Physical"
	add_child(physical)
	physical.setup(skeleton, config, local_time, [self])
	physical.impact.connect(_on_impact)
	physical.settled.connect(_on_settled)
	physical.caught.connect(_on_caught)

func _build_wounds() -> void:
	_mark = Label3D.new()
	_mark.text = "!"
	_mark.font_size = 96
	_mark.pixel_size = 0.004
	_mark.modulate = Color(1.0, 0.25, 0.15)
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.no_depth_test = true
	_mark.position = Vector3(0, 2.25, 0)
	_mark.visible = false
	add_child(_mark)
	# Wound model of docs/GORE.md: it reports stages and lost limbs, this body answers with behaviour.
	trauma.wounded.connect(_on_wounded)
	trauma.severed.connect(_on_severed)
	trauma.attach(self)
	if config.crawls:
		_set_height(0.62)

func _wake_up() -> void:
	# Only expose the hit zones once reactions, physics and wounds are ready.
	for hb in hitboxes:
		hb.damageable = damageable
		hb.collision_layer = 2
	add_to_group(&"enemy")
	add_to_group(&"launchable")
	# A frame can be drawn before the first tick. It must never show the bind pose. The first call only starts the tree.
	anim.advance(0.0)
	anim.advance(0.001)
	# Enemies that arrive together do not think and pose in the same ticks.
	_turn += 1
	_skip = -(_turn % 4)
	_anim_left = 1 + int(get_instance_id() / 2 % 3)
	if in_parts:
		collision_layer = 8
		show()
		set_physics_process(true)
		reset_physics_interpolation()
	built = true

## The streamer already moved our parent. Only cached world points need the same offset.
func rebase_world(d: Vector3) -> void:
	home -= d
	_spot -= d
	_patrol_to -= d
	_guard_entry -= d
	_throw_to -= d
	_look_pt -= d
	_search_at -= d
	_track.rebase(d)
	nav.target_position -= d
	if hunt != null:
		hunt.ways.restart()
	brain.rebase_world(d)
	foot.rebase_world(d)

func _enter_tree() -> void:
	if is_node_ready():   # pooled / re-parented enemy: _ready does not run again
		_listen(true)
		board = SquadBoard.for_key(get_parent().get_instance_id() if get_parent() != null else 0)
		board.join(self)
		if not board.callout.is_connected(_on_squad_callout):
			board.callout.connect(_on_squad_callout)

## The body goes back to its pool, whoever frees this enemy.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE or kit == null or OS.get_thread_caller_id() != OS.get_main_thread_id():
		return
	if is_instance_valid(physical):
		physical.stop()
	kit.give()

func _exit_tree() -> void:
	_cancel_knife()
	_listen(false)
	_release_cover()
	SquadBoard.release_fire(self)
	if board != null:
		board.leave(self)
		if board.callout.is_connected(_on_squad_callout):
			board.callout.disconnect(_on_squad_callout)

## Brain and reactions keep the same local resource while difficulty changes.
func _apply_difficulty(key: StringName = &"") -> void:
	if key not in [&"", &"difficulty_speed", &"difficulty_accuracy", &"difficulty_aggression"]:
		return
	var tree := get_tree()
	Difficulty.tune_enemy(config, _base_config, Difficulty.scale(tree, &"speed"),
			Difficulty.scale(tree, &"accuracy"), Difficulty.scale(tree, &"aggression"))

## Reapply current tuning when pooled enemies reconnect to the autoloads.
func _listen(on: bool) -> void:
	var events := get_node_or_null("/root/Events")
	var settings := get_node_or_null("/root/GameSettings")
	var pairs := []
	if events != null:
		pairs.append_array([[events.shot_fired, _hear_shot], [events.noise_made, hear_noise]])
	if settings != null:
		if on:
			_apply_difficulty()
		pairs.append([settings.changed, _apply_difficulty])
	for pair in pairs:
		var sig: Signal = pair[0]
		var cb: Callable = pair[1]
		if on and not sig.is_connected(cb):
			sig.connect(cb)
		elif not on and sig.is_connected(cb):
			sig.disconnect(cb)

func _build_model() -> void:
	var _tk := GenProf.t()
	kit = EnemyKit.take(self, config.model_path)
	GenProf.mark("enemy.kit", _tk)
	_tk = GenProf.t()
	_model = kit.model
	add_child(_model)
	skeleton = kit.skeleton
	_mesh = kit.mesh
	if hunt != null:
		anim = InfectedAnim.new(equipment_seed if equipment_seed >= 0 else hash(position), config.role, InfectedAnim.next_slot())
		anim.build(_model, skeleton, kit.library(), config.getup_speed)
		_model.scale = Vector3.ONE * (anim as InfectedAnim).size
	else:
		anim = kit.gun_anim(config.getup_speed)
	GenProf.mark("enemy.anim", _tk)
	_tk = GenProf.t()
	hitboxes = kit.hitboxes.duplicate()
	if in_parts:
		for hb in hitboxes:
			hb.collision_layer = 0
	if hunt == null:
		_apply_tint()
	GenProf.mark("enemy.tint", _tk)

func _build_gear() -> void:
	_right_hand = skeleton.find_bone(EnemyRig.P + "RightHandMiddle1")
	_left_hand = skeleton.find_bone(EnemyRig.P + "LeftHandMiddle1")
	assert(_left_hand >= 0 and _right_hand >= 0)
	if hunt != null:
		var bloom := BoneAttachment3D.new()
		bloom.name = "Bloom"
		bloom.bone_name = EnemyRig.P + "Spine2"
		skeleton.add_child(bloom)
		_gear = bloom
		_tip = bloom
		# Only the skeleton and clips are shared. Never display the source uniform,
		# even if the creature skin failed to build.
		var original := _mesh.mesh
		_mesh.hide()
		_mesh.material_override = null
		preload("res://game/enemies/infected_skin.gd").apply(self)
		_mesh.visible = _mesh.mesh != null and _mesh.mesh != original
		return
	if config.melee_range > 0.0:
		_build_knife()
		return
	var id := config.weapon
	_stock_reach = EnemySkin.STOCK_REACH.get(id, EnemySkin.STOCK_REACH[&"ar"])
	_support_reach = EnemySkin.SUPPORT_REACH.get(id, EnemySkin.SUPPORT_REACH[&"ar"])
	_masked_rig = config.model_path.ends_with("mercenary_b.glb")
	var _tg := GenProf.t()
	_gear = EnemySkin.gun(id, attachment_ids)
	GenProf.mark("enemy.gun", _tg)
	_tg = GenProf.t()
	_gear.name = "Equipment"
	add_child(_gear)
	for child in _gear.find_children("*", "MeshInstance3D", true, false):
		_gear_meshes.append(child)
	_tip = _gear.find_child("Muzzle", true, false) as Node3D
	assert(_tip != null)
	_gun_hull = _outline(StringName("%s%s" % [id, attachment_ids]))
	GenProf.mark("enemy.outline", _tg)
	_glint = EnemyFx.make_glint(_tip)
	if config.laser:
		_laser = EnemyFx.make_laser(self)
	if config.helmet:
		_build_helmet()
	_update_gear()

static var _outlines := {}
var _gun_hull := PackedVector3Array()

## Upper and lower edge of the gun every few centimetres, in the frame of the trigger hand. Shared per weapon and fittings.
func _outline(key: StringName) -> PackedVector3Array:
	if _outlines.has(key):
		return _outlines[key]
	var edges := GunEdges.of(_gear)
	var top: Dictionary = edges[0]
	var low: Dictionary = edges[1]
	var out := PackedVector3Array()
	for slot in top:
		out.append((top[slot] as Vector3) - Vector3(0, 0.04, 0))   # the gun hangs 4 cm under the middle finger
		out.append((low[slot] as Vector3) - Vector3(0, 0.04, 0))
	_outlines[key] = out
	return out

func _build_knife() -> void:
	var att := BoneAttachment3D.new()
	att.name = "Equipment"
	att.bone_name = EnemyRig.P + "RightHand"
	skeleton.add_child(att)
	_gear = att
	var knife := MeshInstance3D.new()
	knife.mesh = EnemySkin.knife()
	att.add_child(knife)
	_gear_meshes.append(knife)
	if config.weapon == &"fists":
		knife.mesh = null
	_tip = Node3D.new()
	_tip.position = Vector3(0, 0.26, 0)
	att.add_child(_tip)

func _build_helmet() -> void:
	var att := BoneAttachment3D.new()
	att.name = "Helmet"
	att.bone_name = EnemyRig.P + "Head"
	skeleton.add_child(att)
	var shell := MeshInstance3D.new()
	shell.mesh = preload("res://assets/characters/art02/helmet.res")
	shell.scale = Vector3(1.12, 1.09, 1.10)
	shell.material_override = EnemySkin.shell_material()
	att.add_child(shell)
	_helmet = att
	helmet_on = true
	_gear_meshes.append(shell)

## Kit-ID skins (same bind order and animation library as the source GLBs) + per-role field kit (GP-2.3, EnemySkin).
func _apply_tint() -> void:
	EnemySkin.apply(_mesh, config.model_path, config.role, config.helmet)
	var plate := skeleton.get_node_or_null("HeavyPlate") if skeleton != null else null
	if plate != null:
		_gear_meshes.append(plate.get_child(0) as MeshInstance3D)   # fades with the corpse

## Fit each new clip pose once, never feeding corrected hand placement back
## into the next aim calculation on frames skipped by the animation LOD.
## The line between the hands says where the gun points. A hurt arm that lets go of it must not swing the barrel round behind him.
func _calm_grip(axis: Vector3) -> Vector3:
	if not hit_react.active() and not look.dangling and not look.holding:
		_grip_rest = axis
	elif not _grip_rest.is_zero_approx():
		var off := _grip_rest.angle_to(axis)
		if off > GRIP_SWING:
			var about := _grip_rest.cross(axis)
			return _grip_rest.rotated(about.normalized(), GRIP_SWING) if about.length_squared() > 1e-6 else _grip_rest
	return axis

func _fit_grip(lod: int) -> void:
	var had_grip := _grip_fitted
	_grip_fitted = false
	if lod >= 2 or config.melee_range > 0.0 or mode != Mode.ALIVE:
		return
	var axis := skeleton.global_basis * (skeleton.get_bone_global_pose(_left_hand).origin \
			- skeleton.get_bone_global_pose(_right_hand).origin)
	var facing := global_basis
	var inverse := facing.inverse()
	if axis.length_squared() < 0.001:
		axis = -facing.z
	axis = facing * _calm_grip(inverse * axis.normalized())
	axis = look.clear_vest(axis, _aim_w)
	var up := Vector3.RIGHT if absf(axis.normalized().y) > 0.98 else Vector3.UP
	var frame := Basis.looking_at(axis, up)
	# A hit can swing the support arm away in one tick. Give the weapon inertia
	# before solving both hands, keeping actual aiming and firing responsive.
	var turn := 0.0
	if had_grip and hit_react.active() and _aim_w < 0.55 and _burst_left <= 0:
		turn = 3.8 * _pose_step
	frame = look.fit_grip(frame, _stock_reach, _support_reach, _aim_w, _masked_rig, _gun_hull, facing * _grip_frame, turn)
	_grip_frame = inverse * frame
	_grip_fitted = true

func _update_gear() -> void:
	if config.melee_range > 0.0:
		return
	if gun_carry.live and mode in [Mode.RAGDOLL, Mode.GETUP, Mode.ALIVE] and not _one_hand_gun():
		_gear.global_transform = gun_carry.placed(self)
		return
	# The support hand can leave the gun while airborne. Keep the trigger
	# hand fixed to its physical forearm until the stand-up blend takes over.
	if mode == Mode.RAGDOLL:
		_gear.global_transform = _keep_out((physical.by_name[_gun_arm()] as PhysicalBone3D).global_transform * _fall_grip)
		return
	if _one_hand_gun() and mode in [Mode.ALIVE, Mode.GETUP]:
		var fist := skeleton.to_global(skeleton.get_bone_global_pose(_left_hand if _sidearm < 0.0 else _right_hand).origin)
		var ahead := _aim_dir if not _aim_dir.is_zero_approx() else -global_basis.z
		if injury.crawling() and _aim_w < 1.0:      # dragged along flat on the floor, never with the muzzle in it
			ahead = ahead.lerp(-global_basis.z + Vector3.UP * 0.06, 1.0 - _aim_w).normalized()
		var held_alone := Basis.looking_at(ahead, Vector3.RIGHT if absf(ahead.normalized().y) > 0.98 else Vector3.UP)
		var at := Transform3D(held_alone, fist - held_alone.y * 0.04)
		_gear.global_transform = _still_loose(at)
		return
	var right := skeleton.to_global(skeleton.get_bone_global_pose(_right_hand).origin)
	var frame := global_basis * _grip_frame
	if not _grip_fitted or mode != Mode.ALIVE:
		var axis := skeleton.to_global(skeleton.get_bone_global_pose(_left_hand).origin) - right
		if axis.length_squared() > 0.001:
			var up := Vector3.RIGHT if absf(axis.normalized().y) > 0.98 else Vector3.UP
			frame = Basis.looking_at(axis, up)
	var held := Transform3D(frame, right - frame.y * 0.04)
	held = _still_loose(held)
	_gear.global_transform = held if _grip_fitted and mode == Mode.ALIVE and after.loose() < 0.01 else _keep_out(held)

## Right after a fall or a stagger the gun still hangs in his fist as the ragdoll held it, then it goes over into the grip of the pose.
func _still_loose(held: Transform3D) -> Transform3D:
	var share := after.loose()
	if share < 0.001:
		return held
	var arm := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(EnemyRig.P + _gun_arm()))
	var turn := held.basis.orthonormalized().slerp((arm.basis * _fall_grip.basis).orthonormalized(), share)
	return Transform3D(turn, held.origin + held.basis.y * 0.04 - turn.y * 0.04)      # it turns about the hand and never leaves it

func _gun_arm() -> String:
	return "LeftForeArm" if _sidearm < 0.0 else "RightForeArm"

## A sidearm, or any gun fired from the ground: one fist, no shoulder.
func _one_hand_gun() -> bool:
	return hunt == null and not _dropped and config.melee_range <= 0.0 and (_sidearm != 0.0 or injury.crawling())

## Chest as it is really drawn: animated, physical or on the way between the two.
func trunk_frame() -> Transform3D:
	var posed := Transform3D(skeleton.global_basis.orthonormalized() * look._chest_axes(),
			skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(EnemyRig.P + "Spine2")).origin))
	if physical == null or not physical.simulating:
		return posed
	var loose := Transform3D(physical.torso_basis(), (physical.by_name["Spine2"] as PhysicalBone3D).global_position)
	return posed.interpolate_with(loose, physical.sim.influence)

## Same rule for poses without a solved grip: ragdoll, getting up, far away.
func _keep_out(held: Transform3D) -> Transform3D:
	if _gun_hull.is_empty() or look == null or anim_lod() >= 2:   # look is null while the body is still being built
		return held
	var trunk := trunk_frame()
	var frame := held.basis.orthonormalized()
	var hand := held.origin + frame.y * 0.04
	var clear := EnemyLook.clear_trunk(frame, hand, trunk.origin, trunk.basis, _gun_hull, 0.6)
	return Transform3D(clear[0], (clear[1] as Vector3) - (clear[0] as Basis).y * 0.04)

# ---------------------------------------------------------------- Launchable contract

func is_launched() -> bool:
	# A hazard can overlap the body before its staged build reaches the skeleton.
	return built and (physical.simulating or mode == Mode.GETUP) and not _soft_fall

func is_suspended() -> bool:
	return mode == Mode.RAGDOLL and local_time.has_effect(&"suspend")

func can_be_targeted() -> bool:
	return built and mode != Mode.GONE and not physical.is_pinned()

## Called by the trap's existing kill event. No extra damage or score is emitted.
func pin_to_surface(anchor: Node3D, point: Vector3, normal: Vector3, depth := 0.12) -> bool:
	if not _dead or mode != Mode.DYING or not anchor is PhysicsBody3D:
		return false
	# At zero gore catch the outer gear on the tips without sinking the body.
	var inset := lerpf(-0.07, depth, clampf(FxQuality.gore(), 0.0, 1.0))
	if not physical.pin_to_surface(anchor as PhysicsBody3D, point, normal, inset):
		return false
	anim.tree.active = false
	physical.sim.influence = 1.0
	return true

func aim_point() -> Vector3:
	if physical.simulating:
		return physical.aim_point()
	if is_rising():
		return global_position + Vector3.UP * maxf(0.10, 1.2 - hunt.depth)
	return global_position + Vector3(0, 0.3 if injury.crawling() else 1.2, 0)

## Enter the physical state with `vel` (true m/s). info.tags are remembered until the enemy stands again.
func launch(vel: Vector3, info: Dictionary = {}) -> void:
	if mode == Mode.GONE or physical.is_pinned():
		return
	if hunt != null and (hunt.collapse or (hunt.rising and hunt.depth > 0.01)):
		# Never start a physical bone simulation with the pelvis inside the floor.
		hunt.recoil = 1.0
		return
	if _absorb_launch(vel, info.get("tags", [])):
		return
	launch_tags = Launch.merge_tags(launch_tags, info.get("tags", []))
	if _dead:
		var heavy_spin := 9.0 if info.get("tags", []).has("kick") else 5.0
		if physical.corpse != null:
			physical.corpse.throw(vel, heavy_spin)
		return
	# Thrown for real: from now on it counts as launched and the muscles give up.
	_soft_fall = false
	physical.soft = false
	physical.tone = 0.0
	physical._strength = null
	physical.swayed = false
	_enter_ragdoll()
	var s := local_time.scale
	for pb in physical.bones:
		pb.linear_velocity = vel * s
		pb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 5.0 * s
	local_time.clear(&"suspend")
	physical.age = 0.0
	physical.grounded = 0.0
	# Kicks send the body head over heels: a coherent spin about the axis across the flight direction.
	var flat := Vector3(vel.x, 0.0, vel.z)
	if launch_tags.has("kick") and flat.length() > 0.5:
		var axis := flat.normalized().cross(Vector3.UP)
		for pb in physical.bones:
			pb.angular_velocity += -axis * clampf(flat.length() * 0.9, 3.0, 9.0) * s
	_scatter_allies()

func has_shield() -> bool:
	return is_instance_valid(shield)

## Shield and weight take the first shove. True = handled here, he stays on his feet.
func _absorb_launch(vel: Vector3, tags: Array) -> bool:
	if _dead or mode != Mode.ALIVE:
		if has_shield():
			rip_shield(vel * 0.4)
		return false
	var big := tags.has("slide_kick") or tags.has("overdrive") or react.staggered()
	if (has_shield() or config.heavyweight) and tags.has("kick") and not big:
		react.stagger_kind = EnemyReact.Stagger.STUMBLE
		react.stagger_t = 1.3
		if has_shield():
			guard.forced = 1.6
		_charge_wind = 0.0
		_charge_t = 0.0
		_apply_stagger(react.stagger_kind, vel)
		return true
	if config.heavyweight and tags.has("domino_sent"):
		return true
	if has_shield():
		_thrown = true          # hooked from behind, blown up or kicked for good: man and shield part ways
		rip_shield(vel * 0.5)
		_thrown = false
	return false

## Tears the shield off from the enemy side (thrown, killed). The hook calls the part's own rip().
func rip_shield(vel: Vector3) -> void:
	if has_shield():
		shield.rip({"velocity": vel, "tags": []})

## However it came off: he stands there open and staggers.
func _on_shield_ripped(_part: RipPart, info: Dictionary) -> void:
	shield = null
	guard = null
	brain.shielded = false
	look.brace = Vector3.ZERO
	if not _dead and mode == Mode.ALIVE and not _thrown:
		react.stagger_kind = EnemyReact.Stagger.STUMBLE
		react.stagger_t = 1.1
		_apply_stagger(react.stagger_kind, info.get("velocity", Vector3.ZERO))
		_say(&"shield_lost")
	shield_ripped.emit(self)

func shield_struck(amount: float, info: Dictionary, point: Vector3) -> void:
	EnemyFx.surface(get_parent(), guard, point, info.get("normal", -global_basis.z))
	Sfx.play_at(self, point, &"hit_helmet", &"hit_body", 0.1, 1.0)
	look.react(&"torso", global_basis.inverse() * (info.get("dir", Vector3.ZERO) as Vector3), clampf(amount / 60.0, 0.15, 0.7))
	if _player_ok() and brain.state in [EnemyBrain.State.IDLE, EnemyBrain.State.SEARCH]:
		brain.notify_hurt(_player.global_position if sees_player else global_position - (info.get("dir", Vector3.ZERO) as Vector3) * 10.0, 1.0)
	shield_hit.emit(self, point)

## Allies near a lashed / kicked comrade dive sideways away from him (Bulletstorm panic), with a shout.
func _scatter_allies() -> void:
	if board == null:
		return
	if launch_tags.has("lash"):
		_say(&"grabbed")
	var from := global_position
	for m in board.members:
		if m == self or not is_instance_valid(m) or m.is_dead() or m.mode != Mode.ALIVE:
			continue
		var d: float = (m as Node3D).global_position.distance_to(from)
		if d < m.config.scatter_radius:
			m.scatter_from(from)

func scatter_from(point: Vector3) -> void:
	var away := global_position - point
	away.y = 0.0
	if away.length() < 0.1:
		away = global_basis.x
	var side := away.normalized().cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
	_dodge_dir = (away.normalized() * 0.7 + side * 0.7).normalized()
	_dodge_t = 0.55
	_stun = 0.0
	_burst_left = 0
	_tele_t = 0.0
	look.surprise(signf(randf() - 0.5))
	_say(&"incoming", false)

## Lash hold: floats at the lash time scale for `duration` real seconds, flailing gently.
func suspend(duration: float) -> void:
	if mode != Mode.RAGDOLL:
		return
	local_time.push(&"suspend", config.lash_hold_scale, duration)
	var hips := physical.by_name["Hips"] as PhysicalBone3D
	var impulse := Launch.hold_impulse(hips.linear_velocity, local_time.scale)
	for pb in physical.bones:
		pb.linear_velocity += impulse
	physical.grounded = 0.0

func state_name() -> String:
	if mode != Mode.ALIVE:
		return Mode.keys()[mode]
	return EnemyBrain.State.keys()[brain.state]

func is_dead() -> bool:
	return not damageable.alive

# ---------------------------------------------------------------- ragdoll / getup / death

func _enter_ragdoll(inherited := Vector3.ZERO) -> void:
	if mode == Mode.RAGDOLL:
		return
	if damageable.alive and config.melee_range <= 0.0 and not physical.simulating:
		_update_gear()
		var arm_id := skeleton.find_bone(EnemyRig.P + _gun_arm())
		var arm_pose := skeleton.global_transform * skeleton.get_bone_global_pose(arm_id)
		_fall_grip = arm_pose.affine_inverse() * _gear.global_transform
		gun_carry.begin(self)
	if hunt != null:
		hunt.entering = false
		if hunt.rising:
			hunt.rising = false
			_model.position.y = _model_base_y
		_melee_t = 0.0
	_cancel_knife()
	look.clear_wounds()
	mode = Mode.RAGDOLL
	after.drop()
	anim.tree.active = false
	collision_layer = 0
	collision_mask = 0
	$Body.disabled = true
	_stop_burst()
	_mark.visible = false
	_release_cover()
	physical.allow_settle = true
	if physical.simulating:
		physical.sim.influence = 1.0
	else:
		physical.start(inherited, 0.0)

## Hard hit: the body goes physical with working muscles. It keeps its momentum, stumbles, then stands or goes down.
func _stumble(dir: Vector3, force: float, bone: String) -> bool:
	if not config.active_ragdoll or has_shield() or mode != Mode.ALIVE or _dead or is_rising() or injury.legs_lost() > 0 or not _muscles_seen() \
			or not is_on_floor() or dir.is_zero_approx() or not EnemyPhysical.muscle_slot(physical):
		return false
	var leg := EnemyLook.region_of(bone) == &"legs"
	if hunt != null and leg:
		return false       # a zombie sinks to the knee and falls out of its keyed moves
	var stands := EnemyPhysical.keeps_balance(force, leg, _hv.length(), config.sturdiness, brain.rng.randf())
	var carried := velocity / maxf(local_time.scale, 0.02)
	_soft_fall = true
	_enter_ragdoll(carried)
	physical.stop()
	physical.stumble(carried, dir, force, bone, not stands)
	anim.tree.active = true
	anim.to_state(&"combat")
	_anim_state = &"combat"
	stumbles += 1
	falls += int(not stands)
	return true

## While the muscles work the animated pose underneath keeps stepping with the real speed of the body.
func _tick_soft(dt: float) -> void:
	react.tick(dt)
	var hips := physical.hips_pos()
	var v := (physical.by_name["Hips"] as PhysicalBone3D).linear_velocity / maxf(local_time.scale, 0.02)
	_lod_acc += dt
	if anim.tree.active and Engine.get_physics_frames() % 2 == get_instance_id() / 2 % 2:
		# The muscles smooth the goal pose anyway, half the rate looks the same.
		anim.set_locomotion(global_basis.inverse() * v.slide(Vector3.UP), false, _lod_acc, 0.0)
		anim.advance(_lod_acc)
		_lod_acc = 0.0
	if physical.balance > 0.0 or not physical.falls:
		var ground := physical._ray(hips, Vector3.DOWN, 1.4)
		global_position = Vector3(hips.x, ground["position"].y if not ground.is_empty() else global_position.y, hips.z)

## A muscle-driven body costs as much as a whole thinking enemy. Out of view the plain stagger and ragdoll do.
func _muscles_seen() -> bool:
	return anim_lod() < 2 and not _off_screen()

func _on_caught() -> void:
	if mode != Mode.RAGDOLL or not damageable.alive or not (physical.soft or physical.swayed):
		return
	if physical.swayed:
		global_position = physical.getup_pose()["pos"]
	var back := physical.torso_basis().z.slide(Vector3.UP)
	var gp := {"pos": global_position, "yaw": atan2(back.x, back.z) if back.length() > 0.3 else global_rotation.y, "clip": &"combat"}
	_keep_mind = true
	_start_getup(gp)
	_finish_getup()
	_shake(0.4 if hunt != null else 0.5, 0.7)
	# The new pose is there in the same tick, else one picture would show the bare goal of the muscles.
	_anim_left = 0
	_pose_frame = -1
	_tick_pose(1.0 / Engine.physics_ticks_per_second * local_time.scale)

func _shake(seconds: float, much: float) -> void:
	hit_react.armed = hunt == null and not _dropped and config.melee_range <= 0.0
	hit_react.walking = false
	hit_react.shake(seconds, much)
	if hunt == null:
		_stun = maxf(_stun, minf(seconds * 0.5, 0.35))      # the body still hurts, but his head is clear: he makes for cover or shoots back

func _on_settled() -> void:
	if mode == Mode.RAGDOLL and damageable.alive:
		_start_getup()

func _start_getup(standing := {}) -> void:
	var gp := standing if not standing.is_empty() else physical.getup_pose()
	if stump_gait != null:
		stump_gait.rest()
	if injury.crawling():
		gp["clip"] = &"combat"
		if hunt != null:
			anim.wounds(trauma, false)
	# The ragdoll ends here, its last pose goes over into the animation (hit_after.gd).
	if physical.simulating:
		after.take(physical, not standing.is_empty() and injury.legs_lost() == 0 and not injury.crawling(), _slowness() * (1.15 if standing.is_empty() else (0.85 if hunt != null else 1.1)))
	physical.stop()
	mode = Mode.GETUP
	global_position = gp["pos"]
	global_rotation = Vector3(0, gp["yaw"], 0)
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	_hv = Vector3.ZERO
	_vy = 0.0
	$Body.disabled = false
	collision_mask = 1 | 8
	# He has just been put where he lies, metres away from his last place. The physics takes that for a movement within one tick (500 m/s)
	# and a loose thing beside him flew off for kilometres. So he can be touched again one tick later.
	if not get_tree().physics_frame.is_connected(_touchable):
		get_tree().physics_frame.connect(_touchable, CONNECT_ONE_SHOT)
	anim.tree.active = true
	hit_react.let_go()
	anim.to_state(gp["clip"])
	_last_clip = gp["clip"]
	_anim_state = gp["clip"]
	_getup_t = 0.0
	_getup_c = 0.0
	_getup_wait = 0.0
	for way in ["Back", "Front"]:
		anim.tree.set("parameters/Getup%sScale/scale" % way, config.getup_speed)
	_getup_len = anim.length_of(gp["clip"]) / maxf(config.getup_speed, 0.1)
	if injury.crawling() or not standing.is_empty():
		_getup_len = config.getup_blend + (0.3 if standing.is_empty() else 0.2)
	elif hunt == null:
		# The recordings begin with a man who lies still. He has lain long enough.
		anim.state_node.xfade_time = 0.0
		anim.advance(0.0)
		_getup_c = float(RISE[gp["clip"]][0][0]) / config.getup_speed
		anim.advance(_getup_c)
	if standing.is_empty():
		_tick_getup(0.0)

func _touchable() -> void:
	if mode == Mode.GETUP or mode == Mode.ALIVE:
		collision_layer = 8

func _tick_getup(dt: float) -> void:
	react.tick(dt)
	if injury.crawling() or _keep_mind:
		anim.set_locomotion(Vector3.ZERO, false, dt, 0.0)
	_getup_wait = maxf(0.0, _getup_wait - dt)
	var step := dt * _rise_rate() * (0.15 if _getup_wait > 0.0 else 1.0)
	anim.advance(step)
	if injury.crawling() and hunt == null:
		_pose_crawl()
	_pose_stump(dt, Vector3.ZERO, 0)
	after.apply(dt, -global_basis.z, true)
	gun_carry.step(self, dt)
	_getup_t += dt
	_getup_c += step
	var on_foot := not injury.crawling() and injury.legs_lost() == 0
	if _getup_c >= _getup_len - 0.2 or _gun_would_rise():
		_finish_getup()
		if on_foot:      # up, but he still has to find his feet: out of the clip as out of a ragdoll
			after.carry(dt, (0.8 if hunt != null else 0.7) * _slowness())
			if hunt == null:
				anim.state_node.xfade_time = 0.0
			else:
				(anim as InfectedAnim)._snap_t = 0.0
		if on_foot:
			_shake(0.9 if hunt != null else 0.55 * _slowness(), 1.0)
	elif on_foot:
		after.watch(skeleton)

## Drawn once per body: a different one for everybody, the same one on both PCs.
var nature := -1

func _nature() -> int:
	return nature if nature >= 0 else (equipment_seed if equipment_seed >= 0 else hash(home))

## Some need longer than others, always the same ones.
func _slowness() -> float:
	return lerpf(0.85, 1.2, fposmod(_nature() * 0.618, 1.0))

## He gets up in stages, not in one go: [s of the clip, clip seconds per second from there on]. On his back: sits up, gathers himself on one
## hand, comes to one knee, pushes himself up. On his belly: hands under the chest, up on all fours, one foot ahead, up.
const RISE := {&"getup_back": [[2.3, 1.8], [3.5, 1.25], [4.2, 1.5], [5.05, 0.75]], &"getup_front": [[1.0, 2.3], [2.1, 1.75], [3.2, 1.5], [3.9, 1.75], [4.75, 1.0]]}
## The infected know no pain, they only sway on hand and knee: shares of their own speed over the length of the clip.
const BRISK := 1.65            ## the soldier's stages at this pace: he is under fire and knows it
const RISE_DEAD := [[0.0, 0.7], [0.35, 0.42], [0.62, 0.62]]

func _rise_rate() -> float:
	if injury.crawling() or _keep_mind or not String(_last_clip).begins_with("getup"):
		return 1.0
	var plan: Array = RISE_DEAD if hunt != null else RISE[_last_clip]
	var at := _getup_c / maxf(_getup_len, 0.1) if hunt != null else _getup_c * config.getup_speed
	var rate: float = plan[0][1]
	for i in range(1, plan.size()):
		rate = lerpf(rate, plan[i][1], smoothstep(float(plan[i][0]) - (0.08 if hunt != null else 0.15), float(plan[i][0]) + (0.08 if hunt != null else 0.15), at))
	return rate if hunt != null else rate * BRISK / _slowness() / config.getup_speed

## The recorded clips end with both arms over the head. As soon as his legs carry him, the gun goes from the hip to the shoulder instead.
func _gun_would_rise() -> bool:
	if hunt != null or not String(_last_clip).begins_with("getup") or injury.crawling():
		return false
	var hips := skeleton.find_bone(EnemyRig.P + "Hips")
	return skeleton.get_bone_global_pose(hips).origin.y > skeleton.get_bone_global_rest(hips).origin.y * 0.70

func _finish_getup() -> void:
	mode = Mode.ALIVE
	physical.stop()
	anim.to_state(&"combat")
	_anim_state = &"combat"
	launch_tags = []
	var shot_down := _soft_fall and not _keep_mind
	_soft_fall = false
	if injury.legs_lost() > 0 or hunt != null:      # he has just been down (that time does not count while he lies), a leg hit from before the fall must not bring him to his knee again
		react.stagger_t = 0.0
		react.stagger_kind = EnemyReact.Stagger.NONE
	if not _keep_mind:
		footing.up_again()
	if _keep_mind or injury.crawling():
		_keep_mind = false
		return
	if shot_down and brain.aware:
		# Brought down by bullets he knows very well where they came from. He does something about it: cover, or on with the fight.
		_has_spot = false
		brain.notify_hurt(brain.last_known, damageable.health / damageable.max_health)
		return
	# Waking up gives no knowledge of the player's current floor. Use only a recent report.
	var memory := brain.last_known
	var recognized := brain.aware
	brain.reset()
	sees_player = false
	_has_spot = false
	if board != null and board.has_contact():
		brain.hear(board.last_known, false)
	elif recognized:
		brain.hear(memory, false)

func _on_died(info: Dictionary) -> void:
	_dead = true
	remove_from_group(Injury.GROUP)
	if has_shield():
		rip_shield((info.get("dir", Vector3.ZERO) as Vector3) * 2.0)
	_cancel_knife()
	preload("res://game/fx/gore_parts.gd").on_death(self, info)
	_dead_t = 0.0
	if board != null and info.get("source") == "hazard":
		board.scare()
		_scatter_allies()
		_say(&"hazard")
	else:
		_say(&"man_down")
	_release_cover()
	_stop_burst()
	_mark.visible = false
	_ammo_due = _wants_ammo()
	if hunt == null and config.drop_weapon:
		_drop_weapon(info)
	for hb in hitboxes:
		hb.collision_layer = 0
		if hb.is_in_group(&"aim_target"):
			hb.remove_from_group(&"aim_target")
	local_time.clear(&"suspend")
	if hunt != null and hunt.rising and hunt.depth > 0.01:
		# The unsupported arms give way and the body falls back through the
		# hatch. Starting a ragdoll below ground would eject it through the floor.
		hunt.entering = false
		hunt.rising = false
		hunt.collapse = true
		anim.tree.active = false
		mode = Mode.DYING
		return
	# The ragdoll owns the body from this tick on, with the pose and the speed it had, every limb with its own.
	var limbs := {}
	if physical.simulating:
		physical.sim.influence = 1.0
	else:
		limbs = physical.gait_motion(anim)
	_enter_ragdoll(velocity / maxf(local_time.scale, 0.02))
	physical.carry_on(limbs)
	mode = Mode.DYING
	physical.die(info)
	_register_corpse()

func _register_corpse() -> void:
	if _corpses.has(self):
		return
	_corpses.append(self)
	_corpses = _corpses.filter(func(c): return is_instance_valid(c) and c._dead and c._fade < 0.0)
	while _corpses.size() > config.max_corpses:
		var old = _corpses.pop_front()
		old._dead_t = old.config.corpse_time

## Decided at the kill, but the case only appears once he lies: under his hips, not between the feet of a man who still staggers.
func _wants_ammo() -> bool:
	var roll := brain.rng.randf()
	if NetShare.online():       # whoever needs it more decides
		return NetShare.players().any(func(p: Node) -> bool: return AmmoDrop.should_spawn(p, config.role, aim_point(), roll))
	return not _player_ok() or AmmoDrop.should_spawn(_player, config.role, aim_point(), roll)

func _drop_ammo() -> void:
	_ammo_due = false
	if puppet != null:
		return
	var ground := minf(global_position.y, physical.hips_pos().y - 0.1) if physical.simulating else global_position.y      # he may have gone over an edge
	AmmoDrop.lay(aim_point() * Vector3(1, 0, 1) + Vector3(0, ground + 0.05, 0), get_parent())

func _tick_corpse(delta: float) -> void:
	_dead_t += delta
	if _ammo_due and (not physical.simulating or physical.hips_pos().y < global_position.y + AMMO_HIPS or _dead_t > AMMO_WAIT or _dead_t >= config.corpse_time):
		_drop_ammo()
	if _fade < 0.0 and _dead_t >= config.corpse_time:
		_fade = 0.0
		for bone in physical.bones:
			bone.collision_layer = 0
	if _fade >= 0.0:
		_fade += delta
		if _mesh != null:
			_mesh.transparency = clampf(_fade / config.corpse_fade, 0.0, 1.0)
		for piece in _gear_meshes:
			if not is_instance_valid(piece):
				continue
			var outlives := false      # a gun with rounds in it outlives its owner
			for gun in [_drop, _lost_gun]:
				outlives = outlives or (is_instance_valid(gun) and gun.rounds > 0 and gun.is_ancestor_of(piece))
			if not outlives:
				piece.transparency = clampf(_fade / config.corpse_fade, 0.0, 1.0)
		if _fade >= config.corpse_fade:
			for gun in [_drop, _lost_gun]:      # after a drawn sidearm there are two
				if is_instance_valid(gun) and not gun.linger(preload("res://game/combat/scarce_ammo.gd").DROP_SECONDS):
					gun.queue_free()
			_corpses.erase(self)
			mode = Mode.GONE
			queue_free()

func _on_impact(amount: float, dir: Vector3, point: Vector3, hazard: String) -> void:
	if not damageable.alive:
		return
	if hazard != "":
		damageable.take_damage(damageable.max_health * 10.0, {"source": "hazard", "environment": hazard, "point": point, "dir": dir,
				"impulse": 0.0, "tags": Launch.merge_tags(launch_tags, ["environment:" + hazard])})
		return
	var info := {"source": "impact", "environment": "wall", "point": point, "dir": dir, "impulse": 0.0,
			"tags": Launch.merge_tags(launch_tags, ["environment:wall"])}
	if amount * damageable.damage_mult >= damageable.health:
		Launch.fall_credit(info, _shot_info, float(Engine.get_physics_frames() - _shot_frame) / Engine.physics_ticks_per_second, not launch_tags.is_empty(), hunt != null)
	damageable.take_damage(amount, info)
	Sfx.play_at(self, point, &"hit_body", &"", 0.1, clampf((amount - 1.0) * 0.1, 0.0, 6.0))

# ---------------------------------------------------------------- damage

func _on_damaged(amount: float, info: Dictionary) -> void:
	wake()
	if info.has("kiln_effect"):
		preload("res://game/combat/kiln_hits.gd").show(self, info)
	_protect(amount, info)
	info["tags"] = Launch.merge_tags(info.get("tags", []), launch_tags)
	if _dead and mode == Mode.DYING:
		return
	if not info.get("lethal", false):
		_wound_info = info
	_wound_stagger = false
	_last_hurt_frame = Engine.get_physics_frames()
	if info.has("zone"):
		_shot_frame = _last_hurt_frame
		_shot_info = info
	trauma.record(info, self)      # kicks, blasts and traps wound too, whatever the gore setting shows
	if is_rising():
		hunt.recoil = clampf(amount / 32.0, 0.15, 1.0)
		return
	if mode == Mode.GETUP and info.has("zone") and not info.get("lethal", false):
		_hit_while_rising(info)
		return
	if physical.simulating:
		if not info.get("lethal", false) and info.has("zone"):
			physical.twitch(_struck_bone(info), info.get("dir", Vector3.ZERO), Push.of_hit(info))
		return
	var frac := damageable.health / damageable.max_health
	var d: Vector3 = info.get("dir", Vector3.ZERO)
	if _player_ok():
		var clue := brain.last_known
		if sees_player:
			clue = _player.global_position
		elif brain.since_seen > 0.8:
			# A hit indicates the incoming direction, not the precise distance or floor.
			var incoming := d.slide(Vector3.UP).normalized()
			if not incoming.is_zero_approx():
				clue = global_position - incoming * clampf(config.preferred_max * 0.6, 6.0, 14.0)
			elif not brain.aware:
				clue = global_position
		brain.notify_hurt(clue, frac)
	if mode != Mode.ALIVE or info.get("lethal", false):
		return
	if info.has("zone"):
		_answer_shot(amount, info, d)
	else:
		look.react(&"torso", global_basis.inverse() * d, clampf(amount / 16.0, 0.65, 1.9))

const WOUND_ZONES := {&"arm_l": &"l_arm", &"arm_r": &"r_arm"}
const ARMS := [&"l_arm", &"r_arm"]

func _on_wounded(event: Dictionary) -> void:
	if damageable.health <= 0.0:
		return                 # this hit kills: the death reaction shows it
	var zone: StringName = WOUND_ZONES.get(event.zone, event.zone)
	var stage := int(event.stage)
	var dir: Vector3 = event.get("dir", Vector3.ZERO)
	var force := float(event.get("force", 0.5))
	var before := injury.level(zone)
	on_wound(zone, stage, false, dir, force)
	if _dead or mode != Mode.ALIVE or is_rising():
		return
	if event.get("kind") == &"shock":
		# A current never opens more than the skin. It shakes the whole body instead.
		for part: StringName in [&"torso", &"head", &"hips"]:
			look.react(part, Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)), 1.8)
		_flinch_t = maxf(_flinch_t, 0.6)
		_stun = maxf(_stun, 0.6)
		return
	if stage < 2 or stage <= before:
		return
	var local := global_basis.inverse() * dir
	match event.get("kind", &"bullet"):
		&"burn":
			look.react(&"l_arm", local, 1.8)
			look.react(&"r_arm", -local, 1.8)
			if hunt == null:
				_dodge_dir = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
				_dodge_t = 0.45
		_:
			if injury.clutch() == zone:
				look.hold(zone, trauma.wound_point(event.zone))
			if stage == 2 and not react.staggered() and zone not in ARMS:
				# A step away from the shot, or the knee gives. Stage 3 has its own, longer stagger in on_wound.
				react.stagger_kind = EnemyReact.Stagger.KNEE if zone in [&"leg_l", &"leg_r"] else EnemyReact.Stagger.STUMBLE
				react.stagger_t = config.stumble_time * lerpf(0.4, 0.8, force)
				_apply_stagger(react.stagger_kind, dir)
				_wound_stagger = true

func _on_severed(zone: StringName, event: Dictionary) -> void:
	physical.lost(trauma.missing_bones())
	if damageable.health <= 0.0:
		return
	on_wound(WOUND_ZONES.get(zone, zone), 3, true, event.get("dir", Vector3.ZERO), float(event.get("force", 1.0)) * 2.0)

## Entry point of the wound model: `zone` of this living body is now at `stage` (0..3) or severed. Safe to call repeatedly.
## What the losses mean is decided in enemy_injury.gd; here the body only carries it out.
func on_wound(zone: StringName, stage: int, severed: bool, dir: Vector3, force: float) -> void:
	if _dead or mode == Mode.GONE or not injury.set_wound(zone, stage, severed, _cut_low(zone)):
		return
	look.lame = injury.limp()
	look.hold(injury.clutch())
	look.dangling = injury.one_handed() and hunt == null
	if stage < 2 and not severed:
		return
	crippled.emit(self, zone)
	if severed:
		_maimed(dir)
		_alarm_mates()
		if zone in [&"leg_l", &"leg_r"]:
			if injury.crawling():
				_fall_to_crawl()
			else:
				_fall_to_limp(zone)
	elif injury.crawling():      # he limped, now the other leg is done for as well
		_fall_to_crawl()
	elif stage >= 3 and mode == Mode.ALIVE and not is_rising() and zone not in ARMS:
		# A limb giving out always shows, even right after another stagger.
		react.stagger_kind = EnemyReact.Stagger.KNEE if zone in [&"leg_l", &"leg_r"] else EnemyReact.Stagger.STUMBLE
		react.stagger_t = config.knee_time if zone in [&"leg_l", &"leg_r"] else config.stumble_time
		_apply_stagger(react.stagger_kind, dir)
		_wound_stagger = true

## A limb is gone: new numbers, other hand, other gun.
func _maimed(dir: Vector3) -> void:
	_melee_t = 0.0
	if hunt != null:
		injury.refit(config)
		if not NetShare.guest():
			Injury.admit(self)
		return
	if has_shield():
		rip_shield(dir * 2.0)
	_cancel_knife()
	_stop_burst()
	_throw_t = 0.0
	_release_cover()
	_has_spot = false
	if injury.disarmed():
		_draw_t = -1.0
		_let_go(dir)
	elif (injury.gone.has(&"r_arm") and _sidearm >= 0.0) or (injury.gone.has(&"l_arm") and _sidearm < 0.0) \
			or (injury.crawling() and config.melee_range > 0.0):
		_let_go(dir)
		_draw_t = 0.9
	elif injury.gone.has(&"l_arm") and _rounds_left < 0 and _sidearm == 0.0:
		_rounds_left = WOUND_TUNE.one_hand_bursts

func _let_go(dir: Vector3) -> void:
	if _dropped:
		return
	if config.drop_weapon:
		_drop_weapon({"dir": dir})      # the model itself falls, it must stay visible
	if not _dropped:
		_gear.hide()
		_dropped = true
	if _lost_gun == null:
		_lost_gun = _drop

## The spare pistol, in the hand that is left. Its numbers replace the gun's in his own copy of the config.
func _draw_sidearm() -> void:
	_draw_t = -1.0
	if _dead or hunt != null or injury.disarmed():
		return
	if is_instance_valid(_glint):
		EnemyFx.set_glint(_glint, 0.0)
	_sidearm = -1.0 if injury.gone.has(&"r_arm") else 1.0
	var spare: EnemyConfig = preload("res://game/data/enemies/rifleman_b.tres")
	for key: StringName in [&"burst_min", &"burst_max", &"burst_pause_min", &"burst_pause_max", &"fire_rate", &"weapon"]:
		config.set(key, spare.get(key))
	config.damage = minf(config.damage, spare.damage) if config.melee_range <= 0.0 and config.pellets <= 1 else spare.damage
	config.fire_range = spare.fire_range
	config.melee_range = 0.0
	config.pellets = 1
	config.laser = false
	if is_instance_valid(_laser):
		_laser.hide()
	_laser = null
	_gear = EnemySkin.gun(config.weapon)
	_gear.name = "Sidearm"
	add_child(_gear)
	for child in _gear.find_children("*", "MeshInstance3D", true, false):
		_gear_meshes.append(child)
	_tip = _gear.find_child("Muzzle", true, false) as Node3D
	_gun_hull = _outline(config.weapon)
	_glint = EnemyFx.make_glint(_tip)
	_dropped = false
	_rounds_left = -1

## Co-op (NetUnits): the wound code already carries lost limbs. Bit 0 = a one-armed man has thrown his empty gun away.
func net_extra() -> int:
	return int(hunt == null and _sidearm > 0.0)

func set_net_extra(bits: int) -> void:
	if bits & 1 and hunt == null and _sidearm == 0.0 and not _dead:
		_let_go(-global_basis.z)
		_draw_sidearm()

## Out of blood. The silent end of a maimed body, credited to whoever caused the wound.
func _bleed_out() -> void:
	var info := {"source": "bleed", "zombie_how": &"bled", "point": aim_point(), "dir": Vector3.DOWN, "impulse": 0.0}
	for who: String in ["shooter", "attacker"]:
		if _wound_info.has(who):
			info[who] = _wound_info[who]
	damageable.take_damage(damageable.health + 1.0, info)

func is_crawling() -> bool:
	return injury.crawling()

## Down on his front and on into the crawl, wherever the round came from.
func _fall_to_crawl() -> void:
	# The upright capsule would leave an invisible man standing over the crawler.
	_set_height(0.62)
	_prone_t = 0.0
	preload("res://game/fx/gore/gore_bleed.gd").drag(self)
	if mode != Mode.ALIVE or is_rising():
		return
	if hunt != null:
		# InfectedAnim plays the keyed fall by itself. He neither walks nor claws until he lies.
		react.shot = false
		react.stagger_kind = EnemyReact.Stagger.FLINCH
		react.stagger_t = maxf(react.stagger_t, anim.length_of(&"fall_leg"))
		return
	tumble("Left" if injury.gone.has(&"leg_l") else "Right", _hv)

func _cut_low(zone: StringName) -> bool:
	return zone in [&"leg_l", &"leg_r"] and int(trauma.model.cuts.get(zone, WoundModel.Cut.UPPER)) != WoundModel.Cut.UPPER

## A foot or shin is gone: down over that side, up again, and on with a limp. A slow zombie only sinks to the knee.
func _fall_to_limp(zone: StringName) -> void:
	if stump_gait == null:
		stump_gait = StumpGait.new()
		stump_gait.setup(skeleton)
	preload("res://game/fx/gore/gore_bleed.gd").drag(self)
	if mode != Mode.ALIVE or is_rising():
		return
	if hunt != null and _hv.length() < LIMP_FALL_FROM:
		react.shot = false
		react.stagger_kind = EnemyReact.Stagger.KNEE
		react.stagger_t = maxf(react.stagger_t, config.knee_time)
		_apply_stagger(react.stagger_kind, -global_basis.z)
		_wound_stagger = true
		return
	tumble("Left" if zone == &"leg_l" else "Right", _hv)

## Legs and hips of somebody with a stump, on top of the finished pose.
func _pose_stump(dt: float, local: Vector3, lod: int) -> void:
	if stump_gait == null or lod > 1:
		return
	var side := injury.stump()
	if side != 0:
		stump_gait.apply(dt, self, side, int(trauma.model.cuts.get(&"leg_l" if side < 0 else &"leg_r", WoundModel.Cut.FOOT)), local, lod == 0)

func _set_height(tall: float) -> void:
	(($Body as CollisionShape3D).shape as CapsuleShape3D).height = tall
	$Body.position.y = tall * 0.5

## Goes down over the leg on `side`, alive, with his own speed. No launch: the bullet does not move him.
func tumble(side: String, own_velocity: Vector3) -> void:
	if mode != Mode.ALIVE or _dead or is_rising():
		return
	_soft_fall = true
	physical.soft = false
	_enter_ragdoll(own_velocity)
	physical.stop()
	physical.tumble(side, own_velocity)

## Seeing a comrade torn apart costs everybody nearby a moment.
func _alarm_mates() -> void:
	if board == null or hunt != null:
		return
	for m in board.members:
		if m == self or not is_instance_valid(m) or m.is_dead() or m.mode != Mode.ALIVE:
			continue
		if m.global_position.distance_to(global_position) < 13.0 and m.los(m.eye(), aim_point()):
			m.witness(global_position)
	_say(&"gore")

func witness(point: Vector3) -> void:
	var away := (global_position - point).slide(Vector3.UP)
	react.suppression = maxf(react.suppression, 0.55 * (1.0 - config.suppression_resist))
	_stop_burst()
	_pause = maxf(_pause, 0.5)
	look.surprise(signf(angle_difference(global_rotation.y, atan2(away.x, away.z))))
	if away.length() > 0.1 and config.role != &"heavy" and _dodge_t <= 0.0:
		_dodge_dir = away.normalized()
		_dodge_t = 0.28

## Helmet and plates absorb part of a weapon hit (hits carry a "zone"; blasts, impacts and hazards go straight through).
func _protect(amount: float, info: Dictionary) -> void:
	if not info.has("zone") or not damageable.alive:
		return
	# Split a grouped shot by damage, not by pellet count. Preserve damage_mult.
	var head := float(info.get("pellet_head_damage", 0.0))
	var torso := float(info.get("pellet_body_damage", 0.0))
	var raw := head + torso
	var head_share := head / raw if raw > 0.0 else (1.0 if int(info["zone"]) == WeaponDef.Zone.HEAD else 0.0)
	head = amount * head_share
	torso = amount - head
	# Limbs lie outside the plates and count half. The wound model gets their full damage.
	var limbs := EnemyTrauma.limb_damage(info, torso)
	var limb := 0.0
	if not limbs.is_empty():
		info["limb_damage"] = limbs
		for zone: StringName in limbs:
			limb += limbs[zone]
		torso = maxf(0.0, torso - limb * EnemyTrauma.limb_discount(info))
		if torso < 0.01:
			torso = 0.0
		limb *= WOUND_TUNE.limb_health * (info.weapon as WeaponDef).body_multiplier
	if head > 0.0 and config.head_kills and int(info["zone"]) == WeaponDef.Zone.HEAD:
		head = maxf(head, float(info["health_before"]))
	if head > 0.0 and helmet_on:
		head *= config.helmet_hit_factor
		info["helmet"] = true
		_knock_helmet(info)
	if torso > 0.0 and config.armor > 0.0:
		torso *= 1.0 - config.armor
		info["armor"] = true
	# Refunding absorbed damage after clamping to zero could revive a lethal hit.
	damageable.health = maxf(0.0, float(info["health_before"]) - (head + torso + limb))
	info["lethal"] = damageable.health <= 0.0

func _knock_helmet(info: Dictionary) -> void:
	if not helmet_on or _helmet == null:
		return
	helmet_on = false
	var xf := _helmet.global_transform
	var shell := _helmet.get_child(0) as MeshInstance3D
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = 0.6
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.12
	cs.shape = sp
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = shell.mesh
	mi.material_override = shell.material_override
	mi.scale = shell.scale
	mi.position = shell.position
	rb.add_child(mi)
	get_parent().add_child(rb)
	rb.global_transform = xf
	var dir: Vector3 = info.get("dir", -global_basis.z)
	# GP-2.3: the shell clearly pops off up and back (spinning), sparks at the hit, the bare hood stays on the head
	rb.linear_velocity = dir * 4.5 + Vector3(randf_range(-0.8, 0.8), 4.2, randf_range(-0.8, 0.8))
	rb.angular_velocity = dir.cross(Vector3.UP) * -14.0 + Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	EnemyFx.helmet_break(get_parent(), xf.origin + Vector3.UP * 0.08, dir)
	_gear_meshes.erase(shell)
	_helmet.queue_free()
	_helmet = null
	get_tree().create_timer(7.0).timeout.connect(rb.queue_free)
	Sfx.play_at(self, xf.origin, &"hit_helmet", &"hit_body", 0.1, 4.0)
	helmet_lost.emit(self)
	look.react(&"head", global_basis.inverse() * dir, 1.6)

## A bullet in a living body: he gives at the struck part, never leaves his way (hit_react.gd).
func _answer_shot(amount: float, info: Dictionary, dir: Vector3) -> void:
	var bone := _struck_bone(info)
	var region := EnemyLook.region_of(bone)
	var push := Push.of_hit(info)
	if info.get("helmet", false) or info.get("armor", false):
		push *= 0.6
	var point: Vector3 = info.get("point", aim_point())
	hit_react.low = injury.crawling()
	hit_react.armed = hunt == null and not _dropped and config.melee_range <= 0.0
	hit_react.walking = _hv.length() > 0.6
	var stands := footing.hit(info, region) if injury.legs_lost() == 0 and not injury.crawling() and not has_shield() and is_on_floor() else Footing.FIRM
	if stands == Footing.FALLS:
		_sway.call_deferred(dir, 0.3, bone, point, push)
	else:
		hit_react.shove(skeleton, bone, point, dir, push)      # he does not dance for his balance, the blow runs through him and he goes on (hit_react.gd)
		if region == &"legs" and hunt == null:
			look.wound(region, bone, point)
	var kind := react.stagger_kind
	var rest := react.stagger_t
	if react.on_hit(amount, region == &"legs", false) != EnemyReact.Stagger.NONE:
		if region in ARMS:      # an arm hit never stops him, the upper body answers it
			react.stagger_kind = kind
			react.stagger_t = rest
		else:
			_reel()
	if _hit_cd <= 0.0:
		# One short break in his fire, then he shoots on, badly. Automatic fire must not lock him up.
		var pause := clampf(0.2 + amount / 90.0, 0.25, 0.5) * (1.0 - config.suppression_resist * 0.5)
		_hit_cd = pause + HIT_COOLDOWN
		_stun = maxf(_stun, pause)
		if hunt == null:      # he runs on or makes for cover, but the gun takes a moment longer
			_pause = maxf(_pause, HURT_PAUSE * (1.0 - config.suppression_resist * 0.5))

## A hit that takes him off his feet: down at once, a moment on the floor, up again (EnemyPhysical.sway). In a match for two the host tells the
## guest with the same call (NetUnits.sway), `seconds` is a leftover of that message.
func _sway(dir: Vector3, _seconds: float, bone: String, _point: Vector3, push := 14.0) -> void:
	if mode != Mode.ALIVE or _dead or is_rising() or injury.legs_lost() > 0 or injury.crawling() or not is_inside_tree():
		return
	var limbs := physical.gait_motion(anim)
	_soft_fall = true
	physical.soft = false
	_enter_ragdoll(_hv)
	physical.stop()
	physical.sway(_hv, dir, push, bone, hunt != null, hash(Vector2i(_nature(), stumbles + falls)))      # the same luck on both PCs
	physical.carry_on(limbs)
	falls += 1

## Shot while he gets up: the struck part jerks and he stays where he is for a moment. A heavy blow throws him down again.
func _hit_while_rising(info: Dictionary) -> void:
	var bone := _struck_bone(info)
	var push := Push.of_hit(info)
	var dir: Vector3 = info.get("dir", Vector3.ZERO)
	var at: Vector3 = info.get("point", aim_point())
	if injury.legs_lost() == 0 and not injury.crawling() and Footing.cost(info, EnemyLook.region_of(bone)) * footing.weight >= Footing.BLOW:
		mode = Mode.ALIVE
		_keep_mind = false
		_hv = Vector3.ZERO
		_sway.call_deferred(dir, 0.3, bone, at, push)
		return
	var joint := skeleton.find_bone(EnemyRig.P + bone)
	if joint >= 0 and not dir.is_zero_approx():
		var arm := at - skeleton.to_global(skeleton.get_bone_global_pose(joint).origin)
		after.jerk(skeleton, bone, arm.cross(dir.normalized()).normalized() * minf(HitReact.felt(push) * 0.45, 9.0))
	_getup_wait = 0.3 if hunt == null else 0.15

## Weapon rays name the bone. Without a name the nearest hit zone counts.
func _struck_bone(info: Dictionary) -> String:
	var bone := String(info.get("hit_bone", "")).trim_prefix(EnemyRig.P)
	if not bone.is_empty():
		return bone
	if int(info.get("zone", WeaponDef.Zone.BODY)) == WeaponDef.Zone.HEAD:
		return "Head"
	var best := INF
	for hb in hitboxes:
		var away := hb.global_position.distance_to(info.get("point", aim_point()))
		if away < best:
			best = away
			bone = String(hb.get_parent().name).trim_prefix("Hit")
	return bone

## A heavy hit or a wound that opens: strike, throw and burst are off for a moment. He stays on his own feet and on his own way.
func _reel() -> void:
	react.shot = true
	react.stagger_t = minf(react.stagger_t, 0.5)
	_stop_burst()
	_cancel_knife()
	_melee_t = 0.0
	_throw_t = 0.0
	_mark.visible = false
	_stun = maxf(_stun, react.stagger_t)
	hit_react.weaken()
	_say(&"hurt")

# ---------------------------------------------------------------- tick

func enter_window(outside: Vector3, inside: Vector3, sill_height: float) -> void:
	if hunt != null and mode == Mode.ALIVE and not _dead:
		hunt.begin(self, outside, inside, sill_height)

func enter_ground(opening: Vector3, target: Vector3, duration: float) -> void:
	if hunt != null and mode == Mode.ALIVE and not _dead:
		hunt.begin_rise(self, opening, target, duration)

func is_rising() -> bool:
	return hunt != null and hunt.rising and is_entering_window()

## The encounter director uses this predicate for both types of entry.
func is_entering_window() -> bool:
	return hunt != null and hunt.entering and mode == Mode.ALIVE and not _dead

func _physics_process(delta: float) -> void:
	if puppet != null and puppet.step(delta):
		return
	var dt := delta * local_time.scale
	if hunt != null and hunt.collapse:
		_dead_t += dt
		var k := smoothstep(0.0, 0.40, _dead_t)
		_model.position.y = _model_base_y - lerpf(hunt.depth, 2.2, k)
		if k >= 1.0:
			mode = Mode.GONE
			queue_free()
		return
	if not _dead and injury.maimed() and not NetShare.guest() and injury.tick(dt):
		_bleed_out()
		if hunt != null and hunt.collapse:
			return
	if is_entering_window():
		_glide_left = 0
		hunt.advance(self, dt)
		return
	if mode != Mode.ALIVE:
		_glide_left = 0
	if _dead:
		_tick_corpse(delta)
	if not _dropped:
		_gear.visible = damageable.alive or config.weapon == &"claws"
	if mode != Mode.ALIVE and _laser != null and _laser.visible:
		_laser.visible = false
	match mode:
		Mode.ALIVE:
			_skip_dt += dt
			_skip += 1
			if _skip >= _stride_n:
				var step := _skip_dt
				_skip = 0
				_skip_dt = 0.0
				_stride_n = _tick_period()
				_tick_alive(step)
			else:
				_play_out()
				if config.weapon != &"claws" and ai_enabled:
					board.update(delta, Engine.get_physics_frames())   # the shared clock never skips a tick
			if mode == Mode.ALIVE:
				_tick_pose(dt)
		Mode.RAGDOLL:
			if physical.soft:
				_tick_soft(dt)
			physical.tick(delta, damageable.alive, is_suspended())
			gun_carry.step(self, dt)
		Mode.GETUP:
			_tick_getup(dt)
			physical.tick(delta, false, false)
		Mode.DYING:
			physical.tick(delta, false, false)
	# Use this tick's hand pose. A single stale frame can leave a visible gap during a hit.
	if not _dropped and _gear.visible:
		_update_gear()

## Thought, sight, orders and the collision move run once per window. The travel is spread evenly over its ticks, so the
## body still moves every tick. 30 thoughts per second close up, 20 far away or behind the camera. While something runs whose
## timing is felt (strike, burst, stumble, dodge) it is 60. A hit ends the window at once.
func _tick_period() -> int:
	if not _player_ok():
		return 1
	var d := global_position.distance_squared_to(_player.global_position)
	if d > 120.0 * 120.0:
		return 8
	if _melee_t > 0.0 or _burst_left > 0 or _tele_t > 0.0 or _charge_t > 0.0 or _charge_wind > 0.0 or _dodge_t > 0.0 \
			or _flinch_t > 0.0 or react.staggered():
		return 2
	var full := 18.0 if _crowded() else 35.0
	return 6 if d > full * full or (d > 15.0 * 15.0 and _off_screen()) else 4

## One tick of the travel that the last collision move has already cleared.
func _play_out() -> void:
	if _glide_left <= 0:
		return
	_glide_left -= 1
	var share := clampf(local_time.scale / _glide_scale, 0.0, 1.0)   # a hit stop freezes the rest of the way too
	var xf := global_transform
	xf.origin += _glide * share
	if _glide_yaw != 0.0:
		xf.basis = Basis(Vector3.UP, _glide_yaw * share) * xf.basis
	global_transform = xf
	_lod_motion += Vector3(_glide.x, 0.0, _glide.z) * share

## Think in the next tick instead of at the end of the window.
func wake() -> void:
	_skip = maxi(_skip, _stride_n)

## In a big fight the update rate drops a step for everybody who is not close.
func _crowded() -> bool:
	return get_tree().get_node_count_in_group(&"enemy") > 12

## Behind the local camera. Shots, sounds and hitboxes keep working there, only the update rate drops.
func _off_screen() -> bool:
	if not _behind(get_viewport().get_camera_3d()):
		return false
	if NetShare.online() and puppet == null:           # the partner looks at him too
		for p in NetShare.players():
			if p != NetShare.player(0) and not _behind(p.camera_rig.camera):
				return false
	return true

func _behind(cam: Camera3D) -> bool:
	return cam != null and (global_position + Vector3.UP - cam.global_position).normalized().dot(-cam.global_basis.z) < 0.1

## Host-side co-op: attack the nearest living player and stay on him unless the other one is clearly closer.
func _pick_target(dt: float) -> void:
	_target_scan -= dt
	if _target_scan > 0.0:
		return
	_target_scan = 0.4
	var guests := get_tree().get_nodes_in_group(&"net_player")
	if guests.is_empty():
		return
	var best := INF
	var pick: Node3D
	for n in guests + get_tree().get_nodes_in_group(&"player"):
		var body := n as Node3D
		var health := body.get_node_or_null("Damageable") as Damageable if body != null else null
		if health == null or not health.alive or NetShare.down(body):
			continue
		var d := body.global_position.distance_to(global_position) * (0.75 if body == _player else 1.0)
		if d < best:
			best = d
			pick = body
	if pick != null and pick != _player:
		_player = pick
		_stop_burst()
		_warned = false
		brain.reaction_left = maxf(brain.reaction_left, config.reaction_max)

func _player_ok() -> bool:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	return _player != null

func _player_alive() -> bool:
	if not _player_ok():
		return false
	var d := _player.get_node_or_null("Damageable") as Damageable
	return d == null or d.alive

func _player_chest() -> Vector3:
	return _player.global_position + Vector3(0, 1.0, 0)

func _player_head() -> Vector3:
	return _player.global_position + Vector3(0, 1.55, 0)

func eye() -> Vector3:
	return global_position + Vector3(0, 0.45 if injury.crawling() else EYE, 0)

func los(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _hear_shot(_weapon: Resource) -> void:
	_check_near_miss()
	if waits:
		if is_inside_tree() and _player_ok() and global_position.distance_squared_to(_player.global_position) < 40.0 * 40.0:
			_look_pt = _player_head()          # he hears it well, holds his post and turns his head
			_look_t = 1.5
		return
	if is_inside_tree() and ai_enabled and mode == Mode.ALIVE and _player_ok() and not sees_player and _sound_gap <= 0.0:
		var radius := config.hear_hurt_radius
		var distance := global_position.distance_to(_player.global_position)
		if radius <= 0.0 or distance > radius:
			return
		_sound_gap = 0.65
		var estimate := EnemyBrain.heard_origin(_player.global_position)
		if config.melee_range > 0.0:
			if distance <= radius * 0.55 or los(eye(), _player_head()):
				brain.hear(estimate, false)
			return
		var ray := PhysicsRayQueryParameters3D.create(eye(), _player_head(), 1)
		var wall := get_world_3d().direct_space_state.intersect_ray(ray)
		if not wall.is_empty():
			if distance > radius * 0.55:
				return
			# Stop on our side of the obstruction. The noise does not identify
			# the shooter's room, altitude, or live coordinates beyond this wall.
			estimate = wall.position + wall.normal * nav.radius
			estimate.y = global_position.y
		brain.clue(estimate, (1.0 if wall.is_empty() else 0.48) / (1.0 + distance / radius))

func hear_blast(point: Vector3) -> void:
	var distance := global_position.distance_to(point)
	if ai_enabled and mode == Mode.ALIVE and distance <= config.hear_hurt_radius:
		brain.hear(point, distance < 13.0)

## World noise (glass breaking, crash): investigate within `loudness` metres, head snaps toward it first.
func hear_noise(point: Vector3, loudness: float) -> void:
	if waits or not is_inside_tree() or not ai_enabled or mode != Mode.ALIVE:
		return
	var distance := global_position.distance_to(point)
	if distance > minf(loudness, config.hear_hurt_radius):
		return
	if config.melee_range > 0.0:
		if brain.state not in [EnemyBrain.State.IDLE, EnemyBrain.State.SEARCH]:
			return
		brain.hear(point, false)
	elif not brain.clue(point, loudness / maxf(1.0, loudness + distance)):
		return
	if brain.state == EnemyBrain.State.SEARCH:
		_look_pt = point
		_look_t = 2.0
		look.surprise(signf(angle_difference(global_rotation.y, atan2(-(point.x - global_position.x), -(point.z - global_position.z)))))
		_turn_hold = 0.15

## A door opening is an audible, fixed location. It only invalidates a stalled
## path nearby and cannot identify who caused it or what is on the other side.
func hear_open_gate(point: Vector3) -> void:
	if waits or hunt != null or not ai_enabled or mode != Mode.ALIVE or _dead:
		return
	if global_position.distance_squared_to(point) > config.hear_hurt_radius * config.hear_hurt_radius:
		return
	_sight_probe = 0.0
	if not sees_player and brain.clue(point, 1.0):
		_has_spot = false
		_refresh_goal = true

# ---------------------------------------------------------------- squad

func role() -> StringName:
	return config.role

func squad_entry() -> Dictionary:
	var mobile: bool = ai_enabled and mode == Mode.ALIVE and brain.state in [
			EnemyBrain.State.ENGAGE, EnemyBrain.State.FLANK, EnemyBrain.State.SEARCH]
	if injury.maimed():
		mobile = false
	return {"dist": global_position.distance_to(brain.last_known), "aggression": config.aggression,
			"role": config.role, "hostile": mode == Mode.ALIVE and brain.is_hostile() and not injury.disarmed(),
			"visible": sees_player, "auto": brain.can_suppress(), "mobile": mobile and not react.staggered() and not brain.ducking,
			"pinned": brain.ducking or react.staggered() or react.suppression >= 0.7,
			"healing": sees_player and brain.pushing()}

func _say(kind: StringName, audio := true) -> void:
	if config.weapon != &"claws" and board != null and board.say(kind, self):
		last_callout = kind
		if audio:
			# A line recorded for this very call wins. Otherwise the general radio bark plays.
			var line := StringName("%s_%s" % [config.bark_sound, kind])
			Sfx.play_at(self, eye(), line if Sfx.exists(line) else config.bark_sound, &"enemy_spotted", 0.08, -3.0)

func _on_squad_callout(kind: StringName, who: Object) -> void:
	if who == self or not ai_enabled or mode != Mode.ALIVE or not is_inside_tree():
		return
	if kind == &"contact" and not waits and brain.state == EnemyBrain.State.IDLE and board.has_contact() \
			and global_position.distance_to((who as Node3D).global_position) < 35.0:
		brain.hear(board.last_known, false)
		_look_pt = board.last_known + Vector3.UP * 1.5
		_look_t = 1.5

## Apply the board's order; speaks the matching radio call once per change.
func _follow_order(dt: float) -> void:
	SquadBoard.watch_gates(get_tree())
	board.update(get_physics_process_delta_time(), Engine.get_physics_frames())
	# A spoken radio line has a cooldown. It should not suppress the actual
	# squad report when a different member spots an intruder during that gap.
	if not waits and brain.state == EnemyBrain.State.IDLE and board.clock - board.last_contact <= 0.45 \
			and board.last_known.distance_squared_to(global_position) <= config.sight_range * config.sight_range:
		brain.clue(EnemyBrain.heard_origin(board.last_known), 0.9)
		_sight_probe = 0.0
	var o := board.order_of(self)
	if o != order:
		var broken := order == SquadBoard.Order.RETREAT
		order = o
		brain.apply_order(o)
		if broken:
			_say(&"regroup")
		elif o == SquadBoard.Order.RETREAT and brain.state == EnemyBrain.State.COVER:
			_release_cover()
			_request_plan()
		match o:
			SquadBoard.Order.SUPPRESS:
				_say(&"suppress")
			SquadBoard.Order.FLANK:
				_say(&"flank")
			SquadBoard.Order.RETREAT:
				_say(&"retreat")
	if sees_player:
		board.report_contact(brain.last_known)

## Fast prop (kicked barrel, kicked-back grenade) heading for this enemy: duck behind cover and sidestep.
func _scan_projectiles(dt: float) -> void:
	_scan_t -= dt
	if _scan_t > 0.0 or brain.state == EnemyBrain.State.COVER and brain.ducking:
		return
	_scan_t = 0.12
	var me := global_position + Vector3(0, 1.0, 0)
	for n in get_tree().get_nodes_in_group(Launch.PROP_GROUP):
		var rb := n as RigidBody3D
		if rb == null or not Launch.is_launched(rb) or rb.linear_velocity.length() < 6.0:
			continue
		var rel := me - rb.global_position
		var v := rb.linear_velocity
		var t := rel.dot(v) / v.length_squared()
		if t <= 0.0 or t > 1.4:
			continue
		if (rel - v * t).length() > 1.7:
			continue
		var side := Vector3(-v.z, 0, v.x).normalized()
		_dodge_dir = side if side.dot(-rel) < 0.0 else -side
		_dodge_t = 0.45
		brain.duck(rb.global_position)
		_say(&"incoming")
		return

## Live grenades, flying barrels: notice, react after a human delay, run. A missed one stays missed, so grenades still work.
func _flee_blast(dt: float) -> void:
	_blast_scan -= dt
	_blast_wait = maxf(0.0, _blast_wait - dt)
	if _blast_scan > 0.0:
		return
	_blast_scan = 0.08
	var danger := Vector4.ZERO
	for b in CoverPlan._snapshot(self).blasts:
		if Vector3(b.x, b.y, b.z).distance_to(global_position + Vector3.UP * 0.6) < b.w + 1.0:
			danger = b
			break
	if danger.w <= 0.0:
		_blast_t = 0.0
		return
	if _blast_t < 0.0 or react.staggered():
		return
	if _blast_t == 0.0:
		if brain.rng.randf() > config.blast_sense:
			_blast_t = -1.0
			return
		_blast_t = 1.0
		_blast_wait = brain.rng.randf_range(config.blast_react_min, config.blast_react_max)
		look.surprise(signf(randf() - 0.5))
		_say(&"incoming")
	if _blast_wait > 0.0:
		return
	var away := (global_position - Vector3(danger.x, danger.y, danger.z)).slide(Vector3.UP)
	if away.length() < 0.2:
		away = global_basis.x
	for turn in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var dir := away.normalized().rotated(Vector3.UP, turn)
		if _safe_stride(dir):
			_dodge_dir = dir
			_dodge_t = 0.2
			_throw_t = 0.0
			_stop_burst()
			return

## After a hazard killed a squad mate nobody waits between the player and a trap within throwing distance.
## Before that first lesson, and again a while later, they can be caught.
func _leave_lane(dt: float) -> Vector3:
	_lane_scan -= dt
	if _lane_scan > 0.0:
		return _lane_dir
	_lane_scan = 0.2
	_lane_dir = Vector3.ZERO
	if not board.wary() or not sees_player or in_cover() or config.role == &"heavy":
		return _lane_dir
	var from := _player.global_position
	var line := (global_position - from).slide(Vector3.UP)
	if line.length() > 11.0:
		return _lane_dir
	for zone in CoverPlan._snapshot(self).zones:
		var side := EnemyBrain.lane_exit(from, global_position, zone)
		if side.is_zero_approx():
			continue
		if _safe_stride(side):
			_lane_dir = side
		elif _safe_stride(-side):
			_lane_dir = -side
		break
	return _lane_dir

func _tick_grenade(dt: float) -> void:
	if hunt != null or config.grenade_cooldown <= 0.0 or injury.maimed():
		return
	_throw_cd -= dt
	if _throw_t > 0.0:
		_throw_t -= dt
		if _throw_t <= 0.0:
			_throw_grenade()
		return
	if _throw_cd > 0.0 or board.grenade_cd > 0.0 or not _player_alive():
		return
	var st := brain.state
	if st != EnemyBrain.State.ENGAGE and st != EnemyBrain.State.SEARCH:
		return
	# The player slipped behind cover: it was seen a moment ago and is not visible now.
	if sees_player or brain.since_seen < 0.8 or brain.since_seen > 9.0:
		return
	var observed := brain.last_seen if brain.seen_once else brain.last_known
	var d := _flat_dist(observed)
	if d < config.grenade_min_range or d > config.grenade_max_range:
		return
	_throw_to = observed
	_throw_t = config.grenade_windup
	_throw_cd = config.grenade_cooldown
	board.grenade_cd = 8.0
	_say(&"grenade")
	_mark.text = "G"
	_mark.modulate = Color(1.0, 0.6, 0.15)
	_mark.visible = true

func _throw_grenade() -> void:
	if hunt != null:
		return
	var g := EnemyGrenade.new()
	g.fuse = config.grenade_fuse
	g.thrower = self
	get_parent().add_child(g)
	var from := eye() + (-global_basis.z) * 0.4 + Vector3(0, 0.2, 0)
	g.global_position = from
	var dist := _flat_dist(_throw_to)
	var tgt := _throw_to + Vector3(randf_range(-0.8, 0.8), 0.1, randf_range(-0.8, 0.8))
	var t := clampf(dist / 11.0, 0.8, 1.7)
	var vel := Launch.arc_velocity(from, tgt, t, g.effective_gravity())
	g.launch(vel, {"tags": ["enemy_grenade"]})
	grenades_thrown += 1
	anim.fire()
	look.react(&"torso", Vector3(0, 0, 1), 0.9)
	grenade_thrown.emit(self, g)
	Sfx.play_at(self, from, &"enemy_throw", &"", 0.08, -4.0)
	_mark.text = "!"
	_mark.modulate = Color(1.0, 0.25, 0.15)

## Knife rusher: close in at a run, stop at arm's length, wind up (visible, avoidable), stab.
func _cancel_knife() -> void:
	if hunt == null:
		SquadBoard.release_knife(get_instance_id())
		_melee_t = 0.0

func _reserve_knife(remaining: float) -> bool:
	var hold := ceili((remaining + config.reaction_min) * Engine.physics_ticks_per_second)
	return SquadBoard.reserve_knife(get_instance_id(), _player.get_instance_id(), Engine.get_physics_frames(), hold)

func _rush(dt: float) -> Array:
	if not _player_ok():
		return [Vector3.ZERO, Vector3.ZERO]
	var to_p := _to_player_flat()
	var dist := to_p.length()
	_melee_cd = maxf(0.0, _melee_cd - dt)
	if hunt == null and (_stun > 0.0 or react.staggered() or (_melee_t > 0.0 and not sees_player)):
		if _melee_t > 0.0:
			_cancel_knife()
			_mark.hide()
		return [Vector3.ZERO, to_p]
	if hunt != null and react.staggered():
		_melee_t = 0.0
		_melee_cd = config.reaction_max
		_mark.hide()
		if not react.shot:      # a bullet stops his arm, never his feet
			return [Vector3.ZERO, to_p]
	if config.charge_speed > 0.0 and _melee_t <= 0.0:
		var run := _charge(dt, to_p, dist)
		if not run.is_empty():
			return run
	if _melee_t > 0.0:
		if hunt == null and not _reserve_knife(_melee_t):
			_melee_t = 0.0
			_mark.hide()
			return [Vector3.ZERO, to_p]
		_melee_t -= dt
		if hunt == null:
			look.stab(1.0 - _melee_t / maxf(config.melee_windup, 0.05))
		if _melee_t <= 0.0:
			_stab(dist)
		elif hunt != null and config.melee_lunge > 0.0 and _melee_t < config.melee_windup * 0.36 \
				and sees_player and is_on_floor() and _safe_stride(hunt.strike):
			# The runner commits to the telegraphed lane. A sidestep still beats it.
			return [hunt.strike * config.melee_lunge, hunt.strike]
		return [Vector3.ZERO, hunt.strike if hunt != null else to_p]
	if sees_player and dist < config.melee_range and _melee_cd <= 0.0 and absf(_player.global_position.y - global_position.y) < 1.6:
		if hunt == null and not _reserve_knife(config.melee_windup):
			_dodge_t = 0.0
			# Yield the stabbing lane. Use the same ledge and crowd probes as ranged guards.
			return [_cover_plan.evade(self, dt, to_p), to_p]
		_melee_t = config.melee_windup
		if hunt != null:
			hunt.strike = to_p.normalized()      # heard through horde_voices.gd, on both PCs
		else:
			_mark.text = "!"
			_mark.modulate = Color(1.0, 0.85, 0.1)
			_mark.visible = true
			_dodge_t = 0.0
			anim.fire()
		return [Vector3.ZERO, to_p]
	if hunt == null and sees_player and _dodge_t <= 0.0 and react.want_evade(player_aiming_at_me(), dist) and randf() < config.evade_chance:
		# the player drew a bead on it: break the line with a sidestep that still closes in
		var fwd := to_p.normalized()
		var side := fwd.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
		if test_move(global_transform, side * 0.8):
			side = -side
		_dodge_dir = (side * 0.85 + fwd * 0.45).normalized()
		_dodge_t = 0.32
		look.react(&"torso", global_basis.inverse() * -side, 0.8)
	if not sees_player:
		return _march(_investigate(config.run_speed), to_p, dist)
	if dist < config.melee_range * 0.65 and absf(brain.last_known.y - global_position.y) < 1.6:
		return [Vector3.ZERO, to_p]
	if (stays or not _may_advance()) and dist > config.melee_range * 1.5:
		return [Vector3.ZERO, to_p]
	return _march(_nav_vel(brain.last_known, config.run_speed), to_p, dist)

## A zombie looks where it goes. Only close by it turns to its prey, otherwise it would walk sideways on every other way.
func _march(go: Vector3, to_p: Vector3, dist: float) -> Array:
	return [go, go if hunt != null and not HordeWays.off and dist > 5.0 and go.length_squared() > 0.25 else to_p]

func _stab(dist: float) -> void:
	_melee_cd = config.melee_cooldown
	if hunt == null:
		look.stab(1.0)
	elif sees_player and (_to_player_flat().angle_to(hunt.strike) > deg_to_rad(config.attack_arc) or not los(aim_point(), _player_chest())):
		return
	if not sees_player or not _player_alive() or dist > config.melee_range + minf(0.5, config.melee_range * 0.3) or absf(_player.global_position.y - global_position.y) >= 1.6:
		return    # Breaking sight or leaving reach during the wind-up makes the stab miss.
	var d := _player.get_node_or_null("Damageable") as Damageable
	if d != null:
		var dir := (_player.global_position - global_position).normalized()
		d.take_damage(config.melee_damage, {"source": "enemy", "shooter": self, "point": _player_chest(), "dir": dir,
				"enemy": config.display_name, "melee": true})
		melee_strikes += 1
		melee_hit.emit(self)
		Sfx.play_at(self, _player_chest(), &"hit_body" if config.weapon == &"claws" else &"enemy_stab", &"hit_body", 0.1, -2.0)

func _tick_alive(dt: float) -> void:
	_hit_cd = maxf(0.0, _hit_cd - dt)
	_sound_gap = maxf(0.0, _sound_gap - dt)
	_stun = maxf(0.0, _stun - dt)
	_flinch_t = maxf(0.0, _flinch_t - dt)
	react.tick(dt)
	footing.tick(dt)
	_pick_target(dt)
	var want := Vector3.ZERO
	var face := Vector3.ZERO
	var alive_player := ai_enabled and _player_alive()
	sees_player = false
	if alive_player:
		var pc := _player_chest()
		var origin := eye()
		var fov := brain.view_cone(_flat_dist(_player.global_position))
		_sight_probe -= dt
		# Budget only failed distant idle probes. Never reuse a positive ray result
		# for aiming: a gate can close or a player can leave view in a single tick.
		if _sight_probe <= 0.0 or brain.state != EnemyBrain.State.IDLE or config.melee_range > 0.0 \
				or origin.distance_squared_to(pc) < config.peripheral_range * config.peripheral_range:
			if hunt != null and _sight_probe > 0.0:
				sees_player = _hunt_sight
			else:
				sees_player = EnemyBrain.can_see(origin, -global_basis.z, pc, fov, minf(config.sight_range, WAIT_SIGHT) if waits else config.sight_range, true) \
						and (los(origin, pc) or los(origin, _player_head()))
				if hunt != null:
					# The infected never aim. Out of claw reach a look ten times a second is enough.
					_hunt_sight = sees_player
					_sight_probe = 0.1 if origin.distance_squared_to(pc) > 25.0 else 0.0
			if not sees_player and brain.state == EnemyBrain.State.IDLE:
				_sight_probe = minf(0.12, config.reaction_min * 0.3)
		brain.on_route = _has_spot
		brain.tick(dt, sees_player, _player.global_position, damageable.health / damageable.max_health)
		if config.melee_range <= 0.0 and sees_player:
			_health_probe -= dt
			if _health_probe <= 0.0:
				_health_probe = maxf(0.1, config.reaction_min * 0.5)
				var observed_health := _player.get_node_or_null("Damageable") as Damageable
				if observed_health != null:
					brain.observe_health(observed_health.health)
			_reload_probe += dt
			if _reload_probe >= 0.1:
				brain.observe_reload(_player_reloading(), _reload_probe)
				_reload_probe = 0.0
				if brain.opening_window > 1.15 and brain.pushing():
					_say(&"reloading")
	elif ai_enabled:
		brain.tick(dt, false, global_position, 1.0)
	if hunt == null and alive_player:
		_watch_air(dt)
	if brain.just_spotted:
		if board != null and sees_player:
			board.report_contact(brain.last_known)
		spotted.emit(self)
		if config.weapon != &"claws" and Engine.get_physics_frames() - _last_hurt_frame > 60:      # woken by a bullet he has no breath for the radio
			Sfx.play_at(self, eye(), &"enemy_spotted", &"", 0.05, -5.0)
		_say(&"contact", false)
		_turn_hold = 0.09 if _posted else 0.2
		if _player_ok() and _flat_dist(_player.global_position) < 5.0:
			# surprised up close: a startled half step back and a longer beat before the first round
			brain.reaction_left += 0.08 if _posted else 0.2
			var back := global_position - _player.global_position
			back.y = 0.0
			if back.length() > 0.1 and config.melee_range <= 0.0:
				_dodge_dir = back.normalized()
				_dodge_t = 0.22
		if _player_ok():
			look.surprise(signf(angle_difference(global_rotation.y, atan2(-(_player.global_position.x - global_position.x),
					-(_player.global_position.z - global_position.z)))))
	if hunt == null and _melee_t > 0.0 and (not alive_player or brain.state not in [EnemyBrain.State.ENGAGE, EnemyBrain.State.COVER, EnemyBrain.State.FLANK]):
		_cancel_knife()
	_goal_cd = maxf(0.0, _goal_cd - dt)
	if _pending_plan >= 0:
		if _pending_plan != brain.state or not alive_player or (not sees_player and brain.state != EnemyBrain.State.COVER):
			_pending_plan = -1
		else:
			_request_plan()
	# A flank decision can enter COVER with a validated marker already reserved.
	if brain.state != _prev_state:
		_on_state_change(_prev_state, brain.state)
		_prev_state = brain.state
	_mark.visible = hunt == null and (brain.state == EnemyBrain.State.ALERT or _charge_wind > 0.0 or _melee_t > 0.0 or _throw_t > 0.0)
	if brain.state == EnemyBrain.State.ALERT and _melee_t <= 0.0 and _throw_t <= 0.0:
		_mark.text = "!"
		_mark.modulate = Color(1.0, 0.25, 0.15)
	if injury.crawling() and hunt == null and brain.state in [EnemyBrain.State.COVER, EnemyBrain.State.FLANK]:
		brain.state = EnemyBrain.State.ENGAGE     # no peeking, no flanking on the belly
		_prev_state = brain.state
		_release_cover()
	if ai_enabled:
		if config.weapon != &"claws":
			_follow_order(dt)
			_scan_projectiles(dt)
			_flee_blast(dt)
			_tick_grenade(dt)
		match brain.state:
			EnemyBrain.State.IDLE:
				if brain.aware and brain.time_in_state < 8.0:
					home = global_position      # it settles where the hunt ended instead of walking back across the map
					# AI-2: after a fight it guards toward where the player was instead of wandering off with its back turned
					var g := brain.last_known - global_position
					g.y = 0.0
					face = g.rotated(Vector3.UP, sin(brain.time_in_state * 0.7) * deg_to_rad(35.0))
				else:
					want = _patrol(dt)
					if _posted:
						# Hold the assigned approach even when crossing to another sentry point.
						var watch := _guard_entry - global_position
						face = watch.rotated(Vector3.UP, sin(brain.time_in_state * 1.35) * 0.26)
					else:
						face = want
			EnemyBrain.State.ALERT:
				face = _to_player_flat()
			EnemyBrain.State.ENGAGE:
				var r := _rush(dt) if config.melee_range > 0.0 else _engage(dt)
				want = r[0]
				face = r[1]
			EnemyBrain.State.COVER:
				var rc := _rush(dt) if config.melee_range > 0.0 else _take_cover(dt)
				want = rc[0]
				face = rc[1]
			EnemyBrain.State.FLANK:
				var rf := _rush(dt) if config.melee_range > 0.0 else _flank(dt)
				want = rf[0]
				face = rf[1]
			EnemyBrain.State.SEARCH:
				_track_search(dt)
				want = _investigate(config.run_speed * 0.9 if _flat_dist(brain.search_point()) > 22.0 else config.walk_speed * 1.4)
				face = _to_player_flat() if brain.time_in_state < 0.4 else want
				if want.is_zero_approx() and brain.time_in_state >= 0.4:
					# at the last known position: the head sweeps the room (flashlight-like), the body follows lazily
					var sweep := sin(brain.time_in_state * 1.1) * deg_to_rad(config.search_sweep_deg)
					var look_dir := Vector3.FORWARD.rotated(Vector3.UP, _search_yaw + sweep)
					_look_pt = eye() + look_dir * 8.0 + Vector3.DOWN * 0.6
					_look_t = 0.25
					face = Vector3.FORWARD.rotated(Vector3.UP, _search_yaw + sweep * 0.35)
	var out := Vector3.ZERO
	if hunt == null and config.melee_range <= 0.0 and brain.state in [EnemyBrain.State.ENGAGE, EnemyBrain.State.COVER, EnemyBrain.State.FLANK]:
		out = _leave_lane(dt)
	if _throw_t > 0.0:
		want = Vector3.ZERO
		face = _to_player_flat()
	if hunt != null:
		want = hunt.steer(self, want, dt)
	want = _face_cap(want, face)
	if not out.is_zero_approx():
		want = out * config.run_speed * 0.85
	want *= minf(react.speed_mult(damageable.health / damageable.max_health), injury.speed())
	if has_shield():
		guard.tick(dt, _tele_t > 0.0 or _burst_left > 0 or react.staggered())
		look.brace = guard.handle()
	if hunt == null and injury.maimed():
		if injury.disarmed():
			want = _flee_hurt()
			face = want
		elif injury.crawling():
			var low := _prone(dt)
			want = low[0]
			face = low[1]
	if injury.crawling():
		_dodge_t = 0.0
	if _dodge_t > 0.0:
		_dodge_t -= dt
		want = _dodge_dir * config.run_speed
		face = _to_player_flat() if brain.is_hostile() and config.melee_range <= 0.0 else _dodge_dir
	if _flinch_t > 0.0 and not react.staggered() and _dodge_t <= 0.0:
		want *= 0.1          # flinching: feet stop, the shove carries the body
		face = Vector3.ZERO
	want *= hit_react.pace()
	if react.staggered() and not react.shot:
		# stumbling back along the hit (the push fades out) or down on one knee: no turning, no shooting
		if react.stagger_kind == EnemyReact.Stagger.STUMBLE:
			want = _stumble_dir * config.stumble_speed * clampf(react.stagger_t / maxf(config.stumble_time, 0.05), 0.0, 1.0)
		else:
			want = Vector3.ZERO
		face = Vector3.ZERO
		_stun = maxf(_stun, 0.05)
	_move(dt, want, face)
	if hunt == null:
		_update_fire(dt)
		_update_laser()
	_choose_pose(dt)

## AI-2 (owner GP-1 video: enemies ran away with their backs turned and hardly fired): a hostile gunman keeps facing the
## player and only moves away from that facing at strafe pace, so it can keep shooting while it repositions. Running
## flat out is allowed toward the player (or roughly), never backwards.
func _face_cap(want: Vector3, face: Vector3) -> Vector3:
	if not brain.is_hostile() or config.melee_range > 0.0 or face.length() < 0.1 or want.length() < 0.1:
		return want
	if brain.state == EnemyBrain.State.ENGAGE and sees_player and not brain.pushing() and not _far():
		return want.limit_length(config.strafe_speed * 1.15)   # advancing on a visible player: walk and shoot, no sprint
	var off := rad_to_deg(Vector2(want.x, want.z).angle_to(Vector2(face.x, face.z)))
	if absf(off) <= 70.0:
		return want
	return want.limit_length(config.strafe_speed * 1.15)

## Both arms gone: he only runs.
func _flee_hurt() -> Vector3:
	var speed := WOUND_TUNE.prone_speed * injury.speed() if injury.crawling() else config.run_speed * 0.8 * injury.speed()
	if _has_spot and not _reached_spot():
		return _nav_vel(_spot, speed)
	if not injury.crawling() and _goal_cd <= 0.0 and SquadBoard.navigation_slot(Engine.get_physics_frames(), true) and _pick_fallback():
		return _nav_vel(_spot, speed)
	var away := (global_position - brain.last_known).slide(Vector3.UP).normalized()
	for turn in [0.0, 0.8, -0.8, 1.6, -1.6]:
		var dir := away.rotated(Vector3.UP, turn)
		if _safe_stride(dir):
			return dir * speed
	return Vector3.ZERO

## A leg gone: he drags himself behind the next cover if there is one close by, then turns round and shoots lying down.
func _prone(dt: float) -> Array:
	if _prone_t == 0.0 and brain.is_hostile():
		if _pick_fallback() and _spot.distance_to(global_position) > WOUND_TUNE.prone_cover:
			_has_spot = false
	_prone_t += dt
	if _has_spot and _prone_t < WOUND_TUNE.prone_cover / WOUND_TUNE.prone_speed and not _reached_spot():
		var go := _nav_vel(_spot, WOUND_TUNE.prone_speed)
		return [go, go]
	return [Vector3.ZERO, _to_player_flat() if brain.is_hostile() else Vector3.ZERO]

## What the enemy believes it aims at. Trails and only partly leads a moving player.
func _aim_point() -> Vector3:
	return _track.point(config.track_delay, config.track_lead * (0.55 if _air else 1.0))

func _player_velocity() -> Vector3:
	return (_player as CharacterBody3D).velocity if _player is CharacterBody3D else _track.speed

## A player on the hook: track him with a human delay, call it out, spread, get out from under him, cut his landing.
func _watch_air(dt: float) -> void:
	_air_dodge = maxf(0.0, _air_dodge - dt)
	_cut_scan = maxf(0.0, _cut_scan - dt)
	_roof_scan = maxf(0.0, _roof_scan - dt)
	if _roof and (board == null or not board.airborne() or (not _has_spot and global_position.y < _spot.y - 1.0)):
		_roof = false          # he is back on the ground, or we were thrown off
	if not sees_player:
		_track.reset()
		_air = false
		brain.air_threat = board != null and board.airborne()
		return
	_track.tick(dt, _player_chest().lerp(_player_head(), 0.3), config.track_delay)
	_air_scan -= dt
	if _air_scan > 0.0:
		return
	_air_scan = 0.12
	var body := _player as CharacterBody3D
	var vel := _player_velocity()
	var above := _player.global_position.y - global_position.y
	_air = body != null and not body.is_on_floor() and (above > 2.5 or vel.length() > 9.0)
	brain.air_threat = _air or (board != null and board.airborne())
	if not _air or board == null or not brain.is_hostile():
		return
	board.air_until = board.clock + 1.6
	if board.clock >= board.air_call:
		board.air_call = board.clock + 9.0
		_say(&"airborne")
	var flat := (_player.global_position - global_position).slide(Vector3.UP)
	if flat.length() < 6.0 and vel.length() > 7.0 and _air_dodge <= 0.0 and config.role not in [&"heavy", &"brute", &"shield"]:
		# He comes in overhead: out of his line, and a fresh look before the next shot.
		_air_dodge = 2.6
		var side := vel.slide(Vector3.UP).normalized().cross(Vector3.UP)
		side = side if side.dot(-flat) >= 0.0 else -side
		if _safe_stride(side):
			_dodge_dir = side
			_dodge_t = 0.35
		brain.reaction_left = maxf(brain.reaction_left, config.reaction_min)
		_stop_burst()
		_repos_t = 0.0
		return
	if _roof or (_roof_scan <= 0.0 and _pick_roof()):
		return
	if _cut_scan > 0.0 or order == SquadBoard.Order.SUPPRESS or not _may_advance() or config.melee_range > 0.0 or not _nav_ready() \
			or config.role in [&"heavy", &"marksman", &"sentinel", &"shield"] or brain.state != EnemyBrain.State.ENGAGE:
		return
	_cut_scan = 1.1
	var down := EnemyBrain.landing(_player.global_position, vel, global_position.y)
	var stand := down + (global_position - down).slide(Vector3.UP).normalized() * maxf(4.0, config.preferred_min)
	if stand.distance_to(global_position) < 4.0 or stand.distance_to(global_position) > 24.0:
		return
	stand = NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), stand)
	if _route_length(stand, 32.0, false) < INF:
		_spot = stand
		_has_spot = true
		_say(&"cutoff")

## A swinger owns the street, a roof takes that away. The nearest roof with a walkable way up, two men per squad.
func _pick_roof() -> bool:
	_roof_scan = brain.rng.randf_range(2.0, 4.0)
	if config.melee_range > 0.0 or config.role in [&"heavy", &"brute", &"shield"] or order == SquadBoard.Order.SUPPRESS \
			or brain.state != EnemyBrain.State.ENGAGE or not _nav_ready():
		return false
	var taken := 0
	for m in board.members:
		taken += int(is_instance_valid(m) and m != self and not m.is_dead() and m._roof)
	if taken >= ROOF_POSTS:
		return false
	if not SquadBoard.navigation_slot(Engine.get_physics_frames(), true):
		_roof_scan = 0.2
		return false
	var best := Vector3.INF
	for i in 6:
		var over := global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 6.0 + brain.rng.randf()) * (7.0 if i % 2 == 0 else 13.0)
		over.y += 3.6 if i % 3 == 0 else 6.8
		var spot := NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), over)
		if spot.y - global_position.y < 1.45 or spot.y - global_position.y > 8.3 or _flat_dist(spot) > 20.0:
			continue
		if (not best.is_finite() or _flat_dist(spot) < _flat_dist(best)) and spot.distance_to(brain.last_known) > config.preferred_min \
				and spot.distance_to(brain.last_known) < config.engage_range * 0.7 and los(spot + Vector3.UP * 1.5, _player_chest()):
			best = spot
	if not best.is_finite() or _route_length(best, 42.0, false) == INF:
		return false
	_spot = best
	_has_spot = true
	_roof = true
	_say(&"roof")
	return true

## Straight-line charge: tell, locked direction, a wall stops him the hard way. Empty = not charging.
func _charge(dt: float, to_p: Vector3, dist: float) -> Array:
	_charge_cd = maxf(0.0, _charge_cd - dt)
	if _charge_wind > 0.0:
		_charge_wind -= dt
		_mark.visible = true
		if _charge_wind <= 0.0:
			_charge_dir = -global_basis.z
			_charge_t = 1.5
			charges += 1
		return [Vector3.ZERO, to_p]
	if _charge_t > 0.0:
		_charge_t -= dt
		if dist < config.melee_range and to_p.normalized().dot(_charge_dir) > 0.5 and sees_player \
				and absf(_player.global_position.y - global_position.y) < 1.6:
			_charge_t = 0.0
			_melee_cd = config.melee_cooldown
			var d := _player.get_node_or_null("Damageable") as Damageable
			if d != null:
				d.take_damage(config.melee_damage * 1.3, {"source": "enemy", "shooter": self, "point": _player_chest(), "dir": _charge_dir,
						"enemy": config.display_name, "melee": true})
				melee_strikes += 1
				melee_hit.emit(self)
				Sfx.play_at(self, _player_chest(), &"kick_impact", &"hit_body", 0.1, 0.0)
			return [Vector3.ZERO, to_p]
		if is_on_wall() and get_wall_normal().dot(_charge_dir) < -0.5 and _hv.length() > 3.0:
			_charge_t = 0.0
			react.stagger_kind = EnemyReact.Stagger.STUMBLE
			react.stagger_t = 1.8
			_apply_stagger(react.stagger_kind, -_charge_dir)
			return [Vector3.ZERO, Vector3.ZERO]
		if not _safe_stride(_charge_dir) and not is_on_wall():
			_charge_t = 0.0
		return [_charge_dir * config.charge_speed, _charge_dir]
	if _charge_cd <= 0.0 and sees_player and brain.reaction_left <= 0.0 and dist > 6.0 and dist < 17.0 \
			and absf(_player.global_position.y - global_position.y) < 1.2 and rad_to_deg((-global_basis.z).angle_to(to_p)) < 25.0 \
			and los(global_position + Vector3.UP * 0.5, _player.global_position + Vector3.UP * 0.5):
		_charge_cd = 6.0
		_charge_wind = 0.8
		_mark.text = "!!"
		_mark.modulate = Color(1.0, 0.45, 0.1)
		_say(&"charge")
		look.react(&"torso", Vector3(0, 0, 1), 1.4)
		return [Vector3.ZERO, to_p]
	return []

func _on_state_change(from: EnemyBrain.State, to: EnemyBrain.State) -> void:
	if to == EnemyBrain.State.SEARCH:
		# Non-leading members hold the reported angle while the scout moves.
		# Scanning around the previous body's yaw had them turn back to a wall.
		var clue := brain.search_point() - global_position
		_search_slot = -1
		_search_yaw = atan2(-clue.x, -clue.z) if clue.slide(Vector3.UP).length_squared() > 0.25 else global_rotation.y
		_has_spot = false
	if from == EnemyBrain.State.COVER:
		_release_cover()
	if to == EnemyBrain.State.COVER and not is_instance_valid(_cover):
		_request_plan()
	if to == EnemyBrain.State.ENGAGE or to == EnemyBrain.State.FLANK:
		_has_spot = false
		_repos_t = brain.rng.randf_range(0.9, minf(config.reposition_interval, 2.8))
	if to == EnemyBrain.State.FLANK:
		_request_plan()

## Defer whole decisions, never mark a candidate unreachable because another
## squad spent this frame's path allowance. A changed order cancels stale work.
func _request_plan() -> void:
	if config.melee_range > 0.0:
		return
	if not SquadBoard.navigation_slot(Engine.get_physics_frames(), true):
		_pending_plan = brain.state
		return
	_pending_plan = -1
	match brain.state:
		EnemyBrain.State.COVER:
			if order != SquadBoard.Order.RETREAT or not _pick_fallback():
				_pick_cover()
		EnemyBrain.State.FLANK:
			_pick_flank()
		EnemyBrain.State.ENGAGE:
			if _far():
				_pick_bound()
			else:
				_pick_spot()

## Outside its fighting distance: closing in comes before trading shots.
func _far() -> bool:
	return _flat_dist(brain.last_known) > minf(config.preferred_max + 4.0, config.engage_range)

func _player_reloading() -> bool:
	var holder: Variant = _player.get(&"weapon_holder")
	return is_instance_valid(holder) and holder.states.size() > holder.current and holder.states[holder.current].reloading

func _to_player_flat() -> Vector3:
	if not _player_ok():
		return Vector3.ZERO
	var remembered := brain.search_point() if brain.state == EnemyBrain.State.SEARCH else brain.last_known
	var d := remembered - global_position if not sees_player else _player.global_position - global_position
	d.y = 0.0
	return d

# ---- movement helpers

func _nav_ready() -> bool:
	var map := nav.get_navigation_map()
	return map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0

func _nav_vel(target: Vector3, speed: float) -> Vector3:
	if not _nav_ready():
		return Vector3.ZERO
	if hunt != null and not HordeWays.off and _player_ok():
		if _refresh_goal:
			_refresh_goal = false
			hunt.ways.restart()
		return hunt.ways.velocity(self, target, _player_velocity(), speed)
	var change := nav.target_position.distance_squared_to(target)
	if hunt != null:
		# A new goal means a new path search over the whole map. From afar a step of the prey hardly bends the way, so the
		# goal may lag by a twelfth of the distance. Up close it follows as before. A few searches per tick, no pile-ups.
		var slack := maxf(0.16, global_position.distance_squared_to(target) / 144.0)
		if change > slack and SquadBoard.navigation_slot(Engine.get_physics_frames(), false):
			nav.target_position = target
	elif _refresh_goal or change > 0.16:
		# A runner changes the last seen position every tick. Follow the
		# current path between samples, but never walk toward a stale floor.
		var urgent := _refresh_goal or change > config.run_speed * config.run_speed or absf(nav.target_position.y - target.y) > nav.height
		if (_goal_cd <= 0.0 or _refresh_goal) and SquadBoard.navigation_slot(Engine.get_physics_frames(), false):
			nav.target_position = target
			_refresh_goal = false
			_goal_cd = minf(config.reaction_min, nav.path_desired_distance / maxf(config.run_speed, 1.0))
		elif urgent:
			return Vector3.ZERO
	if nav.is_navigation_finished():
		return Vector3.ZERO
	var d := nav.get_next_path_position() - global_position
	# The funnel can interpolate a waypoint through the ramp into a lower deck.
	# Consume only the underfoot waypoint on a supported slope. Keep the final
	# target tolerance intact, even when two decks overlap in plan view.
	if absf(d.y) > nav.path_desired_distance and d.slide(Vector3.UP).length_squared() < 0.04 \
			and is_on_floor() and get_floor_normal().y < 0.99:
		var radius := nav.path_desired_distance
		nav.path_desired_distance = d.length() + 0.01
		d = nav.get_next_path_position() - global_position
		nav.path_desired_distance = radius
	d.y = 0.0
	return d.normalized() * speed if d.length() > 0.05 else Vector3.ZERO

func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()

func _move(dt: float, want: Vector3, face: Vector3) -> void:
	var accel := ACCEL
	_hv = _hv.move_toward(Vector3(want.x, 0, want.z), accel * dt)
	if is_on_floor():
		_vy = -0.5
	else:
		_vy -= 19.6 * dt
	var f := face
	f.y = 0.0
	_face = f
	_turn_hold = maxf(0.0, _turn_hold - dt)
	var yaw_before := global_rotation.y
	if f.length() > 0.1 and _turn_hold <= 0.0:
		var target := atan2(-f.x, -f.z)
		var turned := lerp_angle(global_rotation.y, target, 1.0 - exp(-config.turn_speed * dt))
		if hunt == null:
			var cap := config.turn_rate_max * dt
			turned = global_rotation.y + clampf(angle_difference(global_rotation.y, turned), -cap, cap)
		global_rotation.y = turned
	_turn_rate = angle_difference(yaw_before, global_rotation.y) / maxf(dt, 0.0001)
	var pace := (_hv + Vector3(0, _vy, 0)) * local_time.scale
	_model.position.y = move_toward(_model.position.y, _model_base_y, dt * 1.8)
	_step_wait -= dt
	if is_on_floor() and is_on_wall() and _hv.length_squared() > 0.1 and _step_wait <= 0.0 and _wall_is_solid():
		_step_up(_hv.normalized())
	var from := global_transform
	velocity = pace * _stride_n   # one move covers the whole window
	move_and_slide()
	velocity /= _stride_n
	if get_slide_collision_count() > 0:
		LooseProp.brush(self, pace)
	var travel := get_position_delta()
	var blocked := travel.length() < _stride_n * local_time.scale * get_physics_process_delta_time() * 0.25
	if _stride_n > 1:
		_glide = travel / _stride_n
		_glide_left = _stride_n - 1
		_glide_scale = maxf(local_time.scale, 0.02)
		var turn := angle_difference(yaw_before, from.basis.get_euler().y)
		_glide_yaw = turn / _stride_n
		from.origin += _glide
		if _glide_yaw != 0.0:
			from.basis = Basis(Vector3.UP, _glide_yaw - turn) * from.basis
		global_transform = from
		travel = _glide
	else:
		_glide_left = 0
	_lod_motion += Vector3(travel.x, 0.0, travel.z)
	# Drop an obstructed goal and step along the wall before trying the route again.
	if is_on_wall() and is_on_floor() and want.length() > 0.8 and blocked and not react.staggered():
		_blocked_time += dt
		if _blocked_time > 0.45:
			_blocked_time = 0.0
			_refresh_goal = true
			_has_spot = false
			_repos_t = 1.0
			var tangent := get_wall_normal().cross(Vector3.UP).normalized()
			if tangent.dot(want) < 0:
				tangent = -tangent
			_dodge_dir = -tangent if test_move(global_transform, tangent * 0.7) else tangent
			_dodge_t = 0.25
	else:
		_blocked_time = 0.0

## False while only other bodies are in the way. Nobody climbs his neighbour, and in a crowd that is the usual case.
func _wall_is_solid() -> bool:
	for i in get_slide_collision_count():
		var touch := get_slide_collision(i)
		if touch.get_normal().y < 0.7 and not (touch.get_collider() is CharacterBody3D):
			return true
	return false

## Only climb a low ledge when the capsule has room above it and solid footing beyond it.
func _step_up(direction: Vector3) -> void:
	const UP := Vector3.UP * 0.42
	var across := direction * 0.34
	var raised := global_transform.translated(UP)
	_step_wait = 0.1      # a wall stays a wall: the next try may wait, a real step clears this below
	if test_move(global_transform, UP) or test_move(raised, across):
		return
	var floor_hit := KinematicCollision3D.new()
	if not test_move(raised.translated(across), -UP, floor_hit) or floor_hit.get_normal().y < 0.8:
		return
	var lift := UP.y + floor_hit.get_travel().y
	if lift > 0.02:
		_step_wait = 0.0
		global_position.y += lift
		_model.position.y -= lift

# ---- states

## Defend a real doorway. No player coordinates are supplied and the guard
## still needs its own sighting, reaction, sightline and warning shot to fire.
func post_at(entry: Vector3, slot: int) -> void:
	_guard_entry = entry
	_posted = true
	_patrol_t = 0.5 + float(slot % 3) * 0.65
	var toward := entry - global_position
	global_rotation.y = atan2(-toward.x, -toward.z)

func _patrol(dt: float) -> Vector3:
	_patrol_t -= dt
	if _patrol_go:
		if _flat_dist(_patrol_to) < 0.9 or _patrol_t <= 0.0:
			_patrol_go = false
			_patrol_t = brain.rng.randf_range(0.85, 2.0)
			return Vector3.ZERO
		return _nav_vel(_patrol_to, config.walk_speed)
	if _patrol_t <= 0.0 and _nav_ready():
		var a := brain.rng.randf() * TAU
		var sweep := Vector3(cos(a), 0, sin(a))
		if _posted:
			# Short lateral patrols keep each weapon on its assigned floor and lane.
			sweep = (_guard_entry - home).cross(Vector3.UP).normalized() * signf(cos(a))
		var p := home + sweep * brain.rng.randf_range(2.0, minf(4.0, patrol_radius) if _posted else patrol_radius)
		var post := NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), p)
		if _posted and (absf(post.y - home.y) > 1.0 or post.distance_squared_to(p) > 2.25):
			post = home
		_patrol_to = post
		_patrol_go = true
		_patrol_t = 4.0 if _posted else 8.0
	return Vector3.ZERO

func _engage(dt: float) -> Array:
	if not _player_ok():
		return [Vector3.ZERO, Vector3.ZERO]
	var to_p := _to_player_flat()
	var dist := to_p.length()
	var dir_p := to_p.normalized() if dist > 0.01 else -global_basis.z
	var far := lerpf(config.preferred_max, config.preferred_min * 1.3, config.aggression)
	_repos_t -= dt
	if order == SquadBoard.Order.SUPPRESS:
		_repos_t = maxf(_repos_t, 1.0)   # the suppressor holds its position
	_strafe_t -= dt
	if not sees_player:
		# Hold the last sightline first. Only the designated scout follows a stale lead.
		return [_investigate(config.run_speed * 0.8), to_p]
	if stays:
		return [_cover_plan.evade(self, dt, to_p), to_p]
	# Back off only when a visible player is actually closing. A moving target
	# crossing the lane should not force a defender to abandon a firing angle.
	if has_shield():
		# Walks the player down behind the shield. Slow to turn, so circling, height or the hook beat him.
		if dist > config.preferred_min + 1.0:
			return [_nav_vel(brain.last_known, config.run_speed if dist > config.preferred_max else config.strafe_speed), to_p]
		return [Vector3.ZERO, to_p]
	if _roof:
		if _has_spot and not _reached_spot():
			return [_nav_vel(_spot, config.run_speed), to_p]
		_has_spot = false
		_repos_t = maxf(_repos_t, 1.0)
		return [_cover_plan.evade(self, dt, to_p), to_p]
	var closing := brain.closing_speed(global_position)
	if closing > config.run_speed and dist < config.preferred_min + closing * config.reaction_max and _safe_stride(-dir_p):
		_has_spot = false
		return [-dir_p * config.strafe_speed, to_p]
	if brain.pushing() and order != SquadBoard.Order.SUPPRESS and (_may_advance() or config.aggression >= 0.5) \
			and config.role not in [&"heavy", &"marksman", &"sentinel"] and dist > maxf(3.0, config.preferred_min * 0.5) + 2.0:
		return [_nav_vel(brain.last_known, config.run_speed), to_p]
	if _far():
		return _close_in(dt, to_p, dist)
	if _has_spot:
		if _reached_spot():
			_has_spot = false
			_repos_t = randf_range(config.reposition_interval * 0.6, config.reposition_interval * 1.4)
		else:
			return [_nav_vel(_spot, config.run_speed * 0.85), to_p]
	if dist > far + 3.0 and _may_advance():
		if _repos_t <= 0.0 and brain.state == EnemyBrain.State.ENGAGE:
			_request_plan()
			_repos_t = maxf(1.0, config.reposition_interval)
		return [_nav_vel(_spot, config.run_speed * 0.9) if _has_spot else _cover_plan.evade(self, dt, to_p, true), to_p]
	if dist < config.preferred_min and _safe_stride(-dir_p):
		return [-dir_p * config.strafe_speed, to_p]
	if _repos_t <= 0.0 and brain.state == EnemyBrain.State.ENGAGE:
		_request_plan()
		_repos_t = randf_range(config.reposition_interval * 0.6, config.reposition_interval * 1.4)
	if _strafe_t <= 0.0:
		_strafe_t = randf_range(1.2, 2.8)
		_strafe_dir = -_strafe_dir if randf() < 0.6 else _strafe_dir
	return [_cover_plan.evade(self, dt, to_p), to_p]

## Keep the distance to running mates without leaving the route.
func _spread_out(go: Vector3) -> Vector3:
	if go.is_zero_approx() or hunt != null:
		return go
	if Engine.get_physics_frames() >= _bend_at:
		_bend_at = Engine.get_physics_frames() + 12
		_bend = _separation() * 0.9
		if not _bend.is_zero_approx() and not _safe_stride((go.normalized() + _bend).normalized()):
			_bend = Vector3.ZERO
	return (go.normalized() + _bend).normalized() * go.length()

## Push away from squad mates standing closer than 2.5 m so a group spreads out instead of stacking in one doorway.
func _separation() -> Vector3:
	if board == null:
		return Vector3.ZERO
	var push := Vector3.ZERO
	var room := 5.0 if board.airborne() else 2.5   # no neat line for a swing-through
	for m in board.members:
		if m == self or not is_instance_valid(m) or not (m is Node3D):
			continue
		var d: Vector3 = global_position - (m as Node3D).global_position
		if absf(d.y) > 1.5 or m.is_dead():
			continue
		d.y = 0.0
		var l := d.length()
		if l < room:
			push += d.normalized() * (1.0 - l / room) if l > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	return push.limit_length(1.0)

static var _grid := {}        ## group -> {count, epoch, until, cells}
const GRID_CELL := 16.0

## Markers of a group around this enemy. An open world holds thousands, a decision only needs the ones in reach.
func _cover_points(reach := 0.0) -> Array:
	return _markers_near(COVER_GROUP, reach)

func _markers_near(group: StringName, reach: float) -> Array:
	var tree := get_tree()
	if reach <= 0.0:
		return tree.get_nodes_in_group(group)
	var now := Engine.get_physics_frames()
	var count := tree.get_node_count_in_group(group)
	var grid: Dictionary = _grid.get(group, {})
	if grid.is_empty() or grid.count != count or grid.epoch != SquadBoard.epoch or now >= int(grid.until) or now < int(grid.made):
		var cells := {}
		for n in tree.get_nodes_in_group(group):
			var marker := n as Node3D
			if marker != null:
				var key := Vector2i((Vector2(marker.global_position.x, marker.global_position.z) / GRID_CELL).floor())
				if not cells.has(key):
					cells[key] = []
				cells[key].append(marker)
		grid = {"count": count, "epoch": SquadBoard.epoch, "made": now, "until": now + 240, "cells": cells}
		_grid[group] = grid
	var out: Array = []
	var here := Vector2(global_position.x, global_position.z)
	var low := Vector2i(((here - Vector2.ONE * reach) / GRID_CELL).floor())
	var high := Vector2i(((here + Vector2.ONE * reach) / GRID_CELL).floor())
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for n in grid.cells.get(Vector2i(x, y), []):
				if is_instance_valid(n) and n.is_inside_tree():
					out.append(n)
	return out

## Closing in across open ground: run from cover to cover, one half of the squad moves while the other covers.
## Beyond engage_range nobody shoots, so everybody runs.
func _close_in(dt: float, to_p: Vector3, dist: float) -> Array:
	var outside := dist > config.engage_range
	if not outside and not board.bound_turn(self):
		return [_cover_plan.evade(self, dt, to_p), to_p]
	if _has_spot and _reached_spot():
		_has_spot = false
		_repos_t = minf(_repos_t, 0.4)
	if not _has_spot and _repos_t <= 0.0:
		_repos_t = 0.8
		_request_plan()
	var go := _spread_out(_nav_vel(_spot if _has_spot else brain.last_known, config.run_speed))
	return [go, go if go.length() > 0.5 else to_p]

## Next piece of cover on the way in. It has to gain ground without running past the fighting distance.
func _pick_bound() -> void:
	_has_spot = false
	if not _nav_ready():
		return
	var goal := brain.last_known
	var now := _flat_dist(goal)
	var ranked: Array = []
	for marker: Node3D in _cover_points(28.0):
		if _claimed.has(marker) and _claimed[marker] != self and is_instance_valid(_claimed[marker]):
			continue
		var point := marker.global_position
		var d := point.distance_to(global_position)
		var left := point.distance_to(goal)
		if d < 4.0 or d > 28.0 or now - left < 5.0 or left < config.preferred_min:
			continue
		var cost := left + d * 0.35
		for m in board.members:
			if m != self and is_instance_valid(m) and not m.is_dead():
				cost += maxf(0.0, 5.0 - point.distance_to(m._spot if m._has_spot else m.global_position)) * 3.0
		ranked.append([cost, point])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in mini(3, ranked.size()):
		if _route_length(ranked[i][1], 42.0, false) < INF:
			_spot = ranked[i][1]
			_has_spot = true
			return

## A broken squad runs for cover that is really farther away from the player.
func _pick_fallback() -> bool:
	_has_spot = false
	if not _nav_ready():
		return false
	var goal := brain.last_known
	var now := global_position.distance_to(goal)
	var ranked: Array = []
	for marker: Node3D in _cover_points(26.0):
		if _claimed.has(marker) and _claimed[marker] != self and is_instance_valid(_claimed[marker]):
			continue
		var point := marker.global_position
		var d := point.distance_to(global_position)
		var gain := point.distance_to(goal) - now
		if d > 26.0 or gain < minf(5.0, d * 0.4) or d < 3.0:
			continue
		ranked.append([d * 0.5 - gain * 0.6, point])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in mini(6, ranked.size()):
		var point: Vector3 = ranked[i][1]
		if CoverPlan.shields(self, point, goal + Vector3.UP * 1.55) and _route_length(point, 40.0, false) < INF:
			_spot = point
			_has_spot = true
			brain.state_timer = maxf(brain.state_timer, 5.0)
			return true
	return false

## Everybody searches his own stop. The hunt lasts as long as somebody is still travelling to one.
func _track_search(dt: float) -> void:
	if hunt != null or config.melee_range > 0.0 or board == null:
		return
	var clue := brain.search_point()
	if _search_slot < 0:
		_search_slot = 0 if board.has_contact() == false and board.alive_count() <= 1 else board.search_slot(self, clue)
		_search_leg = 0
		_search_wait = 0.0
		_search_at = _search_stop(clue)
	elif _search_leg == 0 and _search_slot == 0:
		_search_at = clue
	if _flat_dist(_search_at) < 1.6:
		_search_wait += dt
		if _search_wait > 1.6 and _search_leg < 3:
			_search_wait = 0.0
			_search_leg += 1
			_search_at = _search_stop(clue)
	elif brain.time_in_state < 40.0 and _hv.length() > 0.5:
		brain.state_timer = maxf(brain.state_timer, 3.0)

func _search_stop(clue: Vector3) -> Vector3:
	if _search_slot + _search_leg == 0 or not _nav_ready():
		return clue
	return NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), brain.search_leg(_search_slot, _search_leg, global_position))

func _pick_cover() -> void:
	_release_cover()
	_cover_plan.acquire(self, _claimed)

## Lower is better: close to me, near the preferred engagement distance, forward for aggressive enemies, and spread
## out from the squad (distance to allies and their bearing around the player, so the player gets attacked from angles).
func cover_score(p: Vector3, d: float, dp: float, my_dp: float) -> float:
	var s := d + brain.cover_range_cost(dp, my_dp)
	s -= config.aggression * maxf(0.0, my_dp - dp) * 0.3
	if board == null:
		return s
	var lk := brain.last_known
	var bearing := atan2(p.z - lk.z, p.x - lk.x)
	for m in board.members:
		if m == self or not is_instance_valid(m) or m.is_dead():
			continue
		var ap: Vector3 = (m._cover as Node3D).global_position if is_instance_valid(m._cover) else (m as Node3D).global_position
		var gap := ap.distance_to(p)
		if gap < 4.0:
			s += (4.0 - gap) * 2.0
		if absf(angle_difference(bearing, atan2(ap.z - lk.z, ap.x - lk.x))) < deg_to_rad(25.0):
			s += 3.0
	return s

func _release_cover() -> void:
	_cover_plan.reset()
	_peeking = false
	_blind = false
	if _cover != null and _claimed.get(_cover) == self:
		_claimed.erase(_cover)
		_previous_cover = _cover
	_cover = null

func _take_cover(dt: float) -> Array:
	if order == SquadBoard.Order.RETREAT and _has_spot:
		if _reached_spot():
			_has_spot = false
			_pick_cover()
		else:
			var run := _nav_vel(_spot, config.run_speed)
			return [run, run if run.length() > 0.5 else _to_player_flat()]
	return _cover_plan.move(self, dt)

func _nav_dir_or(fallback: Vector3) -> Vector3:
	return _hv if _hv.length() > 1.0 else fallback

func _may_advance() -> bool:
	return config.weapon == &"claws" or board == null or board.may_advance(self)

func _investigate(speed: float) -> Vector3:
	var searching := brain.state == EnemyBrain.State.SEARCH and hunt == null and config.melee_range <= 0.0
	if stays or not brain.ready_to_pursue():
		return Vector3.ZERO
	# One team member always holds the angle, everybody else hunts. Far from the clue the whole squad closes up first.
	if not _may_advance() and not (searching and (_flat_dist(brain.search_point()) > 26.0 or config.role == &"marksman" or _search_slot in [1, 2])):
		return Vector3.ZERO
	# Hold the assigned level when operating a long-range weapon with squad support.
	if config.role == &"marksman" and board != null and board.alive_count() > 1 and _flat_dist(brain.search_point()) < config.preferred_max:
		return Vector3.ZERO
	var destination := _search_at if searching and _search_slot >= 0 else brain.search_point()
	if _has_spot and not _reached_spot() and destination == brain.last_known:
		return _nav_vel(_spot, speed)
	return _spread_out(_nav_vel(destination, speed))

## Only free strafes need a ledge probe. Stairs and deliberate changes of level use navigation.
func _safe_stride(dir: Vector3) -> bool:
	if dir.is_zero_approx():
		return false
	if not is_on_floor():
		return true
	if test_move(global_transform, dir * 0.48):
		return false
	var next := global_position + dir.normalized() * 0.88
	var ray := PhysicsRayQueryParameters3D.create(next + Vector3.UP * 0.29, next + Vector3.DOWN * 0.74, 1)
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

## Only shortlisted destinations receive path queries. A marker on another deck may be
## close in world space yet unreachable without a detour through an entire room.
func _route_length(point: Vector3, limit: float, flank: bool) -> float:
	if not _nav_ready():
		return INF
	var path := NavigationServer3D.map_get_path(nav.get_navigation_map(), global_position, point, true)
	if path.size() < 2 or path[-1].distance_squared_to(point) > 1.44:
		return INF
	var keep_out := minf(4.0, global_position.distance_to(brain.last_known) * 0.58)
	var travelled := 0.0
	for i in range(1, path.size()):
		travelled += path[i - 1].distance_to(path[i])
		if travelled > limit:
			return INF
		if flank:
			var closest := Geometry3D.get_closest_point_to_segment(brain.last_known, path[i - 1], path[i])
			if closest.distance_to(brain.last_known) < keep_out:
				return INF
	return travelled

func _pick_spot() -> void:
	_choose_angle(false)

func _pick_flank() -> void:
	if brain.cover_cd <= 0.0 and _cover_plan.acquire(self, _claimed, true):
		return
	_choose_angle(true)

## Prefer designed passages, balconies and firing positions. Score the change in angle,
## vertical advantage, separation from allies and actual route length before committing.
func _choose_angle(flank: bool) -> void:
	_has_spot = false
	if not _player_ok() or not _nav_ready():
		return
	var advancing := _may_advance()
	if flank and not advancing:
		return
	var reach := 23.0 if advancing else 6.5
	if config.role == &"heavy":
		reach = minf(reach, 7.5)
	var points := _cover_points(reach)
	points.append_array(_markers_near(&"spawn_slot", reach))
	var ranked: Array = []
	for n in points:
		var marker := n as Node3D
		if not is_instance_valid(marker) or (_claimed.has(marker) and _claimed[marker] != self and is_instance_valid(_claimed[marker])):
			continue
		var point := marker.global_position
		var d := point.distance_to(global_position)
		if d < 2.7 or d > reach or absf(point.y - global_position.y) > 8.3:
			continue
		var cost := brain.angle_cost(global_position, point, flank)
		if not is_finite(cost):
			continue
		# An ally on a different floor may share XZ coordinates without sharing a firing position.
		if board:
			for m in board.members:
				if m == self or not is_instance_valid(m) or m.is_dead():
					continue
				var ally_goal: Vector3 = m._spot if m._has_spot else m.global_position
				cost += maxf(0.0, 3.3 - point.distance_to(ally_goal)) * 3.0
		ranked.append([cost, point])
	if flank:
		# A broad room with no authored side marker still has two lateral approaches.
		var bearing := (global_position - brain.last_known).slide(Vector3.UP).normalized()
		var radius := (config.preferred_min + config.preferred_max) * 0.5
		for side in [-1, 1]:
			var sample: Vector3 = brain.last_known + bearing.rotated(Vector3.UP, side * 1.12) * radius
			sample.y = global_position.y
			var projected := NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), sample)
			var cost := brain.angle_cost(global_position, projected, true) + 2.4
			if is_finite(cost) and projected.distance_to(global_position) <= reach:
				ranked.append([cost, projected])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var best := INF
	var probes := 0
	var route_limit := reach + (8.0 if flank else 4.0)
	for i in mini(9, ranked.size()):
		var point: Vector3 = ranked[i][1]
		if not los(point + Vector3.UP * 1.5, brain.last_known + Vector3.UP * 1.55):
			continue
		var travel := _route_length(point, route_limit, flank)
		var total := float(ranked[i][0]) + travel * 0.24
		if total < best:
			best = total
			_spot = point
			_has_spot = true
		probes += 1
		if probes >= 3:
			break

func _reached_spot() -> bool:
	return global_position.distance_to(_spot) < 0.92

func _flank(dt: float) -> Array:
	if _has_spot and _may_advance() and not _reached_spot():
		return [_nav_vel(_spot, config.run_speed), _to_player_flat()]
	if _has_spot:
		_has_spot = false
		flanks_done += 1
		brain.reaction_left = maxf(brain.reaction_left, config.reaction_min)
	if sees_player:
		return _engage(dt)
	return [_investigate(config.run_speed * 0.8), _to_player_flat()]

# ---- shooting

func _update_fire(dt: float) -> void:
	_fire_cd -= dt
	# Rechamber while repositioning, not only after the sights settle again.
	_pause = maxf(0.0, _pause - dt)
	if config.melee_range > 0.0 or _throw_t > 0.0 or _melee_t > 0.0 or _dropped:
		_stop_burst()
		return
	if not brain.is_hostile():
		_warned = false    # a new engagement gets the long tell and the warning round again
	var hv := _hv.length()
	var aligned := true
	if _player_ok():
		var f := _to_player_flat()
		aligned = f.length() < 0.1 or rad_to_deg((-global_basis.z).angle_to(f)) < 25.0
		# the gun itself must be on target (aim layer settled), so rounds never leave a barrel pointing elsewhere
		aligned = aligned and (_aim_w > 0.6 and aim_error_deg < 12.0 or anim_lod() >= 2)
	var hidden := brain.state == EnemyBrain.State.COVER and is_instance_valid(_cover) and not _peeking
	var sees := sees_player and not hidden
	var can := ai_enabled and brain.wants_fire(sees) and _stun <= 0.0 \
			and _player_alive() and _flat_dist(_player.global_position) < minf(config.fire_range, config.engage_range)
	# Pin a hidden player: visible, loud fire at the corner where he vanished. It ends the moment he shows himself,
	# so an aimed shot always starts with its own reaction and tell.
	var blind := not can and not hidden and ai_enabled and _stun <= 0.0 and brain.wants_suppress(sees_player) and _player_alive() \
			and _flat_dist(brain.last_seen) < minf(config.fire_range, config.engage_range)
	if blind != _burst_blind:
		_stop_burst()
		_burst_blind = blind
	can = can or blind
	if not can:
		_stop_burst()
		return
	# Aim can wobble for a few frames on stairs or during a sidestep. Hold
	# the tell briefly instead of restarting it every frame. Never fire here.
	if not aligned or hv >= config.strafe_speed * 1.25:
		_aim_gap += dt
		if _aim_gap >= 0.14:
			_stop_burst()
		return
	_aim_gap = 0.0
	var suppressing := order == SquadBoard.Order.SUPPRESS and config.weapon in [&"ar", &"smg", &"lmg"]
	var extra := 2 if suppressing else 0
	if _tele_t > 0.0:
		# telegraph: glint grows at the muzzle, then the burst starts
		_tele_t -= dt
		EnemyFx.set_glint(_glint, 1.0 - _tele_t / maxf(_tele_len, 0.01))
		if _tele_t <= 0.0:
			EnemyFx.set_glint(_glint, 0.0)
			_burst_left = config.burst_size_for(brain.rng.randf()) + extra
		return
	if _burst_left <= 0:
		if _pause <= 0.0:
			# fairness: only MAX_SHOOTERS enemies fire at the player at once; the others hold (and keep moving)
			var burst_len := float(config.burst_max + extra) / maxf(config.fire_rate, 0.1) + config.first_warning_time
			if not (SquadBoard.request_suppress(self, burst_len) if blind else SquadBoard.request_fire(self, burst_len)):
				_pause = brain.rng.randf_range(0.10, 0.21)
				return
			_tele_len = config.telegraph_time if _warned else config.first_warning_time
			_warn_shot = not _warned and not blind
			_tele_t = _tele_len
			EnemyFx.set_glint(_glint, 0.01)
		return
	if _fire_cd <= 0.0:
		# Revalidate after the movement tick. Reject a muzzle that poked through a wall
		# and delay the shot for a squad mate crossing the line.
		var target := brain.last_seen + Vector3.UP * 1.3 if blind else _player_chest().lerp(_player_head(), 0.3)
		# Suppression may hit the wall in front of the player, but never a mate or the shooter's own cover.
		var reach := target if not blind else muzzle() + (target - muzzle()).limit_length(3.0)
		var lane := PhysicsRayQueryParameters3D.create(muzzle(), reach, 1 | 8, [get_rid()])
		if not los(eye(), muzzle()) or (not blind and not los(eye(), target)) or (blind and _mate_in_lane(target)) or not get_world_3d().direct_space_state.intersect_ray(lane).is_empty():
			_stop_burst()
			_repos_t = 0.0
			_pause = 0.12
			# A teammate or low crate is blocking the muzzle. Shift the lane
			# physically before trying again, never shoot through the obstruction.
			if not in_cover() and is_on_floor():
				var step := _to_player_flat().cross(Vector3.UP).normalized()
				if get_instance_id() % 2:
					step = -step
				if not _safe_stride(step):
					step = -step
				if _safe_stride(step):
					_dodge_dir = step
					_dodge_t = 0.85 / maxf(config.run_speed, 1.0)
			return
		# Local slow motion can outlast the real-time reservation. Recheck before each shot.
		var hold := 1.0 / maxf(config.fire_rate, 0.1)
		if not (SquadBoard.request_suppress(self, hold) if blind else SquadBoard.request_fire(self, hold)):
			_stop_burst()
			return
		_fire_once()
		_shot_t = 0.0
		_warned = _warned or not blind
		_burst_left -= 1
		_fire_cd = maxf(_fire_cd, -dt) + 1.0 / maxf(config.fire_rate * injury.rate_mult(), 0.1)   # carry the rest of the window, the cadence stays exact
		if _burst_left <= 0:
			_stop_burst()
			if _rounds_left > 0:
				_rounds_left -= 1
				if _rounds_left == 0:
					_let_go(-global_basis.z)     # empty, and no hand to reload with
					_draw_t = 0.7
			brain.after_burst()
			_pause = brain.rng.randf_range(config.burst_pause_min, config.burst_pause_max) * (0.6 if suppressing else 1.0) * react.pause_mult() * _reload_scale / injury.rate_mult()

func _mate_in_lane(target: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(muzzle(), target, 8, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _stop_burst() -> void:
	_burst_left = 0
	_aim_gap = 0.0
	if _tele_t > 0.0:
		_tele_t = 0.0
	EnemyFx.set_glint(_glint, 0.0)
	SquadBoard.release_fire(self)

## Animate the crouch only at rest. The peek is a real lateral step on the same floor.
func in_cover() -> bool:
	return brain.state == EnemyBrain.State.COVER and is_instance_valid(_cover) \
			and _cover_plan.phase in [CoverPlan.Phase.HIDE, CoverPlan.Phase.FIRE]

func muzzle() -> Vector3:
	return _tip.global_position

func _fire_once() -> void:
	if hunt != null:
		return
	var from := muzzle()
	var target := brain.last_seen + Vector3.UP * 1.3 if _burst_blind else _aim_point()
	var warn := _warn_shot
	if warn:
		# first round of an engagement: a near miss past the head (crack + tracer), never damage
		_warn_shot = false
		var side := (target - from).cross(Vector3.UP).normalized()
		target = _player_head() + side * config.warning_miss * (1.0 if brain.rng.randf() < 0.5 else -1.0) + Vector3.UP * 0.25
	var base_dir := (target - from).normalized()
	if not warn:
		base_dir = _weapon_dir(base_dir, target)
	var wild := 3.5 if _blind else 1.5 if _burst_blind else 1.0
	var worst := 0.0
	var n := maxi(config.pellets, 1)
	for i in n:
		var dir := base_dir if warn and i == 0 else _spread(base_dir, config.spread_deg(brain.engaged_time) * (0.5 if n > 1 else 1.0) * wild * react.spread_mult() * injury.spread_mult())
		if n > 1:
			dir = _spread(dir, config.pellet_spread_deg)
		var to := from + dir * config.fire_range
		var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | 8, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var end := to
		var hit_player := false
		if not hit.is_empty():
			end = hit["position"]
			var col: Object = hit["collider"]
			if col is ExplosiveBarrel:
				(col as ExplosiveBarrel).apply_hit(config.damage, {"source": "enemy", "shooter": self, "dir": dir, "point": end})
			elif col is Node and ((col as Node).is_in_group(&"player") or (col as Node).is_in_group(&"net_player")):
				var d := (col as Node).get_node_or_null("Damageable") as Damageable
				if d != null:
					hit_player = true
					var fall := clampf(1.25 - from.distance_to(end) / maxf(config.fire_range, 1.0), 0.35, 1.0) if n > 1 else 1.0
					d.take_damage(config.damage * fall * (config.suppress_damage if _burst_blind else 1.0), {"source": "enemy", "shooter": self, "point": end, "dir": dir, "enemy": config.display_name})
		if not hit_player and _player_ok():
			worst = maxf(worst, maxf(EnemyBrain.suppression(from, end, _player_head()), EnemyBrain.suppression(from, end, _player_chest())))
		if i < 3:
			EnemyFx.tracer(get_parent(), from, end)
		shots_fired += 1 if i == 0 else 0
		if i == 0:
			shot.emit(self, from, end)
	anim.fire()
	look.react(&"torso", Vector3(0, 0, 1), 0.25 if n == 1 else 0.7)
	EnemyFx.muzzle_flash(get_parent(), from)
	var sound := StringName(String(config.weapon) + "_shot")
	Sfx.play_at(self, from, sound, &"enemy_shot", 0.08, -7.0)
	if worst > 0.02:
		var events := get_node_or_null("/root/Events")
		if events:
			events.player_suppressed.emit(worst)

## Shot direction from the aimed weapon: the barrel axis while the aim layer has it on the target, otherwise the ideal line
## (never a fixed body-forward). `ideal` is the unit vector from the muzzle to the target.
func _weapon_dir(ideal: Vector3, target: Vector3) -> Vector3:
	if _gear == null or not _gear.visible:
		return ideal
	var barrel := (-_gear.global_basis.z).normalized()
	var gun_ideal := (target - _gear.global_position).normalized()
	if barrel.length_squared() < 0.5 or gun_ideal.length_squared() < 0.5:
		return ideal
	if rad_to_deg(barrel.angle_to(gun_ideal)) > 10.0:
		return ideal       # the gun is not on target (mid turn, odd clip pose): the shot is not allowed to leave sideways
	# The eye-to-muzzle clearance check has already ruled out shooting through cover.
	var axis := gun_ideal.cross(barrel)
	if axis.length_squared() < 1e-10:
		return ideal
	return ideal.rotated(axis.normalized(), gun_ideal.angle_to(barrel))

## Random direction inside a cone of half-angle `deg` around `dir`.
func _spread(dir: Vector3, deg: float) -> Vector3:
	var a := brain.rng.randf() * TAU
	var r := sqrt(brain.rng.randf()) * deg_to_rad(deg)
	var b := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	return (b * Vector3(sin(r) * cos(a), sin(r) * sin(a), -cos(r))).normalized()

# ---- animation

func _look_target() -> Variant:
	if not ai_enabled:
		return null
	if brain.is_hostile() and _player_ok():
		return _player_head() if sees_player else brain.last_known + Vector3.UP * 1.5
	if _look_t > 0.0:
		return _look_pt
	return null

## 0 near the camera, 1 mid distance, 2 far: skeleton update rate and IK drop with distance (config.anim_lod_*).
func anim_lod() -> int:
	if not _player_ok():
		return 0
	var d := global_position.distance_to(_player.global_position)
	return 0 if d < config.anim_lod_near else (1 if d < config.anim_lod_far else 2)

func _choose_pose(dt: float) -> void:
	_shot_t += dt
	if _draw_t >= 0.0:
		_draw_t -= dt
		if _draw_t < 0.0:
			_draw_sidearm()
	# Use actual horizontal travel so blocked actors do not run in place or take phantom steps.
	var travel: Vector3 = get_position_delta() if puppet == null else puppet.travel
	travel.y = 0.0
	var want := &"combat"
	if in_cover() and not _peeking:
		want = &"cover"
	if react.stagger_kind == EnemyReact.Stagger.KNEE and not react.shot:
		want = &"kneel"
	if want != _anim_state:
		anim.to_state(want)
		_anim_state = want
	_look_t = maxf(0.0, _look_t - dt)
	_footsteps(dt, travel.length())

## Skeleton update. Runs in the tick, but never twice for one rendered frame: nobody would see the first pose.
func _tick_pose(dt: float) -> void:
	_pose_step = 0.0
	_write_pose(dt)
	if after.live and _pose_step > 0.0:
		after.apply(_pose_step, -global_basis.z)
	if gun_carry.live and _pose_step > 0.0:
		gun_carry.step(self, _pose_step)

func _write_pose(dt: float) -> void:
	_lod_acc += dt
	_anim_left -= 1
	var frame := Engine.get_process_frames()
	if frame == _pose_frame or (_anim_left > 0 and not (_anim_hidden and not _off_screen())):
		return
	_pose_frame = frame
	var lod := anim_lod()
	_anim_left = _anim_period(lod)
	var step := _lod_acc
	_pose_step = step
	_lod_acc = 0.0
	var local := global_basis.inverse() * _lod_motion / maxf(step, 0.0001)
	_lod_motion = Vector3.ZERO
	# Keep the shoulders free while sprinting or recovering. Raise the rifle and apply
	# spine correction on one blend curve once the actor can shoulder the weapon.
	if injury.crawling() and hunt == null:
		anim.set_locomotion(Vector3.ZERO, false, step, 0.0)
		anim.advance(step)
		look.step(step)
		crawl_dist += local.slide(Vector3.UP).length() * step
		_lie_on_slope(step)
		_pose_crawl()
		_pose_hit(step, lod)
		if _one_hand_gun():
			_aim_alone(step, _hv.length() < 0.3)
		else:
			_aim_w = 0.0
		return
	var aimed := ai_enabled and not _dropped and config.melee_range <= 0.0 and brain.is_hostile() and _player_ok() \
			and _flinch_t <= 0.0 and not react.staggered() and hit_react.shaken < 0.4 and _throw_t <= 0.0 and _dodge_t <= 0.0 \
			and not (in_cover() and not _peeking and not _blind) and local.slide(Vector3.UP).length() < config.strafe_speed * 1.25
	_aim_w = anim.set_locomotion(local, aimed, step, _turn_rate)
	if hunt != null:
		anim.detail = lod
		anim.sync(self)
	anim.advance(step)
	# look-at layer: the head goes for the target (or the walking direction) long before the body has turned
	var yaw_err := 0.0
	var pitch_err := 0.0
	var tgt: Variant = _look_target()
	if tgt != null:
		var to: Vector3 = tgt - eye()
		yaw_err = angle_difference(global_rotation.y, atan2(-to.x, -to.z))
		pitch_err = atan2(to.y, Vector2(to.x, to.z).length())
	elif _face.length() > 0.1:
		yaw_err = angle_difference(global_rotation.y, atan2(-_face.x, -_face.z))
	look.track(step, yaw_err, pitch_err, lod < 2)
	look.step(step)
	if hunt != null and injury.crawling():
		_lie_on_slope(step)
		if injury.arms_lost() == 2 and lod < 2 and (anim as InfectedAnim)._full == InfectedAnim.Full.NONE:
			LowCrawl.press(skeleton, 1.2)      # nothing left to push the chest up with
		_pose_hit(step, lod)
		return             # the crawl is keyed to the floor
	_pose_stump(step, local, lod)
	if lod < 2 and look.is_active():
		look.apply()
	_pose_hit(step, lod)
	var stalking := hunt != null and lod < 2 and not react.staggered() and (_flinch_t <= 0.0 or _melee_t > 0.0)
	if _one_hand_gun():
		_aim_alone(step, true)
	elif hunt == null and not _dropped:
		_aim_layer(lod)
		_fit_grip(lod)
	if hit_react.active() and lod < 2 and not injury.crawling():
		if look.holding and config.melee_range <= 0.0:      # a hand that stays on the wound is there already when the reaction lets go of it
			look.guard_wound(_aim_w)
		hit_react.apply_arms(skeleton, hit_react.armed)
	elif lod == 0 and config.melee_range <= 0.0 and _burst_left <= 0 and _tele_t <= 0.0 \
			and _throw_t <= 0.0:
		look.guard_wound(_aim_w)
	if lod < 2 and hunt == null:
		head_lean_deg = look.level_head(config.head_max_lean_deg + rad_to_deg(hit_react.upset() * 1.4))   # after every layer: the head always sits up on the neck
		hit_react.apply_head(skeleton)
	if lod == 0 and config.foot_ik and injury.stump() == 0:
		var moving := local.length_squared() > 0.4 * 0.4
		var turning := absf(_turn_rate) > 0.5 and not moving
		var bracing := _flinch_t > 0.0 and not moving and not react.staggered()
		var limp := look.limp()
		if stalking:
			limp = 0.0      # the limp is keyed
		foot.apply(step, global_position.y, turning, moving, is_on_floor(), bracing, limp)

func _pose_hit(dt: float, lod: int) -> void:
	hit_react.step(dt)
	if hit_react.active() and lod < 2:
		hit_react.apply(skeleton)
		if hunt != null or injury.crawling():
			hit_react.apply_head(skeleton)

var _anim_hidden := false    ## long wait because nobody looks: ends in the tick the figure comes back into view

## Physics ticks between two skeleton updates. Full rate only where the eye can tell the difference. A figure in view is
## never paused: at least 20 poses per second at any distance (owner rule, docs/PERFORMANCE.md H4).
func _anim_period(lod: int) -> int:
	var period: int = [1, 4, 6][lod]
	_anim_hidden = false
	if not _player_ok():
		return period
	var d := global_position.distance_to(_player.global_position)
	if lod == 0 and d > 10.0:
		period = (2 if d < 18.0 else 3) + int(_crowded())
	if d > 5.0 and _off_screen():
		# Its shadow can still reach into the picture, so it keeps moving.
		_anim_hidden = true
		period = maxi(period, 6 if d < 20.0 else 12)
	return period

## A lying body is as long as a stair is steep: without this its head sinks into the steps.
func _lie_on_slope(dt: float) -> void:
	var up := global_basis.inverse() * get_floor_normal() if is_on_floor() else Vector3.UP
	_ground = _ground.lerp(up, 1.0 - exp(-9.0 * dt)).normalized()
	_model.quaternion = Quaternion(Vector3.UP, _ground) * _model_turn

## Wounded man on the ground, keyed for a missing right leg and a pistol in the right hand. Zombies crawl through InfectedAnim.
func _pose_crawl() -> void:
	InfectedMoves.lay(skeleton, &"man_crawl", crawl_dist, injury.gone.has(&"leg_l"))
	if _aim_w > 0.0 and _one_hand_gun():
		_lay_gun(&"man_prone_aim", &"man_prone_fire", 0, InfectedMoves.COUNT)
	var fist := &"" if _aim_w < 0.05 or not _one_hand_gun() else &"Left" if _sidearm < 0.0 else &"Right"
	LowCrawl.press(skeleton, 1.2 if injury.arms_lost() == 2 else lerpf(CRAWL_LOW, CRAWL_LOW_AIM, _aim_w), fist, injury.gone)

## Wounded man with one gun hand: the keyed aim, and its recoil after a shot.
func _lay_gun(aim: StringName, shot_: StringName, from: int, to: int) -> void:
	var kick := _shot_t < InfectedMoves.shared().length_of(shot_)
	InfectedMoves.lay(skeleton, shot_ if kick else aim, _shot_t, _sidearm < 0.0, _aim_w, from, to)

## The gun in one outstretched fist, on his feet or on the ground.
func _aim_alone(dt: float, steady: bool) -> void:
	var on := steady and brain.is_hostile() and _player_ok() and _flinch_t <= 0.0 and not react.staggered()
	_aim_w = move_toward(_aim_w, 1.0 if on else 0.0, dt * 3.5)
	if not injury.crawling() and _aim_w > 0.0:
		_lay_gun(&"man_one_aim", &"man_one_fire", 1, 14)     # trunk and arms, the legs keep walking
	var target := brain.last_known + Vector3.UP * 1.25
	if sees_player:
		target = _aim_point()
	_aim_dir = look.point_gun(_sidearm < 0.0, target, _aim_w)
	aim_error_deg = 0.0 if _aim_w > 0.9 else 60.0

func _footsteps(dt: float, distance: float) -> void:
	var speed := distance / maxf(dt, 0.0001)
	if speed < 0.5 or not is_on_floor():
		return
	_step_dist += distance
	var stride := 1.7 if speed < 3.0 else 2.4
	if _step_dist >= stride:
		_step_dist = 0.0
		Sfx.play_at(self, global_position + Vector3.UP * 0.12, config.step_sound, &"", 0.07, -5.0)

func effective_gravity() -> float:
	return Launch.gravity() * config.ragdoll_gravity

# ---------------------------------------------------------------- reactions (poise, suppression, evasion, weapon drop)

func _apply_stagger(kind: int, dir: Vector3) -> void:
	if kind == EnemyReact.Stagger.NONE or mode != Mode.ALIVE:
		return
	if _shot_frame == Engine.get_physics_frames():
		_reel()
		return
	react.shot = false
	_stop_burst()
	_cancel_knife()
	_melee_t = 0.0
	_throw_t = 0.0      # a staggered grenadier fumbles the throw
	_mark.visible = false
	var flat := Vector3(dir.x, 0.0, dir.z)
	_stumble_dir = flat.normalized() if flat.length() > 0.1 else global_basis.z
	var local := global_basis.inverse() * _stumble_dir
	if kind == EnemyReact.Stagger.STUMBLE:
		_hv = _stumble_dir * config.stumble_speed
		look.react(&"torso", local, 1.9)
		look.react(&"hips", local, 1.2)
	else:
		look.react(&"legs", local, 1.9)
	_stun = maxf(_stun, react.stagger_t)
	_say(&"hurt")
	var bone := String(_wound_info.get("hit_bone", "Spine2")).trim_prefix(EnemyRig.P)
	var force := 0.45
	if kind == EnemyReact.Stagger.KNEE and EnemyLook.region_of(bone) != &"legs":
		bone = "RightUpLeg"
	_stumble.call_deferred(flat if flat.length() > 0.1 else global_basis.z, force, bone)

## Is the player's view ray on this enemy's chest right now?
func player_aiming_at_me() -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return false
	return EnemyReact.aimed_at(cam.global_position, -cam.global_basis.z, global_position + Vector3(0, 1.25, 0))

## A player shot just went off: if it cracked past this enemy (not a hit), it is suppressed.
func _check_near_miss() -> void:
	if not is_inside_tree() or not ai_enabled or mode != Mode.ALIVE or _dead:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var origin := cam.global_position
	var chest := global_position + Vector3(0, 1.3, 0)
	var md := EnemyReact.miss_distance(origin, -cam.global_basis.z, origin.distance_to(chest) + 2.0, chest)
	if md >= 1.6 or md < 0.22 or not los(origin, chest):
		return
	_near_miss.call_deferred(md, origin)

func _near_miss(md: float, origin: Vector3) -> void:
	if not is_inside_tree() or mode != Mode.ALIVE or _dead or Engine.get_physics_frames() - _last_hurt_frame <= 1:
		return   # the round hit after all (damage arrives in the same frame)
	var first := react.suppression < 0.05
	react.on_near_miss(md)
	var estimate := EnemyBrain.heard_origin(origin - Vector3.UP * 1.5)
	if not sees_player:
		if config.melee_range > 0.0:
			brain.hear(estimate, false)
		else:
			brain.clue(estimate, 1.0)
	if first:
		look.surprise(signf(angle_difference(global_rotation.y, atan2(global_position.x - estimate.x, global_position.z - estimate.z))))
	if brain.on_pressure(react, estimate):
		_stop_burst()
		_say(&"pinned")

## Marksman laser: faint while it has the player in view, bright and thick during the telegraph.
func _update_laser() -> void:
	if _laser == null:
		return
	if _dropped:
		_laser.visible = false
		return
	var k := 0.0
	if _tele_t > 0.0:
		k = 0.35 + 0.65 * (1.0 - _tele_t / maxf(_tele_len, 0.01))
	elif brain.is_hostile() and sees_player and not (in_cover() and not _peeking):
		k = 0.16
	if k <= 0.0 or not _player_ok():
		EnemyFx.set_laser(_laser, Vector3.ZERO, Vector3.ZERO, 0.0)
		return
	var from := muzzle()
	var aim := _aim_point()
	var to := from + (aim - from) * 1.5
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	EnemyFx.set_laser(_laser, from, hit["position"] if not hit.is_empty() else to, k)

## The weapon (or knife) falls out of the dead hands as a physics prop; it fades and is freed with the corpse.
func _drop_weapon(info: Dictionary) -> void:
	if hunt != null or _gear == null or _dropped or not is_instance_valid(_gear) or get_parent() == null or not is_inside_tree():
		return
	var pieces: Array = []
	if config.melee_range > 0.0:
		for c in _gear.get_children():
			if c is MeshInstance3D:
				pieces.append(c)
	else:
		_update_gear()
		pieces.append(_gear)
	if pieces.is_empty():
		return
	var rb := preload("res://game/combat/weapon_drop.gd").new()
	rb.name = "DroppedWeapon"
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = 0.4 if config.melee_range > 0.0 else 3.0
	rb.continuous_cd = true
	get_parent().add_child(rb)
	rb.global_transform = Transform3D((pieces[0] as Node3D).global_basis.orthonormalized(), (pieces[0] as Node3D).global_position)
	var box := AABB()
	var first := true
	for p in pieces:
		var meshes: Array = p.find_children("*", "MeshInstance3D")
		if p is MeshInstance3D:
			meshes.append(p)
		for mi in meshes:
			var b: AABB = (rb.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
		(p as Node3D).reparent(rb, true)
		(p as Node3D).visible = true
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size.max(Vector3.ONE * 0.04)
	cs.shape = shape
	cs.position = box.get_center()
	rb.add_child(cs)
	if config.melee_range <= 0.0 and _sidearm == 0.0:      # the spare pistol is no loot
		rb.offer(config.weapon, box.get_center(), attachment_ids, equipment_seed)
	var dir: Vector3 = info.get("dir", -global_basis.z)
	var flat := Vector3(dir.x, 0.0, dir.z)
	rb.linear_velocity = velocity + flat.normalized() * minf(Push.of_hit(info) / 62.0, 3.0) if flat.length() > 0.1 else velocity
	rb.angular_velocity = Vector3(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
	rb.gravity_scale = 1.8      # out of the hand and down. Only a shotgun or a blast sends it along
	_drop = rb
	_dropped = true
	EnemyFx.set_glint(_glint, 0.0)

func has_dropped_weapon() -> bool:
	return _dropped and is_instance_valid(_drop)

## Weapon aim layer (owner playtest M4b: "they do not look at you and shoot sideways"): while hostile the upper body
## turns so the gun really points at the player (or where it was last seen); fades out while staggered, in cover,
## throwing or reloading-free states. Skipped for knives and at far LOD.
func _aim_layer(lod: int) -> void:
	if _aim_w <= 0.0 or lod >= 2 or not _player_ok():
		return
	var target := _aim_point() if sees_player else brain.last_known + Vector3.UP * 1.25
	# Pain pulls the gun off the target. He only forces it back up while he really fires.
	var steady := _aim_w * (1.0 - hit_react.upset() * (0.35 if _burst_left > 0 else 0.85))
	aim_error_deg = look.aim_correct(_right_hand, _left_hand, target, steady)
