extends Node3D
## One zombie match for one or two seats: rounds, points, zones, purchases, box, perks, power, traps, power-ups,
## spawn choice and the watchdog that keeps every round finishable. The host runs tick() and use(); a guest only
## mirrors the state through game/net/modes/zombie_mirror.gd.
##
## `crew` owns players, guns and zombies and answers: seats(), body(i), active(i), current(i), tier_of(i, id), needs_ammo(i, id),
## give(i, id), refill(i, id), refill_all(), upgrade(i, tier), perks_changed(i), raise(i, health, bled_out), move_back(i, at), hurt(i, amount, at),
## carry(i, at, velocity) and let_go(i) on a zip line, units(), kind_of(unit), probe(unit), spawn(kind, entry, share, pace), slay(unit, seat, how), harm(unit, seat, amount, from),
## daze(unit, seconds), linger(unit), corpse_at(unit), recall(unit), reenter(unit, entry).
const Rules := preload("res://game/modes/survival_rules.gd")
const Site := preload("res://game/world/survival_site.gd")
const Barricade := preload("res://game/modes/survival_barricade.gd")
const Pickup := preload("res://game/modes/survival_perk.gd")
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const Jobs := preload("res://game/modes/survival_jobs.gd")
const ZoneEvents := preload("res://game/modes/survival_events.gd")
static var TUNE := Rules.TUNE

const PACE := &"zombie_pace"          ## meta of every zombie: Rules.Pace, also the choice of gait
const PAID := &"zombie_paid"          ## meta: hits already paid
const BASE := &"zombie_speed"         ## meta: his own speed before a scream or the last rush
const URGED := &"net_zombie_urged"        ## meta: match time until which a scream drives him
const SCREAM := &"net_zombie_scream"      ## meta of a screamer: {wait, left}
const MAIMED := &"zombie_maimed"      ## meta: lost an arm or a leg, stands outside the alive limit

enum Phase { REST, FIGHT, OVER }
enum Box { IDLE, ROLL, READY, LEAVE }

signal round_began(number: int)
signal round_cleared(number: int)
signal sold(seat: int, text: String, cost: int, ok: bool)
signal announced(text: String, tone: StringName)     ## tone: good, warn, info
signal ended()
signal last_kill(at: Vector3)          ## the last zombie of the round has just died
signal rest_ending(seconds: int)       ## 3, 2, 1 before a round starts
signal tyrant_came(unit: Node3D)
signal power_came(at: Vector3)
signal rise_warned(at: Vector3)
signal special(what: StringName, unit: Node3D, at: Vector3)     ## howl, choke, scream, swell, burst: pictures and sounds on both PCs

var crew: Node
var map: Node3D
var site: Site
var host := true
var density := 1.0
var clock := 0.0
var rng := RandomNumberGenerator.new()

var wave := 1
var phase := Phase.REST
var rest_left := 0.0
var bonus := 0                       ## what the last finished round paid, for the stamp on the HUD
var eager: Array[bool] = []          ## per seat: wants the next round now
var _ready_hold: Array[float] = []
var _rest_told := 0
var quota := 0
var kills := 0
var issued := 0                      ## arrivals this round, returns included
var points: Array[int] = []
var perks: Array = []                ## per seat: Array[StringName]
var down: Array[bool] = []
var gone: Array[bool] = []           ## bled out, back next round
var bleed: Array[float] = []
var revive: Array[float] = []        ## 0..1
var focus: Array[int] = []           ## station index, -1 none, REVIVE for the partner
var progress: Array[float] = []
var boards_paid: Array[int] = []
var winds_used := 0                  ## solo Second Wind purchases
const REVIVE := -2

var zones := {}                      ## id -> {name, boxes, open, near: Array}
var doors: Array[Dictionary] = []
var windows: Array[Dictionary] = []  ## {zone, outside, inside, sill, gate, ready, unit}
var risers: Array[Dictionary] = []
var traps: Array[Dictionary] = []    ## {.., left, cool, seat}
var stations: Array[Dictionary] = []
var power := false
var breakers: Array[Dictionary] = [] ## {id, zone, pos, yaw, on, wakes, text}: optional, each wakes one thing: &"traps" or the id of a zip line
var zips: Array[Dictionary] = []     ## {id, zones, path (world), length, left, cool, seat, fled}: one way, left > 0 while somebody rides
var jobs: Jobs
var events: ZoneEvents
var _event_due := -1.0
var _job_due := -1.0                 ## clock at which the job of the round is handed out, after the round title
var box := {"spot": 0, "state": Box.IDLE, "t": 0.0, "gun": -1, "seat": -1, "uses": 0, "limit": 5}
var one_hit_left := 0.0
const CLEAR_TIME := 0.3          ## s over which the clear bonus kills
var _clearing: Array = []        ## zombies the clear bonus still has to kill, nearest first
var _clear_step := 0.0
var _clear_wait := 0.0
var double_left := 0.0
var drops: Array[Dictionary] = []    ## {kind, node, age}

var grenades: Array[int] = []        ## per seat
var _armed: Array[bool] = []
var _was_held: Array[bool] = []      ## the press edge can get lost (key goes down in the pause menu), the hold cannot
var _spawn_left := 0.0
var _pending: Array[Dictionary] = [] ## risers under warning: {entry, kind, share, due}
var _returns: Array[Dictionary] = [] ## recalled zombies: {kind, share}
var _last_side := Vector3.ZERO        ## direction of the last arrival as the first player sees it
var _drops_round := 0
var _dry_kills := 0
var _bursts: Array[Dictionary] = []  ## fallen bloaters about to burst: {unit, at, due, seat}
var _met := {}                       ## special kinds already announced
var _pack_at := Vector3.INF          ## where the first crawler of a pack came in, the others follow close by
var _pack_from := {}
var _pack_n := 0
var _pack_wait := 0.0
var _slow := 0.0                     ## time since the last slow step
var _watch := {}                     ## unit instance id -> record
var _watch_at := 0.0
var _watch_i := 0
var _quiet := 0.0
var _trap_at := 0.0
var _reach_at := 0.0
var _out_of_reach: Array[float] = []
var moved_back := 0
var recalled := 0                    ## statistics for soak runs
var recall_log: PackedStringArray = []

# ---- setup ----------------------------------------------------------------------------------------------------------
func setup(crew_: Node, map_: Node3D, seed_value: int, start_wave := 1) -> void:
	crew = crew_
	map = map_
	wave = start_wave
	rng.seed = hash([seed_value, "zombie_match"])
	for i in crew.seats():
		points.append(TUNE.start_points)
		grenades.append(TUNE.grenade_start)
		eager.append(false)
		_ready_hold.append(0.0)
		perks.append([] as Array[StringName])
		down.append(false)
		gone.append(false)
		bleed.append(0.0)
		revive.append(0.0)
		focus.append(-1)
		progress.append(0.0)
		boards_paid.append(0)
		_armed.append(false)
		_was_held.append(false)
		_out_of_reach.append(0.0)
	var plan: Dictionary = map.layout()
	HordeWays.gates.clear()
	for z: Dictionary in plan.zones:
		zones[z.id] = {"name": z.name, "boxes": z.boxes, "open": bool(z.start), "near": [], "roof": bool(z.get("roof", true))}
	for d: Dictionary in plan.doors:
		var door := d.duplicate()
		door.open = false
		doors.append(door)
	for w: Dictionary in plan.windows:
		var entry := w.duplicate()
		entry.outside = map.to_global(w.outside)
		entry.inside = map.to_global(w.inside)
		entry.ready = 0.0
		entry.rise = false
		var gate := Barricade.new()
		gate.setup(map, entry.outside, entry.inside, float(w.sill))
		entry.gate = gate
		windows.append(entry)
	for r: Dictionary in plan.risers:
		risers.append({"zone": r.zone, "inside": map.to_global(r.pos), "outside": map.to_global(r.pos), "ready": 0.0, "rise": true})
	for t: Dictionary in plan.traps:
		var trap := t.duplicate()
		trap.left = 0.0
		trap.cool = 0.0
		trap.seat = 0
		if trap.kind == &"press" and ResourceLoader.exists(Site.PRESS_FRAME):
			# Two crusher frames side by side. Only the floor under their blocks is dangerous.
			var c: Vector3 = trap.area.get_center()
			trap.area = AABB(Vector3(c.x - 2.72, trap.area.position.y, c.z - 0.95), Vector3(5.44, trap.area.size.y, 1.9))
		traps.append(trap)
	for b: Dictionary in plan.get("breakers", []):
		var breaker := b.duplicate()
		breaker.on = false
		breaker.wakes = &"traps"
		breaker.text = "TRAPS WITHOUT MAIN POWER"
		for z: Dictionary in plan.get("zip_lines", []):
			if b.zone in z.zones:
				breaker.wakes = z.id
				breaker.text = "ZIP LINE TO THE %s" % str(zones[z.zones[-1]].name).to_upper()
		breakers.append(breaker)
	for z: Dictionary in plan.get("zip_lines", []):
		var line := z.duplicate()
		var path := PackedVector3Array()
		line.length = 0.0
		for p: Vector3 in z.path:
			path.append(map.to_global(p))
			if path.size() > 1:
				line.length += path[-1].distance_to(path[-2])
		line.path = path
		line.left = 0.0
		line.cool = 0.0
		line.seat = -1
		line.fled = false
		zips.append(line)
	jobs = Jobs.new(self)
	events = ZoneEvents.new(self)
	box.limit = rng.randi_range(TUNE.box_uses.x, TUNE.box_uses.y)
	site = Site.new()
	site.name = "Stations"
	add_child(site)
	site.setup(self, plan)
	for id: StringName in zones:
		map.set_zone_open(id, zones[id].open)
	rest_left = TUNE.first_rest
	site.refresh()

func to_map(world: Vector3) -> Vector3:
	return map.to_local(world)

func zone_at(world: Vector3) -> StringName:
	var p := map.to_local(world) + Vector3.UP * 0.3
	for id: StringName in zones:
		for b: AABB in zones[id].boxes:
			if b.has_point(p):
				return id
	return &""

func zone_open(id: StringName) -> bool:
	return zones.has(id) and zones[id].open

func open_door(index: int) -> bool:
	if index < 0 or index >= doors.size() or doors[index].open:
		return false
	var d := doors[index]
	d.open = true
	var node: Node3D = map.door_node(d.id)
	if is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)   # leave the tree now: navigation opens in this tick
		node.queue_free()
	d.opened = &"" if zone_open(d.zones[0]) and zone_open(d.zones[1]) else (d.zones[1] if zone_open(d.zones[0]) else d.zones[0])
	for id: StringName in d.zones:
		zones[id].open = true
		map.set_zone_open(id, true)
	zones[d.zones[0]].near.append(d.zones[1])
	zones[d.zones[1]].near.append(d.zones[0])
	HordeWays.gates.append(map.to_global(d.pos))
	site.refresh()
	return true

# ---- round loop -----------------------------------------------------------------------------------------------------
func tick(dt: float) -> void:
	clock += dt
	present(dt)
	_carry_rider()
	_tell_rest()
	if not host or phase == Phase.OVER:
		return
	one_hit_left = maxf(0.0, one_hit_left - dt)
	double_left = maxf(0.0, double_left - dt)
	_tick_box(dt)
	_tick_traps(dt)
	_tick_clear(dt)
	_tick_down(dt)
	_tick_drops(dt)
	_tick_bursts()
	_tick_zips(dt)
	if phase == Phase.REST:
		rest_left -= dt
		if rest_left <= 0.0:
			_begin_round()
		return
	var alive: Array = crew.units()
	if kills >= quota and alive.is_empty() and _pending.is_empty() and _bursts.is_empty():
		_clear_round()
		return
	_spawn(dt, alive)
	_guard(dt, alive)
	_check_reach(dt)
	_slow += dt
	if _slow < TUNE.slow_step:
		return
	if _job_due >= 0.0 and clock >= _job_due:
		_job_due = -1.0
		jobs.begin(wave)
	jobs.tick(_slow)
	if _event_due >= 0.0 and clock >= _event_due:
		_event_due = -1.0
		events.begin(wave)
	events.tick(_slow)
	_drive(_slow, alive)
	_slow = 0.0

## Counts the last seconds of a pause down, on both PCs.
func _tell_rest() -> void:
	var now := ceili(rest_left) if phase == Phase.REST and rest_left > 0.0 and rest_left <= TUNE.rest_last else 0
	if now != _rest_told:
		_rest_told = now
		if now > 0:
			rest_ending.emit(now)

## The key for an early start. Works in a pause only. Both have to hold it, whoever is out counts as ready.
func hurry(i: int, held: bool, dt: float) -> void:
	if phase != Phase.REST or eager[i] or rest_left <= TUNE.rest_last:
		_ready_hold[i] = 0.0
		return
	_ready_hold[i] = _ready_hold[i] + dt if held else 0.0
	if _ready_hold[i] < TUNE.ready_hold:
		return
	eager[i] = true
	cue(&"ready", crew.body(i).global_position)
	for j in crew.seats():
		if not eager[j] and not gone[j]:
			return
	rest_left = TUNE.rest_last

func ready_share(i: int) -> float:
	return 1.0 if eager[i] else clampf(_ready_hold[i] / TUNE.ready_hold, 0.0, 1.0)

func power_at() -> Vector3:
	for s in stations:
		if s.kind == &"power":
			return s.at
	return Vector3.ZERO

func remaining() -> int:
	return maxi(0, quota - kills)

func _begin_round() -> void:
	phase = Phase.FIGHT
	kills = 0
	issued = 0
	_drops_round = 0
	_quiet = 0.0
	_watch.clear()
	_returns.clear()
	_pending.clear()
	boards_paid.fill(0)
	if wave > 1:
		for i in crew.seats():
			grenades[i] = mini(TUNE.grenade_limit, grenades[i] + TUNE.grenade_round)
	quota = Rules.quota(wave, crew.seats(), density)
	_spawn_left = 0.4
	jobs.stop()
	_job_due = clock + 2.6
	_event_due = clock + TUNE.event_delay
	round_began.emit(wave)

func _clear_round() -> void:
	phase = Phase.REST
	rest_left = Rules.rest(wave)
	eager.fill(false)
	_ready_hold.fill(0.0)
	bonus = Rules.clear_value(wave) * (2 if double_left > 0.0 else 1)
	_job_due = -1.0
	_event_due = -1.0
	events.stop(true)
	jobs.end_round()
	for i in crew.seats():
		pay(i, Rules.clear_value(wave))
	round_cleared.emit(wave)
	wave += 1
	for i in crew.seats():
		if down[i] and crew.seats() > 1:
			_raise(i)

# ---- spawning -------------------------------------------------------------------------------------------------------
func _spawn(dt: float, alive: Array) -> void:
	for j in range(_pending.size() - 1, -1, -1):
		var item := _pending[j]
		if item.due > clock:
			continue
		_pending.remove_at(j)
		if _clear_of_players(item.entry.inside, TUNE.riser_clearance * 0.45):
			_release(item)
		else:
			# Someone walked onto the hatch. The arrival keeps its place in the round.
			_returns.append(item)
	_spawn_left -= dt
	var maimed := mini(TUNE.maimed_extra, alive.filter(func(u: Node3D) -> bool: return u.has_meta(MAIMED)).size())
	var open_slots := mini(Rules.alive_limit(wave, crew.seats()) + maimed, quota - kills) - alive.size() - _pending.size()
	if open_slots <= 0 or _spawn_left > 0.0:
		return
	var crawler := _returns.is_empty() and Rules.kind(wave, issued) == Rules.Kind.CRAWLER
	if not crawler:
		_pack_at = Vector3.INF
	elif not _pack_at.is_finite() and _pack_wait < TUNE.crawler_wait and alive.size() > 2 and open_slots < Rules.crawlers(wave):
		_pack_wait += dt             # they come together or not at all
		return
	var entry := _pack_entry() if crawler else pick_entry()
	if entry.is_empty():
		_spawn_left = 0.25
		return
	_spawn_left = Rules.gap(wave, crew.seats()) * events.haste()
	if crawler:
		_pack_wait = 0.0
		_spawn_left = 0.25
	var item := {}
	if not _returns.is_empty():
		item = _returns.pop_back()
	else:
		var what := Rules.kind(wave, issued)
		item = {"kind": what, "share": 1.0, "pace": Rules.pace(wave, issued)}
		issued += 1
	item.entry = entry
	entry.ready = clock + TUNE.window_cooldown
	if entry.rise:
		item.due = clock + TUNE.riser_warning
		_pending.append(item)
		site.warn_riser(entry.inside)
		rise_warned.emit(entry.inside)
	else:
		_release(item)

func _release(item: Dictionary) -> void:
	_quiet = 0.0
	var unit: Node3D = crew.spawn(item.kind, item.entry, item.share, item.pace)
	var cfg: Variant = unit.get("config")
	if cfg is EnemyConfig:
		unit.set_meta(BASE, cfg.run_speed)
	if item.kind in HELLO and not _met.has(item.kind):
		_met[item.kind] = true
		announce(HELLO[item.kind], &"warn")

const HELLO := {Rules.Kind.CRAWLER: "CRAWLERS   /   AIM LOW", Rules.Kind.BLOATER: "BLOATER   /   IT BURSTS, KEEP AWAY",
	Rules.Kind.SCREAMER: "SCREAMER   /   SHOOT IT BEFORE IT SCREAMS"}

# ---- special zombies and speed ----------------------------------------------------------------------------------------
## Screams, and the speed of every zombie: his own, faster after a scream, faster again as one of the last of the round.
func _drive(dt: float, alive: Array) -> void:
	for unit: Node3D in alive:
		if is_instance_valid(unit) and crew.kind_of(unit) == Rules.Kind.SCREAMER:
			_tick_screamer(dt, unit)
	var rush := remaining() <= TUNE.straggler_count and wave >= TUNE.straggler_first
	for unit: Node3D in alive:
		if not is_instance_valid(unit) or not unit.has_meta(BASE):
			continue
		var speed: float = unit.get_meta(BASE)
		if clock < float(unit.get_meta(URGED, -1.0)):
			speed *= TUNE.scream_factor
		if rush and not unit.has_meta(MAIMED):
			speed = maxf(speed * TUNE.straggler_pace, TUNE.straggler_least)
		if screaming(unit):
			speed = 0.2
		unit.config.run_speed = speed
		unit.config.walk_speed = speed * 0.8

func screaming(unit: Node3D) -> bool:
	return unit.has_meta(SCREAM) and float(unit.get_meta(SCREAM).left) > 0.0

func _tick_screamer(dt: float, unit: Node3D) -> void:
	if not unit.has_meta(SCREAM):
		unit.set_meta(SCREAM, {"wait": 1.5, "left": 0.0})
	var s: Dictionary = unit.get_meta(SCREAM)
	var state: Dictionary = crew.probe(unit)
	if state.busy or state.entering:
		if s.left > 0.0:
			_choke(unit)
		return
	if s.left > 0.0:
		s.left -= dt
		if s.left <= 0.0:
			scream(unit.global_position)
			special.emit(&"scream", unit, unit.global_position)
		return
	s.wait -= dt
	if s.wait > 0.0:
		return
	var prey := _nearest(unit.global_position)
	if prey.is_finite() and prey.distance_to(unit.global_position) <= TUNE.scream_range and _sees(unit.global_position + Vector3.UP * 1.7, prey + Vector3.UP * 1.4):
		s.wait = TUNE.scream_pause
		s.left = TUNE.scream_windup
		special.emit(&"howl", unit, unit.global_position)

func _choke(unit: Node3D) -> void:
	var s: Dictionary = unit.get_meta(SCREAM)
	s.left = 0.0
	s.wait = TUNE.scream_choke
	special.emit(&"choke", unit, unit.global_position)

## Everybody near it runs faster for a while. Runs on both PCs, so that both see who is driven.
func scream(at: Vector3) -> void:
	for other: Node3D in crew.units():
		if not crew.kind_of(other) in [Rules.Kind.TYRANT, Rules.Kind.SCREAMER] and other.global_position.distance_to(at) <= TUNE.scream_reach:
			other.set_meta(URGED, clock + TUNE.scream_seconds)

## A bloater falls, swells for a moment and bursts. It hurts everybody near it, the dead and the living.
func _tick_bursts() -> void:
	for j in range(_bursts.size() - 1, -1, -1):
		var b := _bursts[j]
		if clock < b.due:
			continue
		_bursts.remove_at(j)
		var body: Node3D = b.unit if is_instance_valid(b.unit) else null
		var at: Vector3 = crew.corpse_at(body) if body != null else b.at
		special.emit(&"burst", body, at)
		for unit: Node3D in crew.units().duplicate():
			if is_instance_valid(unit) and unit.global_position.distance_to(at) <= TUNE.burst_radius and not crew.probe(unit).entering:
				crew.harm(unit, b.seat, TUNE.burst_zombie, at)
		for i in crew.seats():
			if crew.active(i):
				var away: float = crew.body(i).global_position.distance_to(at)
				if away <= TUNE.burst_radius:
					crew.hurt(i, TUNE.burst_player * (1.0 - 0.5 * away / TUNE.burst_radius), at)

## Crawlers break out of the floor side by side. Where a zone has no hatch they take the windows next to each other.
func _pack_entry() -> Dictionary:
	if not _pack_at.is_finite():
		_pack_n = 0
		var first := pick_entry(Vector3.INF, true)
		if not first.is_empty():
			_pack_at = first.inside
			_pack_from = first
		return first
	_pack_n += 1
	if not _pack_from.get("rise", false):
		return pick_entry(_pack_at)
	var nav := get_world_3d().navigation_map
	for k in 6:
		var turn := TAU * (_pack_n + k) / 6.0
		var at: Vector3 = _pack_at + Vector3(sin(turn), 0, cos(turn)) * (1.1 if _pack_n < 6 else 2.0)
		var foot := NavigationServer3D.map_get_closest_point(nav, at)
		if foot.distance_to(at) < 0.35 and _clear_of_players(foot, TUNE.riser_clearance * 0.45):
			var spot := _pack_from.duplicate()
			spot.inside = foot
			spot.outside = foot
			return spot
	return pick_entry(_pack_at)

func _clear_of_players(at: Vector3, distance: float) -> bool:
	for i in crew.seats():
		if crew.body(i) != null and (crew.body(i) as Node3D).global_position.distance_to(at) < distance:
			return false
	return true

## Open zones only, the player's own zone and its open neighbours first, nearest entries preferred with some spread.
## `by`: as close to this place as possible, for a pack. `low`: rather out of the floor than through a window.
func pick_entry(by := Vector3.INF, low := false) -> Dictionary:
	var near := {}
	var spots: Array[Vector3] = []
	for i in crew.seats():
		if not crew.active(i):
			continue
		var p: Vector3 = crew.body(i).global_position
		spots.append(p)
		var id := zone_at(p)
		if id != &"":
			near[id] = true
			for other: StringName in zones[id].near:
				near[other] = true
	if spots.is_empty():
		return {}
	var best := {}
	var best_score := INF
	for entry: Dictionary in windows + risers:
		if not zone_open(entry.zone) or entry.ready > clock:
			continue
		var d := INF
		for p in spots:
			d = minf(d, p.distance_to(entry.inside))
		if d < (TUNE.riser_clearance if entry.rise else TUNE.window_clearance):
			continue
		if entry.rise and d < 22.0 and _in_view(entry.inside):
			continue
		var side: Vector3 = (entry.inside - spots[0]) * Vector3(1, 0, 1)
		# Arrivals change sides: whoever only watches one direction gets company from another.
		var same := 22.0 if side.normalized().dot(_last_side) > 0.5 else 0.0
		var score := d + same + rng.randf() * 12.0 + (0.0 if near.has(entry.zone) else 60.0) + (25.0 if d > TUNE.spawn_reach else 0.0)
		if by.is_finite():
			score = by.distance_to(entry.inside) + (0.0 if near.has(entry.zone) else 60.0)
		if low and entry.rise:
			score -= 30.0
		if score < best_score:
			best_score = score
			best = entry
	if not best.is_empty():
		_last_side = ((best.inside - spots[0]) * Vector3(1, 0, 1)).normalized()
	return best

func _in_view(at: Vector3) -> bool:
	for i in crew.seats():
		if not crew.active(i):
			continue
		var eye: Vector3 = crew.eye(i)
		var to := at + Vector3.UP - eye
		if crew.aim(i).dot(to.normalized()) > 0.45 and _sees(eye, at + Vector3.UP):
			return true
	return false

func _sees(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()

# ---- watchdog -------------------------------------------------------------------------------------------------------
## Every zombie must be able to reach a player. Lost ones leave without paying and come back through a valid entry.
func _guard(dt: float, alive: Array) -> void:
	_quiet += dt
	_watch_at -= dt
	if _watch_at > 0.0 or alive.is_empty():
		return
	_watch_at = 0.2
	for n in mini(3, alive.size()):
		_watch_i = (_watch_i + 1) % alive.size()
		_check(alive[_watch_i], alive.size())

func _check(unit: Node3D, count: int) -> void:
	if not is_instance_valid(unit):
		return
	var id := unit.get_instance_id()
	var at := unit.global_position
	var rec: Dictionary = _watch.get(id, {})
	if rec.is_empty():
		rec = {"last": clock, "lost": 0.0, "stuck": 0.0, "astray": 0.0, "best": INF, "anchor": at, "prey": Vector3.INF, "busy": 0.0}
		_watch[id] = rec
	var dt: float = clock - rec.last
	rec.last = clock
	var state: Dictionary = crew.probe(unit)     # {busy, entering, attacking, at}
	at = state.get("at", at)
	var inside: AABB = map.bounds.grow(2.0)
	if not inside.has_point(map.to_local(at)):
		_recall(unit, "outside the map", at)
		return
	if state.busy or state.entering:
		rec.busy += dt
		if rec.busy > (TUNE.stuck_seconds if state.busy else 20.0):
			_recall(unit, "never finished its entry or fall", at)
		return
	rec.busy = 0.0
	var prey := _nearest(at)
	if not prey.is_finite():
		return
	var nav := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(nav) == 0:
		return
	var foot := NavigationServer3D.map_get_closest_point(nav, at)
	var goal := NavigationServer3D.map_get_closest_point(nav, prey)
	var gap := foot.distance_to(at)
	if gap > 0.95:
		# Knocked back through a window: climb in again instead of vanishing.
		for w in windows:
			if at.distance_to(w.outside) < 3.0 and (at - w.inside).dot(w.outside - w.inside) > 0.0 \
					and absf((at - w.outside).dot((w.outside - w.inside).normalized())) < 1.6:
				crew.reenter(unit, w)
				return
	var path := NavigationServer3D.map_get_path(nav, foot, goal, true)
	var reaches := not path.is_empty() and path[-1].distance_to(goal) < 1.2
	rec.lost = rec.lost + dt if gap > 0.95 or not reaches else 0.0
	if rec.lost > TUNE.lost_seconds:
		_recall(unit, "no way to a player, nav gap %.1f" % gap, at)
		return
	var length := 0.0
	for k in range(1, path.size()):
		length += path[k - 1].distance_to(path[k])
	if state.attacking or at.distance_to(rec.anchor) > 1.4 or length < 2.6:
		rec.anchor = at
		rec.stuck = 0.0
	else:
		rec.stuck += dt
	if length < rec.best - 1.0 or length < 5.0 or not rec.prey.is_finite() or rec.prey.distance_to(prey) > 6.0:
		rec.best = length
		rec.prey = prey
		rec.astray = 0.0
	else:
		rec.astray += dt
	if rec.stuck > TUNE.stuck_seconds:
		_recall(unit, "stuck, %.1f m to go" % length, at)
	elif rec.astray > TUNE.astray_seconds:
		_recall(unit, "never closer, %.1f m to go" % length, at)
	elif _quiet > TUNE.quiet_seconds and count <= 3 and length > 12.0:
		_quiet = 0.0
		_recall(unit, "straggler, %.1f m to go" % length, at)

func _recall(unit: Node3D, why: String, at: Vector3) -> void:
	recalled += 1
	recall_log.append("round %d: %s at %s" % [wave, why, at.snapped(Vector3.ONE * 0.1)])
	_watch.erase(unit.get_instance_id())
	if unit.has_meta(MAIMED):
		unit.injury.left = 0.0      # a crawler that gets nowhere bleeds out here, it never comes back with all its limbs
		return
	_returns.append({"kind": crew.kind_of(unit), "share": crew.health_share(unit), "pace": int(unit.get_meta(PACE, Rules.Pace.WALK))})
	_spawn_left = minf(_spawn_left, 0.2)
	crew.recall(unit)

## A player on a spot no zombie can strike (behind a wall, on a roof) would hold a round forever. After a few seconds
## he is set back on the walkable floor next to it.
func _check_reach(dt: float) -> void:
	_reach_at -= dt
	if _reach_at > 0.0:
		return
	_reach_at = 0.5
	var nav := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(nav) == 0:
		return
	for i in crew.seats():
		if not crew.active(i) or ride_of(i) >= 0:
			_out_of_reach[i] = 0.0
			continue
		var at: Vector3 = crew.body(i).global_position
		var foot := NavigationServer3D.map_get_closest_point(nav, at)
		var safe := foot.distance_to(at) < 0.8 or (foot.distance_to(at) < 2.2 and _sees(foot + Vector3.UP * 1.2, at + Vector3.UP))
		_out_of_reach[i] = 0.0 if safe else _out_of_reach[i] + 0.5
		if _out_of_reach[i] >= TUNE.unreachable_seconds:
			_out_of_reach[i] = 0.0
			moved_back += 1
			crew.move_back(i, foot + Vector3.UP * 0.1)
			announce("OUT OF REACH   /   BACK TO THE FLOOR", &"warn")

func _nearest(at: Vector3) -> Vector3:
	var best := Vector3.INF
	var d := INF
	for i in crew.seats():
		if crew.active(i):
			var p: Vector3 = crew.body(i).global_position
			if p.distance_squared_to(at) < d:
				d = p.distance_squared_to(at)
				best = p
	return best

# ---- points and kills -----------------------------------------------------------------------------------------------
func pay(seat: int, amount: int) -> void:
	if seat >= 0 and seat < points.size() and amount > 0:
		points[seat] += amount * (2 if double_left > 0.0 else 1)

## A shot that hurt but did not kill. One zombie pays for a few of them only, so a tough one is no bank.
func hit(seat: int, unit: Node3D) -> void:
	_quiet = 0.0
	var paid := int(unit.get_meta(PAID, 0))
	if paid < TUNE.paid_hits:
		unit.set_meta(PAID, paid + 1)
		pay(seat, TUNE.hit_points)
	if screaming(unit):
		_choke(unit)
		crew.daze(unit, TUNE.scream_daze)

func has_grenade(seat: int, take := false) -> bool:
	if grenades[seat] <= 0 or down[seat] or phase == Phase.OVER:
		return false
	if take:
		grenades[seat] -= 1
	return true

func limb_off(seat: int) -> void:
	pay(seat, TUNE.limb_points)

func killed(seat: int, unit: Node3D, how: StringName, at: Vector3) -> int:
	_quiet = 0.0
	_watch.erase(unit.get_instance_id())
	if phase != Phase.FIGHT:
		return 0
	kills += 1
	if kills >= quota:
		last_kill.emit(at)
		if crew.seats() == 1:
			crew.linger(unit)
	var what: int = crew.kind_of(unit)
	if what == Rules.Kind.BLOATER and how != &"clear":
		_bursts.append({"unit": unit, "at": at, "due": clock + TUNE.burst_delay, "seat": seat})
		special.emit(&"swell", unit, at)
	jobs.on_kill(how)
	var value := Rules.kill_value(how, what)
	pay(seat, value)
	if kills >= quota and Rules.boss(wave):
		drop(Rules.Drop.AMMO, at)
	elif how != &"clear" and _drops_round < TUNE.drop_limit:
		_dry_kills += 1
		if rng.randf() < TUNE.drop_chance or _dry_kills > TUNE.drop_dry:
			_dry_kills = 0
			_drops_round += 1
			drop(_roll_drop(), at)
	return value

func _roll_drop() -> int:
	var bag := [Rules.Drop.AMMO, Rules.Drop.AMMO, Rules.Drop.ONE_HIT, Rules.Drop.ONE_HIT, Rules.Drop.DOUBLE, Rules.Drop.DOUBLE, Rules.Drop.CLEAR]
	for w in windows:
		if zone_open(w.zone) and w.gate.boards == 0:
			bag.append(Rules.Drop.BOARDS)
			break
	return bag[rng.randi_range(0, bag.size() - 1)]

func drop(kind: int, at: Vector3) -> void:
	var nav := get_world_3d().navigation_map
	var spot := at
	if NavigationServer3D.map_get_iteration_id(nav) > 0:
		spot = NavigationServer3D.map_get_closest_point(nav, at)
		var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.8, spot + Vector3.DOWN * 1.2, 1)
		var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not floor_hit.is_empty():
			spot = floor_hit.position
	add_drop(kind, spot, 0.0)
	Sfx.survival_cue(self, spot, &"perk_drop")

func add_drop(kind: int, spot: Vector3, age: float) -> void:
	var token := Pickup.new()
	token.option = Rules.DROPS[kind].duplicate()
	add_child(token)
	token.global_position = spot
	token.age = age
	drops.append({"kind": kind, "node": token, "age": age})

func remove_drop(index: int) -> void:
	var item := drops[index]
	drops.remove_at(index)
	if is_instance_valid(item.node):
		item.node.queue_free()

func _tick_drops(_dt: float) -> void:
	for j in range(drops.size() - 1, -1, -1):
		var item := drops[j]
		if item.age >= TUNE.drop_seconds:
			remove_drop(j)
			continue
		for i in crew.seats():
			if not crew.active(i):
				continue
			var offset: Vector3 = crew.body(i).global_position - item.node.global_position
			if Vector2(offset.x, offset.z).length() < TUNE.drop_radius and absf(offset.y) < 2.2:
				var kind: int = item.kind
				remove_drop(j)
				apply_drop(kind)
				break

func apply_drop(kind: int) -> void:
	match kind:
		Rules.Drop.AMMO:
			crew.refill_all()
		Rules.Drop.ONE_HIT:
			one_hit_left = TUNE.effect_seconds
		Rules.Drop.DOUBLE:
			double_left = TUNE.effect_seconds
		Rules.Drop.CLEAR:
			# A dozen kills in one tick cost 30 to 47 ms. One after the other from the inside out they cost nothing visible.
			var from: Vector3 = crew.body(0).global_position if crew.body(0) else Vector3.ZERO
			_clearing = crew.units().filter(func(unit: Node3D) -> bool: return crew.kind_of(unit) != Rules.Kind.TYRANT)
			_clearing.sort_custom(func(a: Node3D, b: Node3D) -> bool:
				return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
			_clear_step = CLEAR_TIME / maxf(1.0, _clearing.size())
			_clear_wait = 0.0
			for i in crew.seats():
				pay(i, TUNE.clear_points)
		Rules.Drop.BOARDS:
			for w in windows:
				if zone_open(w.zone):
					w.gate.restore()
			for i in crew.seats():
				pay(i, TUNE.board_up_points)
	announce("%s   /   %s" % [Rules.DROPS[kind].name, Rules.DROPS[kind].note], &"good")
	cue(&"max_ammo" if kind == Rules.Drop.AMMO else &"perk", crew.body(0).global_position if crew.body(0) else Vector3.ZERO)

func _tick_clear(dt: float) -> void:
	_clear_wait -= dt
	while _clear_wait <= 0.0 and not _clearing.is_empty():
		_clear_wait += _clear_step
		var unit: Variant = _clearing.pop_front()
		if is_instance_valid(unit) and crew.units().has(unit):      # not killed or taken back in the meantime
			crew.slay(unit, -1, &"clear")

signal cued(name: StringName, at: Vector3)
func cue(name_: StringName, at: Vector3) -> void:
	play_cue(name_, at)
	cued.emit(name_, at)

func play_cue(name_: StringName, at: Vector3) -> void:
	Sfx.survival_cue(self, at, name_)

func announce(text: String, tone: StringName) -> void:
	announced.emit(text, tone)

# ---- purchases ------------------------------------------------------------------------------------------------------
func has_perk(seat: int, id: StringName) -> bool:
	return perks[seat].has(id)

## What station `s` offers seat i right now. {} = nothing. `idle` = text only, no hold.
func quote(i: int, s: Dictionary) -> Dictionary:
	if s.kind in [&"gun", &"grenade", &"perk", &"box", &"upgrade", &"trap"] and events.dark(s.zone):
		return {"name": "BLACKOUT", "note": "%d s" % ceili(events.left), "idle": true}
	match s.kind:
		&"breaker":
			var b := breakers[s.ref]
			return {} if b.on else {"action": "", "name": "SWITCH ON", "cost": 0, "note": b.text}
		&"zip":
			var line := zips[s.ref]
			if not awake(line.id):
				return {"name": "ZIP LINE", "note": "ITS BREAKER IS OFF", "idle": true}
			for id: StringName in line.zones:
				if not zone_open(id):
					return {"name": "ZIP LINE", "note": "OPEN THE %s FIRST" % str(zones[id].name).to_upper(), "idle": true}
			if line.left > 0.0 or line.cool > 0.0:
				return {"name": "ZIP LINE", "note": "IN USE" if line.left > 0.0 else "READY IN %d s" % ceili(line.cool), "idle": true}
			return {"action": "RIDE", "name": "ZIP LINE TO %s" % str(zones[line.zones[-1]].name).to_upper(), "cost": 0}
		&"door":
			var d := doors[s.ref]
			if d.open or not (zone_open(d.zones[0]) or zone_open(d.zones[1])):
				return {}
			return {"action": "", "name": d.label, "cost": int(d.cost)}
		&"gun":
			var tier: int = crew.tier_of(i, s.id)
			var title: String = site.gun(s.id).display_name
			if tier >= 0:
				if not crew.needs_ammo(i, s.id):
					return {"name": title, "note": "AMMO FULL", "idle": true}
				return {"action": "AMMO", "name": title, "cost": Rules.ammo_cost(s.id, tier), "ammo": true}
			return {"action": "BUY", "name": title, "cost": int(Rules.GUN_COST[s.id])}
		&"grenade":
			if grenades[i] >= TUNE.grenade_limit:
				return {"name": "GRENADE", "note": "%d OF %d" % [grenades[i], TUNE.grenade_limit], "idle": true}
			return {"action": "BUY", "name": "GRENADE", "cost": int(TUNE.grenade_cost), "note": "%d OF %d" % [grenades[i], TUNE.grenade_limit]}
		&"perk":
			var perk: Dictionary = Rules.PERKS[s.ref]
			if has_perk(i, perk.id):
				return {"name": perk.name, "note": "ACTIVE", "idle": true}
			if not power and not (perk.id == &"wind" and crew.seats() == 1):
				return {"name": perk.name, "note": no_power(), "idle": true}
			if perks[i].size() >= TUNE.perk_limit:
				return {"name": perk.name, "note": "LIMIT %d" % TUNE.perk_limit, "idle": true}
			if perk.id == &"wind" and crew.seats() == 1 and winds_used >= TUNE.self_revives:
				return {"name": perk.name, "note": "SOLD OUT", "idle": true}
			return {"action": "BUY", "name": perk.name, "cost": int(perk.cost), "desc": perk.desc if perk.id != &"wind" else ("SELF REVIVE" if crew.seats() == 1 else "REVIVE TWICE AS FAST")}
		&"box":
			if s.ref != box.spot or box.state == Box.LEAVE:
				return {}
			if box.state == Box.ROLL:
				return {"name": "SUPPLY CRATE", "note": "SORTING", "idle": true}
			if box.state == Box.READY:
				var weapon: String = site.gun(box_gun()).display_name
				if box.seat != i:
					return {"name": weapon, "note": "PARTNER'S PICK", "idle": true}
				var offer := {"action": "TAKE", "name": weapon, "cost": 0, "note": "%d s" % ceili(TUNE.box_claim - box.t)}
				if Kiln.about(box_gun()) != "":
					offer["desc"] = Kiln.about(box_gun()).to_upper()
				return offer
			return {"action": "OPEN", "name": "SUPPLY CRATE", "cost": int(TUNE.box_cost), "desc": "RANDOM GUN"}
		&"power":
			return {} if power else {"action": "", "name": "SWITCH THE POWER ON", "cost": 0}
		&"upgrade":
			var gun: WeaponDef = crew.current(i)
			if gun == null:
				return {}
			if not power:
				return {"name": "REFIT PRESS", "note": no_power(), "idle": true}
			var next := Kiln.quote(gun, i)
			if next.is_empty():
				return {"name": gun.display_name, "note": "MAX TIER", "idle": true}
			return {"action": "REFIT", "name": "%s TO TIER %d" % [gun.display_name, next.tier], "cost": int(next.cost), "tier": next.tier, "key": gun.id}
		&"trap":
			var t := traps[s.ref]
			var label: String = {&"arc": "ARC GRID", &"press": "DROP PRESS", &"fire": "BURNERS"}.get(t.kind, "TRAP")
			if not power and not awake(&"traps"):
				return {"name": label, "note": no_power(), "idle": true}
			if t.left > 0.0:
				return {"name": label, "note": "RUNNING %d s" % ceili(t.left), "idle": true}
			if t.cool > 0.0:
				return {"name": label, "note": "READY IN %d s" % ceili(t.cool), "idle": true}
			return {"action": "START", "name": label, "cost": int(TUNE.trap_cost)}
		&"window":
			var gate: Barricade = windows[s.ref].gate
			if gate.boards >= Barricade.ANGLES.size() or not zone_open(windows[s.ref].zone):
				return {}
			var reward := clampi(TUNE.board_cap - boards_paid[i], 0, TUNE.board_points)
			return {"action": "REPAIR", "name": "WINDOW %d/%d" % [gate.boards, Barricade.ANGLES.size()], "cost": 0, "reward": reward}
	return {}

func box_gun() -> StringName:
	return Rules.BOX_POOL.keys()[box.gun] if box.gun >= 0 else &"pistol"

## Whether a breaker for this has been thrown. Things without a breaker are always awake.
func awake(what: StringName) -> bool:
	var asleep := false
	for b in breakers:
		if b.wakes == what:
			if b.on:
				return true
			asleep = true
	return not asleep and what != &"traps"

## Says where the power is, not only that it is missing.
func no_power() -> String:
	for s in stations:
		if s.kind == &"power" and zones.has(s.zone):
			return "POWER: %s" % str(zones[s.zone].name).to_upper()
	return "NO POWER"

func _hold_time(s: Dictionary) -> float:
	match s.kind:
		&"window": return TUNE.repair_seconds
		&"upgrade": return TUNE.forge_hold
		&"power", &"breaker": return TUNE.power_hold
	return TUNE.use_hold

## One host step of seat i's use button. `pressed` is the fresh press. A held button may slide onto a target, but one
## press buys one thing. Boards continue while it stays held.
func use(i: int, eye: Vector3, forward: Vector3, held: bool, pressed: bool, dt: float) -> void:
	if phase == Phase.OVER or not crew.active(i):
		release(i)
		return
	if pressed or (held and not _was_held[i]):
		_armed[i] = true
	_was_held[i] = held
	if not held:
		_armed[i] = false
	var partner := _fallen_near(i, eye)
	if partner >= 0:
		_change_focus(i, REVIVE)
		if held:
			revive[partner] += dt / (TUNE.revive_hold * (0.5 if has_perk(i, &"wind") else 1.0))
			progress[i] = revive[partner]
			if revive[partner] >= 1.0:
				_raise(partner)
				pay(i, TUNE.revive_points)
				_armed[i] = false
				release(i)
				_was_held[i] = true      # the same hold must not buy something next
		else:
			revive[partner] = 0.0
			progress[i] = 0.0
		return
	var index := find_station(i, eye, forward)
	_change_focus(i, index)
	if index < 0:
		return
	var s := stations[index]
	var offer := quote(i, s)
	if offer.is_empty() or offer.get("idle", false) or not held or not _armed[i]:
		progress[i] = 0.0
		return
	if int(offer.cost) > points[i]:
		progress[i] = 0.0
		_armed[i] = false
		sold.emit(i, str(offer.name), int(offer.cost), false)
		cue(&"denied", s.at)
		return
	if progress[i] == 0.0 and s.kind == &"upgrade":
		site.press_start(crew.current(i), int(offer.tier), TUNE.forge_hold)
	progress[i] += dt / _hold_time(s)
	if progress[i] < 1.0:
		return
	progress[i] = 0.0
	if s.kind != &"window":
		_armed[i] = false
	if _commit(i, s, offer):
		points[i] -= int(offer.cost)
		if s.kind != &"window":
			sold.emit(i, str(offer.name), int(offer.cost), true)
	site.refresh()

func release(i: int) -> void:
	_change_focus(i, -1)
	_armed[i] = false
	_was_held[i] = false

func _change_focus(i: int, index: int) -> void:
	if focus[i] == index:
		return
	if focus[i] >= 0 and focus[i] < stations.size() and stations[focus[i]].kind == &"upgrade":
		site.press_cancel()
	if focus[i] == REVIVE:
		revive.fill(0.0)
	focus[i] = index
	progress[i] = 0.0

func prompt(i: int) -> Dictionary:
	if focus[i] == REVIVE:
		return {"action": "REVIVE", "name": "PARTNER", "cost": 0, "hold": progress[i], "note": "%d s" % ceili(bleed[1 - i])}
	if focus[i] < 0 or focus[i] >= stations.size():
		return {}
	var offer := quote(i, stations[focus[i]])
	if not offer.is_empty():
		offer.hold = progress[i]
		offer.kind = stations[focus[i]].kind
	return offer

func find_station(i: int, eye: Vector3, forward: Vector3) -> int:
	var best := -1
	var best_miss := INF
	for index in stations.size():
		var s := stations[index]
		var offset: Vector3 = s.at - eye
		var along := offset.dot(forward)
		if along <= 0.0 or offset.length_squared() > TUNE.use_reach * TUNE.use_reach or offset.dot(s.normal) > -0.02:
			continue
		var miss: float = (offset - forward * along).length() / s.radius
		if miss > 1.0 or miss >= best_miss or quote(i, s).is_empty() or not _sees(eye, s.at):
			continue
		best = index
		best_miss = miss
	return best

func _commit(i: int, s: Dictionary, offer: Dictionary) -> bool:
	match s.kind:
		&"door":
			if not open_door(s.ref):
				return false
			cue(&"door", s.at)
			var d := doors[s.ref]
			announce("%s OPEN" % (str(zones[d.opened].name).to_upper() if d.opened != &"" else "SHORTCUT"), &"info")
		&"gun":
			if offer.has("ammo"):
				crew.refill(i, s.id)
			else:
				crew.give(i, s.id)
			cue(&"buy", s.at)
		&"grenade":
			grenades[i] += 1
			cue(&"buy", s.at)
		&"perk":
			var id: StringName = Rules.PERKS[s.ref].id
			perks[i].append(id)
			if id == &"wind" and crew.seats() == 1:
				winds_used += 1
			crew.perks_changed(i)
			cue(&"perk", s.at)
		&"box":
			if box.state == Box.READY:
				crew.give(i, box_gun())
				_box_state(Box.IDLE)
				cue(&"buy", s.at)
			else:
				_roll_box(i)
				cue(&"forge_start", s.at)
		&"zip":
			var line := zips[s.ref]
			line.seat = i
			line.left = zip_time(line)
			line.fled = events.running() and events.inside(i)
			cue(&"zip_start", s.at)
		&"breaker":
			breakers[s.ref].on = true
			cue(&"breaker", s.at)
			announce("BREAKER ON   /   %s" % breakers[s.ref].text, &"good")
		&"power":
			power = true
			cue(&"power_on", s.at)
			announce("POWER IS BACK   /   PERKS, TRAPS AND THE REFIT PRESS RUN", &"good")
			power_came.emit(s.at)
		&"upgrade":
			if not crew.upgrade(i, int(offer.tier)):
				return false
			site.press_done(int(offer.tier))
			cue(&"forge_claim", s.at)
		&"trap":
			var t := traps[s.ref]
			t.left = TUNE.trap_seconds
			t.kills = 0
			t.seat = i
			cue(&"forge_start", s.at)
		&"window":
			windows[s.ref].gate.mend()
			boards_paid[i] += int(offer.reward)
			pay(i, int(offer.reward))
	return true

# ---- zip lines --------------------------------------------------------------------------------------------------------
## Index of the cable seat i hangs on, or -1.
func ride_of(i: int) -> int:
	for j in zips.size():
		if zips[j].left > 0.0 and zips[j].seat == i:
			return j
	return -1

func zip_time(line: Dictionary) -> float:
	return float(line.length) / TUNE.zip_speed + (TUNE.zip_start + TUNE.zip_brake) * 0.5

func _tick_zips(dt: float) -> void:
	for line in zips:
		if line.left > 0.0:
			line.left -= dt
			if line.left <= 0.0:
				_end_ride(line)
				cue(&"zip_land", line.path[-1])
				if line.fled:
					announce("JUST IN TIME", &"good")
		elif line.cool > 0.0:
			line.cool = maxf(0.0, line.cool - dt)
			if line.cool <= 0.0:
				cue(&"zip_ready", line.path[0])

func _end_ride(line: Dictionary) -> void:
	line.left = 0.0
	line.cool = TUNE.zip_pause

## Way along the cable in metres: gathers speed, runs, brakes before the end.
func zip_way(line: Dictionary) -> float:
	var gone := zip_time(line) - float(line.left)
	if gone < TUNE.zip_start:
		return 0.5 * TUNE.zip_speed / TUNE.zip_start * gone * gone
	if line.left < TUNE.zip_brake:
		return float(line.length) - 0.5 * TUNE.zip_speed / TUNE.zip_brake * line.left * line.left
	return TUNE.zip_speed * (gone - TUNE.zip_start * 0.5)

## Place on the cable `way` metres after its start, and the direction there.
func zip_point(line: Dictionary, way: float) -> Array[Vector3]:
	var rest: float = clampf(way, 0.0, line.length)
	var path: PackedVector3Array = line.path
	for k in range(1, path.size()):
		var step := path[k - 1].distance_to(path[k])
		if rest <= step or k == path.size() - 1:
			return [path[k - 1].lerp(path[k], clampf(rest / step, 0.0, 1.0)), path[k - 1].direction_to(path[k])]
		rest -= step
	return [path[0], Vector3.FORWARD]

var _riding := false
var _way_was := 0.0
## Everybody moves his own body: each PC only carries its own player along the cable.
func _carry_rider() -> void:
	var me := NetShare.seat()
	var on := ride_of(me)
	if on < 0:
		if _riding:
			_riding = false
			crew.let_go(me)
		return
	var line := zips[on]
	var way := zip_way(line)
	if not _riding:
		_way_was = way
	_riding = true
	var at := zip_point(line, way)
	var pace := maxf(0.0, way - _way_was) / maxf(get_physics_process_delta_time(), 0.001)
	_way_was = way
	crew.carry(me, at[0] + Vector3.DOWN * TUNE.zip_hang, at[1] * minf(pace, TUNE.zip_speed))

# ---- box ------------------------------------------------------------------------------------------------------------
func _box_state(state: int) -> void:
	box.state = state
	box.t = 0.0
	if state == Box.IDLE:
		box.gun = -1
		box.seat = -1

func _roll_box(i: int) -> void:
	box.uses += 1
	box.seat = i
	box.gun = -1
	if box.uses < box.limit:
		var ids: Array = Rules.BOX_POOL.keys()
		var weights := PackedFloat32Array()
		for id: StringName in ids:
			weights.append(0.0 if crew.tier_of(i, id) >= 0 else float(Rules.BOX_POOL[id]))
		box.gun = rng.rand_weighted(weights)
	var kept: int = box.gun
	_box_state(Box.ROLL)
	box.gun = kept

func _tick_box(dt: float) -> void:
	if box.state == Box.IDLE:
		return
	box.t += dt
	match box.state:
		Box.ROLL:
			if box.t >= TUNE.box_roll:
				if box.gun < 0:
					# Empty tray: the crate moves on and the buyer gets the points back.
					points[box.seat] += int(TUNE.box_cost)
					_box_state(Box.LEAVE)
					announce("CRATE EMPTY   /   IT MOVES TO ANOTHER ZONE", &"warn")
				else:
					box.state = Box.READY
					box.t = 0.0
		Box.READY:
			if box.t >= TUNE.box_claim:
				_box_state(Box.IDLE)
		Box.LEAVE:
			if box.t >= TUNE.box_move:
				var spots := site.box_count()
				if spots > 1:
					box.spot = (int(box.spot) + rng.randi_range(1, spots - 1)) % spots
				box.uses = 0
				box.limit = rng.randi_range(TUNE.box_uses.x, TUNE.box_uses.y)
				_box_state(Box.IDLE)
				site.refresh()

# ---- traps ----------------------------------------------------------------------------------------------------------
func _tick_traps(dt: float) -> void:
	_trap_at -= dt
	var strike := _trap_at <= 0.0
	if strike:
		_trap_at = 0.3
	for t in traps:
		if t.left <= 0.0:
			t.cool = maxf(0.0, t.cool - dt)
			continue
		t.left -= dt
		if t.left <= 0.0:
			t.left = 0.0
			t.cool = TUNE.trap_cooldown
			continue
		if not strike:
			continue
		var area: AABB = t.area
		for unit: Node3D in crew.units().duplicate():
			if area.has_point(map.to_local(unit.global_position) + Vector3.UP * 0.5) and not crew.probe(unit).entering:
				crew.slay(unit, t.seat, &"trap")
				t.kills = int(t.get("kills", 0)) + 1
				if t.kills >= TUNE.trap_kills:
					t.left = 0.0
					t.cool = TUNE.trap_cooldown
					break
		for i in crew.seats():
			if crew.active(i) and area.has_point(map.to_local(crew.body(i).global_position) + Vector3.UP * 0.5):
				crew.hurt(i, TUNE.trap_player_damage, map.to_global(area.get_center()))

# ---- downed ---------------------------------------------------------------------------------------------------------
## The crew reports a seat without health. Returns true when the seat stays in the match.
func fell(i: int) -> bool:
	if phase == Phase.OVER or down[i]:
		return true
	release(i)
	var on := ride_of(i)
	if on >= 0:
		# Shot off the cable: down on the floor below, never inside a wall.
		_end_ride(zips[on])
		_carry_rider()
		var nav := get_world_3d().navigation_map
		if NavigationServer3D.map_get_iteration_id(nav) > 0:
			crew.move_back(i, NavigationServer3D.map_get_closest_point(nav, crew.body(i).global_position) + Vector3.UP * 0.1)
	var saved: bool = crew.seats() == 1 and has_perk(i, &"wind")
	down[i] = true
	gone[i] = false
	revive[i] = 0.0
	bleed[i] = TUNE.self_revive_seconds if saved else TUNE.bleed_seconds
	var standing := false
	for j in crew.seats():
		standing = standing or not down[j]
	if saved:
		perks[i].erase(&"wind")
		crew.perks_changed(i)
		return true
	perks[i].clear()
	crew.perks_changed(i)
	if not standing:
		phase = Phase.OVER
		ended.emit()
		return false
	return true

func _tick_down(dt: float) -> void:
	for i in crew.seats():
		if not down[i] or gone[i]:
			continue
		if revive[i] <= 0.0 or crew.seats() == 1:
			bleed[i] -= dt
		if bleed[i] <= 0.0:
			if crew.seats() == 1:
				_raise(i)
			else:
				gone[i] = true

func _fallen_near(i: int, eye: Vector3) -> int:
	for j in crew.seats():
		if j == i or not down[j] or gone[j] or crew.body(j) == null:
			continue
		var at: Vector3 = crew.body(j).global_position
		if at.distance_to(crew.body(i).global_position) < TUNE.revive_reach and _sees(eye, at + Vector3.UP * 0.7):
			return j
	return -1

func _raise(i: int) -> void:
	var lost := gone[i]
	down[i] = false
	gone[i] = false
	bleed[i] = 0.0
	revive[i] = 0.0
	crew.raise(i, TUNE.revive_health, lost)

# ---- presentation, both peers ---------------------------------------------------------------------------------------
func present(dt: float) -> void:
	for w in windows:
		w.gate.animate(dt)
	for item in drops:
		item.age += dt
		if is_instance_valid(item.node):
			item.node.age = item.age
			item.node._present()
	site.animate(dt)
