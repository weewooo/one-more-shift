extends "res://game/ui/menu_page.gd"
## The question of speed_watch.gd: a lighter preset, or everything stays. Asked once.
signal answered(yes: bool)

const _ML := preload("res://game/core/mouse_lock.gd")
const SETTLE := 0.6            ## s before anything counts, and not before the hand has been quiet for QUIET
const QUIET := 0.25            ## the last shots of a fight never answer

var armed := false
var _fps := 0.0
var _to := 0
var _in_run := false
var _age := 0.0
var _still := 0.0
var _before: Control           ## what had the focus in the menu below

func setup(fps: float, to: int, in_run: bool) -> void:
	_fps = fps
	_to = to
	_in_run = in_run
	process_mode = PROCESS_MODE_ALWAYS

func _ready() -> void:
	_before = get_viewport().gui_get_focus_owner()
	if _in_run:
		get_tree().paused = true
		_ML.release()
	super()
	content.find_child("Switch", true, false).grab_focus()

func _fill() -> void:
	var now := GameSettings.PRESET_NAMES[int(GameSettings.get_value(&"gfx_preset"))]
	var then := GameSettings.PRESET_NAMES[_to]
	masthead("GAME SPEED")
	headline("%d FPS" % roundi(_fps))
	sentence("The picture quality %s is too much for this PC." % now, 188.0, 60.0)
	var yes := row("Switch", "SWITCH TO %s" % then.to_upper(), "FASTER", _answer.bind(true), 262.0,
			"Less light, fewer shadows, a softer picture. Enemies, rooms and controls stay the same. You can change it back in Options, Picture.", true)
	var no := row("Keep", "KEEP %s" % now.to_upper(), "", _answer.bind(false), 330.0,
			"Nothing changes and the game does not ask again. Quality is in Options, Picture.", true)
	for pair: Array in [[yes, no], [no, yes]]:          # the menu below never gets the focus
		var own: NodePath = pair[0].get_path_to(pair[0])
		var other: NodePath = pair[0].get_path_to(pair[1])
		pair[0].focus_neighbor_left = own
		pair[0].focus_neighbor_right = own
		for side_name in ["focus_neighbor_top", "focus_neighbor_bottom", "focus_next", "focus_previous"]:
			pair[0].set(side_name, other)

func _process(delta: float) -> void:
	super(delta)
	_age += minf(delta, 0.1)
	_still += minf(delta, 0.1)
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_still = 0.0
	armed = armed or (_age > SETTLE and _still > QUIET)

func _input(event: InputEvent) -> void:
	var press := (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed()
	if press and not armed:
		_still = 0.0
		get_viewport().set_input_as_handled()
	elif armed and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		_answer(false)

func _answer(yes: bool) -> void:
	if not armed or is_queued_for_deletion():
		return
	if _in_run:
		get_tree().paused = false
		_ML.capture()
	elif is_instance_valid(_before) and _before.is_visible_in_tree():
		_before.grab_focus()
	answered.emit(yes)
