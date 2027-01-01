class_name ToggleState
extends Node
const _ML := preload("res://game/core/mouse_lock.gd")
## Latches toggle-mode actions (sprint/ads/crouch). Runs while paused so it can clear state on pause.

const TOGGLED: Array[StringName] = [&"sprint", &"ads", &"crouch"]
const TOGGLES := {&"sprint": &"sprint_toggle", &"ads": &"ads_toggle", &"crouch": &"crouch_toggle"}
static var enabled := {}   ## action -> toggle mode on
static var latched := {}   ## action -> currently toggled on
static var using_pad := false
static var auto_sprint := false   ## sprint is on while moving forward (setting `auto_sprint`)
var settings: Node
var _last_pad := -1
static var _me: ToggleState
var _knocks: Array = []           ## vibrations still to come: [seconds, weak, strong, duration]
var _shaking := Vector3.ZERO      ## the running one: weak, strong, seconds left

## Hold/toggle aware query. Static so gameplay scripts need no autoload identifier (keeps them headless-testable).
static func active(action: StringName) -> bool:
	if action == &"sprint" and auto_sprint and Input.is_action_pressed(&"move_forward"):
		return not active(&"crouch") and not active(&"ads")
	if enabled.get(action, false):
		return latched.get(action, false)
	return Input.is_action_pressed(action)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_me = self
	add_child((load("res://game/ui/menu_feel.gd") as GDScript).new())
	# The built-in UI actions can have keyboard events only at startup.
	_ensure_menu_button(&"ui_accept", JOY_BUTTON_A)
	_ensure_menu_button(&"ui_cancel", JOY_BUTTON_B)
	var events := get_node_or_null("/root/Events")
	if events != null and not DisplayApplier.headless():
		events.shot_fired.connect(_on_shot)

func _on_shot(_weapon: Resource) -> void:
	if input_live() and not get_tree().paused:
		rumble(0.75, 0.35, 0.075)

## One knock of the controller, after `delay` seconds. Scaled by the setting "Vibration", nothing without a controller in the hand.
## A weaker one never cuts off a stronger one that still runs.
static func rumble(weak: float, strong: float, seconds: float, delay := 0.0) -> void:
	if not is_instance_valid(_me) or not using_pad or _me._last_pad < 0 or float(_me.settings.get_value(&"pad_vibration")) <= 0.0:
		return
	if delay > 0.0:
		_me._knocks.append([delay, weak, strong, seconds])
	else:
		_me._knock(weak, strong, seconds)

func _knock(weak: float, strong: float, seconds: float) -> void:
	if _shaking.z > 0.0:
		weak = maxf(weak, _shaking.x)
		strong = maxf(strong, _shaking.y)
		seconds = maxf(seconds, _shaking.z)
	_shaking = Vector3(weak, strong, seconds)
	var strength := float(settings.get_value(&"pad_vibration"))
	if _last_pad in Input.get_connected_joypads():
		Input.start_joy_vibration(_last_pad, minf(1.0, strength * weak), minf(1.0, strength * strong), seconds)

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
		_last_pad = event.device
	elif event is InputEventKey and event.pressed or event is InputEventMouseButton and event.pressed:
		using_pad = false
	elif event is InputEventMouseMotion and event.relative.length_squared() > 4.0:
		using_pad = false

func _process(dt: float) -> void:
	_shaking.z = maxf(0.0, _shaking.z - dt)
	for k: Array in _knocks.duplicate():
		k[0] -= dt
		if k[0] <= 0.0:
			_knocks.erase(k)
			_knock(k[1], k[2], k[3])
	if get_tree().paused or not input_live():
		latched.clear()
		return
	auto_sprint = settings.get_value(&"auto_sprint") == true
	for a in TOGGLED:
		var tog: bool = settings.get_value(TOGGLES[a]) == true
		enabled[a] = tog
		if tog:
			if Input.is_action_just_pressed(a):
				latched[a] = not latched.get(a, false)
		else:
			latched.erase(a)

## True when gameplay input should be read: mouse captured, or headless (no real mouse mode there, tests drive actions).
static func input_live() -> bool:
	return _ML.is_captured() or DisplayServer.get_name() == "headless"
