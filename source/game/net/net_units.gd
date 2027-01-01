extends Node
## Enemies of a match. Everything built on Rifleman (soldiers, zombies, elites, bosses) travels by itself: the host finds it
## in group "enemy", tells the guest what it is, where it stands (20 Hz) and what happens to it. The guest shows puppets
## (enemy_puppet.gd) with the same scene, and reports what his own shots, kicks and hooks do to them.
##
## For mode and enemy authors: metas of plain type on the enemy (look, kind, pace) are sent once at the start; a method
## `net_extra() -> int` (16 bits) on the enemy is sent with every change and arrives in `set_net_extra(int)`.

const Puppet := preload("res://game/net/enemy_puppet.gd")
const SCENE := "res://game/enemies/rifleman.tscn"
const NET_CALLS: Array[StringName] = [&"lies", &"sway", &"fresh", &"born", &"gone", &"hurt", &"fling", &"enter", &"extra", &"toss", &"wounds",
	&"claim_hit", &"claim_launch", &"claim_time", &"claim_hold"]
const BYTES := 15
const LIES_EVERY := 15                 ## ticks between two words about a dead man who still moves (EnemyPuppet.LIES)
const SCALE := 50.0                    ## 2 cm steps, 650 m to each side of the packet centre
const NEAR := 60.0
const FAR := 120.0

const F_MODE := 0x07                   ## Rifleman.Mode
const F_HOSTILE := 0x08
const F_SEES := 0x10
const F_COVER := 0x20
const F_TEAR := 0x40                   ## zombie still at the boards
const F_SOFT := 0x80                   ## stumbles, was not thrown

class Unit extends RefCounted:
	var id := 0
	var body: Rifleman
	var mode := 0
	var entering := false
	var velocity := Vector3.ZERO       ## of a thrown body one tick ago
	var tags := 0
	var extra := -1
	var trail: Array = []              ## [time, place] of the last half second
	var own := -100                    ## tick of the last launch the guest did himself
	var dead := false
	var died := 0                      ## tick
	var pace := Vector3.ZERO           ## m/s when he died
	var lies_at := 0
	var told := 0                      ## tick, he hung on a hook after his death
	var blow: Array = []               ## [direction, bone, place] of the last hit
	var falls := 0

var net: Node
var by_id := {}                        ## id -> Unit (host) or Puppet (guest)
var stats := {"born": 0, "hits": 0, "bytes": 0, "sent": 0, "claims": 0, "applied": 0, "born_us": 0}
var _next := 1
var _round := 0
var _shots: Array = []                 ## [id, to] since the last packet
var _birth_us := 0                     ## guest: making copies in this tick
var _birth_tick := -1
var puppet_us := 0                     ## guest: time of all puppets so far
var puppet_steps := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = 100         # after the enemies moved
	NetShare.sync(self, &"units", [])
	NetShare.maker(&"ammo_case", AmmoDrop.make)

func _exit_tree() -> void:
	by_id.clear()

func unit(id: int) -> Node:
	var u: Variant = by_id.get(id)
	return u.body if u != null and is_instance_valid(u.body) else null

func _near(point: Vector3) -> Vector3:
	return point - net.world_offset()

# =====================================================================================================================
# Host
# =====================================================================================================================

func _physics_process(_dt: float) -> void:
	if net.seat != 0:
		for id: int in by_id.keys():
			if not is_instance_valid(by_id[id].body):
				by_id.erase(id)
		return
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e is Rifleman and not e.has_meta(&"net_unit") and e.is_node_ready() and not e.is_queued_for_deletion():
			_take(e)
	for id: int in by_id.keys():
		_look_after(by_id[id])

func _take(e: Rifleman) -> void:
	var u := Unit.new()
	u.id = _next
	_next = _next % 65000 + 1
	u.body = e
	u.mode = e.mode
	u.dead = e.is_dead()
	by_id[u.id] = u
	stats["born"] += 1
	e.set_meta(&"net_unit", u.id)
	e.nature = u.id                # both PCs draw the same luck for him
	e.damageable.damaged.connect(_damaged.bind(u))
	e.shot.connect(func(_e: Rifleman, _from: Vector3, to: Vector3) -> void: _shots.append([u.id, to]))
	e.grenade_thrown.connect(func(_e: Rifleman, g: Node3D) -> void:
		NetShare.tell(self, &"toss", [u.id, g.global_position + net.world_offset(), g.get("linear_velocity"), g.get("fuse")]))
	if net.hub.live:
		NetShare.tell(self, &"born", [_portrait(u)])
		_check_entry(u)

## Everything needed to build the same enemy at the other PC.
func _portrait(u: Unit) -> Dictionary:
	var e := u.body
	var metas := {}
	for key in e.get_meta_list():
		var v: Variant = e.get_meta(key)
		if not String(key).begins_with("net_") and typeof(v) in NetInfo.PLAIN:
			metas[key] = v
	var base: EnemyConfig = e._base_config
	var place: int = e.anim.slot if e.anim is InfectedAnim else -1
	var out := {"id": u.id, "at": e.global_position + net.world_offset(), "yaw": e.global_rotation.y, "variant": e.variant, "skin": e.skin_b,
		"seed": e.equipment_seed, "metas": metas, "hp": e.damageable.health, "max": e.damageable.max_health,
		"wounds": WoundCode.pack(e.trauma.model), "slot": place, "scene": e.scene_file_path, "script": (e.get_script() as Script).resource_path}
	if base.resource_path != "" and not base.resource_path.contains("::"):
		out["config"] = base.resource_path
	else:
		var stock := _stock(e.variant)
		out["config"] = stock.resource_path
		out["changes"] = _changes(base, stock)
	return out

static func _stock(variant: StringName) -> EnemyConfig:
	return Rifleman.INFECTED[variant] if Rifleman.INFECTED.has(variant) else load(Rifleman.DEFAULT_CONFIG)

static func _changes(a: EnemyConfig, b: EnemyConfig) -> Dictionary:
	var out := {}
	for p in a.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and p["type"] in NetInfo.PLAIN:
			var v: Variant = a.get(p["name"])
			if v != b.get(p["name"]):
				out[p["name"]] = v
	return out

func _look_after(u: Unit) -> void:
	var e := u.body
	if not is_instance_valid(e) or e.is_queued_for_deletion() or not e.is_inside_tree():
		by_id.erase(u.id)
		# A body that died fades on both sides by itself.
		if not u.dead:
			NetShare.tell(self, &"gone", [u.id])
		return
	if u.dead:
		_tell_lying(u)
		return
	_check_entry(u)
	if e.mode == Rifleman.Mode.RAGDOLL and not e._soft_fall:
		var hips := e.physical.by_name.get("Hips") as PhysicalBone3D
		var v := hips.linear_velocity / maxf(e.local_time.scale, 0.05) if hips != null else Vector3.ZERO
		if (u.mode != e.mode or v.distance_to(u.velocity) > 7.0) and net.tick - u.own > 20:
			NetShare.tell(self, &"fling", [u.id, Launch.body_velocity(e), e.launch_tags.duplicate()])
		u.velocity = v
	if e.mode == Rifleman.Mode.RAGDOLL and u.mode != e.mode and e.physical.swayed and not u.blow.is_empty():
		# He loses his footing. Whether and how long is decided here, both PCs play the same fight for balance.
		NetShare.tell(self, &"sway", [u.id, e._hv, u.blow[0], 0.3 if e.falls > u.falls else 1.4, u.blow[1], (u.blow[2] as Vector3) + net.world_offset()])
	u.falls = e.falls
	u.mode = e.mode
	if e.has_method(&"net_extra"):
		var extra_: int = e.net_extra() if e.hunt == null else gait_code(e.anim as InfectedAnim)
		if extra_ != u.extra:
			u.extra = extra_
			NetShare.tell(self, &"extra", [u.id, extra_])

## While a body falls, the guest's copy is drawn to it, 8 times a second until it sleeps. Needs CorpseBody.guide(hips) (worker FIGHT).
func _tell_lying(u: Unit) -> void:
	var corpse: RefCounted = u.body.physical.corpse
	if corpse == null or corpse.asleep or net.tick < u.lies_at or not corpse.has_method(&"guide"):
		return
	if LashGrip.taken(u.body, null):
		u.told = net.tick                # on the hook, and until he lies again
	elif net.tick - maxi(u.died, u.told) > 480:
		return
	u.lies_at = net.tick + LIES_EVERY
	NetShare.tell(self, &"lies", [u.id, u.body.physical.hips_pos() + net.world_offset()])

## The gaits a zombie has drawn: 3 bits per speed class and a mark that they are known. A guest shows exactly these.
static func gait_code(anim: InfectedAnim) -> int:
	if anim == null or anim.gaits.is_empty():
		return 0
	var code := 1 << 15
	for i in anim.gaits.size():
		var list: Array = InfectedAnim.BOSS[i] if anim.role == &"infected_elite" else InfectedAnim.CLASSES[i]
		code |= maxi(0, list.find(anim.gaits[i])) << (i * 3)
	return code

static func take_gaits(anim: InfectedAnim, code: int) -> void:
	if anim == null or code >> 15 != 1:
		return
	var gaits := []
	for i in InfectedAnim.CLASSES.size():
		var list: Array = InfectedAnim.BOSS[i] if anim.role == &"infected_elite" else InfectedAnim.CLASSES[i]
		gaits.append(list[mini((code >> (i * 3)) & 7, list.size() - 1)])
	anim.gaits = gaits

func _check_entry(u: Unit) -> void:
	var on := u.body.is_entering_window()
	if on and not u.entering:
		var h: RefCounted = u.body.hunt
		var zero: Vector3 = net.world_offset()
		NetShare.tell(self, &"enter", [u.id, h.rising, h.start + zero, h.finish + zero, h._sill, h.rise_duration, h.elapsed])
	u.entering = on

func _damaged(amount: float, info: Dictionary, u: Unit) -> void:
	if u.dead:
		return
	var d := u.body.damageable
	u.dead = d.health <= 0.0
	if u.dead:
		u.died = net.tick
		u.pace = u.body.velocity / maxf(u.body.local_time.scale, 0.02) if u.mode == Rifleman.Mode.ALIVE else Vector3.ZERO
	stats["hits"] += 1
	if info.get("dir") is Vector3:
		u.blow = [info["dir"], String(info.get("hit_bone", "")).trim_prefix(EnemyRig.P), info.get("point", u.body.aim_point())]
	if net.hub.live:
		var packed := NetInfo.pack(info, net)
		packed["lethal"] = u.dead
		if not packed.has("~by"):
			packed["~by"] = 0             # whatever has no other owner is the host's
		# The other listeners of this hit (limb rules) come first, then the wounds are final.
		_tell_hurt.call_deferred(u, amount, packed, d.health)

func _tell_hurt(u: Unit, amount: float, packed: Dictionary, health: float) -> void:
	var code := WoundCode.pack(u.body.trauma.model) if is_instance_valid(u.body) else 0
	if health <= 0.0:
		packed["pace"] = u.pace
	# A bullet pushes the dead body the same way on both PCs. Boots and blasts throw it in the moment after the hit.
	if health <= 0.0 and is_instance_valid(u.body) and u.body.physical.corpse != null and not packed.has("~gun"):
		var v := _corpse_velocity(u.body)
		if v.length() > maxf(3.0, u.pace.length() + 1.5):       # not the walk he died in
			packed["thrown"] = v
	NetShare.tell(self, &"hurt", [u.id, amount, packed, health, code])

## True m/s of a dead body. Launch.body_velocity divides by a time scale that a corpse no longer keeps up to date.
static func _corpse_velocity(e: Rifleman) -> Vector3:
	var sum := Vector3.ZERO
	var mass := 0.0
	for pb in e.physical.bones:
		sum += pb.linear_velocity * pb.mass
		mass += pb.mass
	return sum / maxf(mass, 0.001) / maxf(e.local_time.scale, 0.05)

## A player joined the running match: every living enemy is introduced after the shared values.
func guest_in() -> void:
	(func() -> void:
		NetShare.tell(self, &"fresh", [])
		for u: Unit in by_id.values():
			if not u.dead and is_instance_valid(u.body):
				NetShare.tell(self, &"born", [_portrait(u)])
				u.entering = false
				u.extra = -1
				_check_entry(u)).call_deferred()

func send(time: float) -> void:
	_round += 1
	var guest := net.body_of(1) as Node3D
	if guest == null:
		_shots.clear()
		return
	var centre: Vector3 = (guest.global_position + net.world_offset()).round()
	var w := Wire.Writer.new()
	var n := 0
	var now: float = time
	for u: Unit in by_id.values():
		var e := u.body
		if u.dead or not is_instance_valid(e) or not e.is_inside_tree():
			continue
		var thrown := e.mode == Rifleman.Mode.RAGDOLL
		var at: Vector3 = (e.physical.hips_pos() if thrown else e.global_position) + net.world_offset()
		u.trail.append([now, at])
		while now - float(u.trail[0][0]) > NetRules.HIT_MEMORY:
			u.trail.pop_front()
		var far := at.distance_to(centre)
		if far > 600.0 or (far > FAR and (_round + u.id) % 4 != 0) or (far > NEAR and (_round + u.id) % 2 != 0):
			continue
		if w.size() + BYTES > NetRules.PACKET - 60:
			_ship(time, centre, n, w)
			w = Wire.Writer.new()
			n = 0
		_write(w, u, at - centre)
		n += 1
	_ship(time, centre, n, w)

func _write(w: Wire.Writer, u: Unit, at: Vector3) -> void:
	var e := u.body
	var flags: int = e.mode & F_MODE
	flags |= (F_HOSTILE if e.brain.is_hostile() else 0) | (F_SEES if e.sees_player else 0)
	flags |= (F_COVER if e.in_cover() and not e._peeking else 0) | (F_SOFT if e._soft_fall else 0)
	flags |= F_TEAR if e.hunt != null and e.hunt.tearing() else 0
	var windup := e._melee_t / maxf(e.config.melee_windup, 0.01) if e._melee_t > 0.0 else 0.0
	w.u16(u.id).u8(flags).i16(roundi(at.x * SCALE)).i16(roundi(at.y * SCALE)).i16(roundi(at.z * SCALE))
	w.u8(roundi(fposmod(e.global_rotation.y, TAU) / TAU * 256.0)).u8(roundi(e.local_time.scale * 255.0))
	w.u8(roundi(clampf(windup, 0.0, 1.0) * 255.0)).u8(net.hub.seat_of(e._player) + 1).u8(clampi(ceili(e.damageable.health / maxf(e.damageable.max_health, 1.0) * 255.0), 0, 255))
	w.u8(int(e.react.stagger_kind) | int(e._tele_t > 0.0) << 4 | int(e.react.shot) << 5)

func _ship(time: float, centre: Vector3, n: int, body: Wire.Writer) -> void:
	var shots := _shots.slice(0, 24)
	_shots.clear()
	if n == 0 and shots.is_empty():
		return
	var w := Wire.Writer.new().u8(Wire.Msg.UNITS).f64(time).vec3(centre).u8(n).bytes(body.data()).u8(shots.size())
	for s: Array in shots:
		var to: Vector3 = s[1] + net.world_offset() - centre
		w.u16(s[0]).i16(roundi(to.x * SCALE)).i16(roundi(to.y * SCALE)).i16(roundi(to.z * SCALE))
	stats["bytes"] = w.size()
	stats["sent"] += 1
	net.send_fast(w.data())

# --- what the guest did ------------------------------------------------------------------------------------------------

## The living enemy the guest means, or null with the reason noted. `point` = where he hit it, unshifted.
func _target(id: int, point: Variant, who: Node) -> Unit:
	var u: Unit = by_id.get(id)
	if u == null or u.dead or not is_instance_valid(u.body):
		net.refuse_note("gone")
		return null
	if who == null or NetShare.down(who):
		net.refuse_note("down")
		return null
	if point is Vector3:
		var at: Vector3 = (u.body.physical.hips_pos() if u.body.physical.simulating else u.body.global_position) + net.world_offset()
		var best := _miss(at, point)
		for t: Array in u.trail:
			best = minf(best, _miss(t[1], point))
		if best > NetRules.HIT_SLACK:
			net.refuse_note("place")
			return null
	return u

## Distance to an upright body of 1.9 m that stands (or lies) at `at`.
static func _miss(at: Vector3, point: Vector3) -> float:
	var y := clampf(point.y, at.y - 0.4, at.y + 1.9)
	return Vector3(at.x, y, at.z).distance_to(point)

func claim_hit(id: int, amount: float, packed: Dictionary, who: Node) -> void:
	var raw: Variant = packed.get("point")
	var u := _target(id, raw, who)
	if u == null or not is_finite(amount) or amount <= 0.0:
		return
	var info := NetInfo.unpack(packed, net)
	info.erase("lethal")
	info.erase("health_before")
	info["attacker"] = who
	var gun := info.get("weapon") as WeaponDef
	var most := NetRules.MAX_HIT
	if gun != null and not info.has("kiln_effect"):
		most = minf(most, gun.damage * maxi(1, gun.pellets) * maxf(gun.head_multiplier, gun.limb_multiplier) * 6.0)
	stats["applied"] += 1
	var e := u.body
	e.set_meta(&"net_hit_seat", net.hub.seat_of(who))
	e.damageable.take_damage(minf(amount, most), info)
	if info.has("kiln_effect"):
		preload("res://game/combat/kiln_hits.gd").after_hit(e, info)      # current and fire of the guest's gun are decided here
	e.remove_meta(&"net_hit_seat")

func claim_launch(id: int, velocity: Vector3, packed: Dictionary, who: Node) -> void:
	# His boot killed him a moment ago: the dead body still flies.
	var gone_: Unit = by_id.get(id)
	if gone_ != null and gone_.dead and net.tick - gone_.died < 60 and is_instance_valid(gone_.body) and who != null and velocity.is_finite():
		Launch.launch(gone_.body, velocity.limit_length(60.0), NetInfo.unpack(packed, net))
		return
	var u := _target(id, null, who)
	if u == null or not velocity.is_finite():
		return
	if str(packed.get("source", "")) in ["lash", "sling"] and LashGrip.taken(u.body, who):
		return                            # it already hangs on the other one's hook
	u.own = net.tick
	Launch.launch(u.body, velocity.limit_length(60.0), NetInfo.unpack(packed, net))
	u.body.set_meta(&"net_by", who)        # a wall or a trap that finishes him now counts for the thrower

## Slow motion of one body: hook hold, kick and sling. seconds < 0 clears it.
func claim_time(id: int, effect: StringName, scale: float, seconds: float, who: Node) -> void:
	var u := _target(id, null, who)
	if u == null:
		return
	if seconds < 0.0:
		u.body.local_time.clear(effect)
	elif effect == &"suspend":
		u.body.suspend(minf(seconds, 4.0))
	else:
		u.body.local_time.push(effect, clampf(scale, 0.02, 1.0), clampf(seconds, 0.05, 4.0))

## A body hangs on the guest's hook: he moves it, the host follows.
func claim_hold(id: int, at: Vector3, velocity: Vector3, who: Node) -> void:
	var u := _target(id, null, who)
	if u == null or not at.is_finite() or not velocity.is_finite() or not u.body.physical.simulating or LashGrip.taken(u.body, who):
		return
	u.own = net.tick
	LashGrip.carried(u.body, at - net.world_offset(), velocity, who, NetRules.UNITS_EVERY / 120.0)

# =====================================================================================================================
# Guest
# =====================================================================================================================

func born(card: Dictionary) -> void:
	var id := int(card.get("id", 0))
	var old: Node = unit(id)
	if old != null:
		old.queue_free()
	var from := Time.get_ticks_usec()
	var p := Puppet.make(net, self, card) as Puppet
	_birth_us = (_birth_us if _birth_tick == Engine.get_physics_frames() else 0) + Time.get_ticks_usec() - from
	_birth_tick = Engine.get_physics_frames()
	if _birth_us > stats["born_us"]:
		stats["born_us"] = _birth_us
		if _birth_us > 15000:
			net.log_line("a copied enemy took %d ms, number %d, tick %d" % [_birth_us / 1000, stats["born"] + 1, net.tick])
	if p != null:
		by_id[id] = p
		stats["born"] += 1

## The host tells everything anew (somebody came back into a running match).
func fresh() -> void:
	for id: int in by_id.keys():
		if is_instance_valid(by_id[id].body) and by_id[id].body.damageable.alive:
			gone(id)

func gone(id: int) -> void:
	var p: Puppet = by_id.get(id)
	by_id.erase(id)
	if p != null and is_instance_valid(p.body):
		p.body.remove_from_group(&"enemy")
		p.body.queue_free()

func hurt(id: int, amount: float, packed: Dictionary, health: float, code: int) -> void:
	var p: Puppet = by_id.get(id)
	if p != null and is_instance_valid(p.body):
		p.hurt(amount, NetInfo.unpack(packed, net), health, code)

func lies(id: int, hips: Vector3) -> void:
	var p: Puppet = by_id.get(id)
	if p != null and is_instance_valid(p.body) and hips.is_finite():
		p.lies(_near(hips))

func sway(id: int, pace: Vector3, dir: Vector3, seconds: float, bone: String, point: Vector3) -> void:
	var p: Puppet = by_id.get(id)
	if p != null and is_instance_valid(p.body) and pace.is_finite() and dir.is_finite() and point.is_finite():
		p.sway(pace, dir, clampf(seconds, 0.1, 3.0), bone, _near(point))

func fling(id: int, velocity: Vector3, tags: Array) -> void:
	var p: Puppet = by_id.get(id)
	if p != null and is_instance_valid(p.body):
		p.fling(velocity, tags)

func enter(id: int, rising: bool, start: Vector3, finish: Vector3, sill: float, seconds: float, elapsed: float) -> void:
	var p: Puppet = by_id.get(id)
	if p != null and is_instance_valid(p.body):
		p.enter(rising, _near(start), _near(finish), sill, seconds, elapsed)

func extra(id: int, bits: int) -> void:
	var e := unit(id)
	if e != null and e.anim is InfectedAnim:
		take_gaits(e.anim, bits)
	elif e != null and e.has_method(&"set_net_extra"):
		e.set_net_extra(bits)

func wounds(id: int, code: int) -> void:
	var e := unit(id)
	if e != null:
		e.trauma.apply_code(e, code)

func toss(id: int, at: Vector3, velocity: Vector3, fuse: float) -> void:
	var g := EnemyGrenade.new()
	g.fuse = fuse
	g.thrower = unit(id)
	net.world.add_child(g)
	g.global_position = _near(at)
	g.launch(velocity, {"tags": ["enemy_grenade"]})

func receive(r: Wire.Reader) -> void:
	var time := r.f64()
	var centre := r.vec3()
	var n := r.u8()
	if r.bad or not is_finite(time) or not centre.is_finite() or r.left() < n * BYTES:
		return
	net.clock.on_packet(time, net.time())
	for i in n:
		var id := r.u16()
		var s := {"flags": r.u8()}
		s["pos"] = centre + Vector3(r.i16(), r.i16(), r.i16()) / SCALE
		s["yaw"] = r.u8() / 256.0 * TAU
		s["clock"] = r.u8() / 255.0
		s["windup"] = r.u8() / 255.0
		s["seat"] = r.u8() - 1
		s["share"] = r.u8() / 255.0
		s["stagger"] = r.u8()
		var p: Puppet = by_id.get(id)
		if p != null:
			p.push(time, s)
	for i in r.u8():
		var id := r.u16()
		var to := centre + Vector3(r.i16(), r.i16(), r.i16()) / SCALE
		var p: Puppet = by_id.get(id)
		if not r.bad and p != null and is_instance_valid(p.body):
			p.fire(_near(to))

func claim(id: int, amount: float, info: Dictionary) -> void:
	stats["claims"] += 1
	NetShare.ask(self, &"claim_hit", [id, amount, NetInfo.pack(info, net)])
