class_name LocalInputSource
extends InputSource
## Samples Input, ToggleState and the camera rig once at the start of a physics tick. Same values the gameplay scripts
## used to read themselves, so single-player behaviour is unchanged. `record` keeps every command for replay.

var rig: CameraRig
var menu_open := false
var record := false
var recording: Array[InputCmd] = []

func _init(camera_rig: CameraRig = null) -> void:
	rig = camera_rig
	handles_events = true

static func _has(a: StringName) -> bool:
	return InputMap.has_action(a)

static func _down(a: StringName) -> bool:
	return _has(a) and Input.is_action_pressed(a)

static func _just(a: StringName) -> bool:
	return _has(a) and Input.is_action_just_pressed(a)

func sample(tick: int) -> InputCmd:
	var c := InputCmd.new()
	c.seq = tick
	c.live = ToggleState.input_live()

	if rig != null:
		c.yaw = rig.yaw
		c.pitch = rig.pitch
	if menu_open:
		c.live = false
		return c
	if c.live:
		c.move = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		c.set_held(InputCmd.B.JUMP, _down(&"jump"))
		c.set_held(InputCmd.B.SPRINT, ToggleState.active(&"sprint"))
		c.set_held(InputCmd.B.CROUCH, ToggleState.active(&"crouch"))
		c.set_held(InputCmd.B.ADS, ToggleState.active(&"ads"))
		c.set_held(InputCmd.B.FIRE, _down(&"fire"))
		c.set_held(InputCmd.B.GRAPPLE, _down(&"grapple"))
		c.set_held(InputCmd.B.KICK, _down(&"kick"))
		c.set_held(InputCmd.B.ROLL, _down(&"combat_roll"))
		c.set_held(InputCmd.B.GRENADE, _down(&"grenade"))
		_edge(c, InputCmd.B.KICK, &"kick")
		_edge(c, InputCmd.B.ROLL, &"combat_roll")
		_edge(c, InputCmd.B.GRENADE, &"grenade")
		_edge(c, InputCmd.B.PICKUP, &"weapon_pickup")
		_edge(c, InputCmd.B.RELOAD, &"reload")
		_edge(c, InputCmd.B.FIRE, &"fire")
		_edge(c, InputCmd.B.GRAPPLE, &"grapple")
		_edge(c, InputCmd.B.SWAP_NEXT, &"weapon_next")
		_edge(c, InputCmd.B.SWAP_PREV, &"weapon_prev")
		c.slot = 1 if _just(&"weapon_1") else (2 if _just(&"weapon_2") else 0)
	if record:
		recording.append(c.duplicate_cmd())
	return c

static func _edge(c: InputCmd, bit: int, action: StringName) -> void:
	if _just(action):
		c.edges |= bit

func resolve_now(action: StringName, _cmd: InputCmd) -> bool:
	return not menu_open and ToggleState.input_live() and ToggleState.active(action)

func unlatch(action: StringName) -> void:
	ToggleState.latched.erase(action)
