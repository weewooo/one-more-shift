class_name ToggleState
extends Node
const _ML := preload("res://game/core/mouse_lock.gd")
## Latches toggle-mode actions (sprint/ads/crouch). Runs while paused so it can clear state on pause.

const TOGGLED: Array[StringName] = [&"sprint", &"ads", &"crouch"]
static var enabled := {}   ## action -> toggle mode on
static var latched := {}   ## action -> currently toggled on
static var using_pad := false
static var auto_sprint := false   ## sprint is on while moving forward (setting `auto_sprint`)
var settings: Node

## Hold/toggle aware query. Static so gameplay scripts need no autoload identifier (keeps them headless-testable).
static func active(action: StringName) -> bool:
	if action == &"sprint" and auto_sprint and Input.is_action_pressed(&"move_forward"):
		return not active(&"crouch") and not active(&"ads")
	if enabled.get(action, false):
		return latched.get(action, false)
	return Input.is_action_pressed(action)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The built-in UI actions can have keyboard events only at startup.
	_ensure_menu_button(&"ui_accept", JOY_BUTTON_A)
	_ensure_menu_button(&"ui_cancel", JOY_BUTTON_B)

static func _ensure_menu_button(action: StringName, button: JoyButton) -> void:
	for binding in InputMap.action_get_events(action):
		if binding is InputEventJoypadButton:
			return
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button
	event.pressed = true
	InputMap.action_add_event(action, event)

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed or event is InputEventJoypadMotion and absf(event.axis_value) > 0.25:
		using_pad = true
	elif event is InputEventKey and event.pressed or event is InputEventMouseButton and event.pressed:
		using_pad = false
	elif event is InputEventMouseMotion and event.relative.length_squared() > 4.0:
		using_pad = false

func _process(_dt: float) -> void:
	if get_tree().paused or not input_live():
		latched.clear()
		return
	auto_sprint = settings.get_value(&"auto_sprint") == true
	for a in TOGGLED:
		var tog: bool = settings.get_value(StringName(String(a) + "_toggle")) == true
		enabled[a] = tog
		if tog:
			if Input.is_action_just_pressed(a):
				latched[a] = not latched.get(a, false)
		else:
			latched.erase(a)

## True when gameplay input should be read: mouse captured, or headless (no real mouse mode there, tests drive actions).
static func input_live() -> bool:
	return _ML.is_captured() or DisplayServer.get_name() == "headless"
