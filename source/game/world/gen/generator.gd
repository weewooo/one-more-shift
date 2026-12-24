class_name ChunkGenerator
extends RefCounted
## Deterministic seeded layout generator. Grows a graph of chunks forward from the start room by matching typed connectors.
## One "step" adds one chunk or a fork bundle (fork chunk + two lanes of 2-3 corridor chunks + merge chunk that rejoins them).
## Candidates are weighted by def weight and neighbouring uses, rejected on AABB overlap or recent repeats (N = 3 along every route),
## and a failed step backtracks into the previous (uncommitted) step. The frontier always has exactly one open exit, so every
## placed chunk is on a path to it: guaranteed forward progress and no dead ends.

const NO_REPEAT := 3          ## a def id may not reappear within the last 3 chunks of any route
const VARIETY_DEPTH := 22    ## Soft preference only. A constrained route may still reuse a fitting room.
const MAX_Y_LOW := -14.0
const MAX_Y_HIGH := 26.0
const TRIES_PER_STEP := 10
const SEARCH_BUDGET := 80
const RECOVERY_BUDGET := 16
## LVL-2 route freedom: a fork bundle (route choice) every 1-3 chunks after the previous merge, long connective spaces.
const SHORT_LEN := 14.0       ## chunks shorter than this along the route count as "short" (corridor stubs, elbows)
const MAX_SHORT_RUN := 2      ## never 3 short chunks in a row on one route
const MAX_FORK_GAP := 3
const FORK_BOOST := [0.0, 10.0, 26.0, 1.0]  ## No immediate repeat after a merge. At gap 3 only forks are eligible.
const OPENING_WIDTH := 24.0    ## metres across a combat floor with side routes
# Reserve two curated starts. Other seeds draw from the full set of wide combat areas.
const OPENING_CYCLE := 8
const DISTRICT_LANES := [
	[&"shop_street", &"walkup_block"],
	[&"pine_trail", &"ranger_outpost"],
]

# A change of environment always includes its physical approach and its return.
const TRIP_STARTS: Array[StringName] = [&"loading_dock", &"roof_access", &"shaft_up", &"dispatch_sorter"]
const TRIP_NEXT := {
	&"dispatch_sorter": [&"dispatch_control"],
	&"loading_dock": [&"street_segment", &"street_courtyard", &"switchyard", &"tram_depot", &"signal_tower"],
	&"tram_depot": [&"street_gate"],
	&"signal_tower": [&"street_gate"],
	&"street_segment": [&"street_gate"],
	&"street_courtyard": [&"street_gate"],
	&"switchyard": [&"street_gate"],
	&"roof_access": [&"rooftop_run_a", &"rooftop_run_b", &"roof_helipad"],
	&"roof_helipad": [&"roof_descent"],
	&"rooftop_run_a": [&"roof_descent"],
	&"rooftop_run_b": [&"roof_descent"],
	&"shaft_up": [&"shaft_top"],
}
const LANE_LENGTH := 12.0
const LANE_MIN := 2           ## fork lanes are 2-3 lane chunks (24-36 m): the two options stay apart long enough to matter
const LANE_MAX := 3
const FIRST_MERGE_DEPTH := 2 + LANE_MIN + 1

class Placed:
	var id := 0
	var def: ChunkDef
	var origin := Vector3.ZERO
	var q := 0
	var aabb := AABB()
	var depth := 0
	var prevs: Array = []         ## indices of predecessor chunks (2 for a merge)
	var lane := ""                ## "", "A", "B" (fork lanes)
	func xform() -> Transform3D:
		return GenMath.xform(origin, q)
	func exit_world(i: int) -> Dictionary:
		var c := def.exits[i] as ConnectorDef
		return {"pos": GenMath.rot(c.pos, q) + origin, "facing": GenMath.rot(c.facing, q), "type": c.type,
			"connector": c, "prefetch_m": c.prefetch_m, "stream_boundary": c.stream_boundary}
	func entry_world(i: int) -> Dictionary:
		var c := def.entries[i] as ConnectorDef
		return {"pos": GenMath.rot(c.pos, q) + origin, "facing": GenMath.rot(c.facing, q), "type": c.type,
			"connector": c, "prefetch_m": c.prefetch_m, "stream_boundary": c.stream_boundary}

var y_low := MAX_Y_LOW
var y_high := MAX_Y_HIGH
var seed_ := 0
var rng := RandomNumberGenerator.new()
var defs: Array = []
var placed: Array = []                 ## Placed
var edges: Array = []                  ## {a, a_exit, b, b_entry}
var frontier := {}                     ## {pos, facing, type, from}
var steps: Array = []                  ## {placed_n, edges_n, frontier, key, min_depth}
var bans := {}                         ## step index -> Array of banned keys
var committed_depth := -1
var failures := 0                      ## backtracks (stat)
var recoveries := 0
var _rescued_prefixes := {}
var dead := false
var _open_first := false

func _init(seed_value: int, library: Array = []) -> void:
	seed_ = seed_value
	rng.seed = seed_value
	defs = library if not library.is_empty() else ChunkLibrary.all()
	_open_first = defs.any(_opening_room) and defs.any(func(d: ChunkDef) -> bool: return d.is_fork())
	_place_start()

## Only registered room IDs can enter a local route. Replay uses exactly the
## same placement, height and overlap rules as a regular Endless layout.
static func valid_route(data: Variant) -> bool:
	if not data is Dictionary or not data.get("rooms") is Array or data.rooms.size() != 3:
		return false
	var value: Variant = data.get("seed")
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(value)) or value < 0 or value > 999999 or value != int(value):
		return false
	for id in data.rooms:
		if not id is String or id == "start_room" or not ChunkLibrary.IDS.has(id):
			return false
	return true

## Called once on a fresh generator. Discard it on failure. Each section
## rejoins at a merge, after which normal generation can safely continue.
func build_route(rooms: Array) -> bool:
	if placed.size() != 1 or not valid_route({"seed": seed_, "rooms": rooms}):
		return false
	for room_id: String in rooms:
		var chosen := ChunkLibrary.get_def(room_id)
		var sequence: Array = [room_id]
		var fork_id := ""
		var merge_id := ""
		if chosen.has_tag("district_lane"):
			sequence = ["warehouse_hall"]
			fork_id = "railway_fork"
		elif chosen.is_merge() or chosen.is_fork():
			sequence = ["warehouse_hall"]
			fork_id = room_id.replace("merge", "fork")
			if chosen.is_merge():
				merge_id = room_id
		elif room_id in ["loading_dock", "street_gate"] or room_id in TRIP_NEXT[&"loading_dock"]:
			sequence = ["loading_dock", room_id if room_id not in ["loading_dock", "street_gate"] else "street_segment", "street_gate"]
		elif room_id in ["sand_yard", "dry_road", "canyon_mouth", "canyon_gorge"]:
			# Open country: out through the yard, back in through the street gate. The quarry ends in a door of its own.
			sequence = ["sand_yard", "street_gate"] if room_id == "sand_yard" else ["sand_yard", room_id, "street_gate"]
		elif room_id == "quarry_edge":
			sequence = ["sand_yard", "quarry_edge"]
		elif room_id in ["roof_access", "roof_descent"] or room_id in TRIP_NEXT[&"roof_access"]:
			sequence = ["roof_access", room_id if room_id in TRIP_NEXT[&"roof_access"] else "rooftop_run_a", "roof_descent"]
		elif room_id in ["corridor_elbow_r", "corridor_elbow_l"]:
			sequence = ["corridor_straight", room_id, "service_tunnel"]
		elif chosen.has_tag("exchange"):
			sequence = ["dispatch_sorter", "dispatch_control"]
		elif room_id in ["shaft_up", "shaft_top"]:
			sequence = ["shaft_up", "shaft_top"]
		for id in sequence:
			var d := ChunkLibrary.get_def(id)
			var entry_i := _entry_index(d, frontier.type)
			if entry_i < 0 or (d.exits.size() != 1 and not d.has_tag("exchange")):
				return false
			var p := _place(d, entry_i, frontier, [frontier.from], "")
			if p == null or not _link(frontier.from, p, entry_i):
				return false
			_set_frontier(p.id, 0)
		if fork_id != "":
			if not _place_bundle(ChunkLibrary.get_def(fork_id), merge_id):
				return false
		else:
			var exclude := []
			for d: ChunkDef in defs:
				if not d.is_fork():
					exclude.append(String(d.id))
			if _try_step(exclude).is_empty():
				return false
	commit_depth(max_depth())
	return ensure_depth(max_depth() + 6)

## The fixed start warehouse is followed by a wide combat room, then a fork.
## Start with a door-to-door room so typed street, roof and shaft trips remain complete later.
static func _opening_room(d: ChunkDef) -> bool:
	if d.entries.size() != 1 or d.exits.size() != 1 or not d.has_tag("combat_room") or d.has_tag("transit"):
		return false
	var source := d.entries[0] as ConnectorDef
	var target := d.exits[0] as ConnectorDef
	return d.bounds.size.x >= OPENING_WIDTH and source.type == ConnectorDef.DOOR and target.type == ConnectorDef.DOOR

## A trip starts on the first free floor after a merge. Transit rooms or shared
## workshops link different interiors. An open street never plugs into a hall door.
static func _fits_area(previous: ChunkDef, candidate: ChunkDef, gap: int) -> bool:
	if TRIP_NEXT.has(previous.id):
		return candidate.id in TRIP_NEXT[previous.id]
	if candidate.id in TRIP_STARTS:
		# Two-room loops can also follow a workshop or a turn. A complete
		# return still fits before the next junction at the three-room limit.
		var short_loop := candidate.id in [&"dispatch_sorter", &"shaft_up"]
		return gap == 0 or (gap == 1 and short_loop and (previous.biome == candidate.biome or previous.has_tag("transit")))
	if candidate.biome == &"street" or candidate.biome == &"rooftop" or candidate.id == &"shaft_top":
		return false
	if candidate.has_tag("lane_high") or candidate.has_tag("lane_low"):
		return false
	if gap == 0 or candidate.is_fork() or candidate.biome == previous.biome:
		return true
	if candidate.has_tag("transit") or previous.has_tag("transit") or candidate.has_tag("threshold") or previous.has_tag("threshold"):
		return true
	if previous.biome == &"atrium" or candidate.biome == &"atrium":
		return candidate.biome == &"garage" or previous.biome == &"garage"
	return true

static func _neighbors(a: StringName, b: StringName) -> bool:
	# Two related interiors can share a threshold without an outdoor trip.
	return (a in [&"garage", &"atrium"] and b in [&"garage", &"atrium"]) \
		or (a in [&"factory", &"industrial"] and b in [&"factory", &"industrial"])

func max_depth() -> int:
	return placed.back().depth if not placed.is_empty() else 0

## Chunks with depth <= d are fixed (instantiated); backtracking never touches them.
func commit_depth(d: int) -> void:
	if d > committed_depth:
		_rescued_prefixes.clear()
		committed_depth = d

func generate_chunks(n: int) -> bool:
	while placed.size() < n:
		if not extend():
			return false
	return true

func ensure_depth(d: int) -> bool:
	while max_depth() < d:
		if not extend():
			return false
	return true

func _place_start() -> void:
	var starts: Array = defs.filter(func(x: ChunkDef) -> bool: return x.has_tag("start"))
	var def: ChunkDef = starts[rng.randi() % starts.size()]
	var p := Placed.new()
	p.def = def
	p.aabb = GenMath.world_aabb(def.bounds, Vector3.ZERO, 0)
	placed.append(p)
	_set_frontier(0, 0)

func _set_frontier(idx: int, exit_i: int) -> void:
	var e: Dictionary = (placed[idx] as Placed).exit_world(exit_i)
	e["from"] = idx
	frontier = e

## Leave a whole uncommitted step in reserve. The first room of a fork commits
## both lanes and their merge, so simply withholding the last depth is unsafe.
func request_ceiling() -> int:
	if steps.is_empty():
		return max_depth()
	var i := steps.size() - 1
	# A roof/street return and a forced fork also need their approach intact.
	while i > 0:
		var socket: Dictionary = steps[i].frontier
		if socket.type == ConnectorDef.DOOR and _since_junction(socket.from) < MAX_FORK_GAP:
			break
		i -= 1
	return maxi(committed_depth, int(steps[i].min_depth) - 1)

func _closed_step() -> bool:
	return frontier.type == ConnectorDef.DOOR and not (_open_first and placed.size() == 2) \
			and _since_junction(frontier.from) != MAX_FORK_GAP

func _undo_last() -> Dictionary:
	var last: Dictionary = steps.pop_back()
	placed.resize(last.placed_n)
	edges.resize(last.edges_n)
	frontier = last.frontier
	failures += 1
	return last

func extend() -> bool:
	if dead:
		return false
	var n := steps.size()
	var budget := SEARCH_BUDGET
	while budget > 0:
		budget -= 1
		var key := _try_step(bans.get(n, []))
		if key != "":
			# A roof or street without its return is not safe to commit. Keep its entire
			# approach reversible under the same bounded search as the third-room limit.
			if not _closed_step():
				n += 1
				continue
			return true
		# no candidate fits: backtrack into the previous uncommitted step
		if n == 0 or (steps[n - 1]["min_depth"] as int) <= committed_depth:
			return _recover_frontier()
		var last := _undo_last()
		n -= 1
		var b: Array = bans.get(n, [])
		b.append(last["key"])
		bans[n] = b
		bans.erase(n + 1)
	return _recover_frontier()

## A weighted draw can miss a legal narrow corridor, and a previous failed
## fork bans the whole fork ID even when a different lane bundle would fit.
## Start a bounded independent search at the last complete socket. Keep all
## geometry, repetition, biome and pairing checks, and never touch a loaded step.
func _recover_frontier() -> bool:
	while not _closed_step() and not steps.is_empty() and int(steps.back().min_depth) > committed_depth:
		_undo_last()
	var base := steps.size()
	# Re-entering the very same prefix means the previous rescue also
	# backtracked. Never restore that suffix indefinitely in ensure_depth().
	var prefix := signature()
	var prior: Array = _rescued_prefixes.get(prefix, [])
	var rejected := {}
	rejected[base] = prior.duplicate()
	var saved_state := rng.state
	rng.seed = hash([seed_, frontier.from, frontier.pos, frontier.facing, "recovery"])
	for attempt in RECOVERY_BUDGET:
		var n := steps.size()
		var key := _try_step(rejected.get(n, []), true)
		if not key.is_empty():
			if not _closed_step():
				continue
			for idx in bans.keys():
				if idx >= base:
					bans.erase(idx)
			prior.append(steps[base].key)
			_rescued_prefixes[prefix] = prior
			recoveries += 1
			dead = false
			return true
		if n == base:
			break
		var last := _undo_last()
		var invalid: Array = rejected.get(n - 1, [])
		invalid.append(last.key)
		rejected[n - 1] = invalid
		rejected.erase(n)
	while steps.size() > base:
		_undo_last()
	rng.state = saved_state
	dead = true
	return false

## Tries candidates for the current frontier. Returns the step key or "" if none fits.
func _try_step(banned: Array, exhaustive := false) -> String:
	var recent := _recent_ids(frontier["from"], NO_REPEAT)
	var layouts := {}
	var history := _recent_ids(frontier["from"], VARIETY_DEPTH, layouts)
	var cur_y: float = frontier["pos"].y
	var since_j := _since_junction(frontier["from"])
	var short_run := _short_run(frontier["from"])
	var opening := _open_first and placed.size() == 1
	var first_fork := _open_first and placed.size() == 2
	var previous := (placed[frontier["from"]] as Placed).def
	var order: Array = []
	var fallback: Array = []
	var preferred: StringName = &""
	if opening:
		match posmod(seed_, OPENING_CYCLE):
			4: preferred = &"works_crossing"
			5: preferred = &"bunker_exchange"
	elif first_fork:
		# Enter a true transverse fork on half the seeds. Rotate the remaining
		# starts between the flat warehouses and both vertical choices.
		preferred = [&"railway_fork", &"split_fork_up", &"railway_fork", &"warehouse_fork",
				&"railway_fork", &"split_fork_down", &"railway_fork", &"factory_fork"][posmod(seed_, OPENING_CYCLE)]
	var cands: Array = []
	var weights: Array = []
	for d in defs:
		var def := d as ChunkDef
		if def.has_tag("start") or def.has_tag("merge") or banned.has(String(def.id)) or recent.has(def.id):
			continue
		if def.has_tag("district_lane") or def.weight <= 0.0 or not _fits_area(previous, def, since_j):
			continue
		if opening and not _opening_room(def):
			continue
		if def.is_fork() and since_j == 0:
			continue
		if (first_fork or since_j >= MAX_FORK_GAP) and not def.is_fork():
			continue
		# A street, shaft or roof needs a return to a door before the next fork.
		if since_j == MAX_FORK_GAP - 1 and (def.exits[0] as ConnectorDef).type != ConnectorDef.DOOR:
			continue
		if _entry_index(def, frontier["type"], frontier.connector) < 0:
			continue
		if def.id == preferred:
			order.append(def)
			continue
		if opening and def.id in TRIP_STARTS:
			fallback.append(def)
			continue
		var w := def.weight
		if def.id in TRIP_STARTS:
			# The roof approach rises ten metres, so it has fewer valid sites.
			w *= 4.0 if def.id == &"roof_access" else 2.6
		elif not opening and def.biome == previous.biome:
			# Let the merge hall lead into a matching workshop or warehouse.
			# Typed trips, narrow transit rooms and thresholds can still change districts.
			w *= 3.0
		elif not opening and _neighbors(previous.biome, def.biome):
			w *= 1.35
		if history.has(def.id):
			w *= 0.018
		elif layouts.has(def.layout_key()):
			# Mirrored geometry remains an option when a tighter fit requires it.
			w *= 0.2
		var rise := def.rise()
		if rise > 0.5 and cur_y > 10.0:
			w *= 0.05
		elif rise > 0.5 and cur_y > 3.0:
			w *= 0.5
		if rise < -0.5 and cur_y < -8.0:
			w *= 0.05
		elif rise < -0.5 and cur_y < -2.0:
			w *= 0.5
		if rise > 0.5 and cur_y < -2.0 or rise < -0.5 and cur_y > 3.0:
			w *= 2.0
		var rl := route_len(def)
		if rl < SHORT_LEN:
			if short_run >= MAX_SHORT_RUN:
				continue
			if short_run == 1:
				w *= 0.35
		w *= clampf(rl / 22.0, 0.5, 1.8)          # longer rooms and runs are preferred
		if def.is_fork():
			w *= FORK_BOOST[mini(since_j, FORK_BOOST.size() - 1)]
		elif def.has_tag("hub"):
			w *= 1.8                               # multiple walkable levels and cross routes
		elif (def.exits[0] as ConnectorDef).facing.x != 0.0:
			w *= 3.2                               # turn into another wing more often
		elif def.has_tag("lane"):
			w *= 0.35                              # reserve straight connectors mainly for paired routes
		cands.append(def)
		weights.append(w)
	for t in mini(TRIES_PER_STEP - order.size(), cands.size()):
		var total := 0.0
		for w in weights:
			total += w
		if total <= 0.0:
			break
		var r := rng.randf() * total
		var pick := 0
		for i in weights.size():
			r -= weights[i]
			if r <= 0.0:
				pick = i
				break
		order.append(cands[pick])
		cands.remove_at(pick)
		weights.remove_at(pick)
	# Preserve a legal fallback for reduced libraries and unusual height/overlap constraints.
	if exhaustive:
		order.append_array(cands)
		order.append_array(fallback)
	elif order.size() < TRIES_PER_STEP:
		order.append_array(fallback.slice(0, TRIES_PER_STEP - order.size()))
	for d in order:
		var def := d as ChunkDef
		var snap_p := placed.size()
		var snap_e := edges.size()
		var snap_f := frontier.duplicate()
		var ok := false
		if def.is_fork():
			ok = _place_bundle(def)
		else:
			var p := _place(def, _entry_index(def, frontier["type"]), frontier, [frontier["from"]], "")
			if p != null and _link(frontier["from"], p, _entry_index(def, frontier["type"])):
				_set_frontier(p.id, 0)
				ok = true
		if ok:
			steps.append({"placed_n": snap_p, "edges_n": snap_e, "frontier": snap_f, "key": String(def.id), "min_depth": (placed[snap_p] as Placed).depth})
			return String(def.id)
		placed.resize(snap_p)
		edges.resize(snap_e)
		frontier = snap_f
	return ""

## An exchange shares a wall with several routes. Match all openings as
## one operation so the streamer never exposes a partially connected wall.
func _link(from_idx: int, to: Placed, entry_i: int) -> bool:
	var source := placed[from_idx] as Placed
	if source.def.exits.size() == 1 and to.def.entries.size() == 1:
		if entry_i != 0 or not _paired(source.exit_world(0), to.entry_world(0)):
			return false
		edges.append({"a": from_idx, "a_exit": 0, "b": to.id, "b_entry": entry_i})
		return true
	if source.def.exits.size() != to.def.entries.size():
		return false
	var links := []
	var matched := {}
	for i in source.def.exits.size():
		var a := source.exit_world(i)
		var j := _entry_index(to.def, a.type)
		if j < 0 or matched.has(j):
			return false
		var b := to.entry_world(j)
		if not _paired(a, b):
			return false
		matched[j] = true
		links.append({"a": from_idx, "a_exit": i, "b": to.id, "b_entry": j})
	edges.append_array(links)
	return true

static func _paired(a: Dictionary, b: Dictionary) -> bool:
	# Equality includes elevation. An upper platform cannot join a ground socket.
	return a.pos == b.pos and a.facing == -b.facing and (a.connector as ConnectorDef).accepts(b.connector)

func _entry_index(def: ChunkDef, type: StringName, source: ConnectorDef = null) -> int:
	for i in def.entries.size():
		var entry := def.entries[i] as ConnectorDef
		if entry.type == type and (source == null or source.accepts(entry)):
			return i
	return -1

## Places `def` so its entry `entry_i` meets `sock`. Returns null on mismatch/overlap/height limits. Appends to `placed` on success.
func _place(def: ChunkDef, entry_i: int, sock: Dictionary, prevs: Array, lane: String) -> Placed:
	if entry_i < 0 or entry_i >= def.entries.size() or not def.has_walkable_exit():
		return null
	var c := def.entries[entry_i] as ConnectorDef
	var source := sock.get("connector") as ConnectorDef
	if c.type != sock["type"] or not c.is_entry or not c.usable() or (source != null and not source.accepts(c)):
		return null
	if not (sock.pos as Vector3).is_finite():
		return null
	var q := GenMath.q_for(c.facing, sock["facing"])
	if q < 0:
		return null
	var origin: Vector3 = sock["pos"] - GenMath.rot(c.pos, q)
	var box := GenMath.world_aabb(def.bounds, origin, q)
	if box.position.y < y_low or box.end.y > y_high:
		return null
	for o in placed:
		if GenMath.overlaps(box, (o as Placed).aabb):
			return null
	var p := Placed.new()
	p.id = placed.size()
	p.def = def
	p.origin = origin
	p.q = q
	p.aabb = box
	p.prevs = prevs.duplicate()
	p.lane = lane
	var dd := 0
	for pi in prevs:
		dd = maxi(dd, (placed[pi] as Placed).depth)
	p.depth = dd + 1
	placed.append(p)
	return p

func _place_bundle(fork: ChunkDef, required_merge: StringName = &"") -> bool:
	var f := _place(fork, _entry_index(fork, frontier["type"]), frontier, [frontier["from"]], "")
	if f == null or not _link(frontier["from"], f, 0):
		return false
	# Resolve the first choice after 24 m. Later lanes occasionally take the longer route.
	var district := fork.id == &"railway_fork"
	var k := LANE_MIN if district or f.depth == 2 or rng.randf() < 0.7 else LANE_MAX
	# Pick a side without advancing the layout RNG.
	var trench_side := (hash(Vector2i(seed_, f.depth)) & 1) if k == LANE_MAX else -1
	var left_ids: Array[StringName] = []
	var left_layouts: Array[StringName] = []
	var ends: Array = []
	for lane_i in 2:
		var lane := "A" if lane_i == 0 else "B"
		var sock := f.exit_world(lane_i)
		var prev := f.id
		var pools := _lane_pools(fork, lane_i, f.depth == 2, lane_i == trench_side)
		for j in k:
			var recent := _recent_ids(prev, NO_REPEAT)
			var st: StringName = sock["type"]
			var ok_fn := func(x: ChunkDef) -> bool: return not recent.has(x.id) and _entry_index(x, st, sock.connector) >= 0
			var opts: Array = (pools[0] as Array).filter(ok_fn)
			if district:
				# The first streets turn 90 degrees back along the original axis. Both
				# second streets land on the two ordinary merge sockets.
				var street: StringName = DISTRICT_LANES[lane_i][j]
				opts = defs.filter(func(x: ChunkDef) -> bool: return x.id == street and ok_fn.call(x))
			elif opts.is_empty():
				opts = (pools[1] as Array).filter(ok_fn)
			if opts.is_empty():
				return false
			# Prefer rooms absent from the other branch before varying their order.
			if lane_i == 1 and opts.size() > 1:
				var distinct := opts.filter(func(x: ChunkDef) -> bool: return not left_ids.has(x.id))
				if not distinct.is_empty():
					opts = distinct
			# Keep mirrored labs apart when alternatives exist. Different IDs
			# alone should not make both entrances feel like the same corridor.
			if opts.size() > 1:
				var prior := (placed[prev] as Placed).def.layout_key()
				var varied := opts.filter(func(x: ChunkDef) -> bool:
					var key := x.layout_key()
					return key != prior and (lane_i == 0 or key != left_layouts[j]))
				if not varied.is_empty():
					opts = varied
			if opts.size() > 1:
				var prior_rooms := _recent_ids(prev, 11)
				var fresh := opts.filter(func(x: ChunkDef) -> bool: return not prior_rooms.has(x.id))
				if not fresh.is_empty():
					opts = fresh
			var pick := rng.randi() % opts.size()
			if lane_i == 1 and opts.size() > 1 and (opts[pick] as ChunkDef).id == left_ids[j]:
				pick = (pick + 1) % opts.size()
			var d := opts[pick] as ChunkDef
			if lane_i == 0:
				left_ids.append(d.id)
				left_layouts.append(d.layout_key())
			var p := _place(d, _entry_index(d, st), sock, [prev], lane)
			if p == null:
				return false
			edges.append({"a": prev, "a_exit": lane_i if j == 0 else 0, "b": p.id, "b_entry": 0})
			prev = p.id
			sock = p.exit_world(0)
		ends.append({"idx": prev, "sock": sock})
	var split := fork_offset(fork)
	var merges: Array = defs.filter(func(x: ChunkDef) -> bool: return x.is_merge() and (required_merge == &"" or required_merge == x.id) and merge_offset(x).is_equal_approx(split))
	var prior_merges := _recent_ids(f.id, 9)
	var unused := merges.filter(func(x: ChunkDef) -> bool: return not prior_merges.has(x.id))
	var tries := 0
	while not merges.is_empty() and tries < 4:
		tries += 1
		var i := merges.find(unused.pop_back()) if not unused.is_empty() else int(rng.randi() % merges.size())
		var md := merges[i] as ChunkDef
		merges.remove_at(i)
		var recent := _recent_ids(ends[0]["idx"], NO_REPEAT)
		if recent.has(md.id):
			continue
		var n0 := placed.size()
		var p := _place(md, 0, ends[0]["sock"], [ends[0]["idx"], ends[1]["idx"]], "")
		if p == null:
			continue
		var e1 := p.entry_world(1)
		var s1: Dictionary = ends[1]["sock"]
		if _paired(s1, e1):
			edges.append({"a": ends[0]["idx"], "a_exit": 0, "b": p.id, "b_entry": 0})
			edges.append({"a": ends[1]["idx"], "a_exit": 0, "b": p.id, "b_entry": 1})
			_set_frontier(p.id, 0)
			return true
		placed.resize(n0)
	return false

## A longer transit room can occur on the main path, but would displace one merge socket.
static func _is_fork_lane(d: ChunkDef) -> bool:
	if not d.has_tag("lane") or d.entries.size() != 1 or d.exits.size() != 1:
		return false
	var a := d.entries[0] as ConnectorDef
	var b := d.exits[0] as ConnectorDef
	return a.type == ConnectorDef.DOOR and b.type == a.type and b.facing == -a.facing \
			and b.pos - a.pos == b.facing * LANE_LENGTH

## Lane pools [preferred, fallback] for one side of a fork. Long flat forks offer a trench on one side. Split-level forks: the higher exit prefers
## "lane_high" (skybridge), the lower one "lane_low" (underpass), 25% of bundles mix in plain lanes; plain lanes are the fallback
## when the preferred pool is exhausted by the anti-repetition window, so a bundle never starves.
func _lane_pools(fork: ChunkDef, lane_i: int, opening := false, trench := false) -> Array:
	var lanes: Array = defs.filter(_is_fork_lane)
	var plain: Array = lanes.filter(func(x: ChunkDef) -> bool: return not x.has_tag("lane_high") and not x.has_tag("lane_low"))
	var dy := (fork.exits[1] as ConnectorDef).pos.y - (fork.exits[0] as ConnectorDef).pos.y
	if absf(dy) < 0.5:
		# Three plain rooms would otherwise force both 36 m routes through the same set.
		if trench:
			return [lanes.filter(func(x: ChunkDef) -> bool: return x.has_tag("lane_low")), plain]
		return [plain, plain]
	var want := "lane_high" if (lane_i == 1) == (dy > 0.0) else "lane_low"
	var pref: Array = lanes.filter(func(x: ChunkDef) -> bool: return x.has_tag(want))
	if not opening and rng.randf() < 0.25:
		return [pref + plain, plain]
	return [pref, plain]

## Fork: offset exit0 -> exit1 (chunk-local). Merge: offset entry0 -> entry1. A merge only closes a bundle with the same offset
## (split-level forks need split-level merges): both lanes are straight 12 m lane chunks of zero rise.
static func fork_offset(d: ChunkDef) -> Vector3:
	return (d.exits[1] as ConnectorDef).pos - (d.exits[0] as ConnectorDef).pos if d.exits.size() == 2 else Vector3.ZERO

static func merge_offset(d: ChunkDef) -> Vector3:
	return (d.entries[1] as ConnectorDef).pos - (d.entries[0] as ConnectorDef).pos if d.entries.size() == 2 else Vector3.ZERO

## Length of a def along the route (m): entry0 -> exit0 in the xz plane (turns count both legs).
static func route_len(d: ChunkDef) -> float:
	if d.entries.is_empty() or d.exits.is_empty():
		return absf(d.bounds.size.z)
	var e: Vector3 = (d.entries[0] as ConnectorDef).pos
	var x: Vector3 = (d.exits[0] as ConnectorDef).pos
	return absf(x.x - e.x) + absf(x.z - e.z)

## Route chunks since the last junction (merge or start) before and including `idx` (0 = idx is the junction itself).
func _since_junction(idx: int) -> int:
	var n := 0
	var ix := idx
	while ix >= 0 and n < 8:
		var p := placed[ix] as Placed
		if p.def.is_merge() or p.def.has_tag("start") or p.def.is_fork():
			return n
		n += 1
		ix = p.prevs[0] if not p.prevs.is_empty() else -1
	return n

## Consecutive short chunks (route_len < SHORT_LEN) ending at `idx` along the primary predecessor chain.
func _short_run(idx: int) -> int:
	var n := 0
	var ix := idx
	while ix >= 0 and n <= MAX_SHORT_RUN:
		var p := placed[ix] as Placed
		if route_len(p.def) >= SHORT_LEN:
			break
		n += 1
		ix = p.prevs[0] if not p.prevs.is_empty() else -1
	return n

## Def ids of the n chunks before (and including) `idx` along all predecessor routes.
func _recent_ids(idx: int, n: int, layouts: Variant = null) -> Array:
	var out: Array = []
	var level: Array = [idx]
	for i in n:
		var next: Array = []
		for ix in level:
			var p := placed[ix] as Placed
			if not out.has(p.def.id):
				out.append(p.def.id)
				if layouts != null:
					layouts[p.def.layout_key()] = true
			for pv in p.prevs:
				if not next.has(pv):
					next.append(pv)
		level = next
		if level.is_empty():
			break
	return out

## Compact signature for determinism checks.
func signature() -> String:
	var s := PackedStringArray()
	for p in placed:
		var pl := p as Placed
		s.append("%s@%s/%d" % [pl.def.id, pl.origin, pl.q])
	return "|".join(s).md5_text()
