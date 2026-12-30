extends RefCounted
## GP-2.6b dressing helpers for loading dock, corridor elbow, stairwell (visual only, merged into the chunk meshes).
## Wall helpers work on both axes: zwall = true -> wall plane z = face (runs along x), false -> plane x = face (runs along z).
## inward = +1/-1: direction from the wall face into the room. a0..a1 = extent along the wall.

static func _p(zwall: bool, face: float, off: float, t: float, y: float) -> Vector3:
	return Vector3(t, y, face + off) if zwall else Vector3(face + off, y, t)

static func _sz(zwall: bool, depth: float, h: float, len: float) -> Vector3:
	return Vector3(len, h, depth) if zwall else Vector3(depth, h, len)

## Wall extent minus door gaps (gaps = [Vector2(center, width)]).
static func _segs(a0: float, a1: float, gaps: Array) -> Array:
	var gs := gaps.duplicate()
	gs.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x - p.y * 0.5 < q.x - q.y * 0.5)
	var out := []
	var cur := a0
	for g: Vector2 in gs:
		var l := g.x - g.y * 0.5
		if l > cur + 0.05:
			out.append(Vector2(cur, minf(l, a1)))
		cur = maxf(cur, g.x + g.y * 0.5)
	if cur < a1 - 0.05:
		out.append(Vector2(cur, a1))
	return out

static func _in_gap(t: float, gaps: Array, pad: float) -> bool:
	for g: Vector2 in gaps:
		if absf(t - g.x) < g.y * 0.5 + pad:
			return true
	return false

## Baseboard, dado + cap rail, crown, pilasters with plates, grime. Splits around door gaps.
static func wall(c: ChunkBase, zwall: bool, face: float, inward: float, a0: float, a1: float, y0: float, y1: float, dado: StringName,
		dado_h := 1.15, step := 3.2, gaps := [], pil: StringName = &"trim", grime := true, crown := true) -> void:
	var s := inward
	gaps = gaps.duplicate()
	for o: Array in c.door_marks:                  # never across the opening of a door in this wall, frame included
		var at: Vector3 = o[0]
		if o[1] == zwall and absf((at.z if zwall else at.x) - face) < 0.6 and at.y > y0 - 0.3 and at.y < y0 + dado_h:
			gaps.append(Vector2(at.x if zwall else at.z, o[2] + 0.44))
	for seg: Vector2 in _segs(a0, a1, gaps):
		var l := seg.y - seg.x
		var tc := (seg.x + seg.y) * 0.5
		c.vboxc(_p(zwall, face, s * 0.05, tc, y0 + 0.09), _sz(zwall, 0.10, 0.18, l), &"trim")
		c.vboxc(_p(zwall, face, s * 0.025, tc, y0 + dado_h * 0.5), _sz(zwall, 0.05, dado_h, l), dado)
		c.vboxc(_p(zwall, face, s * 0.06, tc, y0 + dado_h + 0.03), _sz(zwall, 0.12, 0.06, l), &"trim_light")
		if crown:
			c.vboxc(_p(zwall, face, s * 0.07, tc, y1 - 0.09), _sz(zwall, 0.14, 0.18, l), &"trim")
	var n := maxi(1, int(absf(a1 - a0) / step))
	for i in n + 1:
		var t := lerpf(a0, a1, float(i) / n)
		t = clampf(t, minf(a0, a1) + 0.2, maxf(a0, a1) - 0.2)
		if _in_gap(t, gaps, 0.3):
			continue
		c.vboxc(_p(zwall, face, s * 0.09, t, (y0 + y1) * 0.5), _sz(zwall, 0.18, y1 - y0, 0.3), pil)
		c.vboxc(_p(zwall, face, s * 0.12, t, y0 + 0.07), _sz(zwall, 0.24, 0.14, 0.42), &"trim_light")
		if crown:
			c.vboxc(_p(zwall, face, s * 0.12, t, y1 - 0.25), _sz(zwall, 0.24, 0.1, 0.4), &"trim_light")
	if grime:
		var lo := minf(a0, a1)
		var span := absf(a1 - a0)
		var m := maxi(2, int(span / 2.4))
		for i in m:
			var t := lo + (i + 0.5) * span / m
			if _in_gap(t, gaps, 0.6):
				continue
			var h1 := ChunkDress._h(t, face)
			var gh := 1.2 + h1 * (y1 - y0 - 2.0)
			ChunkDress._patch(c, _p(zwall, face, s * 0.011, t + 0.4, y1 - gh * 0.5 - 0.2), _sz(zwall, 0.004, gh, 0.2 + ChunkDress._h(t, 3.0) * 0.4))
			ChunkDress._patch(c, _p(zwall, face, s * 0.011, t, y0 + 0.5 + ChunkDress._h(t, 5.0) * 0.4), _sz(zwall, 0.004, 0.9 + ChunkDress._h(t, 7.0) * 0.8, 0.9 + ChunkDress._h(t, 2.0) * 1.2))

## Door frame on any wall: header, jamb strips with hazard bands, optional exit sign. t = door centre along the wall.
static func door(c: ChunkBase, zwall: bool, face: float, inward: float, t: float, y0: float, w: float, h: float, sign_lit := true) -> void:
	var s := inward
	c.vboxc(_p(zwall, face, s * 0.05, t, y0 + h + 0.12), _sz(zwall, 0.1, 0.24, w + 0.7), &"trim")
	for sx in [-1.0, 1.0]:
		var tt: float = t + sx * (w * 0.5 + 0.3)
		c.vboxc(_p(zwall, face, s * 0.05, tt, y0 + h * 0.5), _sz(zwall, 0.1, h, 0.16), &"trim")
		for k in int(h / 0.5):
			c.vboxc(_p(zwall, face, s * 0.105, tt, y0 + 0.25 + k * 0.5), _sz(zwall, 0.012, 0.22, 0.17), &"paint_yellow" if k % 2 == 0 else &"cable")
	if sign_lit and not c.is_way_in(_p(zwall, face, 0.0, t, y0)):
		c.vboxc(_p(zwall, face, s * 0.05, t, y0 + h + 0.42), _sz(zwall, 0.1, 0.17, 0.5), &"trim")
		c.vboxc(_p(zwall, face, s * 0.105, t, y0 + h + 0.42), _sz(zwall, 0.012, 0.1, 0.42), &"lamp_green")

## Beam along z at x (I-section), underside at y_top - depth ... y_top.
static func beam_z(c: ChunkBase, x: float, z0: float, z1: float, y_top: float, depth := 0.3, flange := 0.22, mat: StringName = &"trim") -> void:
	var zc := (z0 + z1) * 0.5
	c.vboxc(Vector3(x, y_top - depth * 0.5, zc), Vector3(0.05, depth, absf(z1 - z0)), mat)
	for yy in [y_top - depth + 0.02, y_top - 0.02]:
		c.vboxc(Vector3(x, yy, zc), Vector3(flange, 0.04, absf(z1 - z0)), mat)

## Pipe along a wall, axis along x (wall plane z = face). Brackets reach the wall.
static func wall_pipe_x(c: ChunkBase, face: float, inward: float, y: float, x0: float, x1: float, r: float, mat: StringName, off := 0.16) -> void:
	var z := face + inward * (off + r)
	c.vpipe(Vector3(x0, y, z), Vector3(x1, y, z), r, mat, 8)
	var n := maxi(1, int(absf(x1 - x0) / 1.8))
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		c.vbar(Vector3(x, y, face), Vector3(x, y, z), 0.035, &"trim")
		c.vboxc(Vector3(x, y, z), Vector3(r * 2.0 + 0.05, r * 2.0 + 0.05, 0.05), &"trim_light")

## Right-angle pipe joint (short sleeve + collar) where two wall pipes meet.
static func pipe_joint(c: ChunkBase, p: Vector3, r: float, mat: StringName) -> void:
	c.vcyl(p - Vector3(0, r * 1.2, 0), r * 1.25, r * 2.4, mat, 10)
	c.vcyl(p - Vector3(0, r * 1.3, 0), r * 1.4, r * 0.3, &"steel", 10)

## Suspended lamp: chain from the ceiling, steel shade, bulb. p = bulb centre.
static func pendant(c: ChunkBase, p: Vector3, y_ceil: float, mat: StringName = &"lamp_warm") -> void:
	c.vbar(Vector3(p.x - 0.04, y_ceil, p.z), Vector3(p.x - 0.04, p.y + 0.33, p.z), 0.02, &"steel")
	c.vbar(Vector3(p.x + 0.04, y_ceil, p.z), Vector3(p.x + 0.04, p.y + 0.33, p.z), 0.02, &"steel")
	c.vboxc(Vector3(p.x, y_ceil - 0.03, p.z), Vector3(0.3, 0.06, 0.3), &"trim")
	c.vcyl(Vector3(p.x, p.y + 0.02, p.z), 0.4, 0.34, &"steel", 14, Basis.IDENTITY, 0.1)
	c.vcyl(Vector3(p.x, p.y - 0.14, p.z), 0.11, 0.2, mat, 10)

## Flush strip light in a steel housing on the ceiling (underside y). along_x: strip runs along x else along z.
static func strip(c: ChunkBase, ctr: Vector3, len: float, along_x: bool, mat: StringName = &"lamp_white") -> void:
	var sz := Vector3(len, 0.08, 0.26) if along_x else Vector3(0.26, 0.08, len)
	c.vboxc(ctr + Vector3(0, 0.055, 0), sz + Vector3(0.06, 0.03, 0.06), &"trim")
	c.vboxc(ctr - Vector3(0, 0.002, 0), Vector3(sz.x - 0.08, 0.05, sz.z - 0.08) if along_x else Vector3(sz.x - 0.08, 0.05, sz.z - 0.08), mat)

## Wall-mounted cage lamp: back plate, arm, lamp. wall point p (on the wall face), n = unit normal into the room (axis aligned).
static func wall_lamp(c: ChunkBase, p: Vector3, n: Vector3, mat: StringName = &"lamp_warm") -> void:
	var yaw := 0.0 if absf(n.x) > 0.5 else PI * 0.5
	c.vboxc(p + n * 0.03, Vector3(0.05, 0.34, 0.2) if absf(n.x) > 0.5 else Vector3(0.2, 0.34, 0.05), &"trim")
	c.vbar(p + n * 0.05, p + n * 0.28 + Vector3(0, 0.1, 0), 0.03, &"steel")
	ChunkDress.cage_light(c, p + n * 0.34 + Vector3(0, 0.06, 0), yaw if absf(n.x) > 0.5 else 0.0, mat)
	c.vboxc(p + n * 0.34 + Vector3(0, -0.045, 0), Vector3(0.08, 0.1, 0.08), &"steel")

## Red fire extinguisher on a wall bracket with sign.
static func extinguisher(c: ChunkBase, zwall: bool, face: float, inward: float, t: float, y := 1.0) -> void:
	var s := inward
	c.vboxc(_p(zwall, face, s * 0.02, t, y + 0.9), _sz(zwall, 0.03, 0.3, 0.3), &"paint_red")
	c.vboxc(_p(zwall, face, s * 0.025, t, y + 0.9), _sz(zwall, 0.012, 0.24, 0.24), &"paint_white")
	c.vcyl(_p(zwall, face, s * 0.14, t, y), 0.075, 0.5, &"paint_red", 10)
	c.vcyl(_p(zwall, face, s * 0.14, t, y + 0.5), 0.03, 0.1, &"steel", 8)
	c.vboxc(_p(zwall, face, s * 0.075, t, y + 0.4), _sz(zwall, 0.16, 0.04, 0.2), &"trim")      # reaches the wall

## Wall panel box (electrical / junction): dark front, lit indicator, conduit stub up.
static func junction_box(c: ChunkBase, zwall: bool, face: float, inward: float, t: float, y: float, w := 0.5, h := 0.7, mat: StringName = &"steel_light") -> void:
	var s := inward
	c.vboxc(_p(zwall, face, s * 0.08, t, y + h * 0.5), _sz(zwall, 0.16, h, w), mat)
	c.vboxc(_p(zwall, face, s * 0.165, t, y + h * 0.5), _sz(zwall, 0.012, h - 0.12, w - 0.12), &"trim")
	c.vboxc(_p(zwall, face, s * 0.172, t - w * 0.25, y + h * 0.78), _sz(zwall, 0.012, 0.05, 0.05), &"lamp_green")
	c.vboxc(_p(zwall, face, s * 0.172, t - w * 0.1, y + h * 0.78), _sz(zwall, 0.012, 0.05, 0.05), &"lamp_red")
	c.vpipe(_p(zwall, face, s * 0.1, t + w * 0.25, y + h), _p(zwall, face, s * 0.1, t + w * 0.25, y + h + 1.2), 0.025, &"steel_light", 6)

static func wheel(c: ChunkBase, ctr: Vector3, r: float, w: float) -> void:
	var b := Basis(Vector3(0, 0, 1), PI * 0.5)
	c.vcyl(ctr - b * Vector3(0, w * 0.5, 0), r, w, &"cable", 14, b)
	c.vcyl(ctr - b * Vector3(0, w * 0.5 + 0.015, 0), r * 0.55, w + 0.03, &"steel_light", 12, b)
	c.vcyl(ctr - b * Vector3(0, w * 0.5 + 0.03, 0), r * 0.22, w + 0.06, &"steel", 8, b)

## Semi trailer drawn inside the cover box (base = bottom centre, size = collision box, rear at -z).
static func trailer(c: ChunkBase, base: Vector3, size: Vector3, mat: StringName = &"panel_sand") -> void:
	var hw := size.x * 0.5
	var hl := size.z * 0.5
	var y0 := 0.78
	c.vboxc(base + Vector3(0, (y0 + size.y) * 0.5, 0), Vector3(size.x, size.y - y0, size.z), mat)
	# chassis rails, cross members, floor edge
	c.vboxc(base + Vector3(0, y0 - 0.12, 0), Vector3(size.x - 0.5, 0.24, size.z - 0.4), &"trim")
	c.vboxc(base + Vector3(0, y0 - 0.02, 0), Vector3(size.x + 0.04, 0.08, size.z + 0.04), &"steel")
	c.vboxc(base + Vector3(0, size.y - 0.04, 0), Vector3(size.x + 0.04, 0.08, size.z + 0.04), &"steel")
	var n := int(size.z / 1.0)
	for sx in [-1.0, 1.0]:
		for i in n + 1:
			var z := -hl + 0.15 + (size.z - 0.3) * float(i) / n
			c.vboxc(base + Vector3(sx * (hw + 0.02), (y0 + size.y) * 0.5, z), Vector3(0.05, size.y - y0, 0.09), &"steel_light")
		# side marker strip, grime streaks under the roof edge
		c.vboxc(base + Vector3(sx * (hw + 0.02), y0 + 0.28, 0), Vector3(0.02, 0.1, size.z - 0.5), &"paint_red" if sx > 0 else &"paint_white")
		for i in 3:
			ChunkDress._patch(c, base + Vector3(sx * (hw + 0.012), size.y - 0.55 - i * 0.1, -hl + 1.6 + i * 2.2), Vector3(0.004, 0.9, 1.0 + 0.5 * i), &"grime")
	# rear doors, locking bars, bumper, tail lights
	var zr := -hl - 0.02
	c.vboxc(base + Vector3(0, (y0 + size.y) * 0.5, zr), Vector3(size.x - 0.1, size.y - y0 - 0.1, 0.04), &"steel_light")
	c.vboxc(base + Vector3(0, (y0 + size.y) * 0.5, zr - 0.03), Vector3(0.05, size.y - y0 - 0.1, 0.03), &"trim")
	for sx in [-0.5, 0.5]:
		c.vbar(base + Vector3(sx * hw, y0 + 0.2, zr - 0.05), base + Vector3(sx * hw, size.y - 0.2, zr - 0.05), 0.04, &"steel")
	c.vboxc(base + Vector3(0, 0.62, zr - 0.12), Vector3(size.x - 0.2, 0.14, 0.1), &"trim_light")
	for sx in [-0.55, 0.55]:
		c.vbar(base + Vector3(sx * hw, 0.62, zr - 0.1), base + Vector3(sx * hw, 0.62, -hl + 0.45), 0.08, &"trim")
	for sx in [-1.0, 1.0]:
		c.vboxc(base + Vector3(sx * (hw - 0.2), 1.1, zr - 0.04), Vector3(0.18, 0.28, 0.04), &"lamp_red")
	# landing legs (front) and tandem axle at the rear
	for sx in [-1.0, 1.0]:
		c.vbar(base + Vector3(sx * (hw - 0.35), 0.1, hl - 2.2), base + Vector3(sx * (hw - 0.35), y0 - 0.1, hl - 2.2), 0.1, &"steel")
		c.vboxc(base + Vector3(sx * (hw - 0.35), 0.05, hl - 2.2), Vector3(0.32, 0.1, 0.32), &"trim")
		for z in [-hl + 1.1, -hl + 2.45]:
			wheel(c, base + Vector3(sx * (hw - 0.12), 0.5, z), 0.5, 0.3)
		c.boxc(base + Vector3(sx * (hw - 0.12), 1.02, -hl + 1.78), Vector3(0.38, 0.06, 2.4), &"steel")
	for z in [-hl + 1.1, -hl + 2.45]:                                  # axles from wheel to wheel
		c.vboxc(base + Vector3(0, 0.5, z), Vector3(size.x - 0.3, 0.14, 0.14), &"trim")

## Truck cab inside its cover box (base = bottom centre, size = collision box, windscreen toward +z).
static func cab(c: ChunkBase, base: Vector3, size: Vector3, mat: StringName = &"paint_blue") -> void:
	var hw := size.x * 0.5
	var hl := size.z * 0.5
	var y0 := 0.55
	c.vboxc(base + Vector3(0, (y0 + size.y) * 0.5, 0), size - Vector3(0, y0, 0), mat)
	c.vboxc(base + Vector3(0, 0.45, 0), Vector3(size.x - 0.3, 0.35, size.z - 0.2), &"trim")
	# windscreen + side windows + roof visor
	c.vboxc(base + Vector3(0, size.y - 0.7, hl + 0.005), Vector3(size.x - 0.3, 0.9, 0.04), &"glass_dark")
	c.vboxc(base + Vector3(0, size.y - 0.7, hl + 0.025), Vector3(0.05, 0.9, 0.03), &"trim")
	for sx in [-1.0, 1.0]:
		c.vboxc(base + Vector3(sx * (hw + 0.005), size.y - 0.72, 0.15), Vector3(0.04, 0.78, size.z - 0.7), &"glass_dark")
		c.vboxc(base + Vector3(sx * (hw + 0.01), 1.0, 0.0), Vector3(0.03, 0.05, size.z - 0.3), &"trim_light")
		c.vbar(base + Vector3(sx * (hw + 0.01), size.y - 1.15, hl - 0.25), base + Vector3(sx * (hw + 0.4), size.y - 0.8, hl - 0.25), 0.04, &"steel")
		c.vboxc(base + Vector3(sx * (hw + 0.4), size.y - 0.95, hl - 0.25), Vector3(0.06, 0.34, 0.16), &"trim")
		wheel(c, base + Vector3(sx * (hw - 0.05), 0.5, 0.35), 0.52, 0.32)
	c.vboxc(base + Vector3(0, size.y + 0.04, 0.0), Vector3(size.x + 0.06, 0.08, size.z + 0.06), &"steel")
	c.vboxc(base + Vector3(0, size.y + 0.1, hl - 0.05), Vector3(size.x - 0.4, 0.14, 0.3), mat)
	# grille + head lights + bumper
	c.vboxc(base + Vector3(0, 0.95, hl + 0.01), Vector3(size.x - 0.9, 0.8, 0.03), &"cable")
	for i in 5:
		c.vboxc(base + Vector3(0, 0.66 + i * 0.15, hl + 0.035), Vector3(size.x - 0.95, 0.04, 0.02), &"steel")
	for sx in [-1.0, 1.0]:
		c.vboxc(base + Vector3(sx * (hw - 0.3), 0.85, hl + 0.02), Vector3(0.3, 0.2, 0.04), &"lamp_white")
	c.vboxc(base + Vector3(0, 0.38, hl - 0.01), Vector3(size.x + 0.1, 0.22, 0.26), &"steel")
	c.vcyl(base + Vector3(hw - 0.2, size.y + 0.0, -hl + 0.1), 0.06, 0.9, &"steel", 8)
	ChunkDress._patch(c, base + Vector3(0, 1.3, hl + 0.026), Vector3(size.x * 0.5, 0.5, 0.004), &"grime")

## Mixed cargo stack inside a steel racking frame (blue uprights, orange beams): reads as a loaded bay, not a block.
static func rack_stack(c: ChunkBase, base: Vector3, cols: int, rows: int, levels: int, seed_: int, cw: float, cd: float, ch: float) -> void:
	ChunkDress.cargo_block(c, base, cols, rows, levels, seed_, cw, cd, ch)
	var w := cols * cw
	var d := rows * cd
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			c.vboxc(base + Vector3(sx * (w * 0.5 + 0.03), levels * ch * 0.5, sz * (d * 0.5 + 0.03)), Vector3(0.09, levels * ch, 0.09), &"paint_blue")
	for lv in levels + 1:
		var y := lv * ch + 0.02
		for sz in [-1.0, 1.0]:
			c.vboxc(base + Vector3(0, y, sz * (d * 0.5 + 0.03)), Vector3(w + 0.12, 0.11, 0.07), &"paint_yellow")

## Overhead / jib crane post: base plate, gussets, bracing, trolley with hoist chain and hook.
static func gantry(c: ChunkBase, post: Vector3, beam_x0: float, beam_x1: float, y_beam: float) -> void:
	c.vboxc(post + Vector3(0, 0.05, 0), Vector3(1.1, 0.1, 1.1), &"trim_light")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			c.vboxc(post + Vector3(sx * 0.4, 0.13, sz * 0.4), Vector3(0.07, 0.07, 0.07), &"steel")
	for sz in [-1.0, 1.0]:
		c.vbar(post + Vector3(0, 0.1, sz * 0.2), post + Vector3(0, 1.3, sz * 0.2), 0.06, &"steel")
	# knee braces between post and beam
	var dir := signf(beam_x0 - post.x)
	c.vbar(Vector3(post.x, y_beam - 1.6, post.z), Vector3(post.x + dir * 1.6, y_beam - 0.25, post.z), 0.12, &"trim")
	c.vboxc(Vector3(post.x + dir * 0.05, y_beam - 0.05, post.z), Vector3(0.6, 0.12, 0.9), &"trim_light")
	for i in 3:
		c.vboxc(Vector3(post.x, 2.0 + i * 2.6, post.z), Vector3(0.5, 0.06, 0.5), &"trim_light")
	# beam: lower flange rail + trolley
	var xm := lerpf(beam_x0, beam_x1, 0.45)
	c.boxc(Vector3((beam_x0 + beam_x1) * 0.5, y_beam - 0.3, post.z), Vector3(absf(beam_x1 - beam_x0), 0.08, 0.4), &"trim_light")
	c.vboxc(Vector3(xm, y_beam - 0.45, post.z), Vector3(0.7, 0.3, 0.5), &"paint_yellow")
	c.vbar(Vector3(xm, y_beam - 0.6, post.z), Vector3(xm, y_beam - 3.0, post.z), 0.04, &"cable")
	c.vboxc(Vector3(xm, y_beam - 3.1, post.z), Vector3(0.2, 0.22, 0.14), &"steel")
	c.vbar(Vector3(xm, y_beam - 3.2, post.z), Vector3(xm + 0.1, y_beam - 3.5, post.z), 0.05, &"steel")
