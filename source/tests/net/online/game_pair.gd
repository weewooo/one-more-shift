extends Node
## Exercise the same lobby, scene change, player setup and signaling as two players.
const NAMES := ["Copper", "River"]
var expected_map := 0
var host := false
var driving := false
var verified := false
var finishing := false
var local_start := Vector3.ZERO
var remote_start := Vector3.ZERO

func _ready() -> void:
	await get_tree().process_frame
	# Keep this test runner on the root across the real lobby-to-game transition.
	get_tree().current_scene = null
	var args := OS.get_cmdline_user_args()
	host = args[0] == "host"
	expected_map = int(args[2])
	Net.set_display_name(NAMES[0 if host else 1])
	if host:
		Net.set_map(expected_map)
		Net.lobby_ready.connect(func(key: String):
			var file := FileAccess.open(args[1], FileAccess.WRITE)
			if file == null:
				_finish(false, "Cannot pass lobby code to the client")
				return
			file.store_string(key)
			file.close())
		Net.peer_left.connect(func(_id: int, _reason: String):
			_finish.call_deferred(verified, "client disconnected"))
	Net.ended.connect(func(reason: String): _finish.call_deferred(false, reason))
	var err := Net.host_online() if host else Net.join_online(FileAccess.get_file_as_string(args[1]))
	if err != OK:
		_finish(false, error_string(err))
		return
	await get_tree().create_timer(30).timeout
	_finish(false, "Timed out waiting for gameplay")

func _physics_process(_dt: float) -> void:
	if finishing or verified or not Net.in_session() or Net.slots.size() != 2 or not is_instance_valid(Net.local):
		return
	for s: NetSlot in Net.slots.values():
		if s.is_local:
			continue
		if host:
			# Wait until the client has entered the room and sent commands.
			if s.sim == null or not is_instance_valid(s.player) or s.sim.src.ack_seq < 8:
				return
		elif Net.player_net == null or not is_instance_valid(s.remote) or s.remote.last.is_empty():
			return
		var remote_pos := s.player.global_position if host else s.remote.global_position
		if not driving:
			if Net.map_id != expected_map:
				_finish(false, "Expected map %d, received %d" % [expected_map, Net.map_id])
				return
			if s.name != NAMES[1 if host else 0]:
				_finish(false, "Wrong remote display name")
				return
			var body := s.sim.body if host else s.remote.body
			var tag := body.get_node_or_null("NameTag") as Label3D
			if tag == null or tag.text != s.name or not tag.visible:
				_finish(false, "Missing or incorrect remote name tag")
				return
			var layout := Net.world.get_node_or_null("TestRoom/OnlineMap")
			var room := ["test_room", "freight_yard", "turbine_bay", "skybridge", "relay_court"][expected_map] as String
			if Net.session.world_key != "test_room" or (expected_map == 0) != (layout == null):
				_finish(false, "Unexpected room or missing map layout")
				return
			if layout != null:
				if layout.chunk_id != room:
					_finish(false, "Wrong layout ID")
					return
				# Check an independent collision landmark for each selected layout.
				var top: Vector3 = [Vector3.ZERO, Vector3(6, 7, 6), Vector3(12, 7, 0), Vector3(0, 7, 0), Vector3(9, 6, 4)][expected_map]
				var ray := PhysicsRayQueryParameters3D.create(top, top - Vector3.UP * 8, 1)
				var hit := Net.local.get_world_3d().direct_space_state.intersect_ray(ray)
				if hit.is_empty() or absf(hit.position.y - [0.0, 5.2, 2.6, 4.0, 3.4][expected_map]) > 0.02:
					_finish(false, "Map landmark collision mismatch")
					return
			print("GAME map=%d remote=%s layout=%s tag=%s" % [Net.map_id, s.name, room, tag.text])
			driving = true
			local_start = Net.local.global_position
			remote_start = remote_pos
			var stream := ScriptedInputSource.new()
			for i in 145:
				var c := InputCmd.new()
				if i < 144:
					c.move = Vector2.UP
				stream.push(c)
			if host:
				Net.local.input = stream
			else:
				Net.player_net.source.set_inner(stream)
		var local_m := local_start.z - Net.local.global_position.z
		var remote_m := remote_start.z - remote_pos.z
		var snapshots: int = Net.replicator.sent if host else Net.player_net.stats.snapshots
		var ack: int = s.sim.src.ack_seq if host else Net.player_net.host_ack
		if local_m >= 2.0 and remote_m >= 2.0 and snapshots >= 30 and ack >= (150 if host else 200):
			print("GAME verified role=%s local_m=%.2f remote_m=%.2f snapshots=%d ack=%d" % [OS.get_cmdline_user_args()[0], local_m, remote_m, snapshots, ack])
			verified = true
			if not host:
				_finish(true, "client leaving")

func _finish(ok: bool, reason: String) -> void:
	if finishing:
		return
	finishing = true
	if Net.active:
		Net.shutdown()
	print("GAME ", "PASS" if ok and not Net.active else "FAIL", " ", reason)
	AudioDirector.quit_game(int(not ok))
