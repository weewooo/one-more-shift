extends Node
## Real two-peer match. Only the guest shoots. After round 1 the host places that player by a wall weapon. After the
## purchase the host goes down in the break: real guest input, interrupted aid and recovery on the spot.
const Rules := preload("res://game/modes/survival_rules.gd")
var gun_id := &""
var price := 0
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
var last_hp: Array = []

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
	var keys := LocalInputSource.new()   ## the sampler of a real player: only a key event sets its use button

	func _use(down: bool, tick: int) -> int:
		for e in InputMap.action_get_events(&"weapon_pickup"):
			if e is InputEventKey:
				var press := e.duplicate() as InputEventKey
				press.pressed = down
				Input.parse_input_event(press)
				break
		Input.flush_buffered_events()
		return keys.sample(tick).buttons & InputCmd.B.PICKUP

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
				c.buttons = _use(help_ticks <= 120 or help_ticks > 170, tick)
				return c
			_use(false, tick)
			if game.gun(1).id == &"pistol":
				returned = true
			if tick % 16 == 0:
				c.slot = 2 if returned else 1
			return c
		if shopping and game.gun(1).id == &"pistol":
			_aim(c, point - eye)
			if player.global_position.distance_to(at) <= 0.55:
				c.buttons = _use(true, tick)
				if c.buttons == 0:
					return c
				if held_ticks == 0:
					c.edges = c.buttons
					presses += 1
				held_ticks += 1
			return c
		if game.wave != 1 or game.ammo[1] == 0:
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
		print("ZOMBIE timeout left=", g.game.remaining(), " wave=", g.wave, " kills=", g.score, " hp=", g.hp, " points=", g.points,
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
	if not is_instance_valid(g.room) or not g.room.is_inside_tree() or not g.room is ZombieMap:
		_finish(false, "missing map")
		return
	if g.wave != 1 or g.game.power or g.game.doors.any(func(d: Dictionary) -> bool: return d.open):
		_finish(false, "wrong starting state")
		return
	for i in 2:
		if g.hp[i] != 100 or g.points[i] != Rules.TUNE.start_points or g.score[i] != 0 or g.gun(i).id != &"pistol" or g.ammo[i] != 12 or g.reserve[i] != 36:
			_finish(false, "wrong starting loadout or wallet")
			return
	starting_hp = g.hp.duplicate()
	for station: Dictionary in g.game.stations:
		if station.kind == &"gun" and g.game.zone_at(station.at + station.normal) == &"court" and gun_id == &"":
			gun_id = station.id
			price = Rules.GUN_COST[gun_id]
			wall = station.at
			approach = Vector3(wall.x, 0.1, wall.z) + station.normal * 1.3
	if gun_id == &"":
		_finish(false, "no wall weapon in the start zone")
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
	print("ZOMBIE room ", Net.session.world_key, " seed=", Net.session.seed, " gun=", gun_id, " at=", wall, " wave=", g.wave, " hp=", g.hp, " points=", g.points)

func _physics_process(_dt: float) -> void:
	if finishing or verified or not Net.in_session() or not is_instance_valid(Net.zombie_game):
		return
	var g := Net.zombie_game
	if not started:
		if Net.slots.size() != 2 or not is_instance_valid(Net.local) or (not host and Net.player_net == null):
			return
		if g.wave == 0 or g.ready_at <= 0 or g.match_state == null or not is_instance_valid(g.horde):
			return
		_begin(g)
		return
	if g.winner >= 0 or g.hp.min() < 0 or g.points.min() < 0:
		_finish(false, "invalid state or defeat before verification")
		return
	if not saw_damage and last_hp.size() == 2 and (g.hp[0] < last_hp[0] or g.hp[1] < last_hp[1]):
		saw_damage = true
		print("ZOMBIE damage hp=", g.hp)
	last_hp = g.hp.duplicate()
	if g.wave == 1:
		if host:
			for i in 2:
				g.hp[i] = maxi(g.hp[i], 60)   # the round is about shots and kills, not about surviving idle
			if g.reserve[1] < 12:
				g.reserve[1] = 36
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
		if g.wave != 2 or not saw_horde or not saw_shot or g.score[0] != 0 or g.score[1] != Rules.quota(1, 2) or g.points[1] < price:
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
	if not purchased and g.gun(1).id == gun_id:
		if g.points[1] != before - price or g.gun(0).id != &"pistol":
			_finish(false, "SMG price, owner, ammo or gate mismatch")
			return
		if g.ammo[1] != g.gun(1).mag_size or g.reserve[1] != g.gun(1).reserve_max:
			_finish(false, "SMG issued without its loaded magazine and spare rounds")
			return
		if not host and (bot.shots < Rules.quota(1, 2) or bot.held_ticks <= 1):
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
	if g.gun(1).id == &"pistol" and g.spare[1].id == gun_id:
		switched = true
	if not switched or g.gun(1).id != gun_id:
		return
	if not staged:
		staged = true
		original_wallet = g.points[0]
		if host:
			g.players[0].global_position = g.players[1].global_position + Vector3.UP * 0.02 + Vector3.RIGHT * 0.45
			g.damage(0, 100)
			g.refill_all()
		return
	if g.hp[0] == 0:
		original_place = g._down_at[0]
		if g.game.revive[0] > 0.1:
			started_help = true
		elif started_help and g.game.revive[0] == 0.0:
			interrupted_help = true
		return
	if not started_help:
		return
	if not helped:
		if not interrupted_help or g.hp[0] < 50 or g.points[0] != original_wallet or g._down_at[0] != original_place:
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
