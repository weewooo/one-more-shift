class_name SimCodec
extends RefCounted
## Schema-based packing of Player.export_sim_state(): no per-value tags. The schema (sorted key names and value types)
## comes from the default values of Locomotion and Grapple, so host and client derive the same one from the same code;
## `schema_hash()` goes into the handshake so a build with a different state layout is refused instead of misread.

class Schema extends RefCounted:
	var keys: Array[StringName] = []
	var types: Array[int] = []
	var n_bool := 0

	func _init(d: Dictionary = {}) -> void:
		# StringName ordering depends on the process. The wire format needs lexical order.
		var names := PackedStringArray(d.keys())
		names.sort()
		for k in names:
			var t := typeof(d[k])
			if t == TYPE_STRING:
				t = TYPE_STRING_NAME
			if not (t in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_STRING_NAME]):
				push_error("SimCodec: unsupported state type %d for key %s" % [t, k])
				continue
			keys.append(StringName(k))
			types.append(t)
			if t == TYPE_BOOL:
				n_bool += 1

	func hash_value() -> int:
		var s := ""
		for i in keys.size():
			s += "%s:%d;" % [keys[i], types[i]]
		return s.hash() & 0xFFFFFFFF

	func encode(d: Dictionary, w: Wire.Writer) -> void:
		var bb := PackedByteArray()
		bb.resize((n_bool + 7) / 8)
		var bi := 0
		for i in keys.size():
			if types[i] == TYPE_BOOL:
				if bool(d.get(keys[i], false)):
					bb[bi >> 3] = bb[bi >> 3] | (1 << (bi & 7))
				bi += 1
		w.bytes(bb)
		for i in keys.size():
			var v: Variant = d.get(keys[i])
			match types[i]:
				TYPE_INT: SimCodec._put_vint(w, int(v) if v != null else 0)
				TYPE_FLOAT: w.f32(float(v) if v != null else 0.0)
				TYPE_VECTOR2:
					var p: Vector2 = v if v is Vector2 else Vector2.ZERO
					w.f32(p.x).f32(p.y)
				TYPE_VECTOR3: w.vec3(v if v is Vector3 else Vector3.ZERO)
				TYPE_STRING_NAME: w.text(str(v) if v != null else "", 40)

	func decode(r: Wire.Reader) -> Dictionary:
		var out := {}
		var bb := r.bytes((n_bool + 7) / 8)
		var bi := 0
		for i in keys.size():
			match types[i]:
				TYPE_BOOL:
					out[keys[i]] = (not bb.is_empty()) and ((bb[bi >> 3] >> (bi & 7)) & 1) == 1
					bi += 1
				TYPE_INT: out[keys[i]] = SimCodec._get_vint(r)
				TYPE_FLOAT: out[keys[i]] = r.f32()
				TYPE_VECTOR2: out[keys[i]] = Vector2(r.f32(), r.f32())
				TYPE_VECTOR3: out[keys[i]] = r.vec3()
				TYPE_STRING_NAME: out[keys[i]] = StringName(r.text())
		return out

static func _put_vint(w: Wire.Writer, v: int) -> void:
	var z := (v << 1) ^ (v >> 63)
	while z >= 0x80 or z < 0:
		w.u8((z & 0x7F) | 0x80)
		z = (z >> 7) & 0x01FFFFFFFFFFFFFF
	w.u8(z)

static func _get_vint(r: Wire.Reader) -> int:
	var z := 0
	var shift := 0
	for _i in 10:
		var b := r.u8()
		z |= (b & 0x7F) << shift
		if b & 0x80 == 0 or r.bad:
			break
		shift += 7
	return (z >> 1) ^ -(z & 1)

static var _loco_schema: Schema
static var _grapple_schema: Schema

static func loco_schema() -> Schema:
	if _loco_schema == null:
		var n := Locomotion.new()
		var d := {}
		for k in Locomotion.STATE_KEYS:
			d[k] = n.get(k)
		n.free()
		_loco_schema = Schema.new(d)
	return _loco_schema

static func grapple_schema() -> Schema:
	if _grapple_schema == null:
		var n := Grapple.new()
		var d := {}
		for k in Grapple.STATE_KEYS:
			d[k] = n.get(k)
		n.free()
		_grapple_schema = Schema.new(d)
	return _grapple_schema

static func schema_hash() -> int:
	return (loco_schema().hash_value() * 31 + grapple_schema().hash_value()) & 0xFFFFFFFF

## Player.export_sim_state() -> bytes (pos, vel, tick, loco, grapple).
static func pack_sim(st: Dictionary) -> PackedByteArray:
	var w := Wire.Writer.new()
	w.vec3(st["pos"]).vec3(st["vel"]).u32(int(st["tick"]))
	var ld: Variant = bytes_to_var(st["loco"])
	var gd: Variant = bytes_to_var(st["grapple"])
	loco_schema().encode(ld if ld is Dictionary else {}, w)
	grapple_schema().encode(gd if gd is Dictionary else {}, w)
	return w.data()

static func write_sim(w: Wire.Writer, st: Dictionary) -> void:
	w.bytes(pack_sim(st))

## Inverse of pack_sim; {} when the data is short. The result feeds Player.import_sim_state().
static func unpack_sim(d: PackedByteArray) -> Dictionary:
	return read_sim(Wire.Reader.new(d))

static func read_sim(r: Wire.Reader) -> Dictionary:
	var st := {}
	st["pos"] = r.vec3()
	st["vel"] = r.vec3()
	st["tick"] = r.u32()
	var ld := loco_schema().decode(r)
	var gd := grapple_schema().decode(r)
	if r.bad:
		return {}
	st["loco"] = var_to_bytes(ld)
	st["grapple"] = var_to_bytes(gd)
	return st

## Quick comparison facts of a state (loco state enum, grapple phase) without unpacking the blobs again.
static func flags_of(st: Dictionary) -> Vector2i:
	var ld: Variant = bytes_to_var(st["loco"])
	var gd: Variant = bytes_to_var(st["grapple"])
	return Vector2i(int((ld as Dictionary).get(&"state", 0)) if ld is Dictionary else 0, int((gd as Dictionary).get(&"phase", 0)) if gd is Dictionary else 0)
