extends Node
## Autoload `Net`: the session of two players. Inert offline: `phase` is OFF, nothing runs per frame.
## Menus use only the first part (calls, state, signals; agreed with netui on 2026-12-23). Modes and world objects use
## NetShare. How it works: docs/multiplayer/ARCHITECTURE.md.
##

enum Phase { OFF, OPENING, LOBBY, JOINING, LOADING, PLAYING, RECONNECTING }
const MAX_PLAYERS := NetRules.MAX_PLAYERS

signal phase_changed(phase: int)
signal code_changed(code: String)
signal members_changed()
signal failed(id: StringName, text: String)
signal started()                              ## everybody stands in the world, the match runs
signal finished(result: Dictionary)           ## a run is over, both sides
signal body_changed(seat: int)                ## the figure of a player appeared or left (modes listen)

const Cards := preload("res://game/net/player_card_data.gd")
const Hub := preload("res://game/net/net_hub.gd")
const Partner := preload("res://game/net/partner.gd")
const Crew := preload("res://game/net/net_crew.gd")
const Units := preload("res://game/net/net_units.gd")
const Modes := preload("res://game/net/net_modes.gd")
const Text := preload("res://game/net/net_text.gd")
const TITLE := "res://game/ui/title_screen.tscn"
const LOADING := "res://game/ui/shift_loading.gd"
const LINGER := 8.0                           ## s a closed link stays open, so that the goodbye arrives
const ALONE_AFTER := 15.0                     ## s a loaded host waits for somebody whose line broke while loading

enum Scene { MODE, START, LOBBY, FINISH, GO }

class Member extends RefCounted:
	var seat := 0
	var peer := 0
	var ticket := ""
	var card := {}
	var state := &"lobby"
	var loading := 0.0
	var ready := false
	var ping_ms := 0                          ## round trip as this player measures it
	var loss := 0.0                           ## share of the packets to him that got lost in the last 5 s, 0..1
	var lost_at := -1.0                       ## wall time the connection broke, < 0 = fine
	var keep := {}                            ## what a dropped player gets back

# --- state, read any time ---
var phase := Phase.OFF
var code := ""
var mode: StringName = &""
var options := {}
var failure := {}
var seconds_left := 0
var members: Array[Dictionary]:
	get: return _list_members()

# --- used by the net layer, modes and tests ---
var active := false                           ## a session exists (any phase but OFF)
var seat := 0
var tick := 0                                 ## host: physics ticks of the match; guest: newest host tick
var seed_value := 0
var match_no := 0
var world: Node
var local: Player
var hub: Node
var crew: Node
var units: Node
var clock := NetClock.new()
var dev_port := 0                             ## tests: ENet on this port instead of lobby and WebRTC
var dev_address := "127.0.0.1"
var stats := {"tx_kbit": 0.0, "rx_kbit": 0.0, "tx_max": 0.0, "rx_max": 0.0, "redials": 0, "poses": 0, "refused": {}}

var cost := Vector3.ZERO                      ## of the network itself while playing: us in total, ticks, worst tick

var _card := {}
var _ticket := ""
var _seats: Array[Member] = [null, null]
var _link: NetLink
var _online: NetTransport                     ## the transport itself, not the simulated line around it
var _old: Array = []                          ## [link, wall time to close]
var _stands := false                          ## the world of the running match exists here
var _paused := false
var _dial_at := 0.0
var _dials := 0
var _lost_at := -1.0
var _ping_id := 0
var _pings := {}
var _next_ping := 0.0
var _bw := [0.0, 0, 0]
var _progress_sent := -1.0
var _hard_exit := false
var _quitting := false
var _cut_until := 0.0

# =====================================================================================================================
# Menu side
# =====================================================================================================================

func modes() -> Array[StringName]:
	return Modes.list()

func set_card(card: Dictionary) -> void:
	if phase == Phase.OFF:
		_card = Cards.sanitize(card)

func is_host() -> bool:
	return active and seat == 0

func is_guest() -> bool:
	return active and seat != 0

func host(new_mode: StringName, new_options := {}) -> Error:
	if phase != Phase.OFF:
		return ERR_ALREADY_IN_USE
	if not Modes.valid(new_mode, new_options):
		return ERR_INVALID_PARAMETER
	_begin(0)
	mode = new_mode
	options = new_options.duplicate(true)
	var err := _open_link(true, {"port": dev_port, "max_peers": 4})
	if err != OK:
		_stop(&"no_service", "The session could not be opened.")
		return err
	_set_phase(Phase.OPENING)
	if dev_port > 0:
		_code_ready("DEVDEV")
	return OK

func join(code_or_invitation: String) -> Error:
	if phase != Phase.OFF:
		return ERR_ALREADY_IN_USE
	var found := find_code(code_or_invitation)
	if found.is_empty() and dev_port == 0:
		failure = {"id": &"bad_code", "text": "A code has six letters or digits. Copy it from your friend's message."}
		failed.emit(&"bad_code", failure["text"])
		return ERR_INVALID_PARAMETER
	_begin(1)
	code = found
	_set_phase(Phase.JOINING)
	_dials = 0
	_dial()
	return OK if active else ERR_CANT_CONNECT

func invitation() -> String:
	return "Play One More Shift with me. Copy this message, open the game and choose PLAY TOGETHER. Code: %s" % code if not code.is_empty() else ""

## The code inside any text people paste, "" when there is none.
func find_code(text: String) -> String:
	return Text.find_code(text)

func set_mode(new_mode: StringName, new_options := {}) -> void:
	if not is_host() or phase != Phase.LOBBY or not Modes.valid(new_mode, new_options):
		return
	mode = new_mode
	options = new_options.duplicate(true)
	_send_scene(Scene.MODE)
	members_changed.emit()

func set_ready(on: bool) -> void:
	var me := _seats[seat] if active else null
	if me == null or phase != Phase.LOBBY or me.ready == on:
		return
	me.ready = on
	_send_progress()
	members_changed.emit()

## Host: both load at the same moment. Also from a running match, to play again or something else.
func start(new_mode := &"", new_options := {}) -> Error:
	if not is_host() or phase not in [Phase.LOBBY, Phase.PLAYING, Phase.LOADING]:
		return ERR_UNAVAILABLE
	if new_mode != &"":
		if not Modes.valid(new_mode, new_options):
			return ERR_INVALID_PARAMETER
		mode = new_mode
		options = new_options.duplicate(true)
	match_no += 1
	seed_value = Modes.seed_for(mode, options)
	for m in _seats:
		if m != null:
			m.keep = {}
			m.ready = false
	_send_scene(Scene.START)
	_load_match()
	return OK

func to_lobby() -> void:
	if not is_host() or phase not in [Phase.LOADING, Phase.PLAYING]:
		return
	_send_scene(Scene.LOBBY)
	_go_lobby()

## Shared result of a run, called by the mode on the host. The phase stays PLAYING until the host decides.
func finish(result: Dictionary) -> void:
	if not is_host() or phase != Phase.PLAYING:
		return
	var clean := Text.clean_result(result)
	hub.flush()
	_send_scene(Scene.FINISH, clean)
	finished.emit(clean)

func leave() -> void:
	if phase == Phase.OFF:
		return
	var had_world := phase in [Phase.LOADING, Phase.PLAYING, Phase.RECONNECTING] and match_no > 0
	_stop(&"", "")
	if had_world:
		_open_title()

func report_loading(share: float) -> void:
	var me := _seats[seat] if active else null
	if me == null or phase not in [Phase.LOADING, Phase.RECONNECTING] or me.state != &"loading":
		return
	me.loading = clampf(share, me.loading, 1.0)
	if me.loading - _progress_sent >= 0.02 or me.loading >= 1.0:
		_send_progress()
		members_changed.emit()

func _list_members() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not active:
		return out
	for i: int in [seat, 1 - seat]:
		var m := _seats[i]
		if m == null:
			continue
		out.append({"seat": i, "name": m.card.get("name", "Player"), "card": m.card, "local": i == seat,
			"state": &"lost" if m.lost_at >= 0.0 else m.state, "loading": m.loading, "ready": m.ready, "ping_ms": m.ping_ms, "loss": m.loss})
	return out

# =====================================================================================================================
# Session
# =====================================================================================================================

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100               # packets first, then the game
	set_physics_process(false)
	set_process(false)
	_card = Cards.profile()

static func _now() -> float:
	return Time.get_ticks_usec() / 1000000.0

func log_line(text: String) -> void:
	if OS.is_debug_build():
		print("NET %s %s" % ["host" if seat == 0 else "guest", text])

func _begin(as_seat: int) -> void:
	active = true
	seat = as_seat
	failure = {}
	code = ""
	match_no = 0
	_ticket = Crypto.new().generate_random_bytes(16).hex_encode()
	var me := Member.new()
	me.seat = seat
	me.card = _card
	_seats = [null, null]
	_seats[seat] = me
	_lost_at = -1.0
	set_physics_process(true)

func _set_phase(p: Phase) -> void:
	if phase == p:
		return
	phase = p
	log_line("phase " + Phase.keys()[p])
	if _quitting:
		return                                    # the other nodes have left the tree already
	phase_changed.emit(p)
	members_changed.emit()

func _open_link(hosting: bool, cfg: Dictionary) -> Error:
	var t: NetTransport
	if dev_port > 0:
		t = EnetTransport.new()
	else:
		var web := preload("res://game/net/online/webrtc_transport.gd").new()
		web.lobby_ready.connect(func(c: String) -> void:
			if _online == web and hosting:
				_code_ready(c))
		web.failed.connect(func(id: StringName, text: String) -> void:
			if _online == web:
				_link_failed(id, text))
		web.healthy = func(peer: int) -> bool: return _link != null and _link.silence(peer) < NetRules.LOST_SILENCE
		t = web
	_online = t
	var link := NetLink.new()
	_link = link
	link.hello.connect(func(peer: int, info: Dictionary) -> void:
		if _link == link:
			_on_hello(peer, info))
	link.message.connect(func(peer: int, type: int, r: Wire.Reader) -> void:
		if _link == link:
			_on_message(peer, type, r))
	link.closed.connect(func(peer: int, polite: bool) -> void:
		if _link == link:
			_on_closed(peer, polite))
	link.refused.connect(func(id: StringName, text: String) -> void:
		if _link == link:
			_refused(id, text))
	return link.open(t, hosting, cfg, NetLink.hello_data(link.version, _ticket, _card))

## The old line closes. Only a real goodbye gives up the place at the other side, so a new attempt says nothing. A goodbye
## keeps the line until the other PC has read it, which takes a while when that one is loading.
func _retire_link(goodbye: bool) -> void:
	if _link == null:
		return
	_hard_exit = _hard_exit or (_link.transport != null and _link.transport.needs_hard_exit)
	if goodbye and not _link.peers.is_empty():
		_link.say_goodbye()
		_old.append([_link, _now() + LINGER])
	else:
		_link.close()
	_link = null
	_online = null

func _code_ready(new_code: String) -> void:
	code = new_code
	code_changed.emit(code)
	if phase == Phase.OPENING:
		_set_phase(Phase.LOBBY)
		log_line("open code %s" % ("set" if not code.is_empty() else "none"))
	var g := _guest()
	if g != null:
		_link.send(g.peer, Wire.Writer.new().u8(Wire.Msg.CODE).text(code, 8).data(), true)

func _guest() -> Member:
	return _seats[1] if seat == 0 else _seats[0]

func _peer() -> int:
	return _seats[1].peer if seat == 0 and _seats[1] != null else 1

## Everything ends here, once: own leave, failure, host gone.
func _stop(id: StringName, text: String) -> void:
	if phase == Phase.OFF and not active:
		return
	_leave_world()
	_retire_link(true)
	active = false
	_seats = [null, null]
	code = ""
	seat = 0
	match_no = 0
	seconds_left = 0
	NetShare.hub = null
	if id != &"":
		failure = {"id": id, "text": text}
	set_physics_process(not _old.is_empty())
	_set_phase(Phase.OFF)
	if id != &"":
		log_line("ended %s: %s" % [id, text])
		failed.emit(id, text)

func _fail_out(id: StringName, text: String) -> void:
	var had_world := match_no > 0 and phase in [Phase.LOADING, Phase.PLAYING, Phase.RECONNECTING]
	_stop(id, text)
	if had_world:
		_open_title()

func _open_title() -> void:
	get_tree().paused = false
	Modes.clean(get_tree())
	_to_title.call_deferred()

## The menu that called leave() may already be on its way there.
func _to_title() -> void:
	var loading := load(LOADING) as GDScript
	if not get_tree().has_meta(loading.TARGET) and phase in [Phase.OFF, Phase.LOBBY]:
		loading.go(get_tree(), TITLE)

# --- guest: dialing ----------------------------------------------------------------------------------------------------

func _dial() -> void:
	_dials += 1
	_dial_at = _now() + NetRules.REDIAL_EVERY
	_retire_link(false)
	if _open_link(false, {"code": code, "address": dev_address, "port": dev_port}) != OK:
		_link_failed(&"no_connection", "Your PCs could not reach each other.")

func _link_failed(id: StringName, text: String) -> void:
	if seat == 0:
		_fail_out(id, text)
		return
	if phase == Phase.RECONNECTING:
		_retire_link(false)                            # the next attempt comes by time
		_dial_at = maxf(_dial_at, _now() + 2.0)
	elif phase == Phase.JOINING and id == &"no_connection" and _dials < NetRules.DIAL_TRIES:
		_dial()
	else:
		_fail_out(id, text)

func _refused(id: StringName, text: String) -> void:
	if phase == Phase.RECONNECTING and id == &"full":
		_retire_link(false)
		_dial_at = _now() + NetRules.REDIAL_EVERY
		return
	_fail_out(id, text)

# --- people come and go ------------------------------------------------------------------------------------------------

func _on_hello(peer: int, info: Dictionary) -> void:
	var g := _seats[1]
	if g != null and g.ticket != info["ticket"] and not (g.lost_at >= 0.0 and g.card.name == info["card"].name):
		_link.refuse(peer, Wire.Refuse.FULL)
		return
	if g != null:
		if g.peer != peer and _link.connected(g.peer):
			_link.drop(g.peer)
		g.ticket = info["ticket"]          # his game may have been started again
		log_line("guest is back")
	else:
		g = Member.new()
		g.seat = 1
		g.ticket = info["ticket"]
		_seats[1] = g
	g.peer = peer
	g.card = info["card"]
	g.lost_at = -1.0
	g.loading = 0.0
	g.state = &"lobby" if phase == Phase.LOBBY else &"loading"
	hub_live(false)
	_link.admit(peer)
	var w := Wire.Writer.new().u8(Wire.Msg.WELCOME).u8(1)
	NetLink.write_card(w, _seats[0].card)
	w.u8(int(phase != Phase.LOBBY)).u32(match_no).u32(seed_value).text(String(mode), 20).text(code, 8).variant(options)
	_link.send(peer, w.data(), true)
	members_changed.emit()
	if phase == Phase.LOBBY and bool(options.get("auto_start", false)):
		start.call_deferred()

func hub_live(on: bool) -> void:
	if is_instance_valid(hub):
		hub.live = on

func _read_welcome(r: Wire.Reader) -> void:
	if phase not in [Phase.JOINING, Phase.RECONNECTING]:
		return
	r.u8()
	var h := Member.new()
	h.seat = 0
	h.peer = 1
	h.card = NetLink.read_card(r)
	var running := r.u8() == 1
	var number := r.u32()
	var new_seed := r.u32()
	var new_mode := StringName(r.text())
	var new_code := r.text()
	var new_options: Variant = r.variant()
	if r.bad or not new_options is Dictionary or not Modes.valid(new_mode, new_options):
		_fail_out(&"no_connection", "Your friend's game sent something this version does not know.")
		return
	_seats[0] = h
	h.state = &"playing" if running else &"lobby"
	mode = new_mode
	options = new_options
	seed_value = new_seed
	if not new_code.is_empty():
		code = new_code
	_lost_at = -1.0
	seconds_left = 0
	clock = NetClock.new()
	var same := running and number == match_no and is_instance_valid(hub)
	match_no = number
	if same:
		log_line("back in the running match")
		_set_phase(Phase.LOADING)
		if _stands:
			_send_ready()                         # otherwise world_ready does it, the map is still being built
	elif running:
		_load_match()
	else:
		if phase == Phase.RECONNECTING:
			_go_lobby()
		else:
			_set_phase(Phase.LOBBY)
	members_changed.emit()

func _on_closed(peer: int, polite: bool) -> void:
	if seat == 0:
		var g := _seats[1]
		if g == null or g.peer != peer:
			return
		if polite or phase == Phase.LOBBY:
			_forget_guest()
		else:
			_guest_lost()
	elif polite:
		_fail_out(&"host_left", "Your friend left the game.")
	elif phase in [Phase.LOADING, Phase.PLAYING]:
		_connection_lost()
	elif phase == Phase.LOBBY:
		_fail_out(&"lost", "The connection to your friend broke.")
	elif phase == Phase.JOINING:
		_link_failed(&"no_connection", "Your PCs could not reach each other.")

## Host: the figure stays protected in its place, the seat is kept for a minute.
func _guest_lost() -> void:
	var g := _seats[1]
	if g.lost_at >= 0.0:
		return
	log_line("guest lost")
	g.lost_at = _now()
	hub_live(false)
	if is_instance_valid(crew):
		crew.guest_lost(true)
	members_changed.emit()

func _forget_guest() -> void:
	log_line("guest is gone")
	_seats[1] = null
	hub_live(false)
	if is_instance_valid(crew):
		crew.remove_body(1)
	members_changed.emit()
	if phase == Phase.LOADING and _stands:
		_check_all_ready()

func _connection_lost() -> void:
	if phase == Phase.RECONNECTING:
		return
	_lost_at = _now()
	_dial_at = 0.0
	_seats[0].lost_at = _lost_at
	if is_instance_valid(crew):
		crew.guest_lost(true)
	if _stands and not _paused:                   # nobody would see what he does now, so nothing happens and no round is wasted
		_paused = true
		get_tree().paused = true
	_set_phase(Phase.RECONNECTING)

# --- scenes ------------------------------------------------------------------------------------------------------------

func _send_scene(what: Scene, result := {}) -> void:
	var g := _seats[1]
	if g == null or _link == null:
		return
	_link.send(g.peer, Wire.Writer.new().u8(Wire.Msg.SCENE).u8(what).u32(match_no).u32(seed_value).text(String(mode), 20) \
		.variant(result if what == Scene.FINISH else options).data(), true)

func _read_scene(r: Wire.Reader) -> void:
	var what := r.u8()
	var number := r.u32()
	var new_seed := r.u32()
	var new_mode := StringName(r.text())
	var data: Variant = r.variant()
	if r.bad or not data is Dictionary:
		return
	match what:
		Scene.MODE, Scene.START:
			if not Modes.valid(new_mode, data):
				return
			mode = new_mode
			options = data
			if what == Scene.START:
				match_no = number
				seed_value = new_seed
				_load_match()
			members_changed.emit()
		Scene.LOBBY:
			_go_lobby()
		Scene.FINISH:
			finished.emit(Text.clean_result(data))
		Scene.GO:
			if number == match_no and _stands:
				tick = new_seed                   # this message carries the clock of the host here
				_enter_match()

func _load_match() -> void:
	_leave_world()
	for m in _seats:
		if m != null:
			m.state = &"loading"
			m.loading = 0.0
			m.ready = false
	_progress_sent = -1.0
	hub = Hub.new()
	hub.name = "Hub"
	hub.net = self
	hub.seat = seat
	add_child(hub)
	NetShare.hub = hub
	_set_phase(Phase.LOADING)
	members_changed.emit()
	get_tree().paused = false
	var path := Modes.prepare(get_tree(), mode, options, seed_value)
	if get_tree().has_meta((load(LOADING) as GDScript).TARGET):
		get_tree().remove_meta((load(LOADING) as GDScript).TARGET)     # another change of scene was on its way
	if (load(LOADING) as GDScript).go(get_tree(), path, "online") != OK:
		_fail_out(&"load_failed", "The map could not be loaded.")

func _go_lobby() -> void:
	_leave_world()
	for m in _seats:
		if m != null:
			m.state = &"lobby"
			m.loading = 0.0
			m.ready = false
	if seat == 0 and _seats[1] != null and _seats[1].lost_at >= 0.0:
		_forget_guest()
	_set_phase(Phase.LOBBY)
	_open_title()

func _leave_world() -> void:
	_stands = false
	_unpause()
	for node: Node in [units, crew, hub]:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	units = null
	crew = null
	hub = null
	NetShare.hub = null
	world = null
	local = null

func _unpause() -> void:
	if _paused:
		_paused = false
		get_tree().paused = false

## Called by a world scene once its player exists (deferred is fine). No-op offline.
func world_ready(root: Node, player_node: Node, _key := "", _seed := -1) -> void:
	if not active or phase not in [Phase.LOADING, Phase.RECONNECTING] or player_node == null or _stands:
		return
	world = root
	local = player_node as Player
	local.peer_id = seat + 1
	local.set_meta(&"net_down", false)
	crew = Crew.new()
	crew.name = "Crew"
	crew.net = self
	add_child(crew)
	units = Units.new()
	units.name = "Units"
	units.net = self
	add_child(units)
	Modes.enter(self, mode)
	# A few frames for everything that is built late, then this world waits for the other one.
	for i in 8:
		await get_tree().process_frame
		if world != root or not is_instance_valid(root):
			return
	while _still_warming():
		await get_tree().process_frame
		if world != root or not is_instance_valid(root):
			return
	_stands = true
	tick = 0
	var me := _seats[seat]
	me.state = &"ready"
	me.loading = 1.0
	log_line("world stands")
	hub.retry_waiting()
	if _seats[1 - seat] != null:
		_paused = true
		get_tree().paused = true
	members_changed.emit()
	if seat != 0:
		_send_ready()
	else:
		_check_all_ready()

## The loading picture still prepares the graphics of this PC (netui). It ends by itself.
func _still_warming() -> bool:
	var loading := load(LOADING) as GDScript
	if not loading.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "warm_ready"):
		return false
	return not loading.call(&"warm_ready", get_tree())

func _send_ready() -> void:
	_send_progress()
	if _link != null:
		_link.send(1, Wire.Writer.new().u8(Wire.Msg.READY).u32(match_no).data(), true)

func _guest_ready(number: int) -> void:
	var g := _seats[1]
	if number != match_no or g == null:
		return
	g.state = &"ready"
	g.loading = 1.0
	members_changed.emit()
	if phase == Phase.PLAYING:
		_let_guest_in()
	else:
		_check_all_ready()

## Host: the match starts when both worlds stand, or alone when nobody is expected any more.
func _check_all_ready() -> void:
	var g := _seats[1]
	if not _stands or phase != Phase.LOADING or (g != null and g.state != &"ready"):
		return
	_enter_match()
	if g != null:
		_let_guest_in()

func _let_guest_in() -> void:
	var g := _seats[1]
	g.state = &"playing"
	crew.add_body(1, g.card)
	crew.guest_lost(false)
	units.guest_in()
	hub.baseline()
	_link.send(g.peer, Wire.Writer.new().u8(Wire.Msg.SCENE).u8(Scene.GO).u32(match_no).u32(tick).text(String(mode), 20).variant({}).data(), true)
	members_changed.emit()

func _enter_match() -> void:
	clock.forget_rtt()
	_pings.clear()
	_unpause()
	_seats[seat].state = &"playing"
	if seat != 0:
		_seats[0].state = &"playing"
		_seats[0].lost_at = -1.0
		crew.add_body(0, _seats[0].card)
		crew.guest_lost(false)
	var again := phase == Phase.PLAYING
	_set_phase(Phase.PLAYING)
	if not again:
		started.emit()

# --- messages ----------------------------------------------------------------------------------------------------------

func send_sure(data: PackedByteArray) -> void:
	if _link != null:
		_link.send(_peer(), data, true)

func send_fast(data: PackedByteArray) -> void:
	if _link != null:
		_link.send(_peer(), data, false)

func _send_progress() -> void:
	var me := _seats[seat]
	_progress_sent = me.loading
	send_sure(Wire.Writer.new().u8(Wire.Msg.PROGRESS).u8(roundi(me.loading * 200.0)).u8(int(me.ready)).data())

func _on_message(peer: int, type: int, r: Wire.Reader) -> void:
	var other := _seats[1 - seat]
	if seat == 0 and (other == null or other.peer != peer):
		return
	match type:
		Wire.Msg.PING:
			var id := r.u32()
			var his_ping := r.u16()
			var his_loss := r.u8() / 250.0
			if not r.bad:
				if other != null:
					other.ping_ms = his_ping
					other.loss = clampf(his_loss, 0.0, 1.0)
				_link.send(peer, Wire.Writer.new().u8(Wire.Msg.PONG).u32(id).data(), false)
		Wire.Msg.PONG:
			var id := r.u32()
			if _pings.has(id) and other != null:
				clock.on_pong(_pings[id], _now())
				_pings.erase(id)
		Wire.Msg.PROGRESS:
			if other != null:
				var share := r.u8() / 200.0
				var ready := r.u8() == 1
				if not r.bad and (share != other.loading or ready != other.ready):
					other.loading = share
					other.ready = ready
					members_changed.emit()
		Wire.Msg.WELCOME:
			if seat != 0:
				_read_welcome(r)
		Wire.Msg.SCENE:
			if seat != 0:
				_read_scene(r)
		Wire.Msg.CODE:
			if seat != 0:
				code = r.text()
				code_changed.emit(code)
		Wire.Msg.READY:
			if seat == 0:
				_guest_ready(r.u32())
		Wire.Msg.SHARE, Wire.Msg.ASK:
			if is_instance_valid(hub) and (type == Wire.Msg.SHARE) == (seat != 0) and not hub.receive(r):
				push_warning("Net: unreadable shared state")
				_link.counters["bad"] += 1
		Wire.Msg.POSE:
			if is_instance_valid(crew):
				crew.receive_pose(r)
		Wire.Msg.UNITS:
			if seat != 0 and is_instance_valid(units):
				units.receive(r)
		Wire.Msg.PLACES:
			if seat != 0 and is_instance_valid(hub):
				hub.receive_places(r)

# --- per tick ----------------------------------------------------------------------------------------------------------

func _physics_process(_dt: float) -> void:
	var from := Time.get_ticks_usec()
	_tick()
	if phase == Phase.PLAYING:
		cost.x += Time.get_ticks_usec() - from
		cost.y += 1.0
		var spent := Time.get_ticks_usec() - from
		if spent > 25000:
			log_line("slow tick %d: %d ms" % [tick, spent / 1000])
		cost.z = maxf(cost.z, spent)

func _tick() -> void:
	var now := _now()
	for entry: Array in _old.duplicate():
		(entry[0] as NetLink).poll(now)
		if now >= entry[1] or (entry[0] as NetLink).peers.is_empty():
			(entry[0] as NetLink).close()
			_old.erase(entry)
	if not active:
		set_physics_process(not _old.is_empty())
		return
	if _link != null:
		_link.deaf = now < _cut_until
		_link.poll(now)
	if not active:
		return
	_watch(now)
	if not active:
		return
	if phase == Phase.PLAYING and not get_tree().paused:
		tick += 1
	if _stands and is_instance_valid(hub):
		if seat == 0 and hub.live:
			if tick % NetRules.SCAN_EVERY == 0:
				hub.scan()
			if tick % NetRules.UNITS_EVERY == 0:
				hub.places(time())
				units.send(time())
		elif seat != 0:
			hub.show_places(view_time())
		if phase == Phase.PLAYING:
			crew.step(tick)
		hub.flush()
	_bandwidth(now)

func _watch(now: float) -> void:
	var other := _seats[1 - seat]
	if now >= _next_ping and other != null and other.lost_at < 0.0:
		_next_ping = now + 0.5
		_ping_id += 1
		_pings[_ping_id] = now
		_pings.erase(_ping_id - 20)
		var me := _seats[seat]
		me.ping_ms = roundi(clock.rtt * 1000.0)
		me.loss = snappedf(_link.loss(other.peer), 0.004) if _link != null else 1.0
		send_fast(Wire.Writer.new().u8(Wire.Msg.PING).u32(_ping_id).u16(clampi(me.ping_ms, 0, 65535)).u8(roundi(me.loss * 250.0)).data())
	if seat == 0:
		if other == null:
			seconds_left = 0
			return
		if other.lost_at >= 0.0:
			seconds_left = ceili(NetRules.REJOIN_SECONDS - (now - other.lost_at))
			if _link.connected(other.peer) and _link.silence(other.peer) < 1.0:
				_guest_answers()
			elif phase == Phase.LOADING and _stands and now - other.lost_at > ALONE_AFTER:
				_enter_match()                    # his place stays, he comes into the running match
			elif seconds_left <= 0:
				if _link.connected(other.peer):
					_link.drop(other.peer)
				_forget_guest()
			return
		var limit := NetRules.LOADING_SILENCE if other.state == &"loading" else NetRules.LOST_SILENCE
		if _link.silence(other.peer) > limit:
			_guest_lost()
		return
	match phase:
		Phase.JOINING:
			if now > _dial_at + NetRules.DIAL_TIMEOUT:
				_link_failed(&"no_connection", "Your friend's PC did not answer.")
		Phase.LOBBY:
			if _link.silence(1) > NetRules.LOADING_SILENCE:
				_fail_out(&"lost", "The connection to your friend broke.")
		Phase.LOADING, Phase.PLAYING:
			var busy := other != null and other.state == &"loading"
			if _link == null or _link.silence(1) > (NetRules.LOADING_SILENCE if busy or phase == Phase.LOADING else NetRules.LOST_SILENCE):
				_connection_lost()
		Phase.RECONNECTING:
			seconds_left = ceili(NetRules.REJOIN_SECONDS - (now - _lost_at))
			if seconds_left <= 0:
				_fail_out(&"lost", "The connection to your friend could not be restored.")
			elif _link != null and _dials_kept() and _link.connected(1) and _link.silence(1) < 1.0:
				_host_answers()
			elif now >= _cut_until and now >= _dial_at and now - _lost_at > NetRules.REDIAL_SILENCE - NetRules.LOST_SILENCE:
				stats["redials"] += 1
				_dial()

## The old line is still the one that broke (no new attempt was made yet).
func _dials_kept() -> bool:
	return _dial_at == 0.0

## The line was only quiet, nothing got lost on it: reliable packets arrive in order after the pause.
func _host_answers() -> void:
	if _seats[seat].state == &"playing":
		_unpause()                            # otherwise this world still waits for the other one
	log_line("line is back")
	_lost_at = -1.0
	seconds_left = 0
	_seats[0].lost_at = -1.0
	crew.guest_lost(false)
	_set_phase(Phase.PLAYING if _seats[seat].state == &"playing" else Phase.LOADING)

func _guest_answers() -> void:
	var g := _seats[1]
	log_line("guest answers again")
	g.lost_at = -1.0
	if g.state == &"playing" and is_instance_valid(crew):
		crew.guest_lost(false)
		units.guest_in()
		hub.baseline()
	members_changed.emit()

func _bandwidth(now: float) -> void:
	if now - _bw[0] < 1.0 or _link == null or _link.transport == null:
		return
	var st := _link.transport.stats()
	if _bw[0] > 0.0 and st["tx_bytes"] >= _bw[1] and st["rx_bytes"] >= _bw[2]:
		stats["tx_kbit"] = (st["tx_bytes"] - _bw[1]) * 0.008 / (now - _bw[0])
		stats["rx_kbit"] = (st["rx_bytes"] - _bw[2]) * 0.008 / (now - _bw[0])
		if phase == Phase.PLAYING:
			stats["tx_max"] = maxf(stats["tx_max"], stats["tx_kbit"])
			stats["rx_max"] = maxf(stats["rx_max"], stats["rx_kbit"])
	_bw = [now, st["tx_bytes"], st["rx_bytes"]]

# =====================================================================================================================
# Match side: bodies, time, places
# =====================================================================================================================

## The player of a seat: the real one here, a figure steered by the other PC there. null while he is away.
func body_of(at_seat: int) -> Node:
	if at_seat == seat:
		return local if is_instance_valid(local) else null
	return crew.body(at_seat) if is_instance_valid(crew) else null

func local_player() -> Node:
	if active and is_instance_valid(local):
		return local
	return get_tree().get_first_node_in_group(&"player")

func players() -> Array[Node]:
	if is_instance_valid(hub):
		return hub.players()
	return get_tree().get_nodes_in_group(&"player")

## Seconds of this PC. Every sender stamps his own clock, the receiver learns the difference (NetClock).
func time() -> float:
	return _now()

## Time of the other PC at which moving things are shown here.
func view_time() -> float:
	return clock.render_time(_now(), interp())

func interp() -> float:
	return clampf(NetRules.INTERP + clock.jitter * 2.0 - 0.02, NetRules.INTERP, NetRules.INTERP_MAX)

## What the world was shifted by (origin rebasing). Places travel unshifted.
func world_offset() -> Vector3:
	if not is_instance_valid(world):
		return Vector3.ZERO
	for name_: StringName in [&"streamer", &"world"]:
		var s: Variant = world.get(name_)
		if s is Node and is_instance_valid(s) and s.get("offset") is Vector3:
			return s.offset
	return Vector3.ZERO

func refuse_note(why: String) -> void:
	stats["refused"][why] = int(stats["refused"].get(why, 0)) + 1

func report() -> Dictionary:
	var out := {"seat": seat, "phase": Phase.keys()[phase], "tick": tick, "rtt_ms": roundi(clock.rtt * 1000.0), "stats": stats.duplicate(true)}
	out["us_per_tick"] = snappedf(cost.x / maxf(cost.y, 1.0), 0.1)
	out["us_worst"] = cost.z
	if is_instance_valid(hub):
		out["share"] = hub.stats.duplicate()
	if is_instance_valid(units):
		out["units"] = units.stats.duplicate()
	if _link != null:
		out["link"] = _link.counters.duplicate()
	return out

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and active:
		_say_bye_now()

func _say_bye_now() -> void:
	_stop(&"", "")
	for entry: Array in _old:
		(entry[0] as NetLink).poll(_now())
	OS.delay_msec(60)
	for entry: Array in _old:
		(entry[0] as NetLink).poll(_now())
		(entry[0] as NetLink).close()
	_old.clear()

func _exit_tree() -> void:
	_quitting = true
	if active or not _old.is_empty():
		_say_bye_now()
	# A WebRTC peer can hang the process at exit (GDExtension teardown). Only after a session over WebRTC.
	if _hard_exit:
		OS.kill(OS.get_process_id())
