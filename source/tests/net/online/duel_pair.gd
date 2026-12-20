extends Node
## Exercise the same lobby, scene change, player setup and signaling as two players.
const Duel := preload("res://game/net/duel.gd")

class DuelInput extends InputSource:
	var host: bool
	var client_wins: bool
	var last_shot := -100
	var strafe := 0.68
	func sample(tick: int) -> InputCmd:
		var c := InputCmd.new()
		c.seq = tick
		c.yaw = 0.0 if host else PI
		if not is_instance_valid(Net.duel_game):
			return c
		var elapsed: int = Net.tick - Net.duel_game.ready_at
		# Keep presenting a moving target until the rewind check passes.
		# A fixed stop tick races snapshot delivery and host command buffering.
		if client_wins and host and strafe != 0.0 and elapsed >= 0 and Net.duel_game.hp[0] == 100:
			if Net.local.global_position.x * signf(strafe) >= 2.8:
				strafe = -strafe
			c.move.x = strafe
		if not host and client_wins:
			for slot in Net.slots.values():
				if slot.remote != null:
					var v: Vector3 = slot.remote.global_position - Net.local.global_position
					c.yaw = atan2(-v.x, -v.z)
		if host != client_wins and elapsed >= 38 and tick - last_shot >= 84:
			c.edges = InputCmd.B.FIRE
			c.buttons = InputCmd.B.FIRE
			last_shot = tick
		return c

var capture := false
var captured := 0
var host := false
var client_wins := false
var strafe_hit := false
var driving := false
var verified := false
var finishing := false
func _ready() -> void:
	await get_tree().process_frame
	# Keep this test runner on the root across the real lobby-to-game transition.
	get_tree().current_scene = null
	var args := OS.get_cmdline_user_args()
	host = args[0] == "host"
	capture = args.has("--capture") and DisplayServer.get_name() != "headless"
	client_wins = args.has("--client-wins")
	if host:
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
	var err := Net.host_online(true) if host else Net.join_online(FileAccess.get_file_as_string(args[1]))
	if err != OK:
		_finish(false, error_string(err))
		return
	await get_tree().create_timer(50).timeout
	if is_instance_valid(Net.duel_game):
		print("DUEL timeout tick=", Net.tick, " score=", Net.duel_game.score, " hp=", Net.duel_game.hp, " ammo=", Net.duel_game.ammo)
	_finish(false, "Timed out waiting for gameplay")

func _physics_process(_dt: float) -> void:
	if finishing or verified or not is_instance_valid(Net.duel_game):
		return
	var d := Net.duel_game
	if capture and d.winner < 0 and d.score[0] + d.score[1] >= captured and d.hp.min() < 100 and Net.tick >= d.ready_at + 47:
		captured = d.score[0] + d.score[1] + 1
		_save_frame("duel-round-%d" % captured)
	if not driving:
		if host:
			for slot in Net.slots.values():
				if slot.sim != null and slot.sim.src.ack_seq < 8:
					return
		elif Net.player_net == null or d.ready_at == 0:
			return
		driving = true
		var stream := DuelInput.new()
		stream.drives_look = true
		stream.host = host
		stream.client_wins = client_wins
		if host:
			var a: CapsuleShape3D = d.players[0].get_node("CollisionShape3D").shape
			var b: CapsuleShape3D = d.players[1].get_node("CollisionShape3D").shape
			var original := a.height
			a.height = 1.1
			var shared := is_equal_approx(b.height, a.height)
			a.height = original
			if shared:
				_finish(false, "Crouch state shared across players")
				return
			if client_wins:
				d.state_ready.connect(_check_strafe_hit)
			Net.local.input = stream
		else:
			Net.player_net.source.set_inner(stream)
	if d.winner != -1:
		var expected := 1 if client_wins else 0
		verified = d.winner == expected and d.score[expected] == 5 and d.score[1-expected] == 0 and d.hp[1-expected] == 0
		if host and client_wins and not strafe_hit:
			verified = false
		print("DUEL role=%s score=%s winner=%s" % [OS.get_cmdline_user_args()[0], d.score, d.winner])
		if not host:
			_finish(verified, "match complete")

# Check the authoritative hit at the instant damage is applied. The same ray
# must miss the current body, otherwise this shot does not prove rewind.
func _check_strafe_hit(payload: PackedByteArray) -> void:
	if payload[0] == Duel.Event.POINT:
		print("DUEL point score=", Net.duel_game.score, " tick=", Net.tick)
	if strafe_hit or payload[0] != Duel.Event.HIT or payload[1] != 1:
		return
	var shooter: CharacterBody3D = Net.duel_game.players[1]
	var vx := Net.local.velocity.x
	var live_hit := Duel._intersects(shooter, Net.local, shooter.cmd, Duel._bounds(Net.local))
	strafe_hit = absf(vx) > 3.0 and not live_hit
	if strafe_hit:
		(Net.local.input as DuelInput).strafe = 0.0
	print("DUEL strafe hit vx=", vx, " rtt=", Net.clock.rtt, " live_hit=", live_hit, " verified=", strafe_hit)

func _finish(ok: bool, reason: String) -> void:
	if finishing:
		return
	finishing = true
	if Net.active:
		Net.shutdown()
	print("DUEL ", "PASS" if ok and not Net.active else "FAIL", " ", reason)
	AudioDirector.quit_game(int(not ok))

func _save_frame(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://docs/reports/online")
	DirAccess.make_dir_recursive_absolute(folder)
	var image := get_viewport().get_texture().get_image()
	if image.save_png(folder.path_join(tag + ".png")) != OK:
		push_error("Online screenshot failed: " + tag)
