class_name Wire
extends RefCounted
## Compact binary packing for the net layer: protocol number, message types and a bounds-checked reader and writer.
## Objects never travel; every read is checked against the packet length.

const MAGIC := 0x4F4D          ## "OM"
## V13: every player owns his body, the host owns the rest (docs/multiplayer/ARCHITECTURE.md). V12 and older had a second
## set of co-op rules. The lobby server has its own compatibility version, see webrtc_transport.gd.
## V15: Push lays another chain for the same seed (docs/PUSH_HALLS.md).
const PROTOCOL := 15
const TICK_RATE := 120

## HELLO and REFUSE keep their first fields for ever: they tell two different versions that they differ.
enum Msg { HELLO = 1, WELCOME = 2, REFUSE = 3, BYE = 4, PING = 7, PONG = 8, READY = 20, PROGRESS = 21, SHARE = 22, ASK = 23,
	POSE = 24, UNITS = 25, PLACES = 26, SCENE = 27, CODE = 28 }
enum Refuse { VERSION = 1, PROTOCOL = 2, FULL = 3, BAD_HELLO = 5, KICKED = 6 }

static func display_name(raw: String) -> String:
	var clean := ""
	for ch in raw.strip_edges():
		if not (ch in " -_" or ch.is_valid_int() or ch.is_valid_unicode_identifier()):
			continue
		if clean.length() >= 16 or (clean + ch).to_utf8_buffer().size() > 24:
			break
		clean += ch
	return clean.strip_edges() if not clean.strip_edges().is_empty() else "Player"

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
	func variant(v: Variant) -> Writer:        ## plain values only
		var d := var_to_bytes(v)
		b.put_u32(d.size())
		b.put_data(d)
		return self
	func data() -> PackedByteArray:
		return b.data_array
	func size() -> int:
		return b.get_size()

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
	func variant() -> Variant:
		var n := u32()
		if n < 4 or n > NetRules.MAX_MESSAGE or not _need(n):
			bad = true
			return null
		return bytes_to_var(b.get_data(n)[1])
