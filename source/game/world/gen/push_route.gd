extends ChunkGenerator
## The straight chain of Push (docs/MODES.md): one hall after the other, every door ahead of the last one. No forks, no
## turns, nothing to choose, so a step can never fail on an overlap and nothing is ever rolled back.
## A sector is five halls of one theme. A theme only changes into one that lies next to it (WAYS), and never from one door to
## the next: the last one or two halls of the sector are the way over. From the works into the canyon that is the loading yard
## with sand blown in, then the dry road, and the next sector opens in the mouth of the canyon.
## Short links (corridors, stairs, skybridge) belong to the hall behind them. In the open country there are none.
## Pure function of the seed: a Daily is the same chain for everybody.

const PER_SECTOR := 5
const ELITE_EVERY := 10
const REST := 14              ## halls before a room comes back while a rested one is left
const Y_CALM := 4.0           ## beyond this height a stair leads back towards the start level

## Rooms that count as a hall. Everything else on the chain is a link.
const HALLS: Array[StringName] = [
	&"warehouse_hall", &"freight_terminal", &"dispatch_sorter", &"dispatch_control",
	&"street_segment", &"street_courtyard", &"switchyard", &"tram_depot", &"signal_tower", &"street_gate",
	&"garage_deck", &"garage_climb", &"atrium_hall", &"atrium_rise", &"atrium_sink", &"atrium_garden", &"old_town",
	&"factory_floor", &"press_foundry", &"turbine_hall", &"works_crossing", &"bunker_exchange",
	&"drydock", &"pumping_station", &"pumphouse", &"water_treatment",
	&"sand_yard", &"dry_road", &"canyon_mouth", &"canyon_gorge", &"quarry_edge", &"shaft_up", &"shaft_top",
	&"forest_trail", &"timber_camp", &"ranger_lodge", &"roof_helipad", &"rooftop_run_a", &"rooftop_run_b",
]

## Each group is played as one piece: an outdoor stretch always includes its real way in and out.
const THEMES := {
	&"freight": {"name": "FREIGHT YARD", "groups": [
		[&"loading_dock", &"switchyard", &"street_gate"], [&"loading_dock", &"tram_depot", &"street_gate"], [&"loading_dock", &"signal_tower", &"street_gate"],
		[&"dispatch_sorter", &"dispatch_control"], [&"warehouse_hall"], [&"freight_terminal"]]},
	&"town": {"name": "OLD TOWN", "groups": [
		[&"loading_dock", &"street_courtyard", &"street_gate"], [&"loading_dock", &"street_segment", &"street_gate"],
		[&"old_town"], [&"garage_deck"], [&"garage_climb"], [&"atrium_hall"], [&"atrium_rise"], [&"atrium_sink"], [&"atrium_garden"]]},
	&"works": {"name": "STEEL WORKS", "groups": [
		[&"factory_floor"], [&"press_foundry"], [&"bunker_exchange"], [&"freight_terminal"], [&"turbine_hall"]]},
	&"water": {"name": "WATERFRONT", "groups": [
		[&"drydock"], [&"pumping_station"], [&"pumphouse"], [&"water_treatment"], [&"garage_climb"], [&"garage_deck"]]},
	&"wood": {"name": "TIMBERLAND", "wild": true, "groups": [[&"forest_trail"], [&"timber_camp"], [&"ranger_lodge"]]},
	&"canyon": {"name": "DRY CANYON", "wild": true, "groups": [[&"canyon_mouth", &"canyon_gorge", &"quarry_edge"]]},
	&"roofs": {"name": "ROOFTOPS", "groups": [[&"roof_access", &"rooftop_run_a", &"roof_helipad", &"rooftop_run_b", &"roof_descent"]]},
}
## Which theme lies next to which, and the halls that lead over. Several lists are a choice.
const WAYS := {
	&"freight": {&"works": [[&"freight_terminal"]], &"water": [[&"drydock"]], &"town": [[&"loading_dock", &"tram_depot", &"street_gate"], [&"loading_dock", &"signal_tower", &"street_gate"]],
		&"canyon": [[&"sand_yard", &"dry_road"]]},
	&"town": {&"wood": [[&"atrium_garden", &"works_crossing"]], &"roofs": [[&"garage_climb"], [&"atrium_rise"]], &"water": [[&"garage_deck"]], &"freight": [[&"loading_dock", &"street_segment", &"street_gate"]]},
	&"works": {&"canyon": [[&"sand_yard", &"dry_road"]], &"water": [[&"turbine_hall"], [&"drydock"]], &"freight": [[&"freight_terminal"]], &"wood": [[&"atrium_garden", &"works_crossing"]]},
	&"water": {&"works": [[&"turbine_hall"]], &"freight": [[&"drydock"]], &"town": [[&"garage_deck"], [&"garage_climb"]]},
	&"wood": {&"water": [[&"pumphouse"]], &"town": [[&"atrium_garden"]]},
	&"canyon": {&"works": [[&"shaft_up", &"shaft_top"]], &"freight": [[&"shaft_up", &"shaft_top"]]},
	&"roofs": {&"town": [[&"atrium_sink"]], &"works": [[&"turbine_hall"]]},
}
const STARTS: Array[StringName] = [&"town", &"town", &"works", &"freight", &"water"]
const THEME_REST := 3         ## sectors before a theme comes back, two when nothing else lies next to it
const CLOSE := 10             ## halls before a room may come back at all
const GATE := &"street_gate"  ## the one hall that several outdoor stretches share
const GATE_CLOSE := 6
## Halls under the open sky or with a glass roof: nobody can switch the sun off there.
const DAYLIGHT: Array[StringName] = [&"street_segment", &"street_courtyard", &"switchyard", &"tram_depot", &"signal_tower", &"street_gate",
	&"old_town", &"drydock", &"sand_yard", &"dry_road", &"canyon_mouth", &"canyon_gorge", &"quarry_edge", &"forest_trail", &"timber_camp", &"ranger_lodge",
	&"works_crossing", &"roof_helipad", &"rooftop_run_a", &"rooftop_run_b", &"atrium_hall", &"atrium_rise", &"atrium_sink", &"atrium_garden"]
## Same floor plan, mirrored, raised or lowered: counts as the same room for variety.
const TWINS := {&"garage_climb": &"garage_deck", &"atrium_rise": &"atrium_hall", &"atrium_sink": &"atrium_hall", &"rooftop_run_b": &"rooftop_run_a"}
## Rooms entered through a 10 m opening without a door. They follow directly on the room before.
const OPEN_ENTRY: Array[StringName] = [&"dry_road", &"canyon_mouth", &"canyon_gorge", &"quarry_edge"]
const LINKS: Array[StringName] = [&"corridor_straight", &"service_tunnel", &"lab_corridor", &"lab_relay", &"skybridge", &"underpass"]
const LOCKER_LINKS: Array[StringName] = [&"service_tunnel", &"corridor_straight"]

var info: Array[Dictionary] = []      ## parallel to placed: {hall, sector, theme, link, first, locker, elite, blackout}
var sector := 0
var _hall := 0                        ## halls laid so far
var _queue: Array[Dictionary] = []    ## pieces planned but not placed: {id, link, locker}
var _used := {}                       ## id -> hall it was last used in
var _theme := &""                     ## of the sector planned next
var _seen := {}                       ## theme -> sector it was last played in
var _last_link := &""

## (seed) -> PushRoute. Test builds lay a chain that begins with the room to look at. Empty in every normal game.
static var maker := Callable()

static func lay(seed_value: int) -> ChunkGenerator:
	return maker.call(seed_value) if maker.is_valid() else new(seed_value)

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

## What comes next, in order, for at least `halls` more halls. Plans without building a single room and changes nothing about
## the chain: a stairwell may still slip in where the height has to be made up for (stairwell_up, stairwell_down).
func upcoming(halls: int) -> Array[StringName]:
	while _queue.filter(func(d: Dictionary) -> bool: return not d.link).size() < halls:
		_plan_sector()
	var out: Array[StringName] = []
	for d: Dictionary in _queue:
		out.append(d.id)
	return out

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

static func halls_in(group: Array) -> int:
	return group.filter(func(id: StringName) -> bool: return id in HALLS).size()

func _age(group: Array) -> int:
	var newest := -1000
	for id: StringName in group:
		if id in HALLS:
			newest = maxi(newest, int(_used.get(id, -1000)))
	return newest

static func _ready_(g: Array) -> bool:
	return g.all(func(id: StringName) -> bool: return id in ChunkLibrary.IDS)

## May this stretch come at hall `at`? No room within CLOSE halls, the shared street gate a little sooner.
func _rested(g: Array, at: int) -> bool:
	return g.all(func(id: StringName) -> bool: return not id in HALLS or at - int(_used.get(id, -1000)) >= (GATE_CLOSE if id == GATE else CLOSE))

## The theme that follows, weighted by how long it has not been seen, among the neighbours that have a rested way over.
func _next_theme(theme: StringName, end: int) -> StringName:
	for rest: int in [THEME_REST, 2, 1]:
		var names: Array[StringName] = []
		var weight := 0.0
		for to: StringName in WAYS[theme]:
			var age: int = sector + 1 - int(_seen.get(to, -6))
			if age >= rest and (WAYS[theme][to] as Array).any(func(g: Array) -> bool: return _ready_(g) and _rested(g, end)):
				names.append(to)
				weight += _pull(to)
		var pick := rng.randf() * weight
		for to in names:
			pick -= _pull(to)
			if pick <= 0.0:
				return to
		if not names.is_empty():
			return names[-1]
	return WAYS[theme].keys()[0]

## Long unseen themes pull harder, the open country a little more than the halls.
func _pull(to: StringName) -> float:
	var age := minf(sector + 1 - int(_seen.get(to, -6)), 9.0)
	return age * age * (1.7 if THEMES[to].get("wild", false) else 1.0)

func _plan_sector() -> void:
	sector += 1
	if _theme == &"":
		_theme = STARTS[rng.randi() % STARTS.size()]
	var theme := _theme
	var first := (sector - 1) * PER_SECTOR + 1
	_seen[theme] = sector
	var next := _next_theme(theme, first + PER_SECTOR - 2)
	var over := _oldest_first((WAYS[theme][next] as Array).filter(_ready_))
	var way: Array = over[0]
	for g: Array in over:
		if _rested(g, first + PER_SECTOR - halls_in(g)):
			way = g
			break
	# The body: rooms of the theme, the least recently played first, none that the way over needs.
	var picked := _body(theme, first, PER_SECTOR - halls_in(way), way)
	_shuffle(picked)
	if sector == 1:
		# Begin on the floor of a wide hall, not in a stairwell or behind a gate.
		for i in picked.size():
			if picked[i].size() == 1 and picked[i][0] != &"garage_climb":
				var g: Array = picked[i]
				picked.remove_at(i)
				picked.push_front(g)
				break
	picked.append(way)
	# A small theme (wood, canyon, roofs) hands over early: the next one begins behind the way over. The canyon cannot, it is one
	# piece and would be missing in its own sector. Then a neighbour of the next theme helps out, before the way over: nothing
	# else fits behind an open road.
	var way_at := picked.size() - 1
	for from: StringName in [next] + (WAYS[next] as Dictionary).keys() + THEMES.keys():
		var missing := PER_SECTOR - halls_in(_flat(picked))
		if missing <= 0:
			break
		if from == next:
			if (THEMES[from].groups as Array).size() > 1:
				picked.append_array(_body(from, first + PER_SECTOR - missing, missing, _flat(picked)))
		elif not THEMES[from].get("wild", false):
			for g: Array in _body(from, first + PER_SECTOR - missing - halls_in(way), missing, _flat(picked)):
				picked.insert(way_at, g)
				way_at += 1
	_theme = next
	_queue_up(picked, theme)

## Groups of a theme that fill `want` halls exactly, or as many as there are.
func _body(theme: StringName, at: int, want: int, taken: Array) -> Array:
	var all: Array = (THEMES[theme].groups as Array).filter(func(g: Array) -> bool:
		return _ready_(g) and not g.any(func(id: StringName) -> bool: return id in HALLS and id in taken))
	var fresh := _oldest_first(all.filter(func(g: Array) -> bool: return _rested(g, at)))
	for n in range(want, 0, -1):
		for kin: Dictionary in [_kin([taken]), {}]:
			var set_ := _fill(fresh, n, kin)
			if not set_.is_empty():
				return set_
	return []

func _queue_up(picked: Array, theme: StringName) -> void:
	var halls := _flat(picked).filter(func(id: StringName) -> bool: return id in HALLS)
	var dark := -1
	if sector >= 4:
		var closed := range(halls.size()).filter(func(i: int) -> bool: return i > 0 and not halls[i] in DAYLIGHT)
		dark = closed[rng.randi() % closed.size()] if not closed.is_empty() else 0
	var n := 0
	var locker := sector > 1
	for i in picked.size():
		var opens: StringName = picked[i][0]
		var before: StringName = _queue[-1].id if not _queue.is_empty() else ((placed.back() as Placed).def.id if not placed.is_empty() else &"")
		var indoors := not _wild(opens) and not _wild(before)
		if not opens in OPEN_ENTRY:
			if i == 0 and locker and indoors:
				_queue.append({"id": LOCKER_LINKS[rng.randi() % LOCKER_LINKS.size()], "link": true, "locker": true, "theme": theme})
				locker = false
			elif (i > 0 or locker) and indoors:
				var wanted: bool = rng.randf() < 0.55 and opens in HALLS and before in HALLS
				_queue.append({"id": _pick_link(), "link": true, "locker": false, "theme": theme, "free": true, "wanted": wanted})
		for id: StringName in picked[i]:
			var is_hall := id in HALLS
			# In the open country the locker stands in the first hall itself.
			_queue.append({"id": id, "link": not is_hall, "locker": locker and is_hall, "theme": theme, "blackout": is_hall and n == dark})
			if is_hall:
				locker = false
				_used[id] = (sector - 1) * PER_SECTOR + n + 1
				n += 1

## Open country: rock and trees go straight on, no corridor and no stairwell in between.
static func _wild(id: StringName) -> bool:
	for theme: StringName in THEMES:
		if THEMES[theme].get("wild", false) and (THEMES[theme].groups as Array).any(func(g: Array) -> bool: return id in g):
			return true
	return id in [&"dry_road"]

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
		out[TWINS.get(id, id)] = true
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
