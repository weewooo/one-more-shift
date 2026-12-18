class_name ViewmodelLightTuning
extends Resource
## Viewmodel light rig tuning (ViewmodelLight). Values: game/data/weapons/viewmodel_light.tres.

@export_group("Rig (camera space, metres)")
@export var key_pos := Vector3(0.55, 0.5, -0.1)          ## upper-front-right
@export var key_color := Color(1.0, 0.95, 0.88)
@export var key_energy := 0.45
@export var fill_pos := Vector3(-0.6, -0.15, 0.05)       ## soft, low left
@export var fill_color := Color(0.82, 0.88, 1.0)
@export var fill_energy := 0.22
@export var rim_pos := Vector3(-0.2, 0.35, -1.3)         ## behind the weapon: edge light on the silhouette
@export var rim_color := Color(0.95, 0.97, 1.0)
@export var rim_energy := 0.6
@export var light_range := 3.0
@export var attenuation := 0.6
@export_group("Local light estimate")
@export var local_ref := 0.7                               ## local luminance at which the rig runs at its base energy
@export var scale_min := 0.3                               ## rig scale in a dark room (never glowing)
@export var scale_max := 1.8
@export var sun_visible_weight := 0.3                      ## share of the sun energy when the camera stands in sunlight
@export var sun_bounce_weight := 0.07                      ## bounce share when the sun exists but the camera is shaded
@export var lamp_weight := 0.6
@export var backlight_gain := 0.5                          ## extra rig + floor when bright sky/sunlit surfaces fill the view
@export var ray_length := 60.0
@export_group("Material ambient")
@export var ambient_share := 0.2                           ## viewmodel ambient = local luminance * share (tinted)
@export var ambient_min := 0.05
@export var ambient_max := 0.3
@export var min_fill := 0.03                                 ## albedo share added as emission (survives auto exposure)
@export var tint_mix := 0.5                                ## 0 = white ambient, 1 = full local tint
@export_group("Timing")
@export var interval := 0.1                                ## s between estimates
@export var smooth := 4.0                                  ## 1/s

func mask() -> int:
	return ViewMaterials.LAYER

## Rig energy multiplier from local luminance and the bright share of the view (0..1). Pure.
func rig_scale(lum: float, bright: float) -> float:
	return clampf(lum / local_ref, scale_min, scale_max) * (1.0 + backlight_gain * clampf(bright, 0.0, 1.0))

## Ambient radiance for the viewmodel material from local luminance and tint (any colour; only its hue is used). Pure.
func ambient(lum: float, tint: Color) -> Color:
	var t := Vector3(tint.r, tint.g, tint.b)
	var l := maxf(tint.get_luminance(), 0.001)
	t = (t / l).lerp(Vector3.ONE, 1.0 - tint_mix)
	var a := clampf(lum * ambient_share, ambient_min, ambient_max)
	return Color(t.x * a, t.y * a, t.z * a)

func floor_for(bright: float) -> float:
	return min_fill * (1.0 + backlight_gain * clampf(bright, 0.0, 1.0))
