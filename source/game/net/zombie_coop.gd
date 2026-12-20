extends "res://game/net/duel.gd"
## Host-only combat and economy. The guest predicts locomotion, then presents
## validated snapshots of the same room, locks, boards, weapons and infected.
const Wave := preload("res://game/modes/survival_wave.gd")
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const Compound := preload("res://game/world/survival_compound.gd")
const IDS: Array[StringName] = [&"pistol", &"smg", &"ar", &"carbine", &"dmr", &"pump", &"lmg", &"revolver", &"sniper", &"kiln_arc", &"kiln_scatter"]
const SNAP := 6
const HURT := 7
const UP := 8
const SHOP := 9
const INTERVAL := Wire.TICK_RATE / 10
var wave := 1
var points := [Wave.TUNE.wallet, Wave.TUNE.wallet]
var _dry := [0, 0]
var _next_supply := [0, 0]
var reserve := [36, 36]
var weapon_ids := [0, 0]
var tiers := [0, 0]
var active_slot := [0, 0]
var spare: Array[WeaponDef] = [null, null]
var spare_mag := [0, 0]
var spare_reserve := [0, 0]
var _swap_at := [0, 0]
var shop: Node
var horde: Node
var boards: Node
var room: Node3D
var _guns: Array[WeaponDef] = [null, null]
var _unlocked := [{}, {}]
const HELP_TICKS := 5 * Wire.TICK_RATE / 2
const HELP_RANGE := 2.5
var _revive := [0, 0]
var _held_at := [-1, -1]
var _down_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _sequence := 0
var _next_sync := 0
var _shown: WeaponDef
var _shot_burst := 0
var _last_trigger := 0
var _announced := 0

func start(network: Node) -> void:
	super.start(network)
	# Replace the training geometry before either player can send a shot.
	for child in _room.get_children():
		if child is WorldEnvironment or child is DirectionalLight3D:
			continue
		_room.remove_child(child)
		child.queue_free()
	var def := Compound.definition()
	ChunkLibrary.bake_nav(def)
	var nav := NavigationRegion3D.new()
	nav.name = "Nav"
	nav.navigation_mesh = def.nav_mesh
	room = (load(Compound.PATH) as PackedScene).instantiate() as Node3D
	room.add_child(nav)
	(room as ChunkBase).build_static()
	_room.add_child(room)
	(room as ChunkBase).build_dynamic()
	for i in 2:
		_guns[i] = Kiln.stock(IDS[0])
		ammo[i] = gun(i).mag_size
		reserve[i] = gun(i).reserve_max
		_respawn(i)
	shop = _component("res://game/net/zombie_shop.gd")
	boards = _component("res://game/net/zombie_boards.gd")
	horde = _component("res://game/net/zombie_horde.gd")
	FallGuard.add_clip_box(room, room.bounds.merge(shop.shop.bounds).grow(0.5))
	_refresh()

func _component(path: String) -> Node:
	var component := (load(path) as GDScript).new() as Node
	add_child(component)
	component.setup(self, room)
	return component

func _respawn(i: int) -> void:
	var p := players[i]
	if not is_instance_valid(p):
		return
	p.reset_traversal()
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(-1 if i == 0 else 1, 0.2, -2)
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

func owns(i: int, id: StringName) -> bool:
	return gun(i).id == id or (spare[i] != null and spare[i].id == id)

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
	shop.command(i, null)
	boards.command(i, null)
	return true

func equip(i: int, id: StringName) -> bool:
	if mine != 0 or i not in [0, 1] or hp[i] <= 0 or id not in IDS:
		return false
	if spare[i] != null and spare[i].id == id:
		return false
	var tier := int(_unlocked[i].get(id, 0))
	var weapon := _build_gun(IDS.find(id), tier)
	if weapon == null:
		return false
	if spare[i] == null and id != gun(i).id:
		_stow(i)
	_guns[i] = weapon
	tiers[i] = tier
	weapon_ids[i] = IDS.find(id)
	ammo[i] = weapon.mag_size
	reserve[i] = weapon.reserve_max
	reload_at[i] = 0
	_swap_at[i] = net.tick + 30
	next_fire[i] = maxi(next_fire[i], _swap_at[i])
	return true

func upgrade(i: int, tier: int) -> bool:
	if mine != 0 or i not in [0, 1] or hp[i] <= 0 or tier != tiers[i] + 1 or tier >= Kiln.COST.size():
		return false
	_unlocked[i][gun(i).id] = tier
	return equip(i, gun(i).id)

func max_ammo() -> void:
	if mine != 0 or winner >= 0:
		return
	for i in 2:
		reserve[i] = gun(i).reserve_max
		if spare[i] != null:
			spare_reserve[i] = spare[i].reserve_max
	_send(SNAP, 0)

func _resupply(i: int, now: int) -> void:
	if ammo[i] > 0 or reserve[i] > 0 or spare_mag[i] > 0 or spare_reserve[i] > 0:
		_dry[i] = 0
	elif _dry[i] == 0:
		_dry[i] = now
	elif now >= _next_supply[i] and now - _dry[i] >= roundi(Wave.TUNE.dry_seconds * Wire.TICK_RATE):
		reserve[i] = clampi(ceili(gun(i).mag_size * Wave.TUNE.rescue_fraction), Wave.TUNE.minimum_rounds, Wave.TUNE.maximum_rounds)
		_next_supply[i] = now + roundi(Wave.TUNE.rescue_interval * Wire.TICK_RATE)
		_dry[i] = 0
		_send(SNAP, i)

func damage(i: int, amount: int) -> void:
	if mine != 0 or winner >= 0 or i not in [0, 1] or hp[i] <= 0 or amount <= 0:
		return
	hp[i] = maxi(0, hp[i] - amount)
	if hp[i] == 0:
		shop.command(i, null)
		boards.command(i, null)
		_revive.fill(0)
		_down_at[i] = players[i].global_position
		_pin(i)
		reload_at[i] = 0
		if hp[1-i] == 0:
			winner = 1
	_send(HURT, i)

func _pin(i: int) -> void:
	var p := players[i]
	if is_instance_valid(p):
		p.reset_traversal()
		p.global_position = _down_at[i]
		p.velocity = Vector3.ZERO

func _near_partner(i: int) -> bool:
	if hp[1-i] > 0 or hp[i] <= 0 or not is_instance_valid(players[i]):
		return false
	var p := players[i]
	var at := _down_at[1-i]
	if p.global_position.distance_squared_to(at) > HELP_RANGE * HELP_RANGE:
		return false
	var eye: Vector3 = p.global_position + Vector3.UP * p.locomotion.eye_height
	var ray := PhysicsRayQueryParameters3D.create(eye, at + Vector3.UP * 0.8, 1)
	ray.hit_from_inside = true
	return p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _assist(i: int, cmd: InputCmd, now: int) -> bool:
	var target := 1-i
	if not cmd.live or not cmd.held(InputCmd.B.PICKUP) or not _near_partner(i):
		_revive[target] = 0
		return false
	shop.command(i, null)
	boards.command(i, null)
	if _held_at[target] == now:
		return true
	if now - _held_at[target] > 2:
		_revive[target] = 0
	_held_at[target] = now
	_revive[target] += 1
	if _revive[target] == HELP_TICKS:
		_pin(target)
		hp[target] = 45
		_revive[target] = 0
		_send(UP, target)
	return true

func _physics_process(_dt: float) -> void:
	if mine == 1 and hp[mine] == 0:
		_pin(mine)

func command(player: Node, cmd: InputCmd) -> void:
	if mine != 0 or winner >= 0 or not net.is_host():
		return
	var i := players.find(player)
	if i < 0 or not is_instance_valid(players[1-i]):
		return
	var now: int = net.tick
	if ready_at == 0:
		if i == 1:
			ready_at = now + READY
			_next_sync = now + INTERVAL
			_send(Event.START, 0)
		return
	if i == 0:
		horde.tick(1.0 / Wire.TICK_RATE)
		if winner >= 0:
			return
		for j in 2:
			if _revive[j] > 0 and now - _held_at[j] > 2:
				_revive[j] = 0
		if now >= _next_sync:
			_next_sync = now + INTERVAL
			_send(SNAP, 0)
	if hp[i] <= 0:
		_pin(i)
		return
	if _assist(i, cmd, now):
		return
	if player.global_position.y < -3.0:
		_respawn(i)
		_send(SNAP, i)
		return
	if _swap(i, cmd, now):
		_send(SHOP, i)
		return
	_resupply(i, now)
	var previous := gun(i)
	var wallet: int = points[i]
	shop.command(i, cmd)
	boards.command(i, cmd)
	if previous != gun(i) or wallet != points[i]:
		_send(SHOP, i)
		return
	var weapon := gun(i)
	if reload_at[i] > 0 and now >= reload_at[i]:
		var rounds := mini(reserve[i], weapon.mag_size - ammo[i])
		ammo[i] += rounds
		reserve[i] -= rounds
		reload_at[i] = 0
		_send(Event.LOADED, i)
	if not cmd.live or reload_at[i] > 0 or now < ready_at:
		return
	if ammo[i] < weapon.mag_size and reserve[i] > 0 and (ammo[i] == 0 or cmd.pressed(InputCmd.B.RELOAD)):
		var seconds := weapon.reload_time + (weapon.reload_empty_extra if ammo[i] == 0 else 0.0)
		reload_at[i] = now + roundi(seconds * Wire.TICK_RATE / horde.mods.reload_speed_mult)
		_send(Event.RELOAD, i)
		return
	if ammo[i] <= 0 or now < next_fire[i] or not (cmd.pressed(InputCmd.B.FIRE) or (weapon.auto and cmd.held(InputCmd.B.FIRE))):
		return
	ammo[i] -= 1
	next_fire[i] = now + maxi(1, roundi(weapon.fire_interval * Wire.TICK_RATE / horde.mods.fire_rate_mult))
	var hit: int = horde.fire(i, cmd, weapon)
	if hit == 2:
		score[i] += 1
	_send(Event.POINT if hit == 2 else Event.HIT if hit == 1 else Event.FIRE, i)

func _send(event: int, actor: int) -> void:
	_sequence += 1
	var w := Wire.Writer.new().u32(_sequence).u8(event).u8(actor).u32(wave).u32(ready_at).u8(winner + 1)
	for i in 2:
		w.u8(hp[i]).u32(score[i]).u32(points[i]).u8(weapon_ids[i]).u8(tiers[i])
		w.u16(ammo[i]).u16(reserve[i]).u32(reload_at[i]).u32(_revive[i]).vec3(_down_at[i])
		var second := spare[i]
		w.u8(active_slot[i]).u8(IDS.find(second.id) + 1 if second else 0).u8(Kiln.tier(second))
		w.u16(spare_mag[i]).u16(spare_reserve[i])
	for component: Node in [shop, boards, horde]:
		var payload := Wire.Writer.new()
		component.write(payload)
		w.blob(payload.data())
	if w.size() > 4095:
		net.call_deferred("_end", "Zombie session state exceeded its network limit.")
		return
	state_ready.emit(w.data())
	_present(event, actor)

func receive(data: PackedByteArray) -> void:
	if mine != 1 or winner >= 0 or data.size() < 105 or data.size() > 4095:
		return
	var r := Wire.Reader.new(data)
	var seq := r.u32()
	var event := r.u8()
	var actor := r.u8()
	var stage := r.u32()
	var ready_tick := r.u32()
	var outcome := r.u8() - 1
	if seq != _sequence + 1 or event > SHOP or actor > 1 or stage < wave or stage > wave + 1 or ready_tick < ready_at or outcome not in [-1, 1]:
		return
	if (event == Event.START) != (_sequence == 0):
		return
	var rows := []
	for i in 2:
		var row := {"health":r.u8(), "kills":r.u32(), "wallet":r.u32(), "id":r.u8(), "tier":r.u8(),
			"loaded":r.u16(), "spare":r.u16(), "reload":r.u32(), "revive":r.u32()}
		var pos := r.vec3()
		if not pos.is_finite() or pos.length_squared() > 40000 or row.revive >= HELP_TICKS or (row.health > 0 and row.revive != 0):
			return
		row.anchor = pos
		var weapon := gun(i) if row.id == weapon_ids[i] and row.tier == tiers[i] else _build_gun(row.id, row.tier)
		if r.bad or weapon == null or row.health > HP or row.loaded > weapon.mag_size or row.spare > weapon.reserve_max or row.kills < score[i]:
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
	var payloads := [r.blob(), r.blob(), r.blob()]
	if r.bad or r.left() != 0 or (outcome == 1) != (rows[0].health == 0 and rows[1].health == 0):
		return
	for i in 2:
		var row: Dictionary = rows[i]
		hp[i] = row.health
		points[i] = row.wallet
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
		_revive[i] = row.revive
		_down_at[i] = row.anchor
	_sequence = seq
	wave = stage
	ready_at = ready_tick
	winner = outcome
	var components := [shop, boards, horde]
	for i in 3:
		var part := Wire.Reader.new(payloads[i])
		if not components[i].read(part) or part.bad or part.left() != 0:
			net.call_deferred("_end", "Invalid Zombie session state. Rejoin with a new invite.")
			return
	_present(event, actor)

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
	_events.health_changed.emit(float(hp[mine]), float(HP))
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
	if _announced != wave:
		_announced = wave
		Sfx.survival_cue(players[mine], players[mine].global_position, &"wave")
	if event in [Event.FIRE, Event.HIT, Event.POINT]:
		var weapon := gun(actor)
		var clip := StringName("%s_shot" % weapon.sound)
		if actor == mine:
			_kick_view(weapon)
			_view.on_fire(horde.mods.fire_rate_mult)
			Sfx.play(clip, 0.04, weapon.shot_db)
			if event != Event.FIRE:
				_hit_until = Time.get_ticks_msec() + 400
				_feedback = "KILL" if event == Event.POINT else "HIT"
		else:
			for slot: NetSlot in net.slots.values():
				if slot.is_local:
					continue
				var shooter: Node3D = slot.player if mine == 0 else slot.remote
				if is_instance_valid(shooter):
					Sfx.play_at(shooter, shooter.global_position + Vector3.UP * 1.45, clip, &"", 0.04, -5.0)
	elif event == HURT and actor == mine:
		_hit_until = Time.get_ticks_msec() + 550
		_feedback = "HIT TAKEN"

func _process(dt: float) -> void:
	if not is_instance_valid(players[mine]) or not is_instance_valid(_view) or not is_instance_valid(horde):
		return
	var p := players[mine]
	var weapon := gun(mine)
	var ads: bool = p.cmd.held(InputCmd.B.ADS)
	p.camera_rig.set_ads(ads, weapon.ads_fov() if ads else 1.0)
	var left := maxi(0, reload_at[mine] - net.tick)
	var progress := clampf(1.0 - left / (weapon.reload_time * Wire.TICK_RATE), 0.0, 1.0) if left > 0 else 0.0
	_view.update_view(dt, Vector2(p.velocity.x, p.velocity.z).length(), p.is_on_floor(), ads, progress, left > 0)
	var note := "PARTNER  %d HP" % hp[1-mine]
	if tiers[mine] > 0:
		note += "    ·    T%d  +%d%% PTS" % [tiers[mine], roundi(tiers[mine] * Wave.TUNE.tier_reward * 100)]
	if horde.boost_left > 0.0:
		note += "    ·    %s  %ds" % [horde.boost_name().to_upper(), ceili(horde.boost_left)]
	if left > 0:
		note = "RELOADING"
	if Time.get_ticks_msec() < _hit_until:
		note = _feedback
	if ready_at == 0:
		note = "WAITING FOR PARTNER"
	elif net.tick < ready_at:
		note = "WAVE STARTS IN %d" % ceili((ready_at - net.tick) / float(Wire.TICK_RATE))
	if hp[1-mine] <= 0:
		note = "PARTNER DOWN   /   MOVE CLOSE AND HOLD [%s]   %d%%" % [Keybinds.prompt(&"weapon_pickup"), int(_revive[1-mine] * 100 / HELP_TICKS)]
	if hp[mine] <= 0:
		note = "DOWN   /   WAIT FOR YOUR PARTNER   %d%%" % int(_revive[mine] * 100 / HELP_TICKS)
	if winner >= 0:
		note = "TEAM DEFEAT   /   ESC TO LEAVE"
	_label.text = "ZOMBIE   /   WAVE %02d    ·    %d LEFT    ·    %d PTS\n%s" % [wave, horde.remaining(), points[mine], note]
