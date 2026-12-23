class_name FxQuality
extends Resource
## One graphics preset (Low / High / Ultra). Numbers live in data/quality_*.tres. resolve() merges the preset chosen by
## GameSettings key gfx_preset (or the command line --fx-preset=low|high|ultra) with optional per-key overrides.

@export var preset_name := "High"
@export_group("Screen space")
@export var ssao := true
@export var ssao_quality := 1              ## RenderingServer.EnvironmentSSAOQuality: 0 very low .. 3 ultra
@export var ssil := false
@export var ssr := false
@export var ssr_steps := 32
@export var glow := true
@export var volfog := false
@export var volfog_size := 64              ## froxel width/height
@export var volfog_depth := 64
@export var reflection_probe := false
@export var contact_shadows := false       ## approximated: tight SSAO detail + soft directional filter (Godot 4 has no screen-space contact shadows)
@export var shadow_filter := 2             ## RenderingServer.ShadowQuality 0..5
@export var shadow_distance := 120.0       ## sun shadow max distance, m (gfx_shadow_distance)
@export var figure_shadows := false          ## with shadows off, people and infected still cast one simple sun shadow (gfx_figure_shadows)
@export var sdfgi := false                 ## real-time GI (gfx_sdfgi), expensive
@export var ssr_quality := 1               ## 0..3 -> ssr steps (gfx_ssr_quality)
@export var fog_quality := 1               ## 0..2 froxel grid (gfx_fog_quality)
@export var light_shafts := true           ## lamps and sun scatter into the volumetric fog (gfx_light_shafts)
@export_group("Image")
@export var aa_mode := 2                   ## 0 off, 1 FXAA, 2 TAA, 3 FSR2 native AA, 4 SMAA, 5 MSAA 4x (same numbering as GameSettings gfx_aa)
@export var upscaler := 0                  ## 0 native/bilinear, 1 FSR 1.0, 2 FSR 2.2 (gfx_upscaler, with render_scale)
@export var render_scale := 1.0            ## 3D resolution scale 0.25..1 (render_scale)
@export var anisotropy := 3                ## 0 off, 1 2x, 2 4x, 3 8x, 4 16x (gfx_anisotropy)
@export var lod_bias := 1.0                ## mesh LOD threshold multiplier, higher = lower detail sooner (gfx_lod_bias)
@export var motion_blur := false           ## camera motion blur (gfx_motion_blur)
@export var motion_blur_strength := 0.5    ## 0..1 (gfx_motion_blur_strength)
@export var dof := false                   ## far depth of field (gfx_dof)
@export var chromatic := 0.35              ## static lens edge fringing 0..1 (gfx_chromatic)
@export var vignette := 0.5                ## static lens vignette 0..1 (gfx_vignette)
@export var brightness := 0.0              ## -0.5..0.5 (gfx_brightness)
@export var gamma := 1.0                   ## 0.8..1.2 (gfx_gamma)
@export var sharpen := 0.25                ## 0..1 sharpening in the screen shader (FSR2 uses its own sharpness)
@export var grain := 0.03
@export var screen_fx := true              ## fullscreen shader (grain, vignette, aberration, distortion, sharpen)
@export_group("Budgets")
@export var particle_scale := 1.0          ## multiplies particle amounts
@export var decal_max := 96
@export var impact_slots := 8
@export var explosion_slots := 3
@export var shell_slots := 10
@export var blood_slots := 8
@export var floor_collision := true        ## GPU particle floor slab so sparks bounce

const PRESETS := {"low": "res://game/fx/data/quality_low.tres", "high": "res://game/fx/data/quality_high.tres", "ultra": "res://game/fx/data/quality_ultra.tres"}
## Stable setting IDs: Low, Medium, High, Custom, Ultra, Competitive, Laptop.
const NAMES: Array[String] = ["low", "high", "ultra", "high", "ultra", "low", "low"]
const SHADOW_FILTER: Array[int] = [0, 1, 3, 4]               ## gfx_shadows 0..3 -> RenderingServer.ShadowQuality
const SSR_STEPS: Array[int] = [12, 24, 48, 96]                ## gfx_ssr_quality 0..3
const FOG_SIZE: Array[int] = [48, 64, 128]                    ## gfx_fog_quality 0..2 froxel width/height
const FOG_DEPTH: Array[int] = [32, 48, 64]                   ## Match the preset resources at all three levels.
static func _settings() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("GameSettings") if tree and tree.root else null

static func read_setting(key: StringName) -> Variant:
	var s := _settings()
	return s.get_value(key) if s else null

static func cmdline_preset() -> String:
	return ""

static func preset_key() -> String:
	var forced := cmdline_preset()
	if forced != "":
		return forced
	var v: Variant = read_setting(&"gfx_preset")
	if v == 3:
		# An unrelated option also marks a preset Custom. Keep the matching particle budget.
		var density: Variant = read_setting(&"gfx_particles")
		if density != null:
			return "low" if float(density) <= 0.5 else ("ultra" if float(density) >= 1.0 else "high")
	if v is int and int(v) >= 0 and int(v) < NAMES.size():
		return NAMES[int(v)]
	return "high"

static func load_preset(key: String) -> FxQuality:
	var path: String = PRESETS.get(key, PRESETS["high"])
	return (load(path) as FxQuality).duplicate() as FxQuality

## Settings override the resource defaults unless a benchmark forces a pure preset.
static func resolve() -> FxQuality:
	var q := load_preset(preset_key())
	if cmdline_preset() == "":
		_over(q, &"gfx_ssao", "ssao"); _over(q, &"gfx_ssil", "ssil"); _over(q, &"gfx_ssr", "ssr"); _over(q, &"gfx_volfog", "volfog")
		_over(q, &"gfx_bloom", "glow"); _over(q, &"gfx_reflections", "reflection_probe"); _over(q, &"gfx_contact_shadows", "contact_shadows")
		_over(q, &"gfx_aa", "aa_mode"); _over(q, &"gfx_sharpen", "sharpen"); _over(q, &"gfx_grain", "grain")
		_over(q, &"gfx_particles", "particle_scale"); _over(q, &"gfx_decals", "decal_max")
		_over(q, &"gfx_sdfgi", "sdfgi"); _over(q, &"gfx_upscaler", "upscaler"); _over(q, &"render_scale", "render_scale")
		_over(q, &"gfx_anisotropy", "anisotropy"); _over(q, &"gfx_lod_bias", "lod_bias"); _over(q, &"gfx_motion_blur", "motion_blur")
		_over(q, &"gfx_motion_blur_strength", "motion_blur_strength"); _over(q, &"gfx_dof", "dof"); _over(q, &"gfx_chromatic", "chromatic")
		_over(q, &"gfx_vignette", "vignette"); _over(q, &"gfx_brightness", "brightness"); _over(q, &"gfx_gamma", "gamma")
		_over(q, &"gfx_shadow_distance", "shadow_distance"); _over(q, &"gfx_fog_quality", "fog_quality"); _over(q, &"gfx_light_shafts", "light_shafts")
		_over(q, &"gfx_ssao_quality", "ssao_quality")
		_over(q, &"gfx_figure_shadows", "figure_shadows")
		var ssrq: Variant = read_setting(&"gfx_ssr_quality")
		if ssrq != null:
			q.ssr_quality = int(ssrq)
			q.ssr_steps = SSR_STEPS[clampi(q.ssr_quality, 0, 3)]
		var fq: Variant = read_setting(&"gfx_fog_quality")
		if fq != null:
			q.volfog_size = FOG_SIZE[clampi(int(fq), 0, 2)]
			q.volfog_depth = FOG_DEPTH[clampi(int(fq), 0, 2)]
		var sh: Variant = read_setting(&"gfx_shadows")
		if sh != null:
			q.shadow_filter = SHADOW_FILTER[clampi(int(sh), 0, 3)]
	q.particle_scale = clampf(q.particle_scale, 0.1, 1.0)
	q.aa_mode = clampi(q.aa_mode, 0, 5)
	q.upscaler = clampi(q.upscaler, 0, 2)
	q.render_scale = clampf(q.render_scale, 0.25, 1.0)
	q.anisotropy = clampi(q.anisotropy, 0, 4)
	q.lod_bias = clampf(q.lod_bias, 0.25, 4.0)
	q.motion_blur_strength = clampf(q.motion_blur_strength, 0.0, 1.0)
	q.chromatic = clampf(q.chromatic, 0.0, 1.0)
	q.vignette = clampf(q.vignette, 0.0, 1.0)
	q.brightness = clampf(q.brightness, -0.5, 0.5)
	q.gamma = clampf(q.gamma, 0.6, 1.4)
	q.shadow_distance = clampf(q.shadow_distance, 20.0, 300.0)
	q.decal_max = clampi(q.decal_max, 0, 512)
	return q

static func _over(q: FxQuality, key: StringName, prop: String) -> void:
	var v: Variant = read_setting(key)
	if v != null:
		q.set(prop, v)

## Some sun shadow is drawn: the full one, or the figures alone.
func sun_shadows() -> bool:
	return shadow_filter > 0 or figure_shadows

static func gore() -> float:
	var v: Variant = read_setting(&"gore")
	return float(v) if v != null else 1.0
