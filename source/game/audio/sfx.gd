class_name Sfx
extends RefCounted
## One-shot 2D SFX on the "SFX" bus from a small player pool. Names are file stems in assets/audio/ without the
## variation number: Sfx.play(&"revolver_shot") picks revolver_shot_1..4 at random (never the same twice in a row).
## Base volumes come from assets/audio/README.md. Pitch is randomised +-pitch_var.

const DIR := "res://assets/audio/"
const POOL_SIZE := 32                 ## shots stack sub + mech + tail + shell layers
const VARIANTS := {
	&"revolver_shot": 4, &"revolver_reload_insert": 3, &"hit_body": 3, &"footstep_concrete": 4,
}
const BASE_DB := {
	&"revolver_shot": 0.0, &"revolver_dry_fire": -6.0, &"revolver_cock": -6.0, &"revolver_reload_open": -8.0,
	&"revolver_reload_insert": -8.0, &"revolver_reload_close": -8.0, &"hit_body": -6.0, &"hit_head": -6.0,
	&"footstep_concrete": -12.0, &"jump": -10.0, &"land": -8.0, &"ui_click": -10.0, &"ui_hover": -16.0,
	&"slide_loop": -8.0, &"wall_scrape_loop": -10.0, &"wallrun_step": -9.0, &"mantle": -6.0, &"double_jump": -8.0, &"walljump": -7.0,
	&"grapple_fire": -6.0, &"grapple_attach": -5.0, &"grapple_reel_loop": -9.0, &"grapple_release": -8.0,
	&"impact_concrete": -8.0, &"impact_metal": -9.0, &"impact_wood": -8.0, &"impact_glass": -9.0, &"impact_ricochet": -10.0,
	&"shot_sub": -7.0, &"gun_mech": -14.0, &"gun_tail_indoor": -9.0, &"gun_tail_outdoor": -10.0, &"footstep_metal": -11.0,
	&"shell_brass": -2.0, &"shell_shotgun": -2.0, &"enemy_whiz": -4.0, &"panel_rattle": 0.0, &"door_open": -2.0,
	&"heal": -4.0, &"heartbeat": -3.0, &"enemy_fly_whoosh": -3.0, &"pump_rack": -2.0,
}
## Per-file loudness trim (dB) for slices that came out uneven: "<base>_<index>" -> offset.
const FILE_TRIM := {&"revolver_reload_insert_1": 4.0, &"revolver_reload_insert_2": 10.0, &"revolver_reload_insert_3": 4.0}

## Existing effects, playback rate and gain trim (dB). Keep each logical ID for
## variant history, cooldowns and 3D positioning even when two guns share a file.
const PROFILES := {
	&"carbine_shot": [&"ar_shot", 1.16, -1.5],
	&"carbine_dry": [&"smg_dry", 1.12, -1.0],
	&"carbine_equip": [&"smg_equip", 1.08, -1.0],
	&"carbine_mag_out": [&"smg_mag_out", 1.12, -1.0],
	&"carbine_mag_in": [&"ar_mag_in", 1.15, -1.0],
	&"carbine_charge": [&"smg_charge", 1.09, -1.0],
	&"carbine_tail_indoor": [&"smg_tail_indoor", 1.08, -2.0],
	&"dmr_shot": [&"sniper_shot", 1.19, -1.0],
	&"dmr_dry": [&"sniper_dry", 1.09, -1.0],
	&"dmr_equip": [&"sniper_equip", 1.11, -1.0],
	&"dmr_mag_out": [&"ar_mag_out", 0.96, -1.0],
	&"dmr_mag_in": [&"ar_mag_in", 0.94, -0.5],
	&"dmr_charge": [&"sniper_bolt_close", 1.13, -1.0],
	&"dmr_tail_indoor": [&"sniper_tail_indoor", 1.16, -1.0],
	&"lmg_shot": [&"ar_shot", 0.82, -2.0],
	&"lmg_dry": [&"pump_dry", 0.84, -1.0],
	&"lmg_equip": [&"pump_equip", 0.87, -1.0],
	&"lmg_mag_out": [&"ar_mag_out", 0.77, -1.0],
	&"lmg_mag_in": [&"ar_mag_in", 0.76, 0.0],
	&"lmg_charge": [&"pump_rack", 0.86, -2.5],
	&"lmg_tail_indoor": [&"ar_tail_indoor", 0.85, -3.0],
}

static func _source(base: StringName) -> StringName:
	return PROFILES[base][0] if PROFILES.has(base) else base

static func _rate(base: StringName) -> float:
	return PROFILES[base][1] if PROFILES.has(base) else 1.0

static func _gain(base: StringName) -> float:
	return PROFILES[base][2] if PROFILES.has(base) else float(BASE_DB.get(base, 0.0))

static var shutting_down := false
static var plays := 0                ## total play() calls that found a stream (tests/diagnostics)
static var last_name := &""
static var _cache := {}
static var _last := {}
static var _pool: Node
static var _next := 0
static var _spatial: Node3D
static var _cursor := 0
const SHOT_ATTACK_MS := 180
static var _protected_until := PackedInt64Array()

static var _counts := {}

## Player weapon aliases: WeaponHolder plays the revolver names for every weapon; AudioDirector sets weapon_id from
## Events.weapon_changed and play() swaps in the weapon's own file when it exists ("" = silent for that weapon).
static var weapon_id := &"revolver"
const WEAPON_ALIAS := {
	&"pump": {&"revolver_shot": &"pump_shot", &"revolver_dry_fire": &"pump_dry", &"revolver_reload_open": &"pump_shell_insert",
		&"revolver_reload_insert": &"pump_shell_insert", &"revolver_reload_close": &"pump_rack"},
	&"smg": {&"revolver_shot": &"smg_shot", &"revolver_dry_fire": &"smg_dry", &"revolver_reload_open": &"smg_mag_out",
		&"revolver_reload_insert": &"", &"revolver_reload_close": &"smg_mag_in"},
	&"ar": {&"revolver_shot": &"ar_shot", &"revolver_dry_fire": &"ar_dry", &"revolver_reload_open": &"ar_mag_out",
		&"revolver_reload_insert": &"", &"revolver_reload_close": &"ar_mag_in"},
	&"sniper": {&"revolver_shot": &"sniper_shot", &"revolver_dry_fire": &"sniper_dry", &"revolver_reload_open": &"sniper_bolt_open",
		&"revolver_reload_insert": &"sniper_round_insert", &"revolver_reload_close": &"sniper_bolt_close"},
}
const MIN_GAP_MS := 25                ## same sound again within this gap is dropped (pellet stacks, multi-hits)
static var _last_ms := {}
static var dropped := 0               ## tests

## Weapon-specific name for a revolver_* name (identity for the revolver or when the weapon has no such file).
static func weapon_alias(base: StringName) -> StringName:
	var table: Dictionary = WEAPON_ALIAS.get(weapon_id, {})
	if not table.has(base):
		return base
	var alt: StringName = table[base]
	if alt == &"" or exists(alt):
		return alt
	return base

static func _too_soon(base: StringName) -> bool:
	var now := Time.get_ticks_msec()
	var gap := MIN_GAP_MS
	match base:
		&"ar_tail_indoor", &"smg_tail_indoor", &"gun_tail_outdoor", &"carbine_tail_indoor", &"dmr_tail_indoor", &"lmg_tail_indoor":
			gap = 200  # Limit long room tails, never the dry shots.
		&"footstep_concrete", &"footstep_metal", &"wallrun_step":
			base = &"footstep"
			gap = 80
			if now - maxi(_last_ms.get(&"land", -100000), _last_ms.get(&"land_heavy", -100000)) < gap:
				dropped += 1
				return true
		&"@call_left", &"@call_right", &"@call_front", &"@call_back":
			gap = 480
		&"@step_left", &"@step_right", &"@step_front", &"@step_back":
			gap = 60
	if now - int(_last_ms.get(base, -100000)) < gap:
		dropped += 1
		return true
	_last_ms[base] = now
	return false

## Variant count of a sound: known ones from VARIANTS, others probed on disk (base.ogg = 0, base_1..base_N = N, absent = -1).
static func variant_count(base: StringName) -> int:
	base = _source(base)
	if VARIANTS.has(base):
		return VARIANTS[base]
	if not _counts.has(base):
		var n := -1
		if ResourceLoader.exists(DIR + String(base) + ".ogg"):
			n = 0
		else:
			n = 0
			while n < 8 and ResourceLoader.exists("%s%s_%d.ogg" % [DIR, base, n + 1]):
				n += 1
			if n == 0:
				n = -1
		_counts[base] = n
	return _counts[base]

## True when the sound exists (lets callers fall back to another one).
static func exists(base: StringName) -> bool:
	return variant_count(base) >= 0

static func stream_path(base: StringName, index: int) -> String:
	base = _source(base)
	var n := variant_count(base)
	return DIR + (String(base) if n <= 0 else "%s_%d" % [base, index]) + ".ogg"

static func load_stream(base: StringName, index := 1) -> AudioStream:
	return _load(stream_path(base, index)) if exists(base) else null

## Play `base` if it exists, else `fallback` (with its own base volume).
static func play_or(base: StringName, fallback: StringName, pitch_var := 0.05, db_offset := 0.0) -> void:
	play(base if exists(base) else fallback, pitch_var, db_offset)

static func pick_index(base: StringName, rng_value: int) -> int:
	var n := variant_count(base)
	if n <= 1:
		return 1
	var i := rng_value % n + 1
	if i == _last.get(base, 0):
		i = i % n + 1
	_last[base] = i
	return i

static func _load(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]

static func _ensure_pool() -> bool:
	if is_instance_valid(_pool) and _pool.is_inside_tree():
		return true
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	if not is_instance_valid(_pool):
		_pool = Node.new()
		_pool.name = "SfxPool"
		_pool.process_mode = Node.PROCESS_MODE_ALWAYS
		for i in POOL_SIZE:
			var p := AudioStreamPlayer.new()
			p.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
			_pool.add_child(p)
		tree.root.add_child.call_deferred(_pool)
	return false   # first call only schedules the pool (one sound lost at most)

static func play(base: StringName, pitch_var := 0.05, db_offset := 0.0) -> void:
	if shutting_down or not _ensure_pool():
		return
	base = weapon_alias(base)
	if base == &"" or not exists(base) or _too_soon(base):
		return
	var idx := pick_index(base, randi())
	var stream := _load(stream_path(base, idx))
	if stream == null:
		return
	var p := _pool.get_child(_next) as AudioStreamPlayer
	_next = (_next + 1) % POOL_SIZE
	p.stream = stream
	p.bus = _bus(base)
	p.volume_db = _gain(base) + db_offset + _detail_trim(_source(base)) + float(FILE_TRIM.get(StringName("%s_%d" % [base, idx]), 0.0))
	p.pitch_scale = _rate(base) * (1.0 + randf_range(-pitch_var, pitch_var))
	p.play()
	plays += 1
	last_name = base

static var tuning: FxTuning
static var far_layers := 0           ## far-layer gunshot tails scheduled (tests)
static var occluded_plays := 0
const GUN_SHOTS: Array[StringName] = [&"enemy_shot", &"revolver_shot", &"explosion", &"pump_shot", &"smg_shot", &"ar_shot", &"sniper_shot",
	&"carbine_shot", &"dmr_shot", &"lmg_shot"]

static func _bus(base: StringName) -> StringName:
	var b := AudioBuses.bus_for(base)
	return b if AudioServer.get_bus_index(b) >= 0 else (&"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master")

static func _tuning() -> FxTuning:
	if tuning == null:
		tuning = load("res://game/fx/data/fx_tuning.tres") as FxTuning
	return tuning

const STEPS := [&"enemy_step", &"enemy_step_heavy"]
const CALLS := [&"enemy_callout", &"enemy_spotted"]
const DETAILS := [&"shell_brass", &"shell_shotgun", &"gun_mech", &"gun_tail_outdoor", &"gun_tail_indoor",
	&"ar_tail_indoor", &"smg_tail_indoor", &"sniper_tail_indoor", &"pump_tail_indoor"]
static var _last_threat_ms := -1000

## Briefly soften new mechanical layers and tails without touching the dry weapon attack.
static func _detail_trim(base: StringName) -> float:
	if base not in DETAILS:
		return 0.0
	return -5.0 * clampf((320.0 - (Time.get_ticks_msec() - _last_threat_ms)) / 200.0, 0.0, 1.0)

static func _cue_group(base: StringName) -> String:
	if base in STEPS:
		return "step"
	if base in CALLS:
		return "call"
	if base in GUN_SHOTS and base != &"explosion":
		return "shot"
	return ""

static func _sector(local: Vector3) -> String:
	if absf(local.x) > absf(local.z):
		return "left" if local.x < 0.0 else "right"
	return "front" if local.z <= 0.0 else "back"

static func _range_m(base: StringName) -> float:
	if base in STEPS:
		return 32.0
	if base in CALLS:
		return 48.0
	return 90.0

## End just before the sound so an impact surface cannot block its own sound.
static func _walls(source: Node3D, origin: Vector3, at: Vector3) -> int:
	if origin.distance_squared_to(at) <= 0.01:
		return 0
	var space := source.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(origin, at.move_toward(origin, 0.06), 1)
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return 0
	ray.exclude = [hit["rid"]]
	return 1 if space.intersect_ray(ray).is_empty() else 2

## Fixed one-shot sources. Obstruction sampled once per sound (never per frame): each wall lowers volume and the
## 3D low-pass cutoff. Gunshots beyond far_layer_distance add a delayed, dull tail (speed of sound) so distance reads.
static func play_at(source: Node3D, at: Vector3, base: StringName, fallback := &"", pitch_var := 0.05, db_offset := 0.0) -> bool:
	if shutting_down or not source.is_inside_tree():
		return false
	if not exists(base):
		base = fallback
	var listener: Node3D = source.get_viewport().get_audio_listener_3d()
	if listener == null:
		listener = source.get_viewport().get_camera_3d()
	var local := listener.to_local(at) if listener else Vector3.ZERO
	var dist := local.length()
	if dist >= _range_m(base):
		return false
	var group := _cue_group(base)
	var key := StringName("@" + group + "_" + _sector(local)) if group != "" else StringName("@" + String(base))
	if not exists(base) or _too_soon(key):
		return false
	var index := pick_index(base, randi())
	var stream := load_stream(base, index)
	if stream == null:
		return false
	var room := source.get_tree().current_scene
	if not room:
		return false
	var t := _tuning()
	var walls := _walls(source, listener.global_position, at) if listener else 0
	if walls > 0:
		occluded_plays += 1
	var db := _gain(base) + db_offset + t.occlusion_db * walls
	var cutoff := 9000.0 if walls == 0 else t.occlusion_cutoff_hz / float(walls)
	var filter_db := -26.0 if walls > 0 else -5.0
	if group != "":
		# Stereo panning alone cannot separate directly ahead from directly behind.
		var rear := clampf(local.normalized().z, 0.0, 1.0)
		db -= 2.5 * rear
		cutoff = minf(cutoff, lerpf(9000.0, 3000.0, rear))
		filter_db -= 18.0 * rear
		if dist < 18.0 and walls == 0:
			_last_threat_ms = Time.get_ticks_msec()
	if not _voice(room, at, stream, base, db, cutoff, filter_db, pitch_var, group == "shot"):
		return false
	if listener and base in GUN_SHOTS:
		if dist > t.far_layer_distance:
			far_layers += 1
			var delay := minf(dist / t.speed_of_sound, 1.5)
			var tail_db := db + t.far_layer_db
			source.get_tree().create_timer(delay).timeout.connect(func() -> void:
				if not shutting_down and is_instance_valid(room) and room.is_inside_tree():
					_voice(room, at, stream, base, tail_db, t.far_layer_cutoff_hz, -18.0, pitch_var * 2.0, false, 0.92))
	return true

## Keep the direct attack audible through debris and delayed tails. Only a new
## shot can replace the oldest attack when every slot is protected.
static func _claim_slot(now: int, shot: bool) -> int:
	var slot := _cursor
	var oldest := slot
	for i in POOL_SIZE:
		if _protected_until[slot] <= now:
			break
		if _protected_until[slot] < _protected_until[oldest]:
			oldest = slot
		slot = (slot + 1) % POOL_SIZE
	if _protected_until[slot] > now:
		if not shot:
			return -1
		slot = oldest
	_protected_until[slot] = now + SHOT_ATTACK_MS if shot else 0
	_cursor = (slot + 1) % POOL_SIZE
	return slot

static func _voice(room: Node, at: Vector3, stream: AudioStream, base: StringName, db: float, cutoff: float, filter_db: float, pitch_var: float, shot: bool, pitch_mul := 1.0) -> bool:
	if not is_instance_valid(_spatial) or _spatial.get_parent() != room:
		_spatial = Node3D.new()
		_spatial.name = "WorldSfx"
		room.add_child(_spatial)
		_cursor = 0
		_protected_until.resize(POOL_SIZE)
		_protected_until.fill(0)
	var slot := _claim_slot(Time.get_ticks_msec(), shot)
	if slot < 0:
		dropped += 1
		return false
	if slot == _spatial.get_child_count():
		var voice := AudioStreamPlayer3D.new()
		_spatial.add_child(voice)
	var p := _spatial.get_child(slot) as AudioStreamPlayer3D
	p.stop()
	p.bus = _bus(base)
	# Cap close-range gain so proximity cannot undo wall and rear attenuation.
	var directional := _cue_group(base) != ""
	p.unit_size = 5.5 if directional else 8.0
	p.max_distance = _range_m(base)
	p.max_db = minf(0.0, db) if directional else 0.0
	p.panning_strength = 1.35 if directional else 1.0
	p.global_position = at
	p.stream = stream
	p.volume_db = db
	p.attenuation_filter_cutoff_hz = cutoff
	p.attenuation_filter_db = filter_db
	p.pitch_scale = _rate(base) * (1.0 + randf_range(-pitch_var, pitch_var)) * pitch_mul
	p.play()
	plays += 1
	last_name = base
	return true
