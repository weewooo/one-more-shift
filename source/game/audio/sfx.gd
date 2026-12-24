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
	&"hit_flesh": -5.0, &"hit_limb": -3.0, &"hit_skull": -2.0,
	&"footstep_concrete": -12.0, &"jump": -10.0, &"land": -8.0, &"ui_click": -10.0, &"ui_hover": -16.0,
	&"slide_loop": -8.0, &"wall_scrape_loop": -10.0, &"wallrun_step": -9.0, &"mantle": -6.0, &"double_jump": -8.0, &"walljump": -7.0,
	&"grapple_fire": -6.0, &"grapple_attach": -5.0, &"grapple_reel_loop": -9.0, &"grapple_release": -8.0,
	&"impact_concrete": -8.0, &"impact_metal": -9.0, &"impact_wood": -8.0, &"impact_glass": -9.0, &"impact_ricochet": -10.0,
	&"shot_sub": -7.0, &"gun_mech": -14.0, &"gun_tail_indoor": -9.0, &"gun_tail_outdoor": -10.0, &"footstep_metal": -11.0,
	&"shell_brass": -2.0, &"shell_shotgun": -2.0, &"enemy_whiz": -4.0, &"panel_rattle": 0.0, &"door_open": -2.0,
	&"heal": -4.0, &"heartbeat": -8.0, &"enemy_fly_whoosh": -3.0, &"pump_rack": -2.0,
}
## Per-file loudness trim (dB) for slices that came out uneven: "<base>_<index>" -> offset.
const FILE_TRIM := {&"revolver_reload_insert_1": 4.0, &"revolver_reload_insert_2": 10.0, &"revolver_reload_insert_3": 4.0}

## Existing effects, playback rate and gain trim (dB). Keep each logical ID for
## variant history, cooldowns and 3D positioning even when two guns share a file.
const PROFILES := {
	&"gun_low_mag": [&"gun_mech", 1.48, -9.0],
	# Layers under the boot: low pressure, body, hard edge. Trap kills get the heavy slam and a deeper sub.
	&"kick_thud": [&"shot_sub", 0.68, 0.0],
	&"kick_body": [&"land_heavy", 0.82, -5.0],
	&"kick_crack": [&"hit_body", 0.71, -1.0],
	&"slide_drop": [&"land_heavy", 1.18, -9.0],
	&"slide_cloth": [&"kick_whoosh", 0.74, -9.0],
	&"shield_rip": [&"hazards/hazard_door_rip", 1.24, 0.0],
	&"sling_whip": [&"enemy_fly_whoosh", 1.28, -2.0],
	&"trap_kill_slam": [&"hazards/hazard_press_slam", 0.79, -3.0],
	&"trap_kill_sub": [&"shot_sub", 0.52, 1.0],
	&"kill_thump": [&"shot_sub", 0.86, -5.0],
	&"kill_confirm": [&"impact_metal", 0.61, -7.0],
	&"glass_break": [&"glass_break", 1.0, -6.0],
	&"enemy_husk_alert": [&"enemy_pain", 0.78, -9.0],
	&"enemy_runner_alert": [&"enemy_pain", 1.21, -8.0],
	&"enemy_tyrant_alert": [&"enemy_pain", 0.57, -7.0],
	&"enemy_husk_windup": [&"kick_whoosh", 1.08, -5.0],
	&"enemy_runner_windup": [&"hazards/hazard_fan_chop", 1.41, -4.0],
	&"enemy_tyrant_windup": [&"hazards/hazard_fan_chop", 0.72, -3.0],
	&"enemy_step_runner": [&"enemy_step", 1.23, -1.0],
	&"amb_outbreak": [&"hazards/hazard_door_rip", 0.62, -6.0],
	&"amb_outbreak_echo": [&"ambience/amb_metal_detail", 0.72, -13.0],
	&"amb_pipe_leak": [&"ambience/amb_drip_detail", 0.86, -12.0],
	&"amb_respite": [&"hazards/hazard_press_hiss", 0.78, -3.0],
	&"enemy_wave": [&"panel_rattle", 0.68, -5.0],
	&"enemy_elite_wave": [&"hazards/hazard_press_slam", 0.64, -6.0],
	&"enemy_breach": [&"hazards/hazard_impale", 0.81, -7.0],
	&"enemy_shock_warning": [&"hazards/hazard_press_alarm", 0.76, -13.0],
	&"enemy_shock_blast": [&"hazards/hazard_press_slam", 0.88, -5.0],
	&"perk_drop": [&"hazards/hazard_zap", 1.13, -7.0],
	&"perk_collect": [&"heal", 1.19, -6.0],
	&"max_ammo": [&"ar_charge", 0.8, -4.0],
	&"shop_purchase": [&"smg_mag_in", 1.17, -5.0],
	&"shop_denied": [&"pump_dry", 0.74, -6.0],
	&"shop_door": [&"door_open", 0.84, -5.0],
	# Pressure release, die strike, return bolt and a blocked lever.
	&"forge_start": [&"hazards/hazard_press_hiss", 0.89, -6.0],
	&"forge_claim": [&"hazards/hazard_press_slam", 1.18, -8.0],
	&"forge_ready": [&"sniper_bolt_close", 0.77, -6.0],
	&"forge_denied": [&"sniper_dry", 0.69, -8.0],
	# Rivet Arc. The contact snap and distant electrode hit are independent.
	&"kiln_arc_snap": [&"hazards/hazard_zap", 1.46, -10.0],
	&"kiln_arc_impact": [&"hazards/hazard_zap", 0.84, -8.0],
	&"kiln_arc_equip": [&"sniper_equip", 0.89, -2.0],
	&"kiln_arc_dry": [&"ar_dry", 0.79, -3.0],
	&"kiln_arc_mag_out": [&"ar_mag_out", 0.85, -2.0],
	&"kiln_arc_mag_in": [&"smg_mag_in", 0.78, -1.0],
	&"kiln_arc_charge": [&"ar_charge", 1.22, -1.0],
	&"kiln_arc_tail_indoor": [&"sniper_tail_indoor", 0.91, -3.0],
	&"kiln_arc_tail_outdoor": [&"gun_tail_outdoor", 1.12, -10.0],
	# Furnace 8. A venting chamber and a separate heavy gate on reload.
	&"kiln_scatter_vent": [&"hazards/hazard_press_hiss", 1.64, -13.0],
	&"kiln_scatter_impact": [&"impact_metal", 1.39, -12.0],
	&"kiln_scatter_equip": [&"pump_equip", 0.82, -2.0],
	&"kiln_scatter_dry": [&"pump_dry", 0.69, -3.0],
	&"kiln_scatter_reload_open": [&"sniper_bolt_open", 1.16, -5.0],
	&"kiln_scatter_reload_insert": [&"pump_shell_insert", 0.84, -2.0],
	&"kiln_scatter_reload_close": [&"pump_rack", 0.79, -3.0],
	&"kiln_scatter_tail_indoor": [&"gun_tail_indoor", 0.79, -5.0],
	&"kiln_scatter_tail_outdoor": [&"gun_tail_outdoor", 0.78, -11.0],
	&"explosion": [&"explosion", 1.0, -9.0], # detonation adds 6 dB
	# Handling pass: every gun has its own shot (tools/build_gun_sounds.py), its own low punch, the click of the last round and the click of "ready".
	&"pistol_shot": [&"gun_pistol", 1.0, 3.0],
	&"pistol_sub": [&"shot_sub", 1.5, -15.0],
	&"pistol_last": [&"ar_charge", 1.52, -7.0],
	&"pistol_ready": [&"gun_mech", 1.55, -10.0],
	&"revolver_shot": [&"gun_revolver", 1.0, 1.0],
	&"revolver_sub": [&"shot_sub", 0.92, -7.0],
	&"revolver_last": [&"revolver_dry_fire", 0.78, -6.0],
	&"revolver_ready": [&"revolver_cock", 0.9, -7.0],
	&"pump_shot": [&"gun_pump", 1.0, 0.5],
	&"pump_sub": [&"shot_sub", 0.8, -5.0],
	&"pump_last": [&"pump_dry", 0.8, -5.0],
	&"pump_ready": [&"gun_mech", 0.7, -10.0],
	&"smg_shot": [&"gun_smg", 1.0, 1.5],
	&"smg_last": [&"smg_charge", 1.3, -7.0],
	&"smg_ready": [&"smg_dry", 1.32, -8.0],
	&"ar_shot": [&"gun_ar", 1.0, 1.5],
	&"ar_sub": [&"shot_sub", 1.3, -13.0],
	&"ar_last": [&"ar_charge", 1.12, -6.0],
	&"ar_ready": [&"ar_dry", 0.86, -7.0],
	&"carbine_shot": [&"gun_carbine", 1.0, 2.5],
	&"carbine_sub": [&"shot_sub", 1.75, -18.0],
	&"carbine_last": [&"smg_charge", 0.94, -6.0],
	&"carbine_ready": [&"smg_dry", 0.98, -7.0],
	&"dmr_shot": [&"gun_dmr", 1.0, 3.0],
	&"dmr_sub": [&"shot_sub", 1.1, -11.0],
	&"dmr_last": [&"sniper_bolt_open", 1.24, -5.0],
	&"dmr_ready": [&"sniper_dry", 1.12, -7.0],
	&"sniper_shot": [&"gun_sniper", 1.0, 1.0],
	&"sniper_sub": [&"shot_sub", 0.66, -4.0],
	&"sniper_last": [&"sniper_bolt_open", 0.74, -8.0],
	&"sniper_ready": [&"sniper_dry", 0.8, -6.0],
	&"lmg_shot": [&"gun_lmg", 1.0, 0.5],
	&"lmg_sub": [&"shot_sub", 0.86, -9.0],
	&"lmg_last": [&"pump_rack", 0.68, -6.0],
	&"lmg_ready": [&"ar_mag_in", 0.6, -6.0],
	&"kiln_arc_shot": [&"gun_kiln_arc", 1.0, 0.0],
	&"kiln_arc_sub": [&"shot_sub", 0.76, -9.0],
	&"kiln_arc_last": [&"ar_charge", 0.74, -5.0],
	&"kiln_arc_ready": [&"ar_dry", 0.66, -6.0],
	&"kiln_scatter_shot": [&"gun_kiln_scatter", 1.0, 0.0],
	&"kiln_scatter_sub": [&"shot_sub", 0.7, -6.0],
	&"kiln_scatter_last": [&"sniper_bolt_open", 0.62, -5.0],
	&"kiln_scatter_ready": [&"pump_dry", 0.6, -6.0],
	&"midge_last": [&"smg_charge", 1.5, -8.0],
	&"midge_ready": [&"smg_dry", 1.5, -9.0],
	&"splitter_sub": [&"shot_sub", 0.88, -5.0],
	&"splitter_last": [&"gun_mech", 0.6, -8.0],
	&"splitter_ready": [&"sniper_bolt_close", 1.05, -6.0],
	&"ridgeback_sub": [&"shot_sub", 1.0, -8.0],
	&"ridgeback_last": [&"sniper_dry", 0.7, -5.0],
	&"ridgeback_ready": [&"gun_mech", 0.62, -8.0],
	&"tacker_sub": [&"shot_sub", 1.9, -19.0],
	&"tacker_last": [&"ar_dry", 0.62, -5.0],
	&"tacker_ready": [&"ar_dry", 1.0, -7.0],
	# Kills: the head answers with a crack, everything else with the low thump alone.
	&"kill_crack": [&"hit_skull", 0.72, 0.0],
	# Gale P9. A lower report under a short, bright slide return. The manual
	# rack is a separate cue scheduled by the empty-magazine reload animation.
	&"pistol_slide": [&"gun_mech", 1.28, -11.0],
	&"pistol_dry": [&"ar_dry", 1.24, -2.0],
	&"pistol_equip": [&"smg_equip", 1.24, -2.0],
	&"pistol_mag_out": [&"smg_mag_out", 1.29, -1.5],
	&"pistol_mag_in": [&"smg_mag_in", 1.09, -0.5],
	&"pistol_charge": [&"ar_charge", 1.31, -1.5],
	&"pistol_tail_indoor": [&"gun_tail_indoor", 1.21, -4.0],
	&"pistol_tail_outdoor": [&"gun_tail_outdoor", 1.17, -10.0],
	&"carbine_dry": [&"smg_dry", 1.12, -1.0],
	&"carbine_equip": [&"smg_equip", 1.08, -1.0],
	&"carbine_mag_out": [&"smg_mag_out", 1.12, -1.0],
	&"carbine_mag_in": [&"ar_mag_in", 1.15, -1.0],
	&"carbine_charge": [&"smg_charge", 1.09, -1.0],
	&"carbine_tail_indoor": [&"smg_tail_indoor", 1.08, -2.0],
	&"dmr_dry": [&"sniper_dry", 1.09, -1.0],
	&"dmr_equip": [&"sniper_equip", 1.11, -1.0],
	&"dmr_mag_out": [&"ar_mag_out", 0.96, -1.0],
	&"dmr_mag_in": [&"ar_mag_in", 0.94, -0.5],
	&"dmr_charge": [&"sniper_bolt_close", 1.13, -1.0],
	&"dmr_tail_indoor": [&"sniper_tail_indoor", 1.16, -1.0],
	&"lmg_dry": [&"pump_dry", 0.84, -1.0],
	&"lmg_equip": [&"pump_equip", 0.87, -1.0],
	&"lmg_mag_out": [&"ar_mag_out", 0.77, -1.0],
	&"lmg_mag_in": [&"ar_mag_in", 0.76, 0.0],
	&"lmg_charge": [&"pump_rack", 0.86, -2.5],
	&"lmg_tail_indoor": [&"ar_tail_indoor", 0.85, -3.0],
	# Midge 9: thin and fast. Splitter 12: two short barrels, wide and hard. Ridgeback .45: deep crack, long wood and steel lever.
	&"midge_shot": [&"gun_midge", 1.0, 6.0],
	&"midge_dry": [&"smg_dry", 1.24, -1.0],
	&"midge_equip": [&"smg_equip", 1.18, -1.0],
	&"midge_mag_out": [&"smg_mag_out", 1.16, -1.0],
	&"midge_mag_in": [&"smg_mag_in", 1.18, -0.5],
	&"midge_charge": [&"smg_charge", 1.2, -1.0],
	&"midge_tail_indoor": [&"smg_tail_indoor", 1.17, -3.0],
	&"splitter_shot": [&"gun_splitter", 1.0, 0.5],
	&"splitter_dry": [&"pump_dry", 1.16, -1.0],
	&"splitter_equip": [&"pump_equip", 1.15, -1.0],
	&"splitter_reload_open": [&"sniper_bolt_open", 0.86, -3.0],
	&"splitter_reload_insert": [&"pump_shell_insert", 0.92, -1.0],
	&"splitter_reload_close": [&"sniper_bolt_close", 0.8, -1.0],
	&"splitter_tail_indoor": [&"gun_tail_indoor", 0.92, -3.0],
	&"splitter_tail_outdoor": [&"gun_tail_outdoor", 0.9, -9.0],
	&"ridgeback_shot": [&"gun_ridgeback", 1.0, 1.0],
	&"ridgeback_dry": [&"sniper_dry", 0.93, -1.0],
	&"ridgeback_equip": [&"sniper_equip", 0.94, -1.0],
	&"ridgeback_lever": [&"pump_rack", 1.27, -4.0],
	&"ridgeback_reload_open": [&"gun_mech", 0.8, -9.0],
	&"ridgeback_reload_insert": [&"sniper_round_insert", 1.1, -1.0],
	&"ridgeback_reload_close": [&"gun_mech", 0.9, -9.0],
	&"ridgeback_tail_indoor": [&"sniper_tail_indoor", 1.08, -3.0],
	&"ridgeback_tail_outdoor": [&"gun_tail_outdoor", 0.95, -9.0],
	# Tacker N40: air instead of powder, so no room tail.
	&"tacker_dry": [&"ar_dry", 0.82, -2.0],
	&"tacker_equip": [&"pump_equip", 1.06, -3.0],
	&"tacker_mag_out": [&"ar_mag_out", 0.8, -1.0],
	&"tacker_mag_in": [&"ar_mag_in", 0.82, -0.5],
	&"tacker_charge": [&"ar_charge", 0.88, -1.5],
	&"tacker_tail_indoor": [&"gun_mech", 0.7, -16.0],
	&"tacker_tail_outdoor": [&"gun_mech", 0.7, -18.0],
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
		&"kiln_arc_tail_indoor", &"kiln_arc_tail_outdoor", &"kiln_scatter_tail_indoor", &"kiln_scatter_tail_outdoor":
			gap = 200
		&"ar_tail_indoor", &"smg_tail_indoor", &"gun_tail_outdoor", &"carbine_tail_indoor", &"dmr_tail_indoor", &"lmg_tail_indoor", &"pistol_tail_indoor", &"pistol_tail_outdoor", &"midge_tail_indoor", &"splitter_tail_indoor", &"splitter_tail_outdoor", &"ridgeback_tail_indoor", &"ridgeback_tail_outdoor", &"tacker_tail_indoor", &"tacker_tail_outdoor":
			gap = 200  # Limit long room tails, never the dry shots.
		&"footstep_concrete", &"footstep_metal", &"wallrun_step":
			base = &"footstep"
			gap = 80
			if now - maxi(_last_ms.get(&"land", -100000), _last_ms.get(&"land_heavy", -100000)) < gap:
				dropped += 1
				return true
		&"@call_left", &"@call_right", &"@call_front", &"@call_back":
			gap = 480
		&"@windup_left", &"@windup_right", &"@windup_front", &"@windup_back":
			gap = 150
		&"@grenade_left", &"@grenade_right", &"@grenade_front", &"@grenade_back":
			gap = 65
		&"@enemy_breach_left", &"@enemy_breach_right", &"@enemy_breach_front", &"@enemy_breach_back":
			gap = 500
		&"@shop_denied_left", &"@shop_denied_right", &"@shop_denied_front", &"@shop_denied_back":
			gap = 350
		&"@forge_denied_left", &"@forge_denied_right", &"@forge_denied_front", &"@forge_denied_back":
			gap = 350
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

## Reads and unpacks every effect and ambience detail (6 MB together) on a worker thread at start-up. Without it the first shot, hit or
## door of a run waited for the disk. A sound needed earlier still loads on demand.
static var _warm_task := -1
static var _warm_stop := false

static func warm() -> void:
	if _warm_task >= 0:
		return
	_warm_task = WorkerThreadPool.add_task(func() -> void:
		var found := {}
		for dir: String in [DIR, DIR + "ambience/"]:
			for file in ResourceLoader.list_directory(dir):
				if _warm_stop:
					return
				if file.ends_with(".ogg"):
					found[dir + file] = load(dir + file) if "_loop" in file else _unpacked(load(dir + file))
		(func() -> void: _cache.merge(found, true)).call_deferred(), false, "sounds")

## A packed sound opens its decoder anew every time it plays, about 0.5 ms each and four of them per shot. Short ones are therefore
## unpacked once, on the worker. Loops, music and long beds stay packed.
const UNPACK_S := 4.0

static func _unpacked(packed: AudioStream) -> AudioStream:
	var ogg := packed as AudioStreamOggVorbis
	if ogg == null or ogg.loop or ogg.get_length() <= 0.0 or ogg.get_length() > UNPACK_S:
		return packed
	var rate := int(AudioServer.get_mix_rate())
	var playback := ogg.instantiate_playback()
	playback.start(0.0)
	var frames := playback.mix_audio(1.0, ceili(ogg.get_length() * rate))
	playback.stop()
	if frames.is_empty():
		return packed
	# A plain WAV file in memory, 32 bit float in two channels. The engine turns it into its own 16 bit sample.
	var sound := frames.to_byte_array()
	var one_channel := true
	for i in range(0, frames.size(), 97):
		one_channel = one_channel and is_equal_approx(frames[i].x, frames[i].y)
	var head := StreamPeerBuffer.new()
	head.put_data("RIFF".to_ascii_buffer())
	head.put_u32(36 + sound.size())
	head.put_data("WAVEfmt ".to_ascii_buffer())
	head.put_u32(16)
	head.put_u16(3)                        # float
	head.put_u16(2)
	head.put_u32(rate)
	head.put_u32(rate * 8)
	head.put_u16(8)
	head.put_u16(32)
	head.put_data("data".to_ascii_buffer())
	head.put_u32(sound.size())
	var wav := AudioStreamWAV.load_from_buffer(head.data_array + sound, {"force/mono": one_channel})
	return wav if wav != null and wav.get_length() > 0.0 else packed

static func end_warm() -> void:
	_warm_stop = true
	if _warm_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_warm_task)
		_warm_task = -1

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
	&"carbine_shot", &"dmr_shot", &"lmg_shot", &"pistol_shot", &"kiln_arc_shot", &"kiln_scatter_shot",
	&"midge_shot", &"splitter_shot", &"ridgeback_shot", &"tacker_shot"]

static func _bus(base: StringName) -> StringName:
	var b := AudioBuses.bus_for(base)
	return b if AudioServer.get_bus_index(b) >= 0 else (&"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master")

static func _tuning() -> FxTuning:
	if tuning == null:
		tuning = load("res://game/fx/data/fx_tuning.tres") as FxTuning
	return tuning

const STEPS := [&"enemy_step", &"enemy_step_heavy", &"enemy_step_runner"]
const CALLS := [&"enemy_callout", &"enemy_spotted", &"enemy_husk_alert", &"enemy_tyrant_alert", &"enemy_runner_alert"]
const WINDUPS := [&"enemy_husk_windup", &"enemy_tyrant_windup", &"enemy_runner_windup"]
const DETAILS := [&"shell_brass", &"shell_shotgun", &"gun_mech", &"gun_tail_outdoor", &"gun_tail_indoor",
	&"ar_tail_indoor", &"smg_tail_indoor", &"sniper_tail_indoor", &"pump_tail_indoor"]
static var _last_threat_ms := -1000

## Briefly soften new mechanical layers and tails without touching the dry weapon attack.
static func _detail_trim(base: StringName) -> float:
	if base not in DETAILS:
		return 0.0
	return -5.0 * clampf((320.0 - (Time.get_ticks_msec() - _last_threat_ms)) / 200.0, 0.0, 1.0)

static func _cue_group(base: StringName) -> String:
	if base in [&"kiln_arc_impact", &"kiln_scatter_impact"]:
		return String(base)
	if base in [&"door_open", &"glass_break", &"hazards/hazard_door_rip"]:
		return String(base)
	if base in WINDUPS:
		return "windup"
	if base == &"enemy_grenade_beep":
		return "grenade"
	if base in STEPS:
		return "step"
	if base in CALLS:
		return "call"
	if base in GUN_SHOTS and base != &"explosion":
		return "shot"
	if base in _survival_names or base in [&"amb_outbreak_echo", &"amb_pipe_leak"]:
		return String(base)
	return ""

static func _sector(local: Vector3) -> String:
	if absf(local.x) > absf(local.z):
		return "left" if local.x < 0.0 else "right"
	return "front" if local.z <= 0.0 else "back"

static func _range_m(base: StringName) -> float:
	if base in [&"forge_start", &"forge_claim", &"forge_ready"]:
		return 28.0
	if base == &"forge_denied":
		return 9.0
	if base in [&"shop_purchase", &"shop_denied", &"perk_collect", &"max_ammo"]:
		return 12.0
	if base in [&"enemy_breach", &"perk_drop"]:
		return 34.0
	if base in WINDUPS:
		return 14.0
	if base == &"enemy_grenade_beep":
		return 36.0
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

## An alert is a short pitched vocalization. A separate air swipe signals the start
## of the dodge window, even if a nearby creature just alerted in that sector.
static func creature_warning(source: Node3D, at: Vector3, role: StringName, windup := true) -> bool:
	var elite := role == &"infected_elite"
	var cue := &"enemy_tyrant_alert" if elite else &"enemy_husk_alert"
	if windup:
		cue = &"enemy_tyrant_windup" if elite else &"enemy_husk_windup"
	if role == &"infected_runner":
		cue = &"enemy_runner_windup" if windup else &"enemy_runner_alert"
	# Stable pitch per creature, independent of global combat RNG.
	var voice := 0.96 + float(source.get_instance_id() % 9) * 0.01
	return play_at(source, at, cue, &"", 0.025, 0.0, voice)

const SURVIVAL_CUES := {
	&"forge_start": &"forge_start", &"forge_ready": &"forge_ready",
	&"forge_claim": &"forge_claim", &"forge_denied": &"forge_denied",
	&"opening": &"amb_outbreak", &"wave": &"enemy_wave", &"elite_wave": &"enemy_elite_wave",
	&"clear": &"amb_respite", &"breach": &"enemy_breach", &"perk_drop": &"perk_drop",
	&"perk": &"perk_collect", &"buy": &"shop_purchase", &"denied": &"shop_denied", &"door": &"shop_door",
	&"shock_warning": &"enemy_shock_warning", &"shock_blast": &"enemy_shock_blast", &"max_ammo": &"max_ammo",
}
static var _survival_names := SURVIVAL_CUES.values()

static func survival_cue(source: Node3D, at: Vector3, event: StringName) -> bool:
	if not is_instance_valid(source) or not SURVIVAL_CUES.has(event):
		return false
	var played := play_at(source, at, SURVIVAL_CUES[event], &"", 0.035)
	if played and event in [&"opening", &"elite_wave", &"door"]:
		play_at(source, at, &"amb_outbreak_echo", &"", 0.08)
	return played

## Fixed one-shot sources. Obstruction sampled once per sound (never per frame): each wall lowers volume and the
## 3D low-pass cutoff. Gunshots beyond far_layer_distance add a delayed, dull tail (speed of sound) so distance reads.
static func play_at(source: Node3D, at: Vector3, base: StringName, fallback := &"", pitch_var := 0.05, db_offset := 0.0, pitch_mul := 1.0) -> bool:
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
		if dist < 18.0 and walls == 0 and (group == "shot" or String(base).begins_with("enemy_")):
			_last_threat_ms = Time.get_ticks_msec()
	var priority := group in ["shot", "windup", "grenade", "enemy_shock_warning", "enemy_shock_blast"]
	if not _voice(room, at, stream, base, db, cutoff, filter_db, pitch_var, priority, pitch_mul):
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
	p.max_db = minf(0.0, db) if directional or base == &"explosion" else 0.0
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
