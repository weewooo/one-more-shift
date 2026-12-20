extends Node
## Exercise the same lobby, scene change, player setup and signaling as two players.
var capture := false
var captured := 0
var host := false
var driving := false
var verified := false
var finishing := false
var took_damage := false
var down := false
var seeded := false
var scenario := ""
const Coop := preload("res://game/net/coop.gd")

func _ready() -> void:
	await get_tree().process_frame
	# Keep this test runner on the root across the real lobby-to-game transition.
	get_tree().current_scene = null
	var args := OS.get_cmdline_user_args()
	scenario = args[3]
	host = args[0] == "host"
	capture = args.has("--capture") and DisplayServer.get_name() != "headless"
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
	var err := Net.host_online(false, true) if host else Net.join_online(FileAccess.get_file_as_string(args[1]) if capture else args[1])
	if err != OK:
		_finish(false, error_string(err))
		return
	await get_tree().create_timer(55).timeout
	_finish(false, "Timed out waiting for gameplay")

class Bot extends InputSource:
	var game: Coop
	func sample(tick: int) -> InputCmd:
		var c := InputCmd.new()
		c.seq = tick
		if not is_instance_valid(game) or game.winner >= 0 or game.wave == 0:
			return c
		var p := game.players[game.mine]
		for k in Coop.POSTS.size():
			var j := k if game.mine == 0 else Coop.POSTS.size() - 1 - k
			if game.enemies[j] <= 0:
				continue
			var dir: Vector3 = Coop.POSTS[j] + Vector3.UP * 1.4 - p.global_position - Vector3.UP * p.locomotion.eye_height
			dir = dir.normalized()
			c.yaw = atan2(-dir.x, -dir.z)
			c.pitch = asin(dir.y)
			if tick % 10 == 0 and game.net.tick >= game.ready_at + 150:
				c.buttons = InputCmd.B.FIRE
				c.edges = c.buttons
			break
		return c

func _physics_process(_dt: float) -> void:
	if finishing or verified or not Net.in_session() or not is_instance_valid(Net.coop_game):
		return
	var game := Net.coop_game as Coop
	if capture and game.wave > captured and game.ready_at > 0 and Net.tick >= game.ready_at + 112:
		captured = game.wave
		_save_frame("coop-wave-%d" % captured)
	if not driving:
		driving = true
		var bot := Bot.new() if scenario == "victory" else InputSource.new()
		if bot is Bot:
			bot.game = game
		bot.drives_look = true
		if host:
			Net.local.input = bot
		else:
			Net.player_net.source.set_inner(bot)
	took_damage = took_damage or game.hp.min() < Coop.HP
	# Start the survival tests with wounded teammates. Only the real AI
	# can knock them down. No fixture changes combat on the client.
	if host and scenario != "victory" and not seeded and game.wave == 1:
		game.hp[0] = 1
		if scenario == "defeat":
			game.hp[1] = 1
		seeded = true
	down = down or game.hp[0] == 0
	var revived: bool = scenario == "revive" and down and game.hp[0] == Coop.HP
	if game.winner != -1 or revived:
		print("GAME result=", game.winner, " wave=", game.wave, " kills=", game.score, " hp=", game.hp, " damage=", took_damage)
		verified = game.winner == 0 and game.wave == Coop.WAVES and game.enemies.max() == 0 and game.score[0] + game.score[1] == Coop.KILLS and game.score.min() > 0 and took_damage
		if scenario == "defeat":
			verified = game.winner == 1 and game.hp.max() == 0 and game.score.max() == 0
		elif scenario == "revive":
			verified = revived and game.winner == -1 and game.wave == 1
		if not host or not verified:
			_finish(verified, "end of co-op")

func _finish(ok: bool, reason: String) -> void:
	if finishing:
		return
	finishing = true
	if Net.active:
		Net.shutdown()
	print("GAME ", "PASS" if ok and not Net.active else "FAIL", " ", reason)
	AudioDirector.quit_game(int(not ok))

func _save_frame(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://docs/reports/online")
	DirAccess.make_dir_recursive_absolute(folder)
	var image := get_viewport().get_texture().get_image()
	if image.save_png(folder.path_join(tag + ".png")) != OK:
		push_error("Online screenshot failed: " + tag)
