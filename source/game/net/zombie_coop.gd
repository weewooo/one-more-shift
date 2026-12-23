extends "res://game/net/duel.gd"
## Zombie co-op for two. The host owns the match (survival_match.gd), both guns, damage and the horde. The guest predicts
## its own movement and mirrors validated snapshots. This node is the `crew` of the match on both peers.
const Match := preload("res://game/modes/survival_match.gd")
const Rules := preload("res://game/modes/survival_rules.gd")
const Maps := preload("res://game/modes/survival_maps.gd")
const Solo := preload("res://game/modes/survival_solo.gd")
const PartnerTag := preload("res://game/ui/partner_tag.gd")
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const Hud := preload("res://game/ui/survival_hud.gd")
const IDS: Array[StringName] = [&"pistol", &"smg", &"ar", &"carbine", &"dmr", &"pump", &"lmg", &"revolver", &"sniper", &"kiln_arc", &"kiln_scatter",
	&"midge", &"splitter", &"ridgeback", &"tacker"]
const SNAP := 6
const HURT := 7
const UP := 8
const SHOP := 9
const KICK := 10
const THROW := 11
const INTERVAL := Wire.TICK_RATE / 10
const REGEN_WAIT := 5 * Wire.TICK_RATE
var reserve := [36, 36]
var weapon_ids := [0, 0]
var tiers := [0, 0]
var active_slot := [0, 0]
var spare: Array[WeaponDef] = [null, null]
var spare_mag := [0, 0]
var spare_reserve := [0, 0]
var mods: Array[RunModifiers] = [RunModifiers.new(), RunModifiers.new()]
var _swap_at := [0, 0]
var _hurt_at := [0, 0]
var _heal := [0.0, 0.0]
var _kick_at := [0, 0]
var _throw_at := [0, 0]
var _aims: Array[Vector3] = [Vector3.FORWARD, Vector3.FORWARD]
var _down_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _motion: Array[MovementTuning] = [null, null]
var match_state: Node                ## zombie_match.gd
var game: Match
var horde: Node
var room: Node3D
var _guns: Array[WeaponDef] = [null, null]
var _sequence := 0
var _task := -1                      ## worker task that builds the map
var _built: Node3D
var _cover: CanvasLayer              ## loading picture while the map builds
var _early: Array[PackedByteArray] = []   ## packets that arrive before the map stands
var _next_sync := 0
var _shown: WeaponDef
var _shot_burst := 0
var _last_trigger := 0
var wave: int:
	get: return game.wave if game != null else 0
var points: Array[int]:
	get: return game.points if game != null else ([] as Array[int])

func start(network: Node) -> void:
	super.start(network)
	process_priority = -10
	CombatRules.use(self, Rules.combat())
	# Building the depot takes seconds. On this thread it would silence the connection until the partner drops out.
	ChunkMats.warm()
	ChunkLvl.warm_hazards()
	var path := Maps.path_for(get_tree())
	_task = WorkerThreadPool.add_task(func() -> void: _built = Maps.build(path), true, "zombie map")
	_label.text = "PREPARING THE DEPOT"
	_hold(true)
	_cover = preload("res://game/ui/shift_loading.gd").cover(self, "zombie")

## Until the map stands this peer has no floor under the spawn point: no fall checks, and the host waits for the guest.
func _hold(on: bool) -> void:
	for guard in _room.get_children():
		if guard is FallGuard:   # attached late, so this runs every frame while the map builds
			guard.set_physics_process(not on)
	if mine == 1 and net.player_net != null:
		net.player_net.source.waiting = on
		net.player_net.source.ready = not on

func _begin() -> void:
	_hold(false)
	# Replace the training geometry before either player can send a shot.
	for child in _room.get_children():
		if child is WorldEnvironment or child is DirectionalLight3D:
			continue
		_room.remove_child(child)
		child.queue_free()
	room = _built
	_built = null
	_room.add_child(room)
	if room.has_method(&"build_dynamic"):
		room.build_dynamic()
	for i in 2:
		_guns[i] = Kiln.stock(IDS[0])
		ammo[i] = gun(i).mag_size
		reserve[i] = gun(i).reserve_max
		if is_instance_valid(players[i]):
			_motion[i] = players[i].locomotion.tuning
	horde = (load("res://game/net/zombie_horde.gd") as GDScript).new()
	add_child(horde)
	game = Match.new()
	game.name = "ZombieMatch"
	game.host = mine == 0
	_room.add_child(game)
	horde.setup(self, room)
	game.setup(self, room, net.session.seed)
	match_state = (load("res://game/net/zombie_match.gd") as GDScript).new()
	add_child(match_state)
	match_state.setup(self, game)
	for i in 2:
		_respawn(i)
	FallGuard.add_clip_box(room, room.bounds.grow(0.5))
	for guard in _room.find_children("FallGuard*", "FallGuard", true, false):
		guard.enter_room(room.bounds, players[mine].global_position)   # never back to the training hall
	if DisplayServer.get_name() != "headless":
		var layer := CanvasLayer.new()
		layer.layer = 3
		add_child(layer)
		var overlay := Hud.new()
		overlay.game = game
		overlay.seat = mine
		layer.add_child(overlay)
	_refresh()
	for data in _early:
		receive(data)
	_early.clear()
	if _cover != null:
		for i in 2:   # the first frames compile and upload, nobody has to watch that
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
		_cover.queue_free()
		_cover = null

func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		if is_instance_valid(_built):
			_built.free()
	for i in 2:
		if is_instance_valid(players[i]) and _motion[i] != null:
			players[i].locomotion.tuning = _motion[i]
	super._exit_tree()

func _respawn(i: int) -> void:
	var p := players[i]
	if not is_instance_valid(p):
		return
	p.reset_traversal()
	p.velocity = Vector3.ZERO
	p.global_position = room.to_global(room.layout().spawns[i]) + Vector3.UP * 0.1
	p.camera_rig.net_offset = Vector3.ZERO
	p.camera_rig.sync_aim(p.global_position + Vector3.UP * p.locomotion.eye_height, 0.0, 0.0)
	p.reset_physics_interpolation()
	if mine == 1 and net.player_net != null:
		net.player_net.hist.clear()
		net.player_net.latest = null

func gun(i: int) -> WeaponDef:
	return _guns[i]

static func _build_gun(id: int, tier: int) -> WeaponDef:
	if id < 0 or id >= IDS.size() or tier < 0 or tier >= Kiln.COST.size():
		return null
	var weapon := Kiln.stock(IDS[id])
	for index in tier:
		weapon = Kiln.upgrade(weapon)
	return weapon

func _stow(i: int) -> void:
	spare[i] = gun(i)
	spare_mag[i] = ammo[i]
	spare_reserve[i] = reserve[i]
	active_slot[i] = 1 - active_slot[i]

func _swap(i: int, cmd: InputCmd, now: int) -> bool:
	if not cmd.live or spare[i] == null or now < _swap_at[i]:
		return false
	var requested: bool = cmd.slot == 2 - active_slot[i] or cmd.pressed(InputCmd.B.SWAP_NEXT) or cmd.pressed(InputCmd.B.SWAP_PREV)
	if not requested:
		return false
	var previous := spare[i]
	var loaded: int = spare_mag[i]
	var stock: int = spare_reserve[i]
	_stow(i)
	_guns[i] = previous
	weapon_ids[i] = IDS.find(previous.id)
	tiers[i] = Kiln.tier(previous)
	ammo[i] = loaded
	reserve[i] = stock
	reload_at[i] = 0
	_swap_at[i] = now + 30
	next_fire[i] = maxi(next_fire[i], _swap_at[i])
	match_state.game.release(i)
	return true

func equip(i: int, id: StringName) -> bool:
	if mine != 0 or i not in [0, 1] or hp[i] <= 0 or id not in IDS or tier_of(i, id) >= 0:
		return false
	var weapon := _build_gun(IDS.find(id), 0)
	if weapon == null:
		return false
	if spare[i] == null:
		_stow(i)
	_install(i, weapon)
	return true

func _install(i: int, weapon: WeaponDef) -> void:
	_guns[i] = weapon
	tiers[i] = Kiln.tier(weapon)
	weapon_ids[i] = IDS.find(weapon.id)
	ammo[i] = weapon.mag_size
	reserve[i] = weapon.reserve_max
	reload_at[i] = 0
	_swap_at[i] = net.tick + 30
	next_fire[i] = maxi(next_fire[i], _swap_at[i])

# ---- crew interface of survival_match.gd ----------------------------------------------------------------------------
func seats() -> int:
	return 2

func body(i: int) -> Node3D:
	if is_instance_valid(players[i]):
		return players[i]
	for slot: NetSlot in net.slots.values():
		if not slot.is_local and is_instance_valid(slot.remote):
			return slot.remote
	return null

func active(i: int) -> bool:
	return hp[i] > 0 and body(i) != null and not game.down[i]

func eye(i: int) -> Vector3:
	var p := body(i)
	return p.global_position + Vector3.UP * (p.locomotion.eye_height if p is Player else 1.6)

func aim(i: int) -> Vector3:
	if i == mine and is_instance_valid(players[i]):
		return -Basis.from_euler(Vector3(players[i].camera_rig.pitch, players[i].camera_rig.yaw, 0.0)).z
	return _aims[i]

func current(i: int) -> WeaponDef:
	return gun(i)

func tier_of(i: int, id: StringName) -> int:
	if gun(i).id == id:
		return tiers[i]
	return Kiln.tier(spare[i]) if spare[i] != null and spare[i].id == id else -1

func needs_ammo(i: int, id: StringName) -> bool:
	if gun(i).id == id:
		return reserve[i] < gun(i).reserve_max or ammo[i] < gun(i).mag_size
	return spare[i] != null and spare[i].id == id and spare_reserve[i] < spare[i].reserve_max

func give(i: int, id: StringName) -> void:
	equip(i, id)

func refill(i: int, id: StringName) -> void:
	if gun(i).id == id:
		reserve[i] = gun(i).reserve_max
		if reload_at[i] == 0:
			ammo[i] = gun(i).mag_size
	elif spare[i] != null:
		spare_reserve[i] = spare[i].reserve_max

func refill_all() -> void:
	for i in 2:
		reserve[i] = gun(i).reserve_max
		if spare[i] != null:
			spare_reserve[i] = spare[i].reserve_max

func upgrade(i: int, tier: int) -> bool:
	if mine != 0 or hp[i] <= 0 or tier != tiers[i] + 1 or tier >= Kiln.COST.size():
		return false
	_install(i, Kiln.upgrade(gun(i)))
	return true

func max_hp(i: int) -> int:
	return HP + (roundi(Rules.TUNE.health_bonus) if game != null and game.has_perk(i, &"bulwark") else 0)

func perks_changed(i: int) -> void:
	Solo.apply_perks(mods[i], game.perks[i])
	if is_instance_valid(players[i]) and _motion[i] != null:
		var t := Solo.motion_for(_motion[i], game.perks[i])
		players[i].locomotion.tuning = t
	if mine == 0 and hp[i] > 0:
		hp[i] = max_hp(i) if game.has_perk(i, &"bulwark") else mini(hp[i], max_hp(i))

func raise(i: int, health: float, lost: bool) -> void:
	_pin(i)
	hp[i] = roundi(health)
	_hurt_at[i] = net.tick
	if lost:
		# Bled out: back with the starting sidearm.
		spare[i] = null
		spare_mag[i] = 0
		spare_reserve[i] = 0
		active_slot[i] = 0
		_install(i, _build_gun(0, 0))
	_send(UP, i)

func move_back(i: int, at: Vector3) -> void:
	var p := players[i]
	p.reset_traversal()
	p.velocity = Vector3.ZERO
	p.global_position = at
	p.reset_physics_interpolation()

func hurt(i: int, amount: float, _at: Vector3) -> void:
	damage(i, roundi(amount))

func units() -> Array:
	return horde.units

func kind_of(unit: Node3D) -> int:
	return unit.kind

func health_share(unit: Node3D) -> float:
	return clampf(float(unit.health) / maxf(1.0, unit.config.max_health), 0.05, 1.0)

func probe(unit: Node3D) -> Dictionary:
	return {"busy": false, "entering": unit.entering(), "attacking": unit.windup > 0.0 or unit.shove_left > 0.0, "at": unit.global_position}

func spawn(kind: int, entry: Dictionary, share: float, pace: int) -> Node3D:
	return horde.arrive(kind, entry, share, pace)

func reenter(unit: Node3D, entry: Dictionary) -> void:
	horde.enter(unit, entry)

func recall(unit: Node3D) -> void:
	horde.units.erase(unit)
	unit.queue_free()

func slay(unit: Node3D, seat: int, how: StringName) -> void:
	horde.slay(unit, seat, how)

# ---- host simulation ------------------------------------------------------------------------------------------------
func damage(i: int, amount: int) -> void:
	if mine != 0 or winner >= 0 or i not in [0, 1] or hp[i] <= 0 or amount <= 0:
		return
	hp[i] = maxi(0, hp[i] - amount)
	_hurt_at[i] = net.tick
	if hp[i] == 0:
		_down_at[i] = players[i].global_position
		reload_at[i] = 0
		if not game.fell(i):
			winner = 1
		_pin(i)
	_send(HURT, i)

func _pin(i: int) -> void:
	var p := players[i]
	if is_instance_valid(p):
		p.reset_traversal()
		p.global_position = _down_at[i]
		p.velocity = Vector3.ZERO

func _physics_process(dt: float) -> void:
	if mine == 1 and game != null:
		if hp[mine] == 0:
			_pin(mine)
		game.tick(dt)

func command(player: Node, cmd: InputCmd) -> void:
	if mine != 0 or winner >= 0 or not net.is_host() or game == null:
		return
	var i := players.find(player)
	if i < 0 or not is_instance_valid(players[1-i]):
		return
	var now: int = net.tick
	if ready_at == 0:
		if i == 1 and cmd.held(InputCmd.B.READY):
			ready_at = now
			_next_sync = now + INTERVAL
			_send(Event.START, 0)
		return
	_aims[i] = -Basis.from_euler(Vector3(cmd.pitch, cmd.yaw, 0.0)).z
	if i == 0:
		game.tick(1.0 / Wire.TICK_RATE)
		horde.tick(1.0 / Wire.TICK_RATE)
		if winner >= 0:
			return
		if now >= _next_sync:
			_next_sync = now + INTERVAL
			_send(SNAP, 0)
	if hp[i] <= 0:
		_pin(i)
		return
	if player.global_position.y < room.bounds.position.y - 1.0:
		_respawn(i)
		_send(SNAP, i)
		return
	_regenerate(i, now)
	if _swap(i, cmd, now):
		_send(SHOP, i)
		return
	var previous := gun(i)
	var wallet: int = points[i]
	var held := cmd.live and cmd.held(InputCmd.B.PICKUP)
	game.use(i, eye(i), _aims[i], held, cmd.live and cmd.pressed(InputCmd.B.PICKUP), 1.0 / Wire.TICK_RATE)
	if previous != gun(i) or wallet > points[i]:
		_send(SHOP, i)
		return
	if held and game.focus[i] == Match.REVIVE:
		return
	if cmd.live and cmd.pressed(InputCmd.B.KICK) and now >= _kick_at[i]:
		_kick_at[i] = now + roundi(Rules.kick_pause(game.perks[i]) * Wire.TICK_RATE)
		horde.kick(i, eye(i), _aims[i], mods[i])
		_send(KICK, i)
		return
	if cmd.live and cmd.pressed(InputCmd.B.GRENADE) and now >= _throw_at[i] and game.has_grenade(i, true):
		_throw_at[i] = now + Wire.TICK_RATE
		match_state.throw_grenade(i, eye(i) + _aims[i] * 0.45, _aims[i] * 15.0 + Vector3.UP * 3.2)
		_send(THROW, i)
		return
	var weapon := gun(i)
	if reload_at[i] > 0 and now >= reload_at[i]:
		var rounds := mini(reserve[i], weapon.mag_size - ammo[i])
		ammo[i] += rounds
		reserve[i] -= rounds
		reload_at[i] = 0
		_send(Event.LOADED, i)
	if not cmd.live or reload_at[i] > 0:
		return
	if ammo[i] < weapon.mag_size and reserve[i] > 0 and (ammo[i] == 0 or cmd.pressed(InputCmd.B.RELOAD)):
		var seconds := weapon.reload_time + (weapon.reload_empty_extra if ammo[i] == 0 else 0.0)
		reload_at[i] = now + roundi(seconds * Wire.TICK_RATE / mods[i].reload_speed_mult)
		_send(Event.RELOAD, i)
		return
	if ammo[i] <= 0 or now < next_fire[i] or not (cmd.pressed(InputCmd.B.FIRE) or (weapon.auto and cmd.held(InputCmd.B.FIRE))):
		return
	ammo[i] -= 1
	next_fire[i] = now + maxi(1, roundi(weapon.fire_interval * Wire.TICK_RATE / mods[i].fire_rate_mult))
	var hit: int = horde.fire(i, cmd, weapon)
	_send(Event.POINT if hit == 2 else Event.HIT if hit == 1 else Event.FIRE, i)

func _regenerate(i: int, now: int) -> void:
	if hp[i] >= max_hp(i) or now - _hurt_at[i] < REGEN_WAIT:
		_heal[i] = 0.0
		return
	_heal[i] += 16.0 / Wire.TICK_RATE
	if _heal[i] >= 1.0:
		_heal[i] -= 1.0
		hp[i] += 1

# ---- wire -----------------------------------------------------------------------------------------------------------
func _send(event: int, actor: int) -> void:
	_sequence += 1
	var w := Wire.Writer.new().u32(_sequence).u8(event).u8(actor).u32(ready_at).u8(winner + 1)
	for i in 2:
		w.u8(hp[i]).u32(score[i]).u8(weapon_ids[i]).u8(tiers[i])
		w.u16(ammo[i]).u16(reserve[i]).u32(reload_at[i]).vec3(_down_at[i])
		var second := spare[i]
		w.u8(active_slot[i]).u8(IDS.find(second.id) + 1 if second else 0).u8(Kiln.tier(second))
		w.u16(spare_mag[i]).u16(spare_reserve[i])
	for component: Node in [match_state, horde]:
		var payload := Wire.Writer.new()
		component.write(payload)
		w.blob(payload.data())
	if w.size() > 4095:
		net.call_deferred("_end", "Zombie session state exceeded its network limit.")
		return
	state_ready.emit(w.data())
	_present(event, actor)

func receive(data: PackedByteArray) -> void:
	if game == null:
		if _early.size() < 1200:
			_early.append(data)
		return
	if mine != 1 or winner >= 0 or data.size() < 90 or data.size() > 4095:
		return
	var r := Wire.Reader.new(data)
	var seq := r.u32()
	var event := r.u8()
	var actor := r.u8()
	var ready_tick := r.u32()
	var outcome := r.u8() - 1
	if seq != _sequence + 1 or event > THROW or actor > 1 or ready_tick < ready_at or outcome not in [-1, 1]:
		return
	if (event == Event.START) != (_sequence == 0):
		return
	var rows := []
	for i in 2:
		var row := {"health": r.u8(), "kills": r.u32(), "id": r.u8(), "tier": r.u8(), "loaded": r.u16(), "spare": r.u16(), "reload": r.u32()}
		row.anchor = r.vec3()
		if not row.anchor.is_finite() or row.anchor.length_squared() > 40000:
			return
		var weapon := gun(i) if row.id == weapon_ids[i] and row.tier == tiers[i] else _build_gun(row.id, row.tier)
		if r.bad or weapon == null or row.health > HP + Rules.TUNE.health_bonus or row.loaded > weapon.mag_size or row.spare > weapon.reserve_max or row.kills < score[i]:
			return
		row.slot = r.u8()
		var second_id := r.u8() - 1
		var second_tier := r.u8()
		row.second_mag = r.u16()
		row.second_reserve = r.u16()
		if r.bad or row.slot > 1 or second_id == row.id:
			return
		var second: WeaponDef
		if second_id == -1:
			if row.slot != 0 or second_tier != 0 or row.second_mag != 0 or row.second_reserve != 0:
				return
		else:
			second = spare[i]
			if second == null or IDS.find(second.id) != second_id or Kiln.tier(second) != second_tier:
				second = _build_gun(second_id, second_tier)
			if second == null or row.second_mag > second.mag_size or row.second_reserve > second.reserve_max:
				return
		row.second = second
		row.gun = weapon
		rows.append(row)
	var payloads := [r.blob(), r.blob()]
	if r.bad or r.left() != 0:
		return
	for i in 2:
		var row: Dictionary = rows[i]
		hp[i] = row.health
		score[i] = row.kills
		weapon_ids[i] = row.id
		tiers[i] = row.tier
		active_slot[i] = row.slot
		spare[i] = row.second
		spare_mag[i] = row.second_mag
		spare_reserve[i] = row.second_reserve
		_guns[i] = row.gun
		ammo[i] = row.loaded
		reserve[i] = row.spare
		reload_at[i] = row.reload
		_down_at[i] = row.anchor
	_sequence = seq
	ready_at = ready_tick
	winner = outcome
	var components := [match_state, horde]
	for i in 2:
		var piece := Wire.Reader.new(payloads[i])
		if not components[i].read(piece) or piece.bad or piece.left() != 0:
			net.call_deferred("_end", "Invalid Zombie session state. Rejoin with a new invite.")
			return
	_present(event, actor)

# ---- presentation ---------------------------------------------------------------------------------------------------
func _refresh() -> void:
	var weapon := gun(mine)
	if weapon != _shown:
		_shown = weapon
		_shot_burst = 0
		_view.hide()
		_view.queue_free()
		# Use the same receiver and forge trim as solo. Only the view
		# factory needs the flag; the stock inventory remains disabled.
		var holder := players[mine].weapon_holder as WeaponHolder
		var previous := holder._survival
		holder._survival = true
		_view = holder._make_view(weapon, true)
		holder._survival = previous
		_view.process_mode = Node.PROCESS_MODE_PAUSABLE
		_view.start_draw()
		_events.weapon_changed.emit(weapon)
		_events.loadout_changed.emit(weapon, spare[mine])
	_events.health_changed.emit(float(hp[mine]), float(max_hp(mine)))
	_events.ammo_changed.emit(ammo[mine], reserve[mine])
	for slot: NetSlot in net.slots.values():
		if slot.is_local:
			continue
		var body: Node3D = slot.sim.body if mine == 0 else slot.remote.body
		if is_instance_valid(body):
			body.set_partner_health(hp[1-mine])
			body.equip_coop(gun(1-mine).id)

# Network play bypasses WeaponHolder._shoot. Reproduce the local kick only
# when the host confirms a shot, after it has consumed the aiming command.
func _kick_view(weapon: WeaponDef) -> void:
	var rig := players[mine].camera_rig as CameraRig
	var now := Time.get_ticks_msec()
	if now - _last_trigger > 1000.0 * (weapon.fire_interval + WeaponHolder.BURST_RESET):
		_shot_burst = 0
	var ads_scale := weapon.recoil_ads_mult if rig.ads else 1.0
	var recoil := weapon.recoil_for(_shot_burst, rig.ads)
	var yaw := weapon.feel.shot_noise(_shot_burst, 6) * weapon.recoil_yaw * ads_scale
	var motion := float(get_node("/root/GameSettings").get_value(&"motion_scale"))
	rig.punch(weapon.feel, _shot_burst, ads_scale * motion)
	rig.kick(recoil.x, recoil.y + yaw, weapon.recoil_recovery)
	_shot_burst += 1
	_last_trigger = now

func _present(event: int, actor: int) -> void:
	if event == UP and actor == mine:
		_pin(actor)
		if mine == 1 and net.player_net != null:
			net.player_net.hist.clear()
			net.player_net.latest = null
	_refresh()
	if event in [Event.FIRE, Event.HIT, Event.POINT]:
		var weapon := gun(actor)
		var clip := StringName("%s_shot" % weapon.sound)
		if actor == mine:
			_kick_view(weapon)
			_view.on_fire(mods[mine].fire_rate_mult)
			Sfx.play(clip, 0.04, weapon.shot_db)
		else:
			_sound_at_partner(clip, -5.0)
	elif event == KICK:
		if actor == mine:
			players[mine].kick.leg.play()
			Sfx.play_or(&"kick_whoosh", &"jump", 0.1, 2.0)
		else:
			_sound_at_partner(&"kick_whoosh", -4.0)
	elif event == THROW and actor == mine:
		_events.grenade_thrown.emit()
	elif event == HURT and actor == mine:
		_events.player_damaged.emit(float(horde.last_claw), {"source": "enemy", "point": horde.nearest_to(players[mine].global_position)})

## The partner tag draws name, timer, prompt and progress in one marker.
func _mark_partner(figure: Node3D) -> void:
	var tag := PartnerTag.of(figure)
	if tag == null:
		return
	var other := 1 - mine
	tag.away = game.gone[other]
	if not game.down[other]:
		tag.set_health(hp[other], max_hp(other))
		return
	var near: bool = game.focus[mine] == Match.REVIVE
	tag.set_down(game.bleed[other], Rules.TUNE.bleed_seconds, game.revive[other], Keybinds.prompt(&"weapon_pickup") if near else "")

func _sound_at_partner(clip: StringName, db: float) -> void:
	var shooter := body(1 - mine)
	if is_instance_valid(shooter):
		Sfx.play_at(shooter, shooter.global_position + Vector3.UP * 1.45, clip, &"", 0.04, db)

func _process(dt: float) -> void:
	if _task >= 0:
		_hold(true)
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_begin()
	if not is_instance_valid(players[mine]) or not is_instance_valid(_view) or game == null:
		return
	var p := players[mine]
	var weapon := gun(mine)
	var ads: bool = p.cmd.held(InputCmd.B.ADS)
	p.camera_rig.set_ads(ads, weapon.ads_fov() if ads else 1.0)
	var left := maxi(0, reload_at[mine] - net.tick)
	var span := weapon.reload_time * Wire.TICK_RATE / mods[mine].reload_speed_mult
	var progress := clampf(1.0 - left / span, 0.0, 1.0) if left > 0 else 0.0
	_view.update_view(dt, Vector2(p.velocity.x, p.velocity.z).length(), p.is_on_floor(), ads, progress, left > 0)
	for slot: NetSlot in net.slots.values():
		if not slot.is_local:
			var figure: Node3D = slot.sim.body if mine == 0 else slot.remote.body
			if is_instance_valid(figure):
				figure.fallen = hp[1-mine] == 0
				_mark_partner(figure)
	var note := ""
	if ready_at == 0:
		note = "WAITING FOR PARTNER"
	elif winner >= 0:
		note = "TEAM DOWN   /   ROUND %d   /   %d KILLS\nESC TO LEAVE" % [wave, score[0] + score[1]]
	elif game.gone[1-mine]:
		note = "PARTNER BACK NEXT ROUND"
	_label.text = note
