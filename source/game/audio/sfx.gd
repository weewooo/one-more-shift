class_name Sfx
extends RefCounted
## One-shot 2D SFX on the "SFX" bus from a small player pool. Names are file stems in assets/audio/ without the
## variation number: Sfx.play(&"revolver_shot") picks revolver_shot_1..4 at random (never the same twice in a row).
## Base volumes come from assets/audio/README.md. Pitch is randomised +-pitch_var.

const DIR := "res://assets/audio/"
const POOL_SIZE := 32                 ## shots stack sub + mech + tail + shell layers
const VARIANTS := {
	&"revolver_shot": 4, &"revolver_reload_insert": 6, &"hit_body": 3, &"footstep_concrete": 4,
}
const BASE_DB := {
	&"revolver_shot": 0.0, &"revolver_dry_fire": -6.0, &"revolver_cock": -6.0, &"revolver_reload_open": -8.0,
	&"revolver_reload_insert": -8.0, &"revolver_reload_close": -8.0, &"hit_body": -6.0, &"hit_head": -6.0,
	&"hit_flesh": 1.5, &"hit_limb": 1.5, &"hit_skull": 2.0, &"enemy_hurt": 0.0, &"enemy_dying": 0.0,
	&"footstep_concrete": -10.5, &"jump": -10.0, &"land": -8.0, &"ui_click": -10.0, &"ui_hover": -16.0,
	&"slide_loop": -11.0, &"wall_scrape_loop": -10.0, &"wallrun_step": -9.0, &"mantle": -6.0, &"double_jump": -8.0, &"walljump": -7.0,
	&"grapple_fire": -6.0, &"grapple_attach": -5.0, &"grapple_reel_loop": -12.0, &"grapple_release": -8.0,
	&"impact_concrete": -3.0, &"impact_metal": -5.0, &"impact_wood": -4.0, &"impact_glass": -4.0, &"impact_ricochet": -10.0,
	&"shot_sub": -7.0, &"gun_mech": -14.0, &"gun_tail_indoor": -9.0, &"gun_tail_outdoor": -10.0, &"footstep_metal": -11.0,
	&"shell_brass": -2.0, &"shell_shotgun": -2.0, &"enemy_whiz": 6.0, &"panel_rattle": 0.0, &"door_open": -2.0,
	&"heal": -4.0, &"heartbeat": -5.5, &"zombie_heartbeat": -2.0, &"zombie_swipe_miss": -6.0, &"zombie_far_loop": -13.0, &"enemy_fly_whoosh": 0.0, &"pump_rack": -2.0,
	# Zombie depot: jobs, power, zip line, gas, blackout and the special bodies (FXS-1)
	&"enemy_swell": -6.0, &"enemy_burst": 0.0, &"enemy_crawl_slap": -10.5, &"zom_job_new": -2.5, &"zom_job_done": -2.5, &"zom_job_missed": -13.5, &"enemy_scream": 0.0, &"zom_breaker": -6.0, &"zom_dark_start": 0.0, &"zom_dark_end": -5.5,
	&"zom_gas_end": -10.0, &"zom_gas_warn": -6.0, &"zom_gas_hiss": -15.0, &"zom_gas_cough": -7.5,
	&"zom_zip_start": -6.0, &"zom_zip_ride": -13.5, &"zom_zip_land": -8.0, &"zom_zip_ready": -9.5,
	# Duel: relay, counter bell, press and shift bell, dry and centred (FXS-1)
	&"duel_tick": -5.0, &"duel_start": -1.0, &"duel_round_won": -7.5, &"duel_round_lost": -7.0, &"duel_match_won": -5.0, &"duel_match_lost": -2.5,
	# Notices of JUICE, hook and things to kick of SWING (FXS-1)
	&"juice_press_lock": -4.5, &"juice_hall_bell": -4.0, &"juice_gate_strike": -4.0, &"juice_med_latch": -6.0, &"zom_power_on": 1.0,
	&"juice_vise_lock": 1.5, &"juice_floor_drop": -4.5, &"juice_ratchet": 0.5, &"juice_relay_up": -7.0, &"juice_relay_down": -8.5, &"juice_ammo_clip": -5.5,
	&"hook_lock": -5.0, &"prop_drum_roll_loop": -9.5, &"prop_drum_bong": -3.0, &"prop_cart_roll_loop": -9.0, &"prop_ball_kick": -5.5,
	&"prop_bottle_hit": -2.0, &"prop_chair_roll": -5.0,
	&"hook_open": -9.0, &"hook_escape": -4.5, &"prop_bottle_hiss": -10.0, &"prop_ball_bounce": -6.0, &"hook_strain_loop": -8.5, &"prop_cart_hit": -5.5, &"prop_paint_splash": -4.5, &"prop_tyre_bounce": -6.5, &"prop_bin_clang": -4.5,
	# Levels set after listening to the running game (tests/qa_sound_tour.gd): own hits, struck surfaces, near misses and the grenade warning
	# were lost under the own rifle, slide and winch covered everything else.
	&"enemy_grenade_beep": 9.0, &"enemy_step_heavy": 3.0, &"land_heavy": -2.5, &"kick_impact": -2.0, &"rope_creak": 4.0,
	&"hazards/hazard_press_alarm": -3.0,
}
## Voices of the dead besides alert and wind-up, one file set per body: zombie_<kind>_<body>_<n>. Level in dB and how far they carry in m.
const ZOMBIE := {&"idle": Vector2(-10.0, 40.0), &"hit": Vector2(-3.0, 30.0), &"death": Vector2(-2.0, 40.0), &"bite": Vector2(-1.0, 20.0)}
## Sets that came out quieter than their sisters (measured loudest 120 ms) or catch the ear too much (idle light), dB.
const ZOMBIE_TRIM := {&"zombie_idle_light": -4.0, &"zombie_bite_heavy": 6.0, &"zombie_hit_light": 3.0, &"zombie_hit_heavy": 2.0}
const ZOMBIE_BODIES: Array[StringName] = [&"light", &"normal", &"heavy"]
static var _zombie_kind := _zombie_names()       ## &"zombie_idle_light" -> &"idle"

static func _zombie_names() -> Dictionary:
	var out := {}
	for kind: StringName in ZOMBIE:
		for body in ZOMBIE_BODIES:
			out[StringName("zombie_%s_%s" % [kind, body])] = kind
	return out

## Per-file loudness trim (dB) for slices that came out uneven: "<base>_<index>" -> offset.
const FILE_TRIM := {}

## Seconds from the start of a reload sound to the contact in it (magazine seats, round goes home, action shuts). The holder starts it that much earlier.
const LEAD := {
	&"ar_charge": 0.12,
	&"ar_mag_in": 0.272,
	&"carbine_charge": 0.088,
	&"carbine_mag_in": 0.144,
	&"dmr_charge": 0.088,
	&"dmr_mag_in": 0.272,
	&"kiln_arc_charge": 0.142,
	&"kiln_arc_mag_in": 0.236,
	&"kiln_scatter_reload_insert": 0.104,
	&"lmg_charge": 0.14,
	&"lmg_mag_in": 0.238,
	&"midge_charge": 0.036,
	&"midge_mag_in": 0.118,
	&"pistol_charge": 0.076,
	&"pistol_mag_in": 0.146,
	&"pump_shell_insert": 0.186,
	&"revolver_reload_insert": 0.074,
	&"ridgeback_reload_insert": 0.224,
	&"smg_charge": 0.066,
	&"smg_mag_in": 0.396,
	&"sniper_bolt_close": 0.256,
	&"sniper_round_insert": 0.146,
	&"splitter_reload_close": 0.182,
	&"tacker_charge": 0.128,
	&"tacker_mag_in": 0.156,
}

## Existing effects, playback rate and gain trim (dB). Keep each logical ID for
## variant history, cooldowns and 3D positioning even when two guns share a file.
const PROFILES := {
	&"gun_low_mag": [&"gun_low_mag", 1.0, -10.0],
	# Handling, every gun with its own steel (docs/research/gun_sound_recipes.md).
	&"pump_dry": [&"pump_dry", 1.0, -10.0],
	&"pump_shell_insert": [&"pump_shell_insert", 1.0, -11.0],
	&"pump_rack": [&"pump_rack", 1.0, -9],
	&"pump_equip": [&"pump_equip", 1.0, -7.0],
	&"sniper_dry": [&"sniper_dry", 1.0, -9.0],
	&"sniper_round_insert": [&"sniper_round_insert", 1.0, -10.0],
	&"sniper_bolt_close": [&"sniper_bolt_close", 1.0, -7],
	&"sniper_bolt_open": [&"sniper_bolt_open", 1.0, -8],
	&"sniper_equip": [&"sniper_equip", 1.0, -6.0],
	&"revolver_dry_fire": [&"revolver_dry_fire", 1.0, -8.0],
	&"revolver_reload_close": [&"revolver_reload_close", 1.0, -6.0],
	&"revolver_reload_insert": [&"revolver_reload_insert", 1.0, -10.0],
	&"revolver_reload_open": [&"revolver_reload_open", 1.0, -7.0],
	&"revolver_equip": [&"revolver_equip", 1.0, -8.0],
	&"ar_dry": [&"ar_dry", 1.0, -9.0],
	&"ar_charge": [&"ar_charge", 1.0, -4.5],
	&"smg_dry": [&"smg_dry", 1.0, -8.0],
	&"smg_charge": [&"smg_charge", 1.0, -5.0],
	&"smg_equip": [&"smg_equip", 1.0, -6.5],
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
	&"kill_confirm": [&"kill_mark", 1.0, 2.5],
	&"glass_break": [&"glass_break", 1.0, -6.0],
	# The dead: every body has its own files. The Tyrant speaks with the heavy ones, deeper.
	&"enemy_husk_alert": [&"zombie_notice_normal", 1.0, -3.0],
	&"enemy_runner_alert": [&"zombie_notice_light", 1.0, -3.0],
	&"enemy_heavy_alert": [&"zombie_notice_heavy", 1.0, -3.0],
	&"enemy_tyrant_alert": [&"zombie_notice_heavy", 0.8, -1.0],
	&"enemy_husk_windup": [&"zombie_windup_normal", 1.0, 2.0],
	&"enemy_runner_windup": [&"zombie_windup_light", 1.0, 2.0],
	&"enemy_heavy_windup": [&"zombie_windup_heavy", 1.0, 2.0],
	&"enemy_tyrant_windup": [&"zombie_windup_heavy", 0.72, 3.0],
	&"enemy_step_runner": [&"enemy_step", 1.23, -1.0],
	&"amb_outbreak": [&"hazards/hazard_door_rip", 0.62, -3.0],
	&"amb_outbreak_echo": [&"ambience/amb_metal_detail", 0.72, -13.0],
	&"amb_pipe_leak": [&"ambience/amb_drip_detail", 0.86, -12.0],
	&"enemy_breach": [&"hazards/hazard_impale", 0.81, -7.0],
	&"enemy_shock_warning": [&"hazards/hazard_press_alarm", 0.76, -13.0],
	&"enemy_shock_blast": [&"hazards/hazard_press_slam", 0.88, -5.0],
	&"perk_drop": [&"hazards/hazard_zap", 1.13, -7.0],
	&"perk_collect": [&"heal", 1.19, -6.0],
	&"max_ammo": [&"shop_max_ammo", 0.8, -4.0],
	&"shop_purchase": [&"smg_mag_in", 1.17, -5.0],
	&"shop_denied": [&"shop_lever_dead", 0.74, -6.0],
	&"shop_door": [&"door_open", 0.84, -5.0],
	# Pressure release, die strike, return bolt and a blocked lever.
	&"forge_start": [&"hazards/hazard_press_hiss", 0.89, -6.0],
	&"forge_claim": [&"hazards/hazard_press_slam", 1.18, -8.0],
	&"forge_ready": [&"forge_bolt", 0.77, -6.0],
	&"forge_denied": [&"forge_lever_dead", 0.69, -8.0],
	# Rivet Arc. The contact snap and distant electrode hit are independent.
	&"kiln_arc_snap": [&"kiln_arc_snap", 1.0, -3.5],
	&"kiln_arc_jump": [&"kiln_arc_jump", 1.0, 0.0],
	&"kiln_arc_twitch": [&"kiln_arc_twitch", 1.0, -6.0],
	&"kiln_fire_catch": [&"kiln_fire_catch", 1.0, -3.0],
	&"kiln_burn_loop": [&"kiln_burn_loop", 1.0, -2.0],
	&"kiln_arc_impact": [&"hazards/hazard_zap", 0.84, -8.0],
	&"kiln_arc_equip": [&"kiln_arc_equip", 1.0, -7.0],
	&"kiln_arc_dry": [&"kiln_arc_dry", 1.0, -12.0],
	&"kiln_arc_mag_out": [&"kiln_arc_mag_out", 1.0, -6.5],
	&"kiln_arc_mag_in": [&"kiln_arc_mag_in", 1.0, -6.0],
	&"kiln_arc_charge": [&"kiln_arc_charge", 1.0, -6.0],
	&"kiln_arc_tail_indoor": [&"gun_tail_indoor", 0.92, -6.0],
	&"kiln_arc_tail_outdoor": [&"gun_tail_outdoor", 0.78, -9.75],
	# Furnace 8. A venting chamber and a separate heavy gate on reload.
	&"kiln_scatter_impact": [&"impact_metal", 1.39, -12.0],
	&"kiln_scatter_equip": [&"kiln_scatter_equip", 1.0, -6.0],
	&"kiln_scatter_dry": [&"kiln_scatter_dry", 1.0, -9.0],
	&"kiln_scatter_reload_open": [&"kiln_scatter_reload_open", 1.0, -6.0],
	&"kiln_scatter_reload_insert": [&"kiln_scatter_reload_insert", 1.0, -11.0],
	&"kiln_scatter_reload_close": [&"kiln_scatter_reload_close", 1.0, -5.0],
	&"kiln_scatter_tail_indoor": [&"gun_tail_indoor", 0.68, -12.0],
	&"kiln_scatter_tail_outdoor": [&"gun_tail_outdoor", 0.62, -12.0],
	&"explosion": [&"explosion", 1.0, -9.0], # detonation adds 6 dB
	# Handling pass: every gun has its own shot (docs/research/gun_sound_recipes.md), the click of the last round and the click of "ready".
	&"pistol_shot": [&"gun_pistol", 1.0, 0.25],
	&"pistol_last": [&"gun_last_light", 1.02, -9.5],
	&"pistol_ready": [&"gun_ready_light", 1.02, -9.0],
	&"revolver_shot": [&"gun_revolver", 1.0, 2.0],
	&"revolver_last": [&"gun_last_light", 0.88, -9.5],
	&"revolver_ready": [&"gun_ready_light", 0.88, -9.0],
	&"pump_shot": [&"gun_pump", 1.0, 1.5],
	&"pump_last": [&"gun_last_heavy", 1.02, -5.5],
	&"pump_ready": [&"gun_ready_heavy", 1.02, -7.5],
	&"smg_shot": [&"gun_smg", 1.0, 2.25],
	&"smg_last": [&"gun_last_light", 0.96, -9.5],
	&"smg_ready": [&"gun_ready_light", 0.96, -9.0],
	&"ar_shot": [&"gun_ar", 1.0, 1.0],
	&"ar_last": [&"gun_last_medium", 1.0, -4.5],
	&"ar_ready": [&"gun_ready_medium", 1.0, -8.5],
	&"carbine_shot": [&"gun_carbine", 1.0, 0.75],
	&"carbine_last": [&"gun_last_medium", 1.06, -4.5],
	&"carbine_ready": [&"gun_ready_medium", 1.06, -8.5],
	&"dmr_shot": [&"gun_dmr", 1.0, -0.75],
	&"dmr_last": [&"gun_last_medium", 0.95, -4.5],
	&"dmr_ready": [&"gun_ready_medium", 0.95, -8.5],
	&"sniper_shot": [&"gun_sniper", 1.0, -0.75],
	&"sniper_last": [&"gun_last_heavy", 1.0, -5.5],
	&"sniper_ready": [&"gun_ready_heavy", 1.0, -7.5],
	&"lmg_shot": [&"gun_lmg", 1.0, 2.5],
	&"lmg_last": [&"gun_last_heavy", 0.96, -5.5],
	&"lmg_ready": [&"gun_ready_heavy", 0.96, -7.5],
	&"kiln_arc_shot": [&"gun_kiln_arc", 1.0, 0.75],
	&"kiln_arc_last": [&"gun_last_heavy", 1.04, -5.5],
	&"kiln_arc_ready": [&"gun_ready_heavy", 1.04, -7.5],
	&"kiln_scatter_shot": [&"gun_kiln_scatter", 1.0, 1.75],
	&"kiln_scatter_last": [&"gun_last_heavy", 0.88, -5.5],
	&"kiln_scatter_ready": [&"gun_ready_heavy", 0.88, -7.5],
	&"midge_last": [&"gun_last_light", 1.08, -9.5],
	&"midge_ready": [&"gun_ready_light", 1.08, -9.0],
	&"splitter_last": [&"gun_last_medium", 0.92, -4.5],
	&"splitter_ready": [&"gun_ready_medium", 0.92, -8.5],
	&"ridgeback_last": [&"gun_last_medium", 0.88, -4.5],
	&"ridgeback_ready": [&"gun_ready_medium", 0.88, -8.5],
	&"tacker_last": [&"gun_last_medium", 1.1, -4.5],
	&"tacker_ready": [&"gun_ready_medium", 1.1, -8.5],
	# Layers around the shot: steel of the action, room indoors and outdoors. Each level sits a fixed distance below its shot.
	&"splitter_sub": [&"shot_sub", 0.88, -10.0],
	&"tacker_shot": [&"tacker_shot", 1.0, 3.0],
	&"pump_tail_outdoor": [&"gun_tail_outdoor", 0.67, -5.5],
	&"pump_tail_indoor": [&"gun_tail_indoor", 0.77, -9.0],
	&"sniper_tail_outdoor": [&"gun_tail_outdoor", 0.62, -11.25],
	&"sniper_tail_indoor": [&"sniper_tail_indoor", 0.78, -14.0],
	&"revolver_tail_outdoor": [&"gun_tail_outdoor", 0.7, -11.0],
	&"revolver_tail_indoor": [&"gun_tail_indoor", 0.85, -12.0],
	&"dmr_tail_outdoor": [&"gun_tail_outdoor", 0.74, -6.0],
	&"lmg_tail_outdoor": [&"gun_tail_outdoor", 0.7, -13.0],
	&"ar_tail_outdoor": [&"gun_tail_outdoor", 0.78, -8.75],
	&"ar_tail_indoor": [&"ar_tail_indoor", 0.85, -7.75],
	&"carbine_tail_outdoor": [&"gun_tail_outdoor", 0.84, -8.5],
	&"smg_tail_outdoor": [&"gun_tail_outdoor", 0.87, -9.5],
	&"smg_tail_indoor": [&"smg_tail_indoor", 0.85, -10.5],
	&"midge_tail_outdoor": [&"gun_tail_outdoor", 0.98, -13.0],
	&"midge_action": [&"gun_action_light", 1.08, -10.0],
	&"smg_action": [&"gun_action_light", 0.96, -15.5],
	&"pistol_action": [&"gun_action_light", 1.0, -13.0],
	&"tacker_action": [&"gun_action_medium", 1.1, -17.5],
	&"carbine_action": [&"gun_action_medium", 1.1, -14.5],
	&"ar_action": [&"gun_action_medium", 1.0, -18.75],
	&"dmr_action": [&"gun_action_medium", 0.94, -16.5],
	&"ridgeback_action": [&"gun_action_medium", 0.88, -14.25],
	&"splitter_action": [&"gun_action_medium", 0.9, -15.5],
	&"revolver_action": [&"gun_action_light", 0.86, -15.5],
	&"lmg_action": [&"gun_action_heavy", 1.0, -14.0],
	&"sniper_action": [&"gun_action_heavy", 0.92, -14.5],
	&"kiln_arc_action": [&"gun_action_heavy", 0.9, -23.0],
	&"kiln_scatter_action": [&"gun_action_heavy", 0.84, -20],
	# Kills: the head answers with a crack, everything else with the low thump alone.
	&"kill_crack": [&"hit_skull", 0.72, 0.0],
	# Gale P9. The manual rack is a separate cue scheduled by the empty-magazine reload animation.
	&"pistol_dry": [&"pistol_dry", 1.0, -4.5],
	&"pistol_equip": [&"pistol_equip", 1.0, -5.0],
	&"pistol_mag_out": [&"pistol_mag_out", 1.0, -5.0],
	&"pistol_mag_in": [&"pistol_mag_in", 1.0, -7.0],
	&"pistol_charge": [&"pistol_charge", 1.0, -5.0],
	&"pistol_tail_indoor": [&"smg_tail_indoor", 0.94, -10.5],
	&"pistol_tail_outdoor": [&"gun_tail_outdoor", 0.91, -9.5],
	&"carbine_dry": [&"carbine_dry", 1.0, -10.0],
	&"carbine_equip": [&"carbine_equip", 1.0, -6.0],
	&"carbine_mag_out": [&"smg_mag_out", 1.12, -1.0],
	&"carbine_mag_in": [&"carbine_mag_in", 1.0, -5.0],
	&"carbine_charge": [&"carbine_charge", 1.0, -5.0],
	&"carbine_tail_indoor": [&"ar_tail_indoor", 0.95, -8.5],
	&"dmr_dry": [&"dmr_dry", 1.0, -7.0],
	&"dmr_equip": [&"dmr_equip", 1.0, -5.0],
	&"dmr_mag_out": [&"ar_mag_out", 0.96, -1.0],
	&"dmr_mag_in": [&"dmr_mag_in", 1.0, -5.0],
	&"dmr_charge": [&"dmr_charge", 1.0, -6.0],
	&"dmr_tail_indoor": [&"sniper_tail_indoor", 0.99, -6.0],
	&"lmg_dry": [&"lmg_dry", 1.0, -11.5],
	&"lmg_equip": [&"lmg_equip", 1.0, -6.0],
	&"lmg_mag_out": [&"lmg_mag_out", 1.0, -6.0],
	&"lmg_mag_in": [&"lmg_mag_in", 1.0, -5.0],
	&"lmg_charge": [&"lmg_charge", 1.0, -5.5],
	&"lmg_tail_indoor": [&"ar_tail_indoor", 0.74, -12.0],
	# Midge 9: small and fast, with a hard crack and real pressure. Splitter 12: two short barrels, wide and hard. Ridgeback .45: deep crack, long wood and steel lever.
	&"midge_shot": [&"gun_midge", 1.0, 2.0],
	&"midge_dry": [&"midge_dry", 1.0, -6.0],
	&"midge_equip": [&"midge_equip", 1.0, -6.0],
	&"midge_mag_out": [&"midge_mag_out", 1.0, -5.5],
	&"midge_mag_in": [&"midge_mag_in", 1.0, -4.5],
	&"midge_charge": [&"midge_charge", 1.0, -5.0],
	&"midge_tail_indoor": [&"smg_tail_indoor", 0.99, -11.0],
	&"splitter_shot": [&"gun_splitter", 1.0, -1.25],
	&"splitter_dry": [&"shop_lever_dead", 1.16, -1.0],
	&"splitter_equip": [&"splitter_equip", 1.0, -7.0],
	&"splitter_reload_open": [&"splitter_reload_open", 1.0, -6.0],
	&"splitter_reload_insert": [&"splitter_reload_insert", 0.92, -1.0],
	&"splitter_reload_close": [&"splitter_reload_close", 1.0, -5.0],
	&"splitter_tail_indoor": [&"gun_tail_indoor", 0.85, -14.5],
	&"splitter_tail_outdoor": [&"gun_tail_outdoor", 0.74, -13.5],
	&"ridgeback_shot": [&"gun_ridgeback", 1.0, 1.5],
	&"ridgeback_dry": [&"ridgeback_dry", 1.0, -8.0],
	&"ridgeback_equip": [&"ridgeback_equip", 1.0, -6.5],
	&"ridgeback_lever": [&"ridgeback_lever", 1.0, -9.0],
	&"ridgeback_reload_open": [&"ridgeback_reload_open", 1.0, -8.0],
	&"ridgeback_reload_insert": [&"ridgeback_reload_insert", 1.0, -12.0],
	&"ridgeback_reload_close": [&"ridgeback_reload_close", 1.0, -7.0],
	&"ridgeback_tail_indoor": [&"sniper_tail_indoor", 0.9, -5.25],
	&"ridgeback_tail_outdoor": [&"gun_tail_outdoor", 0.73, -5.25],
	# Tacker N40: air instead of powder, so no room tail.
	&"tacker_dry": [&"tacker_dry", 1.0, -12.5],
	&"tacker_equip": [&"tacker_equip", 1.0, -8.0],
	&"tacker_mag_out": [&"tacker_mag_out", 1.0, -7.0],
	&"tacker_mag_in": [&"tacker_mag_in", 1.0, -6.0],
	&"tacker_charge": [&"tacker_charge", 1.0, -6.0],
	&"tacker_tail_indoor": [&"smg_tail_indoor", 1.1, -20.5],
	&"tacker_tail_outdoor": [&"gun_tail_outdoor", 1.01, -19.5],
}

static func _source(base: StringName) -> StringName:
	return PROFILES[base][0] if PROFILES.has(base) else base

static func _rate(base: StringName) -> float:
	return PROFILES[base][1] if PROFILES.has(base) else 1.0

static func _gain(base: StringName) -> float:
	if _zombie_kind.has(base):
		return ZOMBIE[_zombie_kind[base]].x + float(ZOMBIE_TRIM.get(base, 0.0))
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
	var gap := 200 if "_tail_" in String(base) else MIN_GAP_MS   # long room tails are limited, never the dry shots
	match base:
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
		&"@hurt_left", &"@hurt_right", &"@hurt_front", &"@hurt_back":
			gap = 180
		&"@kiln_arc_twitch", &"@kiln_fire_catch":
			gap = 160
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

## Radio calls of a man who has just been hit. He does not call on the radio, his voice comes from AudioDirector.
const WORDLESS: Array[StringName] = [&"enemy_callout_hurt", &"enemy_callout_man_down", &"enemy_callout_gore", &"enemy_callout_hazard"]

## True when the sound exists (lets callers fall back to another one).
static func exists(base: StringName) -> bool:
	return base in WORDLESS or variant_count(base) >= 0

static func stream_path(base: StringName, index: int) -> String:
	base = _source(base)
	var n := variant_count(base)
	return DIR + (String(base) if n <= 0 else "%s_%d" % [base, index]) + ".ogg"

static func load_stream(base: StringName, index := 1) -> AudioStream:
	return _load(stream_path(base, index)) if exists(base) else null

## Play `base` if it exists, else `fallback` (with its own base volume).
static func play_or(base: StringName, fallback: StringName, pitch_var := 0.05, db_offset := 0.0, from := 0.0) -> void:
	play(base if exists(base) else fallback, pitch_var, db_offset, from)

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

## from: seconds of the file that are left out.
static func play(base: StringName, pitch_var := 0.05, db_offset := 0.0, from := 0.0) -> void:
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
	if p == _own_shot:
		_own_shot = null                 # the pool has come round, this voice is something else now
	if base in GUN_SHOTS and base != &"explosion":
		var now := Time.get_ticks_msec()
		if _own_shot != null and _own_shot.playing:
			_own_shot.volume_db -= CHOKE_DB
		if now - _own_shot_ms < BURST_MS:
			p.volume_db += BURST_DB
		_own_shot = p
		_own_shot_ms = now
	p.play(from)
	plays += 1
	last_name = base

## An own shot is long: crack, pressure, the slap of the place. The next one turns it down (the engine ramps that over one mix step, about
## 10 ms), so every round of a burst stands alone and only the last one rings out in full. The first round of a burst hits hardest: behind it
## the others step back a little, or a long burst becomes a roar that covers the enemies.
const CHOKE_DB := 18.0
const OTHERS_DB := 5.0               ## guns of others, over their level until 0.4: the own ones have become bigger
const BURST_DB := -3.0
const BURST_MS := 165                ## slower than this are single shots
static var _own_shot_ms := -100000
static var _own_shot: AudioStreamPlayer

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
const CALLS := [&"enemy_callout", &"enemy_spotted", &"enemy_husk_alert", &"enemy_tyrant_alert", &"enemy_runner_alert", &"enemy_heavy_alert"]
const WINDUPS := [&"enemy_husk_windup", &"enemy_tyrant_windup", &"enemy_runner_windup", &"enemy_heavy_windup"]
const DETAILS := [&"shell_brass", &"shell_shotgun", &"gun_mech", &"gun_action_light", &"gun_action_medium", &"gun_action_heavy", &"gun_tail_outdoor", &"gun_tail_indoor",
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
	if _zombie_kind.has(base) or base == &"zombie_swipe_miss":
		return "undead"
	if base in [&"enemy_hurt", &"enemy_dying"]:
		return "hurt"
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
	if _zombie_kind.has(base):
		return ZOMBIE[_zombie_kind[base]].y
	if base in WINDUPS:
		return 16.0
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

## The body a dead one speaks with: runners are light, the biggest fifth of the walkers and the Tyrant are heavy. From his seed, so
## it is the same on both PCs of a match.
static func zombie_body(source: Node3D, role: StringName) -> StringName:
	if role == &"infected_runner":
		return &"light"
	var anim: Variant = source.get(&"anim")      # InfectedAnim, unnamed: this file loads before everything else
	return &"heavy" if role == &"infected_elite" or (anim is Object and anim.has_method(&"roll") and anim.roll(12) > 0.8) else &"normal"

## Own pitch of one creature, 0.94 to 1.06, the same on both PCs.
static func zombie_pitch(source: Node3D) -> float:
	var token: Variant = source.get(&"equipment_seed")
	return 0.94 + float(posmod(hash(token if token != null else source.get_instance_id()), 13)) * 0.01

## An alert is a bark from the throat, the wind-up a sharp hiss of breath that starts with the dodge window, even if a nearby
## creature just alerted in that sector. Who calls them and when: horde_voices.gd.
static func creature_warning(source: Node3D, at: Vector3, role: StringName, windup := true, voice: AudioStreamPlayer3D = null, db := 0.0) -> bool:
	var who := "tyrant" if role == &"infected_elite" else ({&"light": "runner", &"heavy": "heavy"}.get(zombie_body(source, role), "husk") as String)
	var cue := StringName("enemy_%s_%s" % [who, "windup" if windup else "alert"])
	return play_at(source, at, cue, &"", 0.02, db, zombie_pitch(source), voice)

const SURVIVAL_CUES := {
	&"forge_start": &"forge_start", &"forge_ready": &"forge_ready",
	&"forge_claim": &"forge_claim", &"forge_denied": &"forge_denied",
	&"opening": &"amb_outbreak", &"breach": &"enemy_breach", &"perk_drop": &"perk_drop",
	&"perk": &"perk_collect", &"buy": &"shop_purchase", &"denied": &"shop_denied", &"door": &"shop_door",
	&"shock_warning": &"enemy_shock_warning", &"shock_blast": &"enemy_shock_blast", &"max_ammo": &"max_ammo",
	&"ready": &"zom_job_new", &"job_new": &"zom_job_new", &"job_step": &"zom_job_new", &"job_done": &"zom_job_done", &"job_missed": &"zom_job_missed",
	&"breaker": &"zom_breaker", &"power_on": &"zom_power_on", &"dark_warn": &"zom_dark_start", &"dark_start": &"zom_dark_start", &"dark_end": &"zom_dark_end",
	&"gas_warn": &"zom_gas_warn", &"gas_hiss": &"zom_gas_hiss", &"gas_end": &"zom_gas_end", &"ignite": &"explosion",
	&"zip_start": &"zom_zip_start", &"zip_land": &"zom_zip_land", &"zip_ready": &"zom_zip_ready",
	&"swell": &"enemy_swell", &"burst": &"enemy_burst", &"howl": &"zombie_notice_light", &"scream": &"enemy_scream",
}
## Beside the signal `power` the surge steps back, the first dip of the lamps is softer than the blackout itself. dB.
const CUE_DB := {&"power_on": -3.0, &"dark_warn": -7.0, &"job_step": -5.0, &"howl": 6.0}
## News for everybody: from their direction, but never from further away than this, so that both players hear them in any zone. m.
const NEWS: Array[StringName] = [&"ready", &"job_new", &"job_step", &"job_done", &"job_missed", &"gas_warn", &"gas_end", &"dark_warn", &"dark_start", &"dark_end"]
const NEWS_NEAR := 7.0
static var _survival_names := SURVIVAL_CUES.values()

## The five signals of a run. Not at a place but everywhere, on their own player, so that gunfire cannot cut them off. dB.
const STINGS := {
	&"wave": [&"zombie_sting_start", -2.0], &"clear": [&"zombie_sting_end", -3.0], &"elite_wave": [&"zombie_sting_tyrant", -1.0],
	&"power": [&"zombie_sting_power", 0.0], &"over": [&"zombie_sting_over", -3.0],
}
static var _sting: AudioStreamPlayer
static var _sting_at := {}
static var stings := 0                ## tests

## The host's cue and the round change of the guest arrive one after the other: the same signal sounds once.
static func sting(event: StringName) -> bool:
	if shutting_down or not STINGS.has(event) or not _ensure_pool():
		return false
	var now := Time.get_ticks_msec()
	if now - int(_sting_at.get(event, -100000)) < 3000:
		return false
	var base: StringName = STINGS[event][0]
	var stream := load_stream(base, pick_index(base, randi()))
	if stream == null:
		return false
	_sting_at[event] = now
	if not is_instance_valid(_sting):
		_sting = AudioStreamPlayer.new()
		_sting.name = "Sting"
		_sting.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		_pool.add_child(_sting)           # behind the numbered voices of the pool
	_sting.stream = stream
	_sting.volume_db = STINGS[event][1]
	_sting.play()
	stings += 1
	last_name = base
	var director := _pool.get_node_or_null(^"/root/AudioDirector")
	if director != null and director.get(&"music") != null:
		director.music.duck(stream.get_length())
	return true

static func survival_cue(source: Node3D, at: Vector3, event: StringName) -> bool:
	if not is_instance_valid(source):
		return false
	if STINGS.has(event):
		return sting(event)
	if not SURVIVAL_CUES.has(event):
		return false
	if event in NEWS:
		var ear := source.get_viewport().get_camera_3d()
		if ear != null:
			at = ear.global_position + (at - ear.global_position).limit_length(NEWS_NEAR)
	var played := play_at(source, at, SURVIVAL_CUES[event], &"", 0.035, CUE_DB.get(event, 0.0))
	if played and event in [&"opening", &"door"]:
		play_at(source, at, &"amb_outbreak_echo", &"", 0.08)
	return played

## Creatures behind the listener: duller above this frequency by this much.
const BEHIND_HZ := 1400.0
const BEHIND_DB := -10.0

## Fixed one-shot sources. Obstruction sampled once per sound (never per frame): each wall lowers volume and the
## 3D low-pass cutoff. With `voice` the sound plays on that player instead of the shared pool, which hands out its slots again after
## less than a second in a fight. Gunshots beyond far_layer_distance add a delayed, dull tail (speed of sound) so distance reads.
static func play_at(source: Node3D, at: Vector3, base: StringName, fallback := &"", pitch_var := 0.05, db_offset := 0.0, pitch_mul := 1.0, voice: AudioStreamPlayer3D = null) -> bool:
	if shutting_down or not source.is_inside_tree() or base in WORDLESS:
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
	if group == "shot":
		db += OTHERS_DB
	if group != "":
		# Stereo panning alone cannot separate directly ahead from directly behind.
		var rear := clampf(local.normalized().z, 0.0, 1.0)
		db -= 2.5 * rear if group != "windup" else 0.0
		cutoff = minf(cutoff, lerpf(9000.0, 3000.0, rear))
		filter_db -= 18.0 * rear
		if rear > 0.0 and group in ["windup", "call", "undead"]:
			# The engine turns this filter up with the distance only: at arm's length, where it matters most, behind sounded like in front.
			# Undo that, and start lower, where these throats have their body.
			var loud := db_to_linear(minf(db + linear_to_db(5.5 / maxf(dist, 0.1)), minf(db, 0.0))) * maxf(0.0, 1.0 - dist / _range_m(base))
			cutoff = minf(cutoff, lerpf(9000.0, BEHIND_HZ, rear))
			filter_db = minf(filter_db, BEHIND_DB * rear / clampf(1.0 - loud, 0.05, 1.0))
		if dist < 18.0 and walls == 0 and (group == "shot" or String(base).begins_with("enemy_")):
			_last_threat_ms = Time.get_ticks_msec()
	var priority := group in ["shot", "windup", "grenade", "enemy_shock_warning", "enemy_shock_blast"]
	if not _voice(room, at, stream, base, db, cutoff, filter_db, pitch_var, priority, pitch_mul, voice):
		return false
	if listener and base in GUN_SHOTS:
		if dist > t.far_layer_distance:
			far_layers += 1
			var delay := minf(dist / t.speed_of_sound, 1.5)
			var tail_db := db + t.far_layer_db
			var room_ref: WeakRef = weakref(room)
			source.get_tree().create_timer(delay).timeout.connect(func() -> void:
				var space := room_ref.get_ref() as Node
				if not shutting_down and space and space.is_inside_tree():
					_voice(space, at, stream, base, tail_db, t.far_layer_cutoff_hz, -18.0, pitch_var * 2.0, false, 0.92))
	return true

## A running sound on something that moves. The caller moves it, sets its level and frees it.
static func loop_at(parent: Node3D, base: StringName, pitch := 1.0) -> AudioStreamPlayer3D:
	var stream := load_stream(base) if not shutting_down and parent.is_inside_tree() else null
	if stream == null:
		return null
	stream = stream.duplicate()
	if "loop" in stream:
		stream.set("loop", true)
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = _bus(base)
	p.unit_size = 5.5
	p.max_distance = 30.0
	p.max_db = 0.0
	p.volume_db = _gain(base)
	p.pitch_scale = pitch
	parent.add_child(p)
	p.play(randf() * stream.get_length())
	return p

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

static func _voice(room: Node, at: Vector3, stream: AudioStream, base: StringName, db: float, cutoff: float, filter_db: float, pitch_var: float, shot: bool, pitch_mul := 1.0, own: AudioStreamPlayer3D = null) -> bool:
	var p := own
	if p == null:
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
		p = _spatial.get_child(slot) as AudioStreamPlayer3D
	p.stop()
	p.bus = _bus(base)
	# Cap close-range gain so proximity cannot undo wall and rear attenuation.
	var directional := _cue_group(base) != ""
	p.unit_size = 5.5 if directional else 8.0
	p.max_distance = _range_m(base)
	p.max_db = minf(0.0, db) if directional or base == &"explosion" else (clampf(db, 0.0, 8.0) if String(base).begins_with("impact_") else 0.0)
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
