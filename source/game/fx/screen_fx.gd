class_name ScreenFx
extends CanvasLayer
## Fullscreen post pass (screen_fx.gdshader). Owns the short-lived screen effects: hit aberration pulse, explosion shock
## ring, low-HP vignette + desaturation. Hidden (zero cost) when nothing is active and grain/sharpen are off.

const LOW_HP_FRACTION := 0.4        ## below this health fraction the vignette fades in
const CA_DECAY := 5.0               ## 1/s, hit pulse lifetime ~0.2 s
const CA_MAX := 0.012
const SHOCK_TIME := 0.38
const SHOCK_STRENGTH_MAX := 1.0

var intensity := 1.0                ## gfx_screen_fx accessibility scale (0 disables pulses)
var grain := 0.03
var sharpen := 0.25
var lens_vignette := 0.0            ## static lens vignette 0..1 (gfx_vignette)
var lens_ca := 0.0                  ## static edge fringing 0..1 (gfx_chromatic)
var gamma := 1.0                    ## display gamma (gfx_gamma)
var _motion_strength := 0.0
var _blur_uv := Vector2.ZERO
var _last_camera: Camera3D
var _last_forward := Vector3.ZERO
var _mat: ShaderMaterial
var _rect: ColorRect
var _ca := 0.0
var _hp_target := 0.0
var _hp_smooth := 0.0
var _shock_t := -1.0
var _shock_power := 0.0
var shock_events := 0               ## tests
var colorblind := 0                 ## 0 off, 1 deuteranopia, 2 protanopia, 3 tritanopia (correction matrices in the shader)

func _ready() -> void:
	process_priority = 110            # Read the final camera pose after the player rig.
	layer = -10                     ## below the HUD layers: crosshair and text stay untouched
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://game/fx/screen_fx.gdshader")
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	add_child(_rect)
	_refresh_visibility()

func configure(q: FxQuality, post := true) -> void:
	# FSR already sharpens during reconstruction. Skip the second four-tap pass.
	var fsr := q.aa_mode == 3 or q.upscaler == 2 or (q.upscaler == 1 and q.render_scale < 1.0)
	grain = q.grain if post else 0.0
	sharpen = q.sharpen if post and not fsr else 0.0
	lens_vignette = q.vignette if post else 0.0
	lens_ca = q.chromatic if post else 0.0
	gamma = q.gamma
	var motion: Variant = FxQuality.read_setting(&"motion_scale")
	_motion_strength = q.motion_blur_strength if post and q.motion_blur else 0.0
	if motion != null:
		_motion_strength *= clampf(float(motion), 0.0, 1.0)
	_last_camera = null
	_blur_uv = Vector2.ZERO
	_mat.set_shader_parameter("blur_uv", _blur_uv)
	if not post:
		intensity = 0.0
	_mat.set_shader_parameter("lens_ca", lens_ca)
	_mat.set_shader_parameter("lens_vignette", lens_vignette)
	_mat.set_shader_parameter("gamma", gamma)
	_mat.set_shader_parameter("colorblind", colorblind)
	_mat.set_shader_parameter("grain", grain)
	_mat.set_shader_parameter("sharpen", sharpen)
	visible = q.screen_fx
	if intensity <= 0.0 or not visible:
		_ca = 0.0
		_shock_t = -1.0
		_hp_smooth = 0.0
	_sync_pulses()

func hit_pulse(strength := 1.0) -> void:
	if intensity > 0.0 and visible and strength > 0.0:
		_ca = minf(maxf(_ca, strength), 1.0)
		set_process(true)

func set_health(current: float, maximum: float) -> void:
	_hp_target = clampf(1.0 - current / maxf(maximum, 1.0) / LOW_HP_FRACTION, 0.0, 1.0)
	if _rect:
		_refresh_visibility()

## center_uv: blast position projected to screen (0..1). power 0..1 falls off with distance (caller computes).
func shock(center_uv: Vector2, power: float) -> void:
	if power <= 0.02 or intensity <= 0.0 or not visible:
		return
	shock_events += 1
	if _shock_t >= 0.0 and power < _shock_power * (1.0 - _shock_t / SHOCK_TIME):
		return                      ## a stronger ring is still running
	_shock_t = 0.0
	_shock_power = power
	set_process(true)
	if _mat:
		_mat.set_shader_parameter("shock_center", center_uv)

func pulse_state() -> Dictionary:   ## tests
	return {"ca": _ca, "shock": _shock_t, "hp": _hp_smooth}

## Approximate camera rotation from the previous view direction. Ignore cuts and small aim corrections.
func _turn_blur(dt: float) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		_last_camera = null
		return Vector2.ZERO
	var previous := _last_forward
	_last_forward = -cam.global_basis.z
	if cam != _last_camera or _last_forward.dot(previous) < 0.9:
		_last_camera = cam
		return Vector2.ZERO
	var delta_view := cam.global_basis.transposed() * previous
	var velocity := Vector2(delta_view.x, -delta_view.y) / maxf(dt, 0.001)
	var speed_weight := smoothstep(0.55, 1.6, velocity.length())
	var size := get_viewport().get_visible_rect().size
	if speed_weight == 0.0 or size.x < 1.0 or size.y < 1.0:
		return Vector2.ZERO
	var span := size.x if cam.keep_aspect == Camera3D.KEEP_WIDTH else size.y
	var focal_px := span * 0.5 / tan(deg_to_rad(cam.fov) * 0.5)
	return (velocity * (focal_px / 240.0)).limit_length(6.0) * speed_weight * _motion_strength / size

func _process(dt: float) -> void:
	if grain > 0.0:
		_mat.set_shader_parameter("time_seed", float(Engine.get_process_frames() % 997) * 1.37)
	if _motion_strength > 0.0:
		var blur := _turn_blur(dt)
		if blur != _blur_uv:
			_blur_uv = blur
			_mat.set_shader_parameter("blur_uv", blur)
			_refresh_visibility()
	if intensity <= 0.0 or (_ca == 0.0 and _shock_t < 0.0 and _hp_smooth == _hp_target):
		return
	_ca = maxf(_ca - CA_DECAY * dt, 0.0)
	_hp_smooth = move_toward(_hp_smooth, _hp_target, dt * 2.0)
	if _shock_t >= 0.0:
		_shock_t += dt
		if _shock_t >= SHOCK_TIME:
			_shock_t = -1.0
	_sync_pulses()

func _sync_pulses() -> void:
	_mat.set_shader_parameter("ca", _ca * CA_MAX * intensity)
	_mat.set_shader_parameter("vignette", _hp_smooth * 0.85 * intensity)
	_mat.set_shader_parameter("desat", _hp_smooth * 0.55 * intensity)
	_mat.set_shader_parameter("shock_radius", maxf(_shock_t, 0.0) / SHOCK_TIME * 1.2)
	_mat.set_shader_parameter("shock_strength", _shock_power * SHOCK_STRENGTH_MAX * intensity if _shock_t >= 0.0 else 0.0)
	_refresh_visibility()

func _refresh_visibility() -> void:
	var active := lens_vignette > 0.001 or lens_ca > 0.001 or absf(gamma - 1.0) > 0.001 or colorblind > 0 or grain > 0.0005 or sharpen > 0.001
	var pulse := intensity > 0.0 and (_ca > 0.0 or _hp_smooth > 0.001 or _shock_t >= 0.0)
	_rect.visible = active or pulse or not _blur_uv.is_zero_approx()
	# Static grading and a settled health vignette need no per-frame material updates.
	var animating := intensity > 0.0 and (_ca > 0.0 or _shock_t >= 0.0 or _hp_smooth != _hp_target)
	set_process(visible and (grain > 0.0 or _motion_strength > 0.0 or animating))
