class_name WorldPlan
extends RefCounted
## L0 macro plan of the open world (docs/OPEN_WORLD.md): districts, ground height, roads, lots and relay masts as pure functions of
## (seed, coordinates). Thread-safe after _init: every query may run on any thread, in any order, and returns the same answer.
## All coordinates are generation space (world + streamer offset). Sector (cx, cz) covers x in [cx*80, cx*80+80), same for z.
## Randomness: only the integer hash below (seed folded in). Never randf(), frame time or load order.

const SECTOR := 80.0
const CELL := 400.0            ## district cell (jittered sites -> 300-500 m regions)
const BLEND := 40.0            ## width of the soft district border
const ART := 240.0             ## arterial spacing: every third sector column / row carries one
const STEP := 20.0             ## road polyline step (sector borders are multiples of it)
const SHOULDER := 6.0          ## ground blends from road / lot height back to the terrain over this distance
const FLAT_MARGIN := 160.0     ## hill clearance (see _wd) every sample of a sector needs to count as exactly flat
const GRID := 40               ## lot grid cells per sector side
const GCELL := 2.0
const MIN_LOT := 5             ## cells (10 m)
const MAST_CELL := 4           ## one relay mast per 4 x 4 sectors (320 m)
const MAST_SIZE := 12.0

const CITY := 0
const INDUSTRY := 1
const HARBOR := 2
const FOREST := 3
const QUARRY := 4
const NAMES: Array[StringName] = [&"city", &"industry", &"harbor", &"forest", &"quarry"]
## Area types (docs/OPEN_WORLD.md) and the ground family each one stands on. Append only: an insert changes every world.
const TOWN := 0
const FREIGHT := 1
const DEPOT := 2
const PORT := 3
const SAWMILL := 4
const WILDS := 5
const PIT := 6
const AREAS: Array[StringName] = [&"town", &"freight", &"depot", &"port", &"sawmill", &"wilds", &"quarry"]
const AREA_GROUND: Array[int] = [0, 1, 1, 2, 3, 3, 4]
## Per area type: chance of a side lane per sector line, how much it winds (m), most lots per sector by zone (core, inner, outer).
const AREA_LANES: Array[float] = [0.95, 0.7, 0.5, 0.65, 0.4, 0.15, 0.45]
const AREA_WIND: Array[float] = [0.0, 0.0, 0.0, 0.0, 6.0, 6.0, 5.0]
const AREA_LOTS: Array = [[9, 9, 9], [9, 9, 9], [9, 9, 7], [9, 9, 9], [6, 5, 4], [4, 3, 3], [6, 5, 4]]
const LOT_SKIRT := 9.0         ## hilly sectors: ground blends from a lot's level to the terrain over this distance

var seed_: int
var _s: int
var _lock := Mutex.new()
var _cells := {}               ## Vector2i -> sites of the 3 x 3 district cells around it
var _roads := {}               ## Vector2i -> Array
var _lots := {}                ## Vector2i -> Array
var _flat := {}                ## Vector2i -> bool

func _init(seed_value: int) -> void:
	seed_ = seed_value
	_s = (seed_value ^ (seed_value >> 32)) & 0xFFFFFFFF

# ---- hash / noise --------------------------------------------------------------------------------------------------------
## 32-bit integer hash of (a, b, salt) and the seed. |a|, |b| < 2^31.
func hi(a: int, b: int, salt: int) -> int:
	var h := (a * 374761393 + b * 668265263 + salt * 2246822519 + _s) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = ((h ^ (h >> 15)) * 2246822519) & 0xFFFFFFFF
	return h ^ (h >> 16)

func hf(a: int, b: int, salt: int) -> float:
	return float(hi(a, b, salt)) / 4294967296.0

## Smooth value noise in [0, 1].
func vnoise(x: float, z: float, wave: float, salt: int) -> float:
	var fx := x / wave
	var fz := z / wave
	var ix := floori(fx)
	var iz := floori(fz)
	var tx := fx - ix
	var tz := fz - iz
	tx = tx * tx * (3.0 - 2.0 * tx)
	tz = tz * tz * (3.0 - 2.0 * tz)
	return lerpf(lerpf(hf(ix, iz, salt), hf(ix + 1, iz, salt), tx), lerpf(hf(ix, iz + 1, salt), hf(ix + 1, iz + 1, salt), tx), tz)

static func sector_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / SECTOR), floori(z / SECTOR))

# ---- districts -----------------------------------------------------------------------------------------------------------
## 0 wild, 1 works, 2 city: a smooth field over district cells, so bands change gradually.
func _band(i: int, j: int) -> int:
	var u := vnoise(float(i) + 0.5, float(j) + 0.5, 3.0, 101) * 0.82 + hf(i, j, 102) * 0.18
	return 2 if u > 0.6 else (1 if u > 0.505 else 0)

## District cell -> [site x, site z, ground family, area type]. The site is the centre of an AREA (docs/OPEN_WORLD.md).
func _cell(i: int, j: int) -> Array:
	var band := _band(i, j)
	if band == 0:
		# Forest and quarry meet works before town: a wild cell next to a town cell becomes works.
		for dj: int in [-1, 0, 1]:
			for di: int in [-1, 0, 1]:
				if (di != 0 or dj != 0) and _band(i + di, j + dj) == 2:
					band = 1
	var roll := hf(i, j, 111)
	var kind := TOWN
	if band == 1:
		kind = FREIGHT if roll < 0.4 else (DEPOT if roll < 0.65 else PORT)
	elif band == 0:
		kind = SAWMILL if roll < 0.3 else (WILDS if roll < 0.65 else PIT)
	return [(i + 0.5 + (hf(i, j, 103) - 0.5) * 0.5) * CELL, (j + 0.5 + (hf(i, j, 104) - 0.5) * 0.5) * CELL, AREA_GROUND[kind], kind]

## Sites of the 3 x 3 district cells around cell (i, j): [x, z, ground family, area type] * 9.
func _hood(key: Vector2i) -> PackedFloat32Array:
	_lock.lock()
	var h = _cells.get(key)
	_lock.unlock()
	if h != null:
		return h
	var out := PackedFloat32Array()
	for dj: int in [-1, 0, 1]:
		for di: int in [-1, 0, 1]:
			var c := _cell(key.x + di, key.y + dj)
			out.append(c[0])
			out.append(c[1])
			out.append(c[2])
			out.append(c[3])
	_lock.lock()
	_cells[key] = out
	_lock.unlock()
	return out

## Domain warp (+-25 m, 150 m lattice) so area borders are not straight lines.
func _warp(x: float, z: float) -> Vector2:
	var fx := x / 150.0
	var fz := z / 150.0
	var ix := floori(fx)
	var iz := floori(fz)
	var tx := fx - ix
	var tz := fz - iz
	tx = tx * tx * (3.0 - 2.0 * tx)
	tz = tz * tz * (3.0 - 2.0 * tz)
	var h00 := hi(ix, iz, 21)
	var h10 := hi(ix + 1, iz, 21)
	var h01 := hi(ix, iz + 1, 21)
	var h11 := hi(ix + 1, iz + 1, 21)
	return Vector2(
		x + (lerpf(lerpf(float(h00 & 0xFFFF), float(h10 & 0xFFFF), tx), lerpf(float(h01 & 0xFFFF), float(h11 & 0xFFFF), tx), tz) / 65536.0 - 0.5) * 50.0,
		z + (lerpf(lerpf(float(h00 >> 16), float(h10 >> 16), tx), lerpf(float(h01 >> 16), float(h11 >> 16), tx), tz) / 65536.0 - 0.5) * 50.0)

## [w city, w industry, w harbor, w forest, w quarry, hill clearance]. Weights sum to 1. Clearance = how much farther the
## nearest forest / quarry site is than the nearest site (INF if none near): >= BLEND means no hill weight at this point.
func _wd(x: float, z: float) -> PackedFloat32Array:
	var wp := _warp(x, z)
	var hood := _hood(Vector2i(floori(wp.x / CELL), floori(wp.y / CELL)))
	var ds := PackedFloat32Array()
	ds.resize(9)
	var d1 := INF
	for n in 9:
		var dx := wp.x - hood[n * 4]
		var dz := wp.y - hood[n * 4 + 1]
		var d := sqrt(dx * dx + dz * dz)
		ds[n] = d
		if d < d1:
			d1 = d
	var out := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, INF])
	var total := 0.0
	for n in 9:
		var gap := ds[n] - d1
		var kind := int(hood[n * 4 + 2])
		if kind >= FOREST and gap < out[5]:
			out[5] = gap
		if gap < BLEND:
			var r := 1.0 - gap / BLEND
			r = r * r * (3.0 - 2.0 * r)
			out[kind] += r
			total += r
	for k in 5:
		out[k] /= total
	return out

# ---- areas ---------------------------------------------------------------------------------------------------------------
## The area a point belongs to: {type: StringName, kind: int, site: Vector2 (generation space), id: int, cell: Vector2i,
## rel: 0 at the centre .. 1 on the border, edge: metres to the border}.
func area(x: float, z: float) -> Dictionary:
	var wp := _warp(x, z)
	var ci := floori(wp.x / CELL)
	var cj := floori(wp.y / CELL)
	var hood := _hood(Vector2i(ci, cj))
	var d1 := INF
	var d2 := INF
	var best := 0
	for n in 9:
		var d := Vector2(wp.x - hood[n * 4], wp.y - hood[n * 4 + 1]).length()
		if d < d1:
			d2 = d1
			d1 = d
			best = n
		elif d < d2:
			d2 = d
	var edge := (d2 - d1) * 0.5
	var kind := int(hood[best * 4 + 3])
	var i := ci + best % 3 - 1
	var j := cj + best / 3 - 1
	return {"type": AREAS[kind], "kind": kind, "site": area_site(i, j), "id": hi(i, j, 105), "rel": d1 / maxf(d1 + edge, 0.001), "edge": edge,
		"cell": Vector2i(i, j)}

## Centre of area cell (i, j) in generation space (the warp undone to first order).
func area_site(i: int, j: int) -> Vector2:
	var c := _cell(i, j)
	var s := Vector2(c[0], c[1])
	return s - (_warp(s.x, s.y) - s)

func district(x: float, z: float) -> StringName:
	return NAMES[_top(_wd(x, z))]

static func _top(w: PackedFloat32Array) -> int:
	var best := 0
	for k in range(1, 5):
		if w[k] > w[best]:
			best = k
	return best

## {district: weight}, sums to 1. A border mixes both sides over about 40 m.
func blend(x: float, z: float) -> Dictionary:
	var w := _wd(x, z)
	var out := {}
	for k in 5:
		if w[k] > 0.0:
			out[NAMES[k]] = w[k]
	return out

## Blend weights as an array indexed CITY..QUARRY (index 5 = hill clearance). For core code that samples many points.
func weights(x: float, z: float) -> PackedFloat32Array:
	return _wd(x, z)

# ---- ground --------------------------------------------------------------------------------------------------------------
func _hill(x: float, z: float) -> float:
	var n := vnoise(x, z, 120.0, 31) * 0.7 + vnoise(x, z, 47.0, 32) * 0.3
	return smoothstep(0.2, 0.8, n)

## Quarry pit: a bowl down to -12 m whose sides stay walkable everywhere (at most about 23 degrees), so the pit can be
## crossed in any direction. The benches are drawn by the ground shader and built by recipes, not cut as cliffs.
func _pit(x: float, z: float) -> float:
	var n := vnoise(x, z, 180.0, 41) * 0.8 + vnoise(x, z, 60.0, 42) * 0.2
	return -12.0 * smoothstep(0.3, 0.8, n)

func _raw(w: PackedFloat32Array, x: float, z: float) -> float:
	var y := 0.0
	if w[FOREST] > 0.0:
		y += w[FOREST] * 6.0 * _hill(x, z)
	if w[QUARRY] > 0.0:
		y += w[QUARRY] * _pit(x, z)
	return y

## Terrain without roads and lots (cheap; the far field uses it).
func raw_y(x: float, z: float) -> float:
	return _raw(_wd(x, z), x, z)

## Height of a road vertex at (x, z): the terrain smoothed along the road axis (0 = runs along z, 1 = along x).
## Between its two vertices a road piece is a straight ramp.
func _road_h(x: float, z: float, axis: int) -> float:
	var ox := 8.0 if axis == 1 else 0.0
	var oz := 8.0 if axis == 0 else 0.0
	return (raw_y(x - ox, z - oz) + 2.0 * raw_y(x, z) + raw_y(x + ox, z + oz)) * 0.25

static func _seg_t(px: float, pz: float, a: Vector3, b: Vector3) -> float:
	var dx := b.x - a.x
	var dz := b.z - a.z
	var len2 := dx * dx + dz * dz
	return 0.0 if len2 < 0.000001 else clampf(((px - a.x) * dx + (pz - a.z) * dz) / len2, 0.0, 1.0)

static func _seg_closest(px: float, pz: float, a: Vector3, b: Vector3) -> Vector2:
	var t := _seg_t(px, pz, a, b)
	return Vector2(a.x + (b.x - a.x) * t, a.z + (b.z - a.z) * t)

## Terrain with roads cut in: flat across a road, a straight ramp along each piece. Returns [y, road clearance 0..1].
func _ground_roads(x: float, z: float, w: PackedFloat32Array) -> PackedFloat32Array:
	var y := _raw(w, x, z)
	var cx := floori(x / SECTOR)
	var cz := floori(z / SECTOR)
	var lx := x - cx * SECTOR
	var lz := z - cz * SECTOR
	var reach := 7.0 + SHOULDER
	var near = null                # road line -> [distance, half width, height]: the closest piece of each line
	for dz: int in [-1, 0, 1]:
		if (dz < 0 and lz > reach) or (dz > 0 and lz < SECTOR - reach):
			continue
		for dx: int in [-1, 0, 1]:
			if (dx < 0 and lx > reach) or (dx > 0 and lx < SECTOR - reach):
				continue
			var px := lx - dx * SECTOR
			var pz := lz - dz * SECTOR
			for r: Dictionary in roads(cx + dx, cz + dz):
				var a: Vector3 = r.a
				var b: Vector3 = r.b
				var lim: float = r.width * 0.5 + SHOULDER
				if px < minf(a.x, b.x) - lim or px > maxf(a.x, b.x) + lim or pz < minf(a.z, b.z) - lim or pz > maxf(a.z, b.z) + lim:
					continue
				var t := _seg_t(px, pz, a, b)
				var qx := a.x + (b.x - a.x) * t
				var qz := a.z + (b.z - a.z) * t
				var d := sqrt((px - qx) * (px - qx) + (pz - qz) * (pz - qz))
				if d >= lim:
					continue
				if near == null:
					near = {}
				var had = near.get(r.key)
				if had == null or d < had[0]:
					near[r.key] = [d, lim - SHOULDER, lerpf(a.y, b.y, t)]
	if near == null:
		return PackedFloat32Array([y, 1.0])
	var keep := 1.0
	var sum := 0.0
	var sum_w := 0.0
	for e: Array in near.values():
		var t := smoothstep(float(e[1]), float(e[1]) + SHOULDER, float(e[0]))
		keep *= t
		sum += (1.0 - t) * float(e[2])
		sum_w += 1.0 - t
	if sum_w > 0.0:
		y = y * keep + (1.0 - keep) * sum / sum_w
	return PackedFloat32Array([y, keep])

## Walkable ground height. Flat (exactly 0) in city, industry and harbor; hills in forest, benches in quarry.
## Roads and lots flatten the ground under them.
func ground_y(x: float, z: float) -> float:
	if sector_flat(floori(x / SECTOR), floori(z / SECTOR)):
		return 0.0
	return ground_info(x, z)[0]

## [y, road clearance (0 on a road .. 1 away from roads), w city, w industry, w harbor, w forest, w quarry].
func ground_info(x: float, z: float) -> PackedFloat32Array:
	var w := _wd(x, z)
	var out := PackedFloat32Array([0.0, 1.0, w[0], w[1], w[2], w[3], w[4]])
	var cx := floori(x / SECTOR)
	var cz := floori(z / SECTOR)
	if sector_flat(cx, cz):
		return out
	var lx := x - cx * SECTOR
	var lz := z - cz * SECTOR
	var keep := 1.0
	var sum := 0.0
	var sum_w := 0.0
	for lot: Dictionary in lots(cx, cz):
		var r: Rect2 = lot.rect
		var ox := maxf(maxf(r.position.x - lx, lx - r.end.x), 0.0)
		var oz := maxf(maxf(r.position.y - lz, lz - r.end.y), 0.0)
		if ox == 0.0 and oz == 0.0:
			out[0] = lot.y
			return out
		var d := sqrt(ox * ox + oz * oz)
		if d < LOT_SKIRT:
			var t := smoothstep(0.0, LOT_SKIRT, d)
			keep *= t
			sum += (1.0 - t) * float(lot.y)
			sum_w += 1.0 - t
	var g := _ground_roads(x, z, w)
	out[0] = g[0]
	out[1] = g[1]
	if sum_w > 0.0:
		out[0] = lerpf(g[0], sum / sum_w, (1.0 - keep) * g[1])       # never tilt a road surface
	return out

## True when every point of the sector is exactly y = 0. Then its roads are paved and its ground is one slab.
## Hill clearance changes by at most 3.2 per metre, ground can differ from 0 only where clearance < 108 (see _lot and
## _ground_roads), and no sector point is farther than 14.2 m from a sample: 160 leaves the sector and its border at 0.
func sector_flat(cx: int, cz: int) -> bool:
	var key := Vector2i(cx, cz)
	_lock.lock()
	var f = _flat.get(key)
	_lock.unlock()
	if f != null:
		return f
	f = true
	for k in 25:
		if _wd((cx + (k % 5) * 0.25) * SECTOR, (cz + (k / 5) * 0.25) * SECTOR)[5] < FLAT_MARGIN:
			f = false
			break
	_lock.lock()
	_flat[key] = f
	_lock.unlock()
	return f

# ---- roads ---------------------------------------------------------------------------------------------------------------
## Across-coordinate of arterial `k` (axis 0 runs along z, 1 along x) at the polyline vertex `n` (along = n * STEP).
## Always inside the middle sector of its triple, so an arterial never crosses a column / row border.
func _art_vertex(axis: int, k: int, n: int) -> float:
	var off := (hf(k, axis, 201) - 0.5) * 30.0
	var curve := (vnoise(n * STEP, k * 977.0 + axis * 331.0, 320.0, 202) - 0.5) * 28.0
	return k * ART + 120.0 + off + curve

func _art_at(axis: int, k: int, along: float) -> float:
	var n := floori(along / STEP)
	return lerpf(_art_vertex(axis, k, n), _art_vertex(axis, k, n + 1), along / STEP - n)

static func _pt(axis: int, along: float, across: float) -> Vector2:
	return Vector2(across, along) if axis == 0 else Vector2(along, across)

func _piece(out: Array, cx: int, cz: int, axis: int, a: Vector2, b: Vector2, arterial: bool, line: int) -> void:
	var flat := sector_flat(cx, cz)
	var top := _top(_wd((a.x + b.x) * 0.5, (a.y + b.y) * 0.5))
	var kind := &"track"
	var width := 8.0 if arterial else 5.0
	if flat:
		if arterial:
			kind = &"arterial"
			width = 14.0
		elif top == CITY or top == INDUSTRY:
			kind = &"street"
			width = 9.0
		elif top == HARBOR:
			kind = &"rail" if hf(line, axis, 214) < 0.6 else &"street"
			width = 5.0 if kind == &"rail" else 9.0
	var ya := 0.0 if flat else _road_h(a.x, a.y, axis)
	var yb := 0.0 if flat else _road_h(b.x, b.y, axis)
	var o := Vector2(cx * SECTOR, cz * SECTOR)
	out.append({"a": Vector3(a.x - o.x, ya, a.y - o.y), "b": Vector3(b.x - o.x, yb, b.y - o.y), "width": width, "kind": kind,
		"axis": axis, "arterial": arterial, "line": line, "key": line * 4 + axis * 2 + int(arterial)})

## Side street of sector line `i` (column for axis 0, row for axis 1) inside block `b` (between arterials b and b+1 of the
## other axis): [exists, across base, wiggle amplitude, along start, along end].
func _side(axis: int, i: int, b: int) -> Array:
	var mid := _pt(axis, (b + 1) * ART, i * SECTOR + 40.0)
	var kind: int = area(mid.x, mid.y).kind          # the area decides how many lanes it has and how they run
	var chance := AREA_LANES[kind]
	var across := i * SECTOR + 40.0 + (hf(i, b, 212 + axis) - 0.5) * 28.0
	var wiggle := AREA_WIND[kind]
	return [hf(i, b, 210 + axis) < chance, across, wiggle, _art_at(1 - axis, b, across), _art_at(1 - axis, b + 1, across)]

func _side_across(axis: int, i: int, s: Array, along: float) -> float:
	if s[2] == 0.0:
		return s[1]
	return s[1] + (vnoise(along, i * 131.7 + axis * 57.0, 70.0, 216) - 0.5) * 2.0 * float(s[2])

## Road pieces inside the sector, sector-local: [{a, b, width, kind, axis, arterial, line}]. kind: arterial (14 m, paved),
## street (9 m, paved), rail (5 m), track (dirt, 5 or 8 m, the only kind on hilly ground). Pieces are at most 20 m long and
## meet the neighbour sector's pieces exactly on the shared border.
func roads(cx: int, cz: int) -> Array:
	var key := Vector2i(cx, cz)
	_lock.lock()
	var cached = _roads.get(key)
	_lock.unlock()
	if cached != null:
		return cached
	var out: Array = []
	for axis in 2:
		var line := cx if axis == 0 else cz          # sector index across the road
		var row := cz if axis == 0 else cx           # sector index along the road
		var along0 := row * SECTOR
		if posmod(line, 3) == 1:
			var k := floori((line - 1) / 3.0)
			for n in 4:
				var n0 := roundi(along0 / STEP) + n
				_piece(out, cx, cz, axis, _pt(axis, n0 * STEP, _art_vertex(axis, k, n0)), _pt(axis, (n0 + 1) * STEP, _art_vertex(axis, k, n0 + 1)), true, k * 7 + 3)
			continue
		var blocks: Array = [floori((row - 1) / 3.0)]
		if posmod(row, 3) == 1:
			blocks = [blocks[0] - 1, blocks[0]]
		for b: int in blocks:
			var s := _side(axis, line, b)
			if not s[0]:
				continue
			var from := maxf(along0, float(s[3]))
			var to := minf(along0 + SECTOR, float(s[4]))
			var cur := from
			while cur < to - 0.01:
				var next := minf(to, (floorf(cur / STEP + 0.0001) + 1.0) * STEP)
				_piece(out, cx, cz, axis, _pt(axis, cur, _side_across(axis, line, s, cur)), _pt(axis, next, _side_across(axis, line, s, next)), false, line * 31 + b)
				cur = next
	_lock.lock()
	if _roads.size() > 4000:
		_roads.clear()
	_roads[key] = out
	_lock.unlock()
	return out

# ---- area zones, lots, masts ---------------------------------------------------------------------------------------------
## Zone of a sector inside its area: &"landmark" (the core: the sector of the area centre, with the relay mast),
## &"dense" (inner ring, the working part) or &"open" (outer ring: yards, storage, clearings).
func sector_role(cx: int, cz: int) -> StringName:
	if has_mast(cx, cz):
		return &"landmark"
	var a := area((cx + 0.5) * SECTOR, (cz + 0.5) * SECTOR)
	return &"dense" if float(a.rel) + (hf(cx, cz, 302) - 0.5) * 0.24 < 0.58 else &"open"

## Sector of the centre of area cell (i, j): the core of the area, where its relay mast stands.
func _mast_sector(i: int, j: int) -> Vector2i:
	var s := area_site(i, j)
	return sector_of(s.x, s.y)

func has_mast(cx: int, cz: int) -> bool:
	var ci := floori((cx + 0.5) * SECTOR / CELL)
	var cj := floori((cz + 0.5) * SECTOR / CELL)
	for dj: int in [-1, 0, 1]:
		for di: int in [-1, 0, 1]:
			if _mast_sector(ci + di, cj + dj) == Vector2i(cx, cz):
				return true
	return false

static func _mark(grid: PackedByteArray, x0: int, z0: int, w: int, h: int, grow: int) -> void:
	for gz in range(maxi(0, z0 - grow), mini(GRID, z0 + h + grow)):
		for gx in range(maxi(0, x0 - grow), mini(GRID, x0 + w + grow)):
			grid[gz * GRID + gx] = 1

## Largest free rectangle of the grid with both sides >= MIN_LOT cells (Rect2i in cells, size 0 if none).
static func _largest(grid: PackedByteArray) -> Rect2i:
	var heights := PackedInt32Array()
	heights.resize(GRID + 1)
	var best := Rect2i()
	var best_area := 0
	var starts := PackedInt32Array()
	var hs := PackedInt32Array()
	for row in GRID:
		for col in GRID:
			heights[col] = 0 if grid[row * GRID + col] != 0 else heights[col] + 1
		starts.clear()
		hs.clear()
		for col in GRID + 1:
			var h := heights[col] if col < GRID else 0
			var start := col
			while not hs.is_empty() and hs[hs.size() - 1] >= h:
				var hh := hs[hs.size() - 1]
				start = starts[starts.size() - 1]
				hs.remove_at(hs.size() - 1)
				starts.remove_at(starts.size() - 1)
				var wd := col - start
				if wd >= MIN_LOT and hh >= MIN_LOT and wd * hh > best_area:
					best_area = wd * hh
					best = Rect2i(start, row - hh + 1, wd, hh)
			starts.append(start)
			hs.append(h)
	return best

## Distance from a sector-local point to the nearest road piece of the sector (INF without roads).
func road_distance(cx: int, cz: int, x: float, z: float) -> float:
	var best := INF
	for r: Dictionary in roads(cx, cz):
		best = minf(best, Vector2(x, z).distance_to(_seg_closest(x, z, r.a, r.b)) - float(r.width) * 0.5)
	return best

## Building lots of the sector, sector-local, never on roads and never across the sector border:
## [{rect: Rect2 (x, z), y, front: Vector3 (unit, towards the nearest road), district, role, seed, id, flat}].
## role: &"open", &"dense", &"landmark" (density wave) or &"mast" (12 x 12 m relay mast site, built by the core).
func lots(cx: int, cz: int) -> Array:
	var key := Vector2i(cx, cz)
	_lock.lock()
	var cached = _lots.get(key)
	_lock.unlock()
	if cached != null:
		return cached
	var flat := sector_flat(cx, cz)
	var rd := roads(cx, cz)
	var inset := 2.0 if flat else LOT_SKIRT
	var margin := 1.5 if flat else SHOULDER
	var gap := 2 if flat else ceili(LOT_SKIRT / GCELL)
	var grid := PackedByteArray()
	grid.resize(GRID * GRID)
	var edge := ceili(inset / GCELL)
	for g in GRID:
		for e in edge:
			grid[e * GRID + g] = 1
			grid[(GRID - 1 - e) * GRID + g] = 1
			grid[g * GRID + e] = 1
			grid[g * GRID + GRID - 1 - e] = 1
	for r: Dictionary in rd:
		var reach: float = r.width * 0.5 + margin + GCELL * 0.71
		var x0 := maxi(0, floori((minf(r.a.x, r.b.x) - reach) / GCELL))
		var x1 := mini(GRID - 1, floori((maxf(r.a.x, r.b.x) + reach) / GCELL))
		var z0 := maxi(0, floori((minf(r.a.z, r.b.z) - reach) / GCELL))
		var z1 := mini(GRID - 1, floori((maxf(r.a.z, r.b.z) + reach) / GCELL))
		for gz in range(z0, z1 + 1):
			for gx in range(x0, x1 + 1):
				var px := (gx + 0.5) * GCELL
				var pz := (gz + 0.5) * GCELL
				if Vector2(px, pz).distance_to(_seg_closest(px, pz, r.a, r.b)) < reach:
					grid[gz * GRID + gx] = 1
	var out: Array = []
	var ox := cx * SECTOR
	var oz := cz * SECTOR
	if has_mast(cx, cz):
		var n := int(MAST_SIZE / GCELL)
		for attempt in 24:
			var gx := edge + hi(cx * 64 + attempt, cz, 411) % (GRID - 2 * edge - n + 1)
			var gz := edge + hi(cx * 64 + attempt, cz, 412) % (GRID - 2 * edge - n + 1)
			var free := true
			for dz in n:
				for dx in n:
					if grid[(gz + dz) * GRID + gx + dx] != 0:
						free = false
			if free:
				_mark(grid, gx, gz, n, n, gap)
				out.append(_lot(cx, cz, out.size(), Rect2(gx * GCELL, gz * GCELL, MAST_SIZE, MAST_SIZE), &"mast", flat))
				break
	var wave := sector_role(cx, cz)
	var kind: int = area((cx + 0.5) * SECTOR, (cz + 0.5) * SECTOR).kind
	var most: int = AREA_LOTS[kind][0 if wave == &"landmark" else (1 if wave == &"dense" else 2)] + out.size()
	var first := true
	while out.size() < most:
		var r := _largest(grid)
		if r.size.x == 0:
			break
		var role := wave
		var cap := 32
		if wave == &"dense":
			cap = 8 + hi(cx * 16 + out.size(), cz, 421) % 8
		elif not first:
			role = &"dense" if wave == &"open" else &"open"
			cap = 9 + hi(cx * 16 + out.size(), cz, 422) % 5
		if not flat:
			cap = mini(cap, 13)        # hill ground: lots stay small so their level never sits far from the terrain
		if kind == TOWN and wave == &"open":
			cap = mini(cap, 11 + hi(cx * 16 + out.size(), cz, 423) % 6)     # a town has squares, not empty fields
		first = false
		var w := r.size.x if r.size.x <= cap or r.size.x - cap < MIN_LOT + gap else cap
		var h := r.size.y if r.size.y <= cap or r.size.y - cap < MIN_LOT + gap else cap
		# Keep the part of the free rectangle that touches the nearest road.
		var x0 := r.position.x
		var z0 := r.position.y
		var mid := Vector2((r.position.x + r.size.x * 0.5) * GCELL, (r.position.y + r.size.y * 0.5) * GCELL)
		var near := Vector2(INF, INF)
		for piece: Dictionary in rd:
			var q := _seg_closest(mid.x, mid.y, piece.a, piece.b)
			if q.distance_squared_to(mid) < near.distance_squared_to(mid):
				near = q
		if near.x != INF:
			if near.x > mid.x:
				x0 = r.position.x + r.size.x - w
			if near.y > mid.y:
				z0 = r.position.y + r.size.y - h
		_mark(grid, x0, z0, w, h, gap)
		out.append(_lot(cx, cz, out.size(), Rect2(x0 * GCELL, z0 * GCELL, w * GCELL, h * GCELL), role, flat))
	_lock.lock()
	if _lots.size() > 4000:
		_lots.clear()
	_lots[key] = out
	_lock.unlock()
	return out

func _lot(cx: int, cz: int, id: int, rect: Rect2, role: StringName, flat: bool) -> Dictionary:
	var c := rect.get_center()
	var wx := c.x + cx * SECTOR
	var wz := c.y + cz * SECTOR
	var w := _wd(wx, wz)
	var roll := hf(cx * 16 + id, cz, 431)
	var kind := _top(w)
	for k in 5:
		roll -= w[k]
		if roll < 0.0:
			kind = k
			break
	# Front = the side of the lot nearest a road (towards the sector centre without roads).
	var front := Vector3.ZERO
	var best := INF
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var ex := c.x + side.x * rect.size.x * 0.5
		var ez := c.y + side.z * rect.size.y * 0.5
		var d := road_distance(cx, cz, ex, ez)
		if d == INF:
			d = 1000.0 + Vector2(ex, ez).distance_to(Vector2(40, 40))
		if d < best:
			best = d
			front = side
	# A lot keeps its terrain height only when it lies wholly on hill ground, so nothing lifts the flat districts.
	var y := 0.0
	if not flat:
		y = _ground_roads(wx, wz, w)[0]
		for k in 4:
			if _wd(wx + rect.size.x * (0.5 if k % 2 == 0 else -0.5), wz + rect.size.y * (0.5 if k < 2 else -0.5))[5] >= BLEND:
				y = 0.0
	return {"rect": rect, "y": y, "front": front, "district": NAMES[kind], "area": area(wx, wz).type, "role": role,
		"seed": hash([seed_, cx, cz, id]), "id": id, "flat": flat, "road": best}

## The `count` relay masts nearest to `near` (generation space): [{id, pos}], nearest first. pos = foot of the mast.
func masts(near: Vector3, count: int) -> Array:
	var mi := floori(near.x / CELL)
	var mj := floori(near.z / CELL)
	var reach := 1 + ceili(sqrt(float(maxi(count, 1))) * 0.5)
	var found: Array = []
	for dj in range(-reach, reach + 1):
		for di in range(-reach, reach + 1):
			var s := _mast_sector(mi + di, mj + dj)
			for lot: Dictionary in lots(s.x, s.y):
				if lot.role == &"mast":
					var c: Vector2 = lot.rect.get_center()
					found.append({"id": hi(mi + di, mj + dj, 403), "pos": Vector3(c.x + s.x * SECTOR, lot.y, c.y + s.y * SECTOR)})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da := Vector2(a.pos.x - near.x, a.pos.z - near.z).length_squared()
		var db := Vector2(b.pos.x - near.x, b.pos.z - near.z).length_squared()
		return da < db if da != db else a.id < b.id)
	return found.slice(0, count)

## Start of a run: on the arterial crossing nearest the origin, looking at the nearest relay mast.
func start() -> Dictionary:
	var x := 120.0
	var z := 120.0
	for i in 4:
		x = _art_at(0, 0, z)
		z = _art_at(1, 0, x)
	var pos := Vector3(x + 3.0, 0.0, z + 3.0)
	pos.y = ground_y(pos.x, pos.z)
	var yaw := 0.0
	var near := masts(pos, 1)
	if not near.is_empty():
		var to: Vector3 = near[0].pos - pos
		yaw = atan2(-to.x, -to.z)
	return {"pos": pos, "yaw": yaw}
