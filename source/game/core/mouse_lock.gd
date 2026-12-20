class_name MouseLock
extends RefCounted
## Mouse capture wrapper. With env FPS_NO_MOUSE_LOCK=1 (automated runs) the real cursor is never captured
## (no ClipCursor/warp); capture state is only faked so game/bot logic keeps working.

static var _requested := false
static var _focused := true

static func _fake() -> bool:
	return OS.get_environment("FPS_NO_MOUSE_LOCK") == "1"

static func capture() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not _fake() and not tree.root.focus_exited.is_connected(_focus_out):
		tree.root.focus_exited.connect(_focus_out)
		tree.root.focus_entered.connect(_focus_in)
		_focused = tree.root.has_focus()
	_requested = true
	_apply()

static func release() -> void:
	_requested = false
	_apply()

static func _focus_out() -> void:
	_focused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for action in InputMap.get_actions():
		if Input.is_action_pressed(action):
			Input.action_release(action)
	ToggleState.latched.clear()

static func _focus_in() -> void:
	_focused = true
	_apply()

static func _apply() -> void:
	# Menus can open while the window is inactive, including in an unpaused network game.
	var lock := _requested and _focused and not _fake()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if lock else Input.MOUSE_MODE_VISIBLE

static func is_captured() -> bool:
	return _requested and _focused and (_fake() or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
