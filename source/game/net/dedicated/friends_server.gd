extends Node
## A private duel has two simulated operators and no local player, camera,
## lobby or human host. Reuse normal admission, gameplay rules and snapshots.
const Link := preload("res://game/net/dedicated/friends_transport.gd")
const Rules := preload("res://game/net/duel.gd")
const Maps := preload("res://game/world/online_maps.gd")
const HEARTBEAT := 1.0

var _session := NetSession.new()
var _slots := {}
var _rules: Rules
var _replica := Replicator.new()
var _map := 0
var _tick := 0
var _once := false
var _closing := false
var _pulse := 0.0
var _confirmed := [false, false]
var _votes := [false, false]
var _clocks: Array[NetClock] = [NetClock.new(), NetClock.new()]
var _sent := [-1.0,-1.0]
var _history: Array[Dictionary] = [{},{}]

func _ready() -> void:
	set_physics_process(false)
	var token := OS.get_environment("OMS_FRIENDS_TOKEN")
	OS.unset_environment("OMS_FRIENDS_TOKEN")
	var address := "127.0.0.1"
	var port := EnetTransport.DEFAULT_PORT
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--friends-ip="):
			address = arg.trim_prefix("--friends-ip=")
		elif arg.begins_with("--friends-port="):
			port = arg.trim_prefix("--friends-port=").to_int()
		elif arg.begins_with("--friends-map="):
			_map = arg.trim_prefix("--friends-map=").to_int()
		elif arg == "--friends-once":
			_once = true
	if DisplayServer.get_name() != "headless" or AudioServer.get_driver_name() != "Dummy" or Net.active or _map < 0 or _map >= Net.MAP_NAMES.size() or not Link.valid_token(token):
		push_error("Friends host requires headless Dummy mode, a valid map and a fresh invite.")
		get_tree().quit(2)
		return
	var room := preload("res://game/world/test_room.tscn").instantiate() as Node3D
	room.name = "TestRoom"
	add_child(room)
	room.set_physics_process(false)
	Maps.build(room, _map)
	for child in room.get_children():
		if child is TargetDummy or child is ExplosiveBarrel or child is LashableProp or child.name in [&"SpikeWall", &"TrainingRange"]:
			room.remove_child(child)
			child.queue_free()
	_session.peer_hello.connect(_hello)
	_session.peer_left.connect(_left)
	_session.message.connect(_message)
	# NetSession counts its host toward the roster. Seat zero is reserved
	# there for accounting only. No local NetSlot or Player is created.
	var config := {"address":address, "port":port, "invite":token, "max_players":3}
	var err := _session.host(Link.new(), config, _now())
	config.clear()
	token = ""
	if err != OK:
		push_error("Friends server could not bind the requested private address.")
		get_tree().quit(2)
		return
	_session.world_key = "duel"
	print("FRIENDS READY %s:%d map=%d" % [address,port,_map])
	set_physics_process(true)

func _now() -> float:
	return Time.get_ticks_msec() * 0.001

func _hello(peer: int, _info: Dictionary) -> void:
	if _closing or not _slots.is_empty():
		_session.refuse(peer, Wire.Refuse.FULL)
		return
	var peers := _session.admitted_peers()
	if peers.size() != 2:
		return
	_rules = Rules.new()
	_rules.net = self
	for index in 2:
		var s := NetSlot.new()
		s.net_id = index + 1
		s.peer = peers[index]
		s.name = _session.peers[s.peer].name
		var xf := Transform3D(Basis(Vector3.UP, PI if index else 0.0), Vector3(0,0.1,-15 if index else 15))
		s.sim = HostPlayer.spawn(self, s.net_id, s.peer, xf, null)
		s.player = s.sim.player
		s.player.command_simulated.connect(_command)
		s.welcomed = true
		_session.peers[s.peer].welcomed = true
		_slots[s.net_id] = s
		_rules.players[index] = s.player
	_rules._spawn()
	for id in [1,2]:
		_welcome(_slots[id], _slots[3-id])

func _welcome(s: NetSlot, other: NetSlot) -> void:
	var raw := SimCodec.pack_sim(s.player.export_sim_state())
	s.player.import_sim_state(SimCodec.unpack_sim(raw))
	var w := Wire.Writer.new()
	w.u8(Wire.Msg.WELCOME).u16(s.net_id).u32(_tick).u8(0).u32(0).text("duel",40).u8(_map)
	w.vec3(s.player.global_position).f32(s.player.camera_rig.yaw).blob(raw)
	w.u8(1).u16(other.net_id).vec3(other.player.global_position).f32(other.player.camera_rig.yaw).text(other.name,24)
	NetSession.write_card(w, _session.peers[other.peer].card)
	_session.send_reliable(s.peer, w.data())

func _physics_process(dt: float) -> void:
	var now := _now()
	_session.poll(now)
	if _closing:
		_end_pair()
		return
	_tick += 1
	if now >= _pulse:
		_pulse = now + HEARTBEAT
		for peer in _session.admitted_peers():
			_session.send_unreliable(peer, Wire.Writer.new().u8(Wire.Msg.PING).f64(now).data())
			for s: NetSlot in _slots.values():
				if s.peer == peer:
					_sent[s.net_id-1] = now
	if _slots.is_empty():
		return
	for s: NetSlot in _slots.values():
		var poses := _history[s.net_id-1]
		poses[_tick] = Rules._bounds(s.player)
		poses.erase(_tick - Rules.MAX_REWIND - 1)
	for s: NetSlot in _slots.values():
		s.sim.src.begin_tick()
		s.sim.step(dt)
	_replica.tick(_tick, _slots, _session)

func _message(peer: int, kind: int, data: PackedByteArray) -> void:
	if _closing:
		return
	if kind == Wire.Msg.PING and data.size() == 9:
		_session.send_unreliable(peer, Wire.Writer.new().u8(Wire.Msg.PONG).f64(data.decode_double(1)).u32(_tick).data())
		return
	for s: NetSlot in _slots.values():
		if s.peer != peer:
			continue
		var index := s.net_id-1
		match kind:
			Wire.Msg.CMDS:
				var decoded := Wire.decode_cmds(data)
				if decoded.is_empty():
					_session.strike(_session.peers[peer], _now(), "malformed commands")
					return
				for cmd: InputCmd in decoded.cmds:
					if s.sim.src.push(Wire.normalize_cmd(cmd)) == NetInputSource.Push.FAR:
						_session.strike(_session.peers[peer], _now(), "input outside window")
						return
			Wire.Msg.PONG:
				if data.size() == 13 and _sent[index] >= 0.0 and data.decode_double(1) == _sent[index]:
					_clocks[index].on_pong(_sent[index], _now())
					_sent[index] = -1.0
			Wire.Msg.REMATCH:
				if data.size() == 5 and _rules.winner >= 0 and not _votes[index] and data.decode_u32(1) == _rules.ready_at:
					_votes[index] = true
					_session.send_reliable(_slots[3-s.net_id].peer, data)
					if _votes[0] and _votes[1]:
						_rules.score.fill(0)
						_rules.winner = -1
						_start()
		return

func _start() -> void:
	_votes.fill(false)
	_rules._round(_tick)
	_event(Rules.Event.START, 0)
	print("FRIENDS START")

func _command(player: Node, cmd: InputCmd) -> void:
	var index := _rules.players.find(player)
	if index < 0 or _rules.winner >= 0:
		return
	if _rules.ready_at == 0:
		_confirmed[index] = true
		if _confirmed[0] and _confirmed[1]:
			_start()
		return
	var edge := _rules.boundary_event(index, player.global_position, _tick)
	if edge >= 0:
		_event(edge, index)
		if edge == Rules.Event.FORFEIT:
			return
	if _rules.reload_at[index] > 0 and _tick >= _rules.reload_at[index]:
		_rules.ammo[index] = Rules.GUN.mag_size
		_rules.reload_at[index] = 0
		_event(Rules.Event.LOADED, index)
	var event := _rules._trigger(index, cmd, _tick)
	if event == Rules.Event.FIRE:
		var other := _rules.players[1-index] as CharacterBody3D
		var rewind := Rules._rewind_ticks(RemotePlayer.INTERP_DELAY, _clocks[index].rtt)
		var target: AABB = _history[1-index].get(_tick-rewind, Rules._bounds(other))
		if Rules._intersects(player as CharacterBody3D, other, cmd, target):
			event = _rules._hit(index, _tick)
	if event >= 0:
		_event(event, index)

func _event(event: int, actor: int) -> void:
	if event in [Rules.Event.POINT, Rules.Event.FORFEIT]:
		print("FRIENDS SCORE %d:%d" % [_rules.score[0],_rules.score[1]])
	if event == Rules.Event.START or (event in [Rules.Event.POINT, Rules.Event.FORFEIT] and _rules.winner < 0):
		_history[0].clear()
		_history[1].clear()
		_rules._spawn()
	# Existing duel clients always use index 1 for their own HUD and ammo.
	for recipient in 2:
		var w := Wire.Writer.new()
		w.u8(Wire.Msg.DUEL).u8(event).u8(1 if actor == recipient else 0).u32(_rules.boundary_at[actor] if event == Rules.Event.OUTSIDE else _rules.ready_at)
		for index in [1-recipient, recipient]:
			w.u8(_rules.score[index]).u8(_rules.hp[index]).u8(_rules.ammo[index]).u32(_rules.reload_at[index])
		_session.send_reliable(_slots[recipient+1].peer, w.data())

func _left(_peer: int, _reason: String) -> void:
	if not _slots.is_empty():
		_closing = true

func _end_pair() -> void:
	for s: NetSlot in _slots.values():
		if _session.peers.has(s.peer):
			_session.send_reliable(s.peer, Wire.Writer.new().u8(Wire.Msg.BYE).text("Rival left",40).data())
			_session.peers.erase(s.peer)
			_session.transport.disconnect_peer(s.peer)
		s.sim.free_player()
	_slots.clear()
	_rules.free()
	_rules = null
	_confirmed.fill(false)
	_sent.fill(-1.0)
	_clocks = [NetClock.new(), NetClock.new()]
	_closing = false
	_session.set_state(NetSession.State.LOBBY)
	print("FRIENDS END")
	if _once:
		get_tree().quit()

func _exit_tree() -> void:
	if _rules:
		_rules.free()
	_session.close()
