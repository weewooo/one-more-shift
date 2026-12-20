extends Node
## Real two-peer match. Only the guest shoots. After a wave the host places
## that player by the wall shop. After the purchase, force one host down in
## intermission to exercise real guest input, interrupted aid and on-site recovery.
const SMG_PRICE := 300
const Wave := preload("res://game/modes/survival_wave.gd")
const COMMAND_TIMEOUT := 118.0
var host := false
var finishing := false
var verified := false
var bot: Guest
var started := false
var saw_horde := false
var saw_damage := false
var saw_shot := false
var cleared_at := -1
var before := -1
var purchased := false
var switched := false
var staged := false
var started_help := false
var interrupted_help := false
var helped := false
var original_wallet := 0
var original_place := Vector3.ZERO
var wall := Vector3.ZERO
var approach := Vector3.ZERO
var starting_hp: Array = []
var shop: Node

class Guest extends InputSource:
	var game: Node
	var shopping := false
	var at := Vector3.ZERO
	var point := Vector3.ZERO
	var presses := 0
	var held_ticks := 0
	var shots := 0
	var swapping := false
	var help_ticks := 0
	var returned := false

	func _aim(c: InputCmd, delta: Vector3) -> void:
		var direction := delta.normalized()
		c.yaw = atan2(-direction.x, -direction.z)
		c.pitch = asin(clampf(direction.y, -1.0, 1.0))

	func sample(tick: int) -> InputCmd:
		var c := InputCmd.new()
		c.seq = tick
		if not is_instance_valid(game) or game.ready_at <= 0:
			return c
		var player: CharacterBody3D = Net.local
		var eye: Vector3 = player.global_position + Vector3.UP * Net.local.locomotion.eye_height
		if swapping:
			if game.hp[0] == 0:
				help_ticks += 1
				if help_ticks <= 80 or help_ticks > 130:
					c.buttons = InputCmd.B.PICKUP
				return c
			if game.gun(1).id == &"pistol":
				returned = true
			if tick % 16 == 0:
				c.slot = 2 if returned else 1
			return c
		if shopping and game.gun(1).id == &"pistol":
			_aim(c, point - eye)
			if player.global_position.distance_to(at) <= 0.55:
				c.buttons = InputCmd.B.PICKUP
				if held_ticks == 0:
					c.edges = c.buttons
					presses += 1
				held_ticks += 1
			return c
		if game.wave != 1 or game.ammo[1] == 0 or Net.tick < game.ready_at:
			return c
		var space := player.get_world_3d().direct_space_state
		var best := INF
		for unit in game.horde.units:
			if not is_instance_valid(unit) or unit.health <= 0:
				continue
			var target: Vector3 = unit.global_position + Vector3.UP * 1.1
			var distance := eye.distance_squared_to(target)
			if distance >= best or distance > 20.0 * 20.0:
				continue
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, target, 1)).is_empty():
				continue
			best = distance
			_aim(c, target - eye)
		if is_finite(best) and tick % 12 == 0:
			c.buttons = InputCmd.B.FIRE
			c.edges = c.buttons
			shots += 1
		return c

func _ready() -> void:
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args[0] not in ["host", "client"] or AudioServer.get_driver_name() != "Dummy":
		_finish(false, "expected isolated host/client arguments and Dummy audio")
		return
	get_tree().current_scene = null
	host = args[0] == "host"
	if host:
		Net.lobby_ready.connect(_publish.bind(args[1]), CONNECT_ONE_SHOT)
		Net.peer_left.connect(func(_id: int, _reason: String):
			_finish.call_deferred(verified, "guest left"))
	Net.ended.connect(func(reason: String): _finish.call_deferred(false, reason))
	Net.refused.connect(func(reason: String): _finish.call_deferred(false, reason))
	var err := Net.host_zombie() if host else Net.join_online(FileAccess.get_file_as_string(args[1]).strip_edges())
	if err != OK:
		_finish(false, error_string(err))
		return
	await get_tree().create_timer(COMMAND_TIMEOUT, true, false, true).timeout
	if is_instance_valid(Net.zombie_game):
		var g := Net.zombie_game
		print("ZOMBIE timeout wave=", g.wave, " kills=", g.score, " hp=", g.hp, " points=", g.points,
			" ammo=", g.ammo, " saw_horde=", saw_horde, " purchase=", purchased)
	_finish(false, "match deadline")

func _publish(code: String, path: String) -> void:
	var f := FileAccess.open(path + ".part", FileAccess.WRITE)
	if f == null or code.is_empty():
		_finish(false, "no lobby handoff")
		return
	f.store_string(code)
	f.close()
	if DirAccess.rename_absolute(path + ".part", path) != OK:
		_finish(false, "lobby handoff failed")

func _begin(g: Node) -> void:
	if Net.is_host() != host or g.mine != (0 if host else 1) or Net.session.world_key != "zombie":
		_finish(false, "incorrect match or peer role")
		return
	if not is_instance_valid(g.room) or not g.room.is_inside_tree() or g.room.chunk_id != Wave.ROOM or not g.room.has_node("Nav"):
		_finish(false, "missing Kiln 09 room or navigation region")
		return
	shop = g.shop.shop
	if Net.session.seed < 0 or g.wave != 1 or not is_instance_valid(shop) or shop.gate_mask() != 0:
		_finish(false, "wrong starting room")
		return
	for i in 2:
		if g.hp[i] != 100 or g.points[i] != Wave.TUNE.wallet or g.score[i] != 0 or g.gun(i).id != &"pistol" or g.ammo[i] != 12 or g.reserve[i] != 36:
			_finish(false, "wrong starting loadout or wallet")
			return
	starting_hp = g.hp.duplicate()
	var found := 0
	for station: Dictionary in shop.stations():
		if station.get("id") == &"smg" and not station.get("door", false):
			wall = station.at
			approach = Vector3(wall.x, 0.1, wall.z) + station.normal * 1.25
			found += 1
	if found != 1 or not wall.is_finite() or not approach.is_finite() or not g.room.is_ancestor_of(shop):
		_finish(false, "missing or ambiguous SMG wall")
		return
	if host:
		Net.local.input = InputSource.new()
	else:
		bot = Guest.new()
		bot.game = g
		bot.drives_look = true
		bot.at = approach
		bot.point = wall
		Net.player_net.source.set_inner(bot)
	started = true
	print("ZOMBIE room ", Net.session.world_key, " map=", g.room.chunk_id, " seed=", Net.session.seed, " smg=", wall, " wave=", g.wave, " hp=", g.hp, " points=", g.points)

func _physics_process(_dt: float) -> void:
	if finishing or verified or not Net.in_session() or not is_instance_valid(Net.zombie_game):
		return
	var g := Net.zombie_game
	if not started:
		if Net.slots.size() != 2 or not is_instance_valid(Net.local) or (not host and Net.player_net == null):
			return
		if g.wave == 0 or g.ready_at <= 0 or not is_instance_valid(g.shop) or not is_instance_valid(g.horde):
			return
		_begin(g)
		return
	if g.winner >= 0 or g.hp.min() < 0 or g.points.min() < 0:
		_finish(false, "invalid state or defeat before verification")
		return
	if not saw_damage and (g.hp[1] < starting_hp[1] or (g.hp[0] > 0 and g.hp[0] < (45 if helped else starting_hp[0]) and (not staged or helped))):
		saw_damage = true
		print("ZOMBIE damage hp=", g.hp)
	if g.wave == 1:
		for unit in g.horde.units:
			if is_instance_valid(unit) and unit.health > 0 and unit.global_position.is_finite():
				saw_horde = true
				break
		saw_shot = saw_shot or g.ammo[1] < 12
		return
	if cleared_at < 0:
		cleared_at = Net.tick
	# Allow the reliable round bonus and pending input acknowledgements to settle.
	if Net.tick - cleared_at < Wire.TICK_RATE / 2:
		return
	if before < 0:
		if g.wave != 2 or not saw_horde or not saw_shot or g.score[0] != 0 or g.score[1] != Wave.quota(1, 1.0) or g.points[1] < SMG_PRICE:
			_finish(false, "wave advanced without the full solo quota of guest kills")
			return
		before = g.points[1]
		print("ZOMBIE combat wave=", g.wave, " kills=", g.score, " guest_wallet=", before)
		if host:
			var player: CharacterBody3D = g.players[1]
			player.reset_traversal()
			player.velocity = Vector3.ZERO
			player.global_position = approach
			player.reset_physics_interpolation()
		else:
			bot.shopping = true
		return
	if not purchased and g.gun(1).id == &"smg":
		if g.points[1] != before - SMG_PRICE or g.gun(0).id != &"pistol" or shop.gate_mask() != 0:
			_finish(false, "SMG price, owner, ammo or gate mismatch")
			return
		if g.ammo[1] != g.gun(1).mag_size or g.reserve[1] != g.gun(1).reserve_max:
			_finish(false, "SMG issued without its loaded magazine and spare rounds")
			return
		if not host and (bot.shots < Wave.quota(1, 1.0) or bot.presses != 1 or bot.held_ticks <= 1):
			_finish(false, "guest did not fire and hold interact")
			return
		if g.spare[1] == null or g.spare[1].id != &"pistol" or g.active_slot[1] != 1:
			_finish(false, "purchase did not retain the Gale")
			return
		purchased = true
		if not host:
			bot.swapping = true
		print("ZOMBIE purchase gun=", g.gun(1).id, " owner=guest wallet=", g.points[1], " ammo=", g.ammo[1], " reserve=", g.reserve[1])
	if not purchased:
		return
	if g.gun(1).id == &"pistol" and g.spare[1].id == &"smg":
		switched = true
	if not switched or g.gun(1).id != &"smg":
		return
	if not staged:
		staged = true
		original_wallet = g.points[0]
		if host:
			g.players[0].global_position = g.players[1].global_position + Vector3.UP * 0.02 + Vector3.RIGHT * 0.45
			g.damage(0, 100)
			g.max_ammo()
		return
	if g.hp[0] == 0:
		original_place = g._down_at[0]
		if g._revive[0] > 20:
			started_help = true
		elif started_help and g._revive[0] == 0:
			interrupted_help = true
		return
	if not started_help:
		return
	if not helped:
		if not interrupted_help or g.hp[0] != 45 or g.points[0] != original_wallet or g._down_at[0] != original_place:
			_finish(false, "revive interruption, HP, location or wallet")
			return
		if g.spare_reserve[1] != g.spare[1].reserve_max or g.reserve[1] != g.gun(1).reserve_max:
			_finish(false, "Max Ammo missed a receiver")
			return
		helped = true
		print("ZOMBIE confirmed manual revive, interrupted hold, two slots and Max Ammo")
	if not saw_damage:
		return
	verified = true
	if not host:
		await get_tree().create_timer(1.0).timeout
		_finish(true, "guest completed")

func _finish(ok: bool, reason: String) -> void:
	if finishing:
		return
	finishing = true
	if Net.active:
		Net.shutdown()
	ok = ok and verified and not Net.active
	if ok:
		print("ZOMBIE OK ", "host" if host else "client")
	else:
		print("ZOMBIE FAIL ", reason)
	AudioDirector.quit_game(int(not ok))
