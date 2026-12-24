extends CanvasLayer
## Kill confirmation for hazard kills, which have no bullet hitmarker: four wedges snap onto the crosshair and fade.
## A shot into an arm or leg adds two level bars beside the normal hitmarker.
## Follows the hitmarker settings (on/off, size, opacity, colour) and flash_reduction.

const TIME := 0.5
const LIMB_TIME := 0.16
var _limb := 0.0
var _left := 0.0
var _pad: Control
@onready var _settings: Node = get_node("/root/GameSettings")   ## by path: test runners compile this before the autoloads exist

func _ready() -> void:
	layer = 1
	_pad = Control.new()
	_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.draw.connect(_paint)
	add_child(_pad)
	set_process(false)

func show_kill(_hazard := true) -> void:
	if _settings.get_value(&"hitmarker") != true:
		return
	_left = TIME
	set_process(true)
	_pad.queue_redraw()

func show_limb() -> void:
	if _settings.get_value(&"hitmarker") != true:
		return
	_limb = LIMB_TIME
	set_process(true)
	_pad.queue_redraw()

func _process(dt: float) -> void:
	_limb = maxf(0.0, _limb - dt)
	_left = maxf(0.0, _left - dt)
	_pad.queue_redraw()
	if _left <= 0.0 and _limb <= 0.0:
		set_process(false)

func _paint() -> void:
	if _limb > 0.0:
		var size := _pad.size.y / 1080.0 * float(_settings.get_value(&"hitmarker_size"))
		var fade := clampf(_limb / LIMB_TIME * 2.0, 0.0, 1.0) * float(_settings.get_value(&"hitmarker_opacity"))
		for s in [-1.0, 1.0]:
			var from: Vector2 = _pad.size * 0.5 + Vector2(s * 17.0 * size, 0.0)
			var to := from + Vector2(s * 9.0 * size, 0.0)
			_pad.draw_line(from, to, Color(0, 0, 0, fade * 0.6), 4.5 * size)
			_pad.draw_line(from, to, Color(1, 1, 1, fade), 2.5 * size)
	if _left <= 0.0:
		return
	var age := 1.0 - _left / TIME
	var unit := _pad.size.y / 1080.0 * float(_settings.get_value(&"hitmarker_size"))
	var snap := 1.0 if _settings.get_value(&"flash_reduction") else 1.0 - pow(1.0 - minf(age / 0.22, 1.0), 3.0)
	var gap := lerpf(70.0, 24.0, snap) * unit
	var alpha := (1.0 - smoothstep(0.55, 1.0, age)) * float(_settings.get_value(&"hitmarker_opacity"))
	var tint := Color("ff5a36") if _settings.get_value(&"hitmarker_kill_color") == true else Color.WHITE
	var centre := _pad.size * 0.5
	for k in 4:
		var out := Vector2.from_angle(PI * 0.25 + k * PI * 0.5)
		var side := out.orthogonal()
		var tip := centre + out * gap
		var tail := tip + out * 24.0 * unit
		var wedge := PackedVector2Array([tip, tail + side * 9.0 * unit, tail - side * 9.0 * unit])
		var edge := PackedVector2Array([tip - out * 3.0 * unit, tail + side * 12.0 * unit + out * 2.0 * unit, tail - side * 12.0 * unit + out * 2.0 * unit])
		_pad.draw_colored_polygon(edge, Color(0, 0, 0, alpha * 0.55))
		_pad.draw_colored_polygon(wedge, Color(tint, alpha))
