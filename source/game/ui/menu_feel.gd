extends Node
## Every menu answers the hand: marking, pressing, going back, a slider. One node for all pages, the title included, so no
## page has to remember it. Child of ToggleState (always there). Sounds only follow what the player does: a page that opens and
## marks its first row stays silent. Values: game/fx/juice.gd.

const Juice := preload("res://game/fx/juice.gd")
const Sound := preload("res://game/fx/juice_sound.gd")
const HAND := 0.12           ## s after a key, stick or mouse movement in which a new mark was the player's doing
const BACK_WORDS := ["BACK", "RESUME", "CANCEL", "CLOSE", "LEAVE"]
const GO_WORDS := ["RETRY", "RESTART", "START"]      ## a word that begins so starts a run, as does "Alone" on the mode page

var marks := 0               ## tests
var presses := 0
var backs := 0
var ticks := 0
var _hand := -10.0
var _tick := -10.0
var _last_mark := -10.0
var _quiet := -10.0          ## a press has just sounded: the mark it causes on the next page stays silent
var _cancel: Control
var _watch := 0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_wire)
	Sound.me()                       # ready before the first signal is needed
	set_process(false)

func _now() -> float:
	return Time.get_ticks_msec() * 0.001

func _wire(n: Node) -> void:
	if not (n is BaseButton or n is Slider or n is Control and n.has_signal(&"picked")) or n.has_meta(&"feel"):
		return
	n.set_meta(&"feel", true)
	var c := n as Control
	c.focus_entered.connect(_marked.bind(c))
	if n is BaseButton:
		c.mouse_entered.connect(_hovered.bind(c))
		n.pressed.connect(_pressed.bind(c))
	elif n is Slider:
		n.value_changed.connect(_slid.bind(c))

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if event.relative != Vector2.ZERO:
			_hand = _now()
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventMouseButton or event is InputEventAction:
		if event.is_pressed() or event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
			_hand = _now()
			if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
				_cancel = get_viewport().gui_get_focus_owner()
				if _cancel != null and _cancel.is_visible_in_tree():
					_watch = 3
					set_process(true)

## Esc or B counts as "back" only when something really closed.
func _process(_dt: float) -> void:
	_watch -= 1
	if not is_instance_valid(_cancel) or not _cancel.is_visible_in_tree():
		_watch = 0
		_back()
	if _watch <= 0:
		_cancel = null
		set_process(false)

func _back() -> void:
	if _now() - _quiet < 0.1 or not Juice.on(&"menu"):
		return
	_quiet = _now()
	backs += 1
	Sound.play(&"ui_click", 0.78, -2.0, 0.0, &"UI")

func _marked(c: Control) -> void:
	var now := _now()
	if now - _hand > HAND or now - _quiet < 0.15 or not c.is_visible_in_tree() or not Juice.on(&"menu"):
		return
	if now - _last_mark < Juice.MARK_GAP:
		return
	_last_mark = now
	marks += 1
	Sfx.play(&"ui_hover", 0.03)

## Buttons that take the mark under the mouse sound through _marked.
func _hovered(c: Control) -> void:
	if (c as BaseButton).disabled:
		return
	if not c.has_focus():
		Sfx.play(&"ui_hover", 0.03)

func _pressed(c: Control) -> void:
	presses += 1
	_quiet = _now()
	if not Juice.on(&"menu"):
		Sfx.play(&"ui_click", 0.03)
		return
	var word := str(c.get("text")) if c.get("text") is String else ""
	if c.get("title") is String and word.is_empty():
		word = c.get("title")
	if word == "ALONE" or GO_WORDS.any(func(go: String) -> bool: return word.to_upper().begins_with(go)):
		Sound.play(&"juice_press_lock", 1.0, 0.0, 0.0, &"UI")
		Sound.play(&"juice_relay_up", 1.0, -3.0, 0.075, &"UI")
		Juice.pad(&"go")
	elif word in BACK_WORDS or String(c.name) in ["Back", "Leave"]:
		backs += 1
		Sound.play(&"ui_click", 0.78, -2.0, 0.0, &"UI")
	else:
		Sfx.play(&"ui_click", 0.03)
	press_light(c)

## The pressed word lights up for a moment. Nothing moves, so nothing can be missed by a second click.
static func press_light(c: Control) -> void:
	if not c.is_inside_tree() or not c.is_visible_in_tree():
		return
	c.self_modulate = Color(Juice.PRESS_LIGHT, Juice.PRESS_LIGHT, Juice.PRESS_LIGHT, 1.0)
	var tw := c.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(c, "self_modulate", Color.WHITE, Juice.PRESS_TIME)

func _slid(_v: float, c: Control) -> void:
	var now := _now()
	if now - _hand > HAND or now - _tick < Juice.SLIDER_GAP or not c.has_focus() or not Juice.on(&"menu"):
		return
	_tick = now
	ticks += 1
	Sound.play(&"ui_hover", 1.18, -3.0, 0.0, &"UI")
