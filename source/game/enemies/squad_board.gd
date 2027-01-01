class_name SquadBoard
extends RefCounted
## Shared blackboard of one room's enemies (one board per spawn parent). Holds the last known player position, who is alive,
## and plans roles: one hostile enemy suppresses while another flanks, everybody retreats once the squad is under
## `retreat_fraction` of its peak strength (rushers never do). Planning (`plan`) is pure and unit tested; the members
## (Rifleman) hand in `squad_entry()` dictionaries and read back an `order`.

enum Order { NONE, SUPPRESS, FLANK, RETREAT, RUSH }

signal callout(kind: StringName, who: Object)

const PLAN_INTERVAL := 0.32
const CONTACT_MEMORY := 6.0
const ADVANCE_COMMITMENT := 3.2
const CALLOUT_GAP := 1.1
const PRIORITY_GAP := 0.3                ## grenade, retreat, man down and incoming calls interrupt chatter
const PRIORITY := [&"grenade", &"retreat", &"man_down", &"incoming"]

# Door discovery is shared across all rooms, including newly streamed ones.
# A one-shot connection reports the position when the collision really clears.
static var _gate_probe_at := 0

static func watch_gates(tree: SceneTree) -> void:
	var frame := Engine.get_physics_frames()
	if frame < _gate_probe_at:
		return
	_gate_probe_at = frame + maxi(1, roundi(PLAN_INTERVAL * Engine.physics_ticks_per_second))
	for fixture in tree.get_nodes_in_group(&"hanging_fixtures"):
		if fixture is RollerDoor and fixture.collision_layer != 0:
			var callback := _gate_opened.bind(fixture)
			if not fixture.opened.is_connected(callback):
				fixture.opened.connect(callback, Object.CONNECT_ONE_SHOT)

static func _gate_opened(door: RollerDoor) -> void:
	var point := door.global_position - Vector3.UP * door.size.y * 0.5
	for actor in door.get_tree().get_nodes_in_group(&"enemy"):
		if actor.has_method("hear_open_gate"):
			actor.call("hear_open_gate", point)

static var _boards := {}
static var epoch := 0                    ## bumped by an origin shift, invalidates cached marker positions
static var _suppressing := {}
static var _firing := {}                 ## member -> token expiry (ms)
const MAX_SHOOTERS := 2
static var shooter_cap := MAX_SHOOTERS   ## Push allows fewer against somebody who runs. Reset with every level
static var shooter_gap := 0.0            ## s of quiet between one gun and the next one, the same
static var _quiet_from := -100000        ## ms, when the last gun was put down
const MAX_SUPPRESSORS := 1               ## extra guns allowed to pin a hidden player (reduced damage, aimed at his last position)
const ROUT_TIME := 7.0                  ## s a broken squad falls back before the survivors regroup and fight on
const WARY_TIME := 14.0                 ## s a squad keeps out of throw lanes after a hazard killed one of them
const BOUND_TIME := 3.0                 ## s per half while closing in across open ground
# Shared across the loaded rooms. A tactical decision already has a bounded
# shortlist of path probes. Keep agent goal changes on a separate allowance.
const MAX_DECISIONS := 2
const MAX_GOALS := 4
static var _budget_frame := -1
static var _decisions := 0
static var _goals := 0
static var _knife := {}  # target instance ID -> [owner instance ID, expiry frame]

static func navigation_slot(frame: int, decision: bool) -> bool:
	if frame != _budget_frame:
		_budget_frame = frame
		_decisions = 0
		_goals = 0
	if decision:
		if _decisions >= MAX_DECISIONS:
			return false
		_decisions += 1
	else:
		if _goals >= MAX_GOALS:
			return false
		_goals += 1
	return true

## Keep the telegraph exclusive per victim even across a streamed room seam.
## Physics ticks pause with play. The actor renews while in local slow motion.
static func reserve_knife(owner: int, victim: int, frame: int, hold: int) -> bool:
	var active: Array = _knife.get(victim, [])
	if not active.is_empty() and active[0] != owner and frame < active[1]:
		return false
	_knife[victim] = [owner, frame + maxi(1, hold)]
	return true

static func release_knife(owner: int) -> void:
	for victim in _knife.keys():
		if _knife[victim][0] == owner:
			_knife.erase(victim)

var members: Array = []
var peak := 0
var last_known := Vector3.ZERO
var last_contact := -1000.0            ## board clock (s) of the latest sighting
var grenade_cd := 6.0                  ## squad-wide: at most one grenade at a time
var clock := 0.0
var orders := {}                       ## member -> Order
var call_log: Array = []               ## [{kind, who, t}] newest last (tests, debug)
var _plan_t := 0.0
var _call_t := -10.0
var _last_frame := -1
var _points := {}                  ## member id -> board clock until which it may push past the current line
var _rout_until := -1.0
var wary_until := -1.0
var air_until := -1.0              ## the player was seen in the air a moment ago: keep apart
var air_call := -1.0

static func for_key(key: Variant) -> SquadBoard:
	if not _boards.has(key):
		_boards[key] = SquadBoard.new()
	return _boards[key]

## The streamer calls this once per origin shift, regardless of squad size.
static func rebase_world(d: Vector3) -> void:
	epoch += 1
	for board: SquadBoard in _boards.values():
		if board.has_contact():
			board.last_known -= d

static func reset_all() -> void:
	_boards.clear()
	_firing.clear()
	shooter_cap = MAX_SHOOTERS
	shooter_gap = 0.0
	_quiet_from = -100000
	_suppressing.clear()
	_knife.clear()
	_budget_frame = -1
	_gate_probe_at = 0

## Fairness: at most MAX_SHOOTERS enemies (all rooms) shoot at the player at the same time. A member asks before each
## burst and holds the token for `hold` seconds (renewed by asking again); `now_ms` is injectable for tests.
static func request_fire(m: Object, hold: float, now_ms := -1) -> bool:
	if shooter_gap > 0.0 and not _firing.has(m) and _now(now_ms) - _quiet_from < int(shooter_gap * 1000.0):
		return false
	return _take(_firing, mini(shooter_cap, MAX_SHOOTERS), m, hold, now_ms)

## Suppressive bursts have their own small allowance, so pinning a hidden player never blocks an aimed shot.
static func request_suppress(m: Object, hold: float, now_ms := -1) -> bool:
	return _take(_suppressing, MAX_SUPPRESSORS, m, hold, now_ms)

## Play time, not wall time: the tokens stand still while the game is paused or runs slow.
static func _take(pool: Dictionary, limit: int, m: Object, hold: float, now_ms: int) -> bool:
	var now := _now(now_ms)
	for k in pool.keys():
		if int(pool[k]) < now or not is_instance_valid(k):
			pool.erase(k)
	if pool.has(m) or pool.size() < limit:
		pool[m] = now + int(hold * 1000.0)
		return true
	return false

static func _now(now_ms := -1) -> int:
	return int(Engine.get_physics_frames() * 1000.0 / Engine.physics_ticks_per_second) if now_ms < 0 else now_ms

static func release_fire(m: Object) -> void:
	if _firing.erase(m):
		_quiet_from = _now()
	_suppressing.erase(m)

static func shooters() -> int:
	return _firing.size()

func join(m: Object) -> void:
	if not members.has(m):
		members.append(m)
		peak = maxi(peak, alive_count())

func leave(m: Object) -> void:
	members.erase(m)
	orders.erase(m)
	if is_instance_valid(m):
		_points.erase(m.get_instance_id())

func alive_count() -> int:
	var n := 0
	for m in members:
		if is_instance_valid(m) and not m.is_dead():
			n += 1
	return n

## Alive members over the peak since the room started (1.0 = untouched).
func strength() -> float:
	return float(alive_count()) / float(maxi(peak, 1))

func has_contact() -> bool:
	return clock - last_contact <= CONTACT_MEMORY

func report_contact(pos: Vector3) -> void:
	last_known = pos
	last_contact = clock

func order_of(m: Object) -> int:
	return int(orders.get(m, Order.NONE))

## Once per physics frame (every member calls it, the first one wins) advances the board clock and re-plans.
func update(dt: float, frame: int) -> void:
	if frame == _last_frame:
		return
	_last_frame = frame
	clock += dt
	grenade_cd = maxf(0.0, grenade_cd - dt)
	_plan_t -= dt
	if _plan_t > 0.0:
		return
	_plan_t = PLAN_INTERVAL
	var entries: Array = []
	var by_id := {}
	for m in members:
		if is_instance_valid(m) and not m.is_dead():
			var e: Dictionary = m.squad_entry()
			e["id"] = m.get_instance_id()
			by_id[e["id"]] = m
			entries.append(e)
	_regroup(entries.size())
	var plan := SquadBoard.plan(entries, strength(), peak)
	var held: Array = _points.keys().filter(func(id: int) -> bool: return clock < float(_points[id]))
	var next := choose_movers(entries, plan, held, advance_slots(entries.size()))
	for id in _points.keys():
		if not next.has(id):
			_points.erase(id)
	for id in next:
		if clock >= float(_points.get(id, -1.0)):
			_points[id] = clock + ADVANCE_COMMITMENT
	orders.clear()
	for id in plan:
		orders[by_id[id]] = plan[id]

## A broken squad falls back once. After ROUT_TIME the survivors count as a fresh, smaller squad and fight on.
func _regroup(alive: int) -> void:
	if peak < 3 or strength() >= 0.4 or alive == 0:
		_rout_until = -1.0
	elif _rout_until < 0.0:
		_rout_until = clock + ROUT_TIME
	elif clock >= _rout_until:
		_rout_until = -1.0
		peak = alive

func routed() -> bool:
	return _rout_until >= 0.0

## A hazard just killed a member: everybody watches where he stands for a while.
func scare() -> void:
	wary_until = clock + WARY_TIME

func airborne() -> bool:
	return clock < air_until

func wary() -> bool:
	return clock < wary_until

## Fire and movement across open ground: the halves of a squad take turns running and covering.
func bound_turn(who: Object) -> bool:
	return members.size() <= 1 or (members.find(who) + int(clock / BOUND_TIME)) % 2 == 0

## Rank among the living, nearest to `point` first. Gives each searcher his own stop.
func search_slot(who: Node3D, point: Vector3) -> int:
	var mine := who.global_position.distance_squared_to(point)
	var n := 0
	for m in members:
		if m != who and is_instance_valid(m) and not m.is_dead() and m.global_position.distance_squared_to(point) < mine:
			n += 1
	return n

## Small teams keep one scout. Bigger squads attack from several sides while the rest covers.
static func advance_slots(alive: int) -> int:
	return 1 if alive <= 3 else 2 if alive <= 5 else 3

static func choose_movers(entries: Array, plan_: Dictionary, held: Array, count: int) -> Array:
	var out: Array = []
	var rest := entries.duplicate()
	for i in count:
		var best := INF
		var pick := 0
		for entry: Dictionary in rest:
			var cost := _lead_cost(entry, plan_, held.has(int(entry.id)))
			if cost < best:
				best = cost
				pick = int(entry.id)
		if pick == 0:
			break
		out.append(pick)
		rest = rest.filter(func(e: Dictionary) -> bool: return int(e.id) != pick)
	return out

## A room sends one scout forward. Support can still move between nearby pieces of cover.
## The short commitment prevents the lead from oscillating when two allies change places.
func may_advance(who: Object) -> bool:
	return members.size() <= 1 or _points.has(who.get_instance_id())

static func choose_lead(entries: Array, plan_: Dictionary, incumbent: int = 0) -> int:
	var out := choose_movers(entries, plan_, [incumbent], 1)
	return 0 if out.is_empty() else out[0]

## INF = not available for an advance.
static func _lead_cost(entry: Dictionary, plan_: Dictionary, incumbent: bool) -> float:
	var assignment := int(plan_.get(int(entry.id), Order.NONE))
	if not entry.get("mobile", false) or assignment == Order.RETREAT or assignment == Order.SUPPRESS:
		return INF
	var cost := float(entry.dist) - float(entry.aggression) * 5.0
	if entry.get("pinned", false):
		cost += 24.0
	elif entry.get("healing", false):
		cost -= 6.0
	if assignment == Order.RUSH:
		cost -= 18.0
	elif assignment == Order.FLANK:
		cost -= 13.0
	elif entry.get("role") in [&"heavy", &"marksman", &"sentinel"]:
		cost += 18.0
	return cost - (8.0 if incumbent else 0.0)

## Radio call: at most one every CALLOUT_GAP s per squad. Returns true when it was spoken. The audio hook plays
## `enemy_callout` (falls back to the spotted bark); other systems can listen to `callout`.
func say(kind: StringName, who: Object) -> bool:
	var gap := PRIORITY_GAP if PRIORITY.has(kind) else CALLOUT_GAP
	if clock - _call_t < gap:
		return false
	_call_t = clock
	call_log.append({"kind": kind, "who": who, "t": clock})
	if call_log.size() > 24:
		call_log.pop_front()
	callout.emit(kind, who)
	return true

## Pure role plan. entries: [{id, dist (to the player), aggression, role, hostile}]. Returns {id: Order}.
static func plan(entries: Array, strength_frac: float, peak_count: int, retreat_below := 0.4) -> Dictionary:
	var out := {}
	var hostile: Array = []
	for e in entries:
		out[e["id"]] = Order.NONE
		if e.get("role", &"rifleman") == &"rusher":
			out[e["id"]] = Order.RUSH
		elif e.get("hostile", false) and not e.get("pinned", false):
			hostile.append(e)
	if peak_count >= 3 and strength_frac < retreat_below and not hostile.is_empty():
		for e in hostile:
			out[e["id"]] = Order.RETREAT
		return out
	if hostile.size() < 2:
		return out
	# Suppressor: the tankiest / closest gun that holds position (heavy first, then nearest).
	var sup: Dictionary = hostile[0]
	for e in hostile:
		# Prefer a teammate with actual sight. A disconnected heavy cannot suppress a target it cannot see.
		if e.get("visible", false) != sup.get("visible", false):
			if e.get("visible", false):
				sup = e
			continue
		var better: bool = (e.get("role") == &"heavy") and sup.get("role") != &"heavy"
		var tie: bool = (e.get("role") == &"heavy") == (sup.get("role") == &"heavy")
		# With the player hidden only an automatic weapon can keep him down.
		if tie and e.get("auto", true) != sup.get("auto", true):
			if e.get("auto", true):
				sup = e
			continue
		if better or (tie and float(e["dist"]) < float(sup["dist"])):
			sup = e
	out[sup["id"]] = Order.SUPPRESS
	# Flanker: the most aggressive of the rest (never a heavy), ties by distance.
	var fl: Dictionary = {}
	for e in hostile:
		if e == sup or e.get("role") in [&"heavy", &"marksman", &"sentinel"]:
			continue
		if fl.is_empty() or float(e["aggression"]) > float(fl["aggression"]) \
				or (is_equal_approx(float(e["aggression"]), float(fl["aggression"])) and float(e["dist"]) > float(fl["dist"])):
			fl = e
	if not fl.is_empty():
		out[fl["id"]] = Order.FLANK
	return out
