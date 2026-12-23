class_name NetLocalSource
extends InputSource
## Wraps the local player's real source (keyboard or script) on a networked client. Every command is brought to wire
## resolution before the player simulates it, so the prediction runs the same numbers the host will receive, and each
## one is reported to `sink` (PlayerNet keeps the history and the outgoing queue).

var inner: InputSource
var sink := Callable()
var waiting := false          ## still building the map: stand still
var ready := false            ## tells the host that this peer can play, see InputCmd.B.READY

func _init(src: InputSource) -> void:
	set_inner(src)
	sim_yaw_from_cmd = true

func set_inner(src: InputSource) -> void:
	inner = src
	handles_events = src.handles_events
	drives_look = src.drives_look

func sample(tick: int) -> InputCmd:
	var raw := inner.sample(tick)
	var c := Wire.normalize_cmd(raw)
	c.live = raw.live
	if waiting:
		c.move = Vector2.ZERO
		c.buttons = 0
		c.edges = 0
		c.slot = 0
	c.set_held(InputCmd.B.READY, ready)
	c.seq = tick
	if sink.is_valid():
		sink.call(c)
	return c

func resolve_now(action: StringName, cmd: InputCmd) -> bool:
	return inner.resolve_now(action, cmd)

func unlatch(action: StringName) -> void:
	inner.unlatch(action)
