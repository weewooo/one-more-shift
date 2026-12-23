class_name OpenKit
extends RefCounted
## Building blocks for open-world recipes (recipes/README.md has the cheat sheet). Everything is axis-aligned in sector space.
## A "side" is one of the four unit vectors +X, -X, +Z, -Z: the outward normal of a wall of a rect. Rect2 = (x, z, size x, size z).
## Static functions only: safe on worker threads, deterministic (randomness comes from c.rng).

const SIDES: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
const STOREY := 3.4
## Far-field tint per wall material (SectorRecipe.far).
const TINT := {&"brick": Color("956d5d"), &"brick_dark": Color("694f4a"), &"concrete": Color("afbfbc"), &"concrete_dark": Color("788f8e"),
	&"corrugated": Color("788e90"), &"corrugated_rust": Color("806e62"), &"panel_blue": Color("3f6875"), &"panel_green": Color("4f6a5f"),
	&"panel_sand": Color("a18f71"), &"wood": Color("957354"), &"steel": Color("627879"), &"rust": Color("895949")}

# ---- rect helpers ------------------------------------------------------------------------------------------------------------
static func right_of(side: Vector3) -> Vector3:
	return Vector3(-side.z, 0, side.x)

## Length of the rect along the wall on `side`, and its depth behind that wall.
static func span(r: Rect2, side: Vector3) -> float:
	return r.size.y if side.x != 0.0 else r.size.x

static func depth(r: Rect2, side: Vector3) -> float:
	return r.size.x if side.x != 0.0 else r.size.y

## Rect of at most `along` x `deep` metres inside `r`, flush with the `side` edge (after `setback`) and centred along it.
static func front_rect(r: Rect2, side: Vector3, along: float, deep: float, setback := 0.0) -> Rect2:
	var a := minf(along, span(r, side))
	var d := minf(deep, depth(r, side) - setback)
	var c := r.get_center()
	if side.x != 0.0:
		var x0 := r.end.x - setback - d if side.x > 0.0 else r.position.x + setback
		return Rect2(x0, c.y - a * 0.5, d, a)
	var z0 := r.end.y - setback - d if side.z > 0.0 else r.position.y + setback
	return Rect2(c.x - a * 0.5, z0, a, d)

## Point on the wall line of `side`: `t` metres from the min corner along the wall, `out` metres outside the rect.
static func wall_point(r: Rect2, side: Vector3, t: float, out := 0.0, y := 0.0) -> Vector3:
	if side.x != 0.0:
		return Vector3((r.end.x if side.x > 0.0 else r.position.x) + side.x * out, y, r.position.y + t)
	return Vector3(r.position.x + t, y, (r.end.y if side.z > 0.0 else r.position.y) + side.z * out)

static func center3(r: Rect2, y := 0.0) -> Vector3:
	return Vector3(r.get_center().x, y, r.get_center().y)

static func far_box(r: Rect2, y0: float, h: float, mat: StringName) -> Array:
	return [center3(r, y0 + h * 0.5), Vector3(r.size.x, h, r.size.y), TINT.get(mat, Color("808a88"))]

# ---- walls and shells --------------------------------------------------------------------------------------------------------
const WINDOW_W := 2.2
const WINDOW_SILL := 0.9
const WINDOW_TOP := 2.9

## Wall on one side of rect `r` (inside the rect edge), from y0 to y1. doors and windows = centres in metres from the
## min corner. A door is an opening from the floor; a window is a real opening with a breakable pane (sill 0.9 m, 2.2 m
## wide): the player can shoot through it, break it and jump out.
static func wall(c: SectorCanvas, r: Rect2, side: Vector3, y0: float, y1: float, doors: Array, mat: StringName, thick := 0.4,
		open_w := 3.0, open_h := 3.2, wallrun := true, windows: Array = []) -> void:
	var holes: Array = []
	for t: float in doors:
		holes.append([t, open_w, 0.0, minf(open_h, y1 - y0 - 0.3)])
	for t: float in windows:
		holes.append([t, WINDOW_W, WINDOW_SILL, minf(WINDOW_TOP, y1 - y0 - 0.3)])
	holes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var length := span(r, side)
	var lo := 0.0 if side.x != 0.0 else thick       # the X walls own the corners
	var hi := length - lo
	var along := right_of(side).abs()
	var cur := lo
	for hole: Array in holes:
		var a := maxf(float(hole[0]) - float(hole[1]) * 0.5, lo)
		var b := minf(float(hole[0]) + float(hole[1]) * 0.5, hi)
		if a < cur or b - a < 0.6:
			continue
		if a - cur > 0.02:
			c.box(wall_point(r, side, (cur + a) * 0.5, -thick * 0.5, y0), along * (a - cur) + side.abs() * thick + Vector3(0, y1 - y0, 0), mat, wallrun)
		var mid := wall_point(r, side, (a + b) * 0.5, -thick * 0.5, y0)
		var top: float = hole[3]
		c.box(mid + Vector3(0, top, 0), along * (b - a) + side.abs() * thick + Vector3(0, y1 - y0 - top, 0), mat)
		if float(hole[2]) > 0.0:
			c.box(mid, along * (b - a) + side.abs() * thick + Vector3(0, hole[2], 0), mat)
			c.vbox(mid + Vector3(0, hole[2], 0), along * (b - a + 0.1) + side.abs() * (thick + 0.16) + Vector3(0, 0.06, 0), &"concrete")
			c.glass(mid + Vector3(0, (float(hole[2]) + top) * 0.5, 0), along * (b - a) + side.abs() * 0.12 + Vector3(0, top - float(hole[2]), 0))
		else:
			for e: float in [a - 0.09, b + 0.09]:
				c.vbox(wall_point(r, side, e, -thick * 0.5, y0), along * 0.2 + side.abs() * (thick + 0.1) + Vector3(0, top, 0), &"trim")
		cur = b
	if hi - cur > 0.02:
		c.box(wall_point(r, side, (cur + hi) * 0.5, -thick * 0.5, y0), along * (hi - cur) + side.abs() * thick + Vector3(0, y1 - y0, 0), mat, wallrun)

## Window centres for a wall of `length`: every `pitch` metres, clear of the spans in `skip` ([[from, to]]).
static func window_slots(length: float, skip: Array, pitch := 4.4, margin := 2.4) -> Array:
	var out: Array = []
	var n := int((length - 2.0 * margin) / pitch) + 1
	if length < 2.0 * margin + 0.1:
		return out
	var start := (length - (n - 1) * pitch) * 0.5
	for i in n:
		var t := start + i * pitch
		var free := true
		for s: Array in skip:
			if t + WINDOW_W * 0.5 + 0.4 > s[0] and t - WINDOW_W * 0.5 - 0.4 < s[1]:
				free = false
		if free:
			out.append(t)
	return out

## Enterable single-volume building: floor plate, four walls with door openings, flat roof with a parapet.
## opts: h (clear height, 4.4), wall, roof, floor (materials), doors {side: [metres from the min corner along that wall]},
## windows {side: [metres]} (real openings with breakable panes, see window_slots),
## door_w (3.0), door_h (3.2), parapet (0.9, 0 = none), gaps [[side, from, to]] openings in the parapet (stair arrivals),
## light (true: one warm lamp inside).
## Returns {roof_y, inner: Rect2, doors: [{pos, out}]}: door thresholds on the ground and their outward normal.
static func shell(c: SectorCanvas, r: Rect2, y0: float, opts := {}) -> Dictionary:
	var h: float = opts.get("h", 4.4)
	var wall_mat: StringName = opts.get("wall", &"brick")
	var roof_mat: StringName = opts.get("roof", &"roof_gravel")
	var thick := 0.4
	var doors: Dictionary = opts.get("doors", {})
	var out_doors: Array = []
	c.vbox(center3(r, y0), Vector3(r.size.x - 0.1, 0.02, r.size.y - 0.1), opts.get("floor", &"concrete_dark"))
	for side: Vector3 in SIDES:
		var ds: Array = doors.get(side, [])
		wall(c, r, side, y0, y0 + h, ds, wall_mat, thick, opts.get("door_w", 3.0), opts.get("door_h", 3.2), true, (opts.get("windows", {}) as Dictionary).get(side, []))
		for t: float in ds:
			out_doors.append({"pos": wall_point(r, side, t, 0.0, y0), "out": side})
	var roof_y := y0 + h + 0.3
	c.floor_(r.position.x, r.end.x, r.position.y, r.end.y, roof_y, roof_mat, 0.3)
	c.vbox(center3(r, y0 + h - 0.02), Vector3(r.size.x - 0.8, 0.02, r.size.y - 0.8), &"concrete")
	var parapet: float = opts.get("parapet", 0.9)
	if parapet > 0.0:
		_parapet(c, r, roof_y, parapet, opts.get("gaps", []), wall_mat)
	if opts.get("light", true):
		c.light(center3(r, y0 + h - 0.7), maxf(r.size.x, r.size.y) * 0.75 + 4.0, 1.5)
		c.vbox(center3(r, y0 + h - 0.16), Vector3(1.2, 0.1, 0.3), &"lamp_warm")
	return {"roof_y": roof_y, "inner": r.grow(-thick), "doors": out_doors}

static func _parapet(c: SectorCanvas, r: Rect2, y: float, h: float, gaps: Array, mat: StringName) -> void:
	for side: Vector3 in SIDES:
		var length := span(r, side)
		var cuts: Array = []
		for g: Array in gaps:
			if g[0] == side:
				cuts.append([float(g[1]), float(g[2])])
		cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var cur := 0.0
		cuts.append([length, length])
		for cut: Array in cuts:
			if cut[0] - cur > 0.05:
				var a := wall_point(r, side, cur, -0.15, y)
				var b := wall_point(r, side, cut[0], -0.15, y)
				var size := Vector3(absf(b.x - a.x) + 0.3, h, absf(b.z - a.z) + 0.3)
				c.box((a + b) * 0.5, size, mat)
				c.vbox((a + b) * 0.5 + Vector3(0, h, 0), Vector3(size.x + 0.1, 0.07, size.z + 0.1), &"concrete")
			cur = cut[1]

## Straight exterior steel stair along the wall on `side` of rect r, outside it, from the ground (y0) to the roof (y1).
## Climbs from `from` metres (measured from the min corner) in direction `dir` (+1 / -1 along the wall). Run = rise * 1.7.
## Leaves a 1.7 m landing at the top; returns the parapet gap [side, from, to] to pass to shell() / block().
## Needs width + 0.3 m of free lot outside the wall.
static func roof_stair(c: SectorCanvas, r: Rect2, side: Vector3, y0: float, y1: float, from: float, dir := 1.0, width := 1.5) -> Array:
	var run := (y1 - y0) * 1.7
	var off := width * 0.5 + 0.05
	var a := wall_point(r, side, from, off, y0)
	var b := wall_point(r, side, from + dir * run, off, y1)
	c.stairs(a, b, width, &"steel")
	var l0 := from + dir * run
	var l1 := l0 + dir * 1.7
	_deck(c, wall_point(r, side, minf(l0, l1), 0.0, y1), wall_point(r, side, maxf(l0, l1), width + 0.1, y1), side)
	return [side, minf(l0, l1) + 0.1, maxf(l0, l1) - 0.1]

## Steel landing between two corner points (y = top), with a rail on the edge away from the wall.
static func _deck(c: SectorCanvas, p0: Vector3, p1: Vector3, side: Vector3) -> void:
	var x0 := minf(p0.x, p1.x)
	var x1 := maxf(p0.x, p1.x)
	var z0 := minf(p0.z, p1.z)
	var z1 := maxf(p0.z, p1.z)
	c.floor_(x0, x1, z0, z1, p0.y, &"steel", 0.12)
	var y := p0.y
	if side.x != 0.0:
		var x := x1 if side.x > 0.0 else x0
		c.railing(Vector3(x, y, z0), Vector3(x, y, z1))
		c.vbar(Vector3(x, y - 0.12, z0 + 0.1), Vector3(x - side.x * (x1 - x0), y - 1.3, z0 + 0.1), 0.08, &"trim")
		c.vbar(Vector3(x, y - 0.12, z1 - 0.1), Vector3(x - side.x * (x1 - x0), y - 1.3, z1 - 0.1), 0.08, &"trim")
	else:
		var z := z1 if side.z > 0.0 else z0
		c.railing(Vector3(x0, y, z), Vector3(x1, y, z))
		c.vbar(Vector3(x0 + 0.1, y - 0.12, z), Vector3(x0 + 0.1, y - 1.3, z - side.z * (z1 - z0)), 0.08, &"trim")
		c.vbar(Vector3(x1 - 0.1, y - 0.12, z), Vector3(x1 - 0.1, y - 1.3, z - side.z * (z1 - z0)), 0.08, &"trim")

const ESCAPE_LEN := 9.4        ## wall length a fire escape occupies
const ESCAPE_OUT := 2.8        ## and how far it stands out from the wall

## Zig-zag fire escape on the wall `side` of rect r from the ground to y1: one flight per storey, two lanes side by side
## (so no flight hangs over the one below), landings at both ends. Occupies the wall from `from` to `from + ESCAPE_LEN`
## and ESCAPE_OUT outside it. Returns the parapet gap [side, from, to].
static func fire_escape(c: SectorCanvas, r: Rect2, side: Vector3, y0: float, y1: float, from: float, width := 1.25) -> Array:
	var flights := maxi(1, roundi((y1 - y0) / STOREY))
	var rise := (y1 - y0) / flights
	var land := 1.7
	var run := ESCAPE_LEN - 2.0 * land
	var lo := from + land
	var hi := lo + run
	var gap: Array = []
	for f in flights:
		var up := f % 2 == 0
		var off := width * 0.5 + 0.08 if up else width * 1.5 + 0.16
		var ya := y0 + rise * f
		var yb := ya + rise
		c.stairs(wall_point(r, side, lo if up else hi, off, ya), wall_point(r, side, hi if up else lo, off, yb), width, &"steel")
		var d0 := hi if up else from
		_deck(c, wall_point(r, side, d0, 0.0, yb), wall_point(r, side, d0 + land, width * 2.0 + 0.24, yb), side)
		gap = [side, d0 + 0.1, d0 + land - 0.1]
	for t: float in [from + 0.1, from + ESCAPE_LEN - 0.1]:
		c.vbar(wall_point(r, side, t, width * 2.0 + 0.2, y0), wall_point(r, side, t, width * 2.0 + 0.2, y1), 0.09, &"trim")
	return gap

## Rect grown (m > 0) or shrunk (m < 0) on one side only.
static func grow_side(r: Rect2, side: Vector3, m: float) -> Rect2:
	if side.x > 0.0:
		return Rect2(r.position.x, r.position.y, r.size.x + m, r.size.y)
	if side.x < 0.0:
		return Rect2(r.position.x - m, r.position.y, r.size.x + m, r.size.y)
	if side.z > 0.0:
		return Rect2(r.position.x, r.position.y, r.size.x, r.size.y + m)
	return Rect2(r.position.x, r.position.y - m, r.size.x, r.size.y + m)

## Deterministic parameters for build() and far(): a private generator seeded from the lot.
static func lot_rng(lot: Dictionary) -> RandomNumberGenerator:
	var g := RandomNumberGenerator.new()
	g.seed = hash([lot.seed, 4441])
	return g

## Facade windows on the wall `side` of rect r: `rows` = heights of the window centres above y0. Visual only.
## Leaves `margin` at both ends and skips the spans in `skip` ([[from, to]] along the wall: doors, stairs).
static func windows(c: SectorCanvas, r: Rect2, side: Vector3, y0: float, rows: Array, pitch := 3.2, w := 1.5, h := 1.6, margin := 1.6, skip := []) -> void:
	var length := span(r, side)
	var n := int((length - 2.0 * margin) / pitch)
	if n < 1:
		return
	var start := (length - (n - 1) * pitch) * 0.5
	var along := right_of(side).abs()
	for i in n:
		var t := start + i * pitch
		var blocked := false
		for s: Array in skip:
			if t + w * 0.5 > s[0] and t - w * 0.5 < s[1]:
				blocked = true
		if blocked:
			continue
		for k in rows.size():
			var p := wall_point(r, side, t, 0.0, y0 + float(rows[k]))
			var lit := (i * 7 + k * 3 + int(r.position.x) + int(r.position.y)) % 6 == 0
			c.vboxc(p + side * 0.03, along * (w + 0.24) + Vector3(0, h + 0.24, 0) + side.abs() * 0.08, &"concrete")
			c.vboxc(p + side * 0.06, along * w + Vector3(0, h, 0) + side.abs() * 0.08, &"lamp_dim" if lit else &"glass_dark")
			c.vboxc(p + side * 0.09, along * 0.06 + Vector3(0, h, 0) + side.abs() * 0.05, &"steel")

## Multi-storey block: enterable ground floor (shell), solid upper storeys with windows, flat roof with parapet.
## opts: floors (total storeys, 3), wall, base (ground floor material), doors {side: [metres]}, escape [side, from]
## (fire escape to the roof, strongly recommended: the way up), plus the shell options.
## Returns {roof_y, inner, doors, gap}.
static func block(c: SectorCanvas, r: Rect2, y0: float, opts := {}) -> Dictionary:
	var floors: int = opts.get("floors", 3)
	var wall_mat: StringName = opts.get("wall", &"brick")
	var ground_h := 4.2
	var top := y0 + ground_h + 0.3 + (floors - 1) * STOREY
	var gaps: Array = []
	var skip := {}
	if opts.has("escape"):
		var e: Array = opts.escape
		gaps.append(fire_escape(c, r, e[0], y0, top, e[1]))
		skip[e[0]] = [[float(e[1]) - 0.3, float(e[1]) + ESCAPE_LEN + 0.3]]
	var g := opts.duplicate()
	g["h"] = ground_h
	g["wall"] = opts.get("base", wall_mat)
	g["parapet"] = 0.0 if floors > 1 else opts.get("parapet", 0.9)
	g["gaps"] = gaps
	var doors: Dictionary = opts.get("doors", {})
	var panes := {}
	for side: Vector3 in SIDES:
		var blocked: Array = (skip.get(side, []) as Array).duplicate()
		for t: float in doors.get(side, []):
			blocked.append([t - 2.0, t + 2.0])
		panes[side] = window_slots(span(r, side), blocked)
	g["windows"] = panes
	var out := shell(c, r, y0, g)
	if floors > 1:
		c.box(center3(r, y0 + ground_h + 0.3), Vector3(r.size.x, top - 0.3 - (y0 + ground_h + 0.3), r.size.y), wall_mat, true)
		c.floor_(r.position.x, r.end.x, r.position.y, r.end.y, top, opts.get("roof", &"roof_gravel"), 0.3)
		_parapet(c, r, top, opts.get("parapet", 0.9), gaps, wall_mat)
		c.vbox(center3(r, y0 + ground_h + 0.3), Vector3(r.size.x + 0.24, 0.22, r.size.y + 0.24), &"concrete")
	var rows: Array = []
	for f in range(1, floors):
		rows.append(ground_h + 0.3 + (f - 0.5) * STOREY)
	if not rows.is_empty():
		for side: Vector3 in SIDES:
			windows(c, r, side, y0, rows, 3.2, 1.5, 1.6, 1.6, skip.get(side, []))
	out["roof_y"] = top
	out["gap"] = gaps
	return out

# ---- roof and yard dressing --------------------------------------------------------------------------------------------------
## AC units, vents, a tank or an antenna on a roof. Units are low cover (collision), the rest is visual.
static func roof_dress(c: SectorCanvas, r: Rect2, y: float, amount := 4) -> void:
	var inner := r.grow(-2.2)
	if inner.size.x < 2.0 or inner.size.y < 2.0:
		return
	for i in amount:
		var p := Vector3(c.rng.randf_range(inner.position.x, inner.end.x), y, c.rng.randf_range(inner.position.y, inner.end.y))
		match c.rng.randi() % 5:
			0, 1:
				c.cover_col(p, Vector3(1.7, 1.2, 1.15))
				ChunkDress.ac_unit(c, p)
			2:
				ChunkDress.vent_stack(c, p, c.rng.randf_range(1.1, 1.9))
			3:
				c.cover_col(p, Vector3(2.6, 1.0, 2.6))
				ChunkDress.water_tank(c, p, 1.3, 2.1)
			_:
				ChunkDress.antenna(c, p, c.rng.randf_range(4.0, 6.5))

## Shipping container as cover and platform (2.44 x 2.59 x 6.06 m, or 12.2 m long). color: blue, green, grey, red, rust.
static func container(c: SectorCanvas, base: Vector3, along_x: bool, color := "rust", long := false) -> void:
	var id := StringName("container_%s_%s" % ["40ft" if long else "20ft", color])
	var def := PropLibrary.get_default().get_def(id)
	if def == null:
		c.cover(base, Vector3(6.06, 2.59, 2.44) if along_x else Vector3(2.44, 2.59, 6.06), &"corrugated_rust")
		return
	var size := def.size
	var model_x := size.x > size.z
	if model_x != along_x:
		c.prop_cover(base, id, Vector3(size.z, size.y, size.x), 0.0, true)
	else:
		c.prop_cover(base, id, size)

## Kit prop (PropLibrary id) at its natural size as cover.
static func kit_cover(c: SectorCanvas, id: StringName, base: Vector3, yaw_quarter := false) -> void:
	var def := PropLibrary.get_default().get_def(id)
	if def == null:
		return
	if yaw_quarter:
		c.prop_cover(base, id, Vector3(def.size.z, def.size.y, def.size.x), 0.0, true)
	else:
		c.prop_cover(base, id, def.size)

## Concrete barrier, 3 m long, as low cover. along_x = long axis.
static func barrier(c: SectorCanvas, base: Vector3, along_x := false) -> void:
	var size := Vector3(3.0, 1.05, 0.6) if along_x else Vector3(0.6, 1.05, 3.0)
	c.cover_col(base, size)
	c.vbox(base, Vector3(size.x, 0.25, size.z), &"concrete")
	c.vbox(base + Vector3(0, 0.25, 0), Vector3(size.x - (0.0 if along_x else 0.2), 0.55, size.z - (0.2 if along_x else 0.0)), &"concrete")
	c.vbox(base + Vector3(0, 0.8, 0), Vector3(size.x - (0.0 if along_x else 0.34), 0.25, size.z - (0.34 if along_x else 0.0)), &"concrete")

## Stack of crates / pallets as cover: 1 to 3 levels of 1.2 m freight cubes.
static func crates(c: SectorCanvas, base: Vector3, cols := 2, rows := 1, levels := 2) -> void:
	c.cover_col(base, Vector3(cols * 1.2, levels * 1.1, rows * 1.2))
	ChunkDress.cargo_block(c, base, cols, rows, levels, c.rng.randi() % 97)

## Paved pad flush with the ground (visual): yards, plazas, parking.
static func pad(c: SectorCanvas, r: Rect2, y: float, mat: StringName) -> void:
	c.vbox(center3(r, y), Vector3(r.size.x, 0.025, r.size.y), mat)

## Roadside and yard pieces of the core dressing: log pile, power pole with hook points, market stall.
static func logs(c: SectorCanvas, p: Vector3, along_x: bool) -> void:
	SectorCanvas.Dress.logs(c, p, along_x)

static func pole(c: SectorCanvas, p: Vector3, across: Vector3) -> void:
	SectorCanvas.Dress.pole(c, p, across)

static func stall(c: SectorCanvas, p: Vector3, along_x: bool, mat: StringName = &"panel_green") -> void:
	SectorCanvas.Dress.stall(c, p, along_x, mat)

## Parked car as cover (4.4 m long, nose along +Z rotated by yaw). mat: car_a, car_b, car_c, trim, paint_white.
static func car(c: SectorCanvas, p: Vector3, yaw: float, mat: StringName = &"car_a") -> void:
	SectorCanvas.Dress.car(c, p, yaw, mat)

## Street lamp (7.6 m pole with collision), arm pointing `toward`.
static func lamp(c: SectorCanvas, base: Vector3, toward: Vector3) -> void:
	SectorCanvas.Dress.lamp(c, base, toward)

## Parked utility van as cover (variant 0..3: plain, service, refrigeration, crew).
static func van(c: SectorCanvas, p: Vector3, yaw: float, variant := 0) -> void:
	SectorCanvas.Dress.SwVehicle.place(c, p, yaw, &"paint_white", variant)

## Concrete planter with shrubs (3.4 x 0.75 x 1.5 m), low cover.
static func planter(c: SectorCanvas, base: Vector3, along_x := true) -> void:
	var size := Vector3(3.4, 0.75, 1.5) if along_x else Vector3(1.5, 0.75, 3.4)
	c.box(base, size, &"concrete")
	c.vbox(base + Vector3(0, 0.75, 0), Vector3(size.x - 0.3, 0.03, size.z - 0.3), &"earth_dark")
	for k in [-1.0, 0.0, 1.0]:
		var o := Vector3(k * 1.0, 0.75, 0) if along_x else Vector3(0, 0.75, k * 1.0)
		c.shrub(base + o, c.rng.randf_range(0.6, 0.85))
