extends Node
## The players of a match: their figures, health, going down, rescue and coming back. The host decides health for both.
## Modes: crew.bring_back() at the next hall, wave or round. Modes with a rule of their own switch `rescue` off.

const Partner := preload("res://game/net/partner.gd")
const NET_CALLS: Array[StringName] = [&"gear", &"gift", &"hurt", &"threw", &"over", &"place", &"earn", &"push_player", &"self_hurt", &"healed"]
const GunRack := preload("res://game/net/gun_rack.gd")
const GIFTS: Array[StringName] = [&"refill_gun", &"start_gun", &"add_ammo", &"grant_max_ammo", &"survival_buy", &"survival_upgrade"]
const RESCUE_SECONDS := 2.5
const RESCUE_REACH := 2.2
const RESCUE_SHARE := 0.4
const AWAY_SECONDS := 30.0       ## bled out: back at the latest after this time
const CRAWL := 1.4

signal went_down(seat: int)
signal came_back(seat: int)
signal wiped()                   ## host: nobody is left standing

var net: Node
var rescue := true               ## the shared rule below is on
var regenerate := true           ## the guest heals like the host
var down_seconds := 30.0
var others := {}                 ## seat -> Partner
var mods := {}                   ## seat -> RunModifiers of a figure (modes set them), the own ones are in the tree

# --- shared values ---
var hp := [100.0, 100.0]
var hp_max := [100.0, 100.0]
var down := [false, false]
var away := [false, false]
var bleed := [0.0, 0.0]
var helped := [0.0, 0.0]         ## 0..1 how far his rescue is
var ended := false
var dead := [false, false]       ## modes without rescue (duel): lies there until the next round
var kills := [0, 0]
var downs := [0, 0]

var _since := [99.0, 99.0]
var _uses := 0
var _shots := 0
var _kicks := 0
var _fired := -1
var _last_at := Vector3.INF
var _jump := 0
var _report := []
var _next_report := 0
var _tuning := {}                ## player -> his walking numbers before he went down
var _lost := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = -90
	rescue = NetModes.shares_rescue(net.mode)
	NetShare.sync(self, &"crew", [&"hp", &"hp_max", &"down", &"away", &"bleed", &"helped", &"ended", &"dead"], _arrived)
	var me: Player = net.local
	me.health.auto_restart = false
	me.kick.kicked.connect(func(_t: Array) -> void: _kicks += 1)
	if me.grenade.has_signal(&"thrown"):
		me.grenade.thrown.connect(_throwing)
	if net.seat == 0:
		_watch(0, me)
		Events.killed.connect(_count_kill)
	else:
		me.health.set_physics_process(false)      # the host heals
		me.health.damageable.remote = _own_blast

## Guest: the host decides what hurts him, but only this PC knows that his own grenade went off next to him.
func _own_blast(amount: float, info: Dictionary) -> bool:
	var tags: Variant = info.get("tags", [])
	if info.get("source") == "explosion" and tags is Array and tags.has("player_grenade"):
		NetShare.ask(self, &"self_hurt", [amount])
	return false

## Guest: a medkit or the aid after a wave healed him here, the host keeps the number.
func tell_heal(amount: float) -> void:
	NetShare.ask(self, &"healed", [amount])

func healed(amount: float, who: Node) -> void:
	if who is Player and is_finite(amount) and not NetShare.down(who):
		(who as Player).health.damageable.heal(clampf(amount, 0.0, 200.0))

func self_hurt(amount: float, who: Node) -> void:
	if who is Player and is_finite(amount):
		(who as Player).health.damageable.take_damage(clampf(amount, 0.0, 200.0), {"source": "explosion", "tags": ["player_grenade"]})

func body(seat: int) -> Player:
	var p: Partner = others.get(seat)
	return p.player if p != null and is_instance_valid(p.player) else null

func partner() -> Partner:
	return others.get(1 - net.seat)

# --- figures -----------------------------------------------------------------------------------------------------------

func add_body(seat: int, card: Dictionary) -> void:
	if body(seat) != null:
		return
	var p := Partner.make(net, seat, card) as Partner
	others[seat] = p
	var holder := p.player.weapon_holder
	holder.give = hand_over
	if net.seat == 0:
		p.player.collision_layer = 4              # enemies and hazards reach him like the host
		p.player.health.damageable.max_health = hp_max[seat]
		p.player.health.damageable.health = hp[seat]
		_watch(seat, p.player)
	else:
		p.player.collision_layer = 0
		p.player.health.damageable.remote = func(_amount: float, _info: Dictionary) -> bool: return false
	p.player.global_position = net.local.global_position + net.local.global_basis.x * 1.2
	_report = []
	net.body_changed.emit(seat)

func remove_body(seat: int) -> void:
	var p: Partner = others.get(seat)
	if p == null:
		return
	others.erase(seat)
	p.free_all()
	down[seat] = false
	away[seat] = false
	net.body_changed.emit(seat)
	if net.seat == 0 and rescue and down[0]:
		wipe()

func _exit_tree() -> void:
	for p: Partner in others.values():
		p.free_all()
	others.clear()
	var me: Player = net.local
	if is_instance_valid(me):
		me.health.damageable.remote = Callable()

## The line broke: his figure stands still and cannot be hurt until he answers.
func guest_lost(on: bool) -> void:
	_lost = on
	var p := partner()
	if p != null:
		p.frozen = on

# --- poses -------------------------------------------------------------------------------------------------------------

func step(tick: int) -> void:
	var me: Player = net.local
	if not is_instance_valid(me):
		return
	if me.cmd.pressed(InputCmd.B.PICKUP):
		_uses += 1
	if me.weapon_holder.shots_fired != _fired:
		_shots += maxi(0, me.weapon_holder.shots_fired - _fired) if _fired >= 0 else 0
		_fired = me.weapon_holder.shots_fired
	var at: Vector3 = me.global_position + net.world_offset()
	if _last_at.is_finite() and at.distance_to(_last_at) > 1.5 + me.velocity.length() * 0.05:
		_jump = NetRules.POSE_EVERY * 3
	_last_at = at
	_jump = maxi(0, _jump - 1)
	if tick % NetRules.POSE_EVERY == 0:
		net.send_fast(NetPose.write(net.time(), me, net.world_offset(), _jump > 0, _uses & 0xFF, _shots & 0xFF, _kicks & 0xFF))
	if tick >= _next_report:
		_next_report = tick + 24
		_send_gear(me)
	for p: Partner in others.values():
		p.step(net.view_time())
	if net.seat == 0:
		_host_step(1.0 / Wire.TICK_RATE)
	else:
		_guest_step()

func receive_pose(r: Wire.Reader) -> void:
	var got := NetPose.read(r)
	var p := partner()
	if got.is_empty() or p == null:
		return
	var time: float = got["time"]
	var pose: Dictionary = got["pose"]
	net.clock.on_packet(time, net.time())
	var before := p.stream.newest()
	if net.seat == 0 and not before.is_empty() and not pose.has("jump"):
		var gap := maxf(time - p.stream.newest_time(), 0.03)
		if (pose["pos"] as Vector3).distance_to(before["pos"]) > NetRules.MAX_SPEED * gap + 1.0:
			net.refuse_note("speed")
			return
	net.stats["poses"] += 1
	p.push(time, pose)

func _send_gear(me: Player) -> void:
	var now := preload("res://game/net/remote_holder.gd").report_of(me.weapon_holder)
	if now == _report:
		return
	_report = now
	if net.seat == 0:
		NetShare.tell(self, &"gear", [now])
	else:
		NetShare.ask(self, &"gear", [now])

## What the other one carries.
func gear(list: Array, _who: Node = null) -> void:
	var p := partner()
	if p == null or list.size() > 4:
		return
	for row: Variant in list:
		if not row is Array or row.size() < 5 or not row[0] is String or not row[1] is Array:
			return
	p.holder().take_report(list, p.player.weapon_holder.current)

func hand_over(method: StringName, args: Array) -> void:
	NetShare.tell(self, &"gift", [method, args])

## Something the host gave to this player: a drop, a purchase, a refill.
func gift(method: StringName, args: Array) -> void:
	var holder: WeaponHolder = net.local.weapon_holder
	if method not in GIFTS:
		return
	if method == &"refill_gun":
		GunRack.refill(holder, StringName(args[0]))
	elif method == &"start_gun":
		GunRack.arm(holder, [preload("res://game/weapons/kiln_arsenal.gd").stock(&"pistol")])
	elif method == &"survival_buy":
		holder.survival_buy(preload("res://game/weapons/kiln_arsenal.gd").stock(StringName(args[0])))
	else:
		holder.callv(method, args)

func _throwing() -> void:
	var g: Node = net.local.grenade
	var shell: Variant = g.projectile
	if shell is Node3D and shell.has_signal(&"released"):
		shell.released.connect(func(at: Vector3, speed: Vector3) -> void:
			if net.seat == 0:
				NetShare.tell(self, &"threw", [at + net.world_offset(), speed])
			else:
				NetShare.ask(self, &"threw", [at + net.world_offset(), speed]), CONNECT_ONE_SHOT)

## His grenade flies here too, for the eye only: the thrower's PC reports whom it hits.
func threw(at: Vector3, speed: Vector3, _who: Node = null) -> void:
	if not is_instance_valid(net.world) or not at.is_finite() or not speed.is_finite():
		return
	var shell: Node3D = preload("res://game/combat/player_grenade.gd").new()
	shell.harmless = true
	net.world.add_child(shell)
	shell.global_position = at - net.world_offset()
	shell.velocity = speed.limit_length(40.0)
	shell.show_model()

# --- health, host ------------------------------------------------------------------------------------------------------

func _watch(seat: int, p: Player) -> void:
	p.health.damageable.damaged.connect(_damaged.bind(seat, p))

func _mods_of(seat: int) -> RunModifiers:
	return RunModifiers.of(get_tree()) if seat == 0 else mods.get(seat, RunModifiers.of(get_tree()))

func _count_kill(target: Node, info: Dictionary) -> void:
	if info.get("source") == "enemy" or not is_instance_valid(target) or not target.is_in_group(&"enemy"):
		return
	kills[maxi(0, NetShare.seat_of(info["attacker"])) if info.has("attacker") else 0] += 1

func others_up(seat: int) -> bool:
	var mate := 1 - seat
	return net.body_of(mate) != null and not down[mate] and not away[mate] and not (mate == 1 and _lost)

func _damaged(amount: float, info: Dictionary, seat: int, p: Player) -> void:
	_since[seat] = 0.0
	var d := p.health.damageable
	if ended or down[seat] or away[seat] or (seat == 1 and _lost):
		d.health = maxf(float(info.get("health_before", d.health)), 1.0)
		return
	if seat == 1:
		NetShare.tell(self, &"hurt", [amount, NetInfo.pack(info, net)])
	if d.health > 0.0 or not rescue:
		return
	info["lethal"] = false
	d.health = 1.0
	if others_up(seat):
		_set_down(seat, true)
	else:
		down[seat] = true
		wipe.call_deferred()

## Guest: the own body was hit. Flinch, sound, direction marker and red screen come from the normal code.
func hurt(amount: float, packed: Dictionary) -> void:
	var p: Player = net.local
	var info := NetInfo.unpack(packed, net)
	info["health_before"] = p.health.damageable.health
	p.health.damageable.damaged.emit(amount, info)

func _set_down(seat: int, on: bool) -> void:
	down[seat] = on
	downs[seat] += int(on)
	bleed[seat] = down_seconds if on else 0.0
	helped[seat] = 0.0
	_apply_state(seat)
	(went_down if on else came_back).emit(seat)

func _host_step(dt: float) -> void:
	for seat in NetRules.MAX_PLAYERS:
		var p := net.body_of(seat) as Player
		if p == null:
			continue
		var d := p.health.damageable
		_since[seat] += dt
		if seat != 0 and not down[seat] and not away[seat]:
			var m := _mods_of(seat)
			if m.regen_enabled and regenerate and d.alive:
				d.health = PlayerHealth.regen_step(d.health, d.max_health, _since[seat], p.health.tuning, dt * m.regen_rate_mult)
		hp[seat] = snappedf(d.health, 0.5)
		hp_max[seat] = d.max_health
		dead[seat] = not d.alive
		_tag(seat, d.health, d.max_health)
	if not rescue or ended:
		return
	for seat in NetRules.MAX_PLAYERS:
		if away[seat]:
			bleed[seat] = maxf(0.0, bleed[seat] - dt)
			if bleed[seat] <= 0.0 and others_up(seat):
				bring_back()
			continue
		if not down[seat]:
			continue
		var mate := 1 - seat
		var q := net.body_of(mate) as Player
		var p := net.body_of(seat) as Player
		var helping := q != null and p != null and others_up(seat) and q.cmd.live and q.cmd.held(InputCmd.B.PICKUP) \
				and q.global_position.distance_to(p.global_position) < RESCUE_REACH
		helped[seat] = snappedf(clampf(helped[seat] + (dt if helping else -dt * 2.0) / RESCUE_SECONDS, 0.0, 1.0), 0.0001)
		if helped[seat] >= 1.0:
			_rise(seat, RESCUE_SHARE)
		elif not helping:
			bleed[seat] = maxf(0.0, bleed[seat] - dt)
			if bleed[seat] <= 0.0:
				down[seat] = false
				away[seat] = true
				bleed[seat] = AWAY_SECONDS
				_apply_state(seat)

func _rise(seat: int, share: float) -> void:
	var p := net.body_of(seat) as Player
	if p != null:
		p.health.damageable.health = maxf(1.0, p.health.damageable.max_health * share)
	_since[seat] = 0.0
	_set_down(seat, false)

## Host, for modes: whoever is out stands beside his partner again.
func bring_back(share := 0.6) -> void:
	for seat in NetRules.MAX_PLAYERS:
		if not down[seat] and not away[seat]:
			continue
		var mate := net.body_of(1 - seat) as Player
		var was_away: bool = away[seat]
		away[seat] = false
		_rise(seat, share)
		if was_away and mate != null:
			var at: Vector3 = mate.global_position + net.world_offset()
			if seat == net.seat:
				place(at)
			else:
				NetShare.tell(self, &"place", [at])

func wipe() -> void:
	if ended:
		return
	ended = true
	NetShare.emit(self, &"over", [])
	wiped.emit()
	if net.mode != &"duel":
		get_tree().create_timer(2.2).timeout.connect(func() -> void:
			if is_inside_tree():
				net.finish(NetModes.result(net)))

## Both sides: the run is over for everybody, now the normal death plays.
func over() -> void:
	ended = true                  # the shared value comes some ticks after this call, until then a guest would stand up again
	var p: Player = net.local
	var d := p.health.damageable
	if d.alive:
		d.health = 0.0
		d.alive = false
		d.died.emit({"source": "team"})
		if net.seat != 0:
			p.health._publish()

## Both sides, for modes with rounds: everybody lives again from this moment. The shared values follow some ticks after the
## call that starts a round. Without this the guest still read the old `dead` and died a second time.
func fresh_life() -> void:
	for seat in NetRules.MAX_PLAYERS:
		dead[seat] = false
		hp[seat] = hp_max[seat]
		var other := body(seat)
		if other != null:
			other.dead = false     # his figure runs no tick of its own that would notice: it stayed on the floor for the rest of the duel
	var p: Player = net.local
	p.health.damageable.reset()
	if p.dead:
		p._revive()
	p.health._publish()

## The host puts this player somewhere (rescue, new room, fallen out of the world).
func place(at: Vector3) -> void:
	var p: Player = net.local
	p.reset_traversal()
	p.velocity = Vector3.ZERO
	p.global_position = at - net.world_offset()
	p.camera_rig.sync_aim(p.global_position + Vector3.UP * p.locomotion.eye_height, p.camera_rig.yaw, p.camera_rig.pitch)
	p.reset_physics_interpolation()

func place_seat(seat: int, at: Vector3) -> void:
	if seat == net.seat:
		place(at)
	else:
		NetShare.tell(self, &"place", [at])

func push_player(velocity: Vector3) -> void:
	net.local.velocity += velocity.limit_length(30.0)

## Skill shot points of the guest for the shared score.
func earn(points: int, _who: Node = null) -> void:
	earned.emit(1, clampi(points, 0, 5000))

signal earned(seat: int, points: int)

# --- both sides --------------------------------------------------------------------------------------------------------

func _arrived() -> void:
	for seat in NetRules.MAX_PLAYERS:
		_apply_state(seat)

func _guest_step() -> void:
	var p: Player = net.local
	var d := p.health.damageable
	if dead[1] and d.alive:
		d.health = 0.0
		d.alive = false
		d.died.emit({})
		p.health._publish()
	elif not dead[1] and not d.alive and not ended:
		d.reset()
		p.health._publish()        # equal numbers would never be published below, and the screen stayed on YOU DIED
	if d.alive and (d.health != hp[1] or d.max_health != hp_max[1]):
		d.max_health = hp_max[1]
		d.health = maxf(hp[1], 0.5)
		p.health._publish()
	_tag(0, hp[0], hp_max[0])

func _apply_state(seat: int) -> void:
	var p := net.body_of(seat) as Player
	if p == null:
		return
	var out: bool = down[seat] or away[seat]
	if bool(p.get_meta(&"net_down", false)) == out:
		return
	p.set_meta(&"net_down", out)
	if seat != net.seat:
		return
	if out:
		if net.seat == 0:
			p.health.set_physics_process(false)     # nobody heals on the floor
		p.reset_traversal()
		_tuning[p] = p.locomotion.tuning
		var t := p.locomotion.tuning.duplicate() as MovementTuning
		for key: String in ["walk_speed", "sprint_speed", "crouch_speed"]:
			t.set(key, CRAWL)
		t.jump_velocity = 0.0
		t.stand_eye = 0.75
		p.locomotion.tuning = t
		p.grapple.tuning = t
	elif _tuning.has(p):
		p.locomotion.tuning = _tuning[p]
		p.grapple.tuning = _tuning[p]
		_tuning.erase(p)
		if net.seat == 0:
			p.health.set_physics_process(true)
	for n: Node in [p.weapon_holder, p.lash, p.kick, p.grenade, p.grapple]:
		n.process_mode = Node.PROCESS_MODE_DISABLED if out else Node.PROCESS_MODE_INHERIT

func _tag(seat: int, health: float, most: float) -> void:
	var p: Partner = others.get(seat)
	if p == null or not is_instance_valid(p.figure):
		return
	var tag := Partner.PartnerTag.of(p.figure)
	if tag == null:
		return
	tag.away = away[seat]
	if down[seat]:
		var near: bool = net.local.global_position.distance_to(p.player.global_position) < RESCUE_REACH and not down[net.seat]
		tag.set_down(bleed[seat], down_seconds, helped[seat], Keybinds.prompt(&"weapon_pickup") if near else "")
	else:
		tag.set_health(health, most)
