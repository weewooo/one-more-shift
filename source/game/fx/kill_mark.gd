extends CanvasLayer
## The cross of every own kill (values: juice.gd, KILL). Body: red. Head: larger, with four amber points. Without a bullet (kick,
## grenade, barrel, wall, hook, trap): four wedges snap onto it. A shot into an arm or leg adds two level bars beside the normal hitmarker.
## Follows the hitmarker settings (on/off, size, opacity, colour) and flash_reduction.

const TIME := 0.5
const LIMB_TIME := 0.16
const Juice := preload("res://game/fx/juice.gd")
var kind := &""               ## the kill on show: body, head, own
var age := 0.0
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

## `kind_` = a key of Juice.KILL. Of two within a moment the stronger one stays, an own kill keeps its wedges.
func show_cross(kind_: StringName) -> void:
	if _settings.get_value(&"hitmarker") != true:
		return
	if kind != &"" and age < Juice.SAME and Juice.RANK[kind] >= Juice.RANK[kind_]:
		return
	kind = kind_
	age = 0.0
	_limb = 0.0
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
	age += dt
	if kind != &"" and age >= Juice.KILL[kind].end:
		kind = &""
	_pad.queue_redraw()
	if _left <= 0.0 and _limb <= 0.0 and kind == &"":
		set_process(false)

func _paint() -> void:
	if kind != &"":
		_cross(Juice.KILL[kind])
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

func _cross(d: Dictionary) -> void:
	var unit := _pad.size.y / 1080.0 * float(_settings.get_value(&"hitmarker_size"))
	var still: bool = _settings.get_value(&"flash_reduction") or float(_settings.get_value(&"motion_scale")) < 0.05
	var alpha := (1.0 - clampf((age - d.hold) / (d.end - d.hold), 0.0, 1.0)) * float(_settings.get_value(&"hitmarker_opacity"))
	var coloured: bool = _settings.get_value(&"hitmarker_kill_color") == true
	var red := UiStyle.DANGER if coloured else Color.WHITE
	var arm := lerpf(d.arm.x, d.arm.y, 1.0 if still else Juice.out(age / d.snap)) * unit
	var centre := _pad.size * 0.5
	var wedge_in := 1.0 if still else Juice.out(age / Juice.WEDGES_IN)
	var wedge_a := alpha * (1.0 - clampf((age - Juice.WEDGES_IN) / (Juice.WEDGES_OUT - Juice.WEDGES_IN), 0.0, 1.0))
	for k in 4:
		var way := Vector2.from_angle(PI * 0.25 + k * PI * 0.5)
		var from := centre + way * Juice.KILL_GAP * unit
		_pad.draw_line(from - way * unit, from + way * (arm + unit), Color(0, 0, 0, alpha * 0.6), 4.5 * unit)
		_pad.draw_line(from, from + way * arm, Color(red, alpha), 2.5 * unit)
		if d.has("tips"):
			var at := centre + way * lerpf(Juice.TIPS.x, Juice.TIPS.y, 1.0 if still else Juice.out(age / Juice.TIPS_TIME)) * unit + way * 4.0 * unit
			_pad.draw_line(at - way * unit, at + way * 6.0 * unit, Color(0, 0, 0, alpha * 0.6), 5.0 * unit)
			_pad.draw_line(at, at + way * 5.0 * unit, Color(UiStyle.ACCENT if coloured else Color.WHITE, alpha), 3.0 * unit)
		if d.has("wedges") and wedge_a > 0.0:
			var tip := centre + way * lerpf(Juice.WEDGES.x, Juice.WEDGES.y, wedge_in) * unit
			var side := way.orthogonal() * 4.0 * unit
			_pad.draw_colored_polygon(PackedVector2Array([tip - way * unit, tip + way * 10.0 * unit + side * 1.5, tip + way * 10.0 * unit - side * 1.5]), Color(0, 0, 0, wedge_a * 0.55))
			_pad.draw_colored_polygon(PackedVector2Array([tip, tip + way * 8.0 * unit + side, tip + way * 8.0 * unit - side]), Color(red, wedge_a))
