class_name Wire
extends RefCounted
## Compact binary packing for the net layer: protocol constants, message types, size caps and bounds-checked
## reader/writer. Nothing here uses Variant object decoding; every read is checked against the packet length.

const MAGIC := 0x4F4D          ## "OM"
## Gameplay only. V8 replaces the Zombie co-op state with the round-based match (zones, stations, perks, traps, kick).
## V8 commands also carry the hook assist level and the grapple state carries the crosshair trail.
## V10: zombies in the co-op snapshot carry their wounds (docs/GORE.md). V9 belongs to the co-op combat branch.
## Signaling has a separate compatibility version in webrtc_transport.gd.
## V11: kick, hook and hazards in co-op (COMBAT, BODIES), hazard magnet level in the command.
const PROTOCOL := 11
const TICK_RATE := 120
const MAX_CMD_PACKET := 512    ## client -> host command packet cap (architecture section 8)
const MAX_REQ_PACKET := 2048   ## any other client -> host packet
const MAX_SNAP_PACKET := 1400  ## host -> client unreliable packet (stays under one MTU)
const MAX_CMDS_PER_PACKET := 16
const NO_SEQ := 0xFFFFFFFF

static func display_name(raw: String) -> String:
	var clean := ""
	for ch in raw.strip_edges():
		if not (ch in " -_" or ch.is_valid_int() or ch.is_valid_unicode_identifier()):
			continue
		if clean.length() >= 16 or (clean + ch).to_utf8_buffer().size() > 24:
			break
		clean += ch
	return clean.strip_edges() if not clean.strip_edges().is_empty() else "Player"

enum Msg { HELLO = 1, WELCOME = 2, REFUSE = 3, BYE = 4, SPAWN = 5, DESPAWN = 6, PING = 7, PONG = 8, CMDS = 9, SNAP = 10, DUEL = 11, COOP = 12, REMATCH = 13, COMBAT = 14, BODIES = 15 }
enum Refuse { VERSION = 1, PROTOCOL = 2, FULL = 3, SCHEMA = 4, BAD_HELLO = 5, KICKED = 6, NO_WORLD = 7, TIMEOUT = 8 }

## Quality bits of a remote player entry (`flags` u16): low 4 bits are Locomotion.State.
const F_STATE_MASK := 0x0F
const F_CROUCH := 0x10
const F_GRAPPLE := 0x20
const F_ALIVE := 0x40

class Writer extends RefCounted:
	var b := StreamPeerBuffer.new()
	func u8(v: int) -> Writer:
		b.put_u8(v & 0xFF)
		return self
	func u16(v: int) -> Writer:
		b.put_u16(v & 0xFFFF)
		return self
	func i16(v: int) -> Writer:
		b.put_16(clampi(v, -32768, 32767))
		return self
	func u32(v: int) -> Writer:
		b.put_u32(v & 0xFFFFFFFF)
		return self
	func f32(v: float) -> Writer:
		b.put_float(v)
		return self
	func f64(v: float) -> Writer:
		b.put_double(v)
		return self
	func vec3(v: Vector3) -> Writer:
		b.put_float(v.x)
		b.put_float(v.y)
		b.put_float(v.z)
		return self
	func text(s: String, cap := 120) -> Writer:
		var d := s.to_utf8_buffer()
		if d.size() > cap:
			d = d.slice(0, cap)
		b.put_u8(d.size())
		b.put_data(d)
		return self
	func bytes(d: PackedByteArray) -> Writer:
		b.put_data(d)
		return self
	func blob(d: PackedByteArray) -> Writer:   ## u16 length + data
		b.put_u16(d.size())
		b.put_data(d)
		return self
	func data() -> PackedByteArray:
		return b.data_array
	func size() -> int:
		return b.data_array.size()

class Reader extends RefCounted:
	var b := StreamPeerBuffer.new()
	var bad := false            ## set when a read ran past the end; every later read returns zero
	var total := 0
	func _init(d: PackedByteArray = PackedByteArray()) -> void:
		b.data_array = d
		total = d.size()
	func left() -> int:
		return total - b.get_position()
	func _need(n: int) -> bool:
		if bad or left() < n:
			bad = true
			return false
		return true
	func u8() -> int:
		return b.get_u8() if _need(1) else 0
	func u16() -> int:
		return b.get_u16() if _need(2) else 0
	func i16() -> int:
		return b.get_16() if _need(2) else 0
	func u32() -> int:
		return b.get_u32() if _need(4) else 0
	func f32() -> float:
		return b.get_float() if _need(4) else 0.0
	func f64() -> float:
		return b.get_double() if _need(8) else 0.0
	func vec3() -> Vector3:
		if not _need(12):
			return Vector3.ZERO
		return Vector3(b.get_float(), b.get_float(), b.get_float())
	func text() -> String:
		var n := u8()
		if not _need(n):
			return ""
		return b.get_data(n)[1].get_string_from_utf8() if n > 0 else ""
	func bytes(n: int) -> PackedByteArray:
		if n < 0 or not _need(n):
			return PackedByteArray()
		return b.get_data(n)[1] if n > 0 else PackedByteArray()
	func blob() -> PackedByteArray:
		return bytes(u16())

static func msg_type(d: PackedByteArray) -> int:
	return d[0] if d.size() > 0 else 0

# --- commands ------------------------------------------------------------------------

## What the host simulates and the client predicts: wire resolution, axes clamped to unit length, pitch inside +-90.
## Both sides run this exact function so the prediction uses the same numbers as the host.
static func normalize_cmd(c: InputCmd) -> InputCmd:
	var q := InputCmd.from_bytes(c.to_bytes())
	if q.move.length() > 1.0:
		q.move = q.move.normalized()
	q.pitch = clampf(q.pitch, -PI * 0.5, PI * 0.5)
	q.live = true
	return q

## CMDS packet: type, flags, first_seq u32, count u8, then `count` 11-byte bodies of consecutive sequence numbers.
static func encode_cmds(cmds: Array, flags := 0) -> PackedByteArray:
	var w := Writer.new()
	w.u8(Msg.CMDS).u8(flags)
	if cmds.is_empty():
		w.u32(0).u8(0)
		return w.data()
	w.u32((cmds[0] as InputCmd).seq).u8(cmds.size())
	for c: InputCmd in cmds:
		w.bytes(c.to_bytes().slice(4))
	return w.data()

## Returns {flags, first_seq, cmds: Array[InputCmd]} or {} when the packet is malformed.
static func decode_cmds(d: PackedByteArray) -> Dictionary:
	var r := Reader.new(d)
	if r.u8() != Msg.CMDS:
		return {}
	var flags := r.u8()
	var first := r.u32()
	var n := r.u8()
	if r.bad or n > MAX_CMDS_PER_PACKET or r.left() != n * 11:
		return {}
	var out: Array[InputCmd] = []
	for i in n:
		var body := r.bytes(11)
		var full := PackedByteArray()
		full.resize(4)
		full.encode_u32(0, (first + i) & 0xFFFFFFFF)
		full.append_array(body)
		var c := InputCmd.from_bytes(full)
		if c == null:
			return {}
		c.live = true
		out.append(c)
	return {"flags": flags, "first_seq": first, "cmds": out}

# --- remote player entries ------------------------------------------------------------

static func pack_flags(loco_state: int, crouching: bool, grappling: bool, alive: bool) -> int:
	return (loco_state & F_STATE_MASK) | (F_CROUCH if crouching else 0) | (F_GRAPPLE if grappling else 0) | (F_ALIVE if alive else 0)

## One other player: id u16, pos f32x3, vel i16x3 (cm/s), yaw u16, pitch i16, flags u16 (+ anchor f32x3 when grappling) = 29/41 B.
static func write_remote(w: Writer, e: Dictionary) -> void:
	w.u16(e["id"]).vec3(e["pos"])
	var v: Vector3 = e["vel"]
	w.i16(roundi(v.x * 100.0)).i16(roundi(v.y * 100.0)).i16(roundi(v.z * 100.0))
	w.u16(int(roundf(fposmod(e["yaw"], TAU) / InputCmd.YAW_STEP)) & 0xFFFF)
	w.i16(roundi(float(e["pitch"]) / InputCmd.PITCH_STEP))
	var f: int = e["flags"]
	w.u16(f)
	if f & F_GRAPPLE:
		w.vec3(e.get("anchor", Vector3.ZERO))

static func read_remote(r: Reader) -> Dictionary:
	var e := {}
	e["id"] = r.u16()
	e["pos"] = r.vec3()
	e["vel"] = Vector3(r.i16(), r.i16(), r.i16()) * 0.01
	e["yaw"] = r.u16() * InputCmd.YAW_STEP
	e["pitch"] = r.i16() * InputCmd.PITCH_STEP
	var f := r.u16()
	e["flags"] = f
	if f & F_GRAPPLE:
		e["anchor"] = r.vec3()
	return e
