extends RefCounted
## An early press belongs to local sampling. Prediction and replay must only see
## the one command on which the dash can actually start.

func run() -> Array:
	var failures := []
	var input_script := load("res://game/net/local_input_source.gd") as GDScript
	if input_script == null or not input_script.can_instantiate():
		return ["LocalInputSource failed to compile for dash sampling"]
	var source = input_script.new()
	var window := floori(Engine.physics_ticks_per_second * 0.1)
	if source.dash_edge(0, false, true, true):
		failures.append("Spurious dash on first sample")
	if not source.dash_edge(1, true, true, true) or source.dash_edge(2, false, true, true):
		failures.append("Ready dash must fire exactly once")
	if source.dash_edge(3, true, true, false) or not source.dash_edge(3 + window, false, true, true):
		failures.append("Buffered dash missed final eligible tick")
	var t := 4 + window
	if source.dash_edge(t, true, true, false) or source.dash_edge(t + window + 1, false, true, true):
		failures.append("Expired dash fired")
	t += window + 2
	source.dash_edge(t, true, true, false)
	if source.dash_edge(t + 1, true, false, true) or source.dash_edge(t + 2, false, true, true):
		failures.append("Dash survived input loss or fired while menu owned input")
	# Opening and closing pause may not advance physics by a single tick.
	t += 3
	source.dash_edge(t, true, true, false)
	source.menu_open = true
	source.menu_open = false
	if source.dash_edge(t + 1, false, true, true):
		failures.append("Pause retained a buffered dash")
	var predicted: Array[InputCmd] = []
	for i in 3:
		var cmd := InputCmd.new()
		cmd.seq = t + 3 + i
		cmd.move = Vector2.LEFT
		if source.dash_edge(cmd.seq, i == 0, true, i > 0):
			cmd.edges |= InputCmd.B.ROLL
		predicted.append(Wire.normalize_cmd(cmd))
	var packet := Wire.encode_cmds(predicted)
	var decoded := Wire.decode_cmds(packet)
	if packet.size() != 7 + 3 * 11 or decoded.is_empty() or decoded.cmds.size() != 3:
		failures.append("Dash changed multiplayer command layout")
	else:
		for i in 3:
			var replay: InputCmd = decoded.cmds[i]
			if not replay.equals(predicted[i]) or replay.pressed(InputCmd.B.ROLL) != (i == 1):
				failures.append("Predicted and replayed dash disagree on sample %d" % i)
			if replay.repeated(replay.seq + 1).pressed(InputCmd.B.ROLL):
				failures.append("Packet loss repeated a dash")
	# PlayerAudio connects to Events. Load it after autoload registration,
	# without creating a player or starting an audio stream.
	var audio := load("res://game/player/player_audio.gd") as GDScript
	if audio == null or not audio.can_instantiate():
		failures.append("PlayerAudio failed to compile for directional dash pitch")
		return failures
	var lateral: float = audio.dash_pitch(Vector3.LEFT)
	if not is_equal_approx(lateral, audio.dash_pitch(Vector3.RIGHT)) or not (audio.dash_pitch(Vector3.FORWARD) > lateral and lateral > audio.dash_pitch(Vector3.BACK)):
		failures.append("Directional dash pitch mismatch")
	return failures
