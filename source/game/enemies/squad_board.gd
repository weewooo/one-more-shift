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
static var _firing := {}                 ## member -> token expiry (ms)
const MAX_SHOOTERS := 2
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
var _point_id := 0                 ## the one room member allowed to push past the current line
var _point_until := 0.0

static func for_key(key: Variant) -> SquadBoard:
	if not _boards.has(key):
		_boards[key] = SquadBoard.new()
	return _boards[key]

## The streamer calls this once per origin shift, regardless of squad size.
static func rebase_world(d: Vector3) -> void:
	for board: SquadBoard in _boards.values():
		if board.has_contact():
			board.last_known -= d

static func reset_all() -> void:
	_boards.clear()
	_firing.clear()
	_knife.clear()
	_budget_frame = -1
	_gate_probe_at = 0

## Fairness: at most MAX_SHOOTERS enemies (all rooms) shoot at the player at the same time. A member asks before each
## burst and holds the token for `hold` seconds (renewed by asking again); `now_ms` is injectable for tests.
static func request_fire(m: Object, hold: float, now_ms := -1) -> bool:
	var now := Time.get_ticks_msec() if now_ms < 0 else now_ms
	for k in _firing.keys():
		if int(_firing[k]) < now or not is_instance_valid(k):
			_firing.erase(k)
	if _firing.has(m) or _firing.size() < MAX_SHOOTERS:
		_firing[m] = now + int(hold * 1000.0)
		return true
	return false

static func release_fire(m: Object) -> void:
	_firing.erase(m)

static func shooters() -> int:
	return _firing.size()

func join(m: Object) -> void:
	if not members.has(m):
		members.append(m)
		peak = maxi(peak, alive_count())

func leave(m: Object) -> void:
	members.erase(m)
	orders.erase(m)
	if is_instance_valid(m) and _point_id == m.get_instance_id():
		_point_id = 0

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
	var plan := SquadBoard.plan(entries, strength(), peak)
	var next := choose_lead(entries, plan, _point_id if clock < _point_until else 0)
	if next != _point_id or clock >= _point_until:
		_point_id = next
		_point_until = clock + ADVANCE_COMMITMENT
	orders.clear()
	for id in plan:
		orders[by_id[id]] = plan[id]

## A room sends one scout forward. Support can still move between nearby pieces of cover.
## The short commitment prevents the lead from oscillating when two allies change places.
func may_advance(who: Object) -> bool:
	return members.size() <= 1 or _point_id == who.get_instance_id()

static func choose_lead(entries: Array, plan_: Dictionary, incumbent: int = 0) -> int:
	var lowest := INF
	var choice := 0
	for entry: Dictionary in entries:
		if not entry.get("mobile", false):
			continue
		var id := int(entry.id)
		var assignment := int(plan_.get(id, Order.NONE))
		if assignment == Order.RETREAT or assignment == Order.SUPPRESS:
			continue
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
		if id == incumbent:
			cost -= 8.0
		if cost < lowest:
			lowest = cost
			choice = id
	return choice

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
