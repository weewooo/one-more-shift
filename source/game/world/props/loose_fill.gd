extends "res://game/world/chunks/hall_fill.gd"
## Puts loose things to kick into a finished room: small groups that belong to the place, in the lee of cover, along walls, near
## traps and edges, where fights happen. Uses the floor plan of hall_fill.gd, so doors, ways, stairs, posts and traps stay free,
## and only the outer part of open floor is used, never a narrow way. The places are worked out once and stored in loose_plans.gd:
##   gd.ps1 -TimeoutSec 600 res://tests/bake_loose.tscn
const Stored := preload("res://game/world/props/loose_plans.gd")
const WANT := Vector2i(3, 6)               ## things per hall: two or three groups, more is litter
const LANE := 1.25                         ## m that stay free beside a group on at least one side
const DOOR_FREE := 4.2                     ## m in front of and behind every inner door
static var renew := false

## place -> groups. A group: [weight, radius m, [kind, x, z, yaw, layer] ...]. layer 1 stands on the thing before it.
const GROUPS := {
	&"goods": [
		[3, 0.75, [&"crate_wood_large", -0.32, 0.0, 0.1, 0], [&"crate_wood_large", 0.34, 0.06, -0.15, 0], [&"crate_wood_long", -0.02, 0.02, 1.45, 1]],
		[3, 0.7, [&"barrel_steel", 0.0, 0.0, 0.0, 0], [&"barrel_steel", 0.68, 0.14, 0.7, 0]],
		[3, 0.8, [&"flat_cart", 0.0, 0.0, 0.2, 0]],
		[2, 0.6, [&"cardboard_box", -0.26, 0.0, 0.2, 0], [&"cardboard_box", 0.28, 0.1, -0.5, 0], [&"cardboard_box", -0.22, 0.02, 0.9, 1]],
		[1, 0.45, [&"plastic_crate", 0.0, 0.0, 0.3, 0], [&"plastic_crate", 0.02, 0.0, 0.1, 1]],
	],
	&"works": [
		[3, 0.4, [&"gas_bottle", 0.0, 0.0, 0.0, 0], [&"gas_bottle", 0.3, 0.05, 0.6, 0]],
		[3, 0.7, [&"barrel_steel", 0.0, 0.0, 0.0, 0], [&"paint_bucket", 0.6, 0.1, 0.4, 0]],
		[2, 0.8, [&"flat_cart", 0.0, 0.0, 0.2, 0]],
		[2, 0.5, [&"paint_bucket", 0.0, 0.0, 0.0, 0], [&"paint_bucket", 0.36, 0.1, 0.9, 0]],
		[1, 0.6, [&"crate_wood_long", 0.0, 0.0, 0.1, 0], [&"crate_wood_long", 0.04, 0.02, -0.2, 1]],
	],
	&"office": [
		[4, 0.45, [&"office_chair", 0.0, 0.0, 0.7, 0]],
		[2, 0.6, [&"cardboard_box", -0.26, 0.0, 0.2, 0], [&"cardboard_box", 0.28, 0.1, -0.5, 0], [&"cardboard_box", -0.22, 0.02, 0.9, 1]],
		[1, 0.45, [&"trash_can_metal", 0.0, 0.0, 0.0, 0]],
	],
	&"street": [
		[3, 0.6, [&"trash_can_metal", 0.0, 0.0, 0.0, 0], [&"cardboard_box", 0.62, 0.05, 0.6, 0]],
		[3, 0.6, [&"tyre", 0.0, 0.0, 0.2, 0], [&"tyre", 0.03, 0.02, 0.9, 1], [&"tyre", 0.6, 0.1, 0.0, 0]],
		[2, 0.4, [&"football", 0.0, 0.0, 0.0, 0]],
		[1, 0.45, [&"plastic_crate", 0.0, 0.0, 0.3, 0], [&"plastic_crate", 0.02, 0.0, 0.1, 1]],
	],
	&"roof": [
		[3, 0.5, [&"paint_bucket", 0.0, 0.0, 0.0, 0], [&"paint_bucket", 0.36, 0.1, 0.9, 0]],
		[2, 0.4, [&"gas_bottle", 0.0, 0.0, 0.0, 0]],
		[2, 0.45, [&"plastic_crate", 0.0, 0.0, 0.3, 0], [&"plastic_crate", 0.02, 0.0, 0.1, 1]],
		[2, 0.6, [&"crate_wood_long", 0.0, 0.0, 0.1, 0], [&"crate_wood_long", 0.04, 0.02, -0.2, 1]],
		[1, 0.4, [&"football", 0.0, 0.0, 0.0, 0]],
	],
	&"wild": [
		[3, 0.7, [&"barrel_steel", 0.0, 0.0, 0.0, 0], [&"barrel_steel", 0.68, 0.14, 0.7, 0]],
		[3, 0.75, [&"crate_wood_large", -0.32, 0.0, 0.1, 0], [&"crate_wood_long", 0.42, 0.1, 1.2, 0], [&"crate_wood_long", -0.3, 0.02, 0.4, 1]],
		[1, 0.4, [&"gas_bottle", 0.0, 0.0, 0.0, 0]],
	],
}
## Room -> places, where the theme alone says too little.
const PLACES := {"dispatch_sorter": "goods office", "dispatch_control": "office goods", "atrium_hall": "office", "atrium_rise": "office", "atrium_sink": "office works",
	"atrium_garden": "works", "warehouse_hall": "goods", "quarry_edge": "wild works", "timber_camp": "wild", "forest_trail": "wild", "ranger_lodge": "wild",
	"sand_yard": "wild goods", "dry_road": "street wild", "canyon_mouth": "wild", "canyon_gorge": "wild", "old_town": "street goods", "drydock": "works goods",
	"freight_terminal": "goods", "tram_depot": "works", "switchyard": "works goods", "signal_tower": "works", "garage_deck": "street goods", "garage_climb": "street"}
const THEMES := {&"warehouse": "goods", &"factory": "works goods", &"street": "street", &"garage": "street goods", &"rooftop": "roof", &"atrium": "office",
	&"industrial": "wild", &"corridor": "works", &"stairwell": "works"}

static func places_of(c: ChunkBase) -> PackedStringArray:
	return String(PLACES.get(String(c.chunk_id), THEMES.get(c.meta().get("biome", &"warehouse"), "goods"))).split(" ")

## [[kind, position of its underside, yaw, layer], ...] in the space of the room. Safe on a worker thread.
static func things(c: ChunkBase) -> Array:
	if c.has_meta(&"kept_clear"):              # a narrow place that was cleared on purpose stays clear
		return []
	return new()._work_out(c) if renew else Stored.PLANS.get(key_of(c), [])      # open world and Zombie map have no plan: nothing

## Zombie has its own rules for what stands around (and no hook), there nothing is added.
static func wanted(tree: SceneTree) -> bool:
	return tree == null or not tree.get_meta(&"oms_survival", false)

## One thing. Layer 1 and more stands on the thing put there just before it.
static func put(parent: Node3D, item: Array) -> LooseProp:
	var below: LooseProp = null
	if int(item[3]) > 0 and parent.get_child_count() > 0:
		below = parent.get_child(-1) as LooseProp
	var p := LooseProp.new()
	p.prop_kind = item[0]
	p.rotation.y = item[2]
	p.position = item[1]
	parent.add_child(p)                 # it knows its size only now
	p.position.y = below.position.y + below._half.y + p._half.y + 0.008 if below != null else float(item[1].y) + p._half.y + 0.004
	p._home = p.transform
	p.reset_physics_interpolation()
	p.rest()
	return p

func _work_out(c: ChunkBase) -> Array:
	room = c
	rng.seed = hash("loose" + String(c.chunk_id) + c.variant)
	o = c.bounds.position
	nx = int(c.bounds.size.x / G)
	nz = int(c.bounds.size.z / G)
	for i in c._cols.size():
		boxes.append(c._col_aabb(i))
		var b := (c._cols[i][0] as Transform3D).basis
		walls.append(not c._prop_cols.has(i) and absf(b.x.x * b.x.z) < 0.001 and absf(b.y.y) > 0.999)
	_look()
	var groups: Array = []
	for place in places_of(c):
		for g: Array in GROUPS[StringName(place)]:
			for k in int(g[0]):
				groups.append(g)
	var out: Array = []
	var levels := _levels()
	if levels.is_empty():
		return out
	var most := clampi(int(nx * nz * G * G / 220.0), WANT.x, WANT.y)
	var spots: Array[Vector3] = []
	var last := {}
	for y: float in levels:
		_survey(y, {})
		_lanes(y)
		for d: Array in c._openings:                       # the rule of tools/clean/doors.js: 4 m on both sides
			if absf(d[0].y - y) < 2.5:
				var reach := Vector3(float(d[2]) * 0.5 + 0.35, 0, DOOR_FREE) if d[1] else Vector3(DOOR_FREE, 0, float(d[2]) * 0.5 + 0.35)
				_keep(d[0] - reach, d[0] + reach)
		var walk := _walkable(y)
		var reachable := not walk.is_empty()
		var marks := _marks(y)
		for t in 900:
			if out.size() >= most:
				break
			var g: Array = groups[rng.randi() % groups.size()]
			if last.get(g, 0) >= 2 and groups.size() > 8:
				continue
			var r: float = g[1]
			var near: Vector3 = marks[rng.randi() % marks.size()] if not marks.is_empty() and t % 3 != 0 else Vector3(rng.randf_range(o.x, o.x + nx * G), y, rng.randf_range(o.z, o.z + nz * G))
			var p := near + Vector3(rng.randf_range(-3.5, 3.5), 0, rng.randf_range(-3.5, 3.5))
			p.y = y
			if not _good(p, r, walk if reachable else PackedByteArray()):
				continue
			var crowd := false
			for q in spots:
				crowd = crowd or q.distance_to(p) < 8.0
			if crowd:
				continue
			var spin := Basis(Vector3.UP, rng.randf() * TAU)
			var group: Array = []
			for k in range(2, g.size()):
				var item: Array = g[k]
				var at := p + spin * Vector3(item[1], 0, item[2])
				group.append([item[0], at.snapped(Vector3.ONE * 0.001), snappedf(spin.get_euler().y + float(item[3]), 0.001), item[4]])
			# A plinth of 7 to 15 cm is neither floor nor solid for the survey: nothing may stand inside it.
			if group.any(func(item: Array) -> bool: return not absf(room._floor_y(item[1] + Vector3.UP * 0.2) - y) < 0.08):
				continue
			spots.append(p)
			last[g] = int(last.get(g, 0)) + 1
			out.append_array(group)
			_ring(p, r + 0.4, y)
	return out

## Heights on which people fight: those of the posts and doors.
func _levels() -> Array:
	var count := {}
	for s: Dictionary in room._slots:
		var y := snappedf(s.pos.y, 0.05)
		count[y] = int(count.get(y, 0)) + 1
	for port: ConnectorDef in room._ent + room._ext:
		var y := snappedf(port.pos.y, 0.05)
		count[y] = int(count.get(y, 0)) + 1
	var out := count.keys()
	out.sort_custom(func(a: float, b: float) -> bool: return count[a] > count[b] or (count[a] == count[b] and a < b))
	return out.slice(0, 3)

## Where fights happen: posts, cover, traps, barrels.
func _marks(y: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s: Dictionary in room._slots:
		if absf(s.pos.y - y) < 0.6:
			out.append(s.pos)
	for h: Dictionary in room._hazards:
		if absf(h.pos.y - y) < 2.5:
			out.append(Vector3(h.pos.x, y, h.pos.z))
			out.append(Vector3(h.pos.x, y, h.pos.z))
	for p in room._covers:
		if absf(p.y - y) < 1.5:
			out.append(Vector3(p.x, y, p.z))
	return out

## Free floor under the whole group, something solid close by (nothing lies in the middle of a way), room to pass on the other side.
func _good(p: Vector3, r: float, walk: PackedByteArray) -> bool:
	if _open(p.x - r, p.x + r, p.z - r, p.z + r) < 0.999:
		return false
	var cell := _cell(p.x, p.z)
	if not walk.is_empty() and walk[cell.y * nx + cell.x] == 0:
		return false
	var body := AABB(p - Vector3(r, -0.05, r), Vector3(r * 2.0, 1.2, r * 2.0))
	if not _clear(body.grow(-0.05)):
		return false
	var lean := false
	var free := 0
	for d: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var side := p + d * (r + 0.45)
		if _open(side.x - 0.2, side.x + 0.2, side.z - 0.2, side.z + 0.2, true) < 0.5:
			lean = true
		var lane := p + d * (r + LANE * 0.5)
		var half := Vector3(LANE * 0.5, 0, r) if d.x != 0.0 else Vector3(r, 0, LANE * 0.5)
		if _open(lane.x - half.x, lane.x + half.x, lane.z - half.z, lane.z + half.z, true) > 0.999:
			free += 1
	return lean and free >= 1
