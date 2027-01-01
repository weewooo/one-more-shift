extends RefCounted
## One enemy on the PC of the guest: the normal Rifleman scene without thinking. Rifleman calls step() instead of its own
## update while it stands; thrown, dying and dead bodies run their usual code and are only pulled to the host's place.

const OWN_TAGS := ["kick", "slide_kick", "lash", "sling", "player_grenade"]
const PULL := 5.0                ## 1/s, how fast a thrown body follows the host
const LIES := 15.0 / 120.0        ## s between two words about a dead man (LIES_EVERY in net_units.gd)
const TAKE := 40.0               ## 1/s, how fast it takes over the speed of the host's body
const RUSH := 14.0               ## m/s, the most it hurries after it
const REST := 0.15               ## m, near enough for a body that lies
const BEHIND := 0.4              ## s, then it hangs behind something and is moved through
const AIR := Vector2(0.7, 1.3)   ## m of the hips above the floor: a dead man is drawn upwards too from the second on, down to the first
const TELEPORT := 4.0            ## m, beyond this it is moved at once

var net: Node
var units: Node
var id := 0
var body: Rifleman
var stream := InterpBuffer.new()
var travel := Vector3.ZERO       ## of this tick, Rifleman._animate reads it instead of its own motion
var share := 1.0                 ## health 0..1 for bars
var _time := -1.0
var _tearing := false
var _down_for := 0.0
var _floor := Vector3.UP         ## under a crawler, in his own frame
var _up_for := 0.0
var _early := 0.0                ## s left in which the packets may still show him standing, they are older than the news of the fall
var _own := 0.0                  ## s in which the guest's own kick or hook leads this body
var _hold_at := 0
var _behind := 0.0
var _air := 0.0                  ## s left in which the dead man is drawn through the air
var _air_told := Vector3.INF     ## where the host had his hips at the last word, where they are by now, and how fast they move
var _air_at := Vector3.INF
var _air_pace := Vector3.ZERO
var _felt := -1000               ## tick of the guest's own last bullet that this body has answered

static func make(net_: Node, units_: Node, card: Dictionary) -> RefCounted:
	var out: RefCounted = new()
	return out if out._build(net_, units_, card) else null

func _build(net_: Node, units_: Node, card: Dictionary) -> bool:
	net = net_
	units = units_
	id = int(card["id"])
	var from := Time.get_ticks_usec()
	var path := str(card.get("config", ""))
	if not path.begins_with("res://game/data/enemies/") or not ResourceLoader.exists(path) or not is_instance_valid(net.world):
		return false
	var cfg := (load(path) as EnemyConfig).duplicate() as EnemyConfig
	var changes: Dictionary = card.get("changes", {})
	for key: Variant in changes:
		if typeof(cfg.get(str(key))) == typeof(changes[key]):
			cfg.set(str(key), changes[key])
	var scene := str(card.get("scene", ""))
	if not scene.begins_with("res://game/"):
		scene = units.SCENE
	body = (load(scene) as PackedScene).instantiate() as Rifleman
	if body == null:
		return false
	body.name = "Puppet%d" % id
	body.config = cfg
	body.variant = StringName(card.get("variant", &"rifleman"))
	body.skin_b = bool(card.get("skin", false))
	body.equipment_seed = int(card.get("seed", 0))
	body.ai_enabled = true               # step() keeps it from thinking, but the pose code asks for it
	body.puppet = self
	var metas: Dictionary = card.get("metas", {})
	for key: Variant in metas:
		body.set_meta(StringName(key), metas[key])
	body.set_meta(&"net_unit", id)
	body.nature = id
	body.position = (card["at"] as Vector3) - net.world_offset()
	body.rotation.y = float(card["yaw"])
	if int(card.get("slot", -1)) > 0:
		InfectedAnim._spawned = int(card["slot"]) - 1      # side, height and dead arm come from the host's number
	var made := Time.get_ticks_usec()
	net.world.add_child(body)
	if Time.get_ticks_usec() - from > 15000:
		net.log_line("copied enemy: %d ms scene, %d ms in the tree, kits %s" % [(made - from) / 1000, (Time.get_ticks_usec() - made) / 1000, [EnemyKit._keeper.built, EnemyKit._keeper.reused] if EnemyKit._keeper != null else []])
	body.collision_layer = 0             # the guest runs through nobody, but never gets stuck on a late copy either
	body.collision_mask = 0
	var d := body.damageable
	d.max_health = float(card["max"])
	d.health = float(card["hp"])
	d.remote = _claimed
	body.footing.weight = 0.0            # the host decides who loses his balance, sway() tells
	body.trauma.apply_code(body, int(card.get("wounds", 0)))
	body.reset_physics_interpolation()
	return true

func push(time: float, s: Dictionary) -> void:
	var old := stream.newest()
	s["vel"] = Vector3.ZERO
	if not old.is_empty() and (int(old["flags"]) & units.F_MODE == Rifleman.Mode.RAGDOLL) != (int(s["flags"]) & units.F_MODE == Rifleman.Mode.RAGDOLL):
		s["vel"] = old["vel"]            # a fallen body reports its hips, a standing one its feet: the step between them is no speed
		s["turned"] = true
	elif not old.is_empty() and time > stream.newest_time():
		var v: Vector3 = ((s["pos"] as Vector3) - (old["pos"] as Vector3)) / (time - stream.newest_time())
		if v.length() < 40.0:
			s["vel"] = v
			if old.has("turned"):
				old["vel"] = v           # thrown: his speed from the first moment on, not the one he had on his feet
		else:
			s["jump"] = true
	stream.push(time, s)

# --- the guest's own hits ----------------------------------------------------------------------------------------------

static func _is_own(info: Dictionary) -> bool:
	if info.get("player_shot", false) or info.get("player_grenade", false):
		return true
	if str(info.get("source", "")) in ["hazard", "impact", "enemy", "trap", "bleed"]:
		return false
	var tags: Variant = info.get("tags", [])
	return tags is Array and tags.any(func(t: Variant) -> bool: return str(t) in OWN_TAGS)

## Stands in for Damageable.take_damage: shows the hit now, the host decides what it does.
func _claimed(amount: float, info: Dictionary) -> bool:
	if not _is_own(info) or not body.damageable.alive or NetShare.down(net.local):
		return false
	info["health_before"] = body.damageable.health
	info["lethal"] = false
	units.claim(id, amount, info)
	info["claimed"] = true
	if info.has("zone") and body.mode == Rifleman.Mode.ALIVE and not body.is_entering_window():
		body._answer_shot(amount, info, info.get("dir", Vector3.ZERO))      # his own bullet shows at once
		_felt = net.tick
	Events.hit.emit(body, info)
	return false

func launched(velocity: Vector3, info: Dictionary) -> void:
	_own = 0.6
	NetShare.ask(units, &"claim_launch", [id, velocity, NetInfo.pack(info, net)])
	body.launch(velocity, info)

func slowed(effect: StringName, scale: float, seconds: float) -> void:
	_own = maxf(_own, 0.3)
	NetShare.ask(units, &"claim_time", [id, effect, scale, seconds])

## The body hangs on the guest's hook.
func held() -> void:
	_own = 0.3
	if net.tick >= _hold_at:
		_hold_at = net.tick + NetRules.UNITS_EVERY
		NetShare.ask(units, &"claim_hold", [id, Launch.point_of(body) + net.world_offset(), Launch.body_velocity(body)])

## m between this body and the one on the host.
func gap() -> float:
	var s := stream.newest()
	return ((s["pos"] as Vector3) - net.world_offset()).distance_to(body.physical.hips_pos()) if not s.is_empty() and body.physical.simulating else 0.0

# --- what the host tells -----------------------------------------------------------------------------------------------

func hurt(amount: float, info: Dictionary, health: float, code: int) -> void:
	var d := body.damageable
	if not d.alive:
		return
	var mine: bool = info.get("attacker") == net.local
	info["health_before"] = health + amount
	info["lethal"] = health <= 0.0
	# The guest saw his own bullet hit when he fired. Only the end is new to him.
	if not (mine and info.has("zone") and health > 0.0 and net.tick - _felt < 120):
		d.damaged.emit(amount, info)
	d.health = health
	info["lethal"] = health <= 0.0
	if WoundCode.valid(code):
		body.trauma.apply_code(body, code)
	if not mine or not info.get("player_shot", false):
		Events.hit.emit(body, info)
	if health > 0.0:
		return
	d.alive = false
	# He dies with the speed he had on the host.
	var pace: Variant = info.get("pace")
	if pace is Vector3 and (pace as Vector3).is_finite():
		body.velocity = (pace as Vector3).limit_length(20.0) * body.local_time.scale
	var flying := body.mode == Rifleman.Mode.RAGDOLL and not body._soft_fall
	d.died.emit(info)
	# The guest's own boot or hook has thrown this body already, a second push would double the way.
	var thrown: Variant = info.get("thrown")
	if thrown is Vector3 and (thrown as Vector3).is_finite() and body.physical.corpse != null and not (mine and _own > 0.0 and flying):
		var tags: Array = info.get("tags", [])
		body.physical.corpse._last = body.local_time.scale
		body.physical.corpse.throw((thrown as Vector3).limit_length(60.0), 9.0 if tags.has("kick") else 5.0)
	Events.killed.emit(body, info)

## Where the hips of the dying body are on the host, 8 times a second until it lies still.
func lies(hips: Vector3) -> void:
	if body.damageable.alive or _own > 0.0 or body.physical.corpse == null or not body.physical.corpse.has_method(&"guide"):
		return
	var here: Vector3 = body.physical.hips_pos()
	# He hangs on the hook or flies: drawn there like a living one. guide() only knows the way over the floor.
	var high: bool = body.physical.corpse.age >= body.physical.corpse._blank and body.physical._ray(hips, Vector3.DOWN, AIR.x if _air > 0.0 else AIR.y).is_empty()
	if high:
		_air_pace = ((hips - _air_told) / LIES).limit_length(20.0) if _air > 0.0 else (body.physical.by_name["Hips"] as PhysicalBone3D).linear_velocity
		_air_told = hips
		_air_at = hips
		_air = 0.4
		body.physical.corpse.wake()
		return
	_air = 0.0
	# guide() ignores bodies that are far away. Then this one crawls after the other in steps it accepts.
	body.physical.corpse.call(&"guide", here + (hips - here).limit_length(3.5))

func sway(pace: Vector3, dir: Vector3, seconds: float, bone: String, point: Vector3) -> void:
	if body.mode != Rifleman.Mode.ALIVE or not body.damageable.alive or body.is_entering_window():
		return
	_early = 0.5
	body._hv = pace.limit_length(20.0)
	body._sway(dir, seconds, bone, point)

func fling(velocity: Vector3, tags: Array) -> void:
	if body.damageable.alive and velocity.is_finite():
		_early = 0.5
		body.launch(velocity, {"tags": tags})

func enter(rising: bool, start: Vector3, finish: Vector3, sill: float, seconds: float, elapsed: float) -> void:
	if body.hunt == null or not body.damageable.alive:
		return
	if rising:
		body.enter_ground(start, finish, seconds)
	else:
		body.enter_window(start, finish, sill)
	body.hunt.gate = null
	body.hunt.elapsed = elapsed

func fire(to: Vector3) -> void:
	if not body.damageable.alive or body._gear == null:
		return
	var from := body.muzzle()
	body._shot_t = 0.0
	EnemyFx.tracer(body.get_parent(), from, to)
	EnemyFx.muzzle_flash(body.get_parent(), from)
	body.anim.fire()
	body.look.react(&"torso", Vector3(0, 0, 1), 0.25)
	Sfx.play_at(body, from, StringName(String(body.config.weapon) + "_shot"), &"enemy_shot", 0.08, -7.0)
	var head: Vector3 = net.local.global_position + Vector3.UP * 1.55
	var close := EnemyBrain.suppression(from, to, head)
	if close > 0.02:
		body.get_node(^"/root/AudioDirector").flies_by(from, to)
		Events.player_suppressed.emit(close)

# --- per tick ----------------------------------------------------------------------------------------------------------

## True = this body needs nothing else in this tick.
func step(dt: float) -> bool:
	var from := Time.get_ticks_usec()
	var done := _step(dt)
	if is_instance_valid(units):
		units.puppet_us += Time.get_ticks_usec() - from
		units.puppet_steps += 1
	return done

func _step(dt: float) -> bool:
	var e := body
	_own = maxf(0.0, _own - dt)
	var s := stream.sample(net.view_time())
	if e._dead and _air > 0.0 and _own <= 0.0:
		_air -= dt
		if _air < 0.4 - LIES * 1.6:      # no news: he hangs still
			_air_pace = Vector3.ZERO
		_air_at += _air_pace * dt
		_draw(_air_at, _air_pace, dt)
	if s.is_empty() or e._dead:
		return e.mode == Rifleman.Mode.ALIVE and not e._dead
	var flags: int = s["flags"]
	var there: int = flags & units.F_MODE
	var at: Vector3 = (s["pos"] as Vector3) - net.world_offset()
	share = s["share"]
	_clock(float(s["clock"]))
	_mind(s, flags)
	match e.mode:
		Rifleman.Mode.RAGDOLL:
			_follow_fall(at, s["vel"] if net.view_time() - stream.newest_time() < NetRules.EXTRAPOLATE else Vector3.ZERO, there, dt)
			return false
		Rifleman.Mode.GETUP:
			if there != Rifleman.Mode.RAGDOLL:
				e.global_position += (at - e.global_position) * minf(1.0, dt * PULL)
			return false
		Rifleman.Mode.ALIVE:
			pass
		_:
			return false
	# Thrown over there, still standing here: the message is on its way. Without it the body falls after a moment.
	if there == Rifleman.Mode.RAGDOLL and flags & units.F_SOFT == 0:
		_down_for += dt
		if _down_for > 0.4:
			_down_for = 0.0
			e.launch(s["vel"], {"tags": []})
			return false
		return true
	_down_for = 0.0
	if there == Rifleman.Mode.RAGDOLL:
		at.y = e.global_position.y       # stumbling: the host sends the hips
	var scaled := dt * e.local_time.scale
	_tick_reactions(scaled)
	if e.is_entering_window():
		_climb(flags, at, scaled)
		_finish_tick()
		return true
	travel = at - e.global_position
	if travel.length() > TELEPORT:
		travel = Vector3.ZERO
		e.global_position = at
		e.reset_physics_interpolation()
	else:
		e.global_position = at
	# Never travel / dt: the place follows the clock, after a hitch one tick covers the way of many and a walk becomes 100 m/s.
	e.velocity = (s["vel"] as Vector3) if net.view_time() - stream.newest_time() < NetRules.EXTRAPOLATE else Vector3.ZERO
	e._hv = e.velocity.slide(Vector3.UP)
	var turn := angle_difference(e.global_rotation.y, float(s["yaw"]))
	e.rotation.y = float(s["yaw"])
	e._turn_rate = turn / maxf(dt, 0.0001)
	travel.y = 0.0
	if e.hunt != null:
		e.hunt.age += scaled
	if e.has_method(&"_choose_pose"):       # PERF-G splits the pose from its choice
		e._lod_motion += travel
		e.call(&"_choose_pose", scaled)
		e.call(&"_tick_pose", scaled)
	else:
		e._animate(scaled)
	_finish_tick()
	return true

func _finish_tick() -> void:
	if not body._dropped and body._gear.visible:
		body._update_gear()

func _tick_reactions(dt: float) -> void:
	var e := body
	e._hit_cd = maxf(0.0, e._hit_cd - dt)
	e._stun = maxf(0.0, e._stun - dt)
	e._flinch_t = maxf(0.0, e._flinch_t - dt)
	e.react.tick(dt)
	if e.injury.crawling() and net.tick % 6 == 0:      # he does not walk himself, so he does not know the floor under him
		var ray := PhysicsRayQueryParameters3D.create(e.global_position + Vector3.UP * 0.6, e.global_position + Vector3.DOWN * 0.6, 1)
		var hit := e.get_world_3d().direct_space_state.intersect_ray(ray)
		_floor = e.global_basis.inverse() * (hit["normal"] as Vector3) if not hit.is_empty() else Vector3.UP
	if e.injury.crawling():
		e._ground = _floor

func _clock(scale: float) -> void:
	if _own > 0.0:
		return                           # his own hook or kick already set it, the host's answer is on its way
	if scale < 0.98:
		body.local_time.push(&"net", scale, 0.3)
	else:
		body.local_time.clear(&"net")

func _mind(s: Dictionary, flags: int) -> void:
	var e := body
	var who: Node = net.body_of(int(s["seat"])) if int(s["seat"]) >= 0 else null
	if who != null:
		e._player = who
	var hostile: bool = flags & units.F_HOSTILE != 0
	var state := EnemyBrain.State.IDLE
	if hostile:
		state = EnemyBrain.State.COVER if flags & units.F_COVER else EnemyBrain.State.ENGAGE
	e.brain.state = state
	e.sees_player = flags & units.F_SEES != 0
	if who != null and hostile:
		e.brain.last_known = (who as Node3D).global_position
	e._melee_t = float(s["windup"]) * e.config.melee_windup
	var kind := int(s["stagger"]) & 0x0F
	if kind != int(e.react.stagger_kind) and kind != 0 and e.react.stagger_t <= 0.0:
		e.react.stagger_kind = kind as EnemyReact.Stagger
		e.react.stagger_t = 0.3
	e.react.shot = int(s["stagger"]) & 0x20 != 0

## The climb itself is authored and runs here too. While the host's zombie tears boards, this one waits at the window.
func _climb(flags: int, at: Vector3, dt: float) -> void:
	var e := body
	if flags & units.F_TEAR:
		e.hunt.elapsed = 0.0
		e.hunt.age += dt
		e.global_position = at
		e.anim.set_locomotion(Vector3.ZERO, false, dt, 0.0)
		e.anim.advance(dt)
		e.anim.tear(fposmod(e.hunt.age / e.hunt.TUNE.tear_seconds, 1.0))
		return
	e.hunt.advance(e, dt)

## Draws the simulated body to where the host has it, by its speed alone. Moving only the bones left them the speed of their own fall:
## 7.6 m/s down against 1.5 m x PULL up, so a man on the host's hook floated at the guest's floor.
func _draw(at: Vector3, pace: Vector3, dt: float) -> void:
	var p := body.physical
	if not p.simulating or p.is_pinned():
		return
	var gap: Vector3 = at - p.hips_pos()
	var far := gap.length()
	if far > TELEPORT:
		_behind = 0.0
		for b in p.bones:
			b.global_position += gap
			b.linear_velocity = pace
		return
	if far < REST and p.floor_near and pace.length() < 0.5:
		return
	var change := (pace + (gap * PULL).limit_length(RUSH) - (p.by_name["Hips"] as PhysicalBone3D).linear_velocity) * minf(1.0, dt * TAKE)
	if p.floor_near:
		change.y = maxf(0.0, change.y)   # he lands by his own weight, pressing him down would push arm and gun into the floor
	for b in p.bones:
		b.linear_velocity += change
	_behind = _behind + dt if far > 0.8 else 0.0
	if _behind > BEHIND:
		for b in p.bones:
			b.global_position += gap * minf(1.0, dt * PULL)

func _follow_fall(at: Vector3, pace: Vector3, there: int, dt: float) -> void:
	var e := body
	if e.physical.soft:
		return
	if there == Rifleman.Mode.RAGDOLL or there == Rifleman.Mode.DYING:
		_up_for = 0.0
		_early = 0.0
		e.physical.allow_settle = false
		if _own > 0.0:
			return
		_draw(at, pace, dt)
		return
	_early -= dt
	if _early > 0.0:
		return
	_up_for += dt
	if _up_for > 0.05 and _own <= 0.0 and e.damageable.alive:
		_up_for = 0.0
		# Over there he has caught himself or stands up. Who is still upright here goes on walking.
		if e.physical.swayed and e.physical.hips_pos().y - at.y > 0.6:
			e._on_caught()
		else:
			e._start_getup()
