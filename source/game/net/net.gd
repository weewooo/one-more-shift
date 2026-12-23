extends Node
signal joined(net_id: int)                ## client: WELCOME applied, the match is on
signal peer_joined(net_id: int, name: String)
signal peer_left(net_id: int, reason: String)
signal refused(text: String)              ## client: the host refused us or never answered
signal ended(reason: String)              ## the session is over (host left, closed)
signal lobby_ready(code: String)
signal guest_requested(nickname: String)
signal guest_waiting(reason: String)

var keep_invite := false
var _review_peer := 0
var _review_until := 0.0
var _returning := false

var online := false
var is_friends := false
var deathmatch := false
var cooperative := false
var endless_coop := false
const SHARED := ["push", "daily", "arena", "custom", "course"]
var mode_data := {}
var _mode := ""
var _card := {}
var zombies := false
var zombie_game: Node:
	get: return match_game if zombies else null
var match_game: Node
var duel_game: Node:
	get: return match_game if deathmatch else null
var coop_game: Node:
	get: return match_game if cooperative else null
var _pending_match := PackedByteArray()
var _last_ping := -1.0
var _hard_exit := false
var _loading := false

enum Role { NONE, HOST, CLIENT }

const INTERP_DELAY := RemotePlayer.INTERP_DELAY
const SPAWN_SPACING := 2.0
const MAP_NAMES := ["Training Hall", "Freight Yard", "Turbine Bay", "Skybridge", "Relay Court"]

var active := false
var role := Role.NONE
var session: NetSession
var clock := NetClock.new()
var ids := NetIds.new()
var replicator := Replicator.new()
var tick := 0                              ## host: simulation ticks since the session began; client: newest host tick seen
var world: Node
var local: Player
var local_slot: NetSlot
var slots := {}                            ## net_id -> NetSlot
var player_net: PlayerNet                  ## client: prediction of the local player
var pre_sim_hook := Callable()             ## (player: Player, seq: int): called before a networked player's command runs
var spawn_xf := Transform3D.IDENTITY
var net_id := 0                            ## my id (host: its own slot)
var last_error := ""
var stats := {"tx_bps": 0.0, "rx_bps": 0.0, "snap_rx": 0, "snap_bytes_last": 0, "welcome_bytes": 0}

var _transport: NetTransport
var _name := "Player"
var map_id := 0
var _selected_map := 0

var _welcome_pending: Dictionary = {}      ## client: WELCOME parsed before the world was ready
var _waiting: Array[int] = []              ## host: peers that passed HELLO and wait for a world
var _bw_t := 0.0
var _bw_tx := 0
var _bw_rx := 0
var _closing := false

func set_player_card(value: Dictionary) -> void:
	if not active:
		_card = NetSession.Cards.sanitize(value)
		set_display_name(_card.name)

func set_display_name(value: String) -> void:
	if not active:
		_name = Wire.display_name(value)

func display_name() -> String:
	return _name

func set_map(index: int) -> void:
	if not active:
		_selected_map = clampi(index, 0, MAP_NAMES.size() - 1)

func _ready() -> void:
	set_physics_process(false)
	set_process(false)
	process_mode = Node.PROCESS_MODE_ALWAYS

func _now() -> float:
	return Time.get_ticks_usec() / 1000000.0

func _make_transport() -> NetTransport:
	return EnetTransport.new()

func start_host(port := EnetTransport.DEFAULT_PORT, lan := false, max_players := 4) -> Error:
	if active:
		return ERR_ALREADY_IN_USE
	_reset()
	_transport = _make_transport()
	session = NetSession.new()
	session.player_name = _name
	session.player_card = _card
	_wire_session()
	var e := session.host(_transport, {"port": port, "lan": lan, "max_players": max_players, "max_peers": max_players}, _now())
	if e != OK:
		last_error = "Could not open port %d." % port
		session = null
		_transport = null
		return e
	role = Role.HOST
	_activate()
	if OS.is_debug_build(): print("NET host listening on %s:%d" % ["*" if lan else "127.0.0.1", port])
	return OK

func start_client(address: String, port := EnetTransport.DEFAULT_PORT) -> Error:
	if active:
		return ERR_ALREADY_IN_USE
	_reset()
	_transport = _make_transport()
	session = NetSession.new()
	session.player_name = _name
	session.player_card = _card
	_wire_session()
	var e := session.join(_transport, {"address": address, "port": port}, _now())
	if e != OK:
		last_error = "Could not start a connection to %s:%d." % [address, port]
		session = null
		_transport = null
		return e
	role = Role.CLIENT
	_activate()
	if OS.is_debug_build(): print("NET joining %s:%d" % [address, port])
	return OK

func host_online(duel := false, coop := false, endless := false) -> Error:
	return _open_online(true, "", duel, coop, endless)

func host_zombie() -> Error:
	var err := _open_online(true, "", false, true)
	if err == OK:
		zombies = true
		_mode = "zombie"
	return err

func host_mode(mode: String, data: Dictionary = {}) -> Error:
	if mode not in SHARED or (mode in ["push", "arena"] and not data.is_empty()):
		return ERR_INVALID_PARAMETER
	var shared := load("res://game/net/shared_mode.gd") as GDScript
	if mode == "daily":
		data = shared.host_data(mode)
	var clean: Dictionary = shared.sanitize(mode, data)
	if (mode in ["custom", "course", "daily"] and clean.is_empty()) or JSON.stringify(clean).to_utf8_buffer().size() > 2000:
		return ERR_INVALID_DATA
	var err := _open_online(true, "", false, true, true)
	if err == OK:
		_mode = mode
		mode_data = clean
	return err

func join_online(code: String) -> Error:
	return _open_online(false, code, false)

# The dedicated server is not a player. Its two clients own separate slots
# and receive an authenticated, client-relative duel state.
func join_friends(address: String, port: int, invite: String) -> Error:
	if active:
		return ERR_ALREADY_IN_USE
	const FriendsTransport := preload("res://game/net/dedicated/friends_transport.gd")
	if not FriendsTransport.valid_ip(address) or port < 1 or port > 65535 or not FriendsTransport.valid_token(invite):
		return ERR_INVALID_PARAMETER
	_reset()
	_transport = FriendsTransport.new()
	session = preload("res://game/net/dedicated/friends_session.gd").new()
	session.player_name = _name
	session.player_card = _card
	_wire_session()
	var err := session.join(_transport, {"address": address, "port": port, "invite": invite}, _now())
	if err != OK:
		_transport.close()
		session = null
		_transport = null
		return err
	is_friends = true
	online = true
	deathmatch = true
	role = Role.CLIENT
	_activate()
	return OK

func _open_online(hosting: bool, code: String, duel: bool, coop := false, endless := false) -> Error:
	if active:
		return ERR_ALREADY_IN_USE
	_reset()
	var link := preload("res://game/net/online/webrtc_transport.gd").new()
	_transport = link
	session = NetSession.new()
	session.player_name = _name
	session.player_card = _card
	_wire_session()
	link.lobby_ready.connect(lobby_ready.emit)
	link.failed.connect(func(reason: String):
		last_error = reason
		session.set_state(NetSession.State.ENDED))
	var err := session.host(link, {"max_players": 2}, _now()) if hosting else session.join(link, {"code": code}, _now())
	if err != OK:
		link.close()
		return err
	online = true
	deathmatch = duel
	cooperative = coop and not duel
	endless_coop = cooperative and endless
	map_id = _selected_map if hosting and not cooperative else 0
	role = Role.HOST if hosting else Role.CLIENT
	_activate()
	return OK

func invite_code() -> String:
	return _transport.code if keep_invite and online and is_host() else ""

func guest_seconds_left() -> int:
	return maxi(0, ceili(_review_until - _now())) if _review_peer != 0 else 0

func review_guest(accept: bool) -> void:
	if _review_peer == 0 or not is_host() or not keep_invite:
		return
	var peer := _review_peer
	_review_peer = 0
	if not accept or _now() >= _review_until:
		_transport.disconnect_peer(peer)
		return
	_waiting.append(peer)
	_enter_room.call_deferred()

func _enter_room() -> void:
	if not online or _loading or (is_host() and _waiting.is_empty()):
		return
	_loading = true
	get_tree().paused = false
	if get_tree().has_meta(&"training_mode"):
		get_tree().remove_meta(&"training_mode")
	if preload("res://game/ui/shift_loading.gd").go(get_tree(), "res://game/main.tscn", "online") != OK:
		_end("Could not load the multiplayer room.")

func _reset() -> void:
	is_friends = false
	world = null
	local = null
	_loading = false
	ids.clear()
	slots.clear()
	tick = 0
	net_id = 0
	local_slot = null
	player_net = null
	_welcome_pending = {}
	_waiting.clear()
	last_error = ""
	_closing = false
	clock = NetClock.new()
	_last_ping = -1.0
	replicator = Replicator.new()

func _activate() -> void:
	active = true
	set_physics_process(true)

func _wire_session() -> void:
	session.message.connect(_on_message)
	session.peer_hello.connect(_on_peer_hello)
	session.peer_left.connect(_on_peer_left)
	session.refused.connect(func(_code: int, text: String) -> void:
		last_error = text
		if OS.is_debug_build(): print("NET refused: ", text)
		refused.emit(text))
	session.disconnected.connect(func(reason: String) -> void:
		last_error = reason
		if OS.is_debug_build(): print("NET disconnected: ", reason))

func is_host() -> bool:
	return active and role == Role.HOST

func is_client() -> bool:
	return active and role == Role.CLIENT

## The player this machine controls. Offline it is the one player in the scene, so hooks can call this unconditionally.
func local_player() -> Node:
	if active and local != null and is_instance_valid(local):
		return local
	return get_tree().get_first_node_in_group(&"player")

## All players that take part in the simulation: bodies on the host, the local body on a client.
func players() -> Array[Node]:
	var out: Array[Node] = []
	for s: NetSlot in slots.values():
		if s.player != null and is_instance_valid(s.player):
			out.append(s.player)
	if out.is_empty():
		var p := get_tree().get_first_node_in_group(&"player")
		if p != null:
			out.append(p)
	return out

func peer_of(p: Node) -> int:
	for s: NetSlot in slots.values():
		if s.player == p:
			return s.peer
	return 0

func in_session() -> bool:
	return active and session != null and session.state == NetSession.State.IN_MATCH

# --- spawn hook --------------------------------------------------------------------------------

## Called by a world scene once its local player exists (deferred is fine). No-op offline.
func world_ready(root: Node, player_node: Node, key := "", seed_value := -1) -> void:
	if not active or player_node == null:
		return
	world = root
	local = player_node as Player
	if _returning:
		_reopen_invite.call_deferred()
		return
	if is_host():
		session.world_key = "duel" if deathmatch else ("coop" if cooperative else key)
		session.seed = seed_value
		if endless_coop or zombies:
			session.world_key = _mode if not _mode.is_empty() else "endless_coop"
			session.seed = int(mode_data.get("seed", randi() & 0x7fffffff))
		spawn_xf = local.global_transform
		if local_slot == null:
			local_slot = NetSlot.new()
			local_slot.net_id = ids.alloc(NetIds.Kind.PLAYER)
			local_slot.peer = 1
			local_slot.is_local = true
			local_slot.name = _name
			local_slot.welcomed = true
			net_id = local_slot.net_id
			slots[net_id] = local_slot
		local_slot.player = local
		# a reloaded world: bodies of earlier peers died with the old scene
		for s: NetSlot in slots.values():
			if s.sim != null and not is_instance_valid(s.player):
				_respawn_sim(s)
		for peer in _waiting.duplicate():
			_welcome(peer)
		_waiting.clear()
	else:
		if not _welcome_pending.is_empty():
			var w := _welcome_pending
			_welcome_pending = {}
			_apply_welcome(w)
		elif local_slot != null:
			_rebind_client_world()

func spawn_for_index(i: int) -> Transform3D:
	var xf := spawn_xf
	xf.origin += spawn_xf.basis * Vector3(SPAWN_SPACING * i, 0.0, 0.0)
	return xf

# --- host: peers ---------------------------------------------------------------------------------

func _on_peer_hello(peer: int, _info: Dictionary) -> void:
	if OS.is_debug_build(): print("NET peer %d said hello" % peer)
	if world == null or local == null:
		if online:
			_transport.call("set_locked", true)
			if keep_invite:
				_review_peer = peer
				_review_until = _now() + 6.0
				guest_requested.emit(Wire.display_name(_info.get("name", "Player")))
				return
		_waiting.append(peer)
		if online:
			_enter_room.call_deferred()
	else:
		_welcome(peer)

func _respawn_sim(s: NetSlot) -> void:
	var pos := spawn_for_index(slots.size())
	var h := HostPlayer.spawn(world, s.net_id, s.peer, pos, local)
	_tag(h.body, s.name)
	h.hook = pre_sim_hook
	s.sim = h
	s.player = h.player

func _welcome(peer: int) -> void:
	var info: NetSession.PeerInfo = session.peers.get(peer)
	if info == null or info.welcomed:
		return
	var s := NetSlot.new()
	s.net_id = ids.alloc(NetIds.Kind.PLAYER)
	s.peer = peer
	s.name = info.name
	var index := slots.size()
	var xf := spawn_for_index(index)
	var h := HostPlayer.spawn(world, s.net_id, peer, xf, local)
	_tag(h.body, s.name, info.card)
	h.hook = pre_sim_hook
	s.sim = h
	s.player = h.player
	# one canonical initial state for both ends: through the wire format, then imported on the host too
	var raw := SimCodec.pack_sim(h.player.export_sim_state())
	var st := SimCodec.unpack_sim(raw)
	h.player.import_sim_state(st)
	s.spawn_state = st
	s.welcomed = true
	info.welcomed = true
	var w := Wire.Writer.new()
	w.u8(Wire.Msg.WELCOME).u16(s.net_id).u32(tick)
	w.u8(1 if session.seed >= 0 else 0).u32(maxi(session.seed, 0))
	w.text(session.world_key, 40).u8(map_id).vec3(xf.origin).f32(xf.basis.get_euler().y)
	w.blob(raw)
	var others: Array = []
	for o: NetSlot in slots.values():
		others.append(o)
	w.u8(others.size())
	for o: NetSlot in others:
		var oe := Replicator.entry_of(o)
		w.u16(o.net_id).vec3(oe["pos"]).f32(oe["yaw"]).text(o.name, 24)
		if online:
			NetSession.write_card(w, _card)
	if session.world_key in SHARED:
		w.blob(JSON.stringify(mode_data).to_utf8_buffer())
	stats["welcome_bytes"] = w.size()
	session.send_reliable(peer, w.data())
	# tell the others
	var sp := Wire.Writer.new().u8(Wire.Msg.SPAWN).u16(s.net_id).vec3(xf.origin).f32(xf.basis.get_euler().y)
	session.broadcast_reliable(sp.text(s.name, 24).data(), peer)
	slots[s.net_id] = s
	if deathmatch or cooperative:
		_start_match()
	if OS.is_debug_build(): print("NET peer %d is player %d at %s" % [peer, s.net_id, xf.origin])
	peer_joined.emit(s.net_id, s.name)

func _on_peer_left(peer: int, reason: String) -> void:
	var gone: NetSlot
	for s: NetSlot in slots.values():
		if s.peer == peer and not s.is_local:
			gone = s
	_waiting.erase(peer)
	if online and keep_invite and is_host() and not _closing:
		_review_peer = 0
		if session.state != NetSession.State.ENDED:
			session.set_state(NetSession.State.LOBBY)
			if not _loading:
				_transport.call("set_locked", false)
				guest_waiting.emit("The guest left or was removed. Your code is still active.")
			elif not _returning:
				_returning = true
				if is_instance_valid(world):
					_reopen_invite.call_deferred()
	elif online and not _closing:
		last_error = "The other player left."
		session.set_state(NetSession.State.ENDED)
	if gone == null:
		return
	slots.erase(gone.net_id)
	ids.free_id(gone.net_id)
	if gone.sim != null:
		if OS.is_debug_build(): print("NETFINAL role=host peer=%d pos=%s vel=%s seq=%d executed=%d gaps=%d stalls=%d" % [peer, _v(gone.player.global_position), _v(gone.player.velocity), gone.sim.src.ack_seq, gone.sim.src.executed, gone.sim.src.gaps, gone.sim.src.stalls])
		gone.sim.free_player()
	session.broadcast_reliable(Wire.Writer.new().u8(Wire.Msg.DESPAWN).u16(gone.net_id).data())
	if OS.is_debug_build(): print("NET peer %d left (%s)" % [peer, reason])
	peer_left.emit(gone.net_id, reason)

# Preserve the host socket and its code. Discard all match-specific state
# before the next player is allowed to join.
func _reopen_invite() -> void:
	if not _returning or not is_host() or session.state == NetSession.State.ENDED:
		return
	_returning = false
	if is_instance_valid(match_game):
		match_game.queue_free()
		match_game = null
	_pending_match.clear()
	_reset()
	session.seed = -1
	session.world_key = ""
	last_error = "Guest disconnected. Your code is still active."
	get_tree().paused = false
	if get_tree().change_scene_to_file("res://game/ui/title_screen.tscn") != OK:
		_end("Could not return to the lobby.")
		return
	_transport.call("set_locked", false)

static func _v(v: Vector3) -> String:
	return "%.4f,%.4f,%.4f" % [v.x, v.y, v.z]

# --- messages ----------------------------------------------------------------------------------

func _on_message(peer: int, type: int, data: PackedByteArray) -> void:
	if type == Wire.Msg.REMATCH:
		var rival := _slot_of_peer(peer)
		var valid_sender := peer == 1 if is_friends else rival != null and not rival.is_local
		if deathmatch and in_session() and duel_game != null and valid_sender and data.size() == 5:
			duel_game.receive_rematch(data.decode_u32(1))
		return
	if type == Wire.Msg.PING or type == Wire.Msg.PONG:
		var r := Wire.Reader.new(data)
		r.u8()
		var sent := r.f64()
		if r.bad or not is_finite(sent):
			return
		if type == Wire.Msg.PING:
			session.send_unreliable(peer, Wire.Writer.new().u8(Wire.Msg.PONG).f64(sent).u32(tick).data())
		elif _last_ping >= 0.0 and sent == _last_ping:
			clock.on_pong(sent, _now())
			_last_ping = -1.0
		return
	if is_host():
		if type == Wire.Msg.CMDS:
			_host_cmds(peer, data)
		return
	match type:
		Wire.Msg.COMBAT, Wire.Msg.BODIES:
			if cooperative and match_game != null and match_game.has_method("receive_combat"):
				match_game.receive_combat(type, data)
		Wire.Msg.DUEL, Wire.Msg.COOP:
			if (deathmatch and type == Wire.Msg.DUEL and data.size() == 21) or (cooperative and type == Wire.Msg.COOP):
				if match_game != null:
					match_game.receive(data.slice(1))
				elif _pending_match.is_empty() and _initial_state(data):
					_pending_match = data.slice(1)
		Wire.Msg.WELCOME: _client_welcome(data)
		Wire.Msg.SPAWN: _client_spawn(data)
		Wire.Msg.DESPAWN: _client_despawn(data)
		Wire.Msg.SNAP: _client_snap(data)

func _initial_state(data: PackedByteArray) -> bool:
	const Duel := preload("res://game/net/duel.gd")
	if deathmatch:
		return data.size() == 21 and data[1] == Duel.Event.START
	if zombies or _mode == "course":
		return data.size() >= 6 and data.decode_u32(1) == 1 and data[5] == 0
	# Co-op prefixes its event with a sequence number and starts on wave one.
	var rules := load("res://game/net/coop.gd") as GDScript
	var size: int = rules.ENDLESS_BYTES if endless_coop else rules.STATE_BYTES
	var size_ok := data.size() == size + (9 if _mode == "arena" else 1)
	return size_ok and data.size() <= 4096 and data.decode_u32(1) == 1 and data[5] == Duel.Event.START and data.decode_u32(7) == 1

func _slot_of_peer(peer: int) -> NetSlot:
	for s: NetSlot in slots.values():
		if s.peer == peer:
			return s
	return null

func _host_cmds(peer: int, data: PackedByteArray) -> void:
	var s := _slot_of_peer(peer)
	var info: NetSession.PeerInfo = session.peers.get(peer)
	if s == null or s.sim == null or info == null:
		return
	var d := Wire.decode_cmds(data)
	if d.is_empty():
		session.counters["bad_packets"] += 1
		session.strike(info, _now(), "malformed cmds")
		return
	for c: InputCmd in d["cmds"]:
		c = Wire.normalize_cmd(c)   # clamps move length and pitch whatever the client claims
		if s.sim.src.push(c) == NetInputSource.Push.FAR:
			session.strike(info, _now(), "seq %d outside the window" % c.seq)
			return

# --- client ------------------------------------------------------------------------------------

func _client_welcome(data: PackedByteArray) -> void:
	if session.state != NetSession.State.SYNCING or not _welcome_pending.is_empty():
		return
	var r := Wire.Reader.new(data)
	r.u8()
	var w := {}
	w["id"] = r.u16()
	w["host_tick"] = r.u32()
	var has_seed := r.u8()
	var seed_v := r.u32()
	w["seed"] = seed_v if has_seed == 1 else -1
	w["key"] = r.text()
	var selected := r.u8()
	var key: String = w["key"]
	var seeded := key in ["endless_coop", "zombie"] or key in SHARED
	if selected >= MAP_NAMES.size() or ((seeded or key == "coop") and selected != 0) or (seeded and has_seed != 1):
		return
	w["pos"] = r.vec3()
	w["yaw"] = r.f32()
	var raw := r.blob()
	var n := r.u8()
	var roster: Array = []
	for _i in n:
		var entry := {"id": r.u16(), "pos": r.vec3(), "yaw": r.f32(), "name": Wire.display_name(r.text())}
		entry.card = NetSession.read_card(r, entry.name) if online else {}
		roster.append(entry)
	var settings := {}
	if key in SHARED:
		var encoded := r.blob()
		if r.bad or encoded.is_empty() or encoded.size() > 2000:
			return
		var parsed := JSON.new()
		if parsed.parse(encoded.get_string_from_utf8()) != OK or not parsed.data is Dictionary:
			return
		var shared := load("res://game/net/shared_mode.gd") as GDScript
		if key in ["push", "arena"] and not parsed.data.is_empty():
			return
		settings = shared.sanitize(key, parsed.data)
		if (key in ["daily", "custom", "course"] and settings.is_empty()) or int(settings.get("seed", seed_v)) != seed_v:
			return
	if r.bad or r.left() != 0 or n > 3 or (online and (n != 1 or (not seeded and key not in ["duel", "coop", "test_room"]))):
		push_warning("net: malformed WELCOME")
		return
	if is_friends and (w["key"] != "duel" or w["id"] not in [1, 2] or roster[0].id != 3 - w["id"]):
		return
	w["state"] = SimCodec.unpack_sim(raw)
	w["roster"] = roster
	stats["welcome_bytes"] = data.size()
	session.seed = w["seed"]
	session.world_key = w["key"]
	map_id = selected
	if local == null or world == null:
		_welcome_pending = w
		if online:
			deathmatch = w["key"] == "duel"
			_mode = key
			mode_data = settings
			zombies = key == "zombie"
			endless_coop = key == "endless_coop" or key in SHARED
			cooperative = endless_coop or zombies or key == "coop"
			_enter_room.call_deferred()
		if OS.is_debug_build(): print("NET welcome received, waiting for the world")
		return
	_apply_welcome(w)

func _apply_welcome(w: Dictionary) -> void:
	net_id = int(w["id"])
	tick = int(w["host_tick"])
	local_slot = NetSlot.new()
	local_slot.net_id = net_id
	local_slot.peer = _transport.local_id
	local_slot.name = _name
	local_slot.is_local = true
	local_slot.player = local
	local_slot.welcomed = true
	slots.clear()
	slots[net_id] = local_slot
	ids.claim(net_id, NetIds.Kind.PLAYER)
	for e: Dictionary in w["roster"]:
		_add_remote(int(e["id"]), e["pos"], float(e["yaw"]), e["name"], e.card)
	if not (w["state"] as Dictionary).is_empty():
		local.import_sim_state(w["state"])
	local.tick = 0
	local.peer_id = _transport.local_id
	local.net_role = 1
	local.reset_physics_interpolation()
	var src := NetLocalSource.new(local.input)
	local.input = src
	player_net = PlayerNet.new(local, src)
	player_net.hook = pre_sim_hook
	session.mark_in_match()
	if deathmatch or cooperative:
		_start_match()
	if OS.is_debug_build(): print("NET welcome: I am player %d at %s (seed %d, world '%s')" % [net_id, _v(local.global_position), session.seed, session.world_key])
	joined.emit(net_id)

func _start_match() -> void:
	if is_friends:
		match_game = preload("res://game/net/dedicated/friends_client.gd").new()
	elif zombies:
		match_game = load("res://game/net/zombie_coop.gd").new()
	elif _mode == "arena":
		match_game = load("res://game/net/coop_arena.gd").new()
	elif _mode == "course":
		match_game = load("res://game/net/coop_course.gd").new()
	elif cooperative:
		match_game = load("res://game/net/coop.gd").new()
	else:
		match_game = preload("res://game/net/duel.gd").new()
	add_child(match_game)
	if is_host():
		match_game.state_ready.connect(_send_match)
		for slot: NetSlot in slots.values():
			slot.player.command_simulated.connect(match_game.command)
	match_game.start(self)
	if not _pending_match.is_empty():
		match_game.receive(_pending_match)
		_pending_match.clear()

func _send_match(payload: PackedByteArray) -> void:
	session.broadcast_reliable(Wire.Writer.new().u8(Wire.Msg.COOP if cooperative else Wire.Msg.DUEL).bytes(payload).data())

## Host: combat packets of the running co-op mode (CoopCombat). Bodies are unreliable, everything else is not.
func send_combat(packet: PackedByteArray, reliable: bool) -> void:
	if not is_host() or session == null:
		return
	if reliable:
		session.broadcast_reliable(packet)
		return
	for s: NetSlot in slots.values():
		if not s.is_local and s.welcomed:
			session.send_unreliable(s.peer, packet)

func _rebind_client_world() -> void:
	# the scene was replaced: the local node is new, remotes need new bodies
	local_slot.player = local
	local.peer_id = _transport.local_id
	local.net_role = 1
	var old_inner: InputSource = local.input
	var src := NetLocalSource.new(old_inner)
	local.input = src
	player_net = PlayerNet.new(local, src)
	player_net.hook = pre_sim_hook
	for s: NetSlot in slots.values():
		if s.remote != null:
			s.remote = null
			_add_remote(s.net_id, local.global_position, 0.0, s.name)

## A duel opponent stays unmarked. Every other mode shares one partner marker.
func _tag(body: RemotePlayer.Body, nickname: String, card: Dictionary = {}) -> void:
	if not deathmatch:
		var tag := preload("res://game/ui/partner_tag.gd").new()
		tag.name = "NameTag"
		tag.setup(nickname, body.accent)
		body.add_child(tag)
	if not card.is_empty():
		body.apply_card(card)

func _add_remote(id: int, pos: Vector3, yaw: float, nickname: String, card: Dictionary = {}) -> void:
	if id == net_id or (slots.has(id) and (slots[id] as NetSlot).remote != null):
		return
	var s: NetSlot = slots.get(id, NetSlot.new())
	s.net_id = id
	s.peer = id
	s.name = nickname
	s.welcomed = true
	if world != null:
		s.remote = RemotePlayer.create(id)
		_tag(s.remote.body, nickname, card)
		world.add_child(s.remote)
		s.remote.global_position = pos
		s.remote.rotation.y = yaw
	slots[id] = s
	ids.claim(id, NetIds.Kind.PLAYER)

func _client_spawn(data: PackedByteArray) -> void:
	var r := Wire.Reader.new(data)
	r.u8()
	var id := r.u16()
	var pos := r.vec3()
	var yaw := r.f32()
	var nickname := Wire.display_name(r.text())
	if not r.bad:
		_add_remote(id, pos, yaw, nickname)
		peer_joined.emit(id, nickname)

func _client_despawn(data: PackedByteArray) -> void:
	var r := Wire.Reader.new(data)
	r.u8()
	var id := r.u16()
	var s: NetSlot = slots.get(id)
	if s != null and not s.is_local:
		if s.remote != null:
			s.remote.queue_free()
		slots.erase(id)
		ids.free_id(id)
		peer_left.emit(id, "left")

func _client_snap(data: PackedByteArray) -> void:
	var s := Snapshot.decode(data)
	if s == null:
		session.counters["bad_packets"] += 1
		return
	stats["snap_rx"] += 1
	stats["snap_bytes_last"] = data.size()
	var now := _now()
	tick = maxi(tick, s.host_tick)
	clock.on_snapshot(s.host_tick / float(Wire.TICK_RATE), now)
	if player_net != null:
		player_net.on_snapshot(s)
	var t := s.host_tick / float(Wire.TICK_RATE)
	for e: Dictionary in s.remotes:
		var slot: NetSlot = slots.get(int(e["id"]))
		if slot != null and slot.remote != null:
			slot.remote.push_sample(t, e)

# --- per tick ----------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if not active or session == null:
		return
	var now := _now()
	session.poll(now)
	if _review_peer != 0 and now >= _review_until:
		review_guest(false)
	if session.state == NetSession.State.ENDED:
		_end(last_error if last_error != "" else "closed")
		return
	if is_host():
		tick += 1
		if (deathmatch or cooperative) and slots.size() == 2 and clock.should_ping(now):
			for peer in session.admitted_peers():
				_ping(peer, now)
		for s: NetSlot in slots.values():
			if s.sim != null:
				s.sim.src.begin_tick()
				s.sim.step(dt)
		replicator.tick(tick, slots, session)
	else:
		if session.state == NetSession.State.IN_MATCH:
			if clock.should_ping(now):
				_ping(1, now)
			if player_net != null and is_instance_valid(local):
				player_net.pre_tick(dt, session)
			var t := clock.render_time(now, INTERP_DELAY)
			for s: NetSlot in slots.values():
				if s.remote != null and is_instance_valid(s.remote):
					s.remote.apply(t)
	_bandwidth(now)

func _ping(peer: int, now: float) -> void:
	_last_ping = now
	session.send_unreliable(peer, Wire.Writer.new().u8(Wire.Msg.PING).f64(now).data())

func _bandwidth(now: float) -> void:
	if now - _bw_t < 1.0:
		return
	var st := _transport.stats()
	var dt := now - _bw_t if _bw_t > 0.0 else 1.0
	stats["tx_bps"] = (int(st["tx_bytes"]) - _bw_tx) / dt
	stats["rx_bps"] = (int(st["rx_bytes"]) - _bw_rx) / dt
	_bw_tx = int(st["tx_bytes"])
	_bw_rx = int(st["rx_bytes"])
	_bw_t = now

func _end(reason: String) -> void:
	if OS.is_debug_build(): print("NET session ended: ", reason)
	var return_to_menu := online and _loading
	shutdown()
	if return_to_menu:
		last_error = reason
		get_tree().paused = false
		get_tree().change_scene_to_file.call_deferred("res://game/ui/title_screen.tscn")
	else:
		ended.emit(reason)

## Close the session and return to the inert state. Safe to call at any time and more than once.
func shutdown() -> void:
	if _closing:
		return
	_closing = true
	keep_invite = false
	_review_peer = 0
	_returning = false
	if is_instance_valid(match_game):
		match_game.queue_free()
		match_game = null
	_pending_match.clear()
	_hard_exit = _hard_exit or (_transport != null and _transport.needs_hard_exit)
	online = false
	is_friends = false
	deathmatch = false
	cooperative = false
	endless_coop = false
	zombies = false
	_mode = ""
	mode_data = {}
	map_id = 0
	_loading = false
	if session != null:
		session.close("quit")
	active = false
	role = Role.NONE
	set_physics_process(false)
	for s: NetSlot in slots.values():
		if s.remote != null and is_instance_valid(s.remote):
			s.remote.queue_free()
		if s.sim != null:
			s.sim.free_player()
	if local != null and is_instance_valid(local) and local.input is NetLocalSource:
		if player_net != null:
			player_net.resume_prediction()
		local.input = (local.input as NetLocalSource).inner
		local.net_role = 0
		local.camera_rig.net_offset = Vector3.ZERO
	slots.clear()
	player_net = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and active:
		shutdown()

func _exit_tree() -> void:
	var hard := _transport != null and _transport.needs_hard_exit
	if active:
		shutdown()
	# A WebRTC peer can hang the process at exit (GDExtension teardown). Multiplayer only, and only for transports that say so.
	if hard or _hard_exit:
		OS.kill(OS.get_process_id())

## Everything a test wants to print or assert, in one place.
func report() -> Dictionary:
	var r := {"role": int(role), "net_id": net_id, "tick": tick, "rtt": clock.rtt, "stats": stats.duplicate()}
	if player_net != null:
		r["client"] = player_net.stats.duplicate(true)
		r["host_ack"] = player_net.host_ack
	if session != null:
		r["counters"] = session.counters.duplicate()
	if _transport != null:
		r["transport"] = _transport.stats()
	return r
