class_name ScriptedInputSource
extends InputSource
## Feeds prepared commands: tests, replays of a recorded run, and (later) the host-side jitter buffer of a remote player.
## `cmds` is indexed by sample order (cmds[0] is the first tick sampled). Past the end the last command repeats with its
## edges cleared. With `derive_edges`, a button that goes from up to down since the previous command also gets an edge.

var cmds: Array[InputCmd] = []
var derive_edges := true
var misses := 0
var _i := 0
var _last: InputCmd = InputCmd.new()
var _prev_buttons := 0

func _init(list: Array[InputCmd] = []) -> void:
	cmds = list
	drives_look = true

func push(c: InputCmd) -> void:
	cmds.append(c)

func rewind(index := 0) -> void:
	_i = index
	_prev_buttons = 0

func sample(tick: int) -> InputCmd:
	var c: InputCmd
	if _i < cmds.size():
		c = cmds[_i].duplicate_cmd()
	else:
		c = _last.repeated(tick)
		misses += 1
	_i += 1
	c.seq = tick
	if derive_edges:
		c.edges |= c.buttons & ~_prev_buttons
	_prev_buttons = c.buttons
	_last = c
	return c

static func neutral() -> InputCmd:
	return InputCmd.new()
