extends Node
## Two-peer transition with scripted host positions and depleted supplies.
## Command sampling, hit detection, score and the exit gate stay in the game.
const Route := preload("res://game/world/coop_route.gd")
var host := false
var driving := false
var verified := false
var finishing := false
var first_room := ""
var guards := 0
var traveled := 0.0
var targets := [-1, -1]
var exit_placed := false
var split_at := -1
var gear_placed := false
var gear_checked := false
var supplies_placed := false
var panel_placed := false
var panel_checked := false
var opening_ammo := 0
var second_started := false
var rotation_placed := false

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
	var err := Net.host_online(false, true, true) if host else Net.join_online(FileAccess.get_file_as_string(args[1]))
	if err != OK:
		_finish(false, error_string(err))
		return
	await get_tree().create_timer(65).timeout
	if is_instance_valid(Net.coop_game):
		var g := Net.coop_game
		print("GAME timeout room=", g.wave, " guards=", g.enemies, " kills=", g.score, " targets=", targets,
			" weapons=", g.weapon_ids, " mask=", g.loot_mask, " glass=", g.broken_mask)
	_finish(false, "Timed out waiting for second-room gear")

class Bot extends InputSource:
	var game: Node
	var armed_tick := -1

	static func target(g: Node, player_index: int) -> int:
		for k in g.posts.size():
			var j: int = k if player_index == 0 else g.posts.size() - 1 - k
			if g.enemies[j] > 0:
				return j
		return -1

	func sample(tick: int) -> InputCmd:
		var c := InputCmd.new()
		c.seq = tick
		if not is_instance_valid(game) or game.winner >= 0 or game.wave not in [1, 2] or game.route.is_empty():
			return c
		if game.wave == 1 and game.broken_mask == 0:
			if game.mine == 0 and tick % 10 == 0 and game.net.tick >= game.ready_at + 36:
				_aim(c, game.route.panels[0])
				c.buttons = InputCmd.B.FIRE
				c.edges = c.buttons
			return c
		# The host earns the unlock. Each peer requests its own weapon through
		# normal command sampling, then requests one supply after the clear.
		var kills: int = game.score[0] + game.score[1] - (2 if game.wave == 2 else 0)
		if kills == 0 and game.mine == 1:
			return c
		if game.wave == 2 and kills > 0 and game.loot_mask == 3:
			return c
		if kills > 0 and (game.loot_mask != 3 or game.enemies.max() == 0):
			var index: int = game.mine + (2 if game.enemies.max() == 0 else 0)
			if game.available(index) and tick % 8 == 0:
				c.buttons = InputCmd.B.PICKUP
				c.edges = c.buttons
			return c
		if kills > 0:
			if armed_tick < 0:
				armed_tick = tick
			if tick - armed_tick < 12:
				return c
		var j := target(game, game.mine)
		if j < 0:
			return c
		_aim(c, game.posts[j] + Vector3.UP * 1.35)
		if tick % 10 == 0 and game.net.tick >= game.ready_at + 36:
			c.buttons = InputCmd.B.FIRE
			c.edges = c.buttons
		return c

	func _aim(c: InputCmd, at: Vector3) -> void:
		var p: Node3D = game.players[game.mine]
		var eye: Vector3 = p.global_position + Vector3.UP * p.locomotion.eye_height
		var dir := (at - eye).normalized()
		c.yaw = atan2(-dir.x, -dir.z)
		c.pitch = asin(clampf(dir.y, -1.0, 1.0))

func _place(player: Node3D, at: Vector3) -> void:
	player.reset_traversal()
	player.velocity = Vector3.ZERO
	player.global_position = at + Vector3.UP * 0.1
	player.reset_physics_interpolation()

func _position_host_pair(game: Node) -> void:
	if not panel_checked:
		if not panel_placed:
			var point: Vector3 = game.route.panels[0] + Vector3.BACK * 1.5
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.DOWN * 3.0, 1)
			var hit: Dictionary = game.players[0].get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and hit.normal.y >= 0.8:
				_place(game.players[0], hit.position)
				panel_placed = true
		return
	if game.score[0] + game.score[1] > 0 and not gear_checked:
		if not gear_placed:
			gear_placed = true
			for i in 2:
				_place(game.players[i], game.route.loot[i])
		if game.loot_mask != 3:
			return
		for i in 2:
			var magazine: int = game.gun(i).mag_size
			if game.weapon_ids[i] != i + 1 or game.ammo[i] != magazine or game.reserve[i] != magazine:
				_finish(false, "weapon pickup did not grant one loaded and one spare magazine")
				return
			if game.available(i) or game._take_loot(i, i, game.net.tick):
				_finish(false, "weapon already claimed was granted twice")
				return
		gear_checked = true
		targets.fill(-1)
	if game.enemies.max() == 0:
		if not supplies_placed:
			if not gear_checked or (game.ammo[0] == game.gun(0).mag_size and game.ammo[1] == game.gun(1).mag_size):
				_finish(false, "second guard fell without firing a pickup")
				return
			supplies_placed = true
			game.hp[0] = 45
			game.reserve[1] = 3
			for i in 2:
				_place(game.players[i], game.route.loot[i + 2])
		if game.loot_mask != 15:
			return
		if split_at < 0:
			if game.hp[0] != 75 or game.reserve[1] != 3 + game.gun(1).mag_size:
				_finish(false, "health or ammunition pickup payout")
				return
			# One player per exit cannot choose a route for the team.
			split_at = game.net.tick
			_place(game.players[0], game.route.exit)
			_place(game.players[1], game.route.alt_exit)
		if game.net.tick - split_at < 12:
			return
		if not exit_placed:
			exit_placed = true
			for i in 2:
				game.hp[i] = [59, 73][i]
				game.ammo[i] = [1, 2][i]
				game.reserve[i] = [3, 9][i]
				game.reload_at[i] = 0
				_place(game.players[i], game.route.alt_exit + Vector3.RIGHT * (i - 0.5))
			print("GAME exit kills=", game.score)
		return
	_position_shooters(game)

func _position_shooters(game: Node) -> void:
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
			if game.route.loot.size() != 4 or game.available(0) or game.available(1):
				_finish(false, "weapon cache unlocked before first kill")
				return
			first_room = str(game.route.id)
			if game.route.panels.size() != 1 or not is_instance_valid(game._panel) or game._panel.broken or game._panel.collision_layer != 1 or game.broken_mask != 0 or not game._panel._pane.visible:
				_finish(false, "first panel missing, broken or non-colliding")
				return
			if game.offer(0).id != &"ar" or game.offer(1).id != &"dmr":
				_finish(false, "unexpected opening weapon offers")
				return
			opening_ammo = game.ammo[0]
			for hp: int in game.enemies:
				if hp > 0:
					guards += 1
			print("GAME first=", first_room, " guards=", guards)
		if game.broken_mask == 1 and not panel_checked:
			if not game._panel.broken or game._panel._pane.visible or game._panel.collision_layer != 0 or game.ammo[0] != opening_ammo - 1 or game.score != [0, 0]:
				_finish(false, "pane, magazine or score diverged on break")
				return
			panel_checked = true
			print("GAME panel broken=", game.broken_mask, " magazine=", game.ammo[0])
		if panel_checked and (game.broken_mask != 1 or not game._panel.broken or game._panel.collision_layer != 0):
			_finish(false, "pane restored before transition")
			return
		for j in guards:
			var p: Vector3 = game.posts[j]
			traveled = maxf(traveled, p.distance_to(game.route.posts[j]))
			if traveled > 6.02:
				_finish(false, "Guard escaped its patrol area")
				return
		if host and is_instance_valid(game.players[1]):
			_position_host_pair(game)
		return
	if not second_started:
		second_started = true
		targets.fill(-1)
		if not _check_transition(game):
			_finish(false, "transition, carried inventory or restored pane")
			return
	if game.score[0] + game.score[1] == guards:
		if host:
			_position_shooters(game)
		return
	if host and not rotation_placed:
		rotation_placed = true
		for i in 2:
			_place(game.players[i], game.route.loot[i])
	if game.loot_mask != 3:
		return
	print("GAME rotation weapons=", game.weapon_ids, " ammo=", game.ammo, " reserve=", game.reserve, " mask=", game.loot_mask)
	verified = game.weapon_ids == [3, 4] and game.gun(0).id == &"smg" and game.gun(1).id == &"lmg"
	verified = verified and game.ammo == [game.gun(0).mag_size, 60] and game.reserve == [game.gun(0).mag_size, 48]
	if verified and not host:
		# Keep the peer connected until the host observes its own final command.
		await get_tree().create_timer(1.0).timeout
	if not host or not verified:
		_finish(verified, "second room weapon rotation")

func _check_transition(game: Node) -> bool:
	var kills: int = game.score[0] + game.score[1]
	var room := str(game.route.id)
	print("GAME guard displacement=", traveled)
	print("GAME result=", game.wave, " first=", first_room, " second=", room, " guards=", guards, " kills=", game.score,
		" branch=", game.branch, " team=", game.team_points, " hp=", game.hp, " ammo=", game.ammo, " reserve=", game.reserve,
		" weapons=", game.weapon_ids, " mask=", game.loot_mask)
	var ok: bool = traveled > 0.15 and room != first_room and game.wave == 2 and not room.is_empty() and not first_room.is_empty() and guards == 2 and kills == guards and (not host or exit_placed)
	ok = ok and game.branch == 1 and room == String(Route.room_id(game.net.session.seed, 2, 1))
	ok = ok and game.team_points == guards * 100 + 250 and game.hp == [59, 73] and game.ammo == [1, 2] and game.reserve == [9, 15]
	ok = ok and game.weapon_ids == [1, 2] and game.loot_mask == 0 and game.gun(0).id == &"ar" and game.gun(1).id == &"dmr"
	ok = ok and game.offer(0).id == &"smg" and game.offer(1).id == &"lmg"
	return ok and panel_checked and game.broken_mask == 0 and is_instance_valid(game._panel) and not game._panel.broken and game._panel._pane.visible and game._panel.collision_layer == 1

func _finish(ok: bool, reason: String) -> void:
	if finishing:
		return
	finishing = true
	if Net.active:
		Net.shutdown()
	ok = ok and not Net.active
	print("GAME ", "PASS" if ok else "FAIL", " ", reason)
	AudioDirector.quit_game(int(not ok))
