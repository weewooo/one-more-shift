class_name NetSession
extends RefCounted
## Connection state machine and packet gatekeeper. Owns the transport and the roster; does the handshake (protocol,
## game version and state-schema check with a clear refusal), liveness (ping/pong, timeouts), and the host's validation of
## everything a client sends: size caps, packet rates, 3 strikes then kick. Gameplay messages are forwarded through
## `message` once they passed; building WELCOME and spawning is up to Net, which knows the world.

signal state_changed(state: int)
signal peer_hello(peer: int, info: Dictionary)   ## host: a client passed the handshake checks and waits for WELCOME
signal peer_left(peer: int, reason: String)      ## host: a client is gone (left, timed out, kicked)
signal refused(code: int, text: String)          ## client: the host refused us, or never answered
signal disconnected(reason: String)              ## client: the link to the host ended after it was up
signal message(peer: int, type: int, data: PackedByteArray)

enum State { IDLE, LOBBY, CONNECTING, SYNCING, IN_MATCH, ENDED }

const HELLO_TIMEOUT := 5.0
const CONNECT_TIMEOUT := 10.0
## Host accepted us and now loads the room. It pings while it can, but building a room blocks a slow PC for many seconds.
const SYNC_SILENCE := 30.0
const HOST_SILENCE := 5.0       ## client: no packet from the host this long ends the session
const CLIENT_SILENCE := 10.0    ## host: no packet from an admitted client this long drops it
const LOAD_SILENCE := 30.0      ## host: the same until its first command, it is still loading the room
const KEEP_ALIVE := 1.0         ## host: seconds between pings to a guest that waits for the room
const MAX_STEP := 0.25          ## a longer gap between two polls means this PC was busy, not that the other side was silent
const MAX_CMD_PACKETS_PER_SEC := 90
const MAX_REQ_PER_SEC := 10
const RATE_BURST := 4.0         ## seconds of traffic that may arrive at once after a stall of this PC or of the line
const MAX_STRIKES := 3
const STRIKE_DECAY := 10.0      ## seconds of clean traffic that remove one strike
const KICK_DELAY := 0.3

const Cards := preload("res://game/net/player_card_data.gd")

class PeerInfo extends RefCounted:
	var id := 0
	var card := {}
	var admitted := false
	var welcomed := false
	var name := ""
	var t_connect := 0.0
	var t_rx := 0.0
	var strikes := 0
	var last_strike := 0.0
	var playing := false         ## host: its first command arrived
	var t_ping := 0.0
	var cmd_budget := MAX_CMD_PACKETS_PER_SEC * RATE_BURST
	var req_budget := MAX_REQ_PER_SEC * RATE_BURST
	var t_rate_strike := -1.0

var state := State.IDLE
var is_host := false
var transport: NetTransport
var peers := {}                  ## peer id -> PeerInfo (host); the host peer 1 (client)
var max_players := 4
var seed := -1                   ## world seed, set by the host world and sent in WELCOME
var world_key := ""
var game_version := ""
var player_name := "player"
var player_card := {}
var refuse_reason := ""
var counters := {"strikes": 0, "rate_drops": 0, "size_drops": 0, "bad_packets": 0, "kicks": 0}
var _t_open := 0.0
var _t_hello_sent := -1.0
var _kick_at := {}              ## peer -> time its link is cut after a REFUSE

func _init() -> void:
	game_version = str(ProjectSettings.get_setting("application/config/version", "0"))

func set_state(s: int) -> void:
	if state != s:
		state = s
		state_changed.emit(s)

# --- opening -----------------------------------------------------------------------------

func host(t: NetTransport, cfg: Dictionary, now: float) -> Error:
	transport = t
	is_host = true
	max_players = int(cfg.get("max_players", 4))
	var e := t.open_host(cfg)
	if e != OK:
		return e
	_open_clock(now)
	t.peer_connected.connect(_on_connected)
	t.peer_disconnected.connect(_on_disconnected)
	set_state(State.LOBBY)
	return OK

func join(t: NetTransport, cfg: Dictionary, now: float) -> Error:
	transport = t
	is_host = false
	var e := t.open_client(cfg)
	if e != OK:
		return e
	_open_clock(now)
	t.peer_connected.connect(_on_connected)
	t.peer_disconnected.connect(_on_disconnected)
	set_state(State.CONNECTING)
	return OK

func _open_clock(now: float) -> void:
	_t_open = now
	_last_now = now
	_wall = now

func close(reason := "closed") -> void:
	if transport == null:
		return
	if state != State.ENDED and transport.is_open():
		var bye := Wire.Writer.new().u8(Wire.Msg.BYE).text(reason, 40).data()
		if is_host:
			transport.send(0, NetTransport.CH_RELIABLE, true, bye)
		elif peers.has(1):
			transport.send(1, NetTransport.CH_RELIABLE, true, bye)
		transport.poll()   # let the BYE leave before the peer goes away
	transport.close()
	peers.clear()
	set_state(State.ENDED)

# --- handshake --------------------------------------------------------------------------

func _on_connected(id: int) -> void:
	var now := _last_now
	var p := PeerInfo.new()
	p.id = id
	p.t_connect = now
	p.t_rx = now
	peers[id] = p
	if not is_host:
		_send_hello(now)

func _on_disconnected(id: int) -> void:
	_kick_at.erase(id)
	if not peers.has(id):
		return
	var was_admitted: bool = (peers[id] as PeerInfo).admitted
	peers.erase(id)
	if is_host:
		if was_admitted:
			peer_left.emit(id, "left")
	elif state != State.ENDED:
		if state == State.IN_MATCH or state == State.SYNCING:
			if refuse_reason == "":
				disconnected.emit("Host left the game.")
		set_state(State.ENDED)

static func write_card(w: Wire.Writer, profile: Dictionary) -> void:
	var card := Cards.sanitize(profile)
	w.text(card.badge, 4).text(card.callsign, 10).text(card.accent, 6)

static func read_card(r: Wire.Reader, nickname: String) -> Dictionary:
	return Cards.sanitize({"name": nickname, "badge": r.text(), "callsign": r.text(), "accent": r.text()})

func hello_packet() -> PackedByteArray:
	var w := Wire.Writer.new().u8(Wire.Msg.HELLO).u16(Wire.MAGIC).u16(Wire.PROTOCOL).text(game_version, 24) \
		.u32(SimCodec.schema_hash()).text(player_name, 24)
	write_card(w, player_card)
	return w.data()

func _send_hello(now: float) -> void:
	_t_hello_sent = now
	transport.send(1, NetTransport.CH_RELIABLE, true, hello_packet())
	set_state(State.SYNCING)

static func refusal_text(code: int, detail := "") -> String:
	match code:
		Wire.Refuse.VERSION: return "Host runs v%s. Install the same game version on both computers." % detail
		Wire.Refuse.PROTOCOL: return "Network versions differ (host protocol %s, yours %d). Install the same game release." % [detail, Wire.PROTOCOL]
		Wire.Refuse.FULL: return "Lobby is full."
		Wire.Refuse.SCHEMA: return "Game data differs. Install the same build as the host and reconnect."
		Wire.Refuse.BAD_HELLO: return "The host could not understand the connection request."
		Wire.Refuse.KICKED: return "You were removed by the host (too many invalid messages)."
		Wire.Refuse.NO_WORLD: return "The host has no match running."
		Wire.Refuse.TIMEOUT: return "Could not connect to the host."
	return "Connection refused."

func refuse(peer: int, code: int, detail := "") -> void:
	var w := Wire.Writer.new().u8(Wire.Msg.REFUSE).u8(code).text(detail, 40)
	transport.send(peer, NetTransport.CH_RELIABLE, true, w.data())
	_kick_at[peer] = _last_now + KICK_DELAY   # the REFUSE gets a moment to leave before the link is cut

func kick(peer: int, code: int) -> void:
	counters["kicks"] += 1
	refuse(peer, code)

# --- polling ----------------------------------------------------------------------------

## Session time. All timeouts and stamps use it. It runs with the wall clock while this PC polls, and stands still while
## it is blocked (loading a scene): in that time nobody read the packets that would have reset the timeouts.
var _last_now := 0.0
var _wall := 0.0

func poll(wall: float) -> void:
	var gap := maxf(0.0, wall - _wall)
	_wall = wall
	_last_now += minf(gap, MAX_STEP)
	var now := _last_now
	if is_host:
		for p: PeerInfo in peers.values():
			p.cmd_budget = minf(MAX_CMD_PACKETS_PER_SEC * RATE_BURST, p.cmd_budget + gap * MAX_CMD_PACKETS_PER_SEC)
			p.req_budget = minf(MAX_REQ_PER_SEC * RATE_BURST, p.req_budget + gap * MAX_REQ_PER_SEC)
	if transport == null or state == State.ENDED:
		return
	transport.poll()
	for pkt: Array in transport.take_packets():
		_on_packet(int(pkt[0]), int(pkt[1]), pkt[2] as PackedByteArray, now)
	_check_timeouts(now)
	if is_host:
		for p: PeerInfo in peers.values():
			if p.admitted and not p.welcomed and now - p.t_ping >= KEEP_ALIVE:
				p.t_ping = now
				send_unreliable(p.id, Wire.Writer.new().u8(Wire.Msg.PING).f64(now).data())
	for peer in _kick_at.keys():
		if now >= float(_kick_at[peer]):
			_kick_at.erase(peer)
			var admitted := peers.has(peer) and (peers[peer] as PeerInfo).admitted
			transport.disconnect_peer(peer)
			peers.erase(peer)
			if admitted:
				peer_left.emit(peer, "kicked")

func _check_timeouts(now: float) -> void:
	if is_host:
		for id in peers.keys():
			var p: PeerInfo = peers[id]
			if _kick_at.has(id):
				continue
			if not p.admitted and now - p.t_connect > HELLO_TIMEOUT:
				transport.disconnect_peer(id)
				peers.erase(id)
			elif p.admitted and now - p.t_rx > (CLIENT_SILENCE if p.playing else LOAD_SILENCE):
				var gone: int = id
				transport.disconnect_peer(gone)
				peers.erase(gone)
				peer_left.emit(gone, "timeout")
			elif p.strikes > 0 and now - p.last_strike > STRIKE_DECAY:
				p.strikes -= 1
				p.last_strike = now
		return
	if state == State.CONNECTING and now - _t_open > CONNECT_TIMEOUT:
		refuse_reason = refusal_text(Wire.Refuse.TIMEOUT)
		refused.emit(Wire.Refuse.TIMEOUT, refuse_reason)
		close("timeout")
	elif state == State.SYNCING and now - maxf(_t_hello_sent, (peers[1] as PeerInfo).t_rx if peers.has(1) else 0.0) > SYNC_SILENCE:
		refuse_reason = refusal_text(Wire.Refuse.TIMEOUT)
		refused.emit(Wire.Refuse.TIMEOUT, refuse_reason)
		close("timeout")
	elif (state == State.IN_MATCH) and peers.has(1) and now - (peers[1] as PeerInfo).t_rx > HOST_SILENCE:
		disconnected.emit("Host left the game.")
		close("timeout")

func strike(p: PeerInfo, now: float, why: String) -> void:
	p.strikes += 1
	p.last_strike = now
	counters["strikes"] += 1
	push_warning("net: strike %d for peer %d (%s)" % [p.strikes, p.id, why])
	if p.strikes >= MAX_STRIKES and not _kick_at.has(p.id):
		kick(p.id, Wire.Refuse.KICKED)

# --- receiving --------------------------------------------------------------------------

func _on_packet(from: int, _ch: int, data: PackedByteArray, now: float) -> void:
	var p: PeerInfo = peers.get(from)
	if p == null or data.is_empty():
		return
	p.t_rx = now
	var type := int(data[0])
	if is_host:
		if _kick_at.has(from):
			return
		var cap := Wire.MAX_CMD_PACKET if type == Wire.Msg.CMDS else Wire.MAX_REQ_PACKET
		if data.size() > cap:
			counters["size_drops"] += 1
			strike(p, now, "size %d" % data.size())
			return
		if type == Wire.Msg.CMDS:
			p.playing = true
			p.cmd_budget -= 1.0
			if p.cmd_budget < 0.0:
				_too_fast(p, now, "cmd rate")
				return
		elif type != Wire.Msg.PING and type != Wire.Msg.PONG and type != Wire.Msg.BYE:
			p.req_budget -= 1.0
			if p.req_budget < 0.0:
				_too_fast(p, now, "request rate")
				return
		match type:
			Wire.Msg.HELLO: _host_hello(p, data, now)
			Wire.Msg.PING:
				if p.admitted:
					message.emit(from, Wire.Msg.PING, data)
			Wire.Msg.BYE:
				if p.admitted:
					peers.erase(from)
					transport.disconnect_peer(from)
					peer_left.emit(from, "left")
			Wire.Msg.CMDS:
				if p.admitted:
					message.emit(from, type, data)
			_:
				if p.admitted and type > Wire.Msg.BYE:
					message.emit(from, type, data)
				else:
					counters["bad_packets"] += 1
					strike(p, now, "unexpected type %d" % type)
		return
	# client side: only the host (peer 1) talks to us
	if from != 1:
		return
	if data.size() > 4096:
		counters["size_drops"] += 1
		return
	match type:
		Wire.Msg.REFUSE:
			var r := Wire.Reader.new(data)
			r.u8()
			var code := r.u8()
			var detail := r.text()
			refuse_reason = refusal_text(code, detail)
			refused.emit(code, refuse_reason)
			set_state(State.ENDED)
			transport.close()
		Wire.Msg.BYE:
			disconnected.emit("Host left the game.")
			set_state(State.ENDED)
			transport.close()
		_:
			message.emit(from, type, data)

## Drops the packet. One strike per second of flooding.
func _too_fast(p: PeerInfo, now: float, why: String) -> void:
	counters["rate_drops"] += 1
	p.cmd_budget = maxf(p.cmd_budget, 0.0)
	p.req_budget = maxf(p.req_budget, 0.0)
	if p.t_rate_strike < 0.0 or now - p.t_rate_strike >= 1.0:
		p.t_rate_strike = now
		strike(p, now, why)

func _host_hello(p: PeerInfo, data: PackedByteArray, _now: float) -> void:
	if p.admitted:
		return
	var r := Wire.Reader.new(data)
	r.u8()
	var magic := r.u16()
	var proto := r.u16()
	if r.bad or magic != Wire.MAGIC:
		counters["bad_packets"] += 1
		refuse(p.id, Wire.Refuse.BAD_HELLO)
		return
	if proto != Wire.PROTOCOL:
		refuse(p.id, Wire.Refuse.PROTOCOL, str(Wire.PROTOCOL))
		return
	var version := r.text()
	var schema := r.u32()
	var pname := r.text()
	p.card = read_card(r, pname)
	if r.bad or r.left() != 0:
		refuse(p.id, Wire.Refuse.BAD_HELLO)
		return
	if version != game_version:
		refuse(p.id, Wire.Refuse.VERSION, game_version)
		return
	if schema != SimCodec.schema_hash():
		refuse(p.id, Wire.Refuse.SCHEMA)
		return
	var admitted := 0
	for q: PeerInfo in peers.values():
		if q.admitted:
			admitted += 1
	if admitted + 1 >= max_players:   # the host takes one slot
		refuse(p.id, Wire.Refuse.FULL)
		return
	p.admitted = true
	p.name = Wire.display_name(pname)
	if state == State.LOBBY:
		set_state(State.IN_MATCH)
	peer_hello.emit(p.id, {"name": p.name})

# --- sending ----------------------------------------------------------------------------

func send_reliable(peer: int, data: PackedByteArray) -> void:
	if transport != null:
		transport.send(peer, NetTransport.CH_RELIABLE, true, data)

func send_unreliable(peer: int, data: PackedByteArray) -> void:
	if transport != null:
		transport.send(peer, NetTransport.CH_UNRELIABLE, false, data)

func broadcast_reliable(data: PackedByteArray, except := 0) -> void:
	for p: PeerInfo in peers.values():
		if p.welcomed and p.id != except:
			transport.send(p.id, NetTransport.CH_RELIABLE, true, data)

func admitted_peers() -> Array[int]:
	var out: Array[int] = []
	for p: PeerInfo in peers.values():
		if p.admitted and not _kick_at.has(p.id):
			out.append(p.id)
	return out

func mark_in_match() -> void:
	if not is_host:
		set_state(State.IN_MATCH)
