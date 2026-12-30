extends RefCounted
## Fills a finished layout: work places and goods along the walls, a few islands of cover in open floor, detail on walls and
## ground. Call it as the last line of _layout(). Everything is placed on a 0.25 m plan of the room's own collision boxes, so
## ways, doors, stairs, posts and traps stay free. Finding the places takes 50 to 200 ms, so the finished plans are stored in
## hall_plans.gd. After changing a room, this file or the sizes in hall_kit.gd: gd.ps1 res://tests/qa_hall_all.tscn
##   opts: levels [floor heights], tags "works water", islands 5, gap Vector2(0.4, 2.4), walls true, floor 1.0, keep [Rect2 x/z], shut [Rect2 x/z] (nothing on the wall either),
##   only [ids], skip [ids], island_ids [ids], slots 10 (spawn posts are added up to this number, first behind the new cover)
const Kit := preload("res://game/world/chunks/hall_kit.gd")
const Baked := preload("res://game/world/chunks/hall_plans.gd")
const G := 0.25
const FREE := 0
const SOLID := 1
const KEEP := 2
const SHUT := 3          ## a trap hangs here: no detail on the wall either
static var fresh := false           ## bake script and test: ignore the stored plans
static var _plans := {}             ## plans worked out in this process, for rooms that are not baked yet
static var _lock := Mutex.new()

static func key_of(c: ChunkBase) -> String:
	return String(c.chunk_id) + c.variant

var room: ChunkBase
var o: Vector3
var nx := 0
var nz := 0
var state := PackedByteArray()      ## FREE / SOLID / KEEP
var tall := PackedByteArray()       ## a wall stands here
var ground := PackedByteArray()     ## floor at this level
var boxes: Array[AABB] = []
var walls: Array[bool] = []         ## parallel to boxes: upright, square to the room and not a prop
var rng := RandomNumberGenerator.new()
var skins: Array[AABB] = []         ## long thin faces on the walls (dado, rails): things hang in front of them, not in them
var seen := {}                      ## 1 m cell -> boxes of drawn parts: signs, lamps, windows, pipes without collision
var plan: Array = []                ## [kind, id, position, yaw]

static func run(c: ChunkBase, opts := {}) -> void:
	if preload("res://game/world/chunks/kit_fit.gd").furnish(c):
		opts = opts.merged({"islands": 0, "floor": 0.0}, true)               # the plan of the room brings its own cover
	var key := key_of(c)
	_lock.lock()
	var ready: Variant = _plans.get(key)
	_lock.unlock()
	if ready == null and not fresh:
		ready = Baked.PLANS.get(key)
	if ready == null:
		var maker := new()
		ready = maker._make(c, opts)
		_lock.lock()
		_plans[key] = ready
		_lock.unlock()
	var kit := Kit.new(c)
	for item: Array in ready:
		if item[0] == 0:
			kit.put(item[1], item[2], item[3], false)
		elif item[0] == 1:
			kit.put(item[1], item[2], item[3], true)
		elif item[0] == 2:
			kit.at(item[2], item[3])
			if Kit.MOUNT.has(item[1]):
				kit.mount(item[1])
			kit.draw(item[1])
		else:
			c.slot(item[2], item[1])

func _make(c: ChunkBase, opts: Dictionary) -> Array:
	room = c
	rng.seed = hash(String(c.chunk_id)) + 91
	o = c.bounds.position
	nx = int(c.bounds.size.x / G)
	nz = int(c.bounds.size.z / G)
	for i in c._cols.size():
		boxes.append(c._col_aabb(i))
		var b := (c._cols[i][0] as Transform3D).basis
		walls.append(not c._prop_cols.has(i) and absf(b.x.x * b.x.z) < 0.001 and absf(b.y.y) > 0.999)
	_look()
	for y: float in opts.get("levels", [0.0]):
		_survey(y, opts)
		if opts.get("pieces", true):
			_along_walls(y, opts)
		if y == opts.get("levels", [0.0])[0]:
			_islands(y, opts)
		if opts.get("walls", true):
			_on_walls(y, opts)
			if y == opts.get("levels", [0.0])[0]:
				_on_high_walls(y)
		_posts(y, opts)
		_on_floor(y, opts)
	return plan

## Every drawn triangle and model of the finished room, small parts only: big planes are floors and walls.
func _look() -> void:
	for key: StringName in room._meshes:
		if key in ChunkBase.NO_LIFT and not key in [&"pane_warm", &"pane_cool"]:
			continue
		var v: PackedVector3Array = room._meshes[key]["v"]
		var ix: PackedInt32Array = room._meshes[key]["i"]
		for k in range(0, ix.size() - 2, 3):
			var b := AABB(v[ix[k]], Vector3.ZERO).expand(v[ix[k + 1]]).expand(v[ix[k + 2]])
			_see(b)
	for item: Dictionary in room._kits:
		_see(ChunkBase.model_aabb(item.model, (item.model as Node3D).transform))

func _see(b: AABB) -> void:
	if minf(b.size.x, b.size.z) < 0.02 and b.size.y > 0.04:
		skins.append(b)
	if b.size.x * b.size.z > 30.0 or b.size.x + b.size.z > 14.0:
		return
	for x in range(floori(b.position.x), floori(b.end.x) + 1):
		for z in range(floori(b.position.z), floori(b.end.z) + 1):
			seen.get_or_add(Vector2i(x, z), []).append(b)

## How far the dressing of the wall (dado, cap rail) stands out in front of `face`, 0.2 m at most.
func _proud(dir: Vector3, face: float, lo: float, hi: float, y0: float, y1: float) -> float:
	var axis := 0 if dir.x != 0.0 else 2
	var sgn := dir.x + dir.z
	var out := 0.0
	for b in skins:
		if b.size[axis] > 0.02 or b.end.y < y0 or b.position.y > y1 or b.end[2 - axis] < lo or b.position[2 - axis] > hi:
			continue
		var d := (b.position[axis] - face) * sgn
		if d > out and d < 0.2:
			out = d
	return out

## Nothing drawn stands out of the wall by more than a skirting between knee and head height.
func _clear(b: AABB) -> bool:
	for x in range(floori(b.position.x), floori(b.end.x) + 1):
		for z in range(floori(b.position.z), floori(b.end.z) + 1):
			for other: AABB in seen.get(Vector2i(x, z), []):
				if other.intersects(b):
					return false
	return true

## Spawn posts up to the wanted number: 16 m behind the entry, 4 m apart, first in the lee of the new islands.
func _posts(y: float, opts: Dictionary) -> void:
	var want: int = opts.get("slots", 10)
	var have: Array[Vector3] = []
	for s: Dictionary in room._slots:
		have.append(s.pos)
	for item: Array in plan:
		if item[0] == 3:
			have.append(item[2])
	var tries: Array[Vector3] = []
	for item: Array in plan:
		if item[0] == 1 and absf(item[2].y - y) < 0.1:
			tries.append(item[2] + Vector3(0, 0, -1.7))
	for i in 160:
		tries.append(Vector3(rng.randf_range(o.x + 1.5, o.x + nx * G - 1.5), y, rng.randf_range(o.z + 4.0, o.z + nz * G - 17.0)))
	var walk := _walkable(y)
	for p in tries:
		if have.size() >= want:
			return
		if p.z > -16.0 or _open(p.x - 0.7, p.x + 0.7, p.z - 0.7, p.z + 0.7, true) < 0.999:
			continue
		var cell := _cell(p.x, p.z)
		if not walk.is_empty() and walk[cell.y * nx + cell.x] == 0:
			continue
		var near := false
		for q in have:
			if q.distance_to(p) < 4.0:
				near = true
				break
		if near:
			continue
		have.append(p)
		var role := &"elevated" if y > 1.9 else (&"flank" if absf(p.x) > nx * G * 0.27 else &"ground")
		plan.append([3, role, p, 0.0])
		_ring(p, 0.8, y)

## Cells a body of 0.45 m radius reaches from the entry without leaving this level. Empty when no entry lies on it.
func _walkable(y: float) -> PackedByteArray:
	var open: Array[Vector2i] = []
	for port: ConnectorDef in room._ent:
		if absf(port.pos.y - y) < 0.3:
			open.append(_cell(port.pos.x - port.facing.x * 1.2, port.pos.z - port.facing.z * 1.2))
	if open.is_empty():
		return PackedByteArray()
	var wide := PackedByteArray()          # 1 = too close to something
	wide.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			if state[iz * nx + ix] == SOLID or ground[iz * nx + ix] == 0:
				for dz in range(maxi(0, iz - 1), mini(nz - 1, iz + 1) + 1):
					for dx in range(maxi(0, ix - 1), mini(nx - 1, ix + 1) + 1):
						wide[dz * nx + dx] = 1
	var walk := PackedByteArray()
	walk.resize(nx * nz)
	while not open.is_empty():
		var c: Vector2i = open.pop_back()
		if c.x < 0 or c.y < 0 or c.x >= nx or c.y >= nz or walk[c.y * nx + c.x] == 1 or wide[c.y * nx + c.x] == 1:
			continue
		walk[c.y * nx + c.x] = 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			open.append(c + d)
	return walk

func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori((x - o.x) / G), floori((z - o.z) / G))

func _paint(grid: PackedByteArray, x0: float, x1: float, z0: float, z1: float, value: int, over := true) -> void:
	var a := _cell(x0 + 0.02, z0 + 0.02)
	var e := _cell(x1 - 0.02, z1 - 0.02)
	for iz in range(maxi(0, a.y), mini(nz - 1, e.y) + 1):
		for ix in range(maxi(0, a.x), mini(nx - 1, e.x) + 1):
			if over or grid[iz * nx + ix] == FREE:
				grid[iz * nx + ix] = value

func _survey(y: float, opts: Dictionary) -> void:
	state = PackedByteArray()
	state.resize(nx * nz)
	tall = state.duplicate()
	ground = state.duplicate()
	for i in boxes.size():
		var b := boxes[i]
		if i < room._cols.size() and absf((room._cols[i][0] as Transform3D).basis.y.y) < 0.999:
			continue                       # the top edge of a ramp or a stair is no floor
		if absf(b.end.y - y) < 0.07:
			_paint(ground, b.position.x, b.end.x, b.position.z, b.end.z, 1)
	for i in boxes.size():
		var b := boxes[i]
		if b.end.y > y + 0.15 and b.position.y < y + 1.9:
			_paint(state, b.position.x, b.end.x, b.position.z, b.end.z, SOLID)
			if walls[i] and b.end.y > y + 2.6 and b.position.y < y + 0.3:
				_paint(tall, b.position.x, b.end.x, b.position.z, b.end.z, 1)
	for port: ConnectorDef in room._ent + room._ext:
		if absf(port.pos.y - y) > 2.0:
			continue
		var into := -port.facing
		var reach := 5.0 if port.is_entry else 11.5
		var side := Vector3(into.z, 0, into.x).abs()
		var a := port.pos - side * 1.5
		var e := port.pos + into * reach + side * 1.5
		_keep(a, e)
		_keep(port.pos - side * 3.0, port.pos + into * 3.2 + side * 3.0)
	# Doors inside the room: nothing in the opening and 1.6 m deep on both sides. The outer ones are ports, see above.
	for d: Array in room.door_marks:
		var at: Vector3 = d[0]
		if absf(at.y - y) > 1.0 or (room._ent + room._ext).any(func(port: ConnectorDef) -> bool: return Vector2(port.pos.x - at.x, port.pos.z - at.z).length() < 1.2):
			continue
		var half: float = d[2] * 0.5
		var deep := Vector3(half, 0, 1.85) if d[1] else Vector3(1.85, 0, half)
		_paint(state, at.x - deep.x, at.x + deep.x, at.z - deep.z, at.z + deep.z, SHUT, false)
	for s: Dictionary in room._slots:
		_ring(s.pos, 0.8, y)
	for h: Dictionary in room._hazards:
		if h.kind == &"barrel":
			_ring(h.pos, 0.9, y)
		else:
			_ring(h.pos, 1.3, y, 1.6, SHUT)
			_ring(h.pos, 2.3, y)
	for d: Dictionary in room._dyn_specs:
		if d.kind in [&"glass", &"shutter"]:
			_ring(d.pos, maxf(d.size.x, d.size.z) * 0.5 + 0.9, y, 4.0)
		elif d.kind not in [&"light", &"fixture", &"reverb", &"hazard_scene", &"barrel"]:
			_ring(d.pos, 1.4, y)
	for r: Dictionary in room.stair_runs:
		for end: Vector3 in [r.a, r.b]:
			_ring(end, r.width * 0.5 + 1.1, y, 0.8)
	for r: Rect2 in opts.get("keep", []):
		_paint(state, r.position.x, r.end.x, r.position.y, r.end.y, KEEP, false)
	for r: Rect2 in opts.get("shut", []):
		_paint(state, r.position.x, r.end.x, r.position.y, r.end.y, SHUT, false)

func _keep(a: Vector3, e: Vector3) -> void:
	_paint(state, minf(a.x, e.x), maxf(a.x, e.x), minf(a.z, e.z), maxf(a.z, e.z), KEEP, false)

func _ring(p: Vector3, r: float, y: float, reach := 1.6, value := KEEP) -> void:
	if absf(p.y - y) < reach:
		_paint(state, p.x - r, p.x + r, p.z - r, p.z + r, value, false)

## Share of cells of a rectangle that carry floor and are free. `soft` accepts kept cells.
func _open(x0: float, x1: float, z0: float, z1: float, soft := false) -> float:
	var a := _cell(x0 + 0.02, z0 + 0.02)
	var e := _cell(x1 - 0.02, z1 - 0.02)
	if a.x < 0 or a.y < 0 or e.x >= nx or e.y >= nz:
		return 0.0
	var good := 0
	for iz in range(a.y, e.y + 1):
		for ix in range(a.x, e.x + 1):
			var i := iz * nx + ix
			if ground[i] == 1 and (state[i] == FREE or (soft and state[i] == KEEP)):
				good += 1
	return float(good) / ((e.x - a.x + 1) * (e.y - a.y + 1))

## Share of a strip that is wall. Outside the room is none: a door in the outer wall ends there.
func _walled(x0: float, x1: float, z0: float, z1: float) -> float:
	var a := _cell(minf(x0, x1) + 0.02, minf(z0, z1) + 0.02)
	var e := _cell(maxf(x0, x1) - 0.02, maxf(z0, z1) - 0.02)
	var good := 0
	var all := 0
	for iz in range(a.y, e.y + 1):
		for ix in range(a.x, e.x + 1):
			all += 1
			if ix >= 0 and iz >= 0 and ix < nx and iz < nz and tall[iz * nx + ix] == 1:
				good += 1
	return float(good) / maxi(1, all)

## Where the wall behind a grid line really ends: the plan is 0.25 m coarse, a clock must not float in front of the wall.
func _wall_face(dir: Vector3, face: float, lo: float, hi: float, y: float) -> float:
	var axis := 0 if dir.x != 0.0 else 2
	var sgn := dir.x + dir.z
	var best := INF
	for i in walls.size():
		var b := boxes[i]
		if not walls[i] or b.end.y < y + 1.5 or b.position.y > y + 0.5 or b.end[2 - axis] < lo or b.position[2 - axis] > hi:
			continue
		var at := b.end[axis] if sgn > 0.0 else b.position[axis]
		var depth := (face - at) * sgn
		if depth > -0.03 and depth < 0.27:
			best = minf(best, depth)
	return face if best == INF else face - best * sgn

## One even wall behind the whole width between the heights y0 and y1: no step, niche, sill or opening behind any part of a piece.
func _even(dir: Vector3, face: float, lo: float, hi: float, y0: float, y1: float) -> bool:
	var axis := 0 if dir.x != 0.0 else 2
	var sgn := dir.x + dir.z
	var least := INF
	var most := -INF
	var n := maxi(3, ceili((hi - lo) / 0.2))
	for k in n + 1:
		var u := lerpf(lo + 0.02, hi - 0.02, float(k) / n)
		var here := INF
		for i in walls.size():
			var b := boxes[i]
			if not walls[i] or b.position.y > y0 or b.end.y < y1 or b.end[2 - axis] < u or b.position[2 - axis] > u:
				continue
			var depth := (face - (b.end[axis] if sgn > 0.0 else b.position[axis])) * sgn
			if depth > -0.03 and depth < 0.27:
				here = minf(here, depth)
		if here == INF:
			return false
		least = minf(least, here)
		most = maxf(most, here)
	return most - least < 0.05

func _headroom(p: Vector3, size: Vector3) -> bool:
	var body := AABB(p - Vector3(size.x * 0.5, -0.2, size.z * 0.5), Vector3(size.x, size.y - 0.15, size.z))
	for b in boxes:
		if b.intersects(body):
			return false
	return true

## One of the words in `own` names this room. An empty list fits everywhere.
static func _belongs(own: String, opts: Dictionary) -> bool:
	if own.is_empty():
		return true
	for t in String(opts.get("tags", "works")).split(" "):
		if own.split(" ").has(t):
			return true
	return false

func _pool(opts: Dictionary) -> Array:
	var out: Array = opts.get("only", [])
	if out.is_empty():
		out = Kit.PIECES.keys().filter(func(id: StringName) -> bool: return _belongs(Kit.PIECES[id][3], opts))
	return out.filter(func(id: StringName) -> bool: return not opts.get("skip", []).has(id))

## The four wall directions: a piece stands with its back to the wall and looks into the room.
func _along_walls(y: float, opts: Dictionary) -> void:
	var pool := _pool(opts)
	if pool.is_empty():
		return
	var gap: Vector2 = opts.get("gap", Vector2(0.4, 2.4))
	var bag: Array = []
	for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var along_z := dir.x != 0.0
		var lines := nx if along_z else nz
		var steps := nz if along_z else nx
		for line in lines:
			var at := 0.0
			while at < steps * G:
				if bag.is_empty():
					bag = pool.duplicate()
					for i in range(bag.size() - 1, 0, -1):
						var j := rng.randi_range(0, i)
						var t: StringName = bag[i]
						bag[i] = bag[j]
						bag[j] = t
				# Cheap test first: the cell behind is wall, this one is free floor.
				var here := Vector2i(line, int(at / G)) if along_z else Vector2i(int(at / G), line)
				var behind := here - Vector2i(int(dir.x), int(dir.z))
				var i0 := here.y * nx + here.x
				if state[i0] != FREE or ground[i0] == 0 or behind.x < 0 or behind.y < 0 or behind.x >= nx or behind.y >= nz or tall[behind.y * nx + behind.x] == 0:
					at += G
					continue
				var placed := false
				for tries in mini(4, bag.size()):
					var id: StringName = bag[tries]
					if _try_wall(id, y, dir, line, at):
						bag.remove_at(tries)
						at += float(Kit.PIECES[id][0]) + rng.randf_range(gap.x, gap.y)
						placed = true
						break
				if not placed:
					at += G

func _try_wall(id: StringName, y: float, dir: Vector3, line: int, at: float) -> bool:
	var s: Array = Kit.PIECES[id]
	var along_z := dir.x != 0.0
	# The wall face lies on the grid line behind this row of cells.
	var face := (o.x if along_z else o.z) + (line if dir.x + dir.z > 0.0 else line + 1) * G
	var sgn := dir.x + dir.z
	var mid: float = (o.z if along_z else o.x) + at + s[0] * 0.5 + 0.1
	var d0 := face + sgn * 0.14
	var d1 := d0 + sgn * float(s[1])
	var f1 := d1 + sgn * 1.7
	var lo: float = mid - s[0] * 0.5
	var hi: float = mid + s[0] * 0.5
	var foot := [minf(d0, d1), maxf(d0, d1), lo - 0.08, hi + 0.08]
	var front := [minf(d1, f1), maxf(d1, f1), lo, hi]
	if not along_z:
		foot = [foot[2], foot[3], foot[0], foot[1]]
		front = [front[2], front[3], front[0], front[1]]
	if _open(foot[0], foot[1], foot[2], foot[3]) < 0.999 or _open(front[0], front[1], front[2], front[3], true) < 0.97:
		return false
	var wall := face - sgn * 0.2
	# A hand more than the piece itself: beside a window or a door the plan is only 0.25 m sharp.
	if (_walled(wall, wall + 0.05, lo - 0.15, hi + 0.15) if along_z else _walled(lo - 0.15, hi + 0.15, wall, wall + 0.05)) < 0.99:
		return false
	if not _even(dir, face, lo, hi, y + 0.5, y + maxf(1.7, minf(s[2], 2.0))):
		return false
	# The dado and bay posts stand up to 0.1 m proud of the wall.
	var c: float = _wall_face(dir, face, lo, hi, y) + sgn * (0.12 + s[1] * 0.5)
	var p := Vector3(c, y, mid) if along_z else Vector3(mid, y, c)
	var size := Vector3(s[1], s[2], s[0]) if along_z else Vector3(s[0], s[2], s[1])
	if not _headroom(p, size + Vector3.UP * 0.25) or not _clear(AABB(p - Vector3(size.x * 0.42, -0.9, size.z * 0.42), Vector3(size.x * 0.84, maxf(0.2, minf(size.y, 2.0) - 0.85), size.z * 0.84))):
		return false
	plan.append([0, id, p, atan2(dir.x, dir.z)])
	boxes.append(AABB(p - Vector3(size.x * 0.5, 0, size.z * 0.5), size))
	walls.append(false)
	_paint(state, foot[0], foot[1], foot[2], foot[3], SOLID)
	_paint(state, front[0], front[1], front[2], front[3], KEEP, false)
	return true

## Cover in the open: at least 2 m of way on every side of it.
func _islands(y: float, opts: Dictionary) -> void:
	var want: int = opts.get("islands", 4)
	var ids: Array = opts.get("island_ids", [&"crates", &"cartons", &"sandbags", &"drums", &"tarp", &"barricade", &"reel", &"sacks"])
	var way: float = opts.get("way", 2.0)
	var spots: Array[Vector3] = []
	var x := o.x + 2.0
	while x < o.x + nx * G - 2.0:
		var z := o.z + 6.0
		while z < o.z + nz * G - 6.0:
			spots.append(Vector3(x, y, z))
			z += 0.75
		x += 0.75
	for i in range(spots.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := spots[i]
		spots[i] = spots[j]
		spots[j] = t
	var n := 0
	var tries := 0
	for p in spots:
		if n >= want or tries > 900:
			break
		tries += 1
		var id: StringName = ids[n % ids.size()]
		var s: Array = Kit.PIECES[id]
		var w: float = s[0] * 0.5
		var d: float = s[1] * 0.5
		if _open(p.x - w, p.x + w, p.z - d, p.z + d) < 0.999 or _open(p.x - w - way, p.x + w + way, p.z - d - way, p.z + d + way, true) < 0.985:
			continue
		if not _headroom(p, Vector3(s[0], s[2] + 0.4, s[1])):
			continue
		plan.append([1, id, p, 0.0 if id in [&"sandbags", &"barricade", &"post"] else [0.0, PI][rng.randi() % 2]])
		boxes.append(AABB(p - Vector3(w, 0, d), Vector3(s[0], s[2], s[1])))
		walls.append(false)
		_paint(state, p.x - w, p.x + w, p.z - d, p.z + d, SOLID)
		_ring(p, 3.2, y)
		n += 1

func _on_walls(y: float, opts: Dictionary) -> void:
	var ids: Array = Kit.WALLS.keys().filter(func(id: StringName) -> bool: return _belongs(Kit.WALL_TAGS.get(id, ""), opts))
	_mix(ids)
	var k := rng.randi() % ids.size()
	for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var along_z := dir.x != 0.0
		var sgn := dir.x + dir.z
		for line in (nx if along_z else nz):
			var at := rng.randf_range(0.5, 2.5)
			while at < (nz if along_z else nx) * G - 2.0:
				var id: StringName = ids[k % ids.size()]
				var w: float = Kit.WALLS[id]
				var face := (o.x if along_z else o.z) + (line if sgn > 0.0 else line + 1) * G
				var lo := (o.z if along_z else o.x) + at
				var d1 := face + sgn * 0.5
				var wall := face - sgn * 0.2
				var fits: bool
				if along_z:
					fits = _open(minf(face, d1), maxf(face, d1), lo, lo + w, true) > 0.99 and _walled(wall, wall + 0.05, lo - 0.15, lo + w + 0.15) > 0.99
				else:
					fits = _open(lo, lo + w, minf(face, d1), maxf(face, d1), true) > 0.99 and _walled(lo - 0.15, lo + w + 0.15, wall, wall + 0.05) > 0.99
				if not fits:
					at += 0.5
					continue
				# Posts of the bay stand 0.18 m proud and end the place, dado and cap rail (0.12 m) only push the piece out.
				var c := _wall_face(dir, face, lo, lo + w, y)
				var n0 := c + sgn * 0.13
				var n1 := c + sgn * 0.52
				var up := maxf(1.65, float(Kit.MOUNT[id][1]) - 0.9)
				var air := AABB(Vector3(minf(n0, n1), y + 1.25, lo), Vector3(0.39, up, w)) if along_z else AABB(Vector3(lo, y + 1.25, minf(n0, n1)), Vector3(w, up, 0.39))
				if not _clear(air) or not _even(dir, face, lo, lo + w, y + maxf(0.5, Kit.MOUNT[id][0]), y + maxf(1.7, Kit.MOUNT[id][1])):
					at += 0.5
					continue
				var stand := _proud(dir, c, lo, lo + w, y + 0.35, y + 2.4) + 0.004
				if stand > 0.15:                    # further off the wall it would look like floating
					at += 0.5
					continue
				c += sgn * stand
				plan.append([2, id, Vector3(c, y, lo + w * 0.5) if along_z else Vector3(lo + w * 0.5, y, c), atan2(dir.x, dir.z)])
				k += 1
				at += w + rng.randf_range(1.6, 4.5)

func _mix(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = list[i]
		list[i] = list[j]
		list[j] = t

## Halls and stairwells with bare walls of 7 m and more: something large above head height, 6 to 10 m apart, never the same twice
## in a row and at most six in a room.
func _on_high_walls(y: float) -> void:
	var ids: Array = Kit.HIGH.keys()
	_mix(ids)
	var n := 0
	for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var axis := 0 if dir.x != 0.0 else 2
		var sgn := dir.x + dir.z
		for i in walls.size():
			var b := boxes[i]
			if not walls[i] or b.end.y < y + 7.0 or b.position.y > y + 3.0 or b.size[2 - axis] < 6.0:
				continue
			var at := b.position[2 - axis] + rng.randf_range(0.8, 4.0)
			while n < 6 and at < b.end[2 - axis] - 2.6:
				var id: StringName = ids[n % ids.size()]
				var w: float = Kit.HIGH[id][0]
				var high: float = y + Kit.HIGH[id][1]
				var face := b.end[axis] if sgn > 0.0 else b.position[axis]
				var lo := face + 0.21 * sgn
				var hi := face + 0.85 * sgn
				var air := AABB(Vector3(minf(lo, hi), high - 0.95, at), Vector3(0.64, 1.9, w)) if axis == 0 else AABB(Vector3(at, high - 0.95, minf(lo, hi)), Vector3(w, 1.9, 0.64))
				var inside := air.position[axis] > o[axis] and air.end[axis] < o[axis] + (nx if axis == 0 else nz) * G and at + w < b.end[2 - axis] - 0.6
				var lift: float = y + Kit.HIGH[id][2]
				if not inside or not _clear(air) or boxes.any(func(other: AABB) -> bool: return other.intersects(air)) \
						or not _even(dir, face, at, at + w, lift + Kit.MOUNT[id][0], lift + Kit.MOUNT[id][1]):
					at += 1.0
					continue
				var c := face + sgn * (_proud(dir, face, at, at + w, high - 0.8, high + 0.8) + 0.004)
				plan.append([2, id, Vector3(c, lift, at + w * 0.5) if axis == 0 else Vector3(at + w * 0.5, lift, c), atan2(dir.x, dir.z)])
				_see(air)
				n += 1
				at += w + rng.randf_range(6.0, 10.0)

func _on_floor(y: float, opts: Dictionary) -> void:
	var ids: Array = Kit.FLOORS.keys().filter(func(id: StringName) -> bool: return _belongs(Kit.FLOOR_TAGS.get(id, ""), opts))
	if y != opts.get("levels", [0.0])[0]:
		ids = ids.filter(func(id: StringName) -> bool: return not id in Kit.IN_GROUND)
	if ids.is_empty():
		return
	var n := int(nx * nz * G * G / 34.0 * float(opts.get("floor", 1.0)))
	var done := 0
	for t in n * 5:
		if done >= n:
			break
		var id: StringName = ids[(done + t / 5) % ids.size()]
		var r: float = Kit.FLOORS[id] * 0.5
		var p := Vector3(rng.randf_range(o.x + r, o.x + nx * G - r), y + 0.004, rng.randf_range(o.z + r, o.z + nz * G - r))
		if _open(p.x - r, p.x + r, p.z - r, p.z + r) < 0.999:
			continue
		var twin := false                  # the same thing twice in one view, or all over the place, looks stamped
		var same := 0
		for item: Array in plan:
			if item[1] == id and absf((item[2] as Vector3).y - p.y) < 1.0:
				same += 1
				twin = twin or (item[2] as Vector3).distance_to(p) < 9.0
		if twin or same >= 3:
			continue
		plan.append([2, id, p, rng.randf() * TAU])
		_ring(p, r + 1.2, y)
		done += 1
