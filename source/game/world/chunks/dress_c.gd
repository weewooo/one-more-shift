extends RefCounted
## GP-2.6c dressing kit for rooftop + street chunks (visual only: merges into the chunk's material meshes through ChunkBase.v*
## helpers and ChunkDress.kit; no collision, no nav, no markers, so seedcheck/floor-hole data stay identical).
## Rule: every piece sits on a surface that exists (deck, parapet, facade plane, existing cover box) or is clipped inside a
## collision box that already exists. Facade pieces use a frame: n = outward normal of the wall (+-X or +Z), `face` = plane
## coordinate (x for X walls, z for Z walls), `w` = coordinate along the wall (z for X walls, x for Z walls).
const CD := preload("res://game/world/chunks/chunk_dress.gd")

static func _r(a: float, b := 0.0) -> float:
	return CD._h(a, b)

static func _frame(n: Vector3) -> Basis:
	return Basis(n, Vector3.UP, n.cross(Vector3.UP))

static func _p(n: Vector3, face: float, d: float, y: float, w: float) -> Vector3:
	if absf(n.x) > 0.5:
		return Vector3(face + n.x * d, y, w)
	return Vector3(w, y, face + n.z * d)

## Box on a facade: centre `d` m out of the plane, y centre, w along; size = (depth, height, along).
static func fbox(c: ChunkBase, n: Vector3, face: float, d: float, y: float, w: float, sz: Vector3, mat: StringName) -> void:
	c.vboxc(_p(n, face, d, y, w), sz, mat, _frame(n))

# ==================================================================================================================
# ROOFS
# ==================================================================================================================

## Extend the city across the distant horizon. Keep each block in its own group so
## skyline_avoid can hide it when the generator places a route through that volume.
static func horizon(c: ChunkBase) -> void:
	var y0: float = c._sky.ground_y
	var seed_ := c.bounds.size.z
	for k in range(-3, 4):
		var x := k * 23.0
		var z := c.bounds.position.z - 92.0 - 42.0 * _r(k, seed_)
		var top := 8.0 + 26.0 * _r(seed_, k)
		var width := 18.0 + 8.0 * _r(k, 7.0)
		var group := [[Vector3(x, (top + y0) * 0.5, z), Vector3(width, top - y0, 20)]]
		if k % 2:
			group.append([Vector3(x + 2.0, top + 2.0, z), Vector3(9, 4, 12)])
		c._sky_groups.append(group)

## The striped lip and cross plates show both ends of a narrow, unguarded bridge.
static func bridge(c: ChunkBase, far_z: float, ramp_x: float, ramp_y: float) -> void:
	for s: float in [-1.0, 1.0]:
		var edge := s * 0.73
		c.vbar(Vector3(edge, 0.008, -5), Vector3(edge, 0.008, far_z), 0.095, &"paint_yellow", 0.016)
		var x := ramp_x + s * 0.9
		c.vbar(Vector3(x, ramp_y + 0.01, -5.5), Vector3(x, 0.01, far_z), 0.11, &"paint_yellow", 0.02)
		for z: float in [-5.0, far_z]:
			c.vboxc(Vector3(s * 0.86, 0.019, z), Vector3(0.44, 0.04, 0.5), &"steel")
			for dz in [-0.15, 0.15]:
				c.vcyl(Vector3(s * 0.77, 0.039, z + dz), 0.035, 0.016, &"trim", 6)
			c.vboxc(Vector3(s * 1.6, -0.21, z + (0.19 if z == far_z else -0.19)), Vector3(0.5, 0.2, 0.06), &"trim")
			c.vboxc(Vector3(s * 1.6, -0.21, z + (0.23 if z == far_z else -0.23)), Vector3(0.36, 0.065, 0.025), &"lamp_dim")
	for i in range(1, int(-far_z - 5.0)):
		c.vboxc(Vector3(0, 0.006, -5 - i), Vector3(1.34, 0.012, 0.03), &"trim")

## Repair patches, grime and puddles on a deck top at `y` (flat, 2 cm above the membrane, never taller than 1 cm).
static func deck_wear(c: ChunkBase, x0: float, x1: float, z0: float, z1: float, y: float, seed_ := 0.0, density := 1.0) -> void:
	var area := absf((x1 - x0) * (z1 - z0))
	var n := int(clampf(area / 14.0 * density, 2.0, 22.0))
	for i in n:
		var fx := _r(i + seed_, 1.7)
		var fz := _r(i + seed_, 4.1)
		var x := lerpf(x0 + 0.8, x1 - 0.8, fx)
		var z := lerpf(minf(z0, z1) + 0.8, maxf(z0, z1) - 0.8, fz)
		var kind := _r(i + seed_, 9.3)
		if kind < 0.34:
			# rectangular bitumen repair patch
			var w := 0.7 + _r(i, seed_) * 1.2
			var d := 1.0 + _r(seed_, i) * 1.6
			CD._patch(c, Vector3(x, y + 0.0245, z), Vector3(w, 0.004, d), &"grime_heavy")
			CD._patch(c, Vector3(x, y + 0.0262, z), Vector3(w - 0.1, 0.002, d - 0.1), &"grime")
		elif kind < 0.7:
			CD._patch(c, Vector3(x, y + 0.024, z), Vector3(1.6 + _r(i, 3.0) * 2.2, 0.003, 1.2 + _r(3.0, i) * 2.0), &"grime_heavy" if kind < 0.5 else &"grime")
		else:
			CD.puddle(c, x, z, 1.0 + _r(i, 6.0) * 1.6, 0.7 + _r(6.0, i) * 1.0, y + 0.022, _r(i, 2.0) * PI)

## Flush edge flashing on an open deck edge running along x (edge at z, deck toward `inward` +-1 in z).
static func edge_x(c: ChunkBase, x0: float, x1: float, z: float, inward: float, y: float) -> void:
	c.vboxc(Vector3((x0 + x1) * 0.5, y + 0.035, z + inward * 0.09), Vector3(x1 - x0, 0.03, 0.18), &"steel_light")
	c.vboxc(Vector3((x0 + x1) * 0.5, y + 0.052, z + inward * 0.15), Vector3(x1 - x0, 0.012, 0.05), &"trim")

## Cornice on a vertical deck-edge face looking along +-z (face at z, outward = -inward).
static func fascia_z(c: ChunkBase, x0: float, x1: float, z: float, out: float, y_top: float) -> void:
	var xc := (x0 + x1) * 0.5
	var l := x1 - x0
	c.vboxc(Vector3(xc, y_top - 0.2, z + out * 0.09), Vector3(l, 0.4, 0.18), &"concrete")
	c.vboxc(Vector3(xc, y_top - 0.46, z + out * 0.05), Vector3(l, 0.12, 0.1), &"concrete_dark")
	# drip groove shadow
	c.vboxc(Vector3(xc, y_top - 0.55, z + out * 0.012), Vector3(l, 0.07, 0.024), &"grime_heavy")

## Inner face of a parapet whose face lies at x = xf (room toward s = +-1): bitumen upstand, counter-flashing, scuppers, grime.
static func parapet_x(c: ChunkBase, xf: float, s: float, z0: float, z1: float, y: float) -> void:
	var l := absf(z1 - z0)
	var zc := (z0 + z1) * 0.5
	c.vboxc(Vector3(xf + s * 0.03, y + 0.13, zc), Vector3(0.06, 0.26, l), &"trim")
	c.vboxc(Vector3(xf + s * 0.045, y + 0.28, zc), Vector3(0.09, 0.04, l), &"steel_light")
	var k := maxi(1, int(l / 5.5))
	for i in k:
		var z := minf(z0, z1) + (i + 0.5 + (_r(zc, i) - 0.5) * 0.4) * l / k
		c.vboxc(Vector3(xf + s * 0.015, y + 0.15, z), Vector3(0.04, 0.2, 0.46), &"steel")
		c.vboxc(Vector3(xf + s * 0.03, y + 0.15, z), Vector3(0.03, 0.13, 0.36), &"glass_dark")
		CD._patch(c, Vector3(xf + s * 0.011, y + 0.65, z), Vector3(0.004, 0.9, 0.5), &"grime_heavy")
		CD._patch(c, Vector3(s * 0.0 + xf + s * 0.5, y + 0.024, z), Vector3(1.0, 0.003, 0.7), &"grime")
	var m := maxi(2, int(l / 2.6))
	for i in m:
		var z := minf(z0, z1) + (i + 0.5) * l / m
		CD._patch(c, Vector3(xf + s * 0.011, y + 0.4 + _r(z, xf) * 0.3, z), Vector3(0.004, 0.55 + _r(z) * 0.5, 0.8 + _r(z, 2.0)))

## Low rooftop hatch: concrete curb, steel lid, hinge + handle. Footprint w x d, lid 0.3 high only (visual, no collision).
static func hatch(c: ChunkBase, p: Vector3, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	c.vboxc(p + b * Vector3(0, 0.1, 0), Vector3(1.1, 0.2, 1.1), &"concrete", b)
	c.vboxc(p + b * Vector3(0, 0.225, 0), Vector3(1.0, 0.05, 1.0), &"steel", b)
	c.vboxc(p + b * Vector3(0, 0.25, 0.0), Vector3(0.88, 0.02, 0.88), &"steel_light", b)
	for sx in [-0.3, 0.3]:
		c.vboxc(p + b * Vector3(sx, 0.24, -0.52), Vector3(0.1, 0.07, 0.05), &"trim", b)
	c.vboxc(p + b * Vector3(0, 0.265, 0.34), Vector3(0.26, 0.02, 0.04), &"paint_white", b)

## Skylight: low curb with a dark glazed pyramid.
static func skylight(c: ChunkBase, p: Vector3, w := 1.6, d := 1.2, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	c.vboxc(p + b * Vector3(0, 0.12, 0), Vector3(w, 0.24, d), &"concrete", b)
	c.vboxc(p + b * Vector3(0, 0.23, 0), Vector3(w - 0.12, 0.06, d - 0.12), &"glass_dark", b)
	c.vboxc(p + b * Vector3(0, 0.26, 0), Vector3(w - 0.4, 0.04, d - 0.4), &"glass_dark", b)
	for k in 3:
		c.vboxc(p + b * Vector3((k - 1) * (w - 0.2) * 0.33, 0.3, 0), Vector3(0.04, 0.08, d - 0.1), &"steel", b)
	c.vboxc(p + b * Vector3(0, 0.25, 0), Vector3(w + 0.06, 0.04, d + 0.06), &"steel_light", b)

## Satellite dish on a short mast with base plate (stand it on a deck or on an existing top).
static func dish(c: ChunkBase, p: Vector3, yaw := 0.0, r := 0.45) -> void:
	var b := Basis(Vector3.UP, yaw)
	c.vboxc(p + b * Vector3(0, 0.03, 0), Vector3(0.4, 0.06, 0.4), &"steel", b)
	c.vcyl(p + Vector3(0, 0.06, 0), 0.04, 1.0, &"steel_light", 8)
	var tilt := b * Basis(Vector3.RIGHT, -0.6)
	c.vcyl(p + Vector3(0, 1.0, 0), r, 0.07, &"paint_white", 18, tilt, r * 0.25)
	c.vcyl(p + Vector3(0, 1.0, 0) + tilt * Vector3(0, 0.04, 0), r * 0.2, 0.03, &"steel_light", 10, tilt)
	c.vbar(p + Vector3(0, 1.0, 0) + tilt * Vector3(0, 0.05, 0), p + Vector3(0, 1.0, 0) + tilt * Vector3(0, 0.5, 0), 0.025, &"steel")
	c.vboxc(p + Vector3(0, 1.0, 0) + tilt * Vector3(0, 0.52, 0), Vector3(0.09, 0.06, 0.09), &"cable", tilt)

## Floor cable run with clips (flat, climbs nothing). Cable lies on a deck at y.
static func deck_cable(c: ChunkBase, a: Vector3, b: Vector3, r := 0.028) -> void:
	c.vpipe(a + Vector3(0, r, 0), b + Vector3(0, r, 0), r, &"cable", 6)
	var n := maxi(1, int(a.distance_to(b) / 1.1))
	var d := (b - a).normalized()
	for i in n + 1:
		var pt := a.lerp(b, float(i) / n)
		c.vboxc(pt + Vector3(0, 0.012, 0), Vector3(0.09, 0.024, 0.09), &"steel", Basis(Vector3.UP, atan2(-d.z, d.x)))

## Plant / condenser housing filling a cover block exactly (base = bottom centre, size = collision box).
static func plant(c: ChunkBase, base: Vector3, size: Vector3, mat: StringName = &"paint_white", yaw_end := true) -> void:
	var w := size.x
	var d := size.z
	var h := size.y
	c.vbox(base, Vector3(w, 0.12, d), &"steel")                                                        # skid
	c.vbox(base + Vector3(0, 0.12, 0), Vector3(w - 0.04, h - 0.2, d - 0.04), mat)                      # body
	c.vbox(base + Vector3(0, h - 0.08, 0), Vector3(w, 0.08, d), &"steel_light")                        # lid
	# louvres on both long faces (the long axis is x or z)
	var along_x := w >= d
	var L := w if along_x else d
	var T := d if along_x else w
	var rows := maxi(3, int((h - 0.5) / 0.1))
	for sgn in [-1.0, 1.0]:
		for i in rows:
			var yy := 0.3 + i * (h - 0.62) / maxf(1.0, rows - 1.0)
			var off: float = sgn * (T * 0.5 - 0.005)
			var ctr := base + (Vector3(0, yy, off) if along_x else Vector3(off, yy, 0))
			c.vboxc(ctr, Vector3(L * 0.56, 0.045, 0.028) if along_x else Vector3(0.028, 0.045, L * 0.56), &"steel")
		var edge := base + ((Vector3(0, h * 0.5, sgn * (T * 0.5 - 0.004))) if along_x else (Vector3(sgn * (T * 0.5 - 0.004), h * 0.5, 0)))
		c.vboxc(edge, Vector3(L * 0.62, h - 0.4, 0.014) if along_x else Vector3(0.014, h - 0.4, L * 0.62), &"trim")
	# Service door and intake on opposite ends.
	var intake := base - (Vector3(L * 0.5, 0, 0) if along_x else Vector3(0, 0, L * 0.5))
	var face := Basis.IDENTITY if along_x else Basis(Vector3.UP, -PI * 0.5)
	c.vboxc(intake + Vector3.UP * h * 0.5, Vector3(0.018, h * 0.56, T * 0.6), &"trim", face)
	for k in 5:
		c.vboxc(intake + Vector3.UP * h * (0.28 + 0.11 * k), Vector3(0.045, 0.04, T * 0.56), &"steel", face)
	var endp := base + (Vector3(L * 0.5 - 0.004, h * 0.5, 0) if along_x else Vector3(0, h * 0.5, L * 0.5 - 0.004))
	var ep := Vector3(0.016, h - 0.35, T * 0.62) if along_x else Vector3(T * 0.62, h - 0.35, 0.016)
	c.vboxc(endp, ep, &"steel_light")
	c.vboxc(endp + (Vector3(0.012, 0, T * 0.2) if along_x else Vector3(T * 0.2, 0, 0.012)), Vector3(0.02, 0.2, 0.05) if along_x else Vector3(0.05, 0.2, 0.02), &"trim")
	c.vboxc(endp + (Vector3(0.012, h * 0.3, 0) if along_x else Vector3(0, h * 0.3, 0.012)), Vector3(0.012, 0.07, T * 0.3) if along_x else Vector3(T * 0.3, 0.07, 0.012), &"paint_white")
	# top fans + a pipe stack
	var fans := maxi(1, int(L / 1.1))
	for f in fans:
		var o := ((f + 0.5) / fans - 0.5) * L * 0.8
		var fp := base + (Vector3(o, h, 0) if along_x else Vector3(0, h, o))
		c.vcyl(fp, minf(0.34, T * 0.32), 0.06, &"steel", 14)
		var radius := minf(0.3, T * 0.28)
		c.vcyl(fp + Vector3(0, 0.06, 0), radius, 0.02, &"cable", 14)
		c.vcyl(fp + Vector3(0, 0.08, 0), 0.06, 0.03, &"trim_light", 8)
		for blade in 4:
			c.vboxc(fp + Vector3(0, 0.087, 0), Vector3(radius * 2.1, 0.014, 0.025), &"steel", Basis(Vector3.UP, blade * PI / 4))
	var sp := base + (Vector3(L * 0.35, h, T * 0.28) if along_x else Vector3(T * 0.28, h, L * 0.35))
	c.vcyl(sp, 0.07, 0.34, &"steel_light", 8)
	c.vcyl(sp + Vector3(0, 0.34, 0), 0.11, 0.03, &"steel", 8)
	# grime streaks down the long faces
	for sgn in [-1.0, 1.0]:
		var ctr2 := base + (Vector3(0, h * 0.5, sgn * (T * 0.5 + 0.003)) if along_x else Vector3(sgn * (T * 0.5 + 0.003), h * 0.5, 0))
		CD._patch(c, ctr2, Vector3(L * 0.8, h * 0.7, 0.004) if along_x else Vector3(0.004, h * 0.7, L * 0.8))

## Wooden shipping crate with plank gaps, battens and a stencil, filling a cover block exactly (+ optional tarp).
static func crate(c: ChunkBase, base: Vector3, size: Vector3, tarp := false) -> void:
	var w := size.x
	var h := size.y
	var d := size.z
	c.vbox(base + Vector3(0, 0.07, 0), Vector3(w - 0.02, h - 0.07, d - 0.02), &"wood")
	for sx in [-1.0, 1.0]:
		c.vbox(base + Vector3(sx * (w * 0.5 - 0.04), 0, 0), Vector3(0.09, 0.09, d), &"wood")   # skids along z
	# posts + battens
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			c.vbox(base + Vector3(sx * (w * 0.5 - 0.045), 0.07, sz * (d * 0.5 - 0.045)), Vector3(0.09, h - 0.07, 0.09), &"wood")
	for sz in [-1.0, 1.0]:
		var zf: float = sz * (d * 0.5 + 0.004)
		for k in 2:
			c.vboxc(base + Vector3(0, h * (0.28 + k * 0.44), zf), Vector3(w - 0.02, 0.09, 0.02), &"wood")
		c.vbar(base + Vector3(-w * 0.5 + 0.1, 0.1, zf), base + Vector3(w * 0.5 - 0.1, h - 0.1, zf), 0.07, &"wood", 0.02)
		c.vboxc(base + Vector3(w * 0.12, h * 0.5, zf + sz * 0.006), Vector3(w * 0.28, 0.16, 0.004), &"paint_white")
	for sx in [-1.0, 1.0]:
		var xf: float = sx * (w * 0.5 + 0.004)
		for k in 2:
			c.vboxc(base + Vector3(xf, h * (0.28 + k * 0.44), 0), Vector3(0.02, 0.09, d - 0.02), &"wood")
		var gaps := maxi(3, int(h / 0.22))
		for g in gaps:
			c.vboxc(base + Vector3(xf + sx * 0.002, 0.1 + g * (h - 0.16) / gaps, 0), Vector3(0.004, 0.012, d - 0.1), &"trim")
	if tarp:
		c.vboxc(base + Vector3(0, h + 0.025, 0), Vector3(w + 0.08, 0.05, d + 0.08), &"paint_blue")
		c.vboxc(base + Vector3(0, h - 0.18, d * 0.5 + 0.04), Vector3(w + 0.08, 0.36, 0.04), &"paint_blue")
		c.vboxc(base + Vector3(w * 0.5 + 0.04, h - 0.14, 0), Vector3(0.04, 0.28, d + 0.08), &"paint_blue")

## Guy wires + base plate for a grapple/antenna pole of 0.3 m section standing at p on a deck.
static func pole_base(c: ChunkBase, p: Vector3, top_y: float, wires := [0.5, 2.6]) -> void:
	c.vboxc(p + Vector3(0, 0.03, 0), Vector3(0.78, 0.06, 0.78), &"steel")
	for sx in [-0.3, 0.3]:
		for sz in [-0.3, 0.3]:
			c.vcyl(p + Vector3(sx, 0.06, sz), 0.035, 0.05, &"steel_light", 6)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			c.vboxc(p + Vector3(sx * 0.22, 0.2, sz * 0.22), Vector3(0.06, 0.28, 0.06), &"steel", Basis(Vector3.UP, PI * 0.25))
	for k in wires.size():
		var ang: float = wires[k]
		var tp := p + Vector3(0, top_y * 0.82, 0)
		var gp := p + Vector3(cos(ang) * top_y * 0.25, 0.02, sin(ang) * top_y * 0.25)
		c.vpipe(tp, gp, 0.009, &"cable", 4)
		c.vcyl(gp, 0.05, 0.08, &"steel", 6)
	# service cable down the pole
	c.vpipe(p + Vector3(0.17, 0.3, 0.0), p + Vector3(0.17, top_y - 0.5, 0.0), 0.02, &"cable", 5)
	var n := int((top_y - 0.8) / 1.2)
	for i in n:
		c.vboxc(p + Vector3(0.16, 0.8 + i * 1.2, 0.0), Vector3(0.05, 0.04, 0.06), &"steel")

# ==================================================================================================================
# FACADES AND STREET
# ==================================================================================================================

## Gap list entry: Vector2(centre along wall, half width).
static func _segments(w0: float, w1: float, gaps: Array) -> Array:
	var lo := minf(w0, w1)
	var hi := maxf(w0, w1)
	var gs := gaps.duplicate()
	gs.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var out := []
	var start := lo
	for g: Vector2 in gs:
		if g.x - g.y > start:
			out.append(Vector2(start, g.x - g.y))
		start = maxf(start, g.x + g.y)
	if hi > start:
		out.append(Vector2(start, hi))
	return out

static func _in_gap(w: float, gaps: Array, pad: float) -> bool:
	for g: Vector2 in gaps:
		if absf(w - g.x) < g.y + pad:
			return true
	return false

## Architectural skin for a brick facade: plinth, pilasters between the window bays, string courses, cornice, downpipes.
## w_o + pitch * i = window centre of bay i; piers sit between bays. ytop = top of the wall face.
static func facade(c: ChunkBase, n: Vector3, face: float, w0: float, w1: float, ytop: float, w_o: float, pitch: float, count: int, gaps: Array, y0 := 0.15, strings := [4.15, 7.7]) -> void:
	var lo := minf(w0, w1)
	var hi := maxf(w0, w1)
	var wc := (lo + hi) * 0.5
	var L := hi - lo
	for sg: Vector2 in _segments(w0, w1, gaps):
		var m := (sg.x + sg.y) * 0.5
		var l := sg.y - sg.x
		fbox(c, n, face, 0.06, y0 + 0.35, m, Vector3(0.12, 0.7, l), &"concrete_dark")
		fbox(c, n, face, 0.09, y0 + 0.72, m, Vector3(0.18, 0.07, l), &"concrete")
		CD._patch(c, _p(n, face, 0.012, y0 + 0.9, m), Vector3(0.004, 0.6, l) if absf(n.x) > 0.5 else Vector3(l, 0.6, 0.004), &"grime_heavy")
	for ys: float in strings:
		fbox(c, n, face, 0.06, ys, wc, Vector3(0.12, 0.22, L), &"concrete")
		fbox(c, n, face, 0.1, ys + 0.12, wc, Vector3(0.2, 0.04, L), &"concrete_dark")
	# cornice: band + ledge + drip shadow
	fbox(c, n, face, 0.07, ytop - 0.12, wc, Vector3(0.14, 0.24, L), &"concrete")
	fbox(c, n, face, 0.13, ytop - 0.5, wc, Vector3(0.26, 0.14, L), &"concrete")
	fbox(c, n, face, 0.1, ytop - 0.38, wc, Vector3(0.2, 0.12, L), &"concrete_dark")
	fbox(c, n, face, 0.012, ytop - 0.78, wc, Vector3(0.024, 0.3, L), &"grime_heavy")
	var pi := 0
	for i in count:
		var w := w_o + pitch * (i + 0.5)
		if w < lo + 0.3 or w > hi - 0.3 or _in_gap(w, gaps, 0.35):
			continue
		fbox(c, n, face, 0.07, (y0 + 0.8 + ytop - 0.5) * 0.5, w, Vector3(0.14, ytop - 0.5 - y0 - 0.8, 0.36), &"concrete")
		fbox(c, n, face, 0.1, y0 + 0.85, w, Vector3(0.2, 0.12, 0.44), &"concrete")
		fbox(c, n, face, 0.1, ytop - 0.6, w, Vector3(0.2, 0.12, 0.44), &"concrete")
		if pi % 3 == 1:
			var dx := 0.2
			c.vpipe(_p(n, face, dx, y0 + 0.3, w), _p(n, face, dx, ytop - 0.62, w), 0.055, &"steel_light", 8)
			var k := int((ytop - 1.0) / 1.7)
			for j in k + 1:
				fbox(c, n, face, 0.14, y0 + 0.7 + j * 1.7, w, Vector3(0.12, 0.05, 0.14), &"steel")
			c.vbar(_p(n, face, dx, y0 + 0.3, w), _p(n, face, dx + 0.34, y0 + 0.18, w), 0.08, &"steel_light")
			fbox(c, n, face, 0.2, ytop - 0.6, w, Vector3(0.14, 0.16, 0.14), &"steel")
		pi += 1

## Per-window life: blinds, boards, open shutters, grime under the sill, drip edges. Matches ChunkDress.windows placement.
static func window_life(c: ChunkBase, n: Vector3, face: float, w_o: float, pitch: float, count: int, floors: Array, skip := [], ww := 1.3, wh := 1.5) -> void:
	for i in count:
		if skip.has(i):
			continue
		var w := w_o + pitch * i
		for y: float in floors:
			var lit := (i * 7 + int(y * 3)) % 5 == 0
			var r := _r(i * 3.1 + y, w)
			CD._patch(c, _p(n, face, 0.011, y - wh * 0.5 - 0.65, w), Vector3(0.004, 1.1, ww * 0.6) if absf(n.x) > 0.5 else Vector3(ww * 0.6, 1.1, 0.004), &"grime")
			# ChunkDress.window owns the center post. These outer jambs cap the crossbar ends.
			for side: float in [-1, 1]:
				fbox(c, n, face, 0.078, y, w + side * (ww * 0.5 + 0.025), Vector3(0.05, wh, 0.05), &"trim")
			if lit:
				continue
			if r < 0.3:
				var drop := 0.3 + _r(w, y) * 0.9
				fbox(c, n, face, 0.062, y + wh * 0.5 - drop * 0.5, w, Vector3(0.012, drop, ww - 0.08), &"concrete")
				fbox(c, n, face, 0.066, y + wh * 0.5 - drop, w, Vector3(0.02, 0.04, ww - 0.08), &"steel")
			elif r < 0.45:
				# boarded: two planks + a diagonal
				for k in 3:
					fbox(c, n, face, 0.085, y - 0.5 + k * 0.5, w + (_r(k, w) - 0.5) * 0.06, Vector3(0.025, 0.2, ww + 0.2), &"wood")
			elif r < 0.62:
				for sg in [-1.0, 1.0]:
					fbox(c, n, face, 0.05, y, w + sg * (ww * 0.5 + 0.3), Vector3(0.045, wh + 0.06, 0.55), &"paint_green" if sg > 0.0 else &"paint_blue")
					for l in 5:
						fbox(c, n, face, 0.077, y - 0.55 + l * 0.27, w + sg * (ww * 0.5 + 0.3), Vector3(0.012, 0.04, 0.5), &"trim")

## Storefront frame + striped awning at a door opening (door centre w, width dw, height dh).
static func storefront(c: ChunkBase, n: Vector3, face: float, w: float, dw: float, dh: float, y0 := 0.15, awning := true) -> void:
	for sg in [-1.0, 1.0]:
		fbox(c, n, face, 0.07, y0 + dh * 0.5, w + sg * (dw * 0.5 + 0.12), Vector3(0.14, dh, 0.24), &"concrete")
	fbox(c, n, face, 0.09, y0 + dh + 0.14, w, Vector3(0.18, 0.28, dw + 0.64), &"concrete")
	fbox(c, n, face, 0.09, y0 + dh + 0.34, w, Vector3(0.22, 0.06, dw + 0.8), &"concrete_dark")
	if not awning:
		return
	var ang := 0.34
	var out := 1.15
	var ay := y0 + dh + 0.95
	var segs := 9
	var sw := (dw + 0.7) / segs
	for k in segs:
		var wk := w - (dw + 0.7) * 0.5 + sw * (k + 0.5)
		var base := _p(n, face, out * 0.5 * cos(ang), ay - out * 0.5 * sin(ang), wk)
		var fr := _frame(n) * Basis(Vector3(0, 0, 1), -ang)
		c.vboxc(base, Vector3(out, 0.035, sw - 0.004), &"paint_green" if k % 2 == 0 else &"paint_white", fr)
	fbox(c, n, face, out * cos(ang), ay - out * sin(ang) - 0.07, w, Vector3(0.03, 0.14, dw + 0.7), &"paint_green")
	for sg in [-1.0, 1.0]:
		c.vbar(_p(n, face, 0.0, ay - 0.12, w + sg * (dw * 0.5 + 0.32)), _p(n, face, out * cos(ang) - 0.04, ay - out * sin(ang) - 0.1, w + sg * (dw * 0.5 + 0.32)), 0.03, &"steel")
		c.vbar(_p(n, face, 0.0, ay - 0.7, w + sg * (dw * 0.5 + 0.32)), _p(n, face, out * cos(ang) - 0.06, ay - out * sin(ang) - 0.12, w + sg * (dw * 0.5 + 0.32)), 0.025, &"steel")

## Prop pinned to a facade (kit models are authored front = +Z): n = facade normal.
static func wall_kit(c: ChunkBase, id: StringName, n: Vector3, face: float, w: float, y: float, size: Vector3) -> void:
	# size = (depth, height, width) in world; yaw 0 faces +x, PI faces -x
	var base := _p(n, face, size.x * 0.5, y, w)
	if absf(n.x) > 0.5:
		CD.kit(c, id, base, size, true, 0.0 if n.x > 0.0 else PI)
	else:
		CD.kit(c, id, base, Vector3(size.z, size.y, size.x), false, 0.0)

## Road kit: crosswalk, gutter, grates, cracks, patches, joints, drain marks (all flat, <= 1.5 cm).
static func road(c: ChunkBase, z0: float, z1: float, cw_z := -21.0, grates := [-14.0, -30.0], seed_ := 1.0) -> void:
	var zc := (z0 + z1) * 0.5
	var L := absf(z1 - z0)
	# crosswalk with a stop line
	if cw_z < z0 and cw_z > z1:
		for k in 11:
			c.vboxc(Vector3(-4.0 + k * 0.8, 0.007, cw_z), Vector3(0.42, 0.01, 2.2), &"paint_white")
		for sg in [-1.0, 1.0]:
			c.vboxc(Vector3(sg * 2.4 + (0.0 if sg < 0.0 else 0.0), 0.007, cw_z + 1.9), Vector3(2.4, 0.01, 0.35), &"paint_white")
		CD._patch(c, Vector3(0, 0.012, cw_z), Vector3(8.8, 0.003, 2.2), &"grime")
	# gutter bands + grates
	for sx in [-1.0, 1.0]:
		c.vboxc(Vector3(sx * 4.82, 0.006, zc), Vector3(0.36, 0.012, L), &"concrete_dark")
		for gz: float in grates:
			if gz < z0 and gz > z1:
				c.vboxc(Vector3(sx * 4.72, 0.009, gz), Vector3(0.52, 0.016, 0.9), &"steel")
				for b in 6:
					c.vboxc(Vector3(sx * 4.72, 0.019, gz - 0.38 + b * 0.152), Vector3(0.5, 0.008, 0.03), &"trim")
				CD._patch(c, Vector3(sx * 4.2, 0.011, gz), Vector3(1.6, 0.003, 1.8), &"grime_heavy")
				CD.puddle(c, sx * 4.0, gz + 0.5, 1.0, 2.6, 0.0, sx * 0.13)
	# curb caps + sidewalk joints
	for sx in [-1.0, 1.0]:
		c.vboxc(Vector3(sx * 5.11, 0.153, zc), Vector3(0.22, 0.008, L), &"concrete_dark")
		var j := z0 - 1.2
		var i := 0
		while j > z1:
			c.vboxc(Vector3(sx * 6.5, 0.1527, j), Vector3(3.0, 0.004, 0.022), &"trim")
			j -= 2.0
			i += 1
	# Continuous hairline seams sit below the road paint.
	for i in 9:
		var p := Vector3(lerpf(-3.3, 3.3, _r(i, seed_)), 0.002, lerpf(z0 - 2.0, z1 + 2.0, _r(seed_, i + 4.0)))
		for k in 5:
			var a := _r(i, 8.0) * PI + (_r(k, i) - 0.5) * 1.2
			var q := p + Vector3(cos(a), 0, -sin(a)) * (0.13 + _r(i, k) * 0.23)
			c.vbar(p, q, 0.014, &"trim", 0.003)
			p = q
	for rp in [Vector3(-2.2, 0, -5.5), Vector3(1.2, 0, -23.4), Vector3(-0.6, 0, -34.2)]:
		if rp.z < z0 and rp.z > z1:
			CD._patch(c, Vector3(rp.x, 0.0065, rp.z), Vector3(1.0, 0.004, 2.8), &"grime_heavy")
			CD._patch(c, Vector3(rp.x, 0.0075, rp.z), Vector3(0.9, 0.003, 2.7), &"grime")

## Two octagonal rings form the bevelled bodywork and the sloped glass between
## waist and roof. The top cap and sides join the same material batch as the street.
static func _shell(c: ChunkBase, xf: Transform3D, lower: Vector3, upper: Vector3, mat: StringName) -> void:
	var rings := PackedVector3Array()
	for s: Vector3 in [lower, upper]:
		var w := s.x
		var d := s.z
		var k := 0.13
		for point: Vector2 in [Vector2(-w, -d+k), Vector2(-w+k, -d), Vector2(w-k, -d), Vector2(w, -d+k),
			Vector2(w, d-k), Vector2(w-k, d), Vector2(-w+k, d), Vector2(-w, d-k)]:
			rings.append(xf * Vector3(point.x, s.y, point.y))
	var surf := c._surf(mat)
	for i in 8:
		var j := (i + 1) % 8
		var n := (rings[i + 8] - rings[i]).cross(rings[j] - rings[i]).normalized()
		var base: int = surf.v.size()
		surf.v.append_array(PackedVector3Array([rings[i], rings[i + 8], rings[j + 8], rings[j]]))
		surf.n.append_array(PackedVector3Array([n, n, n, n]))
		surf.i.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))
	var cap: int = surf.v.size()
	for i in 8:
		surf.v.append(rings[i + 8])
		surf.n.append(Vector3.UP)
		if i >= 2:
			surf.i.append_array(PackedInt32Array([cap, cap + i - 1, cap + i]))

const Vehicle := preload("res://game/world/chunks/sw_vehicle.gd")

static func car(c: ChunkBase, x: float, z: float, mat: StringName) -> void:
	if Vehicle.available():
		var equipment := 0
		if mat == &"rust" or mat == &"paint_green":
			equipment = 1
		elif mat == &"paint_red":
			equipment = 2
		elif z < -24.0:
			equipment = 3
		var paint := &"car_c" if mat == &"rust" else mat
		Vehicle.place(c, Vector3(x, 0, z), PI if x > 0 else 0.0, paint, equipment)
		return
	# Keep the original street mesh on checkouts awaiting the first asset import.
	c._prop_cols[c._cols.size()] = true
	c.colbox(Vector3(x, 0.9, z + signf(x) * 0.2), Vector3(1.7, 0.7, 2.3))
	var burnt := mat == &"rust"
	var xf := Transform3D(Basis(Vector3.UP, PI if x > 0 else 0.0), Vector3(x, 0, z))
	var cabin := xf.translated_local(Vector3(0, 0, -0.2))
	_shell(c, xf, Vector3(0.9, 0.25, 2.15), Vector3(0.95, 0.71, 2.2), mat)
	_shell(c, xf, Vector3(0.95, 0.71, 2.2), Vector3(0.87, 0.9, 2.04), mat)
	_shell(c, cabin, Vector3(0.85, 0.9, 1.15), Vector3(0.72, 1.48, 0.72), &"glass_dark")
	_shell(c, cabin, Vector3(0.74, 1.48, 0.74), Vector3(0.65, 1.56, 0.66), mat)
	for s: float in [-1.0, 1.0]:
		# Window pillars, mirrors, door seams and rocker panels.
		for end in [-1.0, 1.0]:
			c.vbar(cabin * Vector3(s * 0.82, 0.89, end * 1.06), cabin * Vector3(s * 0.69, 1.5, end * 0.64), 0.12, mat)
		c.vbar(cabin * Vector3(s * 0.856, 0.9, 0), cabin * Vector3(s * 0.725, 1.49, 0), 0.065, &"trim")
		c.vboxc(xf * Vector3(s * 0.93, 1.0, 0.62), Vector3(0.21, 0.12, 0.14), &"trim", xf.basis)
		c.vboxc(xf * Vector3(s * 0.919, 0.27, 0), Vector3(0.07, 0.11, 2.14), &"trim", xf.basis)
		c.vbar(cabin * Vector3(s * 0.91, 0.28, 0), cabin * Vector3(s * 0.956, 0.72, 0), 0.014, &"cable")
		c.vbar(xf * Vector3(s * 0.95, 0.615, -1.96), xf * Vector3(s * 0.95, 0.615, 1.96), 0.024, &"trim")
		c.vbar(cabin * Vector3(s * 0.32 - 0.28, 0.94, 1.13), cabin * Vector3(s * 0.32 + 0.28, 1.0, 1.085), 0.025, &"trim")
		c.vbar(xf * Vector3(s * 0.66, 0.902, 0.96), xf * Vector3(s * 0.59, 0.902, 2.04), 0.009, &"trim")
		for dz in [-0.75, 0.16]:
			c.vboxc(cabin * Vector3(s * 0.95, 0.7, dz), Vector3(0.02, 0.035, 0.16), &"trim_light", xf.basis)
		for dz in [-1.38, 1.38]:
			var wheel := xf * Vector3(s * 0.78, 0.345, dz)
			var axle := xf.basis * Basis(Vector3.FORWARD, s * PI * 0.5)
			c.vcyl(wheel, 0.345, 0.22, &"rubber", 16, axle)
			c.vcyl(wheel + axle.y * 0.22, 0.205, 0.012, &"trim" if burnt else &"steel_light", 12, axle)
			c.vcyl(wheel + axle.y * 0.232, 0.113, 0.015, &"trim", 10, axle)
			c.vcyl(wheel + axle.y * 0.247, 0.06, 0.012, &"trim_light", 6, axle)
			var rim := wheel + axle.y * 0.183
			for i in 6:
				var a := PI * i / 6.0
				var b := PI * (i + 1) / 6.0
				c.vbar(rim + Vector3(0, sin(a), cos(a)) * 0.38, rim + Vector3(0, sin(b), cos(b)) * 0.38, 0.045, &"trim")
		c.vboxc(xf * Vector3(s * 0.6, 0.6, 2.19), Vector3(0.41, 0.19, 0.046), &"trim", xf.basis)
		c.vboxc(xf * Vector3(s * 0.60, 0.6, 2.215), Vector3(0.35, 0.135, 0.018), &"cable" if burnt else &"lamp_dim", xf.basis)
		c.vboxc(xf * Vector3(s * 0.60, 0.61, -2.215), Vector3(0.38, 0.15, 0.018), &"paint_red", xf.basis)
		c.vboxc(xf * Vector3(s * 0.47, 0.61, -2.23), Vector3(0.09, 0.12, 0.018), &"paint_white", xf.basis)
		c.vboxc(xf * Vector3(0, 0.32, s * 2.15), Vector3(1.69, 0.16, 0.13), &"trim", xf.basis)
		c.vboxc(xf * Vector3(0, 0.35, s * 2.22), Vector3(0.44, 0.11, 0.014), &"paint_white", xf.basis)
	c.vboxc(xf * Vector3(0, 0.61, -2.19), Vector3(1.63, 0.2, 0.045), &"trim", xf.basis)
	c.vboxc(xf * Vector3(0, 0.59, 2.19), Vector3(0.78, 0.21, 0.05), &"cable", xf.basis)
	for y in [0.53, 0.59, 0.65]:
		c.vboxc(xf * Vector3(0, y, 2.22), Vector3(0.74, 0.017, 0.022), &"trim_light", xf.basis)
	CD._patch(c, Vector3(x, 0.012, z), Vector3(2.4, 0.003, 4.8), &"grime_heavy")
	if burnt:
		CD._patch(c, cabin * Vector3(0, 1.563, 0), Vector3(1.1, 0.004, 1.0), &"grime_heavy")
		CD._patch(c, xf * Vector3(0, 0.903, 1.45), Vector3(1.6, 0.004, 0.86), &"grime_heavy")

## Parking / no-entry style sign face on an existing pole (sign plate at `p` facing +-x by `facing`).
static func sign_face(c: ChunkBase, p: Vector3, facing: float, kind := 0) -> void:
	var xo := facing * 0.05
	var mat: StringName = &"paint_red" if kind == 1 else &"paint_blue"
	c.vboxc(p + Vector3(xo, 0, 0), Vector3(0.012, 0.5, 0.6), mat)
	if kind == 1:
		c.vboxc(p + Vector3(xo * 1.25, 0, 0), Vector3(0.012, 0.09, 0.44), &"paint_white")
	else:
		c.vboxc(p + Vector3(xo * 1.25, 0.0, -0.08), Vector3(0.012, 0.32, 0.07), &"paint_white")
		c.vboxc(p + Vector3(xo * 1.25, 0.1, 0.02), Vector3(0.012, 0.07, 0.24), &"paint_white")
		c.vboxc(p + Vector3(xo * 1.25, 0.0, 0.14), Vector3(0.012, 0.18, 0.07), &"paint_white")
		c.vboxc(p + Vector3(xo * 1.25, -0.0, 0.02), Vector3(0.012, 0.06, 0.24), &"paint_white")
	for sg in [-1.0, 1.0]:
		c.vboxc(p + Vector3(xo * 0.4, 0, sg * 0.3), Vector3(0.016, 0.5, 0.025), &"steel")
	CD._patch(c, p + Vector3(xo * 1.3, -0.1, 0.1), Vector3(0.004, 0.3, 0.3), &"grime")

## Interior of the hollow street building: pilasters + dado on both long walls, ceiling beams with hung cage lights, pipe run.
static func hall_interior(c: ChunkBase, x_w: float, x_e: float, z0: float, z1: float, y_ceil: float, openings: Array) -> void:
	var zlo := minf(z0, z1)
	var zhi := maxf(z0, z1)
	for xin: float in [x_w, x_e]:
		var inward := 1.0 if xin < (x_w + x_e) * 0.5 else -1.0
		var gs: Array = openings if inward < 0.0 else []
		for sg: Vector2 in _segments(zlo, zhi, gs):
			if sg.y - sg.x > 1.2:
				CD.side_wall(c, xin, inward, sg.x + 0.01, sg.y - 0.01, 0.0, y_ceil - 0.1, &"concrete_dark", 1.3, 3.4, &"trim", true)
	var bx := x_w + 0.1
	var ex := x_e - 0.1
	var z := zhi - 2.5
	while z > zlo + 1.0:
		CD.ceiling_beam(c, bx, ex, z, y_ceil, 0.42, 0.26)
		z -= 5.0
	# hung cage lights on the beams (chain from the beam underside)
	z = zhi - 2.5 - 5.0
	while z > zlo + 1.0:
		for lx in [-12.0, -12.0]:
			c.vbar(Vector3(lx, y_ceil - 0.42, z), Vector3(lx, y_ceil - 2.2, z), 0.02, &"steel")
		CD.cage_light(c, Vector3(-12.0, y_ceil - 2.3, z), 0.0, &"lamp_dim")
		z -= 10.0
	CD.hung_pipe(c, Vector3(-9.2, y_ceil - 1.0, zhi - 0.6), Vector3(-9.2, y_ceil - 1.0, zlo + 0.6), 0.1, &"steel_light", y_ceil)
	CD.hung_pipe(c, Vector3(-14.8, y_ceil - 1.3, zhi - 0.6), Vector3(-14.8, y_ceil - 1.3, zlo + 0.6), 0.07, &"rust", y_ceil)
