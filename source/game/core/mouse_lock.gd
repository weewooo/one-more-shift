class_name MouseLock
extends RefCounted
## Mouse capture wrapper. With env FPS_NO_MOUSE_LOCK=1 (automated runs) the real cursor is never captured
## (no ClipCursor/warp); capture state is only faked so game/bot logic keeps working.

static var _fake_captured := false

static func _fake() -> bool:
	return OS.get_environment("FPS_NO_MOUSE_LOCK") == "1"

static func capture() -> void:
	if _fake():
		_fake_captured = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

static func release() -> void:
	_fake_captured = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

static func is_captured() -> bool:
	if _fake():
		return _fake_captured
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
