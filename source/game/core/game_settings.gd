extends Node
## Autoload "GameSettings": typed settings store, persistence (user://settings.cfg), apply-on-boot, keybind save/restore.
## API kept from the stub: get_value(key) + changed(key). Test instances may be created with .new() (not in tree)
## and pointed at another path via `path`.

signal changed(key: StringName)

const SafeConfig := preload("res://game/core/safe_config.gd")
const SETTINGS_PATH := "user://settings.cfg"
## v1 = original file (default 1280x720 windowed). v2 = native resolution + borderless default.
## v3 = separate camera-effect sliders, graphics presets, crosshair editor, HUD/accessibility, per-group volumes, hints.
## The removed `dive` action is dropped from saved bindings (Keybinds ignores actions that no longer exist).
## v4 = master volume default 0.8 -> 0.35 (old default far too loud); a saved 0.8 is rescaled once. Pad options added.
## v5 = selectable stick response, radial deadzone and a controller ADS multiplier independent of the mouse.
const SETTINGS_VERSION := 5
const DEFAULTS := {
	&"difficulty_density": 1.0,
	&"difficulty_accuracy": 1.0,
	&"difficulty_speed": 1.0,
	&"difficulty_aggression": 1.0,
	&"difficulty_damage": 1.0,
	&"difficulty_regen": 1.0,
	&"difficulty_ammo": 1.0,
	# mouse / camera
	&"sensitivity": 0.7,        ## multiplier on RAD_PER_PIXEL
	&"ads_sensitivity": 0.8,    ## mouse ADS multiplier
	&"scope_sensitivity": 1.0,
	&"pad_scope_sensitivity": 1.0,
	&"pad_vibration": 0.0,
	&"unbuffered_mouse": false,
	&"invert_y": false,
	&"fov": 90.0,               ## horizontal degrees
	&"viewmodel_fov": 70.0,     ## weapon model FOV
	&"motion_scale": 1.0,       ## master multiplier for all camera/viewmodel motion below
	&"bob_scale": 1.0,          ## head bob + viewmodel bob (x motion_scale)
	&"tilt_scale": 1.0,         ## slide / wallrun / strafe camera roll (x motion_scale)
	&"shake_scale": 1.0,        ## screen shake from impacts and explosions (x motion_scale)
	&"fov_kick_scale": 1.0,     ## FOV kick while sprinting / speeding (x motion_scale)
	&"kill_freeze": true,       ## stop moment on the own death and on special kills (fx/juice_stop.gd, x motion_scale)
	&"speed_fov": true,         ## FOV kick with speed on/off
	&"hazard_magnet": 2,        ## 0 off, 1 low, 2 normal, 3 high: kicked and hooked enemies curve into nearby hazards
	&"hook_assist": 2,          ## 0 off, 1 low, 2 normal, 3 high: the hook grabs what the crosshair just missed
	&"aim_assist": false,       ## gameplay: gentle pull toward targets near the crosshair (off by default)
	&"aim_assist_strength": 0.35,  ## 0..1
	&"pad_curve_mode": 0,       ## 0 Standard (exponential with edge boost), 1 Linear (direct)
	&"pad_sensitivity": 1.0,    ## gamepad look speed multiplier
	&"pad_ads_sensitivity": 0.8,
	&"pad_deadzone": 0.14,      ## right stick, radial
	&"pad_move_deadzone": 0.2,  ## movement vector, matches the original InputMap
	&"aim_assist_pad": true,    ## aim assist applies to gamepad input (mouse aim assist stays off by default)
	# input modes: toggle = press to latch, off = hold
	&"sprint_toggle": true,
	&"ads_toggle": false,
	&"crouch_toggle": true,
	&"hook_hold_toggle": false,   # hold on the hook: false = as long as the key is down, true = until the next press
	&"auto_sprint": false,      ## sprint whenever moving forward without holding the key
	# crosshair editor
	&"crosshair_style": 0,      ## 0 cross, 1 dot, 2 circle, 3 T, 4 cross + dot, 5 off
	&"crosshair_size": 8.0,
	&"crosshair_gap": 4.0,
	&"crosshair_thickness": 2.0,
	&"crosshair_opacity": 1.0,
	&"crosshair_outline": true,
	&"crosshair_color": Color(1, 1, 1, 0.9),
	# hitmarker
	&"hitmarker": true,
	&"hitmarker_size": 1.0,
	&"hitmarker_opacity": 1.0,
	&"hitmarker_kill_color": true,   ## head = orange, kill = red; off = always white
	# HUD / accessibility
	&"hud_scale": 1.0,
	&"flash_reduction": false,  ## no low-HP pulse, weaker muzzle flash / hit flashes (fx honours this)
	&"colorblind": 0,           ## 0 off, 1 deuteranopia, 2 protanopia, 3 tritanopia (fx shader hook)
	&"name_tags": true,         ## online partner: name above the head, arrow off-screen (the revive marker always shows)
	&"name_tag_size": 1.0,
	&"hints": true,             ## first-minute contextual hints
	&"hints_seen": 0,           ## bitmask of hints already shown
	&"kill_feed": true,         ## top-right list of recent kills
	&"damage_indicator": true,  ## red arcs around the crosshair pointing at whoever hit you
	&"zombie_minimap": true,    ## Zombie: minimap with zombies, doors and partner, top-left
	&"fps_counter": false,      ## small frame-rate readout, top-left
	# audio
	&"vol_master": 0.35,        ## linear -> dB (0.35 = -9 dB); old default 0.8 migrated in v4
	&"vol_weapons": 1.0,
	&"vol_enemies": 1.0,
	&"vol_ambience": 1.0,
	&"background_audio": false,
	&"mono_audio": false,
	&"vol_sfx": 0.8,
	&"vol_ui": 1.0,
	&"vol_music": 0.8,
	&"night_mode": false,       ## compressor on the master bus: quiet sounds louder, loud ones tamed
	# video
	&"window_mode": 1,          ## DisplayApplier.WindowMode; default borderless fullscreen
	&"monitor": 0,
	&"resolution": Vector2i.ZERO, ## ZERO = native desktop resolution of the chosen monitor (get_value resolves it)
	&"render_scale": 1.0,
	&"post_processing": true,
	&"fps_cap": 0,              ## 0 = unlimited
	&"vsync": false,
	# graphics (fx reads the gfx_* keys)
	&"gfx_preset": 1,           ## 0 Low, 1 Medium, 2 High, 3 Custom, 4 Ultra, 5 Competitive, 6 Laptop
	&"gfx_renderer": 0,         ## 0 automatic, 1 full (Forward+), 2 light (Mobile). Not part of a preset, takes effect at the next start
	&"speed_offer": 0,          ## asked once whether a lighter preset is wanted (settings/speed_watch.gd): 0 not yet, 1 switched, 2 kept
	&"gfx_shadows": 2,          ## 0 off .. 3 high
	&"gfx_ssr": false,
	&"gfx_ssao": true,
	&"gfx_ssil": false,
	&"gfx_volfog": true,
	&"gfx_particles": 0.75,     ## particle density 0.25..1
	&"gfx_decals": 128,         ## decal budget
	&"gfx_bloom": true,
	&"gfx_motion_blur": false,
	&"gfx_sharpen": 0.3,        ## 0..1
	&"gfx_aa": 2,               ## 0 off, 1 FXAA, 2 TAA, 3 FSR 2 native AA, 4 SMAA
	&"gfx_reflections": false, ## reflection probes
	&"gfx_contact_shadows": false,
	&"gfx_figure_shadows": false, ## with gfx_shadows off: only people and infected cast a simple shadow
	&"gfx_grain": 0.03,         ## film grain 0..0.1
	&"gfx_screen_fx": true,     ## fullscreen hit pulse / vignette / aberration shader
	# viewport-level image quality (DisplayApplier.apply_render)
	&"gfx_upscaler": 0,         ## 0 off (bilinear when render_scale < 1), 1 AMD FSR 1.0, 2 AMD FSR 2.2
	&"gfx_msaa": 0,             ## 0 off, 1 2x, 2 4x, 3 8x (geometry edges; stacks with FXAA/SMAA/TAA)
	&"gfx_anisotropy": 3,       ## 0 off, 1 2x, 2 4x, 3 8x, 4 16x
	&"gfx_lod_bias": 1.0,       ## mesh LOD threshold multiplier: lower = more detail far away
	&"gfx_texture_quality": 2,  ## 0 low, 1 medium, 2 high (mipmap bias)
	# render-side keys read by fx (FxQuality / PostFx); defaults = Medium
	&"gfx_sdfgi": false,        ## real-time global illumination
	&"gfx_motion_blur_strength": 0.5,
	&"gfx_dof": false,          ## depth of field while aiming / far blur
	&"gfx_shadow_distance": 120.0, &"gfx_view_distance": 400.0,
	&"gfx_fog_quality": 1,      ## 0..2
	&"gfx_ssao_quality": 1,     ## 0..3
	&"gfx_ssr_quality": 1,      ## 0..3
	&"gfx_chromatic": 0.5,
	&"gfx_vignette": 0.5,
	&"gfx_light_shafts": true,
	&"gfx_brightness": 0.0,     ## -0.5..0.5 (calibration, not part of presets)
	&"gfx_gamma": 1.0,          ## 0.8..1.2 (calibration, not part of presets)
	# Local visual preferences, independent of graphics presets.
	&"gore": 1.0,
	&"gore_pro_max": true,
}
const RANGES := {
	&"difficulty_density": Vector2(0.5, 1.5),
	&"difficulty_accuracy": Vector2(0.5, 1.5),
	&"difficulty_speed": Vector2(0.75, 1.25),
	&"difficulty_aggression": Vector2(0.5, 1.5),
	&"difficulty_damage": Vector2(0.5, 1.5),
	&"difficulty_regen": Vector2(0.5, 1.5),
	&"difficulty_ammo": Vector2(0.5, 1.5),
	&"sensitivity": Vector2(0.05, 5.0), &"ads_sensitivity": Vector2(0.1, 2.0), &"fov": Vector2(60.0, 120.0),
	&"scope_sensitivity": Vector2(0.1, 2.0), &"pad_scope_sensitivity": Vector2(0.1, 2.0), &"pad_vibration": Vector2(0.0, 1.0),
	&"viewmodel_fov": Vector2(40.0, 100.0), &"aim_assist_strength": Vector2(0.0, 1.0), &"motion_scale": Vector2(0.0, 1.0),
	&"hazard_magnet": Vector2(0, 3), &"hook_assist": Vector2(0, 3), &"pad_curve_mode": Vector2(0, 1), &"pad_sensitivity": Vector2(0.2, 3.0),
	&"pad_ads_sensitivity": Vector2(0.1, 2.0), &"pad_deadzone": Vector2(0.0, 0.5), &"pad_move_deadzone": Vector2(0.0, 0.5),
	&"bob_scale": Vector2(0.0, 1.0), &"tilt_scale": Vector2(0.0, 1.0), &"shake_scale": Vector2(0.0, 1.0), &"fov_kick_scale": Vector2(0.0, 1.0),
	&"crosshair_style": Vector2(0, CrosshairPainter.Style.OFF), &"crosshair_size": Vector2(1.0, 40.0), &"crosshair_gap": Vector2(0.0, 24.0),
	&"crosshair_thickness": Vector2(1.0, 8.0), &"crosshair_opacity": Vector2(0.1, 1.0),
	&"hitmarker_size": Vector2(0.5, 2.0), &"hitmarker_opacity": Vector2(0.1, 1.0), &"hud_scale": Vector2(0.7, 1.6),
	&"name_tag_size": Vector2(0.8, 1.4),
	&"colorblind": Vector2(0, 3), &"hints_seen": Vector2(0, 65535),
	&"vol_master": Vector2(0.0, 1.0), &"vol_weapons": Vector2(0.0, 1.0), &"vol_enemies": Vector2(0.0, 1.0), &"vol_sfx": Vector2(0.0, 1.0),
	&"vol_ui": Vector2(0.0, 1.0), &"vol_music": Vector2(0.0, 1.0), &"vol_ambience": Vector2(0.0, 1.0),
	&"render_scale": Vector2(0.25, 1.0), &"gore": Vector2(0.0, 1.0), &"window_mode": Vector2(0, 2), &"monitor": Vector2(0, 16),
	&"gfx_preset": Vector2(0, 6), &"speed_offer": Vector2(0, 2), &"gfx_renderer": Vector2(0, 2), &"gfx_shadows": Vector2(0, 3), &"gfx_particles": Vector2(0.25, 1.0), &"gfx_decals": Vector2(0, 512),
	&"gfx_sharpen": Vector2(0.0, 1.0), &"gfx_aa": Vector2(0, 4), &"gfx_grain": Vector2(0.0, 0.1),
	&"gfx_upscaler": Vector2(0, 2), &"gfx_msaa": Vector2(0, 3), &"gfx_anisotropy": Vector2(0, 4), &"gfx_lod_bias": Vector2(0.5, 2.0),
	&"gfx_texture_quality": Vector2(0, 2), &"gfx_motion_blur_strength": Vector2(0.0, 1.0), &"gfx_shadow_distance": Vector2(30.0, 250.0), &"gfx_view_distance": Vector2(160.0, 640.0),
	&"gfx_fog_quality": Vector2(0, 2), &"gfx_ssao_quality": Vector2(0, 3), &"gfx_ssr_quality": Vector2(0, 3),
	&"gfx_chromatic": Vector2(0.0, 1.0), &"gfx_vignette": Vector2(0.0, 1.0), &"gfx_brightness": Vector2(-0.5, 0.5), &"gfx_gamma": Vector2(0.8, 1.2),
}
const DISPLAY_KEYS: Array[StringName] = [&"window_mode", &"monitor", &"resolution", &"vsync"]
const RISKY_KEYS: Array[StringName] = [&"window_mode", &"monitor", &"resolution"]
## Keys that make up a graphics preset. Changing one by hand switches the preset to Custom.
const GFX_KEYS: Array[StringName] = [&"gfx_shadows", &"gfx_figure_shadows", &"gfx_ssr", &"gfx_ssao", &"gfx_ssil", &"gfx_volfog", &"gfx_particles", &"gfx_decals", &"gfx_bloom", &"gfx_motion_blur", &"gfx_sharpen", &"gfx_aa", &"gfx_reflections", &"gfx_contact_shadows", &"gfx_grain", &"gfx_screen_fx", &"render_scale", &"gfx_upscaler", &"gfx_msaa", &"gfx_anisotropy", &"gfx_lod_bias", &"gfx_texture_quality", &"gfx_sdfgi", &"gfx_motion_blur_strength", &"gfx_dof", &"gfx_shadow_distance", &"gfx_view_distance", &"gfx_fog_quality", &"gfx_ssao_quality", &"gfx_ssr_quality", &"gfx_chromatic", &"gfx_vignette", &"gfx_light_shafts"]
## Preset ids are stable (saved files keep them); PRESET_ORDER is the order the menu lists them in.
const PRESET_NAMES: Array[String] = ["Low", "Medium", "High", "Custom", "Ultra", "Competitive", "Laptop"]
const PRESET_ORDER: Array[int] = [5, 6, 0, 1, 2, 4, 3]
const CUSTOM_PRESET := 3
const LAPTOP_PRESET := 6
const LAPTOP_LINES := 540.0    ## height of the 3D picture on the Laptop preset, whatever the screen has. The menus stay sharp
## High and Ultra leave out SSIL, SSR and the far blur: a blind judge found the picture without them equal or better, and they cost
## over 2 ms of the graphics card at 1440p. Whoever wants them switches them on in the options.
const PRESETS := {
	6: {&"gfx_shadows": 0, &"gfx_figure_shadows": true, &"gfx_ssr": false, &"gfx_ssao": false, &"gfx_ssil": false, &"gfx_volfog": false,
		&"gfx_particles": 0.25, &"gfx_decals": 16, &"gfx_bloom": false, &"gfx_motion_blur": false,
		&"gfx_sharpen": 0.0, &"gfx_aa": 1, &"gfx_reflections": false, &"gfx_contact_shadows": false,
		&"gfx_grain": 0.0, &"gfx_screen_fx": false, &"render_scale": 0.75, &"gfx_upscaler": 0, &"gfx_msaa": 0,
		&"gfx_anisotropy": 0, &"gfx_lod_bias": 2.0, &"gfx_texture_quality": 0, &"gfx_sdfgi": false,
		&"gfx_motion_blur_strength": 0.0, &"gfx_dof": false, &"gfx_shadow_distance": 30.0, &"gfx_view_distance": 160.0, &"gfx_fog_quality": 0,
		&"gfx_ssao_quality": 0, &"gfx_ssr_quality": 0, &"gfx_chromatic": 0.0, &"gfx_vignette": 0.0, &"gfx_light_shafts": false},
	0: {&"gfx_shadows": 1, &"gfx_figure_shadows": false, &"gfx_ssr": false, &"gfx_ssao": false, &"gfx_ssil": false, &"gfx_volfog": false, &"gfx_particles": 0.5, &"gfx_decals": 64, &"gfx_bloom": true, &"gfx_motion_blur": false, &"gfx_sharpen": 0.4, &"gfx_aa": 1, &"gfx_reflections": false, &"gfx_contact_shadows": false, &"gfx_grain": 0.02, &"gfx_screen_fx": true, &"render_scale": 0.75, &"gfx_upscaler": 0, &"gfx_msaa": 0, &"gfx_anisotropy": 2, &"gfx_lod_bias": 2.0, &"gfx_texture_quality": 1, &"gfx_sdfgi": false, &"gfx_motion_blur_strength": 0.5, &"gfx_dof": false, &"gfx_shadow_distance": 45.0, &"gfx_view_distance": 200.0, &"gfx_fog_quality": 0, &"gfx_ssao_quality": 0, &"gfx_ssr_quality": 0, &"gfx_chromatic": 0.5, &"gfx_vignette": 0.5, &"gfx_light_shafts": false},
	1: {&"gfx_shadows": 2, &"gfx_figure_shadows": false, &"gfx_ssr": false, &"gfx_ssao": true, &"gfx_ssil": false, &"gfx_volfog": true, &"gfx_particles": 0.75, &"gfx_decals": 128, &"gfx_bloom": true, &"gfx_motion_blur": false, &"gfx_sharpen": 0.3, &"gfx_aa": 2, &"gfx_reflections": false, &"gfx_contact_shadows": false, &"gfx_grain": 0.03, &"gfx_screen_fx": true, &"render_scale": 1.0, &"gfx_upscaler": 0, &"gfx_msaa": 0, &"gfx_anisotropy": 3, &"gfx_lod_bias": 1.0, &"gfx_texture_quality": 2, &"gfx_sdfgi": false, &"gfx_motion_blur_strength": 0.5, &"gfx_dof": false, &"gfx_shadow_distance": 120.0, &"gfx_view_distance": 400.0, &"gfx_fog_quality": 1, &"gfx_ssao_quality": 1, &"gfx_ssr_quality": 1, &"gfx_chromatic": 0.5, &"gfx_vignette": 0.5, &"gfx_light_shafts": true},
	2: {&"gfx_shadows": 3, &"gfx_figure_shadows": false, &"gfx_ssr": false, &"gfx_ssao": true, &"gfx_ssil": false, &"gfx_volfog": true, &"gfx_particles": 1.0, &"gfx_decals": 256, &"gfx_bloom": true, &"gfx_motion_blur": false, &"gfx_sharpen": 0.3, &"gfx_aa": 2, &"gfx_reflections": true, &"gfx_contact_shadows": true, &"gfx_grain": 0.03, &"gfx_screen_fx": true, &"render_scale": 1.0, &"gfx_upscaler": 0, &"gfx_msaa": 0, &"gfx_anisotropy": 4, &"gfx_lod_bias": 1.0, &"gfx_texture_quality": 2, &"gfx_sdfgi": false, &"gfx_motion_blur_strength": 0.5, &"gfx_dof": false, &"gfx_shadow_distance": 160.0, &"gfx_view_distance": 500.0, &"gfx_fog_quality": 1, &"gfx_ssao_quality": 2, &"gfx_ssr_quality": 2, &"gfx_chromatic": 0.5, &"gfx_vignette": 0.5, &"gfx_light_shafts": true},
	4: {&"gfx_shadows": 3, &"gfx_figure_shadows": false, &"gfx_ssr": false, &"gfx_ssao": true, &"gfx_ssil": false, &"gfx_volfog": true, &"gfx_particles": 1.0, &"gfx_decals": 384, &"gfx_bloom": true, &"gfx_motion_blur": false, &"gfx_sharpen": 0.3, &"gfx_aa": 2, &"gfx_reflections": true, &"gfx_contact_shadows": true, &"gfx_grain": 0.03, &"gfx_screen_fx": true, &"render_scale": 1.0, &"gfx_upscaler": 0, &"gfx_msaa": 0, &"gfx_anisotropy": 4, &"gfx_lod_bias": 0.75, &"gfx_texture_quality": 2, &"gfx_sdfgi": true, &"gfx_motion_blur_strength": 0.5, &"gfx_dof": false, &"gfx_shadow_distance": 200.0, &"gfx_view_distance": 640.0, &"gfx_fog_quality": 1, &"gfx_ssao_quality": 3, &"gfx_ssr_quality": 3, &"gfx_chromatic": 0.5, &"gfx_vignette": 0.5, &"gfx_light_shafts": true},
	5: {&"gfx_shadows": 0, &"gfx_figure_shadows": true, &"gfx_ssr": false, &"gfx_ssao": false, &"gfx_ssil": false, &"gfx_volfog": false, &"gfx_particles": 0.35, &"gfx_decals": 48, &"gfx_bloom": false, &"gfx_motion_blur": false, &"gfx_sharpen": 0.5, &"gfx_aa": 1, &"gfx_reflections": false, &"gfx_contact_shadows": false, &"gfx_grain": 0.0, &"gfx_screen_fx": false, &"render_scale": 1.0, &"gfx_upscaler": 0, &"gfx_msaa": 0, &"gfx_anisotropy": 4, &"gfx_lod_bias": 1.25, &"gfx_texture_quality": 2, &"gfx_sdfgi": false, &"gfx_motion_blur_strength": 0.5, &"gfx_dof": false, &"gfx_shadow_distance": 50.0, &"gfx_view_distance": 260.0, &"gfx_fog_quality": 0, &"gfx_ssao_quality": 0, &"gfx_ssr_quality": 0, &"gfx_chromatic": 0.0, &"gfx_vignette": 0.0, &"gfx_light_shafts": false},
}
## Reset-per-category groups (Options tabs).
const CATEGORIES := {
	&"difficulty": [&"difficulty_density", &"difficulty_accuracy", &"difficulty_speed", &"difficulty_aggression",
		&"difficulty_damage", &"difficulty_regen", &"difficulty_ammo"],
	&"controls": [&"sprint_toggle", &"ads_toggle", &"crouch_toggle", &"hook_hold_toggle", &"auto_sprint", &"hazard_magnet", &"hook_assist", &"hints"],
	&"camera": [&"sensitivity", &"ads_sensitivity", &"invert_y", &"fov", &"viewmodel_fov", &"motion_scale", &"bob_scale", &"tilt_scale",
		&"scope_sensitivity", &"pad_scope_sensitivity", &"pad_vibration", &"unbuffered_mouse",
		&"shake_scale", &"fov_kick_scale", &"kill_freeze", &"speed_fov", &"aim_assist", &"aim_assist_strength", &"pad_curve_mode",
		&"pad_sensitivity", &"pad_ads_sensitivity", &"pad_deadzone", &"pad_move_deadzone", &"aim_assist_pad"],
	&"hud": [&"crosshair_style", &"crosshair_size", &"crosshair_gap", &"crosshair_thickness", &"crosshair_opacity", &"crosshair_outline",
		&"name_tags", &"name_tag_size",
		&"crosshair_color", &"hitmarker", &"hitmarker_size", &"hitmarker_opacity", &"hitmarker_kill_color", &"hud_scale",
		&"flash_reduction", &"colorblind", &"gore", &"gore_pro_max", &"kill_feed", &"damage_indicator", &"zombie_minimap", &"fps_counter"],
	&"video": [&"window_mode", &"monitor", &"resolution", &"post_processing", &"fps_cap", &"vsync"],
	&"graphics": [&"gfx_preset", &"gfx_renderer", &"gfx_shadows", &"gfx_figure_shadows", &"gfx_ssr", &"gfx_ssao", &"gfx_ssil", &"gfx_volfog", &"gfx_particles", &"gfx_decals",
		&"gfx_bloom", &"gfx_motion_blur", &"gfx_sharpen", &"gfx_aa", &"gfx_reflections", &"gfx_contact_shadows", &"gfx_grain", &"gfx_screen_fx",
		&"render_scale", &"gfx_upscaler", &"gfx_msaa", &"gfx_anisotropy", &"gfx_lod_bias", &"gfx_texture_quality", &"gfx_sdfgi",
		&"gfx_motion_blur_strength", &"gfx_dof", &"gfx_shadow_distance", &"gfx_view_distance", &"gfx_fog_quality", &"gfx_ssao_quality", &"gfx_ssr_quality",
		&"gfx_chromatic", &"gfx_vignette", &"gfx_light_shafts", &"gfx_brightness", &"gfx_gamma"],
	&"audio": [&"vol_master", &"vol_weapons", &"vol_enemies", &"vol_sfx", &"vol_ambience", &"vol_ui", &"vol_music", &"night_mode", &"background_audio", &"mono_audio"],
}

const DIFFICULTY_NAMES := ["Relaxed", "Standard", "Veteran", "Custom"]
## Same order as CATEGORIES.difficulty. Custom is derived from the values so edits and reloads stay in sync.
const DIFFICULTY_PRESETS := [
	[0.75, 0.75, 0.90, 0.80, 0.75, 1.25, 1.25],
	[1.00, 1.00, 1.00, 1.00, 1.00, 1.00, 1.00],
	[1.25, 1.15, 1.10, 1.20, 1.25, 0.85, 0.80],
]

var path := SETTINGS_PATH
var _values: Dictionary = DEFAULTS.duplicate()
var _toggle: ToggleState
var _bulk := false   ## true while presets / resets write many keys (no auto switch to Custom)
var _saved_display := {}

func laptop_session() -> bool:
	return not _saved_display.is_empty()

## Applied before the first window change. Keep the saved native-resolution
## sentinel intact even when another option triggers a save during the session.
func start_laptop_session() -> void:
	if laptop_session():
		return
	for key in CATEGORIES.graphics + CATEGORIES.video:
		_saved_display[key] = _values[key]
	for key in PRESETS[6]:
		_values[key] = PRESETS[6][key]
	_values[&"gfx_preset"] = 6
	_values[&"resolution"] = Vector2i(1280, 720)

## Starting point on integrated graphics: the Laptop preset.
func use_light_defaults(screen: Vector2i) -> void:
	for key in PRESETS[LAPTOP_PRESET]:
		_values[key] = PRESETS[LAPTOP_PRESET][key]
	_values[&"gfx_preset"] = LAPTOP_PRESET
	_values[&"render_scale"] = laptop_scale(screen)

static func laptop_scale(screen: Vector2i) -> float:
	return clampf(snappedf(LAPTOP_LINES / maxf(screen.y, 1.0), 0.05), 0.25, PRESETS[LAPTOP_PRESET][&"render_scale"])

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_toggle = ToggleState.new()
	_toggle.settings = self
	add_child(_toggle)
	DisplayApplier.ensure_buses()
	var first_start := not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak")
	load_settings()
	if first_start and DisplayApplier.weak_gpu():
		use_light_defaults(get_value(&"resolution"))
		save_settings()
	if _restart_light():
		return
	if OS.get_cmdline_user_args().has("--laptop") or OS.get_cmdline_args().has("--laptop"):
		start_laptop_session()
	apply_all()
	if DisplayServer.get_name() != "headless":
		add_child(load("res://game/settings/speed_watch.gd").new())

const LIGHT_START := "--light-start"

## Integrated graphics get the light renderer, but the engine opens a renderer before it can know the card. So the first start
## begins a second time, before anything is on the screen, and never twice.
func _restart_light() -> bool:
	DisplayApplier.store_renderer(int(_values[&"gfx_renderer"]))
	var given := OS.get_cmdline_user_args()
	if not DisplayApplier.light_is_new or DisplayApplier.compatibility() or DisplayApplier.mobile() or given.has(LIGHT_START):
		return false
	print("[settings] integrated graphics, starting again with the light renderer")
	OS.set_restart_on_exit(true, OS.get_cmdline_args() + PackedStringArray(["--"]) + given + PackedStringArray([LIGHT_START]))
	get_tree().quit()
	return true

func get_value(key: StringName) -> Variant:
	var v: Variant = _values.get(key, DEFAULTS.get(key))
	if key == &"resolution" and v == Vector2i.ZERO:
		return DisplayApplier.native_size(int(_values.get(&"monitor", 0)))
	return DisplayApplier.effective(key, v)

## Capture the actual preferences, including native resolution and effects
## temporarily unavailable on the active renderer. Never replace the separate
## desktop profile retained by a laptop session.
func options_snapshot() -> Dictionary:
	return {"values": _values.duplicate(true), "bindings": Keybinds.serialize()}

## Only the display is staged. Timeout cancels the entire undo, including
## non-display changes and bindings which haven't been touched yet.
func preview_options_display(snapshot: Dictionary) -> Dictionary:
	var before := {}
	var preview := {}
	for key in RISKY_KEYS:
		if _values[key] != snapshot["values"][key]:
			before[key] = _values[key]
			preview[key] = snapshot["values"][key]
	restore_option_values(preview)
	return before

func restore_options(snapshot: Dictionary) -> void:
	if Keybinds.serialize() != snapshot.bindings:
		Keybinds.deserialize(snapshot.bindings)
	restore_option_values(snapshot["values"])

## Only accepts in-memory snapshots from this visit. Install the entire set
## before notifying listeners, so a preset never briefly becomes Custom and
## the window only changes once for a multi-key display rollback.
func restore_option_values(previous: Dictionary) -> void:
	var keys: Array[StringName] = []
	for key in previous:
		if _values[key] != previous[key]:
			_values[key] = previous[key]
			keys.append(key)
	var applied_display := false
	for key in keys:
		if key not in DISPLAY_KEYS or not applied_display:
			_apply_key(key)
		if key in DISPLAY_KEYS:
			applied_display = true
		changed.emit(key)

## persist=false for pending risky display changes (confirm dialog saves or reverts).
func set_value(key: StringName, value: Variant, persist := true) -> void:
	value = _sanitize(key, value)
	if _values.get(key) == value:
		return
	_values[key] = value
	_apply_key(key)
	changed.emit(key)
	if not _bulk and key in GFX_KEYS and int(_values.get(&"gfx_preset", 1)) != CUSTOM_PRESET:
		set_value(&"gfx_preset", CUSTOM_PRESET, false)
	if persist:
		save_settings()

func _sanitize(key: StringName, value: Variant) -> Variant:
	var def: Variant = DEFAULTS.get(key)
	if def == null:
		return value
	if def is float:
		value = float(value)
		if not is_finite(value):
			return def
	elif def is int:
		value = int(value)
	if RANGES.has(key):
		var r: Vector2 = RANGES[key]
		value = clampf(float(value), r.x, r.y) if def is float else clampi(int(value), int(r.x), int(r.y))
	if key == &"fps_cap" and not int(value) in DisplayApplier.FPS_CAPS:
		value = def
	if key == &"resolution":
		var v: Vector2i = value
		if v == Vector2i.ZERO:
			return v
		value = Vector2i(clampi(v.x, 640, 7680), clampi(v.y, 360, 4320))
	return value

## Id 3 (Custom) only marks the state. All other IDs apply their rendering settings.
func apply_preset(id: int, persist := true) -> void:
	id = clampi(id, 0, PRESET_NAMES.size() - 1)
	if PRESETS.has(id):
		_bulk = true
		for k in PRESETS[id]:
			set_value(k, PRESETS[id][k], false)
		if id == LAPTOP_PRESET:
			set_value(&"render_scale", laptop_scale(get_value(&"resolution")), false)
		_bulk = false
	set_value(&"gfx_preset", id, false)
	if persist:
		save_settings()

func difficulty_preset() -> int:
	for id in DIFFICULTY_PRESETS.size():
		var matches := true
		for i in CATEGORIES.difficulty.size():
			if not is_equal_approx(_values[CATEGORIES.difficulty[i]], DIFFICULTY_PRESETS[id][i]):
				matches = false
				break
		if matches:
			return id
	return DIFFICULTY_NAMES.size() - 1

func apply_difficulty(id: int, persist := true) -> void:
	if id < 0 or id >= DIFFICULTY_PRESETS.size():
		return
	for i in CATEGORIES.difficulty.size():
		set_value(CATEGORIES.difficulty[i], DIFFICULTY_PRESETS[id][i], false)
	if persist:
		save_settings()

## Resets every key of one category (see CATEGORIES). Keybinds are a separate reset (Keybinds.reset_all).
func reset_category(cat: StringName, persist := true) -> void:
	_bulk = true
	for k in CATEGORIES.get(cat, []):
		set_value(k, DEFAULTS[k], false)
	_bulk = false
	if cat == &"graphics":
		if DisplayApplier.weak_gpu():
			use_light_defaults(get_value(&"resolution"))
			for k in CATEGORIES.graphics:
				_apply_key(k)
				changed.emit(k)
		else:
			set_value(&"gfx_preset", DEFAULTS[&"gfx_preset"], false)
			apply_preset(int(DEFAULTS[&"gfx_preset"]), false)
	if persist:
		save_settings()

func reset_to_defaults(include_keybinds := true) -> void:
	_bulk = true
	for k in DEFAULTS:
		set_value(k, DEFAULTS[k], false)
	_bulk = false
	if include_keybinds:
		Keybinds.reset_all()
	save_settings()

static func _validate_settings(cfg: ConfigFile) -> Error:
	var version: Variant = cfg.get_value("meta", "version", 1)
	if not version is int or version < 1:
		return ERR_FILE_CORRUPT
	if version > SETTINGS_VERSION:
		return ERR_UNAVAILABLE
	for key in DEFAULTS:
		if cfg.has_section_key("settings", String(key)) and typeof(cfg.get_value("settings", String(key))) == typeof(DEFAULTS[key]):
			return OK
	return OK if cfg.has_section("input") else ERR_FILE_CORRUPT

## The file stores every single value, but a named preset means what this version makes of it. One value changed by hand
## makes it Custom, and Custom stays as it is.
func _follow_preset() -> void:
	var id := int(_values[&"gfx_preset"])
	if not PRESETS.has(id):
		return
	for key in PRESETS[id]:
		_values[key] = PRESETS[id][key]
	if id == LAPTOP_PRESET:
		_values[&"render_scale"] = laptop_scale(get_value(&"resolution"))

func save_settings() -> Error:
	return SafeConfig.write(path, _saved_config(), _validate_settings)

## For values that change during play (a hint was shown): the file is written on a worker thread.
func save_later() -> void:
	SafeConfig.write_later(path, _saved_config(), _validate_settings)

func _exit_tree() -> void:
	SafeConfig.settle_all()

func _saved_config() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SETTINGS_VERSION)
	for k in DEFAULTS:
		cfg.set_value("settings", String(k), _saved_display.get(k, _values.get(k, DEFAULTS[k])))
	var binds := Keybinds.serialize()
	for a in binds:
		cfg.set_value("input", a, binds[a])
	return cfg

func load_settings() -> bool:
	var cfg := ConfigFile.new()
	if SafeConfig.read(path, cfg, _validate_settings) != OK:
		return false
	for k in DEFAULTS:
		if cfg.has_section_key("settings", String(k)):
			var v: Variant = cfg.get_value("settings", String(k))
			if typeof(v) == typeof(DEFAULTS[k]):
				_values[k] = _sanitize(k, v)
	# Older profiles stored the preset but had no independent camera cutoff.
	if not cfg.has_section_key("settings", "gfx_view_distance"):
		var preset: Dictionary = PRESETS.get(_values[&"gfx_preset"], DEFAULTS)
		_values[&"gfx_view_distance"] = preset[&"gfx_view_distance"]
	_follow_preset()
	var version := int(cfg.get_value("meta", "version", 1))
	var migrated := version < SETTINGS_VERSION
	if migrated:
		migrate(version)
	if cfg.has_section("input"):
		var d := {}
		for a in cfg.get_section_keys("input"):
			d[a] = cfg.get_value("input", a)
		Keybinds.deserialize(d)
	if migrated:
		save_settings()
	return true

var _audio_focused := true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_audio_focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		_apply_key(&"vol_master")

func apply_all() -> void:
	for k in DEFAULTS:
		_apply_key(k)

func _apply_key(key: StringName) -> void:
	if not is_inside_tree():
		return
	match key:
		&"unbuffered_mouse":
			Input.use_accumulated_input = not get_value(key)
		&"pad_move_deadzone":
			# Input.get_vector averages the movement actions' deadzones. Keep
			# individual movement checks (including auto-sprint) in sync.
			for action in [&"move_left", &"move_right", &"move_forward", &"move_back"]:
				InputMap.action_set_deadzone(action, float(get_value(key)))
		&"gfx_renderer":
			DisplayApplier.store_renderer(int(_values.get(key, 0)))
		&"window_mode", &"monitor", &"resolution", &"vsync":
			DisplayApplier.apply_window(get_value(&"window_mode"), get_value(&"monitor"), get_value(&"resolution"), get_value(&"vsync"), laptop_session())
		&"render_scale", &"fps_cap", &"gfx_aa", &"gfx_sharpen", &"gfx_upscaler", &"gfx_msaa", &"gfx_anisotropy", &"gfx_lod_bias", &"gfx_texture_quality":
			DisplayApplier.apply_render_settings(get_viewport(), self)
		&"vol_master", &"background_audio":
			# Focus changes must never overwrite the saved slider or unmute a zero level.
			var audible: bool = _audio_focused or get_value(&"background_audio") == true
			DisplayApplier.set_bus_volume(&"Master", get_value(&"vol_master") if audible else 0.0)
		&"vol_weapons", &"vol_enemies", &"vol_sfx", &"vol_ui", &"vol_music", &"vol_ambience":
			DisplayApplier.set_bus_volume(DisplayApplier.BUS_FOR_KEY[key], get_value(key))
		&"night_mode":
			DisplayApplier.set_night_mode(get_value(key) == true)
		&"mono_audio":
			AudioBuses.set_mono(get_value(key) == true)

## One-time upgrade of values written by older versions (only runs on load when the file's version is older).
## v1 -> v2: the old default 1280x720 is replaced by "native". If the window mode was also still the old default
## (windowed), both were untouched by the user, so the new default (borderless) applies too.
## v2 -> v3: new keys take their defaults (motion_scale stays the master multiplier over the new sliders, so the old
## feel is preserved); `dive` disappears with the next save because Keybinds no longer knows it. The old crosshair
## colour alpha is moved into the opacity slider so the crosshair looks the same.
func migrate(from_version: int) -> void:
	if from_version < 2:
		if _values.get(&"resolution") == Vector2i(1280, 720):
			if int(_values.get(&"window_mode", 0)) == DisplayApplier.WindowMode.WINDOWED:
				_values[&"window_mode"] = DEFAULTS[&"window_mode"]
			_values[&"resolution"] = Vector2i.ZERO
	if from_version < 3:
		var col: Color = _values.get(&"crosshair_color", DEFAULTS[&"crosshair_color"])
		if col.a < 0.999:
			_values[&"crosshair_opacity"] = _sanitize(&"crosshair_opacity", col.a)
			col.a = 1.0
			_values[&"crosshair_color"] = col
		_values[&"gfx_preset"] = DEFAULTS[&"gfx_preset"]
	if from_version < 4:
		if absf(float(_values.get(&"vol_master", 0.8)) - 0.8) < 0.001:
			_values[&"vol_master"] = DEFAULTS[&"vol_master"]
	if from_version < 5:
		# Previous profiles used one ADS setting for both input devices.
		_values[&"pad_ads_sensitivity"] = _values[&"ads_sensitivity"]
		_values[&"pad_curve_mode"] = DEFAULTS[&"pad_curve_mode"]
		_values[&"pad_deadzone"] = DEFAULTS[&"pad_deadzone"]
