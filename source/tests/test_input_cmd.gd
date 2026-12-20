extends RefCounted
## Headless logic for MP-1: InputCmd wire format, ScriptedInputSource edges and repeat, seeded spread, state blobs.

func run() -> Array:
	var f: Array = []
	var c := InputCmd.new()
	c.seq = 123456
	c.move = Vector2(1.0, -0.5)
	c.yaw = 3.0
	c.pitch = -0.7
	c.set_held(InputCmd.B.JUMP | InputCmd.B.SPRINT)
	c.edges = InputCmd.B.KICK
	c.slot = 2
	var bytes := c.to_bytes()
	if bytes.size() != 15:
		f.append("wire size %d, expected 15" % bytes.size())
	var d := InputCmd.from_bytes(bytes)
	if d == null or d.seq != c.seq or d.buttons != c.buttons or d.edges != c.edges or d.slot != 2:
		f.append("round trip lost integer fields")
	elif absf(d.yaw - c.yaw) > InputCmd.YAW_STEP or absf(d.pitch - c.pitch) > InputCmd.PITCH_STEP or d.move.distance_to(c.move) > 0.01:
		f.append("round trip error too large (yaw %f pitch %f move %s)" % [d.yaw - c.yaw, d.pitch - c.pitch, d.move - c.move])
	if InputCmd.from_bytes(PackedByteArray([1, 2, 3])) != null:
		f.append("short buffer must not decode")
	if not c.equals(c.duplicate_cmd()):
		f.append("duplicate must equal the original")

	var list: Array[InputCmd] = []
	for i in 3:
		var k := InputCmd.new()
		k.buttons = InputCmd.B.JUMP if i == 1 else 0
		list.append(k)
	var src := ScriptedInputSource.new(list)
	var a := src.sample(10)
	var b := src.sample(11)
	var e := src.sample(12)
	var r := src.sample(13)
	if a.pressed(InputCmd.B.JUMP) or not b.pressed(InputCmd.B.JUMP) or e.pressed(InputCmd.B.JUMP):
		f.append("derived edges: jump press must show on exactly the first tick it is down")
	if a.seq != 10 or r.seq != 13 or src.misses != 1:
		f.append("seq / miss accounting wrong (misses %d)" % src.misses)
	if r.edges != 0:
		f.append("a repeated command must carry no edges")

	var p1 := NetRng.spread_phase(7, 1, 42)
	if p1 != NetRng.spread_phase(7, 1, 42):
		f.append("spread phase must be reproducible")
	if p1 == NetRng.spread_phase(7, 1, 43) or p1 == NetRng.spread_phase(7, 2, 42):
		f.append("spread phase must differ per shot and per peer")

	var l := Locomotion.new()
	l.tuning = load("res://game/data/default_movement.tres")
	l.air_jumps_left = 0
	l._slide_t = 0.37
	l._wallrunning = true
	l._wall_n = Vector3(1, 0, 0)
	l._wall_id = 99
	var blob := l.export_state()
	var m := Locomotion.new()
	m.tuning = l.tuning
	m.import_state(blob)
	if m.air_jumps_left != 0 or not is_equal_approx(m._slide_t, 0.37) or not m._wallrunning or m._wall_n != Vector3(1, 0, 0):
		f.append("locomotion state did not survive export/import")
	if m._wall_id != 0:
		f.append("collider ids must not cross export/import")
	l.free()
	m.free()
	return f
