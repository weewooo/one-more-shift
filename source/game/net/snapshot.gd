class_name Snapshot
extends RefCounted
## Host -> client state packet (unreliable, ~30 Hz): the receiver's own authoritative state with the last command it
## executed (`ack_seq`), plus the other players. Layout: type u8, host_tick u32, ack_seq u32, has_owner u8, owner sim state
## (SimCodec), count u8, count remote entries (Wire.write_remote).

var host_tick := 0
var ack_seq := -1                 ## last command of this client the host executed, -1 = none yet
var owner_state: Dictionary = {}  ## Player.export_sim_state() shape; {} when absent
var remotes: Array[Dictionary] = []

static func encode(host_tick_: int, ack: int, owner_st: Dictionary, entries: Array) -> PackedByteArray:
	var w := Wire.Writer.new()
	w.u8(Wire.Msg.SNAP).u32(host_tick_).u32(Wire.NO_SEQ if ack < 0 else ack)
	if owner_st.is_empty():
		w.u8(0)
	else:
		w.u8(1)
		SimCodec.write_sim(w, owner_st)
	var count_at := w.size()
	w.u8(0)
	var n := 0
	for e: Dictionary in entries:
		if w.size() + 45 > Wire.MAX_SNAP_PACKET:
			break
		Wire.write_remote(w, e)
		n += 1
	var d := w.data()
	d[count_at] = n
	return d

static func decode(d: PackedByteArray) -> Snapshot:
	var r := Wire.Reader.new(d)
	if r.u8() != Wire.Msg.SNAP:
		return null
	var s := Snapshot.new()
	s.host_tick = r.u32()
	var ack := r.u32()
	s.ack_seq = -1 if ack == Wire.NO_SEQ else ack
	if r.u8() == 1:
		s.owner_state = SimCodec.read_sim(r)
		if s.owner_state.is_empty():
			return null
	var n := r.u8()
	for _i in n:
		var e := Wire.read_remote(r)
		if r.bad:
			return null
		s.remotes.append(e)
	return s
