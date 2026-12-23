extends ChunkGenerator
## The straight chain of Push (docs/MODES.md): one hall after the other, every door ahead of the last one. No forks, no
## turns, nothing to choose, so a step can never fail on an overlap and nothing is ever rolled back.
## A sector is five halls of one theme. Short links (corridors, stairs, skybridge) belong to the hall behind them.
## Pure function of the seed: a Daily is the same chain for everybody.

const PER_SECTOR := 5
const ELITE_EVERY := 10
const REST := 14              ## halls before a room may come back while a rested one is left
const Y_CALM := 4.0           ## beyond this height a stair leads back towards the start level

## Rooms that count as a hall. Everything else on the chain is a link.
const HALLS: Array[StringName] = [
	&"warehouse_hall", &"freight_terminal", &"dispatch_sorter", &"dispatch_control",
	&"street_segment", &"street_courtyard", &"switchyard", &"tram_depot", &"signal_tower", &"street_gate",
	&"garage_deck", &"garage_climb", &"atrium_hall", &"atrium_rise", &"atrium_sink", &"atrium_garden", &"old_town",
	&"factory_floor", &"press_foundry", &"turbine_hall", &"works_crossing", &"bunker_exchange",
	&"drydock", &"pumping_station", &"pumphouse", &"water_treatment",
	&"quarry_edge", &"timber_camp", &"roof_helipad", &"rooftop_run_a", &"rooftop_run_b", &"shaft_up", &"shaft_top",
]

## Each group is played as one piece: an outdoor stretch always includes its real way in and out.
## The themes share as few rooms as possible: with one round of five sectors nearly every room is played once.
const THEMES := {
	&"freight": {"name": "FREIGHT YARD", "street": true, "groups": [
		[&"loading_dock", &"switchyard", &"street_gate"],
		[&"loading_dock", &"tram_depot", &"street_gate"],
		[&"loading_dock", &"signal_tower", &"street_gate"],
		[&"dispatch_sorter", &"dispatch_control"], [&"warehouse_hall"]]},
	&"city": {"name": "OLD TOWN", "street": true, "groups": [
		[&"loading_dock", &"street_courtyard", &"street_gate"],
		[&"loading_dock", &"street_segment", &"street_gate"],
		[&"garage_deck"], [&"garage_climb"], [&"atrium_hall"], [&"atrium_rise"], [&"atrium_sink"], [&"atrium_garden"], [&"old_town"]]},
	&"works": {"name": "STEEL WORKS", "street": false, "groups": [
		[&"factory_floor"], [&"press_foundry"], [&"works_crossing"], [&"bunker_exchange"], [&"freight_terminal"]]},
	&"water": {"name": "WATERFRONT", "street": false, "groups": [
		[&"drydock"], [&"pumping_station"], [&"pumphouse"], [&"water_treatment"], [&"garage_climb"], [&"garage_deck"]]},
	&"heights": {"name": "THE RIDGE", "street": false, "groups": [
		[&"roof_access", &"roof_helipad", &"roof_descent"],
		[&"roof_access", &"rooftop_run_a", &"roof_descent"],
		[&"roof_access", &"rooftop_run_b", &"roof_descent"],
		[&"shaft_up", &"shaft_top"], [&"quarry_edge"], [&"turbine_hall"], [&"timber_camp"]]},
}
const THEME_REST := 3         ## sectors before a theme comes back at the earliest
## Halls under the open sky or with a glass roof: nobody can switch the sun off there.
const DAYLIGHT: Array[StringName] = [&"street_segment", &"street_courtyard", &"switchyard", &"tram_depot", &"signal_tower", &"street_gate",
	&"old_town", &"drydock", &"quarry_edge", &"timber_camp", &"roof_helipad", &"rooftop_run_a", &"rooftop_run_b",
	&"atrium_hall", &"atrium_rise", &"atrium_sink", &"atrium_garden"]
const OUTDOOR := {&"freight": 3, &"city": 2, &"heights": 3}   ## the first n groups are the outdoor stretch, one per sector
const LINKS: Array[StringName] = [&"corridor_straight", &"service_tunnel", &"lab_corridor", &"lab_relay", &"skybridge", &"underpass"]
const LOCKER_LINKS: Array[StringName] = [&"service_tunnel", &"corridor_straight"]

var info: Array[Dictionary] = []      ## parallel to placed: {hall, sector, theme, link, first, locker, elite, blackout}
var sector := 0
var _hall := 0                        ## halls laid so far
var _queue: Array[Dictionary] = []    ## pieces planned but not placed: {id, link, locker}
var _used := {}                       ## id -> hall it was last used in
var _order: Array[StringName] = []
var _round: Array[StringName] = []
var _last_link := &""

func _init(seed_value: int, library: Array = []) -> void:
	super(seed_value, library)
	_open_first = false
	y_low = -40.0                 # nothing passes above or below a straight chain, stairs keep the drift small
	y_high = 60.0
	info.append({"hall": 1, "sector": 1, "theme": &"", "link": true, "first": true, "locker": false, "elite": false, "blackout": false})

static func sector_of(hall: int) -> int:
	return 1 + (maxi(hall, 1) - 1) / PER_SECTOR

static func is_elite(hall: int) -> bool:
	return hall % ELITE_EVERY == 0

func hall_of(idx: int) -> int:
	return int(info[idx].hall)

func theme_name(idx: int) -> String:
	return THEMES[info[idx].theme].name if THEMES.has(info[idx].theme) else ""

## First placed piece of the hall that `idx` belongs to. Its entry is where hunters come from: in hall 1 the start room's door.
func first_of(idx: int) -> int:
	while idx > 1 and hall_of(idx - 1) == hall_of(idx):
		idx -= 1
	return idx

## Nothing in the chain is ever taken back, so everything placed may be built.
func request_ceiling() -> int:
	return max_depth()

func build_route(_rooms: Array) -> bool:
	return false

func extend() -> bool:
	if _queue.is_empty():
		_plan_sector()
	var piece: Dictionary = _queue.front()
	var id: StringName = piece.id
	if piece.get("free", false):
		id = _link_for_height(id)
		if id == piece.id and not piece.wanted:
			_queue.pop_front()                 # level ground and no pause planned here
			return extend()
	if not _add(id, piece):
		push_error("Push chain: %s does not fit behind %s" % [id, (placed.back() as Placed).def.id])
		dead = true
		return false
	_queue.pop_front()
	return true

func _add(id: StringName, piece: Dictionary) -> bool:
	var def := ChunkLibrary.get_def(id)
	var entry_i := _entry_index(def, frontier.type)
	var p := _place(def, entry_i, frontier, [frontier.from], "")
	if p == null or not _link(frontier.from, p, entry_i):
		return false
	_set_frontier(p.id, 0)
	var hall := _hall + 1
	if not piece.link:
		_hall = hall
	info.append({"hall": hall, "sector": sector_of(hall), "theme": piece.theme, "link": piece.link, "first": hall_of(p.id - 1) != hall,
		"locker": piece.locker, "elite": is_elite(hall) and not piece.link, "blackout": piece.get("blackout", false)})
	return true

## Stairs bring a chain that climbed or sank back towards the start level. A link never repeats at once.
func _link_for_height(id: StringName) -> StringName:
	var y: float = frontier.pos.y
	if y > Y_CALM:
		return &"stairwell_down"
	if y < -Y_CALM:
		return &"stairwell_up"
	return id

## One round plays all five themes. Street themes never touch (their gates would repeat), and a theme rests across the seam.
func _next_theme() -> StringName:
	if _order.is_empty():
		var before := _round
		for i in 400:
			_order.assign(THEMES.keys())
			for j in range(_order.size() - 1, 0, -1):
				var k := rng.randi_range(0, j)
				var tmp := _order[j]
				_order[j] = _order[k]
				_order[k] = tmp
			if _order_ok(before):
				break
		_round = _order.duplicate()
	return _order.pop_front()

func _order_ok(before: Array[StringName]) -> bool:
	var line := before + _order
	for i in range(before.size(), line.size()):
		if i > 0 and THEMES[line[i]].street and THEMES[line[i - 1]].street:
			return false
		if not before.is_empty() and i - line.find(line[i]) < THEME_REST:
			return false
	return true

static func halls_in(group: Array) -> int:
	return group.filter(func(id: StringName) -> bool: return id in HALLS).size()

func _age(group: Array) -> int:
	var newest := -1000
	for id: StringName in group:
		if id in HALLS:
			newest = maxi(newest, int(_used.get(id, -1000)))
	return newest

func _plan_sector() -> void:
	sector += 1
	var theme := _next_theme()
	var groups: Array = (THEMES[theme].groups as Array).duplicate()
	var outdoor: int = OUTDOOR.get(theme, 0)
	# A room that is planned here but not registered yet is simply not played.
	groups = groups.filter(func(g: Array) -> bool: return g.all(func(id: StringName) -> bool: return id in ChunkLibrary.IDS))
	var picked: Array = []
	var left := PER_SECTOR
	if outdoor > 0:
		var trips := _oldest_first(groups.slice(0, outdoor))
		picked.append(trips[0])
		left -= halls_in(trips[0])
		groups = groups.slice(outdoor)
	# The least recently played rooms first, always a set that fills the five halls exactly.
	var rest := _oldest_first(groups)
	picked.append_array(_fill(rest, left, _kin(picked)))
	if halls_in(_flat(picked)) < PER_SECTOR:
		picked = picked.slice(0, 1 if outdoor > 0 else 0)
		picked.append_array(_fill(_oldest_first(groups), left, {}))
	_shuffle(picked)
	if not picked[-1][-1] in HALLS:            # a sector ends in a hall, the locker corridor follows
		picked.push_front(picked.pop_back())
	if sector == 1:
		# Begin on the floor of a wide hall, not in a stairwell or behind a gate.
		for i in picked.size():
			if picked[i].size() == 1 and picked[i][0] != &"garage_climb":
				var g: Array = picked[i]
				picked.remove_at(i)
				picked.push_front(g)
				break
	var dark := -1
	if sector >= 4:
		var rooms := _flat(picked).filter(func(id: StringName) -> bool: return id in HALLS)
		var closed := range(PER_SECTOR).filter(func(i: int) -> bool: return i > 0 and not rooms[i] in DAYLIGHT)
		dark = closed[rng.randi() % closed.size()] if not closed.is_empty() else 0
	var n := 0
	for i in picked.size():
		if i == 0 and sector > 1:
			_queue.append({"id": LOCKER_LINKS[rng.randi() % LOCKER_LINKS.size()], "link": true, "locker": true, "theme": theme})
		elif i > 0:
			var wanted: bool = rng.randf() < 0.55 and picked[i][0] in HALLS and picked[i - 1][-1] in HALLS
			_queue.append({"id": _pick_link(), "link": true, "locker": false, "theme": theme, "free": true, "wanted": wanted})
		for id: StringName in picked[i]:
			var is_hall := id in HALLS
			_queue.append({"id": id, "link": not is_hall, "locker": false, "theme": theme, "blackout": is_hall and n == dark})
			if is_hall:
				_used[id] = (sector - 1) * PER_SECTOR + n + 1
				n += 1

func _pick_link() -> StringName:
	var pool := LINKS.filter(func(id: StringName) -> bool: return id != _last_link)
	_last_link = pool[rng.randi() % pool.size()]
	return _last_link

static func _flat(groups: Array) -> Array:
	var out: Array = []
	for g: Array in groups:
		out.append_array(g)
	return out

## Floor plans already in the sector: a mirrored or raised twin does not count as variety.
static func _kin(groups: Array) -> Dictionary:
	var out := {}
	for id: StringName in _flat(groups):
		out[ChunkLibrary.get_def(id).layout_key()] = true
	return out

func _fill(groups: Array, want: int, kin: Dictionary) -> Array:
	if want == 0:
		return []
	for i in groups.size():
		var g: Array = groups[i]
		var size := halls_in(g)
		if size > want:
			continue
		var twin := _kin([g])
		if twin.keys().any(func(k: StringName) -> bool: return kin.has(k)):
			continue
		var both := kin.duplicate()
		both.merge(twin)
		var tail := _fill(groups.slice(i + 1), want - size, both)
		if size == want or not tail.is_empty():
			return [g] + tail
	return []

func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = list[i]
		list[i] = list[j]
		list[j] = tmp

## Seeded order, then rooms that rested long enough before those that did not.
func _oldest_first(groups: Array) -> Array:
	var list := groups.duplicate()
	_shuffle(list)
	var now := (sector - 1) * PER_SECTOR
	var fresh := list.filter(func(g: Array) -> bool: return now - _age(g) >= REST)
	var stale := list.filter(func(g: Array) -> bool: return now - _age(g) < REST)
	stale.sort_custom(func(a: Array, b: Array) -> bool: return _age(a) < _age(b))
	return fresh + stale
