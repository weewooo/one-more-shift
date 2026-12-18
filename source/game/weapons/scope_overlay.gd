class_name ScopeOverlay
extends CanvasLayer
## Full-screen sniper scope drawn over the 3D view (shader: lens circle, vignette, rim fringe, duplex reticle). Owned by the
## sniper's RevolverView (never touches the HUD files). Layer 0 so the HUD (layer 1) still draws hit markers above it.

const SHADER := preload("res://game/weapons/scope_overlay.gdshader")
const SWAY_AMP := 0.0045        ## screen heights of breathing sway

var rect: ColorRect
var mat: ShaderMaterial
var amount := 0.0
var sway := Vector2.ZERO

func _init() -> void:
	layer = 0
	name = "ScopeOverlay"
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = mat
	add_child(rect)
	visible = false

## Breathing sway of the scope: two slow incommensurate sines per axis (never repeats visibly, stays within SWAY_AMP * 2).
static func sway_at(t: float) -> Vector2:
	return Vector2(sin(t * 0.83) * 0.6 + sin(t * 0.31 + 1.3) * 0.4, sin(t * 1.17 + 0.7) * 0.55 + sin(t * 0.47) * 0.45) * SWAY_AMP

## a: 0..1 fade; t: running time (s) for the sway.
func apply(a: float, t: float) -> void:
	amount = a
	visible = a > 0.001
	if not visible:
		return
	sway = sway_at(t) * a
	mat.set_shader_parameter(&"amount", a)
	mat.set_shader_parameter(&"sway", sway)
	var vp := get_viewport()
	if vp != null:
		mat.set_shader_parameter(&"res", vp.get_visible_rect().size)
