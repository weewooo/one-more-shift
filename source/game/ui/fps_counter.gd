class_name FpsCounter
extends CanvasLayer
## Small frame-rate readout, top-left: smoothed FPS plus the worst frame time of the last second. Off by default
## (setting `fps_counter`). Updates its text 4x per second so it stays readable.

const REFRESH := 0.25

var label: Label
var _acc := 0.0
var _worst := 0.0
var _worst_window := 0.0

func _ready() -> void:
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	label = Label.new()
	label.position = Vector2(16, 12)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", UiStyle.hud_font())
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)
	_apply()
	GameSettings.changed.connect(func(key: StringName) -> void:
		if key == &"fps_counter":
			_apply())

func _apply() -> void:
	visible = GameSettings.get_value(&"fps_counter") == true
	set_process(visible)

func _process(dt: float) -> void:
	_worst_window = maxf(_worst_window, dt)
	_acc += dt
	if _acc < REFRESH:
		return
	_acc = 0.0
	_worst = _worst_window
	_worst_window = 0.0
	label.text = "%d FPS   %.1f ms max" % [Engine.get_frames_per_second(), _worst * 1000.0]
