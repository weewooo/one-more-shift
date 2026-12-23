class_name RemotePlayer
extends Node3D
## Presentation of another player on a client: a node that follows an InterpBuffer filled from host snapshots.
const Body := preload("res://game/net/remote_body.gd")
const INTERP_DELAY := 2.5 / 30.0   ## 2.5 snapshot intervals behind the newest data
const PALETTE: Array[Color] = [Color("4291c2"), Color("d47c30"), Color("39ab8a"), Color("b7628f")]

var net_id := 0
var buf := InterpBuffer.new()
var last: Dictionary = {}       ## last applied sample (pos, vel, yaw, pitch, flags)
var body: Body

static func color_for(id: int) -> Color:
	return PALETTE[id % PALETTE.size()]

static func make_body(color: Color, id := 1) -> Body:
	var model := Body.new()
	model.name = "Operator"
	model.accent = color
	model.number = id
	return model

static func create(id: int) -> RemotePlayer:
	var r := RemotePlayer.new()
	r.net_id = id
	r.name = "RemotePlayer%d" % id
	r.body = make_body(color_for(id), id)
	r.add_child(r.body)
	return r

func push_sample(host_time: float, e: Dictionary) -> void:
	buf.push(host_time, e)

## Place the node at host time `t` (already delayed by the caller).
func apply(t: float) -> void:
	var s := buf.sample(t)
	if s.is_empty():
		return
	last = s
	global_position = s["pos"]
	rotation.y = float(s["yaw"])
	visible = (int(s["flags"]) & Wire.F_ALIVE) != 0
	body.velocity = s["vel"]
	body.pitch = s["pitch"]
	body.crouched = (int(s["flags"]) & Wire.F_CROUCH) != 0
	body.stepping = (int(s["flags"]) & Wire.F_STATE_MASK) in [Locomotion.State.GROUND, Locomotion.State.SPRINT, Locomotion.State.CROUCH, Locomotion.State.WALLRUN]
