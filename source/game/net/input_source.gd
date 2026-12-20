class_name InputSource
extends RefCounted
## Produces the command for a physics tick. The base class is a neutral source; see LocalInputSource (keyboard, mouse,
## pad) and ScriptedInputSource (replay, tests, and later the host-side buffer of a remote player).

## True when the owner also receives raw input events (the weapon holder then keeps its shoot-at-input-time path).
var handles_events := false
## True when the source dictates the view direction (the camera rig is placed from the command each tick).
var drives_look := false
## True when the simulation takes its yaw from the command instead of the camera rig (networked prediction and replay).
var sim_yaw_from_cmd := false

func sample(tick: int) -> InputCmd:
	var c := InputCmd.new()
	c.seq = tick
	return c

## Current resolved held state of a toggleable action (sprint / crouch / ads), used when a state reset re-reads it.
func resolve_now(action: StringName, cmd: InputCmd) -> bool:
	return cmd != null and cmd.held(bit_of(action))

## Locomotion asks the source to drop a latched toggle (a slide ending stands the player up).
func unlatch(_action: StringName) -> void:
	pass

static func bit_of(action: StringName) -> int:
	match action:
		&"sprint": return InputCmd.B.SPRINT
		&"crouch": return InputCmd.B.CROUCH
		&"ads": return InputCmd.B.ADS
	return 0

## The command driving `n` (a Player or one of its parts); a neutral command when there is none yet.
static func cmd_of(n: Node) -> InputCmd:
	if n != null:
		var c: Variant = n.get(&"cmd")
		if c is InputCmd:
			return c
	return InputCmd.new()

static func source_of(n: Node) -> InputSource:
	if n != null:
		var s: Variant = n.get(&"input")
		if s is InputSource:
			return s
	return null
