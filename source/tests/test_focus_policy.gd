extends RefCounted

func run() -> Array:
	var failures := []
	var old_env := OS.get_environment("FPS_NO_MOUSE_LOCK")
	var had_env := OS.has_environment("FPS_NO_MOUSE_LOCK")
	OS.set_environment("FPS_NO_MOUSE_LOCK", "1")
	MouseLock.capture()
	Input.action_press(&"move_forward")
	Input.action_press(&"fire")
	ToggleState.latched[&"sprint"] = true
	MouseLock._focus_out()
	if MouseLock.is_captured() or Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		failures.append("cursor remained captured outside the game")
	if Input.is_action_pressed(&"move_forward") or Input.is_action_pressed(&"fire") or not ToggleState.latched.is_empty():
		failures.append("held input or toggle survived focus loss")
	MouseLock._focus_in()
	if not MouseLock.is_captured():
		failures.append("gameplay capture was not restored")
	MouseLock._focus_out()
	MouseLock.capture()
	if MouseLock.is_captured():
		failures.append("background capture was allowed")
	MouseLock.release()
	MouseLock._focus_in()
	if MouseLock.is_captured():
		failures.append("menu cursor was recaptured on focus return")
	if had_env:
		OS.set_environment("FPS_NO_MOUSE_LOCK", old_env)
	else:
		OS.unset_environment("FPS_NO_MOUSE_LOCK")
	return failures
