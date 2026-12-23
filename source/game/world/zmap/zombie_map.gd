class_name ZombieMap
extends ChunkLvl
## Calder Freight, the round-based zombie map. Plan data lives in zmap_data.gd, the room contents in zmap_south.gd and
## zmap_north.gd. This file builds shells, passages, blockers, clips, navigation and lights.
##
## Usage: var map := ZombieMap.create(); add_child(map); map.build_dynamic()
## Buying a door: free door_node(id), then set_zone_open() for the zone behind it. The passage becomes walkable on its own
## once its blocker is gone and both zones are open.
## Yaw convention: the local +Z axis of a station or door points to the player side. For doors that is zones[0].

const PATH := "res://game/world/zmap/depot.tscn"
const Plan := preload("res://game/world/zmap/zmap_data.gd")
const South := preload("res://game/world/zmap/zmap_south.gd")
const North := preload("res://game/world/zmap/zmap_north.gd")
const Fill := preload("res://game/world/zmap/zmap_fill.gd")
const Lighting := preload("res://game/world/zmap/zmap_lighting.gd")
const Blockers := preload("res://game/world/zmap/zmap_blockers.gd")
const WARM := Color("ffd8a1")
const COOL := Color("c9ddf9")
const EDGE := 59.0                 ## inner face of the outermost backing walls
const CELL := 4.0                  ## column size of the collision lookup

var _zone: StringName
var _parts: Node3D                 ## holds everything the geometry check must not read as props
var _clip: StaticBody3D
var _doors := {}                   ## id -> blocker
var _open := {}                    ## zone id -> bool
var _zone_nav := {}                ## zone id -> NavigationRegion3D
var _door_nav := {}                ## door id -> NavigationRegion3D
var _lamps: Array[Dictionary] = []
var _zone_lights := {}             ## zone id -> Node3D
var _fittings := 0
var _pilasters: Array = []         ## [side, coordinate, from, to] wanted by the shell of the current zone
var _marks: Array = []             ## [side, coordinate, half width] taken by lettering and windows
var _perch: Array[AABB] = []       ## footprints whose top carries a slide-off clip
static var _baked := {}            ## tile key -> NavigationMesh, the plan is fixed

static func create() -> ZombieMap:
	ChunkMats.warm()
	var map := (load(PATH) as PackedScene).instantiate() as ZombieMap
	map.build_static()
	return map

func fx_biome() -> StringName:
	return Lighting.BIOME

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.0, "tags": PackedStringArray(["combat_room"])}

# ---- contract -------------------------------------------------------------------------------------------------------
func layout() -> Dictionary:
	var out := {"spawns": [], "zones": [], "doors": [], "windows": [], "risers": [], "wallbuys": [], "perk_slots": [], "box_spots": [], "traps": []}
	out.spawns = Plan.SPAWNS.duplicate()
	for id: StringName in Plan.ZONES:
		var z: Array = Plan.ZONES[id]
		var r: Rect2 = z[1].grow(Plan.GAP * 0.5)
		# Half of the strip belongs to each neighbour, so a player in a passage is always inside one zone.
		var box := AABB(Vector3(r.position.x, -2.5, r.position.y), Vector3(r.size.x, 2.5 + (z[2] if z[3] else Plan.LID), r.size.y))
		out.zones.append({"id": id, "name": z[0], "boxes": [box], "start": id == Plan.START})
	for id: StringName in Plan.DOORS:
		var d: Array = Plan.DOORS[id]
		out.doors.append({"id": id, "zones": [d[0], d[1]], "cost": d[4], "pos": Plan.door_pos(id), "yaw": Plan.wall_yaw(d[2]),
			"size": Vector3(Plan.DOOR_W, Plan.DOOR_H, 3.0), "label": d[6]})
	for w: Array in Plan.WINDOWS:
		out.windows.append({"zone": w[0], "outside": Plan.on_wall(w[0], w[1], w[2], w[3], -1.5), "inside": Plan.on_wall(w[0], w[1], w[2], w[3], 2.0), "sill": Plan.SILL})
	for r: Array in Plan.RISERS:
		out.risers.append({"zone": r[0], "pos": r[1]})
	for b: Array in Plan.WALLBUYS:
		var spot := _station(b, 0.04)
		spot.tier = b[4]
		out.wallbuys.append(spot)
	for p: Array in Plan.PERKS:
		out.perk_slots.append(_station(p, 0.55))
	for b: Array in Plan.BOXES:
		out.box_spots.append(_station(b, 0.6))
	out.power = _station(Plan.POWER, 0.45)
	out.upgrade = _station(Plan.UPGRADE, 0.9)
	for id: StringName in Plan.TRAPS:
		var t: Array = Plan.TRAPS[id]
		var size: Vector3 = t[3]
		out.traps.append({"id": id, "zone": t[0], "kind": t[1], "area": AABB(t[2] - Vector3(size.x * 0.5, 0, size.z * 0.5), size),
			"switch_pos": Plan.on_wall(t[0], t[4], t[5], t[6], 0.04), "switch_yaw": Plan.wall_yaw(t[4])})
	return out

func _station(entry: Array, depth: float) -> Dictionary:
	return {"zone": entry[0], "pos": Plan.on_wall(entry[0], entry[1], entry[2], entry[3], depth), "yaw": Plan.wall_yaw(entry[1])}

func door_node(id: StringName) -> Node3D:
	var node = _doors.get(id)
	return node if is_instance_valid(node) else null

func set_zone_open(id: StringName, open: bool) -> void:
	if not Plan.ZONES.has(id):
		push_error("Unknown zone " + id)
		return
	_open[id] = open
	(_zone_nav[id] as NavigationRegion3D).enabled = open
	if _zone_lights.has(id) and is_instance_valid(_zone_lights[id]):
		_zone_lights[id].visible = open
	_sync_doors()

func zone_open(id: StringName) -> bool:
	return _open.get(id, false)

func _sync_doors() -> void:
	for id: StringName in _door_nav:
		var region = _door_nav[id]
		if is_instance_valid(region):
			var d: Array = Plan.DOORS[id]
			region.enabled = door_node(id) == null and zone_open(d[0]) and zone_open(d[1])

func _blocker_gone(id: StringName) -> void:
	_doors.erase(id)
	_sync_doors()

# ---- build ----------------------------------------------------------------------------------------------------------
func _layout() -> void:
	set_bounds(-60, 60, -4, 15, -60, 60)
	_parts = Node3D.new()
	_parts.name = "Mesh"           # validate_geometry skips this name
	add_child(_parts)
	_clip = StaticBody3D.new()
	_clip.name = "PlayerClip"
	_clip.collision_layer = FallGuard.CLIP_LAYER
	_clip.collision_mask = 0
	_parts.add_child(_clip)
	_ground()
	for id: StringName in Plan.ZONES:
		_zone = id
		_shell(id)
		if id in [&"court", &"canteen", &"street", &"dock", &"hall"]:
			South.build(self, id)
		else:
			North.build(self, id)
		Fill.build(self, id)
		_place_pilasters(id)
		_carve_stations(id)
		_flush_mesh()
	_zone = &""
	for id: StringName in Plan.DOORS:
		_passage(id)
	_flush_mesh()
	for id: StringName in Plan.DOORS:
		var node: StaticBody3D = Blockers.build(self, id)
		_doors[id] = node
		_parts.add_child(node)
		node.tree_exited.connect(_blocker_gone.bind(id))
	for id: StringName in Plan.ZONES:
		_open[id] = id == Plan.START
	_build_nav()
	skyline(-1.0, 74.0)
	Lighting.install(self)

## The base class writes one mesh per call. One per zone keeps frustum culling useful.
func _flush_mesh() -> void:
	if _meshes.is_empty():
		return
	super._flush_mesh()
	var mesh := get_child(get_child_count() - 1)
	remove_child(mesh)
	mesh.name = "Shell_" + (String(_zone) if _zone else "shared")
	_parts.add_child(mesh)

func _ground() -> void:
	# One slab under all strips, open where the engine shed has its inspection pit.
	floor_hole(-EDGE - 0.5, EDGE + 0.5, -EDGE - 0.5, EDGE + 0.5, -0.03, North.PIT.position.x, North.PIT.end.x, North.PIT.position.y, North.PIT.end.y, &"concrete_dark", 1.2)
	for s: float in [-1.0, 1.0]:
		box(Vector3(0, 0, s * (EDGE + 0.25)), Vector3(EDGE * 2.0 + 1.0, 6.0, 0.5), &"brick_dark")
		box(Vector3(s * (EDGE + 0.25), 0, 0), Vector3(0.5, 6.0, EDGE * 2.0), &"brick_dark")

## Look of the four walls per zone: wall, plinth, dado, trim.
const LOOK := {
	&"court": [&"corrugated", &"concrete", &"brick_dark", &"trim"],
	&"canteen": [&"lab", &"trim", &"paint_green", &"trim_light"],
	&"street": [&"brick_dark", &"concrete", &"", &"concrete"],
	&"dock": [&"corrugated", &"concrete", &"hazard_line", &"trim"],
	&"hall": [&"corrugated", &"concrete", &"panel_blue", &"trim"],
	&"cold": [&"lab", &"trim_light", &"paint_blue", &"trim_light"],
	&"shed": [&"corrugated", &"concrete_dark", &"brick_dark", &"trim"],
	&"rail": [&"concrete", &"concrete_dark", &"", &"trim"],
	&"power": [&"corrugated", &"concrete", &"paint_green", &"trim"],
	&"boiler": [&"concrete", &"trim", &"brick_dark", &"trim"],
}
const FLOORS := {&"court": &"concrete_dark", &"canteen": &"lab", &"street": &"concrete_dark", &"dock": &"concrete", &"hall": &"concrete",
	&"cold": &"lab", &"shed": &"concrete", &"rail": &"concrete_dark", &"power": &"concrete", &"boiler": &"concrete"}

## The two rows of houses in the street differ, plaster on the east side and brick on the west side.
func _look(id: StringName, side: String) -> Array:
	return [&"concrete", &"concrete_dark", &"", &"trim_light"] if id == &"street" and side in ["E", "N"] else LOOK[id]

func _span(side: String, along: float, height: float, depth: float) -> Vector3:
	return Vector3(along, height, depth) if side in ["N", "S"] else Vector3(depth, height, along)

func openings(zone: StringName, side: String) -> Array:
	var out: Array = []
	for id: StringName in Plan.DOORS:
		var d: Array = Plan.DOORS[id]
		if (d[0] == zone and d[2] == side) or (d[1] == zone and Plan.opposite(d[2]) == side):
			out.append({"c": d[3], "w": Plan.DOOR_W, "low": 0.0, "top": Plan.DOOR_H, "door": id})
	for w: Array in Plan.WINDOWS:
		if w[0] == zone and w[1] == side:
			out.append({"c": w[2], "w": Plan.WINDOW_W, "low": w[3] + Plan.SILL, "top": w[3] + Plan.WINDOW_TOP, "y": w[3]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.c < b.c)
	return out

func _shell(id: StringName) -> void:
	var spec: Array = Plan.ZONES[id]
	var r: Rect2 = spec[1]
	var h: float = spec[2]
	var fl: StringName = FLOORS[id]
	if id == &"shed":
		floor_hole(r.position.x, r.end.x, r.position.y, r.end.y, 0.0, North.PIT.position.x, North.PIT.end.x, North.PIT.position.y, North.PIT.end.y, fl, 0.6)
	else:
		floor_(r.position.x, r.end.x, r.position.y, r.end.y, 0.0, fl, 0.6)
	if spec[3]:
		box(Vector3(r.get_center().x, h, r.get_center().y), Vector3(r.size.x + 1.0, 0.4, r.size.y + 1.0), &"concrete" if h < 7.0 else &"corrugated")
	for side: String in ["N", "S", "W", "E"]:
		var mats := _look(id, side)
		var lo := (r.position.x - 0.5) if side in ["N", "S"] else r.position.y
		var hi := (r.end.x + 0.5) if side in ["N", "S"] else r.end.y
		var cur := lo
		for o: Dictionary in openings(id, side):
			var left: float = o.c - o.w * 0.5
			_wall_part(id, side, cur, left, h, mats)
			_opening(id, side, o, h, mats)
			cur = o.c + o.w * 0.5
		_wall_part(id, side, cur, hi, h, mats)
		if not spec[3]:
			# Nobody stands on a wall or leaves over it. Bullets and the hook still pass.
			_clip_box(Plan.on_wall(id, side, (lo + hi) * 0.5, (h + Plan.LID) * 0.5, -0.22), _span(side, hi - lo, Plan.LID - h, 0.5))
	if not spec[3]:
		_clip_box(Vector3(r.get_center().x, Plan.LID + 0.25, r.get_center().y), Vector3(r.size.x + 1.0, 0.5, r.size.y + 1.0))

func _wall_part(id: StringName, side: String, a: float, b: float, h: float, mats: Array) -> void:
	var w := b - a
	if w < 0.01:
		return
	var mid := (a + b) * 0.5
	box(Plan.on_wall(id, side, mid, 0, -0.25), _span(side, w, h, 0.5), mats[0], w > 3.0)
	# Trim stays 12 cm clear of the frames around the openings.
	var r := Plan.rect(id)
	var x0 := maxf(a + 0.12, (r.position.x if side in ["N", "S"] else r.position.y))
	var x1 := minf(b - 0.12, (r.end.x if side in ["N", "S"] else r.end.y))
	if x1 - x0 < 0.2:
		return
	var c := (x0 + x1) * 0.5
	vbox(Plan.on_wall(id, side, c, 0, 0.035), _span(side, x1 - x0, 0.34, 0.07), mats[1])
	if mats[2] == &"hazard_line":
		vbox(Plan.on_wall(id, side, c, 1.15, 0.015), _span(side, x1 - x0, 0.2, 0.03), &"trim_light")
	elif mats[2] != &"":
		vbox(Plan.on_wall(id, side, c, 0.34, 0.015), _span(side, x1 - x0, 1.0, 0.03), mats[2])
		vbox(Plan.on_wall(id, side, c, 1.34, 0.03), _span(side, x1 - x0, 0.09, 0.06), mats[3])
	vbox(Plan.on_wall(id, side, c, h - 0.32, 0.05), _span(side, x1 - x0, 0.32, 0.1), mats[3])
	var n := int(w / 5.5)
	for i in n:
		_pilasters.append([side, a + w * (i + 0.5) / n, x0 + 0.3, x1 - 0.3])

## Placed after the room, so they can step aside for lettering, windows and stations.
func _place_pilasters(id: StringName) -> void:
	var h: float = Plan.ZONES[id][2]
	for p: Array in _pilasters:
		var mats := _look(id, p[0])
		for shift: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.0, -2.0]:
			var s: float = p[1] + shift
			if s < p[2] or s > p[3] or _near_station(id, p[0], s) or _marks.any(func(m: Array) -> bool: return m[0] == p[0] and absf(m[1] - s) < m[2] + 0.3):
				continue
			vbox(Plan.on_wall(id, p[0], s, 0, 0.08), _span(p[0], 0.36, h - 0.32, 0.16), mats[3])
			vbox(Plan.on_wall(id, p[0], s, 0, 0.11), _span(p[0], 0.48, 0.42, 0.22), mats[1])
			break
	_pilasters.clear()
	_marks.clear()

## Keeps a stretch of wall free of pilasters.
func mark(side: String, s: float, half: float) -> void:
	_marks.append([side, s, half])

func _near_station(id: StringName, side: String, s: float) -> bool:
	for list: Array in [Plan.WALLBUYS, Plan.PERKS, Plan.BOXES, [Plan.POWER, Plan.UPGRADE]]:
		for e: Array in list:
			if e[0] == id and e[1] == side and absf(float(e[2]) - s) < 1.6:
				return true
	for t: Array in Plan.TRAPS.values():
		if t[0] == id and t[4] == side and absf(float(t[5]) - s) < 0.9:
			return true
	return false

func _opening(id: StringName, side: String, o: Dictionary, h: float, mats: Array) -> void:
	var w: float = o.w
	box(Plan.on_wall(id, side, o.c, o.top, -0.25), _span(side, w, h - o.top, 0.5), mats[0])
	vbox(Plan.on_wall(id, side, o.c, h - 0.32, 0.05), _span(side, w + 0.3, 0.32, 0.1), mats[3])
	var is_door: bool = o.has("door")
	var frame: StringName = &"trim" if is_door else &"steel_light"
	for e: float in [-1.0, 1.0]:
		vbox(Plan.on_wall(id, side, o.c + e * (w * 0.5 + 0.02), o.low, -0.2), _span(side, 0.16, o.top - o.low, 0.62), frame)
	vbox(Plan.on_wall(id, side, o.c, o.top - 0.04, -0.2), _span(side, w + 0.36, 0.2, 0.64), frame)
	if is_door:
		_door_sign(id, side, o)
		return
	box(Plan.on_wall(id, side, o.c, 0, -0.25), _span(side, w, o.low, 0.5), mats[0])
	vbox(Plan.on_wall(id, side, o.c, o.low - 0.05, -0.2), _span(side, w + 0.3, 0.09, 0.66), &"concrete")
	_clip_box(Plan.on_wall(id, side, o.c, (o.low + o.top) * 0.5, -0.25), _span(side, w, o.top - o.low, 0.4))
	# The pocket behind it: fenced, roofed and backlit, so silhouettes read against it.
	var y: float = o.y
	if y > 0.01:
		box(Plan.on_wall(id, side, o.c, 0, -2.0), _span(side, 4.0, y, 3.0), &"concrete_dark")
	for e: float in [-1.0, 1.0]:
		box(Plan.on_wall(id, side, o.c + e * 1.9, y, -2.0), _span(side, 0.14, 3.7, 2.98), &"corrugated")
	box(Plan.on_wall(id, side, o.c, y + 3.7, -2.0), _span(side, 4.1, 0.14, 2.98), &"trim")
	vbox(Plan.on_wall(id, side, o.c, y + 2.4, -3.44), _span(side, 1.5, 0.12, 0.08), &"lamp_cool_dim")
	lamp(Plan.on_wall(id, side, o.c, y + 2.5, -2.5), 3.4, 1.2, Color("c9ddf9"))

func _door_sign(id: StringName, side: String, o: Dictionary) -> void:
	var d: Array = Plan.DOORS[o.door]
	var target: StringName = d[1] if d[0] == id else d[0]
	var at := Plan.on_wall(id, side, o.c, Plan.DOOR_H + 0.42, 0.07)
	vboxc(at, _span(side, 3.3, 0.46, 0.14), &"cable")
	vboxc(at + Vector3.UP * 0.255, _span(side, 3.36, 0.05, 0.2), &"lamp_dim")
	sign_text(String(Plan.ZONES[target][0]).to_upper(), at + Plan.inward(side) * 0.08, Plan.wall_yaw(side), 0.34)

## Painted or printed lettering, height in metres.
func sign_text(text: String, at: Vector3, yaw: float, height: float, tint := Color("dfe5df")) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = UiStyle.head_font()
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = height / 96.0
	label.modulate = tint
	label.double_sided = false
	label.position = at
	label.rotation.y = yaw
	label.visibility_range_end = 70.0
	_parts.add_child(label)

func _passage(id: StringName) -> void:
	var d: Array = Plan.DOORS[id]
	var side: String = d[2]
	var c: float = d[3]
	_zone = d[0]
	var mid := Plan.on_wall(d[0], side, c, 0, -2.0)
	boxc(mid + Vector3.DOWN * 0.3, _span(side, Plan.DOOR_W + 0.02, 0.6, Plan.GAP), &"concrete_dark")
	for e: float in [-1.0, 1.0]:
		box(Plan.on_wall(d[0], side, c + e * (Plan.DOOR_W * 0.5 + 0.2), 0, -2.0), _span(side, 0.4, 3.7, 3.0), &"concrete")
		vbox(Plan.on_wall(d[0], side, c + e * (Plan.DOOR_W * 0.5 - 0.02), 0.95, -2.0), _span(side, 0.05, 0.16, 2.9), &"trim_light")
	box(mid + Vector3.UP * Plan.DOOR_H, _span(side, Plan.DOOR_W + 0.8, 0.45, 3.0), &"concrete")
	# A lamp on both sides of the blocker. The passage light only burns while the nearer zone is live.
	for e: float in [-1.0, 1.0]:
		var at := mid + Plan.inward(side) * e * 1.2 + Vector3.UP * (Plan.DOOR_H - 0.05)
		vboxc(at, _span(side, 1.3, 0.07, 0.14), &"lamp_white")
		_zone = d[0] if e > 0 else d[1]
		lamp(at + Vector3.DOWN * 0.45, 4.6, 1.2, WARM)
	_zone = &""

# ---- helpers for the room files -------------------------------------------------------------------------------------
## Light owned by the current zone. The range ends inside the strip behind the walls, so no lamp shines into the next zone.
func lamp(pos: Vector3, reach: float, energy: float, tint: Color) -> void:
	var r := Plan.rect(_zone)
	var margin := minf(minf(pos.x - r.position.x, r.end.x - pos.x), minf(pos.z - r.position.y, r.end.y - pos.z))
	_lamps.append({"zone": _zone, "pos": pos, "range": clampf(reach, 2.0, maxf(2.6, margin + Plan.GAP - 0.1)), "energy": energy, "color": tint})

## Floodlight with shadows on High and Ultra.
func flood(pos: Vector3, target: Vector3, reach: float, energy: float, tint: Color, angle := 48.0) -> void:
	_lamps.append({"zone": _zone, "pos": pos, "target": target, "range": reach, "energy": energy, "color": tint, "angle": angle})

## House style: warm and cool fittings take turns, no room sits in one hue.
func _next_warm() -> bool:
	_fittings += 1
	return _fittings % 2 == 1

## Bulkhead lamps along a wall. They fill the shade the walls cast on the yards.
func wall_lamps(side: String, spots: Array, y := 4.5, reach := 8.0, energy := 1.3) -> void:
	for s: float in spots:
		var warm := _next_warm()
		mark(side, s, 0.4)
		vboxc(Plan.on_wall(_zone, side, s, y + 0.1, 0.12), _span(side, 0.3, 0.34, 0.24), &"trim")
		vboxc(Plan.on_wall(_zone, side, s, y + 0.2, 0.42), _span(side, 0.62, 0.1, 0.5), &"trim")
		vboxc(Plan.on_wall(_zone, side, s, y + 0.12, 0.44), _span(side, 0.5, 0.07, 0.36), &"lamp_warm" if warm else &"lamp_cool")
		no_ledge(_zone, side, s, y + 0.25, 0.7, 0.72)
		lamp(Plan.on_wall(_zone, side, s, y - 0.3, 1.6), reach, energy, WARM if warm else COOL)

## Hanging pendant with its light below.
func pendant(p: Vector3, ceiling: float, reach: float, energy: float) -> void:
	var warm := _next_warm()
	vbar(Vector3(p.x, ceiling, p.z), p + Vector3.UP * 0.3, 0.03, &"cable")
	vcyl(p, 0.42, 0.3, &"trim", 14, Basis.IDENTITY, 0.12)
	vcyl(p + Vector3.DOWN * 0.03, 0.33, 0.05, &"lamp_warm" if warm else &"lamp_cool", 14)
	lamp(p + Vector3.DOWN * 0.35, reach, energy, WARM if warm else COOL)

## Ceiling tube fitting along x or z.
func tube(p: Vector3, length: float, along_x: bool, reach: float, energy: float) -> void:
	var warm := _next_warm()
	var s := Vector3(length, 0.09, 0.3) if along_x else Vector3(0.3, 0.09, length)
	vboxc(p + Vector3.UP * 0.06, s, &"trim_light")
	vboxc(p - Vector3.UP * 0.02, s * Vector3(0.94, 0.8, 0.94) - (Vector3(0, 0, 0.1) if along_x else Vector3(0.1, 0, 0)), &"lamp_warm" if warm else &"lamp_white")
	lamp(p + Vector3.DOWN * 0.4, reach, energy, WARM if warm else COOL)

## Yard mast with two heads. One shadowed flood plus a soft fill.
func mast(p: Vector3, h: float, target: Vector3, reach: float, energy: float, tint: Color) -> void:
	box(p, Vector3(0.7, 0.9, 0.7), &"concrete")
	colbox(p + Vector3.UP * 0.9, Vector3(0.24, h - 0.9, 0.24))
	vcyl(p + Vector3.UP * 0.9, 0.12, h - 0.9, &"steel", 10, Basis.IDENTITY, 0.08)
	no_perch(p + Vector3.UP * 0.9, 0.7, 0.7)
	var dir := (target - p).slide(Vector3.UP).normalized()
	var side := dir.cross(Vector3.UP)
	vbar(p + Vector3.UP * h - side * 0.8, p + Vector3.UP * h + side * 0.8, 0.1, &"steel")
	var basis := Basis.looking_at(dir + Vector3.DOWN * 0.7, Vector3.UP)
	for e: float in [-0.5, 0.5]:
		var head := p + Vector3.UP * h + side * e + dir * 0.18
		vboxc(head, Vector3(0.5, 0.38, 0.22), &"trim", basis)
		vboxc(head - basis.z * 0.115, Vector3(0.42, 0.3, 0.03), &"lamp_white", basis)
	flood(p + Vector3.UP * (h - 0.1) + dir * 0.5, target, reach, energy, tint, 58.0)
	lamp(p + Vector3.UP * (h - 1.2) + dir, reach * 0.62, energy * 0.22, tint)

func _clip_box(c: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = c
	_clip.add_child(cs)

## Closes a nook only the player would fit into.
func fill(base: Vector3, size: Vector3) -> void:
	_clip_box(base + Vector3.UP * size.y * 0.5, size)
	_perch.append(AABB(base - Vector3(size.x * 0.5, 0.1, size.z * 0.5), size))

## Steep invisible roof on tall props: the player slides off instead of camping where nothing can reach.
func no_perch(top: Vector3, sx: float, sz: float) -> void:
	_perch.append(AABB(top - Vector3(sx * 0.5 + 0.02, 0.1, sz * 0.5 + 0.02), Vector3(sx + 0.04, 0.6, sz + 0.04)))
	var ridge := minf(sx, sz) * 0.5 * tan(deg_to_rad(57.0))
	var h := Vector2(sx, sz) * 0.5
	var points := PackedVector3Array()
	for x: float in [-h.x, h.x]:
		for z: float in [-h.y, h.y]:
			points.append(Vector3(x, 0, z))
	for e: float in [-1.0, 1.0]:
		# Hipped ends, otherwise the gables would leave a ledge.
		points.append(Vector3(e * maxf(0.0, h.x - h.y), ridge, 0) if sx > sz else Vector3(0, ridge, e * maxf(0.0, h.y - h.x)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = top
	_clip.add_child(cs)

## Same for awnings and other ledges on a wall: a wedge that is highest at the wall.
func no_ledge(zone: StringName, side: String, s: float, y: float, w: float, depth: float) -> void:
	var points := PackedVector3Array()
	for e: float in [-0.5, 0.5]:
		points.append(Plan.on_wall(zone, side, s + e * w, y, 0.0))
		points.append(Plan.on_wall(zone, side, s + e * w, y, depth))
		points.append(Plan.on_wall(zone, side, s + e * w, y + depth * 1.6, 0.0))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_clip.add_child(cs)
	var a := AABB(points[0], Vector3.ZERO)
	for p in points:
		a = a.expand(p)
	_perch.append(AABB(a.position - Vector3(0.02, 0.1, 0.02), Vector3(a.size.x + 0.04, 0.6, a.size.z + 0.04)))

## Collision block for a prop taller than a zombie can strike.
func tall(base: Vector3, size: Vector3) -> void:
	_prop_cols[_cols.size()] = true
	colbox(base, size)
	no_perch(base + Vector3.UP * size.y, size.x, size.z)

## Kit prop with matching collision. Long side along z when size.z is the larger one.
func freight(id: StringName, base: Vector3, size: Vector3) -> void:
	prop_cover(base, id, size, 0.0, size.z > size.x)
	if size.y > 1.45:
		no_perch(base + Vector3.UP * size.y, size.x, size.z)

## Registered model as cover, collision from its measured size.
func model(path: String, base: Vector3, yaw: float, size: Vector3) -> void:
	cover_col(base, size)
	prop(path, base, yaw)
	if size.y > 1.45:
		no_perch(base + Vector3.UP * size.y, size.x, size.z)

## Walkers route around it, nothing else changes.
func nav_block(base: Vector3, size: Vector3) -> void:
	_nav_box(Transform3D(Basis.IDENTITY, base + Vector3.UP * size.y * 0.5), size)

func _carve_stations(id: StringName) -> void:
	for t: Array in Plan.TRAPS.values():
		if t[0] == id and t[1] == &"press":
			# Posts of the two crusher frames that survival_site.gd puts here.
			for post: Vector2 in [Vector2(-2.855, 0.4), Vector2(0, 0.7), Vector2(2.855, 0.4)]:
				nav_block(t[2] + Vector3(post.x, 0.02, 0), Vector3(post.y, 1.9, 0.7))
	for entry: Array in [[Plan.PERKS, 1.1, 0.9], [Plan.BOXES, 2.1, 1.0], [[Plan.POWER], 1.6, 0.8], [[Plan.UPGRADE], 2.4, 1.6]]:
		for s: Array in entry[0]:
			if s[0] == id:
				nav_block(Plan.on_wall(id, s[1], s[2], s[3] + 0.02, entry[2] * 0.5), _span(s[1], entry[1], 1.9, entry[2]))

## Runs draw calls into a separate mesh, used for blockers that leave the map later.
func detached_mesh(draw: Callable) -> MeshInstance3D:
	var kept := [_meshes, _layers, _vis_tops.size(), _zone]
	_meshes = {}
	_layers = {}
	draw.call()
	super._flush_mesh()
	var mesh := get_child(get_child_count() - 1) as MeshInstance3D
	remove_child(mesh)
	_meshes = kept[0]
	_layers = kept[1]
	_vis_tops.resize(kept[2])
	return mesh

# ---- collision lookup -----------------------------------------------------------------------------------------------
# The base class scans every box for each probe. The map has too many for that.
var _grid := {}
var _indexed := 0

func _index() -> void:
	while _indexed < _cols.size():
		var a := _col_aabb(_indexed)
		for x in range(floori(a.position.x / CELL), floori(a.end.x / CELL) + 1):
			for z in range(floori(a.position.z / CELL), floori(a.end.z / CELL) + 1):
				var key := Vector2i(x, z)
				if not _grid.has(key):
					_grid[key] = PackedInt32Array()
				_grid[key].append(_indexed)
		_indexed += 1

func _solid_at(p: Vector3) -> bool:
	if _indexed < _cols.size():
		_index()
	for i: int in _grid.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), PackedInt32Array()):
		var l: Vector3 = (_cols[i][0] as Transform3D) * p
		var h: Vector3 = _cols[i][1]
		if absf(l.x) <= h.x and absf(l.y) <= h.y and absf(l.z) <= h.z:
			return true
	return false

func _near(a: AABB) -> Array:
	_index()
	var found := {}
	for x in range(floori((a.position.x - 0.6) / CELL), floori((a.end.x + 0.6) / CELL) + 1):
		for z in range(floori((a.position.z - 0.6) / CELL), floori((a.end.z + 0.6) / CELL) + 1):
			for i: int in _grid.get(Vector2i(x, z), PackedInt32Array()):
				found[i] = true
	return found.keys()

func _blockers(a: AABB, ignore: Array, tol := 0.1) -> Array:
	var out: Array = []
	for i: int in _near(a):
		if not _prop_cols.has(i) and not ignore.has(i) and _pen(a, i) > tol:
			out.append(i)
	return out

# ---- navigation -----------------------------------------------------------------------------------------------------
func nav_region(id: StringName) -> NavigationRegion3D:
	return _zone_nav.get(id, _door_nav.get(id))

func _build_nav() -> void:
	for id: StringName in Plan.ZONES:
		var r := Plan.rect(id)
		var seeds: Array[Vector3] = []
		for side: String in ["N", "S", "W", "E"]:
			for o: Dictionary in openings(id, side):
				if o.has("door"):
					seeds.append(Plan.on_wall(id, side, o.c, 0, 0.6))
		_zone_nav[id] = _region(id, AABB(Vector3(r.position.x, -2.5, r.position.y), Vector3(r.size.x, 8.0, r.size.y)), seeds)
		_zone_nav[id].enabled = _open[id]
	for id: StringName in Plan.DOORS:
		var side: String = Plan.DOORS[id][2]
		var size := _span(side, Plan.DOOR_W, 2.9, Plan.GAP)
		var mid := Plan.door_pos(id)
		_door_nav[id] = _region(id, AABB(mid - Vector3(size.x * 0.5, 0.5, size.z * 0.5), size), [mid])
		_door_nav[id].enabled = false

## Tiles share their border edges exactly, so the server joins neighbouring regions without links.
func _region(key: StringName, tile: AABB, seeds: Array[Vector3]) -> NavigationRegion3D:
	if not _baked.has(key):
		var nm := NavigationMesh.new()
		nm.cell_size = 0.25
		nm.cell_height = 0.25
		nm.agent_radius = 0.5
		nm.agent_height = 1.75
		nm.agent_max_climb = 0.25
		nm.agent_max_slope = 40.0
		nm.border_size = 1.0
		var area := tile.grow(1.0)
		nm.filter_baking_aabb = area
		var faces := PackedVector3Array()
		for i in range(0, _nav_v.size(), 36):
			var b := AABB(_nav_v[i], Vector3.ZERO)
			for k in range(1, 36):
				b = b.expand(_nav_v[i + k])
			if b.intersects(area):
				faces.append_array(_nav_v.slice(i, i + 36))
		var data := NavigationMeshSourceGeometryData3D.new()
		data.add_faces(faces, Transform3D.IDENTITY)
		for s: Dictionary in _dyn_specs:
			if s.kind == &"barrel" and area.has_point(s.pos):   # solid until it is kicked away or blows up
				data.add_faces(_drum_faces(), Transform3D(Basis.IDENTITY, s.pos + Vector3.UP * 0.5))
		NavigationServer3D.bake_from_source_geometry_data(nm, data)
		_drop_islands(nm, seeds)
		_baked[key] = nm
	var region := NavigationRegion3D.new()
	region.name = "Nav_" + key
	region.navigation_mesh = _baked[key]
	_parts.add_child(region)
	return region

static func _drum_faces() -> PackedVector3Array:
	var box := BoxMesh.new()
	box.size = Vector3(0.62, 1.0, 0.62)
	return box.get_faces()

## Crate tops and roofs bake as separate islands. Only the parts that touch a door stay.
static func _drop_islands(nm: NavigationMesh, seeds: Array[Vector3]) -> void:
	var verts := nm.vertices
	var polys: Array[PackedInt32Array] = []
	var by_vertex := {}
	for i in nm.get_polygon_count():
		var poly := nm.get_polygon(i)
		polys.append(poly)
		for v in poly:
			if not by_vertex.has(v):
				by_vertex[v] = []
			by_vertex[v].append(i)
	var keep := {}
	var todo: Array[int] = []
	for s in seeds:
		var best := -1
		var best_d := 2.0
		for i in polys.size():
			for v in polys[i]:
				# Any polygon at the doorstep will do, height decides between floor and lintel.
				var delta := verts[v] - s
				var d := Vector2(delta.x, delta.z).length() * 0.2 + absf(delta.y) * 3.0
				if d < best_d:
					best_d = d
					best = i
		if best >= 0 and not keep.has(best):
			keep[best] = true
			todo.append(best)
	while not todo.is_empty():
		for v in polys[todo.pop_back()]:
			for n: int in by_vertex[v]:
				if not keep.has(n):
					keep[n] = true
					todo.append(n)
	nm.clear_polygons()
	for i in polys.size():
		if keep.has(i):
			nm.add_polygon(polys[i])

# ---- lights and distance --------------------------------------------------------------------------------------------
func _build_extra_dynamic() -> void:
	_zone_lights.clear()
	for id: StringName in Plan.ZONES:
		var holder := Node3D.new()
		holder.name = "Lights_" + id
		holder.visible = zone_open(id)
		_dyn.add_child(holder)
		_zone_lights[id] = holder
	for s in _lamps:
		var l: Light3D
		if s.has("target"):
			var spot := SpotLight3D.new()
			spot.spot_range = s.range
			spot.spot_angle = s.angle
			spot.spot_attenuation = 0.8
			spot.spot_angle_attenuation = 0.9
			spot.basis = Basis.looking_at(s.target - s.pos, Vector3.UP if absf((s.target - s.pos).normalized().y) < 0.98 else Vector3.BACK)
			spot.add_to_group(&"zmap_flood")
			l = spot
		else:
			var omni := OmniLight3D.new()
			omni.omni_range = s.range
			l = omni
		l.position = s.pos
		l.light_energy = s.energy
		l.light_color = s.color
		l.light_specular = 0.35
		l.shadow_enabled = s.has("target")      # PostFx turns it off again on Low
		l.distance_fade_enabled = true
		l.distance_fade_begin = 48.0
		l.distance_fade_length = 14.0
		l.distance_fade_shadow = 34.0
		_zone_lights[s.zone].add_child(l)

## The library helper only fills the two x sides. A depot in the middle of a town needs all four.
func _build_skyline() -> void:
	super._build_skyline()
	var rng := RandomNumberGenerator.new()
	rng.seed = 40411
	for side: float in [-1.0, 1.0]:
		for row in 2:
			var x := -72.0
			while x < 72.0:
				var w := rng.randf_range(12.0, 26.0)
				var top := rng.randf_range(20.0, 38.0) + row * 14.0
				_sky_groups.append([[Vector3(x + w * 0.5, top * 0.5 - 1.0, side * (82.0 + row * 34.0)), Vector3(w, top, 20.0)]])
				x += w + rng.randf_range(4.0, 11.0)
	_emit_skyline()
