extends "res://game/modes/survival_solo.gd"
## Zombie for two on top of the solo side: seat 0 is the host, seat 1 the guest. The same Rifleman zombies, weapons and
## rules (survival_match.gd). The host runs the match; the guest builds the same map and shows what the host tells:
## zombies come through NetUnits, everything of the match through zombie_mirror.gd.

const Mirror := preload("res://game/net/modes/zombie_mirror.gd")
const GunRack := preload("res://game/net/gun_rack.gd")

var net: Node
var team: Node                       ## NetCrew
var mirror: Node
var guest_mods := RunModifiers.new() ## what the host needs to know about the guest's perks: health and regeneration

func start(run_: Node, player_: Node3D, seed_value: int, wave: int) -> bool:
	net = get_node(^"/root/Net")
	team = net.crew
	if not super.start(run_, player_, seed_value, wave):
		return false
	game.host = net.seat == 0
	player.grenade.supply = _grenade
	mirror = Mirror.new()
	mirror.name = "Mirror"
	add_child(mirror)
	mirror.setup(self, game)
	guest_mods.regen_enabled = true
	guest_mods.regen_rate_mult = Rules.TUNE.health_regen
	team.mods[1] = guest_mods
	team.down_seconds = Rules.TUNE.bleed_seconds
	game.release(0)
	if net.seat == 0:
		net.body_changed.connect(_body_changed)
		_absent(true)
	_spread_out()
	return true

## Counted grenades: each PC takes his own at the throw, the host keeps the count of both.
func _grenade(take: bool) -> bool:
	if not game.has_grenade(net.seat, take):
		return false
	if take and net.seat != 0:
		NetShare.ask(mirror, &"spent", [])
	return true

## Both players start on the first two spawn points.
func _spread_out() -> void:
	var spots: Array = map.layout().spawns
	if net.seat < spots.size():
		player.global_position = map.to_global(spots[net.seat]) + Vector3.UP * 0.1
		player.reset_physics_interpolation()

func _blasted(at: Vector3) -> void:
	if net.seat == 0:
		game.events.ignite(0, at)
	else:
		NetShare.ask(mirror, &"blasted", [at + net.world_offset()])

# --- the second seat comes and goes ------------------------------------------------------------------------------------

func _body_changed(seat: int) -> void:
	if seat != 1:
		return
	var p := team.body(1) as Player
	_absent(p == null)
	if p != null:
		p.health.damageable.damaged.connect(_guest_damaged)
		perks_changed(1)

## An empty seat counts as somebody who is out until the next round, so nothing waits for him.
func _absent(on: bool) -> void:
	if on:
		game.release(1)
		game.down[1] = true
		game.gone[1] = true
	elif game.gone[1]:
		game.down[1] = false
		game.gone[1] = false
		game.bleed[1] = 0.0
	_show_state()

func _show_state() -> void:
	for i in 2:
		team.down[i] = game.down[i] and not game.gone[i]
		team.away[i] = game.gone[i]
		team.bleed[i] = snappedf(maxf(0.0, game.bleed[i]), 0.1)
		team.helped[i] = snappedf(game.revive[i], 0.01)
		team._apply_state(i)

# --- per tick ----------------------------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if game == null or not is_instance_valid(player):
		return
	if net.seat != 0:
		game.tick(dt)
		mirror.advance(dt)
		if Engine.get_physics_frames() % 12 == 0:
			for e: Rifleman in units():
				Special.dress(e, kind_of(e))
		run.mods.update_reload(player.locomotion.is_sliding())
		run.mods.damage_mult = 60.0 if game.one_hit_left > 0.0 else 1.0
		_sync_run()
		return
	for unit in units():
		var id: int = unit.get_instance_id()
		_busy[id] = float(_busy.get(id, 0.0)) + dt if unit.mode != Rifleman.Mode.ALIVE else 0.0
	game.tick(dt)
	for i in 2:
		var p := body(i) as Player
		if p == null:
			continue
		var cmd := InputSource.cmd_of(p)
		game.hurry(i, cmd.live and not p.dead and cmd.held(InputCmd.B.GRAPPLE), dt)
		if p.dead or not cmd.live or (i == 0 and p.weapon_holder.pickup_candidate() != null):
			game.release(i)
		else:
			game.use(i, eye(i), aim(i), cmd.held(InputCmd.B.PICKUP), cmd.pressed(InputCmd.B.PICKUP), dt)
	run.mods.update_reload(player.locomotion.is_sliding())
	run.mods.damage_mult = 60.0 if game.one_hit_left > 0.0 else 1.0
	_drive_zombies()
	_sync_run()
	_show_state()

func _drive_zombies() -> void:
	var list := units()
	if Engine.get_physics_frames() % 30 == 0:
		var at := player.global_position
		var ranked := list.duplicate()
		ranked.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
		for i in ranked.size():
			ranked[i].config.anim_lod_near = 9.0 if i < Rules.TUNE.detailed_zombies else 0.0
	for e: Rifleman in list:
		if e.mode != Rifleman.Mode.ALIVE or not e.ai_enabled:
			continue
		var prey := e._player if e._player != null and is_instance_valid(e._player) and not NetShare.down(e._player) else NetShare.nearest(get_tree(), e.global_position)
		if prey == null:
			e.brain.state = EnemyBrain.State.IDLE
			e.brain.aware = false
			continue
		if e.brain.state in [EnemyBrain.State.IDLE, EnemyBrain.State.SEARCH]:
			e.brain.notify_hurt(prey.global_position, 1.0)
		e.brain.last_known = prey.global_position
		e.brain.since_seen = minf(e.brain.since_seen, 1.0)

func _sync_run() -> void:
	if net.seat != 0 and Rules.boss(game.wave) and not is_instance_valid(boss):
		for e: Rifleman in units():
			if kind_of(e) == Rules.Kind.TYRANT:
				boss = e
	super._sync_run()
	run.points = game.points[net.seat]

# --- crew: zombies ----------------------------------------------------------------------------------------------------

func spawn(kind: int, entry: Dictionary, share: float, pace: int) -> Node3D:
	var e := super.spawn(kind, entry, share, pace)
	if kind == Rules.Kind.TYRANT:
		mirror.watch(shock)
	return e

# --- crew: players -----------------------------------------------------------------------------------------------------

func seats() -> int:
	return 2

func body(i: int) -> Node3D:
	return net.body_of(i)

func active(i: int) -> bool:
	var p := body(i) as Player
	return p != null and not p.dead and not game.down[i]

func eye(i: int) -> Vector3:
	var p := body(i) as Player
	return p.global_position + Vector3.UP * p.locomotion.eye_height

func aim(i: int) -> Vector3:
	var p := body(i) as Player
	if i != net.seat:
		return -Basis.from_euler(Vector3(p.cmd.pitch, p.cmd.yaw, 0.0)).z
	return -Basis.from_euler(Vector3(p.camera_rig.pitch, p.camera_rig.yaw, 0.0)).z

func _guns(i: int) -> WeaponHolder:
	var p := body(i) as Player
	return p.weapon_holder if p != null and not p.weapon_holder.states.is_empty() else null

func current(i: int) -> WeaponDef:
	var h := _guns(i)
	return h.current_def() if h != null else null

func _state_in(i: int, id: StringName) -> WeaponState:
	var h := _guns(i)
	if h != null:
		for s: WeaponState in h.states:
			if s.def.id == id:
				return s
	return null

func tier_of(i: int, id: StringName) -> int:
	var s := _state_in(i, id)
	return Kiln.tier(s.def) if s != null else -1

func needs_ammo(i: int, id: StringName) -> bool:
	var s := _state_in(i, id)
	return s != null and (s.reserve < s.def.reserve_max or s.mag < s.mag_cap())

func give(i: int, id: StringName) -> void:
	var h := _guns(i)
	if h != null:
		h.survival_buy(Kiln.stock(id))

func refill(i: int, id: StringName) -> void:
	if i == 0:
		super.refill(i, id)
	else:
		var s := _state_in(i, id)
		if s != null:
			s.reserve = s.def.reserve_max
			s.mag = s.mag_cap()
			team.hand_over(&"refill_gun", [id])

func refill_all() -> void:
	for i in 2:
		var h := _guns(i)
		if h != null:
			h.grant_max_ammo()

func upgrade(i: int, tier: int) -> bool:
	var h := _guns(i)
	if h == null:
		return false
	var offer: Dictionary = h.survival_upgrade_quote()
	return not offer.is_empty() and int(offer.tier) == tier and h.survival_upgrade()

func perks_changed(i: int) -> void:
	if i == net.seat:
		_own_perks(i)
	elif net.seat == 0:
		apply_perks(guest_mods, game.perks[1])
		var p := body(1) as Player
		if p != null:
			_fit_health(p, guest_mods, i)

func _own_perks(i: int) -> void:
	apply_perks(run.mods, game.perks[i])
	if not NetShare.down(player):
		player.locomotion.tuning = motion_for(_motion, game.perks[i])
	player.kick.tuning.kick_cooldown = Rules.kick_pause(game.perks[i])
	if net.seat == 0:
		_fit_health(player, run.mods, i)
		player.health._publish()

func _fit_health(p: Player, mods: RunModifiers, i: int) -> void:
	var hp: Damageable = p.health.damageable
	hp.max_health = p.health.tuning.max_health + mods.max_health_bonus
	hp.health = hp.max_health if game.has_perk(i, &"bulwark") and not game.down[i] else minf(hp.health, hp.max_health)

func hurt(i: int, amount: float, at: Vector3) -> void:
	var p := body(i) as Player
	if p != null:
		p.health.damageable.take_damage(amount, {"source": "hazard", "point": at})

func _on_player_damaged(_amount: float, _info: Dictionary) -> void:
	if net.seat == 0:
		_fell(0, player)

func _guest_damaged(_amount: float, _info: Dictionary) -> void:
	var p := body(1) as Player
	if p != null:
		_fell(1, p)

func _fell(i: int, p: Player) -> void:
	var hp: Damageable = p.health.damageable
	if game.down[i] or game.phase == Match.Phase.OVER:
		hp.health = maxf(hp.health, 1.0)
		return
	if hp.health > 0.0:
		return
	hp.health = 1.0
	team.downs[i] += 1
	if game.fell(i):
		_push_away(p)
		_show_state()
	else:
		_show_state()
		team.wipe.call_deferred()

func raise(i: int, health: float, lost := false) -> void:
	var p := body(i) as Player
	if p == null:
		return
	p.health.damageable.health = health
	_show_state()
	perks_changed(i)
	if lost:
		if i == 0:
			GunRack.arm(p.weapon_holder, [Kiln.stock(&"pistol")])
		else:
			team.hand_over(&"start_gun", [])
		var mate := body(1 - i) as Player
		if mate != null:
			team.place_seat(i, mate.global_position + net.world_offset())
	_push_away(p)

func move_back(i: int, at: Vector3) -> void:
	team.place_seat(i, at + net.world_offset())

## Clears arm's length around somebody who goes down or gets up.
func _push_away(p: Node3D) -> void:
	for e: Rifleman in units():
		var away := e.global_position - p.global_position
		if away.length() < 4.0 and e.mode == Rifleman.Mode.ALIVE and not e.is_entering_window():
			away.y = 0.0
			e.launch(away.normalized() * 5.5 + Vector3.UP * 2.0, {"source": "revive", "tags": []})

# --- hits and kills ----------------------------------------------------------------------------------------------------

func _seat_in(info: Dictionary) -> int:
	return maxi(0, NetShare.seat_of(info["attacker"])) if info.has("attacker") else 0

func _on_hit(target: Node, info: Dictionary) -> void:
	if net.seat != 0 or not is_instance_valid(target) or not target.is_in_group(&"enemy") or not _is_player_hit(info):
		return
	var seat := _seat_in(info)
	var id := target.get_instance_id() * 2 + seat
	if not info.get("lethal", false) and _last_hit.get(id, -1) != Engine.get_physics_frames():
		_last_hit[id] = Engine.get_physics_frames()
		game.hit(seat, target)
	if info.get("player_grenade", false) and not info.get("lethal", false) and kind_of(target) != Rules.Kind.TYRANT \
			and float(info.get("blast_distance", INF)) <= Rules.TUNE.grenade_legs and info.get("blast_origin") is Vector3:
		_blow_leg_for.call_deferred(target, info.blast_origin, seat)
	if game.one_hit_left > 0.0 and not info.get("lethal", false) and kind_of(target) != Rules.Kind.TYRANT and target.damageable.alive:
		var last := {"source": info.get("source", "melee"), "tags": info.get("tags", []), "point": info.get("point", target.global_position), "dir": info.get("dir", Vector3.UP)}
		if info.has("attacker"):
			last["attacker"] = info["attacker"]
		target.damageable.take_damage.call_deferred(99999.0, last)

## The severed signal knows no shooter: NetUnits marks the body while a hit of the guest is applied.
func _seat_hitting(e: Rifleman) -> int:
	return int(e.get_meta(&"net_hit_seat", 0))

func _blow_leg_for(target: Node, at: Vector3, seat: int) -> void:
	if is_instance_valid(target):
		target.set_meta(&"net_hit_seat", seat)
		_blow_leg(target as Rifleman, at)
		target.remove_meta(&"net_hit_seat")

func _on_killed(target: Node, info: Dictionary) -> void:
	if net.seat != 0 or not target is Rifleman or not target.is_in_group(&"enemy"):
		return
	var e := target as Rifleman
	var how: StringName = info.get("zombie_how", Rules.how_killed(info))
	var at: Vector3 = e.home if e.is_entering_window() or (e.hunt != null and e.hunt.left_outside(e.global_position)) else e.global_position
	var value := game.killed(_seat_in(info), e, how, at)
	run.score += value
	run.total_kills += 1
	run.headshots += int(how == &"head")
	run.assists += int(how in [&"env", &"trap"])
	_busy.erase(e.get_instance_id())
