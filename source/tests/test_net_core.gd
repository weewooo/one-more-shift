extends RefCounted
## Small parts of the network layer without a connection: codes, clock, smoothing, poses, hit info, handshake.

class Pipe extends NetTransport:
	var other: Pipe
	var inbox: Array = []
	var open_ := true
	func open_host(_c: Dictionary) -> Error: return OK
	func open_client(_c: Dictionary) -> Error: return OK
	func send(_p: int, ch: int, _r: bool, d: PackedByteArray) -> void:
		if open_ and other.open_:
			other.inbox.append([local_id, ch, d])
	func take_packets() -> Array:
		var out := inbox
		inbox = []
		return out
	func disconnect_peer(_id: int) -> void: open_ = false
	func close() -> void: open_ = false

var bad: Array = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func run() -> Array:
	_codes()
	_clock()
	_buffer()
	_pose()
	_link()
	_meter()
	return bad

func _codes() -> void:
	var find: Callable = preload("res://game/net/net_text.gd").find_code
	check(find.call("ABC234") == "ABC234", "plain code")
	check(find.call(" abc 234 ") == "ABC234" and find.call("ABC-234") == "ABC234", "spaces, dash, lower case")
	check(find.call("Play One More Shift with me. Copy this message, open the game and choose PLAY TOGETHER. Code: K7MPQ2") == "K7MPQ2", "inside an invitation")
	check(find.call("Play One More Shift with me. Copy this message, open the game and choose PLAY TOGETHER. Code: ") == "", "no other word of the invitation is a code")
	check(find.call("hello friend, please join") == "" and find.call("") == "" and find.call("ABC10O") == "", "no code")
	var clean: Dictionary = preload("res://game/net/net_text.gd").clean_result({"title": "x".repeat(200), "rows": [["a", 1, 2], "bad", ["b"]] + range(40).map(func(i: int) -> Array: return [i, i, i])})
	check(clean.title.length() == 48 and clean.rows.size() == 10 and clean.rows[0] == ["a", "1", "2"], "result is cut: %s" % clean.rows.size())
	var duel: Dictionary = preload("res://game/net/net_text.gd").clean_result({"title": "A", "winner": 1, "rounds": "01x1", "rows": []})
	check(duel.get("winner") == 1 and duel.get("rounds") == "011" and not clean.has("winner"), "winner and rounds of a duel: %s" % duel)
	check(NetLink.version_text("0.5.0", "0.6.0").contains("0.6.0") and NetLink.version_text("0.5.0", "11").contains("older"), "version text")

func _clock() -> void:
	var c := NetClock.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 400:
		var now := i * 0.033
		c.on_packet(now + 1000.0 - 0.0, now + 0.05 + rng.randf() * 0.02 + (1.5 if i % 50 == 7 else 0.0))
	var shown := c.render_time(14.0, 0.1)
	check(absf(shown - (1014.0 - 0.05 - 0.1)) < 0.01, "fastest packet sets the clock, single late ones do not: %.3f" % (shown - 1014.0))
	c.on_pong(1.0, 1.1)
	c.on_pong(2.0, 2.12)
	check(c.rtt > 0.1 and c.rtt < 0.12 and c.jitter > 0.0, "round trip")

func _buffer() -> void:
	var b := InterpBuffer.new()
	check(b.sample(1.0).is_empty(), "empty")
	b.push(1.0, {"pos": Vector3.ZERO, "vel": Vector3.RIGHT * 10.0, "yaw": 0.0, "pitch": 0.0})
	b.push(1.2, {"pos": Vector3(2, 0, 0), "vel": Vector3.RIGHT * 10.0, "yaw": 1.0, "pitch": 0.0})
	b.push(1.1, {"pos": Vector3(1, 0, 0), "vel": Vector3.RIGHT * 10.0, "yaw": 0.5, "pitch": 0.0})
	check((b.sample(1.15).pos as Vector3).is_equal_approx(Vector3(1.5, 0, 0)), "late packet is sorted in")
	check(is_equal_approx((b.sample(1.3).pos as Vector3).x, 3.0) and is_equal_approx((b.sample(9.0).pos as Vector3).x, 2.0 + 10.0 * NetRules.EXTRAPOLATE), "goes on for a moment, then waits")
	b.push(1.3, {"pos": Vector3(50, 0, 0), "vel": Vector3.ZERO, "yaw": 1.0, "pitch": 0.0, "jump": true})
	check((b.sample(1.24).pos as Vector3).x < 3.0 and (b.sample(1.29).pos as Vector3).x == 50.0, "a teleport is no flight")

func _pose() -> void:
	var w := Wire.Writer.new().u8(Wire.Msg.POSE).f64(12.5).vec3(Vector3(1, 2, 3)).i16(100).i16(-200).i16(0).u16(0).i16(0)
	w.u16(NetPose.LIVE | Locomotion.State.SLIDE).u16(16).u8(1).u8(2).u8(3).u8(4).u8(128)
	var r := Wire.Reader.new(w.data())
	r.u8()
	var got := NetPose.read(r)
	check(got.get("time") == 12.5 and got.pose.pos == Vector3(1, 2, 3) and (got.pose.vel as Vector3).is_equal_approx(Vector3(1, -2, 0)) and got.pose.shots == 3 and got.pose.reload == 128, "pose")
	# A shotgun hit keeps its zones, and every place in it moves with the world.
	var parts := NetInfo._parts({&"leg_l": {"point": Vector3(1, 0, 0), "normal": Vector3.UP, "hit_bone": &"LeftLeg", "junk": self}}, Vector3(10, 0, 0))
	check(parts == {&"leg_l": {"point": Vector3(11, 0, 0), "normal": Vector3.UP, "hit_bone": &"LeftLeg"}}, "pellets %s" % parts)
	for cut in [1, 10, w.size() - 1]:
		var part := Wire.Reader.new(w.data().slice(1, cut))
		check(NetPose.read(part).is_empty(), "short pose %d" % cut)
	var junk := Wire.Reader.new(PackedByteArray([255, 255, 255, 255, 1, 2]))
	check(junk.variant() == null and junk.bad, "absurd length is refused")

func _link() -> void:
	var card := {"name": "Ben", "badge": "WING", "callsign": "SHIFT", "accent": "f5a838"}
	var ticket := "0123456789abcdef0123456789abcdef"
	for version in ["", "9.9.9"]:
		var a := Pipe.new()
		var b := Pipe.new()
		a.other = b
		b.other = a
		a.local_id = 1
		b.local_id = 2
		var host := NetLink.new()
		var guest := NetLink.new()
		var seen := {}
		var admit := func(id: int, info: Dictionary) -> void:
			seen["hello"] = info
			host.admit(id)
		host.hello.connect(admit)
		host.closed.connect(func(_id: int, polite: bool) -> void: seen["closed"] = polite)
		guest.refused.connect(func(id: StringName, text: String) -> void: seen["refused"] = [id, text])
		host.open(a, true, {})
		guest.open(b, false, {}, NetLink.hello_data(guest.version if version == "" else version, ticket, card))
		host.poll(0.0)
		a.peer_connected.emit(2)
		b.peer_connected.emit(1)
		for i in 30:
			host.poll(i * 0.05)
			guest.poll(i * 0.05)
		if version == "":
			check(seen.get("hello", {}).get("ticket") == ticket and seen.hello.card.name == "Ben" and not seen.has("refused"), "handshake %s" % seen)
			check(host.silence(2) > 0.5 and host.silence(2) < 2.0, "silence counts")
			host.poll(100.0)
			check(host.silence(2) < 3.0, "time stands still while this PC is blocked")
			# Redial: the old line closes before the new one has introduced itself. That must not give up the place.
			var again := NetLink.new()
			again.open(a, true, {})
			again.closed.connect(func(_id: int, polite: bool) -> void: seen["cut"] = polite)
			again.peers = {2: host.peers[2]}
			guest.say_goodbye()
			host.poll(100.1)
			check(seen.get("closed") == true, "goodbye is polite")
			guest.close()
			check(a.inbox.is_empty(), "closing alone says nothing")
			a.peer_disconnected.emit(2)
			again.poll(100.2)
			check(seen.get("cut") == false, "a closed line is no goodbye")
		else:
			check(seen.has("refused") and seen.refused[0] == &"version" and not seen.has("hello"), "other version: %s" % seen)
		host.hello.disconnect(admit)
		host.close()
		guest.close()
		a.other = null
		b.other = null

## Loss is counted from the numbers of the packets, also across the wrap at 65536 and with packets out of order.
func _meter() -> void:
	var m := NetLink.Meter.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lost := 0
	for i in 600:                       # 6 s with 100 packets each
		if i % 100 == 0:
			m.tick(i / 100.0)
		if rng.randf() < 0.1:
			lost += int(i >= 100)
		else:
			m.note((65300 + (i ^ 1)) & 0xFFFF)
	m.tick(6.0)
	check(absf(m.loss() - lost / 500.0) < 0.011, "loss %.3f, really %.3f" % [m.loss(), lost / 500.0])
	for i in 5:
		m.tick(7.0 + i)
	check(m.loss() == 0.0, "an empty time is no loss")
