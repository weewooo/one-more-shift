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
	&"kill_confirm": -6.0, &"footstep_concrete": -12.0, &"jump": -10.0, &"land": -8.0, &"ui_click": -10.0, &"ui_hover": -16.0,
	&"slide_loop": -8.0, &"wall_scrape_loop": -10.0, &"wallrun_step": -9.0, &"mantle": -6.0, &"double_jump": -8.0, &"walljump": -7.0,
	&"grapple_fire": -6.0, &"grapple_attach": -5.0, &"grapple_reel_loop": -9.0, &"grapple_release": -8.0,
	&"impact_concrete": -8.0, &"impact_metal": -9.0, &"impact_wood": -8.0, &"impact_glass": -9.0, &"impact_ricochet": -10.0,
	&"shot_sub": -7.0, &"gun_mech": -14.0, &"gun_tail_indoor": -9.0, &"gun_tail_outdoor": -10.0, &"footstep_metal": -11.0,
	&"shell_brass": -2.0, &"shell_shotgun": -2.0, &"enemy_whiz": -4.0, &"panel_rattle": 0.0, &"door_open": -2.0,
	&"heal": -4.0, &"heartbeat": -3.0, &"enemy_fly_whoosh": -3.0, &"pump_rack": -2.0,
}
## Per-file loudness trim (dB) for slices that came out uneven: "<base>_<index>" -> offset.
const FILE_TRIM := {&"revolver_reload_insert_1": 4.0, &"revolver_reload_insert_2": 10.0, &"revolver_reload_insert_3": 4.0}

static var shutting_down := false
static var plays := 0                ## total play() calls that found a stream (tests/diagnostics)
static var last_name := &""
static var _cache := {}
static var _last := {}
static var _pool: Node
static var _next := 0
static var _spatial: Node3D
static var _cursor := 0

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
		&"ar_tail_indoor", &"smg_tail_indoor", &"gun_tail_outdoor":
			gap = 200  # Limit long room tails, never the dry shots.
		&"footstep_concrete", &"footstep_metal", &"wallrun_step":
			base = &"footstep"
			gap = 80
			if now - maxi(_last_ms.get(&"land", -100000), _last_ms.get(&"land_heavy", -100000)) < gap:
				dropped += 1
				return true
		&"@step_left", &"@step_right":
			gap = 60
	if now - int(_last_ms.get(base, -100000)) < gap:
		dropped += 1
		return true
	_last_ms[base] = now
	return false

## Variant count of a sound: known ones from VARIANTS, others probed on disk (base.ogg = 0, base_1..base_N = N, absent = -1).
static func variant_count(base: StringName) -> int:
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
	p.volume_db = float(BASE_DB.get(base, 0.0)) + db_offset + float(FILE_TRIM.get(StringName("%s_%d" % [base, idx]), 0.0))
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()
	plays += 1
	last_name = base

static var tuning: FxTuning
static var far_layers := 0           ## far-layer gunshot tails scheduled (tests)
static var occluded_plays := 0
const GUN_SHOTS: Array[StringName] = [&"enemy_shot", &"revolver_shot", &"explosion", &"pump_shot", &"smg_shot", &"ar_shot", &"sniper_shot"]

static func _bus(base: StringName) -> StringName:
	var b := AudioBuses.bus_for(base)
	return b if AudioServer.get_bus_index(b) >= 0 else (&"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master")

static func _tuning() -> FxTuning:
	if tuning == null:
		tuning = load("res://game/fx/data/fx_tuning.tres") as FxTuning
	return tuning

## Occlusion test: ray from the listener to the source against world geometry (layer 1). Returns the wall count (0..2).
static func obstruction(source: Node3D, at: Vector3) -> int:
	var camera := source.get_viewport().get_camera_3d()
	if camera == null:
		return 0
	var space := source.get_world_3d().direct_space_state
	var from := camera.global_position
	var walls := 0
	for i in 2:
		var ray := PhysicsRayQueryParameters3D.create(from, at, 1)
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			break
		walls += 1
		from = hit["position"] + (at - hit["position"]).normalized() * 0.15
	return walls

## Fixed one-shot sources. Obstruction sampled once per sound (never per frame): each wall lowers volume and the
## 3D low-pass cutoff. Gunshots beyond far_layer_distance add a delayed, dull tail (speed of sound) so distance reads.
static func play_at(source: Node3D, at: Vector3, base: StringName, fallback := &"", pitch_var := 0.05, db_offset := 0.0) -> bool:
	if shutting_down or not source.is_inside_tree():
		return false
	if not exists(base):
		base = fallback
	var camera := source.get_viewport().get_camera_3d()
	var key := StringName("@" + String(base))
	if camera and base in [&"enemy_step", &"enemy_step_heavy"]:
		# Keep simultaneous left and right cues when a squad moves together.
		key = &"@step_left" if camera.to_local(at).x < 0.0 else &"@step_right"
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
	var walls := obstruction(source, at)
	if walls > 0:
		occluded_plays += 1
	var db := float(BASE_DB.get(base, 0.0)) + db_offset + t.occlusion_db * walls
	var cutoff := 9000.0 if walls == 0 else t.occlusion_cutoff_hz / float(walls)
	_voice(room, at, stream, base, db, cutoff, -26.0 if walls > 0 else -5.0, pitch_var)
	if camera and base in GUN_SHOTS:
		var dist := camera.global_position.distance_to(at)
		if dist > t.far_layer_distance:
			far_layers += 1
			var delay := minf(dist / t.speed_of_sound, 1.5)
			var tail_db := db + t.far_layer_db
			source.get_tree().create_timer(delay).timeout.connect(func() -> void:
				if not shutting_down and is_instance_valid(room) and room.is_inside_tree():
					_voice(room, at, stream, base, tail_db, t.far_layer_cutoff_hz, -18.0, pitch_var * 2.0, 0.92))
	return true

static func _voice(room: Node, at: Vector3, stream: AudioStream, base: StringName, db: float, cutoff: float, filter_db: float, pitch_var: float, pitch_mul := 1.0) -> void:
	if not is_instance_valid(_spatial) or _spatial.get_parent() != room:
		_spatial = Node3D.new()
		_spatial.name = "WorldSfx"
		room.add_child(_spatial)
		_cursor = 0
	if _cursor == _spatial.get_child_count():
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 8.0
		voice.max_distance = 90.0
		voice.max_db = 0.0
		_spatial.add_child(voice)
	var p := _spatial.get_child(_cursor) as AudioStreamPlayer3D
	_cursor = (_cursor + 1) % POOL_SIZE
	p.stop()
	p.bus = _bus(base)
	p.global_position = at
	p.stream = stream
	p.volume_db = db
	p.attenuation_filter_cutoff_hz = cutoff
	p.attenuation_filter_db = filter_db
	p.pitch_scale = (1.0 + randf_range(-pitch_var, pitch_var)) * pitch_mul
	p.play()
	plays += 1
	last_name = base
