class_name NetLink
extends RefCounted
## One side of a connection: transport, handshake and traffic guard. It knows no game. Net decides what silence means.
## Session time stands still while this PC is blocked (loading), because nobody read the packets of that time.

signal hello(peer: int, info: Dictionary)          ## host: somebody with the same version wants in; answer admit() or refuse()
signal refused(id: StringName, text: String)       ## client: the host said no
signal message(peer: int, type: int, reader: Wire.Reader)
signal closed(peer: int, polite: bool)             ## the link is gone; polite = the other side said goodbye

const MAX_STEP := 0.25
const KICK_DELAY := 0.4
const LOSS_SECONDS := 5         ## loss is counted over this time
const Cards := preload("res://game/net/player_card_data.gd")

## Counts the numbers of the unreliable packets of one peer: what is missing got lost on the way here.
class Meter extends RefCounted:
	var top := -1                    ## newest number so far, does not wrap
	var _seconds: Array[Vector2i] = []   ## (arrived, sent) of the last full seconds
	var _got := 0
	var _from := -1
	var _next := 0.0

	func note(number: int) -> void:
		if top < 0:
			top = number
			_from = number - 1
		var step := posmod(number - top + 0x8000, 0x10000) - 0x8000
		top = maxi(top, top + step)
		_got += 1

	func tick(now: float) -> void:
		if now < _next:
			return
		_next = now + 1.0
		_seconds.append(Vector2i(_got, maxi(0, top - _from)))
		_got = 0
		_from = top
		if _seconds.size() > LOSS_SECONDS:
			_seconds.pop_front()

	## Share of the last seconds that never came, 0..1. A late packet can count for the next second, so never below 0.
	func loss() -> float:
		var arrived := 0
		var sent := 0
		for s in _seconds:
			arrived += s.x
			sent += s.y
		return clampf(1.0 - float(arrived) / sent, 0.0, 1.0) if sent > 0 else 0.0

class Peer extends RefCounted:
	var id := 0
	var admitted := false
	var t_open := 0.0
	var t_rx := 0.0
	var asks := NetRules.ASKS_PER_SEC * NetRules.BURST
	var poses := NetRules.POSES_PER_SEC * NetRules.BURST
	var number := 0                  ## of the next unreliable packet to him
	var meter := Meter.new()

var transport: NetTransport
var hosting := false
var peers := {}                 ## id -> Peer
var now := 0.0
var version := str(ProjectSettings.get_setting("application/config/version", "0"))
var counters := {"dropped": 0, "bad": 0}
var _wall := -1.0
var _cut := {}                  ## peer -> time its link is cut after a refusal
var _hello := PackedByteArray()
var _done := false
var _leaving: Array[int] = []
var deaf := false:              ## tests: the line is dead, reliable packets wait like on a real one
	set(v):
		if deaf and not v:
			deaf = false
			for h: Array in _held:
				if h[0]:
					transport.send(h[1], NetTransport.CH_RELIABLE, true, h[2])
				else:
					_receive(h[1], h[2])
			_held.clear()
		deaf = v
var _held: Array = []

func open(t: NetTransport, host: bool, cfg: Dictionary, hello_packet := PackedByteArray()) -> Error:
	transport = t
	hosting = host
	_hello = hello_packet
	t.peer_connected.connect(_connected)
	t.peer_disconnected.connect(_disconnected)
	return t.open_host(cfg) if host else t.open_client(cfg)

static func hello_data(game_version: String, ticket: String, card: Dictionary) -> PackedByteArray:
	var c := Cards.sanitize(card)
	return Wire.Writer.new().u8(Wire.Msg.HELLO).u16(Wire.MAGIC).u16(Wire.PROTOCOL).text(game_version, 24).text(ticket, 32) \
		.text(c.name, 24).text(c.badge, 4).text(c.callsign, 10).text(c.accent, 6).data()

static func read_card(r: Wire.Reader) -> Dictionary:
	return Cards.sanitize({"name": r.text(), "badge": r.text(), "callsign": r.text(), "accent": r.text()})

static func write_card(w: Wire.Writer, card: Dictionary) -> void:
	var c := Cards.sanitize(card)
	w.text(c.name, 24).text(c.badge, 4).text(c.callsign, 10).text(c.accent, 6)

func connected(peer: int) -> bool:
	return peers.has(peer) and not _cut.has(peer)

## Seconds without any packet of this peer.
func silence(peer: int) -> float:
	return now - (peers[peer] as Peer).t_rx if peers.has(peer) else INF

func admit(peer: int) -> void:
	if peers.has(peer):
		(peers[peer] as Peer).admitted = true

func refuse(peer: int, code: int, detail := "") -> void:
	transport.send(peer, NetTransport.CH_RELIABLE, true, Wire.Writer.new().u8(Wire.Msg.REFUSE).u8(code).text(detail, 40).data())
	_cut[peer] = now + KICK_DELAY

func drop(peer: int) -> void:
	peers.erase(peer)
	_cut.erase(peer)
	transport.disconnect_peer(peer)

func send(peer: int, data: PackedByteArray, sure: bool) -> void:
	if deaf:
		if sure and connected(peer):
			_held.append([true, peer, data])
		return
	if transport == null or not connected(peer):
		return
	if sure:
		transport.send(peer, NetTransport.CH_RELIABLE, true, data)
		return
	# Unreliable packets end with their number.
	var p: Peer = peers[peer]
	p.number = (p.number + 1) & 0xFFFF
	var numbered := data.duplicate()
	numbered.append(p.number & 0xFF)
	numbered.append(p.number >> 8)
	transport.send(peer, NetTransport.CH_UNRELIABLE, false, numbered)

## 0..1 of the unreliable packets of this peer that got lost within the last five seconds.
func loss(peer: int) -> float:
	if not peers.has(peer):
		return 1.0
	# Nothing at all arrives: the numbers cannot show that, the silence does.
	return maxf((peers[peer] as Peer).meter.loss(), clampf((silence(peer) - 1.0) / LOSS_SECONDS, 0.0, 1.0))

func say_goodbye() -> void:
	for id: int in peers:
		send(id, PackedByteArray([Wire.Msg.BYE]), true)

## Without a word: only a goodbye gives up the place at the other side.
func close() -> void:
	if _done or transport == null:
		return
	_done = true
	transport.close()
	peers.clear()

func poll(wall: float) -> void:
	if _done or transport == null:
		return
	var gap := maxf(0.0, wall - _wall) if _wall >= 0.0 else 0.0
	_wall = wall
	now += minf(gap, MAX_STEP)
	for p: Peer in peers.values():
		p.meter.tick(now)
		p.asks = minf(NetRules.ASKS_PER_SEC * NetRules.BURST, p.asks + gap * NetRules.ASKS_PER_SEC)
		p.poses = minf(NetRules.POSES_PER_SEC * NetRules.BURST, p.poses + gap * NetRules.POSES_PER_SEC)
	transport.poll()
	for pkt: Array in transport.take_packets():
		if _done:
			return
		if deaf:
			if int(pkt[1]) != NetTransport.CH_UNRELIABLE:
				_held.append([false, int(pkt[0]), pkt[2]])
		else:
			_receive(int(pkt[0]), _numbered(pkt) if int(pkt[1]) == NetTransport.CH_UNRELIABLE else pkt[2] as PackedByteArray)
	if not deaf:
		var left := _leaving
		_leaving = []
		for id in left:
			_gone(id)
	for id: int in _cut.keys():
		if now >= _cut[id]:
			drop(id)
	if hosting:
		for p: Peer in peers.values():
			if not p.admitted and not _cut.has(p.id) and now - p.t_open > NetRules.HELLO_TIMEOUT:
				drop(p.id)

func _numbered(pkt: Array) -> PackedByteArray:
	var data: PackedByteArray = pkt[2]
	var p: Peer = peers.get(int(pkt[0]))
	if p == null or data.size() < 3:
		return PackedByteArray()
	p.meter.note(data.decode_u16(data.size() - 2))
	return data.slice(0, data.size() - 2)

func _connected(id: int) -> void:
	var p := Peer.new()
	p.id = id
	p.t_open = now
	p.t_rx = now
	p.admitted = not hosting
	peers[id] = p
	if not hosting:
		transport.send(id, NetTransport.CH_RELIABLE, true, _hello)

func _disconnected(id: int) -> void:
	_leaving.append(id)             # what he said before he went is still in the queue

func _gone(id: int) -> void:
	var p: Peer = peers.get(id)
	peers.erase(id)
	_cut.erase(id)
	if p != null and p.admitted and not _done:
		closed.emit(id, false)

func _receive(from: int, data: PackedByteArray) -> void:
	var p: Peer = peers.get(from)
	if p == null or data.is_empty() or _cut.has(from):
		return
	p.t_rx = now
	var r := Wire.Reader.new(data)
	var type := r.u8()
	if data.size() > NetRules.MAX_MESSAGE:
		counters["bad"] += 1
		return
	if hosting:
		if type == Wire.Msg.POSE:
			p.poses -= 1.0
		else:
			p.asks -= 1.0
		if p.poses < 0.0 or p.asks < 0.0:
			p.poses = maxf(p.poses, 0.0)
			p.asks = maxf(p.asks, 0.0)
			counters["dropped"] += 1
			# A lost request would leave both sides different for ever. A flood ends the connection instead.
			if type != Wire.Msg.POSE:
				refuse(from, Wire.Refuse.KICKED)
			return
		if not p.admitted:
			if type == Wire.Msg.HELLO:
				_read_hello(p, r)
			return
	match type:
		Wire.Msg.BYE:
			peers.erase(from)
			if hosting:
				transport.disconnect_peer(from)
			closed.emit(from, true)
		Wire.Msg.REFUSE:
			if not hosting:
				var code := r.u8()
				_refused(code, r.text())
		Wire.Msg.HELLO:
			pass
		_:
			message.emit(from, type, r)

func _read_hello(p: Peer, r: Wire.Reader) -> void:
	var magic := r.u16()
	var proto := r.u16()
	var theirs := r.text()
	if r.bad or magic != Wire.MAGIC:
		refuse(p.id, Wire.Refuse.BAD_HELLO)
	elif proto != Wire.PROTOCOL:
		refuse(p.id, Wire.Refuse.PROTOCOL, version)
	elif theirs != version:
		refuse(p.id, Wire.Refuse.VERSION, version)
	else:
		var info := {"ticket": r.text(), "card": read_card(r)}
		if r.bad or String(info["ticket"]).length() != 32:
			refuse(p.id, Wire.Refuse.BAD_HELLO)
		else:
			hello.emit(p.id, info)

func _refused(code: int, detail: String) -> void:
	_done = true
	transport.close()
	peers.clear()
	match code:
		Wire.Refuse.VERSION, Wire.Refuse.PROTOCOL:
			refused.emit(&"version", version_text(version, detail))
		Wire.Refuse.FULL:
			refused.emit(&"full", "Two players are already in this session.")
		Wire.Refuse.KICKED:
			refused.emit(&"kicked", "The connection was closed by your friend's game.")
		_:
			refused.emit(&"no_connection", "Your friend's game did not understand the request. Both need the newest version.")

## Hosts before protocol 13 send their protocol number instead of a version.
static func version_text(mine: String, theirs: String) -> String:
	if theirs.is_empty() or theirs.is_valid_int():
		return "Your friend has an older version of the game. You have %s. Both need the newest one." % mine
	if theirs == mine:
		return "You both have %s, but not the same build. Both need the newest one." % mine
	return "Your friend has version %s, you have %s. Both need the newest one." % [theirs, mine]
