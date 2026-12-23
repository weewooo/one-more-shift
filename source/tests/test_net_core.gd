extends RefCounted
## Headless logic tests of the net layer's pure parts: wire packing and caps, the sim-state codec, the command jitter
## buffer, the interpolation buffer, the clock, ids and the SimLink degradation (with a fake clock and a fake transport).

class FakeTransport extends NetTransport:
	var sent: Array = []
	var inbox: Array = []
	func send(peer: int, channel: int, reliable: bool, data: PackedByteArray) -> void:
		sent.append([peer, channel, reliable, data])
	func take_packets() -> Array:
		var o := inbox
		inbox = []
		return o
	func open_host(_cfg: Dictionary) -> Error:
		return OK
	func open_client(_cfg: Dictionary) -> Error:
		return OK
	func is_open() -> bool:
		return true

func run() -> Array:
	var f: Array = []
	if Wire.display_name("日本語") != "日本語": f.append("Unicode name")
	if Wire.display_name("  Noël-42   ") != "Noël-42" or Wire.display_name("[!]") != "Player":
		f.append("display name must retain safe letters and exclude markup")
	if Wire.display_name("Ä".repeat(18)).to_utf8_buffer().size() > 24 or Wire.display_name("x".repeat(24)).length() != 16:
		f.append("display name exceeds character or wire budget")
	_wire(f)
	_cmds(f)
	_codec(f)
	_jitter(f)
	_interp(f)
	_clock(f)
	_ids(f)
	_simlink(f)
	_session_checks(f)
	_slow_pc(f)
	return f

func _wire(f: Array) -> void:
	var w := Wire.Writer.new()
	w.u8(200).u16(65000).i16(-1234).u32(4000000000).f32(1.5).f64(2.25).vec3(Vector3(1, 2, 3)).text("héllo", 40).blob(PackedByteArray([1, 2, 3]))
	var r := Wire.Reader.new(w.data())
	if r.u8() != 200 or r.u16() != 65000 or r.i16() != -1234 or r.u32() != 4000000000: f.append("wire int roundtrip")
	if r.f32() != 1.5 or r.f64() != 2.25 or r.vec3() != Vector3(1, 2, 3): f.append("wire float roundtrip")
	if r.text() != "héllo" or r.blob() != PackedByteArray([1, 2, 3]): f.append("wire text/blob roundtrip")
	if r.bad or r.left() != 0: f.append("wire reader state after exact read")
	r.u8()
	if not r.bad: f.append("reading past the end must set bad")
	var r2 := Wire.Reader.new(PackedByteArray([5, 0xFF]))
	r2.u8()
	if r2.text() != "" and not r2.bad: f.append("text longer than the packet must fail")
	var e := {"id": 3, "pos": Vector3(1.5, 2, -3), "vel": Vector3(1.234, -2.0, 0.5), "yaw": 1.0, "pitch": -0.3, "flags": Wire.pack_flags(4, true, true, true), "anchor": Vector3(9, 8, 7)}
	var w2 := Wire.Writer.new()
	Wire.write_remote(w2, e)
	var back := Wire.read_remote(Wire.Reader.new(w2.data()))
	if absf(back["yaw"] - 1.0) > 0.001 or (back["vel"] - e["vel"]).length() > 0.011 or back["pos"] != e["pos"] or back["anchor"] != e["anchor"] or (back["flags"] & Wire.F_STATE_MASK) != 4:
		f.append("remote entry roundtrip: %s" % [back])

func _cmds(f: Array) -> void:
	var list: Array[InputCmd] = []
	for i in 8:
		var c := InputCmd.new()
		c.seq = 100 + i
		c.move = Vector2(0.5, -1.0)
		c.yaw = 0.3 * i
		c.buttons = InputCmd.B.SPRINT | (InputCmd.B.JUMP if i == 3 else 0)
		c.edges = InputCmd.B.JUMP if i == 3 else 0
		list.append(Wire.normalize_cmd(c))
	var pkt := Wire.encode_cmds(list)
	if pkt.size() != 7 + 8 * 11: f.append("cmds packet size %d" % pkt.size())
	var d := Wire.decode_cmds(pkt)
	if d.is_empty() or (d["cmds"] as Array).size() != 8 or int(d["first_seq"]) != 100:
		f.append("cmds decode")
	else:
		for i in 8:
			if not (d["cmds"][i] as InputCmd).equals(list[i]):
				f.append("cmd %d changed over the wire" % i)
	if not Wire.decode_cmds(pkt.slice(0, pkt.size() - 1)).is_empty(): f.append("truncated cmds packet accepted")
	var bad := pkt.duplicate()
	bad[6] = 40
	if not Wire.decode_cmds(bad).is_empty(): f.append("cmds packet with a wrong count accepted")
	var big := InputCmd.new()
	big.move = Vector2(1, 1)
	big.pitch = 3.0
	var n := Wire.normalize_cmd(big)
	if n.move.length() > 1.0001 or absf(n.pitch) > PI * 0.5 + 0.001: f.append("normalize_cmd must clamp move length and pitch")
	if not Wire.normalize_cmd(n).equals(n): f.append("normalize_cmd must be idempotent")

func _codec(f: Array) -> void:
	var schema := SimCodec.Schema.new({&"z": 1, &"a": true})
	if schema.keys != [&"a", &"z"] or schema.types != [TYPE_BOOL, TYPE_INT]:
		f.append("wire schema must use lexical order across processes")
	var loco := Locomotion.new()
	var gr := Grapple.new()
	loco.state = Locomotion.State.WALLRUN
	loco._wall_n = Vector3(0.6, 0, -0.8)
	loco._slide_t = 0.4321
	loco.jump_kind = &"wall"
	loco._wallrunning = true
	gr.phase = Grapple.Phase.ATTACHED
	gr.anchor = Vector3(1, 2, 3)
	var st := {"pos": Vector3(4, 5, 6), "vel": Vector3(-1, 0, 2), "tick": 777, "loco": loco.export_state(), "grapple": gr.export_state()}
	var raw := SimCodec.pack_sim(st)
	var back := SimCodec.unpack_sim(raw)
	if back.is_empty():
		f.append("sim state failed to decode")
	else:
		var a: Dictionary = bytes_to_var(st["loco"])
		var b: Dictionary = bytes_to_var(back["loco"])
		for k in a:
			if typeof(a[k]) == TYPE_FLOAT:
				if absf(a[k] - b[k]) > 1e-4 * maxf(1.0, absf(a[k])): f.append("loco %s: %s vs %s" % [k, a[k], b[k]])
			elif typeof(a[k]) == TYPE_VECTOR3:
				if (a[k] - b[k]).length() > 1e-4: f.append("loco %s: %s vs %s" % [k, a[k], b[k]])
			elif a[k] != b[k]:
				f.append("loco %s: %s vs %s" % [k, a[k], b[k]])
		var g1: Dictionary = bytes_to_var(st["grapple"])
		var g2: Dictionary = bytes_to_var(back["grapple"])
		if g1[&"phase"] != g2[&"phase"] or (g1[&"anchor"] - g2[&"anchor"]).length() > 1e-4: f.append("grapple state mismatch")
		if back["tick"] != 777 or back["pos"] != Vector3(4, 5, 6): f.append("sim header mismatch")
	print("NETTEST sim state bytes: ", raw.size())
	if raw.size() > 400: f.append("sim state is %d bytes (budget 400)" % raw.size())
	if not SimCodec.unpack_sim(raw.slice(0, raw.size() - 5)).is_empty(): f.append("short sim state accepted")
	if SimCodec.schema_hash() == 0: f.append("schema hash is zero")
	for v in [0, 1, -1, 63, -64, 64, 100000, -100000, 5000000000]:
		var w := Wire.Writer.new()
		SimCodec._put_vint(w, v)
		if SimCodec._get_vint(Wire.Reader.new(w.data())) != v: f.append("vint %d" % v)
	loco.free()
	gr.free()

func _next_cmd(src: NetInputSource) -> InputCmd:
	src.begin_tick()
	return src.pop()

func _jitter(f: Array) -> void:
	var s := NetInputSource.new()
	var mk := func(seq: int) -> InputCmd:
		var c := InputCmd.new()
		c.seq = seq
		c.buttons = InputCmd.B.SPRINT
		c.edges = InputCmd.B.JUMP if seq == 1 else 0
		return c
	if _next_cmd(s) != null: f.append("pop on an empty buffer")
	for i in 5:
		s.push(mk.call(i))
	if s.push(mk.call(3)) != NetInputSource.Push.OLD: f.append("duplicate must be OLD")
	if s.push(mk.call(5000)) != NetInputSource.Push.FAR: f.append("far seq must be FAR")
	var got: Array = []
	for i in 5:
		var c := _next_cmd(s)
		if c == null:
			break
		got.append(c.seq)
	if got != [0, 1, 2, 3, 4]: f.append("pop order %s" % [got])
	if _next_cmd(s) != null: f.append("underrun must wait")
	if s.push(mk.call(2)) != NetInputSource.Push.OLD: f.append("an executed seq is OLD")
	# gap: 5 and 6 missing, 7+ arrive
	for i in range(7, 11):
		s.push(mk.call(i))
	var waited := 0
	var c: InputCmd = null
	while c == null and waited < 40:
		c = _next_cmd(s)
		waited += 1
	if c == null or c.seq != 5 or c.edges != 0: f.append("gap must be filled with a repeat of the last command without edges (got %s)" % [c])
	if s.gaps != 1: f.append("gap counter %d" % s.gaps)
	if waited < NetInputSource.GAP_LIMIT: f.append("gap filled after only %d ticks" % waited)
	for i in NetInputSource.GAP_LIMIT - 1:
		if _next_cmd(s) != null: f.append("second missing command ran early")
	var second := _next_cmd(s)
	var following := _next_cmd(s)
	if second == null or second.seq != 6 or second.edges != 0 or s.gaps != 2:
		f.append("second missing command must repeat without edges")
	if following == null or following.seq != 7: f.append("pending 7 should run next")
	var partial := NetInputSource.new()
	for i in [0, 2, 3]:
		partial.push(mk.call(i))
	for i in NetInputSource.GAP_LIMIT:
		if _next_cmd(partial) != null: break
	if partial.ack_seq != 0: f.append("a hole after the first command must not block startup")
	# the buffer deepens: two steps per tick
	var d := NetInputSource.new()
	d.buffering = false
	for i in 12:
		d.push(mk.call(i))
	if d.depth() <= NetInputSource.HI_DEPTH: f.append("depth helper")
	for i in 200:
		d.begin_tick()
	if d.pop() == null or d.pop() != null: f.append("startup banked extra movement")
	for i in 4:
		if _next_cmd(d) == null or d.pop() != null: f.append("deep buffer accelerated the player")
	d.begin_tick()
	d.begin_tick()
	if d.pop() == null or d.pop() == null or d.pop() != null: f.append("catch-up exceeds missed ticks")
	var predicted := 0
	for i in 500:
		if NetInputSource.can_predict(predicted, -1):
			predicted += 1
	if predicted != NetInputSource.HI_DEPTH: f.append("shader warmup exceeded startup window")
	if not NetInputSource.can_predict(predicted, 0): f.append("first ack failed to release prediction")
	for i in 500:
		if NetInputSource.can_predict(predicted, 0):
			predicted += 1
	if predicted >= NetInputSource.MAX_AHEAD: f.append("unacknowledged input reached FAR")

func _interp(f: Array) -> void:
	var b := InterpBuffer.new()
	for i in 5:
		b.push(i * 0.1, {"pos": Vector3(i, 0, 0), "vel": Vector3(10, 0, 0), "yaw": 0.1 * i, "pitch": 0.0, "flags": 0x40})
	var s := b.sample(0.25)
	if absf(s["pos"].x - 2.5) > 1e-4 or absf(s["yaw"] - 0.25) > 1e-4: f.append("interpolation %s" % [s])
	var ex := b.sample(0.45)   # 50 ms past the newest
	if absf(ex["pos"].x - 4.5) > 1e-4: f.append("extrapolation %s" % [ex["pos"]])
	var frozen := b.sample(2.0)
	if absf(frozen["pos"].x - (4.0 + 10.0 * 0.15)) > 1e-3: f.append("extrapolation must cap at 150 ms: %s" % [frozen["pos"]])
	b.push(0.15, {"pos": Vector3(1.5, 0, 0), "vel": Vector3.ZERO, "yaw": 0.0, "pitch": 0.0, "flags": 0})   # late, out of order
	if b.size() != 6: f.append("late sample dropped")
	b.push(0.15, {"pos": Vector3.ZERO, "vel": Vector3.ZERO, "yaw": 0.0, "pitch": 0.0, "flags": 0})
	if b.size() != 6: f.append("duplicate sample added")
	if not InterpBuffer.new().sample(1.0).is_empty(): f.append("empty buffer sample")
	var wrap := InterpBuffer.new()
	wrap.push(0.0, {"pos": Vector3.ZERO, "vel": Vector3.ZERO, "yaw": 6.2, "pitch": 0.0, "flags": 0})
	wrap.push(1.0, {"pos": Vector3.ZERO, "vel": Vector3.ZERO, "yaw": 0.1, "pitch": 0.0, "flags": 0})
	var y: float = wrap.sample(0.5)["yaw"]
	if absf(angle_difference(y, 6.2 + (TAU - 6.2 + 0.1) * 0.5)) > 0.01: f.append("yaw must interpolate the short way (%f)" % y)

func _clock(f: Array) -> void:
	var c := NetClock.new()
	if not c.should_ping(0.0) or c.should_ping(0.1) or not c.should_ping(0.6): f.append("ping interval")
	for i in 30:
		c.on_pong(i * 0.5, i * 0.5 + 0.1)
	if absf(c.rtt - 0.1) > 0.001: f.append("rtt %f" % c.rtt)
	c.on_pong(100.0, 100.3)
	if c.rtt <= 0.1 or c.rtt > 0.2: f.append("rtt smoothing %f" % c.rtt)
	if c.jitter <= 0.0: f.append("jitter must rise on a spike")
	var k := NetClock.new()
	# host time = local + 100; packets delayed 0.05..0.09
	for i in 20:
		var local := i * 0.033
		k.on_snapshot(local + 100.0 - 0.05 - (0.04 if i % 3 == 0 else 0.0) + 0.04, local + 0.0)
	if absf(k.offset() - 99.95) > 0.001 and absf(k.offset() - 100.0 + 0.05 - 0.0) > 0.05: f.append("clock offset %f" % k.offset())
	var rt := k.render_time(1.0, 0.083)
	if absf(rt - (1.0 + k.offset() - 0.083)) > 1e-6: f.append("render time")

func _ids(f: Array) -> void:
	var ids := NetIds.new()
	var a := ids.alloc(NetIds.Kind.PLAYER)
	var b := ids.alloc(NetIds.Kind.ENEMY)
	if a == b or a == 0 or ids.kind_of(a) != NetIds.Kind.PLAYER or ids.kind_of(b) != NetIds.Kind.ENEMY: f.append("id alloc")
	ids.free_id(a)
	var c := ids.alloc(NetIds.Kind.PROP)
	if c == a: f.append("a freed id must not be reused right away")
	if not ids.claim(500, NetIds.Kind.PLAYER) or ids.claim(500, NetIds.Kind.PLAYER): f.append("claim")
	if ids.kind_of(99999) != NetIds.Kind.NONE: f.append("unknown id kind")

func _simlink(f: Array) -> void:
	var inner := FakeTransport.new()
	var t := [0.0]
	var link := SimLink.new(inner, 0.1, 0.0, 0.0, 7)
	link.now_fn = func() -> float: return t[0]
	link.send(1, NetTransport.CH_UNRELIABLE, false, PackedByteArray([1]))
	link.poll()
	if not inner.sent.is_empty(): f.append("simlink released a packet with no delay")
	t[0] = 0.049
	link.poll()
	if not inner.sent.is_empty(): f.append("simlink released a packet 1 ms early")
	t[0] = 0.051
	link.poll()
	if inner.sent.size() != 1: f.append("simlink did not release at rtt/2")
	inner.inbox.append([1, NetTransport.CH_UNRELIABLE, PackedByteArray([9])])
	t[0] = 1.0
	link.poll()
	if not link.take_packets().is_empty(): f.append("simlink delivered an incoming packet immediately")
	t[0] = 1.06
	link.poll()
	if link.take_packets().size() != 1: f.append("simlink never delivered the incoming packet")
	# loss: only unreliable
	var lossy := SimLink.new(FakeTransport.new(), 0.0, 0.0, 0.5, 11)
	var lt := [0.0]
	lossy.now_fn = func() -> float: return lt[0]
	for i in 400:
		lossy.send(1, NetTransport.CH_UNRELIABLE, false, PackedByteArray([i & 255]))
	for i in 100:
		lossy.send(1, NetTransport.CH_RELIABLE, true, PackedByteArray([i]))
	lt[0] = 1.0
	lossy.poll()
	var rel := 0
	var unrel := 0
	for p: Array in (lossy.inner as FakeTransport).sent:
		if p[2]:
			rel += 1
		else:
			unrel += 1
	if rel != 100: f.append("reliable packets must never be dropped (%d)" % rel)
	if unrel < 150 or unrel > 250: f.append("50%% loss kept %d of 400" % unrel)
	# reliable keeps order under jitter
	var jit := SimLink.new(FakeTransport.new(), 0.1, 0.09, 0.0, 5)
	var jt := [0.0]
	jit.now_fn = func() -> float: return jt[0]
	for i in 50:
		jit.send(1, NetTransport.CH_RELIABLE, true, PackedByteArray([i]))
	jt[0] = 5.0
	jit.poll()
	var order: Array = []
	for p: Array in (jit.inner as FakeTransport).sent:
		order.append((p[3] as PackedByteArray)[0])
	var sorted := order.duplicate()
	sorted.sort()
	if order != sorted: f.append("reliable order broken by jitter")
	var spec := SimLink.parse("100,20,2")
	if absf(spec["rtt"] - 0.1) > 1e-6 or absf(spec["jitter"] - 0.02) > 1e-6 or absf(spec["loss"] - 0.02) > 1e-6: f.append("--net-sim parse")

func _session_checks(f: Array) -> void:
	for code in [Wire.Refuse.VERSION, Wire.Refuse.PROTOCOL, Wire.Refuse.FULL, Wire.Refuse.SCHEMA, Wire.Refuse.KICKED, Wire.Refuse.TIMEOUT]:
		if NetSession.refusal_text(code, "9.9").length() < 10: f.append("refusal text for %d" % code)
	if not NetSession.refusal_text(Wire.Refuse.VERSION, "0.3.3").contains("0.3.3"): f.append("version refusal must name the host version")
	var s := NetSession.new()
	var h := s.hello_packet()
	var r := Wire.Reader.new(h)
	if r.u8() != Wire.Msg.HELLO or r.u16() != Wire.MAGIC or r.u16() != Wire.PROTOCOL: f.append("hello header")

## A PC that is busy loading a scene polls late. That must never look like a silent partner.
func _slow_pc(f: Array) -> void:
	# guest: opens the connection, then loads for 25 s before the first poll
	var guest := NetSession.new()
	var link := FakeTransport.new()
	guest.join(link, {}, 100.0)
	guest.poll(125.0)
	if guest.state != NetSession.State.CONNECTING: f.append("a guest that loaded for 25 s gave up before the first try")
	link.peer_connected.emit(1)
	guest.poll(125.1)
	# the host needs 28 s to build the room
	for i in 280:
		guest.poll(125.1 + i * 0.1)
	if guest.state != NetSession.State.SYNCING: f.append("the guest left while the host was loading the room")
	for i in 40:
		guest.poll(153.1 + i * 0.1)
	if guest.state != NetSession.State.ENDED: f.append("a host that never answers must end the wait")
	var alone := NetSession.new()
	alone.join(FakeTransport.new(), {}, 0.0)
	for i in 110:
		alone.poll(i * 0.1)
	if alone.state != NetSession.State.ENDED or alone.refuse_reason != NetSession.refusal_text(Wire.Refuse.TIMEOUT):
		f.append("no host: the attempt must end after about 10 s")
	# host: admits the guest, pings while the room is missing, forgives a burst after its own stall, still stops a flood
	var host := NetSession.new()
	var hl := FakeTransport.new()
	host.host(hl, {"max_players": 2}, 0.0)
	host.poll(0.1)
	hl.peer_connected.emit(2)
	hl.inbox.append([2, 0, NetSession.new().hello_packet()])
	host.poll(0.2)
	if not host.peers.has(2) or not host.peers[2].admitted:
		f.append("hello refused")
		return
	hl.sent.clear()
	for i in 30:
		host.poll(0.3 + i * 0.1)
	var pings := hl.sent.filter(func(p: Array) -> bool: return p[3][0] == Wire.Msg.PING).size()
	if pings < 2 or pings > 5: f.append("host sent %d pings in 3 s while loading" % pings)
	host.poll(23.0)
	if not host.peers.has(2): f.append("host dropped the guest because the host itself was loading")
	var cmds := Wire.encode_cmds([InputCmd.new()])
	for i in 180:
		hl.inbox.append([2, 1, cmds])
	host.poll(26.0)
	if host.counters["rate_drops"] != 0 or host.counters["strikes"] != 0: f.append("three seconds of queued commands counted as a flood")
	for k in 40:
		for i in 60:
			hl.inbox.append([2, 1, cmds])
		host.poll(26.1 + k * 0.1)
	if host.counters["kicks"] == 0: f.append("600 packets per second must get a peer kicked")
