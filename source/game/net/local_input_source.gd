class_name LocalInputSource
extends InputSource
## Samples Input, ToggleState and the camera rig once at the start of a physics tick.
## Recording and networking consume the resolved command.

var rig: CameraRig
var menu_open := false:
	set(value):
		menu_open = value
		if value:
			_dash_tick = -1
var _dash_tick := -1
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

## Only the local sampler queues a tap. Prediction, host and replay all see
## the same single edge, even if the player already released the button.
func dash_edge(tick: int, pressed: bool, live: bool, ready: bool) -> bool:
	if not live:
		_dash_tick = -1
		return false
	if pressed:
		_dash_tick = tick
	if _dash_tick < 0:
		return false
	if tick < _dash_tick or (tick - _dash_tick) * 10 > Engine.physics_ticks_per_second:
		_dash_tick = -1
		return false
	if not ready:
		return false
	_dash_tick = -1
	return true

func _sample_dash(tick: int, live: bool) -> bool:
	var pressed := live and _just(&"combat_roll")
	if not pressed and _dash_tick < 0:
		return false
	if rig == null or rig.player == null or rig.locomotion == null:
		return dash_edge(tick, pressed, live, true)
	var motion := rig.locomotion
	var alive := not (rig.player is Player and (rig.player as Player).dead)
	# Locomotion ticks cooldown and processes slide / rope release before the roll.
	var dt := 1.0 / Engine.physics_ticks_per_second
	var rope := motion.grapple
	var blocked := rope != null and rope.is_active() and (_down(&"grapple") or rope._age + dt <= motion.tuning.grapple_min_hold)
	var ready := motion.roll_cooldown < dt + 0.00001 \
		and rig.player.is_on_floor() and not motion.is_wallrunning() and not motion.is_mantling() \
		and not (motion.is_sliding() and ToggleState.active(&"crouch")) and not blocked
	return dash_edge(tick, pressed, live and alive, ready)

func sample(tick: int) -> InputCmd:
	var live := not menu_open and ToggleState.input_live()
	var dash := _sample_dash(tick, live)
	var c := InputCmd.new()
	c.seq = tick
	c.live = live

	if rig != null:
		c.yaw = rig.yaw
		c.pitch = rig.pitch
	c.assist = clampi(int(GameSettings.get_value(HookAssist.SETTING)), 0, 3)
	c.magnet = clampi(int(GameSettings.get_value(HazardMagnet.SETTING)), 0, 3)
	if menu_open:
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
		if dash:
			c.edges |= InputCmd.B.ROLL
		_edge(c, InputCmd.B.GRENADE, &"grenade")
		_edge(c, InputCmd.B.PICKUP, &"weapon_pickup")
		if _down(&"weapon_pickup") and rig != null and rig.is_inside_tree() and rig.get_tree().get_meta(&"oms_survival", false):
			c.set_held(InputCmd.B.PICKUP, true)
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
