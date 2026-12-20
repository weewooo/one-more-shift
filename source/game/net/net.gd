extends Node
## Autoload `Net`: the multiplayer entry point. Fully inert offline: `active` is false, no physics or process callback runs,
## nothing is parsed per frame. A session starts from `start_host` / `start_client` (menu, later) or the command line:
##   --net-host[=port]          host on 127.0.0.1 (dev transport; `--net-dev-lan` binds all interfaces in debug builds)
##   --net-join=ip:port         join a host
##   --net-sim=rtt,jitter,loss  degrade this end of the link (ms, ms, percent), for tests
##   --net-name=NAME            player name
## Transport: EnetTransport for now; a WebRTC transport (MultiplayerPeer-based, MP-6) only has to implement NetTransport.
##
## Spawn hook: world scenes call `Net.world_ready(root, local_player, key, seed)` once their player exists. The host then
## creates a simulated Player for every connected peer; a client moves its player to the host-chosen spawn and starts
## predicting. The world itself still comes from the shared seed (world replication is MP-4).

signal joined(net_id: int)                ## client: WELCOME applied, the match is on
signal peer_joined(net_id: int, name: String)
signal peer_left(net_id: int, reason: String)
signal refused(text: String)              ## client: the host refused us or never answered
signal ended(reason: String)              ## the session is over (host left, closed)
signal lobby_ready(code: String)

var online := false
var deathmatch := false
var cooperative := false
var endless_coop := false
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

var _cfg_sim := {}
var _welcome_pending: Dictionary = {}      ## client: WELCOME parsed before the world was ready
var _waiting: Array[int] = []              ## host: peers that passed HELLO and wait for a world
var _bw_t := 0.0
var _bw_tx := 0
var _bw_rx := 0
var _closing := false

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
	if not OS.is_debug_build():
		return
	var args := _all_args()
	if "--net-host" in _keys(args) or "--net-join" in _keys(args):
		_auto_start(args)

static func _all_args() -> PackedStringArray:
	var a := OS.get_cmdline_args()
	a.append_array(OS.get_cmdline_user_args())
	return a

static func _keys(args: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for a in args:
		out.append(a.get_slice("=", 0))
	return out

static func _arg(args: PackedStringArray, key: String, fallback := "") -> String:
	for a in args:
		if a == key:
			return fallback
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	return fallback

func _auto_start(args: PackedStringArray) -> void:
	set_display_name(_arg(args, "--net-name", "Player"))
	var sim := _arg(args, "--net-sim")
	if sim != "":
		_cfg_sim = SimLink.parse(sim)
	var lan := "--net-dev-lan" in _keys(args) and OS.is_debug_build()
	if "--net-host" in _keys(args):
		var port := int(_arg(args, "--net-host", str(EnetTransport.DEFAULT_PORT)))
		var e := start_host(port, lan)
		if e != OK:
			push_error("Net: host failed (%s)" % error_string(e))
	else:
		var target := _arg(args, "--net-join", "127.0.0.1:%d" % EnetTransport.DEFAULT_PORT)
		var host := target.get_slice(":", 0)
		var port2 := int(target.get_slice(":", 1)) if ":" in target else EnetTransport.DEFAULT_PORT
		var e2 := start_client(host, port2)
		if e2 != OK:
			push_error("Net: join failed (%s)" % error_string(e2))

func _now() -> float:
	return Time.get_ticks_usec() / 1000000.0

func _make_transport() -> NetTransport:
	var t: NetTransport = EnetTransport.new()
	if not _cfg_sim.is_empty():
		t = SimLink.new(t, float(_cfg_sim["rtt"]), float(_cfg_sim["jitter"]), float(_cfg_sim["loss"]))
	return t

## Configure the link degradation before start (also what --net-sim does).
func set_sim(rtt_ms: float, jitter_ms: float, loss_percent: float) -> void:
	_cfg_sim = {"rtt": rtt_ms / 1000.0, "jitter": jitter_ms / 1000.0, "loss": loss_percent / 100.0}

func start_host(port := EnetTransport.DEFAULT_PORT, lan := false, max_players := 4) -> Error:
	if active:
		return ERR_ALREADY_IN_USE
	_reset()
	_transport = _make_transport()
	session = NetSession.new()
	session.player_name = _name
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

func join_online(code: String) -> Error:
	return _open_online(false, code, false)

func _open_online(hosting: bool, code: String, duel: bool, coop := false, endless := false) -> Error:
	if active:
		return ERR_ALREADY_IN_USE
	_reset()
	var link := preload("res://game/net/online/webrtc_transport.gd").new()
	_transport = link
	session = NetSession.new()
	session.player_name = _name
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

func _enter_room() -> void:
	if not online or _loading:
		return
	_loading = true
	get_tree().paused = false
	if get_tree().has_meta(&"training_mode"):
		get_tree().remove_meta(&"training_mode")
	if preload("res://game/ui/shift_loading.gd").go(get_tree(), "res://game/main.tscn", "online") != OK:
		_end("Could not load the multiplayer room.")

func _reset() -> void:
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
	if is_host():
		session.world_key = "duel" if deathmatch else ("coop" if cooperative else key)
		session.seed = seed_value
		if endless_coop:
			session.world_key = "endless_coop"
			session.seed = randi() & 0x7fffffff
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
		_waiting.append(peer)
		if online:
			_transport.call("set_locked", true)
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
	_tag(h.body, s.name)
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
	if online and not _closing:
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

static func _v(v: Vector3) -> String:
	return "%.4f,%.4f,%.4f" % [v.x, v.y, v.z]

# --- messages ----------------------------------------------------------------------------------

func _on_message(peer: int, type: int, data: PackedByteArray) -> void:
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
		Wire.Msg.DUEL, Wire.Msg.COOP:
			if (deathmatch and type == Wire.Msg.DUEL and data.size() == 21) or (cooperative and type == Wire.Msg.COOP):
				if match_game != null:
					match_game.receive(data.slice(1))
				else:
					_pending_match = data.slice(1)
		Wire.Msg.WELCOME: _client_welcome(data)
		Wire.Msg.SPAWN: _client_spawn(data)
		Wire.Msg.DESPAWN: _client_despawn(data)
		Wire.Msg.SNAP: _client_snap(data)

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
	if selected >= MAP_NAMES.size() or (w["key"] in ["coop", "endless_coop"] and selected != 0) or (w["key"] == "endless_coop" and has_seed != 1):
		return
	w["pos"] = r.vec3()
	w["yaw"] = r.f32()
	var raw := r.blob()
	var n := r.u8()
	var roster: Array = []
	for _i in n:
		roster.append({"id": r.u16(), "pos": r.vec3(), "yaw": r.f32(), "name": Wire.display_name(r.text())})
	if r.bad or n > 3 or (online and (n != 1 or w["key"] not in ["duel", "coop", "endless_coop", "test_room"])):
		push_warning("net: malformed WELCOME")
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
			endless_coop = w["key"] == "endless_coop"
			cooperative = endless_coop or w["key"] == "coop"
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
		_add_remote(int(e["id"]), e["pos"], float(e["yaw"]), e["name"])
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
	if cooperative:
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

func _tag(body: Node3D, nickname: String) -> void:
	var label := Label3D.new()
	label.name = "NameTag"
	label.text = nickname
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.pixel_size = 0.009
	label.outline_size = 9
	label.modulate = Color("ffbe80") if deathmatch else Color("85e4e6")
	label.position.y = 2.12
	label.visibility_range_end = 36.0
	label.visibility_range_end_margin = 5.0
	body.add_child(label)
	body.set_meta(&"duel_tag", deathmatch)

func _add_remote(id: int, pos: Vector3, yaw: float, nickname: String) -> void:
	if id == net_id or (slots.has(id) and (slots[id] as NetSlot).remote != null):
		return
	var s: NetSlot = slots.get(id, NetSlot.new())
	s.net_id = id
	s.peer = id
	s.name = nickname
	s.welcomed = true
	if world != null:
		s.remote = RemotePlayer.create(id)
		_tag(s.remote.body, nickname)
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
	if session.state == NetSession.State.ENDED:
		_end(last_error if last_error != "" else "closed")
		return
	if is_host():
		tick += 1
		if deathmatch and slots.size() == 2 and clock.should_ping(now):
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
	if is_instance_valid(match_game):
		match_game.queue_free()
		match_game = null
	_pending_match.clear()
	_hard_exit = _hard_exit or (_transport != null and _transport.needs_hard_exit)
	online = false
	deathmatch = false
	cooperative = false
	endless_coop = false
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
