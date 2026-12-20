extends Node
## A real two-peer room transition. Only host positions are scripted.
## Command sampling, hit detection, score and the exit gate stay in the game.
var host := false
var driving := false
var verified := false
var finishing := false
var first_room := ""
var guards := 0
var targets := [-1, -1]
var exit_placed := false

func _ready() -> void:
	await get_tree().process_frame
	get_tree().current_scene = null
	var args := OS.get_cmdline_user_args()
	host = args[0] == "host"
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
	var err := Net.host_online(false, true, true) if host else Net.join_online(args[1])
	if err != OK:
		_finish(false, error_string(err))
		return
	await get_tree().create_timer(65).timeout
	if is_instance_valid(Net.coop_game):
		var g := Net.coop_game
		print("GAME timeout room=", g.wave, " guards=", g.enemies, " kills=", g.score, " targets=", targets)
	_finish(false, "Timed out waiting for room 2")

class Bot extends InputSource:
	var game: Node

	static func target(g: Node, player_index: int) -> int:
		for k in g.posts.size():
			var j: int = k if player_index == 0 else g.posts.size() - 1 - k
			if g.enemies[j] > 0:
				return j
		return -1

	func sample(tick: int) -> InputCmd:
		var c := InputCmd.new()
		c.seq = tick
		if not is_instance_valid(game) or game.winner >= 0 or game.wave != 1:
			return c
		var j := target(game, game.mine)
		if j < 0:
			return c
		var p: Node3D = game.players[game.mine]
		var eye: Vector3 = p.global_position + Vector3.UP * p.locomotion.eye_height
		var dir: Vector3 = (game.posts[j] + Vector3.UP * 1.35 - eye).normalized()
		c.yaw = atan2(-dir.x, -dir.z)
		c.pitch = asin(clampf(dir.y, -1.0, 1.0))
		if tick % 10 == 0 and game.net.tick >= game.ready_at + 36:
			c.buttons = InputCmd.B.FIRE
			c.edges = c.buttons
		return c

func _place(player: Node3D, at: Vector3) -> void:
	player.reset_traversal()
	player.velocity = Vector3.ZERO
	player.global_position = at + Vector3.UP * 0.1
	player.reset_physics_interpolation()

func _position_host_pair(game: Node) -> void:
	if game.enemies.max() == 0:
		if not exit_placed:
			exit_placed = true
			for i in 2:
				_place(game.players[i], game.route.exit + Vector3.RIGHT * (i - 0.5))
			print("GAME exit kills=", game.score)
		return
	for i in 2:
		var j := Bot.target(game, i)
		if j < 0 or j == targets[i]:
			continue
		targets[i] = j
		var post: Vector3 = game.posts[j]
		var player: Node3D = game.players[i]
		var space := player.get_world_3d().direct_space_state
		# Approach from opposite sides, avoiding walls and unsupported edges.
		for k in 8:
			var offset := Vector3.BACK.rotated(Vector3.UP, PI * (i + k / 4.0)) * 1.7
			var point := post + offset
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.DOWN, 1)
			var floor_hit := space.intersect_ray(ray)
			if floor_hit.is_empty() or floor_hit.normal.y < 0.8:
				continue
			ray.from = floor_hit.position + Vector3.UP * 1.6
			ray.to = post + Vector3.UP * 1.35
			ray.hit_from_inside = true
			if space.intersect_ray(ray).is_empty():
				_place(player, floor_hit.position)
				break

func _physics_process(_dt: float) -> void:
	if finishing or verified or not Net.in_session() or not is_instance_valid(Net.coop_game):
		return
	var game := Net.coop_game
	if not driving:
		driving = true
		var bot := Bot.new()
		bot.game = game
		bot.drives_look = true
		if host:
			Net.local.input = bot
		else:
			Net.player_net.source.set_inner(bot)
	if game.winner >= 0:
		_finish(false, "game ended before next room")
		return
	if game.wave == 0 or game.route.is_empty():
		return
	if game.wave == 1:
		if first_room.is_empty():
			first_room = str(game.route.id)
			for hp: int in game.enemies:
				if hp > 0:
					guards += 1
			print("GAME first=", first_room, " guards=", guards)
		if host and is_instance_valid(game.players[1]):
			_position_host_pair(game)
		return
	var kills: int = game.score[0] + game.score[1]
	var room := str(game.route.id)
	print("GAME result=", game.wave, " first=", first_room, " second=", room, " guards=", guards, " kills=", game.score)
	verified = game.wave == 2 and not room.is_empty() and not first_room.is_empty() and guards > 0 and kills == guards and (not host or exit_placed)
	if verified and not host:
		# Allow the host to finish building its room before disconnecting.
		await get_tree().create_timer(1.0).timeout
	if not host or not verified:
		_finish(verified, "second room")

func _finish(ok: bool, reason: String) -> void:
	if finishing:
		return
	finishing = true
	if Net.active:
		Net.shutdown()
	ok = ok and not Net.active
	print("GAME ", "PASS" if ok else "FAIL", " ", reason)
	AudioDirector.quit_game(int(not ok))
