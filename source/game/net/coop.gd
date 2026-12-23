extends "res://game/net/duel.gd"
## Two-player defense drill. Only the host chooses targets, fires and awards kills.
## The three training waves keep fixed posts. Endless guards move under host authority.
const Push := preload("res://game/net/coop_push.gd")
const Combat := preload("res://game/net/coop_combat.gd")
var combat: Combat                 ## kick, hook, magnet and hazards
var push := Push.new()
var _route_key := ""
var _route_data := {}
const POSTS := [Vector3(-4, 0, 3), Vector3(5, 0, -5), Vector3(0, 0, -7), Vector3(7, 0, 1)]
const WAVES := 3
const KILLS := 9
const GUARD_HP := 100
const THROWN := 90.0               ## m a guard can be away from his post after throws, only a sanity limit
const REVIVE := 6 * Wire.TICK_RATE
const STATE_BYTES := 68
const REWARD_OFFSET := STATE_BYTES + 4 + 4 * 6
const LOOT_OFFSET := REWARD_OFFSET + 7
const PANEL_OFFSET := LOOT_OFFSET + 3
const ENDLESS_BYTES := PANEL_OFFSET + 1
const GUNS := [GUN, preload("res://game/data/weapons/ar.tres"), preload("res://game/data/weapons/dmr.tres"),
	preload("res://game/data/weapons/smg.tres"), preload("res://game/data/weapons/lmg.tres")]
const OFFERS := [[1, 2], [3, 4], [2, 3], [4, 1]]
const ScreenPanel := preload("res://game/net/coop_panel.gd")
const PANEL_HIT := -2
const RACK_HIT := -3
var _panel: ScreenPanel
var _rack: ScreenPanel
var broken_mask := 0
const PICKUP_RANGE := 2.0
var weapon_ids := [0, 0]
var loot_mask := 0
var _loot_ui: Node
const MAX_RESERVE := 48
const KILL_REWARD := 100
const HALL_REWARD := 250
var reserve := [24, 24]
var team_points := 0
var branch := 0
var _dry_since := -1
const Guard := preload("res://game/net/coop_guard.gd")
var _patrols: Array[Guard] = []
var _motion_dirty := false
var _last_motion_tick := -1
var posts: Array = POSTS.duplicate()
var route := {}
var _exit_marker: Label3D
var _alt_marker: Label3D
enum Action { TRACK = 6, DAMAGE, REVIVE_PLAYER, MOVE, PICKUP, BREAK_PANEL }
var wave := 0
var enemies := [0, 0, 0, 0]
var _marked := [2, 2, 2, 2] # 2 means no target
var _shoot_at := [0, 0, 0, 0]
var _locks: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]

func _role(j: int) -> int:
	return Guard.role_for(net.session.seed if net.endless_coop else 0, wave, j)

func _linked(j: int) -> bool:
	for k in enemies.size():
		if k != j and enemies[k] > 0 and _role(k) == Guard.Role.SUPPORT and posts[j].distance_squared_to(posts[k]) < 324.0:
			return true
	return false

var _revive_at := [0, 0]
var _guards: Array[Node3D] = []
var _markers: Array[Label3D] = []
var _wall := {}                    ## world surface the last round ended on
var _sequence := 0
var _source := 0

func start(network: Node) -> void:
	super.start(network)
	if net.endless_coop:
		_route_key = String(net.session.world_key)
		_route_data = net.mode_data
	for pos: Vector3 in POSTS:
		var guard := RemotePlayer.make_body(Color("f34130"))
		guard.visible = false
		add_child(guard)
		guard.global_position = pos
		_guards.append(guard)
		var marker := Label3D.new()
		marker.position.y = 2.2
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.modulate = Color("ff7968")
		marker.font_size = 48
		marker.outline_size = 12
		guard.add_child(marker)
		_markers.append(marker)
	combat = Combat.new()
	add_child(combat)
	combat.setup(self)
	players[mine].punch.net_slot = mine

# --- kick, hook and hazards (CoopCombat) ---

func combat_live() -> bool:
	return winner < 0 and wave > 0 and net.tick >= ready_at and enemies.max() > 0

## A guard was hurt by a boot, a hazard, a wall or a blast. Host only.
func combat_hurt(j: int, i: int, left: int) -> void:
	if enemies[j] <= 0:
		return
	_source = j
	enemies[j] = left
	_marked[j] = 2
	_send(_guard_down(i) if left == 0 else Event.HIT, i)

func combat_player_hurt(i: int, amount: int) -> void:
	hp[i] = maxi(0, hp[i] - _incoming_damage(i, amount))
	if hp[i] == 0:
		_revive_at[i] = net.tick + REVIVE
		if hp[1-i] == 0:
			winner = 1
	_send(Action.TRACK, i)

## Back on his feet, maybe somewhere else. He holds that place from now on.
func combat_recovered(j: int, feet: Vector3) -> void:
	posts[j] = feet
	if j < _patrols.size():
		_patrols[j].home = feet
		_patrols[j].goal = feet
	_marked[j] = 2
	_shoot_at[j] = net.tick + roundi(Combat.CFG.wake_delay * Wire.TICK_RATE)
	_motion_dirty = true

func receive_combat(type: int, data: PackedByteArray) -> void:
	combat.receive(type, data)

func _guard_down(i: int) -> int:
	score[i] += 1
	if net.endless_coop:
		_award_kill(i)
	if enemies.max() == 0 and wave == WAVES and not net.endless_coop:
		winner = 0
	return Event.POINT

func _stage() -> void:
	var builder := load("res://game/world/coop_route.gd") as GDScript
	route = builder.build(_room, net.session.seed, wave, branch, _route_key, _route_data)
	if route.is_empty():
		net.call_deferred("_end", "Could not load the next co-op room.")
		return
	posts = route.posts.duplicate()
	# Parent to the replaceable room, not the persistent match. Rebuilding an
	# existing stage restores its current mask without replaying debris or SFX.
	_panel = ScreenPanel.new()
	_panel.name = "CoopGlass"
	_panel.position = route.panels[0]
	_room.get_node("CoopRoom").add_child(_panel)
	if broken_mask & 1:
		_panel.sync_break(false)
	_rack = null
	if route.rack.is_finite():
		_rack = ScreenPanel.new()
		_rack.insulator = true
		_rack.name = "CoopInsulatorRack"
		_rack.position = route.rack
		_room.get_node("CoopRoom").add_child(_rack)
		if broken_mask & 2:
			_rack.sync_break(false)
	_patrols.clear()
	_motion_dirty = false
	for j in posts.size():
		if mine == 0:
			_patrols.append(Guard.new(posts[j], j, _role(j)))
		_guards[j].global_position = posts[j]
		_guards[j].velocity = Vector3.ZERO
		_guards[j].stepping = false
		_guards[j].reset_physics_interpolation()
	if not is_instance_valid(_exit_marker):
		_exit_marker = Label3D.new()
		_exit_marker.text = "REGROUP  /  NEXT HALL"
		_exit_marker.modulate = Color("8affe4")
		_exit_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_exit_marker.pixel_size = 0.012
		add_child(_exit_marker)
		_alt_marker = _exit_marker.duplicate() as Label3D
		_alt_marker.modulate = Color("ffc779")
		add_child(_alt_marker)
	_exit_marker.text = "A  /  " + String(builder.room_id(net.session.seed, wave + 1, 0, _route_key, _route_data)).replace("_", " ").to_upper()
	_alt_marker.text = "B  /  " + String(builder.room_id(net.session.seed, wave + 1, 1, _route_key, _route_data)).replace("_", " ").to_upper()
	_alt_marker.global_position = route.alt_exit + Vector3.UP * 1.8
	_alt_marker.visible = false
	_exit_marker.global_position = route.exit + Vector3.UP * 1.8
	_exit_marker.visible = false
	if not is_instance_valid(_loot_ui):
		_loot_ui = (load("res://game/ui/coop_loot.gd") as GDScript).new()
		add_child(_loot_ui)
	_loot_ui.call("setup", self)

func gun(i: int) -> WeaponDef:
	return GUNS[weapon_ids[i]]

static func offer_id(stage: int, index: int) -> int:
	return OFFERS[maxi(0, stage - 1) % OFFERS.size()][index]

func offer(index: int) -> WeaponDef:
	return GUNS[offer_id(wave, index)]

func available(index: int) -> bool:
	if not net.endless_coop or wave < 1 or winner >= 0 or index < 0 or index >= 4 or (loot_mask & (1 << index)) != 0:
		return false
	for j in mini(4, wave + 1):
		if enemies[j] == 0:
			return true
	return false

func _reachable(i: int, index: int) -> bool:
	if i < 0 or i > 1 or not available(index) or hp[i] <= 0 or not is_instance_valid(players[i]) or not route.has("loot"):
		return false
	if (index == 2 and hp[i] >= HP) or (index == 3 and reserve[i] >= MAX_RESERVE):
		return false
	if index < 2 and weapon_ids[i] == offer_id(wave, index):
		return false
	var feet: Vector3 = players[i].global_position
	var point: Vector3 = route.loot[index]
	return feet.distance_squared_to(point) <= PICKUP_RANGE * PICKUP_RANGE and _clear(feet + Vector3.UP * 1.25, point + Vector3.UP * 0.45)

func nearest(i: int) -> int:
	var best := -1
	var distance := INF
	for index in 4:
		if not _reachable(i, index):
			continue
		var d: float = players[i].global_position.distance_squared_to(route.loot[index])
		if d < distance:
			best = index
			distance = d
	return best

## Only the host can consume a shared pickup. The input carries a press, never
## a claimed item, position or reward amount.
func _take_loot(i: int, index: int, now: int) -> bool:
	if mine != 0 or not net.is_host() or now < ready_at or not _reachable(i, index):
		return false
	if index < 2:
		weapon_ids[i] = offer_id(wave, index)
		ammo[i] = gun(i).mag_size
		reserve[i] = mini(MAX_RESERVE, gun(i).mag_size)
		reload_at[i] = 0
		next_fire[i] = maxi(next_fire[i], now + Wire.TICK_RATE / 4)
	elif index == 2:
		hp[i] = mini(HP, hp[i] + 30)
	else:
		reserve[i] = mini(MAX_RESERVE, reserve[i] + gun(i).mag_size)
	loot_mask |= 1 << index
	_source = index
	return true

func _together(at: Vector3, radius: float) -> bool:
	for p in players:
		if not is_instance_valid(p) or p.global_position.distance_to(at) > radius:
			return false
	return true

func _exit_choice() -> int:
	if route.is_empty() or hp.min() <= 0:
		return -1
	if _together(route.exit, 3.75):
		return 0
	# A narrow fallback at the spawn centre still requires both players to
	# move inward from their initial positions, even after a stationary clear.
	var radius := 0.64 if route.alt_exit == route.spawn else 1.2
	if route.get("fork", false):
		radius = 3.75
	return 1 if _together(route.alt_exit, radius) else -1

func _at_exit() -> bool:
	return _exit_choice() >= 0

static func carry_over(cleared: int, health: int, spare: int) -> Vector2i:
	var supply := cleared > 0 and cleared % 3 == 0
	return Vector2i(mini(HP, health + (25 if supply else 0)), mini(MAX_RESERVE, spare + (12 if supply else 6)))

func _begin_wave(now: int) -> void:
	var continuing: bool = net.endless_coop and wave > 0
	var previous_hp := hp.duplicate()
	var previous_ammo := ammo.duplicate()
	if continuing:
		var choice := _exit_choice()
		if choice < 0:
			return
		branch = choice
		team_points = push.reach(wave + 1, net.tick) if Push.active(_route_key) else team_points + HALL_REWARD
	wave += 1
	_round(now)
	loot_mask = 0
	broken_mask = 0
	_dry_since = -1
	if continuing:
		for i in 2:
			var carried := carry_over(wave - 1, previous_hp[i], reserve[i])
			hp[i] = carried.x
			reserve[i] = carried.y
			ammo[i] = previous_ammo[i]
	_revive_at.fill(0)
	for j in posts.size():
		enemies[j] = _guard_health(wave, j) if j <= wave else 0
		_marked[j] = 2
		_shoot_at[j] = ready_at + 10 + j * 22 if net.endless_coop else ready_at + 20 + j * 36
	if net.endless_coop:
		_stage()
		if route.is_empty():
			return
	combat.stage(_room, route, wave)
	_send(Event.START, 0)

func _guard_health(_stage_no: int, _index: int) -> int:
	return GUARD_HP

func _shot_damage(i: int) -> int:
	return int(gun(i).damage)

func _incoming_damage(_i: int, damage: int) -> int:
	return damage

func _award_kill(_i: int) -> void:
	team_points = push.kill(KILL_REWARD, net.tick) if Push.active(_route_key) else team_points + KILL_REWARD

func _respawn(i: int) -> void:
	var p := players[i]
	if not is_instance_valid(p):
		return
	p.reset_traversal()
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(-1.5 if i == 0 else 1.5, 0.1, 15)
	if not route.is_empty():
		p.global_position = route.spawn + Vector3.RIGHT * (-0.7 if i == 0 else 0.7)
	p.camera_rig.net_offset = Vector3.ZERO
	p.camera_rig.sync_aim(p.global_position + Vector3.UP * p.locomotion.eye_height, 0.0, 0.0)
	p.reset_physics_interpolation()
	if mine == 1 and net.player_net != null:
		net.player_net.hist.clear()
		net.player_net.latest = null

func _spawn() -> void:
	for i in 2:
		_respawn(i)

func command(player: Node, cmd: InputCmd) -> void:
	if mine != 0 or winner >= 0 or not net.is_host():
		return
	var i := players.find(player)
	if i < 0 or not is_instance_valid(players[1-i]):
		return
	var now: int = net.tick
	if wave == 0:
		if i == 1:
			_begin_wave(now)
		return
	if i == 0 and now >= ready_at:
		_update_guards(now)
	if hp[i] <= 0 or winner >= 0:
		return
	if net.endless_coop and cmd.live and cmd.pressed(InputCmd.B.PICKUP) and _take_loot(i, nearest(i), now):
		_send(Action.PICKUP, i)
		return
	if reload_at[i] > 0 and now >= reload_at[i]:
		if net.endless_coop:
			var rounds := mini(reserve[i], gun(i).mag_size - ammo[i])
			ammo[i] += rounds
			reserve[i] -= rounds
		else:
			ammo[i] = GUN.mag_size
		reload_at[i] = 0
		_send(Event.LOADED, i)
	var event := _trigger(i, cmd, now)
	if event == Event.FIRE:
		var j := _trace(player, cmd)
		if j == PANEL_HIT or j == RACK_HIT:
			_source = 0 if j == PANEL_HIT else 1
			broken_mask |= 1 << _source
			event = Action.BREAK_PANEL
		elif j >= 0:
			_source = j
			enemies[j] = maxi(0, enemies[j] - _shot_damage(i))
			event = Event.HIT
			if enemies[j] == 0:
				combat.shot_down(j, i, -Basis.from_euler(Vector3(cmd.pitch, cmd.yaw, 0.0)).z)
				event = _guard_down(i)
		elif not _wall.is_empty():
			_send(event, i)         # the round first, then what it sets off
			event = -1
			combat.shot(i, _wall, -Basis.from_euler(Vector3(cmd.pitch, cmd.yaw, 0.0)).z, _shot_damage(i))
	if event >= 0:
		_send(event, i)
	if enemies.max() == 0 and winner < 0 and (not net.endless_coop or (hp.min() > 0 and _at_exit())):
		_begin_wave(now)

func _trigger(i: int, cmd: InputCmd, now: int) -> int:
	if not net.endless_coop:
		return super._trigger(i, cmd, now)
	if ready_at == 0 or not cmd.live or winner >= 0 or now < ready_at or reload_at[i] != 0:
		return -1
	var weapon := gun(i)
	if reserve[i] > 0 and ammo[i] < weapon.mag_size and (cmd.pressed(InputCmd.B.RELOAD) or ammo[i] == 0):
		var seconds := weapon.reload_time + (weapon.reload_empty_extra if ammo[i] == 0 else 0.0)
		reload_at[i] = now + roundi(seconds * Wire.TICK_RATE)
		return Event.RELOAD
	if ammo[i] <= 0 or now < next_fire[i] or not (cmd.pressed(InputCmd.B.FIRE) or (weapon.auto and cmd.held(InputCmd.B.FIRE))):
		return -1
	ammo[i] -= 1
	next_fire[i] = now + roundi(weapon.fire_interval * Wire.TICK_RATE)
	return Event.FIRE

func _clear(origin: Vector3, end: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(origin, end, 1)
	ray.hit_from_inside = true
	return players[mine].get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _trace(player: Node, cmd: InputCmd) -> int:
	var origin: Vector3 = player.global_position + Vector3.UP * player.locomotion.eye_height
	var dir := -Basis.from_euler(Vector3(cmd.pitch, cmd.yaw, 0.0)).z
	var distance := 80.0
	var nearest := -1
	# First world surface bounds the shot. Glass absorbs this round, and
	# only subsequent shots can hit the guard behind the broken screen.
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + dir * distance, 1)
	ray.hit_from_inside = true
	var wall: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	_wall = wall
	if not wall.is_empty():
		distance = origin.distance_to(wall.position)
		if net.endless_coop and (broken_mask & 1) == 0 and is_instance_valid(_panel) and wall.collider == _panel:
			nearest = PANEL_HIT
		elif net.endless_coop and (broken_mask & 2) == 0 and is_instance_valid(_rack) and wall.collider == _rack:
			nearest = RACK_HIT
	for j in posts.size():
		if enemies[j] <= 0:
			continue
		var box := AABB(posts[j] - Vector3(0.35, 0, 0.35), Vector3(0.7, 1.88, 0.7))
		var hit: Variant = box.intersects_segment(origin, origin + dir * distance)
		if hit != null and origin.distance_to(hit) < distance:
			distance = origin.distance_to(hit)
			nearest = j
	if nearest != -1:
		_wall = {}
	return nearest

func _move_guards(now: int) -> void:
	for j in posts.size():
		if enemies[j] <= 0:
			continue
		if combat.flying(j):
			_motion_dirty = true
			continue
		var point := _patrols[j].advance(self, j, now)
		if point != posts[j]:
			posts[j] = point
			_motion_dirty = true
	if _motion_dirty and now % 12 == 0:
		_send(Action.MOVE, 0)

func _update_guards(now: int) -> void:
	if net.endless_coop and not route.is_empty():
		_move_guards(now)
		# If both players exhaust every round, avoid a permanent stalemate.
		if ammo.max() == 0 and reserve.max() == 0 and enemies.max() > 0:
			if _dry_since < 0:
				_dry_since = now
			elif now - _dry_since >= 4 * Wire.TICK_RATE:
				reserve.fill(3)
				_dry_since = -1
				_send(Event.LOADED, 0)
		else:
			_dry_since = -1
	for i in 2:
		if hp[i] == 0 and now >= _revive_at[i]:
			hp[i] = 45 if net.endless_coop else HP
			if not net.endless_coop:
				ammo[i] = GUN.mag_size
			reload_at[i] = 0
			_revive_at[i] = 0
			_send(Action.REVIVE_PLAYER, i)
	for j in posts.size():
		if enemies[j] == 0 or now < _shoot_at[j]:
			continue
		if combat.flying(j):
			_marked[j] = 2
			_shoot_at[j] = now + 30
			continue
		var muzzle: Vector3 = posts[j] + Vector3.UP * 1.45
		var duty := _role(j)
		var target: int = _marked[j]
		_source = j
		if target == 2:
			# Announce aim before shooting. Breaking line of sight cancels the shot.
			var best := INF
			for i in 2:
				var pos := _bounds(players[i]).get_center()
				var d := muzzle.distance_squared_to(pos)
				if hp[i] > 0 and d < best and _clear(muzzle, pos):
					target = i
					best = d
			if target == 2:
				_shoot_at[j] = now + 24
				continue
			_marked[j] = target
			_locks[j] = _bounds(players[target]).get_center()
			_shoot_at[j] = now + Guard.AIM[duty]
			_send(Action.TRACK, target)
		else:
			_marked[j] = 2
			var recovery: int = maxi(65, 155 - wave * 15) + Guard.RECOVERY[duty]
			_shoot_at[j] = now + (roundi(recovery * 0.88) if _linked(j) else recovery)
			var point := _bounds(players[target]).get_center()
			var dodged := duty == Guard.Role.MARKSMAN and _locks[j].distance_squared_to(point) > 4.0
			if hp[target] > 0 and not dodged and _clear(muzzle, point):
				var damage: int = Guard.DAMAGE[duty]
				if duty == Guard.Role.RUSHER and muzzle.distance_squared_to(point) > 100.0:
					damage = 7
				hp[target] = maxi(0, hp[target] - _incoming_damage(target, damage))
				if hp[target] == 0:
					_revive_at[target] = now + REVIVE
					if hp[1-target] == 0:
						winner = 1
				_send(Action.DAMAGE, target)
				if winner >= 0:
					return
			else:
				_send(Action.TRACK, target)

func state_size() -> int:
	return ENDLESS_BYTES if net.endless_coop else STATE_BYTES

func _write_extension(_w: Wire.Writer) -> void:
	pass

func _accept_extension(_data: PackedByteArray, _event: int, _actor: int, _current: int, _stamp: int) -> bool:
	return true

func _send(event: int, actor: int) -> void:
	_sequence += 1
	var w := Wire.Writer.new().u32(_sequence).u8(event).u8(actor).u32(wave).u8(winner + 1).u32(ready_at).u8(_source)
	for i in 2:
		w.u32(score[i]).u8(hp[i]).u8(ammo[i]).u32(reload_at[i]).u32(_revive_at[i])
	for j in posts.size():
		w.u8(enemies[j]).u8(_marked[j]).u32(_shoot_at[j])
	if net.endless_coop:
		w.u32(net.tick)
		for p: Vector3 in posts:
			w.i16(roundi(p.x * 100)).i16(roundi(p.y * 100)).i16(roundi(p.z * 100))
		w.u8(branch).u32(team_points).u8(reserve[0]).u8(reserve[1])
		w.u8(weapon_ids[0]).u8(weapon_ids[1]).u8(loot_mask)
		w.u8(broken_mask)
		_motion_dirty = false
	_write_extension(w)
	assert(w.size() == state_size())
	state_ready.emit(w.data())
	_present(event, actor)

func receive(data: PackedByteArray) -> void:
	if mine != 1 or data.size() != state_size() or winner >= 0:
		return
	var r := Wire.Reader.new(data)
	var seq := r.u32()
	var event := r.u8()
	var actor := r.u8()
	var current := r.u32()
	var outcome := r.u8() - 1
	var ready_tick := r.u32()
	var source := r.u8()
	if seq <= _sequence or event > (Action.BREAK_PANEL if net.endless_coop else Action.REVIVE_PLAYER) or actor > 1 or current < 1 or (not net.endless_coop and current > WAVES) or current < wave or current > wave + 1 or (current != wave and event != Event.START) or outcome > 1 or source >= posts.size():
		return
	for i in 2:
		var k := 16 + 14 * i
		var id: int = data[LOOT_OFFSET + i] if net.endless_coop else 0
		if id >= GUNS.size() or data.decode_u32(k) > (current * 4 if net.endless_coop else KILLS) or data[k+4] > HP or data[k+5] > GUNS[id].mag_size:
			return
		var changed := event == Action.PICKUP and source < 2 and actor == i
		if id != (offer_id(current, source) if changed else weapon_ids[i]):
			return
		if changed and (data[k+5] != GUNS[id].mag_size or data[REWARD_OFFSET + 5 + i] != mini(MAX_RESERVE, GUNS[id].mag_size) or data.decode_u32(k+6) != 0):
			return
	for k in range(44, STATE_BYTES, 6):
		if data[k] > _guard_health(current, (k - 44) / 6) or data[k+1] > 2:
			return
	if event == Event.START and current == wave:
		return
	var moving: Array[Vector3] = []
	if net.endless_coop:
		var tick_stamp := data.decode_u32(STATE_BYTES)
		if tick_stamp < _last_motion_tick:
			return
		var total := data.decode_u32(16) + data.decode_u32(30)
		var expected := 0 if current == 1 else (2 if current == 2 else 4 * current - 7)
		for j in mini(4, current + 1):
			if data[44 + j * 6] == 0:
				expected += 1
		if total != expected:
			return
		var choice := data[REWARD_OFFSET]
		var points := data.decode_u32(REWARD_OFFSET + 1)
		if choice > 1 or (current == 1 and choice != 0) or (event != Event.START and choice != branch):
			return
		if not Push.active(_route_key) and (points != total * KILL_REWARD + (current - 1) * HALL_REWARD or points < team_points):
			return
		if data[REWARD_OFFSET + 5] > MAX_RESERVE or data[REWARD_OFFSET + 6] > MAX_RESERVE:
			return
		# Ordered reliable snapshots can consume exactly one new bit per
		# pickup. Room transitions reset the masks but retain both weapons.
		var expected_mask := 0 if event == Event.START else loot_mask
		if event == Action.PICKUP:
			if not available(source) or hp[actor] <= 0 or (source < 2 and weapon_ids[actor] == offer_id(current, source)):
				return
			expected_mask |= 1 << source
		if data[LOOT_OFFSET + 2] != expected_mask:
			return
		var expected_broken := 0 if event == Event.START else broken_mask
		if event == Action.BREAK_PANEL:
			var rack_pos: Vector3 = route.get("rack", Vector3.INF)
			if source > 1 or (source == 1 and not rack_pos.is_finite()) or (broken_mask & (1 << source)) != 0:
				return
			if hp[actor] <= 0 or data[21 + 14 * actor] != ammo[actor] - 1:
				return
			expected_broken |= 1 << source
		if data[PANEL_OFFSET] != expected_broken:
			return
		for j in 4:
			var offset := STATE_BYTES + 4 + j * 6
			var pos := Vector3(data.decode_s16(offset), data.decode_s16(offset + 2), data.decode_s16(offset + 4)) / 100.0
			if event != Event.START and (route.is_empty() or pos.distance_to(route.posts[j]) > THROWN):
				return
			moving.append(pos)
		if not _accept_extension(data, event, actor, current, tick_stamp):
			return
		if Push.active(_route_key) and not push.accept(current, total, points, tick_stamp):
			return
		branch = choice
		team_points = points
		reserve[0] = data[REWARD_OFFSET + 5]
		reserve[1] = data[REWARD_OFFSET + 6]
		weapon_ids[0] = data[LOOT_OFFSET]
		weapon_ids[1] = data[LOOT_OFFSET + 1]
		loot_mask = expected_mask
		broken_mask = expected_broken
		_last_motion_tick = tick_stamp
		if event != Event.START:
			posts = moving
	_sequence = seq
	wave = current
	winner = outcome
	ready_at = ready_tick
	_source = source
	for i in 2:
		score[i] = r.u32()
		hp[i] = r.u8()
		ammo[i] = r.u8()
		reload_at[i] = r.u32()
		_revive_at[i] = r.u32()
	for j in posts.size():
		enemies[j] = r.u8()
		_marked[j] = r.u8()
		_shoot_at[j] = r.u32()
	_present(event, actor)
	if event == Event.START:
		combat.stage(_room, route, wave)

func _show_pickup(actor: int) -> void:
	if actor != mine:
		return
	if _source < 2:
		var weapon := gun(mine)
		_view.visible = false
		_view.queue_free()
		_view = players[mine].weapon_holder._make_view(weapon, true)
		_view.process_mode = Node.PROCESS_MODE_PAUSABLE
		_view.start_draw()
		_events.weapon_changed.emit(weapon)
		_events.loadout_changed.emit(weapon, null)
		Sfx.play(StringName("%s_equip" % weapon.sound), 0.03)
	else:
		Sfx.play(&"heal" if _source == 2 else &"max_ammo", 0.03)

func _endless_feedback(event: int, actor: int) -> void:
	if event == Event.START:
		_hit_until = 0
		_spawn()
	elif event == Action.PICKUP:
		_show_pickup(actor)
	elif event in [Event.FIRE, Event.HIT, Event.POINT, Action.BREAK_PANEL]:
		var weapon := gun(actor)
		var shot := StringName("%s_shot" % weapon.sound)
		if actor == mine:
			Sfx.play(shot, 0.04, weapon.shot_db)
			_view.on_fire()
		else:
			for slot: NetSlot in net.slots.values():
				if not slot.is_local:
					var shooter: Node3D = slot.player if net.is_host() else slot.remote
					if is_instance_valid(shooter):
						Sfx.play_at(shooter, shooter.global_position + Vector3.UP * 1.45, shot, &"", 0.04, -5.0)
	elif actor == mine and event in [Event.RELOAD, Event.LOADED]:
		var suffix := "mag_out" if event == Event.RELOAD else "mag_in"
		if weapon_ids[mine] == 0:
			suffix = "reload_open" if event == Event.RELOAD else "reload_close"
		Sfx.play(StringName("%s_%s" % [gun(mine).sound, suffix]), 0.03)
	_events.health_changed.emit(float(hp[mine]), float(HP))
	_events.ammo_changed.emit(ammo[mine], reserve[mine])

func _present(event: int, actor: int) -> void:
	if event == Action.BREAK_PANEL:
		var prop := _panel if _source == 0 else _rack
		if is_instance_valid(prop):
			prop.sync_break(true)
	if event == Action.MOVE or not is_instance_valid(_events):
		return
	if event == Event.START and net.endless_coop and mine == 1:
		_stage()
		if route.is_empty():
			return
	if event == Event.START:
		for j in _guards.size():
			var duty := _role(j)
			var unit := _guards[j] as RemotePlayer.Body
			unit.equip_coop(Guard.WEAPONS[duty])
			EnemySkin.apply_guard(unit, Guard.SKINS[duty], wave * 4 + j)
	if is_instance_valid(_exit_marker):
		_exit_marker.visible = enemies.max() == 0
		_alt_marker.visible = _exit_marker.visible
	# Capture the final visible pose before hiding a killed guard. Both
	# three-wave and endless co-op present each authoritative sequence once.
	if event in [Event.HIT, Event.POINT, Action.DAMAGE] and _source >= 0 and _source < _guards.size():
		var guard := _guards[_source] as RemotePlayer.Body
		if is_instance_valid(guard) and not (event != Action.DAMAGE and combat.take_confirmed(_source)):
			var down: bool = event == Event.POINT or (event == Action.DAMAGE and hp[actor] == 0)
			_hit_fx.confirmed(self, actor, Vector3i(_sequence, wave, _source), down, guard, event == Action.DAMAGE)
	# A kill in co-op does not reset both players like a duel point.
	if net.endless_coop:
		_endless_feedback(event, actor)
	else:
		super._present(Event.HIT if event == Event.POINT else event, actor)
	for j in posts.size():
		_guards[j].visible = enemies[j] > 0 or combat.flying(j)
	for slot: NetSlot in net.slots.values():
		if slot.is_local:
			continue
		var body: Node3D = slot.sim.body if mine == 0 else slot.remote.body
		if is_instance_valid(body):
			body.call("set_partner_health", hp[1-mine])
	if event == Action.REVIVE_PLAYER:
		_respawn(actor)
	if event == Action.DAMAGE:
		Sfx.play_at(_guards[_source], _guards[_source].global_position + Vector3.UP * 1.45, &"enemy_shot", &"", 0.04, -7.0, Guard.PITCH[_role(_source)])
	if event in [Event.HIT, Event.POINT, Action.DAMAGE]:
		_hit_until = Time.get_ticks_msec() + 550
		if event == Action.DAMAGE:
			_feedback = "HIT TAKEN" if actor == mine else "PARTNER HIT"
		else:
			_feedback = "ELIMINATED" if event == Event.POINT else "HIT"
			if actor != mine:
				_feedback = "PARTNER  " + _feedback

func _process(dt: float) -> void:
	if not is_instance_valid(players[mine]) or not is_instance_valid(_view):
		return
	if net.endless_coop:
		var local: Node = players[mine]
		var ads: bool = local.cmd.held(InputCmd.B.ADS)
		var weapon := gun(mine)
		local.camera_rig.set_ads(ads, weapon.ads_fov() if ads else 1.0)
		var left := maxi(0, reload_at[mine] - net.tick)
		var duration := weapon.reload_time + (weapon.reload_empty_extra if ammo[mine] == 0 else 0.0)
		var progress := clampf(1.0 - left / (duration * Wire.TICK_RATE), 0.0, 1.0) if left > 0 else 0.0
		_view.update_view(dt, Vector2(local.velocity.x, local.velocity.z).length(), local.is_on_floor(), ads, progress, left > 0)
	else:
		super._process(dt)
	var remote: Node3D = players[1-mine]
	if mine == 1:
		for slot: NetSlot in net.slots.values():
			if not slot.is_local:
				remote = slot.remote
	var remaining := 0
	for j in _guards.size():
		var thrown := combat.flying(j)
		_markers[j].visible = not thrown
		if thrown:
			_guards[j].visible = true
			combat.pose(j, _guards[j])
			remaining += int(enemies[j] > 0)
			continue
		_guards[j].visible = enemies[j] > 0
		if _guards[j].tumble or _guards[j].clock < 1.0 or _guards[j].rotation.x != 0.0:
			_guards[j].tumble = false
			_guards[j].clock = 1.0
			_guards[j].global_basis = Basis.IDENTITY
		if enemies[j] <= 0:
			continue
		remaining += 1
		var duty := _role(j)
		if net.endless_coop and dt > 0.0:
			var body := _guards[j]
			var before := body.global_position
			body.global_position = posts[j] if mine == 0 else before.move_toward(posts[j], dt * Guard.RUN[duty] * 1.25)
			body.velocity = (body.global_position - before) / dt
			body.stepping = body.velocity.length_squared() > 0.25
		var aiming: bool = _marked[j] < 2
		var target: Node3D = players[mine] if _marked[j] == mine else remote
		if is_instance_valid(target):
			var dir := target.global_position - _guards[j].global_position
			_guards[j].rotation.y = atan2(-dir.x, -dir.z)
			_guards[j].pitch = clampf(atan2(dir.y, Vector2(dir.x, dir.z).length()), -0.75, 0.75)
		var status := str(enemies[j]) + (" +" if _linked(j) else "")
		if aiming:
			var deadline := maxi(0, _shoot_at[j] - net.tick) / float(Wire.TICK_RATE)
			status = "%s %.1f" % ["YOU" if _marked[j] == mine else "ALLY", deadline]
		_markers[j].text = "%s  %s" % [Guard.LABEL[duty], status]
		_markers[j].modulate = Color("ff6644") if _marked[j] == mine else Color("ffcf8e")
	var note := "PARTNER  %d HP" % hp[1-mine]
	if reload_at[mine] > net.tick:
		note = "RELOADING"
	if Time.get_ticks_msec() < _hit_until:
		note = _feedback
	if ready_at == 0:
		note = "WAITING FOR PARTNER"
	elif net.tick < ready_at:
		note = "READY  %d" % ceili((ready_at - net.tick) / float(Wire.TICK_RATE))
	elif hp[mine] == 0:
		note = "RESPAWN  %d" % maxi(0, ceili((_revive_at[mine] - net.tick) / float(Wire.TICK_RATE)))
	if winner >= 0:
		note = ("VICTORY" if winner == 0 else "DEFEAT") + "   ·   ESC TO LEAVE"
	_view.visible = hp[mine] > 0
	_label.text = "WAVE  %d / %d    ·    %d LEFT    ·    %d KILLS\n%s" % [wave, WAVES, remaining, score[0]+score[1], note]

	if net.endless_coop and not route.is_empty():
		if winner < 0 and hp[mine] > 0:
			if remaining == 0:
				var pos: Vector3 = players[mine].global_position
				note = "REGROUP TOGETHER   A  %d m   /   B  %d m" % [roundi(pos.distance_to(route.exit)), roundi(pos.distance_to(route.alt_exit))]
				if is_instance_valid(remote) and (pos.distance_to(route.exit) <= 3.75 or pos.distance_to(route.alt_exit) <= (3.75 if route.get("fork",false) else 1.2)):
					note = "HOLD THIS EXIT   /   PARTNER %d m AWAY" % roundi(pos.distance_to(remote.global_position))
			elif net.tick < ready_at and wave > 1:
				note += "   ·   " + ("SUPPLIES +25 HP / +12 ROUNDS" if (wave - 1) % 3 == 0 else "+6 ROUNDS")
			elif ammo.max() == 0 and reserve.max() == 0:
				note = "EMERGENCY AMMO INBOUND"
		if Push.active(_route_key):
			note = "%s   %s   ·   %s" % [_route_key.to_upper(), push.label(net.tick), note]
		_label.text = "HALL %d   /   %s    ·    %d LEFT    ·    %d TEAM PTS\n%s" % [wave, String(route.id).replace("_", " ").to_upper(), remaining, team_points, note]
