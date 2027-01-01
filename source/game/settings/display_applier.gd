class_name DisplayApplier
extends RefCounted
## Applies window / render / audio settings to the engine. No-ops on a headless display server.

enum WindowMode { WINDOWED, BORDERLESS, EXCLUSIVE }
## Effective values only. Keep the stored choices for the next Forward+ launch.
const GL_UNAVAILABLE := {
	&"gfx_aa": 0, &"gfx_upscaler": 0, &"gfx_dof": false, &"gfx_sdfgi": false,
	&"gfx_ssao": false, &"gfx_ssao_quality": 0, &"gfx_ssil": false, &"gfx_ssr": false,
	&"gfx_ssr_quality": 0, &"gfx_volfog": false, &"gfx_fog_quality": 0,
	&"gfx_light_shafts": false, &"gfx_contact_shadows": false,
}
## The Mobile renderer keeps the look (flat colours, coloured shade, fog, glow) but has no screen-space passes.
const MOBILE_UNAVAILABLE := {
	&"gfx_sdfgi": false, &"gfx_ssao": false, &"gfx_ssao_quality": 0, &"gfx_ssil": false, &"gfx_ssr": false, &"gfx_ssr_quality": 0,
	&"gfx_volfog": false, &"gfx_fog_quality": 0, &"gfx_light_shafts": false, &"gfx_contact_shadows": false,
}
## Written for the next start and read by the engine before the window opens (project setting project_settings_override).
## Absent = Forward+, the project default. Lives next to the settings, so an update or reinstall keeps it.
const RENDERER_FILE := "user://renderer.cfg"
enum Renderer { AUTO, FULL, LIGHT }
const FPS_CAPS: Array[int] = [30, 60, 120, 144, 165, 240, 360, 0]   ## 0 = unlimited
const BUSES: Array[StringName] = [&"Master", &"Music", &"SFX", &"Weapons", &"Enemies", &"UI", &"Ambience"]
const BUS_FOR_KEY := {
	&"vol_master": &"Master", &"vol_music": &"Music", &"vol_sfx": &"SFX", &"vol_weapons": &"Weapons",
	&"vol_enemies": &"Enemies", &"vol_ui": &"UI", &"vol_ambience": &"Ambience",
}
const COMMON_RES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160),
]

static func headless() -> bool:
	return DisplayServer.get_name() == "headless"

static func ensure_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, &"Master")

static func set_bus_volume(bus: StringName, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_volume_db(i, linear_to_db(clampf(linear, 0.0, 1.0)))
	AudioServer.set_bus_mute(i, linear <= 0.001)

## Valid window sizes for a screen: common sizes that fit, plus the native size.
static func resolutions(screen: int) -> Array[Vector2i]:
	var native := native_size(screen)
	var out: Array[Vector2i] = []
	for r in COMMON_RES:
		if r.x <= native.x and r.y <= native.y:
			out.append(r)
	if not native in out:
		out.append(native)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x * a.y < b.x * b.y)
	return out

## Native desktop resolution of a screen (1920x1080 stand-in on the headless display server).
static func native_size(screen: int) -> Vector2i:
	if headless():
		return Vector2i(1920, 1080)
	return DisplayServer.screen_get_size(clampi(screen, 0, DisplayServer.get_screen_count() - 1))

## Windowed / borderless: a window of `res`. Borderless at full screen size uses Godot's fullscreen mode (borderless
## cover window, no mode switch). Exclusive: Godot 4 cannot change the display mode, so a smaller `res` is honored by
## rendering the whole viewport at `res` and letting the engine scale it up (content scale, viewport mode).
static func apply_window(mode: int, screen: int, res: Vector2i, vsync: bool, scale_borderless := false) -> void:
	if headless():
		return
	screen = clampi(screen, 0, DisplayServer.get_screen_count() - 1)
	var origin := DisplayServer.screen_get_position(screen)
	var ssize := DisplayServer.screen_get_size(screen)
	res = Vector2i(mini(res.x, ssize.x), mini(res.y, ssize.y))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	var scaled := false
	match mode:
		WindowMode.EXCLUSIVE:
			DisplayServer.window_set_current_screen(screen)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
			scaled = res.x < ssize.x or res.y < ssize.y
		WindowMode.BORDERLESS:
			if res == ssize or scale_borderless:
				DisplayServer.window_set_current_screen(screen)
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
				scaled = res != ssize
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
				DisplayServer.window_set_size(res)
				DisplayServer.window_set_position(origin + (ssize - res) / 2)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_size(res)
			DisplayServer.window_set_position(origin + (ssize - res) / 2)
	_apply_content_scale(res if scaled else Vector2i.ZERO)

static func _apply_content_scale(res: Vector2i) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var w := tree.root
	if res == Vector2i.ZERO:
		w.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		w.content_scale_size = Vector2i.ZERO
	else:
		w.content_scale_size = res
		w.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP

static func compatibility() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"

static func mobile() -> bool:
	return RenderingServer.get_current_rendering_method() == "mobile"

## Graphics built into the processor, or no graphics card at all.
static func weak_gpu() -> bool:
	return not headless() and integrated(RenderingServer.get_video_adapter_type(), RenderingServer.get_video_adapter_name())

## Vulkan names the kind of card. Its replacements on old drivers (Direct3D 12, OpenGL) may not, so the name counts as well.
static func integrated(type: int, adapter: String) -> bool:
	if type in [RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU]:
		return true
	var card := adapter.to_lower().replace("(r)", "").replace("(tm)", "").replace("  ", " ")
	if card.contains("intel"):
		return RegEx.create_from_string("arc( pro)? [ab]\\d\\d").search(card) == null       # A770, B580: real cards
	return RegEx.create_from_string("radeon (graphics|r[2-7] graphics|(rx )?vega ([2-9]|1[01])\\b|\\d{3}m\\b|(hd )?\\d{4}[dg]\\b)|basic render|llvmpipe|swiftshader|adreno").search(card) != null

## A key the running renderer cannot honour. The stored value stays as it is.
static func unavailable(key: StringName) -> bool:
	return (key in GL_UNAVAILABLE and compatibility()) or (key in MOBILE_UNAVAILABLE and mobile())

## What the running renderer makes of a stored value.
static func effective(key: StringName, value: Variant) -> Variant:
	if compatibility() and key in GL_UNAVAILABLE:
		return GL_UNAVAILABLE[key]
	if mobile():
		if key in MOBILE_UNAVAILABLE:
			return MOBILE_UNAVAILABLE[key]
		# TAA and FSR 2 need motion vectors.
		if key == &"gfx_aa" and int(value) in [2, 3]:
			return 1
		if key == &"gfx_upscaler" and int(value) == 2:
			return 0
	return value

static func light_wanted(choice: int, weak: bool) -> bool:
	return choice == Renderer.LIGHT or (choice == Renderer.AUTO and weak)

## The light renderer was chosen during this start, the engine had already opened the full one.
static var light_is_new := false

## Returns true when the next start uses another renderer than this one.
static func store_renderer(choice: int) -> bool:
	if headless():
		return false
	var light := light_wanted(choice, weak_gpu())
	if light:
		var text := "[rendering]\n\nrenderer/rendering_method=\"mobile\"\n"
		if FileAccess.get_file_as_string(RENDERER_FILE) != text:
			var file := FileAccess.open(RENDERER_FILE, FileAccess.WRITE)
			if file == null:
				push_warning("Cannot store the renderer choice: " + error_string(FileAccess.get_open_error()))
				return false
			file.store_string(text)
			light_is_new = true
	elif FileAccess.file_exists(RENDERER_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RENDERER_FILE))
	return not compatibility() and light != mobile()

static func apply_render(viewport: Viewport, scale: float, fps_cap: int, aa := 1, sharpen := 0.3) -> void:
	if compatibility():
		aa = 0
	Engine.max_fps = maxi(fps_cap, 0)
	if viewport != null:
		## aa: 0 off, 1 FXAA, 2 TAA, 3 FSR 2 (upscaler; render scale below 1 renders fewer pixels, FSR sharpness 0 = sharpest)
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if aa == 3 else Viewport.SCALING_3D_MODE_BILINEAR
		viewport.scaling_3d_scale = clampf(scale, 0.25, 1.0)
		viewport.use_taa = aa == 2
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
		viewport.fsr_sharpness = lerpf(2.0, 0.0, clampf(sharpen, 0.0, 1.0))

const MSAA_LEVELS := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
const ANISO_LEVELS := [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X]
const MIP_BIAS := [1.0, 0.5, 0.0]   ## gfx_texture_quality low / medium / high

## Full viewport image settings from GameSettings: upscaler (gfx_upscaler 0 off, 1 FSR1, 2 FSR2) + render_scale, AA
## (gfx_aa 0 off, 1 FXAA, 2 TAA, 3 FSR2 native, 4 SMAA), MSAA, anisotropy, LOD bias, texture quality (mip bias).
static func apply_render_settings(viewport: Viewport, s: Node) -> void:
	Engine.max_fps = maxi(int(s.get_value(&"fps_cap")), 0)
	if viewport == null:
		return
	var aa := int(s.get_value(&"gfx_aa"))
	var up := int(s.get_value(&"gfx_upscaler"))
	if compatibility():
		aa = 0
		up = 0
	var scale := clampf(float(s.get_value(&"render_scale")), 0.25, 1.0)
	if up == 2 or aa == 3:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	elif up == 1 and scale < 1.0:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	else:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = 1.0 if (aa == 3 and up != 2) else scale
	viewport.use_taa = aa == 2 and viewport.scaling_3d_mode != Viewport.SCALING_3D_MODE_FSR2
	match aa:
		1: viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		4: viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
		_: viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.msaa_3d = MSAA_LEVELS[clampi(int(s.get_value(&"gfx_msaa")), 0, 3)]
	viewport.fsr_sharpness = lerpf(2.0, 0.0, clampf(float(s.get_value(&"gfx_sharpen")), 0.0, 1.0))
	viewport.anisotropic_filtering_level = ANISO_LEVELS[clampi(int(s.get_value(&"gfx_anisotropy")), 0, 4)]
	viewport.mesh_lod_threshold = clampf(float(s.get_value(&"gfx_lod_bias")), 0.5, 2.0)
	viewport.texture_mipmap_bias = MIP_BIAS[clampi(int(s.get_value(&"gfx_texture_quality")), 0, 2)]

## Night mode: a compressor on the master bus (tames loud blasts, lifts quiet cues). The effect stays on the bus, only toggled.
static func set_night_mode(on: bool) -> void:
	var m := AudioServer.get_bus_index(&"Master")
	if m < 0:
		return
	var idx := -1
	for i in AudioServer.get_bus_effect_count(m):
		if AudioServer.get_bus_effect(m, i) is AudioEffectCompressor:
			idx = i
	if idx < 0:
		var c := AudioEffectCompressor.new()
		c.threshold = -22.0
		c.ratio = 5.0
		c.gain = 6.0
		c.attack_us = 15.0
		c.release_ms = 220.0
		idx = AudioServer.get_bus_effect_count(m)
		if idx > 0 and AudioServer.get_bus_effect(m, idx - 1) is AudioEffectHardLimiter:
			idx -= 1
		AudioServer.add_bus_effect(m, c, idx)
	AudioServer.set_bus_effect_enabled(m, idx, on)

static func night_mode_active() -> bool:
	var m := AudioServer.get_bus_index(&"Master")
	for i in AudioServer.get_bus_effect_count(m):
		if AudioServer.get_bus_effect(m, i) is AudioEffectCompressor:
			return AudioServer.is_bus_effect_enabled(m, i)
	return false

static func effective_report() -> String:
	if headless():
		return "display=headless max_fps=%d" % Engine.max_fps
	var mode_names := {DisplayServer.WINDOW_MODE_WINDOWED: "windowed", DisplayServer.WINDOW_MODE_FULLSCREEN: "fullscreen",
		DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN: "exclusive"}
	var m := DisplayServer.window_get_mode()
	var name: String = mode_names.get(m, str(m))
	if m == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS):
		name = "borderless"
	return "renderer=%s window_mode=%s size=%s pos=%s screen=%d max_fps=%d vsync=%d" % [RenderingServer.get_current_rendering_method(), name, DisplayServer.window_get_size(),
		DisplayServer.window_get_position(), DisplayServer.window_get_current_screen(), Engine.max_fps,
		DisplayServer.window_get_vsync_mode()]
