class_name ChunkDress
extends RefCounted
## Visual-only dressing kits for chunks (rooftop, shaft, tunnel, street). Procedural trim merges into the chunk's per-material
## meshes through ChunkBase.v* helpers: no collision, no nav, no markers, so chunk data and seedcheck are unaffected. Props are
## placed on surfaces that already exist (parapets, existing cover boxes, walls, ceilings) or outside the walkable volume.

const Freight := preload("res://game/world/chunks/sw_freight_models.gd")

static func ac_unit(c: ChunkBase, p: Vector3, yaw := 0.0, size := Vector3(1.7, 1.05, 1.15)) -> void:
	var b := Basis(Vector3.UP, yaw)
	for sx in [-0.7, 0.7]:
		c.vboxc(p + b * Vector3(sx * size.x * 0.5, 0.07, 0), Vector3(0.12, 0.14, size.z + 0.2), &"steel", b)
	c.vboxc(p + b * Vector3(0, 0.14 + size.y * 0.5, 0), size, &"paint_white", b)
	c.vboxc(p + b * Vector3(0, 0.14 + size.y + 0.03, 0), Vector3(size.x + 0.06, 0.06, size.z + 0.06), &"steel_light", b)
	var fans := maxi(1, int(size.x / 1.2))
	for f in fans:
		var fx := (f + 0.5) / fans - 0.5
		c.vcyl(p + b * Vector3(fx * size.x, 0.14 + size.y + 0.06, 0), minf(0.36, size.z * 0.33), 0.03, &"cable", 14, b)
		c.vcyl(p + b * Vector3(fx * size.x, 0.14 + size.y + 0.06, 0), 0.05, 0.1, &"steel", 8, b)
	for i in 7:
		c.vboxc(p + b * Vector3(size.x * 0.5 + 0.012, 0.35 + i * 0.1, 0.0), Vector3(0.025, 0.045, size.z * 0.82), &"cable", b)
	c.vpipe(p + b * Vector3(size.x * 0.3, 0.14, size.z * 0.5), p + b * Vector3(size.x * 0.3, 0.14, size.z * 0.5 + 0.9), 0.035, &"paint_white")

static func vent_stack(c: ChunkBase, p: Vector3, h := 1.4, r := 0.22, mat: StringName = &"steel_light") -> void:
	c.vcyl(p, r * 1.3, 0.08, &"steel", 10)
	c.vcyl(p + Vector3(0, 0.08, 0), r, h, mat, 10)
	c.vcyl(p + Vector3(0, h + 0.08, 0), r * 1.55, 0.14, &"steel", 10, Basis.IDENTITY, r * 0.45)
	for i in 3:
		c.vcyl(p + Vector3(0, 0.3 + i * h * 0.3, 0), r * 1.08, 0.05, &"steel", 10)

static func antenna(c: ChunkBase, p: Vector3, h := 5.0) -> void:
	c.vcyl(p, 0.09, 0.2, &"steel", 8)
	c.vpipe(p + Vector3(0, 0.2, 0), p + Vector3(0, h, 0), 0.028, &"steel_light", 6)
	for i in 3:
		var y := h * (0.45 + i * 0.2)
		var w := 0.55 - i * 0.14
		c.vpipe(p + Vector3(-w, y, 0), p + Vector3(w, y, 0), 0.014, &"steel_light", 5)
	for ang in [0.4, 2.5, 4.4]:
		c.vpipe(p + Vector3(0, h * 0.7, 0), p + Vector3(cos(ang) * 2.4, 0, sin(ang) * 2.4), 0.008, &"cable", 4)

static func water_tank(c: ChunkBase, p: Vector3, r := 1.5, h := 2.3, mat: StringName = &"rust") -> void:
	var leg_h := 1.0
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		var lp := p + Vector3(cos(a) * r * 0.8, 0, sin(a) * r * 0.8)
		c.vbar(lp, lp + Vector3(0, leg_h, 0), 0.12, &"steel")
	c.vbar(p + Vector3(-r * 0.8, 0.5, -r * 0.8), p + Vector3(r * 0.8, 0.5, r * 0.8), 0.07, &"steel")
	c.vbar(p + Vector3(-r * 0.8, 0.5, r * 0.8), p + Vector3(r * 0.8, 0.5, -r * 0.8), 0.07, &"steel")
	c.vcyl(p + Vector3(0, leg_h, 0), r, h, &"wood", 16)
	for i in 4:
		c.vcyl(p + Vector3(0, leg_h + 0.25 + i * h * 0.27, 0), r * 1.025, 0.06, &"steel", 16)
	c.vcyl(p + Vector3(0, leg_h + h, 0), r * 1.04, 0.5, &"steel", 16, Basis.IDENTITY, 0.12)
	c.vpipe(p + Vector3(r + 0.06, leg_h, 0), p + Vector3(r + 0.06, 0.0, 0), 0.05, &"steel", 6)
	ladder(c, p + Vector3(0, 0, r + 0.12), leg_h + h, 0.0)

static func ladder(c: ChunkBase, base: Vector3, h: float, yaw := 0.0, w := 0.46) -> void:
	var b := Basis(Vector3.UP, yaw)
	for sx in [-w * 0.5, w * 0.5]:
		c.vbar(base + b * Vector3(sx, 0, 0), base + b * Vector3(sx, h, 0), 0.045, &"steel")
	var n := int(h / 0.3)
	for i in n:
		var y := 0.25 + i * 0.3
		c.vbar(base + b * Vector3(-w * 0.5, y, 0), base + b * Vector3(w * 0.5, y, 0), 0.03, &"steel")

static func pipe_run(c: ChunkBase, a: Vector3, b: Vector3, r := 0.09, mat: StringName = &"steel_light", brackets := 2.2, support := Vector3.ZERO) -> void:
	c.vpipe(a, b, r, mat)
	var l := a.distance_to(b)
	var n := maxi(1, int(l / brackets))
	for i in n + 1:
		var pt := a.lerp(b, clampf(float(i) / n, 0.04 / l, 1.0 - 0.04 / l))       # a hand inside the end, not in its plane
		var offset := support if not support.is_zero_approx() else Vector3.DOWN * (r + 0.25)
		c.vbar(pt, pt + offset, 0.048, &"steel")
		c.vbar(pt + offset * 0.91, pt + offset * 1.01, 0.145, &"trim_light")

static func parapet_cap(c: ChunkBase, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	c.vboxc(Vector3((x0 + x1) * 0.5, y + 1.0 + 0.05, (z0 + z1) * 0.5), Vector3(x1 - x0 + 0.14, 0.1, z1 - z0 + 0.14), &"concrete")

static func cable_tray(c: ChunkBase, a: Vector3, b: Vector3, width := 0.4, support := Vector3.UP * 0.3) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var fwd := d / l
	var side := Vector3.UP.cross(fwd).normalized()
	for s in [-1.0, 1.0]:
		c.vbar(a + side * (s * width * 0.5), b + side * (s * width * 0.5), 0.035, &"steel", 0.07)
	var n := maxi(1, int(l / 0.45))
	for i in n + 1:
		var pt := a + fwd * (l * float(i) / n)
		c.vbar(pt - side * width * 0.5, pt + side * width * 0.5, 0.025, &"steel", 0.02)
	for k in 3:
		var o := side * ((k - 1) * width * 0.25) + Vector3(0, 0.05, 0)
		c.vpipe(a + o, b + o, 0.022 + (k % 2) * 0.01, &"cable", 6)
	var sup := maxi(1, int(l / 2.4))
	for i in sup + 1:
		var pt := a + fwd * (l * float(i) / sup)
		c.vbar(pt, pt + support, 0.04, &"steel")
		c.vbar(pt + support * 0.93, pt + support, 0.14, &"trim_light")

static func conduit(c: ChunkBase, a: Vector3, b: Vector3, r := 0.025) -> void:
	c.vpipe(a, b, r, &"steel_light", 6)
	var n := maxi(1, int(a.distance_to(b) / 1.2))
	for i in n + 1:
		var pt := a.lerp(b, float(i) / n)
		c.vbar(pt - Vector3(0, r + 0.02, 0), pt + Vector3(0, r + 0.02, 0), 0.05, &"steel", 0.012)

static func cage_light(c: ChunkBase, p: Vector3, yaw := 0.0, mat: StringName = &"lamp_warm") -> void:
	var b := Basis(Vector3.UP, yaw)
	bevel_box(c, p, Vector3(0.34, 0.113, 0.158), mat, 0.024, b)
	bevel_box(c, p + b.y * 0.08, Vector3(0.457, 0.055, 0.218), &"trim", 0.012, b)
	for side: float in [-1.0, 1.0]:
		c.vboxc(p + b.x * (side * 0.184), Vector3(0.037, 0.132, 0.187), &"steel", b)
		c.vboxc(p + b.z * (side * 0.085) - b.y * 0.06, Vector3(0.397, 0.019, 0.019), &"trim_light", b)
		for x: float in [-0.093, 0.093]:
			c.vboxc(p + b.x * x + b.z * (side * 0.085), Vector3(0.012, 0.122, 0.012), &"trim", b)
		c.vboxc(p + b.x * (side * 0.093) - b.y * 0.062, Vector3(0.012, 0.012, 0.168), &"trim", b)

static func puddle(c: ChunkBase, x: float, z: float, w: float, d: float, y := 0.0, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	_mask_quad(c, Vector3(x, y + 0.009, z), b.x * w * 0.65, b.z * d * 0.65, &"wet_film")

# ---- street kit ---------------------------------------------------------------------------------------------------------
## Shaped to fit exactly inside a cover block (base = bottom center, size = collision box). The long axis may be x or z.
static func dumpster(c: ChunkBase, base: Vector3, size: Vector3, mat: StringName = &"paint_green") -> void:
	var yaw := PI * 0.5 if size.x > size.z else 0.0
	var b := Basis(Vector3.UP, yaw)
	var w := minf(size.x, size.z)
	var l := maxf(size.x, size.z)
	var h := size.y
	c.vboxc(base + b * Vector3(0, 0.22 + (h - 0.4) * 0.5, 0), Vector3(w, h - 0.4, l), mat, b)
	c.vboxc(base + b * Vector3(0, h - 0.13, 0), Vector3(w + 0.02, 0.1, l + 0.02), &"steel", b)
	c.vboxc(base + b * Vector3(0, h - 0.04, -l * 0.12), Vector3(w * 0.96, 0.08, l * 0.76), &"paint_blue" if mat == &"paint_green" else &"paint_green", b)
	for sx in [-0.4, 0.4]:
		for sz in [-0.38, 0.38]:
			c.vboxc(base + b * Vector3(sx * w, 0.11, sz * l), Vector3(0.1, 0.22, 0.1), &"steel", b)
	for i in 3:
		c.vboxc(base + b * Vector3(0, 0.38 + i * 0.28, l * 0.5 + 0.01), Vector3(w * 0.96, 0.05, 0.03), &"steel", b)
	c.vboxc(base + b * Vector3(w * 0.5 + 0.01, h * 0.5, 0), Vector3(0.03, 0.18, l * 0.5), &"paint_white", b)

static func jersey(c: ChunkBase, base: Vector3, size: Vector3) -> void:
	var l := size.z
	c.vbox(base, Vector3(size.x, 0.25, l), &"concrete")
	c.vbox(base + Vector3(0, 0.25, 0), Vector3(size.x * 0.66, size.y * 0.5, l), &"concrete")
	c.vbox(base + Vector3(0, 0.25 + size.y * 0.5, 0), Vector3(size.x * 0.4, size.y - 0.25 - size.y * 0.5, l), &"concrete")
	c.vbox(base + Vector3(0, size.y - 0.02, 0), Vector3(size.x * 0.42, 0.03, l * 0.98), &"hazard")

static func container_detail(c: ChunkBase, base: Vector3, size: Vector3, end_dir := 1.0) -> void:
	# size = collision box (x width, y height, z length); doors on the +/-z end
	var ze := end_dir * (size.z * 0.5 + 0.015)
	# Frame of the long sides: rails, corner posts and ribs, the coloured sheet stays visible between them.
	for sx in [-0.5, 0.5]:
		for y: float in [0.0, size.y - 0.14]:
			c.vbox(base + Vector3(sx * size.x, y, 0), Vector3(0.12, 0.16, size.z + 0.04), &"steel")
		for sz in [-0.5, 0.5]:
			c.vbox(base + Vector3(sx * size.x, 0, sz * (size.z - 0.12)), Vector3(0.14, size.y + 0.02, 0.18), &"steel")
	c.vbox(base + Vector3(0, size.y, 0), Vector3(size.x + 0.02, 0.08, size.z + 0.04), &"steel")
	for sx in [-0.17, 0.17]:
		c.vbox(base + Vector3(sx * size.x, 0.1, ze), Vector3(0.05, size.y - 0.2, 0.04), &"steel_light")
	c.vbox(base + Vector3(0, size.y * 0.5 - 0.1, ze), Vector3(size.x - 0.2, 0.06, 0.04), &"steel_light")
	c.vbox(base + Vector3(0, size.y * 0.5 + 0.18, ze), Vector3(size.x - 0.2, 0.06, 0.04), &"steel_light")

## Facade window, flush on a wall. c0 = center on the wall plane, n = outward normal (axis aligned), w along the wall.
static func window(c: ChunkBase, c0: Vector3, w: float, h: float, n: Vector3, lit := false) -> void:
	var b := Basis(Vector3.UP, atan2(-n.z, n.x))
	c.vboxc(c0 + b * Vector3(0.03, 0, 0), Vector3(0.06, h, w), &"lamp_dim" if lit else &"glass_dark", b)
	c.vboxc(c0 + b * Vector3(0.07, h * 0.5 + 0.06, 0), Vector3(0.14, 0.12, w + 0.3), &"concrete", b)
	c.vboxc(c0 + b * Vector3(0.09, -h * 0.5 - 0.05, 0), Vector3(0.18, 0.1, w + 0.3), &"concrete", b)
	c.vboxc(c0 + b * Vector3(0.07, 0, 0), Vector3(0.04, h, 0.05), &"steel", b)
	# Butt both transoms against the uninterrupted center mullion.
	for side: float in [-1, 1]:
		var span := (w - 0.05) * 0.5
		c.vboxc(c0 + b * Vector3(0.07, 0, side * (span + 0.05) * 0.5), Vector3(0.04, 0.05, span), &"steel", b)

## Row/column grid of windows on a facade: origin = lower-left corner on the wall plane, step along the wall direction `along`.
static func windows(c: ChunkBase, origin: Vector3, along: Vector3, count: int, pitch: float, floors: Array, n: Vector3, w := 1.3, h := 1.5, skip := []) -> void:
	for i in count:
		if skip.has(i):
			continue
		for y in floors:
			window(c, origin + along * (pitch * i) + Vector3(0, y, 0), w, h, n, (i * 7 + int(y * 3)) % 5 == 0)
## Street lamp arm + head on an existing pole top (pole center at base, height h). side = -1/+1 arm direction toward the road.
static func street_arm(c: ChunkBase, pole_top: Vector3, toward: float, lit: bool) -> void:
	var tip := pole_top + Vector3(toward * 2.0, 0.35, 0)
	c.vbar(pole_top - Vector3(0, 0.15, 0), tip, 0.1, &"steel")
	c.vbar(pole_top - Vector3(0, 0.9, 0), pole_top + Vector3(toward * 0.9, 0.1, 0), 0.06, &"steel")
	c.vboxc(tip + Vector3(toward * 0.25, 0.0, 0), Vector3(0.8, 0.14, 0.3), &"steel")
	c.vboxc(tip + Vector3(toward * 0.25, -0.09, 0), Vector3(0.66, 0.05, 0.24), &"lamp_warm" if lit else &"glass_dark")

static func car(c: ChunkBase, x: float, z: float, mat: StringName) -> void:
	# fits the two collision boxes of the street car (1.9 x 0.9 x 4.4 body, 1.7 x 0.7 x 2.3 cabin at z-0.2)
	c.vbox(Vector3(x, 0.28, z), Vector3(1.88, 0.52, 4.38), mat)
	c.vbox(Vector3(x, 0.8, z + 0.95), Vector3(1.84, 0.1, 1.2), mat)               # hood (rear side)
	c.vbox(Vector3(x, 0.8, z - 1.45), Vector3(1.84, 0.1, 0.95), mat)              # trunk
	c.vbox(Vector3(x, 0.8, z - 0.2), Vector3(1.8, 0.08, 2.0), mat)
	c.vboxc(Vector3(x, 1.2, z - 0.1), Vector3(1.66, 0.62, 1.55), mat)
	c.vboxc(Vector3(x, 1.2, z - 0.1), Vector3(1.7, 0.4, 1.4), &"glass_dark")
	c.vboxc(Vector3(x, 1.18, z + 0.78), Vector3(1.6, 0.04, 0.9), &"glass_dark", Basis(Vector3.RIGHT, 0.62))
	c.vboxc(Vector3(x, 1.18, z - 0.98), Vector3(1.6, 0.04, 0.8), &"glass_dark", Basis(Vector3.RIGHT, -0.7))
	c.vbox(Vector3(x, 1.46, z - 0.1), Vector3(1.5, 0.05, 1.2), mat)
	c.vbox(Vector3(x, 0.12, z + 2.13), Vector3(1.9, 0.26, 0.14), &"cable")
	c.vbox(Vector3(x, 0.12, z - 2.13), Vector3(1.9, 0.26, 0.14), &"cable")
	for sx in [-0.62, 0.62]:
		c.vbox(Vector3(x + sx, 0.44, z + 2.2), Vector3(0.3, 0.1, 0.04), &"lamp_white")
		c.vbox(Vector3(x + sx, 0.44, z - 2.2), Vector3(0.3, 0.1, 0.04), &"lamp_red")
	for sx in [-1.0, 1.0]:
		for zz in [-1.35, 1.35]:
			var wb := Basis(Vector3.FORWARD, PI * 0.5)
			c.vcyl(Vector3(x + sx * 0.9 - 0.14, 0.34, z + zz), 0.34, 0.28, &"rubber", 12, wb)

## Round pipe with collar rings every `spacing` m (use for vertical runs).
static func pipe_collars(c: ChunkBase, a: Vector3, b: Vector3, r := 0.09, mat: StringName = &"steel_light", spacing := 2.4) -> void:
	c.vpipe(a, b, r, mat)
	var n := maxi(1, int(a.distance_to(b) / spacing))
	var d := (b - a).normalized()
	var ref := Vector3.RIGHT if absf(d.x) < 0.95 else Vector3.FORWARD
	var x := ref.cross(d).normalized()
	var z := x.cross(d).normalized()
	for i in n + 1:
		var pt := a.lerp(b, (float(i) + 0.5) / (n + 1))
		c.append_collar(pt, Basis(x, d, z), r * 1.35)

static func hazard_edge(c: ChunkBase, x0: float, x1: float, z: float, y: float) -> void:
	c.vbox(Vector3((x0 + x1) * 0.5, y, z), Vector3(x1 - x0, 0.015, 0.22), &"hazard")

## Append a plane with its face normal pointing away from the solid's centre.
static func _facet(surface: Dictionary, center: Vector3, p: Vector3, u: Vector3, v: Vector3, triangle := false) -> void:
	var n := u.cross(v).normalized()
	if n.dot(p) < 0:
		n = -n
		var tmp := u
		u = v
		v = tmp
	var i: int = surface["v"].size()
	var start := center + p
	surface["v"].append_array(PackedVector3Array([start, start + u, start + v]))
	surface["n"].append_array(PackedVector3Array([n, n, n]))
	surface["i"].append_array(PackedInt32Array([i, i + 2, i + 1]))
	if not triangle:
		surface["v"].append(start + u + v)
		surface["n"].append(n)
		surface["i"].append_array(PackedInt32Array([i + 1, i + 2, i + 3]))

## Six panels, twelve bevels and eight corner facets. The caller owns the collision envelope.
static func bevel_box(c: ChunkBase, center: Vector3, size: Vector3, mat: StringName, bevel := 0.035, basis := Basis.IDENTITY) -> void:
	var h := size * 0.5
	var cut := minf(bevel, h[h.min_axis_index()] * 0.9)
	if cut <= 0.0:
		ChunkBase.append_box(c._surf(mat), Transform3D(basis, center), size)
		return
	var q := h - Vector3.ONE * cut
	var surface := c._surf(mat)
	for i in 3:
		var j := (i + 1) % 3
		var k := (i + 2) % 3
		var y := basis[j]
		var z := basis[k]
		for s: float in [-1.0, 1.0]:
			var x := basis[i] * s
			var edge := x * h[i] - z * q[k]
			# The six flat faces keep out of the planes of their neighbours like plain boxes do. Gun parts (no room) are too fine for that.
			var out := Vector3.ZERO if c.chunk_id == &"" and size[size.max_axis_index()] < 0.35 else x * (ChunkBase._face_lift(c._layers, i * 2 + int(s < 0.0), AABB(center - q + x * h[i] + (q * basis[i].abs()), (q - q * basis[i].abs()) * 2.0)) if basis == Basis.IDENTITY \
				else ChunkBase.plane_lift(c._layers, x, center + x * h[i], y * q[j], z * q[k]))
			_facet(surface, center, edge - y * q[j] + out, y * (2 * q[j]), z * (2 * q[k]))
			for t: float in [-1.0, 1.0]:
				_facet(surface, center, edge + y * (t * q[j]), (y * t - x) * cut, z * (2 * q[k]))
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var p := basis * (Vector3(sx, sy, sz) * q)
				var dx := basis.x * (sx * cut)
				_facet(surface, center, p + dx, basis.y * (sy * cut) - dx, basis.z * (sz * cut) - dx, true)

## The grate top is flush with center. Its dark channel closes the view 8 cm below the walking surface.
static func trench_drain(c: ChunkBase, center: Vector3, length := 2.0, width := 0.28, yaw := 0.0) -> void:
	var basis := Basis(Vector3.UP, yaw)
	ChunkBase.append_box(c._surf(&"cable"), Transform3D(basis, center - Vector3.UP * 0.073), Vector3(length - 0.02, 0.014, width - 0.02))
	for sign_: float in [-1.0, 1.0]:
		var edge := center + basis.z * (sign_ * (width * 0.5 - 0.014))
		bevel_box(c, edge - Vector3.UP * 0.04, Vector3(length, 0.08, 0.028), &"trim_light", 0.005, basis)
	var bars := maxi(2, roundi(length / 0.068))
	for i in bars:
		var p := center + basis.x * (((i + 0.5) / bars - 0.5) * length)
		c.vboxc(p - Vector3.UP * 0.013, Vector3(0.032, 0.026, width - 0.056), &"steel_light", basis)

## The stem starts at the pipe. The wheel faces along axis.
static func valve(c: ChunkBase, p: Vector3, axis := Vector3.UP, radius := 0.16) -> void:
	if radius <= 0.0 or axis.is_zero_approx():
		return
	var up := axis.normalized()
	var x := (Vector3.RIGHT if absf(up.x) < 0.95 else Vector3.FORWARD).cross(up).normalized()
	var b := Basis(x, up, x.cross(up))
	var center := p + up * (1.45 * radius)
	c.vcyl(p, radius * 0.56, radius * 0.25, &"steel", 10, b)
	c.vcyl(p + up * (radius * 0.25), radius * 0.30, radius * 0.49, &"pipe_brass", 6, b)
	c.vcyl(p + up * (radius * 0.74), radius * 0.12, radius * 0.70, &"trim_light", 8, b)
	c.vcyl(center - up * (radius * 0.12), radius * 0.21, radius * 0.24, &"paint_red", 10, b)
	c.vcyl(center + up * (radius * 0.12), radius * 0.14, radius * 0.10, &"trim_light", 6, b)
	for side: Vector3 in [x, b.z]:
		c.vpipe(center - side * radius, center + side * radius, radius * 0.059, &"paint_red", 6)
	var rim := c._surf(&"paint_red")
	var base: int = rim["v"].size()
	for i in 20:
		var a := TAU * i / 20
		var spoke := x * cos(a) + b.z * sin(a)
		for j in 6:
			var t := TAU * j / 6
			var n := spoke * cos(t) + up * sin(t)
			rim["v"].append(center + (spoke + n * 0.082) * radius)
			rim["n"].append(n)
			var k := base + i * 6
			var next := base + ((i + 1) % 20) * 6
			var j1 := (j + 1) % 6
			rim["i"].append_array(PackedInt32Array([k + j, next + j, k + j1, next + j, next + j1, k + j1]))

## One shared surface per chunk. Only cast onto a matching horizontal floor, never across a void.
static func contact(c: ChunkBase, base: Vector3, size: Vector3, yaw := 0.0) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var u := basis.x * (size.x * 0.5 + minf(size.x * 0.24, 0.42))
	var v := basis.z * (size.z * 0.5 + minf(size.z * 0.24, 0.42))
	for col: Array in c._cols:
		var inv: Transform3D = col[0]
		var h: Vector3 = col[1]
		var p := inv * base
		if absf(p.y - h.y) > 0.012 or inv.basis.y.y < 0.99999:
			continue
		var required := p.abs() + (inv.basis * u).abs() + (inv.basis * v).abs()
		if required.x <= h.x and required.z <= h.z:
			_mask_quad(c, base + Vector3.UP * (h.y - p.y + 0.003), u, v, &"contact")
			return

## Match the authored collision envelope without importing extra convex blockers.
static func kit(c: ChunkBase, id: StringName, base: Vector3, size: Vector3, sideways := false, yaw := 0.0) -> void:
	var prop := PropLibrary.get_default().get_def(id)
	assert(prop.origin in ["base", "top"])
	var local_size := Vector3(size.z, size.y, size.x) if sideways else size
	var angle := (PI / 2 if sideways else 0.0) + yaw
	var model: Node3D
	if id in Freight.LOADS:
		var load_model := Freight.instance(id, local_size, angle)
		local_size = load_model.scale * load_model.mesh.get_aabb().size
		model = load_model
	else:
		model = prop.instantiate()
		if model == null:
			push_warning("prop %s did not load, skipped" % id)
			return
		for body in model.find_children("*", "CollisionObject3D", true, false):
			body.free()
		model.rotation.y = angle
		model.scale = local_size / prop.size
	model.position = base
	c.add_child(model)
	c._register_kit(model, id)
	if prop.origin == "base" and prop.category != &"light" and size.y > 0.2:
		c._kits.back()["footprint"] = local_size

## Natural-proportion prop (uniform scale s) for cargo variety; yaw in radians. Visual only.
static func kit_uniform(c: ChunkBase, id: StringName, base: Vector3, s: float, yaw := 0.0) -> void:
	var prop := PropLibrary.get_default().get_def(id)
	kit(c, id, base, prop.size * s, false, yaw)

## Structural-bay window: dark glass in a 3 x 2 pane grid, only some panes carry a dim glow (dirty glass, not one luminous panel).
static func bay_window(c: ChunkBase, c0: Vector3, w: float, h: float, n: Vector3, seed_ := 0) -> void:
	var b := Basis(Vector3.UP, atan2(-n.z, n.x))
	c.vboxc(c0 + b * Vector3(0.01, 0, 0), Vector3(0.1, h, w), &"glass_dark", b)            # set 4 cm into the wall, no gap behind it
	var pw := w / 3.0
	var ph := h / 2.0
	for i in 3:
		for j in 2:
			var h_ := (seed_ * 31 + i * 17 + j * 7) % 5
			if (j == 1 and h_ != 0) or (j == 0 and h_ == 1):
				var center := c0 + b * Vector3(0.067, (j - 0.5) * ph, (i - 1) * pw)
				_mask_quad(c, center, -b.z * (pw - 0.1) * 0.5, -b.y * (ph - 0.1) * 0.5, &"pane_warm")
	c.vboxc(c0 + b * Vector3(0.07, h * 0.5 + 0.06, 0), Vector3(0.14, 0.12, w + 0.3), &"concrete", b)
	c.vboxc(c0 + b * Vector3(0.09, -h * 0.5 - 0.05, 0), Vector3(0.18, 0.1, w + 0.3), &"concrete", b)
	for k in 3:
		c.vboxc(c0 + b * Vector3(0.07, 0, (k - 1) * pw), Vector3(0.05, 0.07, pw - 0.07), &"steel", b)
	for k in 4:
		c.vboxc(c0 + b * Vector3(0.07, 0, (k - 1.5) * pw), Vector3(0.05, h, 0.07), &"steel", b)

# ---- GP-2.6 interior kit (visual only: merges into the chunk's material meshes, no collision / markers) -------------------
## Keep the thin axis normal to the surface. Both wall orientations share a two-sided mask.
static func _patch(c: ChunkBase, ctr: Vector3, size: Vector3, mat: StringName = &"grime") -> void:
	var thin := size.min_axis_index()
	var u := Vector3.ZERO
	var v := Vector3.ZERO
	u[(thin + 2) % 3] = 0.5
	v[(thin + 1) % 3] = 0.5
	_mask_quad(c, ctr, u * size, v * size, &"stain_heavy" if mat == &"grime_heavy" else &"stain")

## Batched UV quads use separate keys so untextured props keep their original vertex format.
static func _mask_quad(c: ChunkBase, ctr: Vector3, u: Vector3, v: Vector3, mat: StringName) -> void:
	var e := c._surf(mat)
	if not e.has("uv"):
		e["uv"] = PackedVector2Array()
	var i: int = e["v"].size()
	var n := v.cross(u).normalized()
	e["v"].append_array(PackedVector3Array([ctr - u - v, ctr - u + v, ctr + u + v, ctr + u - v]))
	e["n"].append_array(PackedVector3Array([n, n, n, n]))
	e["uv"].append_array(PackedVector2Array([Vector2.ZERO, Vector2.DOWN, Vector2.ONE, Vector2.RIGHT]))
	e["i"].append_array(PackedInt32Array([i, i + 2, i + 1, i, i + 3, i + 2]))

## Deterministic 0..1 hash for streak placement (same chunk = same grime, no RNG state).
static func _h(a: float, b := 0.0) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)

## Dressed side wall: baseboard, dado panel + cap rail, crown, steel pilasters with base plates and grime streaks.
## xin = x of the inner wall face, inward = +1 when the room lies toward +x (west wall) else -1.
static func side_wall(c: ChunkBase, xin: float, inward: float, z0: float, z1: float, y0: float, y1: float, dado: StringName, dado_h := 1.15, step := 3.2, pil: StringName = &"trim", grime := true) -> void:
	var l := z1 - z0
	var zc := (z0 + z1) * 0.5
	var s := inward
	c.vboxc(Vector3(xin + s * 0.05, y0 + 0.09, zc), Vector3(0.10, 0.18, l), &"trim")
	c.vboxc(Vector3(xin + s * 0.025, y0 + dado_h * 0.5, zc), Vector3(0.05, dado_h, l), dado)
	c.vboxc(Vector3(xin + s * 0.06, y0 + dado_h + 0.03, zc), Vector3(0.12, 0.06, l), &"trim_light")
	c.vboxc(Vector3(xin + s * 0.07, y1 - 0.09, zc), Vector3(0.14, 0.18, l), &"trim")
	var n := maxi(1, int(l / step))
	for i in n + 1:
		var z := z0 + l * float(i) / n
		z = clampf(z, z0 + 0.2, z1 - 0.2)
		c.vboxc(Vector3(xin + s * 0.09, (y0 + y1) * 0.5, z), Vector3(0.18, y1 - y0, 0.3), pil)
		c.vboxc(Vector3(xin + s * 0.12, y0 + 0.07, z), Vector3(0.24, 0.14, 0.42), &"trim_light")
		c.vboxc(Vector3(xin + s * 0.12, y1 - 0.25, z), Vector3(0.24, 0.1, 0.4), &"trim_light")
		if grime:
			var gh := 1.4 + _h(z, xin) * (y1 - y0 - 1.6)
			_patch(c, Vector3(xin + s * 0.011, y1 - gh * 0.5 - 0.2, z + 0.45 + _h(z) * 0.3), Vector3(0.004, gh, 0.22 + _h(z, 3.0) * 0.4))
	if grime:
		var m := maxi(2, int(l / 2.4))
		for i in m:
			var z := z0 + (i + 0.5) * l / m
			_patch(c, Vector3(xin + s * 0.011, y0 + 0.5 + _h(z, 5.0) * 0.4, z), Vector3(0.004, 0.9 + _h(z, 7.0) * 0.8, 0.9 + _h(z, 2.0) * 1.2))

## Door surround on a z wall (room side): header plate, jamb strips, exit sign. zface = z of the wall face, into = +/-1 toward the room.
static func door_surround(c: ChunkBase, dx: float, zface: float, into: float, y0: float, w: float, h: float, sign_lit := true) -> void:
	var out := Vector3.BACK * into
	var foot := Vector3(dx, y0, zface)
	var lintel := foot + Vector3.UP * h
	# All profiles remain outside the doorway. Their flanges overlap the frame built into wall_z.
	bevel_box(c, lintel + Vector3.UP * 0.145 + out * 0.084, Vector3(w + 0.73, 0.29, 0.17), &"trim", 0.026)
	c.vboxc(lintel + Vector3.UP * 0.053 + out * 0.176, Vector3(w + 0.51, 0.029, 0.025), &"steel_light")
	for side: float in [-1.0, 1.0]:
		var edge := Vector3.RIGHT * side
		var jamb := foot + edge * (w * 0.5 + 0.19)
		bevel_box(c, jamb + Vector3.UP * (h * 0.5) + out * 0.078, Vector3(0.268, h, 0.156), &"trim", 0.025)
		c.vboxc(jamb + Vector3.UP * (h * 0.5) - edge * 0.077 + out * 0.164, Vector3(0.033, h, 0.03), &"steel_light")
		c.vboxc(jamb + Vector3.UP * (h * 0.5) + edge * 0.064 + out * 0.158, Vector3(0.058, h, 0.012), &"cable")
		# Sacrificial kick plates, bolted into the steel, carry only one narrow warning band.
		bevel_box(c, jamb + Vector3.UP * 0.38 + out * 0.128, Vector3(0.326, 0.76, 0.246), &"steel", 0.025)
		c.vboxc(jamb + Vector3.UP * 0.532 + out * 0.259, Vector3(0.263, 0.117, 0.019), &"paint_yellow")
		for height: float in [0.102, 0.667]:
			c.vpipe(jamb + Vector3.UP * height + out * 0.248, jamb + Vector3.UP * height + out * 0.269, 0.023, &"trim", 6)
		c.vboxc(jamb + Vector3.UP * (h - 0.205) + out * 0.164, Vector3(0.171, 0.283, 0.055), &"steel")
	if sign_lit and not c.is_way_in(foot):
		var head := lintel + Vector3.UP * 0.174
		bevel_box(c, head + out * 0.194, Vector3(0.726, 0.196, 0.096), &"cable", 0.019)
		c.vboxc(head + out * 0.249, Vector3(0.583, 0.105, 0.021), &"lamp_green")
		c.vboxc(head + Vector3.UP * 0.1 + out * 0.227, Vector3(0.752, 0.023, 0.128), &"steel")

## I-beam across the ceiling (x0..x1) at z, underside at y_top.
static func ceiling_beam(c: ChunkBase, x0: float, x1: float, z: float, y_top: float, depth := 0.3, flange := 0.22, mat: StringName = &"trim") -> void:
	var xc := (x0 + x1) * 0.5
	c.vboxc(Vector3(xc, y_top - depth * 0.5, z), Vector3(x1 - x0, depth, 0.05), mat)
	for yy in [y_top - depth + 0.02, y_top - 0.02]:
		c.vboxc(Vector3(xc, yy, z), Vector3(x1 - x0, 0.04, flange), mat)

## Pipe hung from the ceiling with clamps and straps. a/b at pipe centre height.
static func hung_pipe(c: ChunkBase, a: Vector3, b: Vector3, r: float, mat: StringName, y_ceil: float, spacing := 1.9, collars := true) -> void:
	c.vpipe(a, b, r, mat)
	var axis := b - a
	var length := axis.length()
	if length < 0.01:
		return
	axis /= length
	var n := maxi(1, int(length / spacing))
	for i in n + 1:
		var pt := a.lerp(b, (float(i) + 0.5) / (n + 1))
		var seat := Vector3(pt.x, y_ceil, pt.z)
		if collars:
			c.vpipe(pt - axis * 0.035, pt + axis * 0.035, r + 0.021, &"trim_light", 10)
		c.vbar(pt + Vector3.UP * (r - 0.005), seat, 0.025, &"trim")
		c.vboxc(seat - Vector3.UP * 0.014, Vector3(0.15, 0.028, 0.101), &"steel")

## Pipe along a wall (axis along z) held by wall brackets. wall_x = x of the wall face, inward = +/-1.
static func wall_pipe(c: ChunkBase, wall_x: float, inward: float, y: float, z0: float, z1: float, r: float, mat: StringName, off := 0.16) -> void:
	var x := wall_x + inward * (off + r)
	c.vpipe(Vector3(x, y, z0), Vector3(x, y, z1), r, mat, 8)
	var n := maxi(1, int(absf(z1 - z0) / 1.8))
	for i in n + 1:
		var z := lerpf(z0, z1, float(i) / n)
		var bracket := Vector3(wall_x, y, z)
		c.vboxc(bracket + Vector3.RIGHT * (inward * 0.014), Vector3(0.028, 0.178, 0.14), &"steel")
		c.vbar(bracket, Vector3(x - inward * r, y, z), 0.041, &"trim")
		c.vpipe(Vector3(x, y, z - 0.03), Vector3(x, y, z + 0.03), r + 0.019, &"trim_light", 10)

## Painted floor lane line (flat, 0.006 high).
static func lane(c: ChunkBase, x: float, z0: float, z1: float, w := 0.12, y := 0.0, mat: StringName = &"paint_yellow") -> void:
	if c.bare or (y < 0.1 and mat in [&"paint_yellow", &"paint_white"] and c.fx_biome() != &"street"):     # guide lines only on a real street
		return
	c.vboxc(Vector3(x, y + 0.004, (z0 + z1) * 0.5), Vector3(w, 0.006, absf(z1 - z0)), mat)

static func lane_x(c: ChunkBase, z: float, x0: float, x1: float, w := 0.12, y := 0.0, mat: StringName = &"paint_yellow") -> void:
	if c.bare or (y < 0.1 and mat in [&"paint_yellow", &"paint_white"] and c.fx_biome() != &"street"):     # guide lines only on a real street
		return
	c.vboxc(Vector3((x0 + x1) * 0.5, y + 0.004, z), Vector3(absf(x1 - x0), 0.006, w), mat)

## Floor stain: dark irregular patch.
static func stain(c: ChunkBase, x: float, z: float, w: float, d: float, y := 0.0, heavy := false) -> void:
	_patch(c, Vector3(x, y + 0.006, z), Vector3(w, 0.002, d), &"grime_heavy" if heavy else &"grime")
	_patch(c, Vector3(x + w * 0.15, y + 0.007, z - d * 0.1), Vector3(w * 0.6, 0.002, d * 0.7))

## Vertical tank in a steel cage frame (fits a square collision footprint of side `s`).
static func tank_caged(c: ChunkBase, base: Vector3, s: float, h: float, mat: StringName = &"steel_light") -> void:
	var r := s * 0.5 - 0.2
	c.vbox(base, Vector3(s, 0.35, s), &"concrete_dark")
	c.vcyl(base + Vector3(0, 0.35, 0), r, h - 0.7, mat, 20)
	c.vcyl(base + Vector3(0, h - 0.35, 0), r * 0.97, 0.35, &"steel", 20, Basis.IDENTITY, r * 0.55)
	var rings := maxi(2, int(h / 1.6))
	for i in rings:
		c.vcyl(base + Vector3(0, 0.9 + i * (h - 1.6) / rings, 0), r * 1.03, 0.09, &"trim", 20)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			c.vboxc(base + Vector3(sx * (s * 0.5 - 0.09), h * 0.5, sz * (s * 0.5 - 0.09)), Vector3(0.18, h, 0.18), &"trim")
	for k in 3:
		var y := h * (0.25 + k * 0.28)
		for sx in [-1.0, 1.0]:
			c.vboxc(base + Vector3(sx * (s * 0.5 - 0.09), y, 0), Vector3(0.1, 0.1, s - 0.2), &"trim_light")
		for sz in [-1.0, 1.0]:
			c.vboxc(base + Vector3(0, y, sz * (s * 0.5 - 0.09)), Vector3(s - 0.2, 0.1, 0.1), &"trim_light")
	ladder(c, base + Vector3(0, 0, s * 0.5 + 0.05), h - 0.4, 0.0)
	pipe_run(c, base + Vector3(r * 0.5, h - 0.04, 0), base + Vector3(r * 0.5, h + 0.9, 0), 0.07, &"steel_light", 5.0)
	c.vpipe(base + Vector3(-r * 0.6, 0.5, -r * 0.7), base + Vector3(-r * 0.6, 0.5, -r - 0.9), 0.06, &"rust")
	c.vcyl(base + Vector3(-r * 0.6, 0.0, -r - 0.9), 0.1, 0.5, &"steel", 8)
	c.vboxc(base + Vector3(0, h * 0.35, -r * 0.94), Vector3(0.5, 0.55, r * 0.14), &"grime")

## Mixed cargo block: cols x rows grid of 1.2 m cells (props picked per cell), `levels` high. base = bottom centre of the footprint.
## The caller owns the matching cover_col/colbox of size (cols*cw, levels*ch, rows*cd).
static func cargo_block(c: ChunkBase, base: Vector3, cols: int, rows: int, levels: int, seed_ := 0, cw := 1.2, cd := 1.2, ch := 1.1) -> void:
	var goods: Array[StringName] = [&"ibc_tote", &"pallet_drums", &"pallet_boxes", &"ibc_tote", &"pallet_drums"]
	for lv in levels:
		for ix in cols:
			for iz in rows:
				var k := (seed_ + ix * 3 + iz * 5 + lv * 7) % goods.size()
				var p := base + Vector3((ix - (cols - 1) * 0.5) * cw, lv * ch, (iz - (rows - 1) * 0.5) * cd)
				kit(c, goods[k], p, Vector3(cw - 0.03, ch, cd - 0.03), false, (_h(ix + seed_, iz) - 0.5) * 0.18)

## Like bay_window but the lit panes are cool daylight (clerestory), with a denser lit pattern.
static func bay_window_cool(c: ChunkBase, c0: Vector3, w: float, h: float, n: Vector3, seed_ := 0) -> void:
	var b := Basis(Vector3.UP, atan2(-n.z, n.x))
	c.vboxc(c0 + b * Vector3(0.01, 0, 0), Vector3(0.1, h, w), &"glass_dark", b)            # set 4 cm into the wall, no gap behind it
	var cols := 4
	var pw := w / cols
	for i in cols:
		var lit := (seed_ * 13 + i * 5) % 4 != 0
		if lit:
			var center := c0 + b * Vector3(0.067, 0.0, (i - (cols - 1) * 0.5) * pw)
			_mask_quad(c, center, -b.z * (pw - 0.12) * 0.5, -b.y * (h - 0.22) * 0.5, &"pane_cool")
	c.vboxc(c0 + b * Vector3(0.07, h * 0.5 + 0.06, 0), Vector3(0.14, 0.12, w + 0.3), &"trim", b)
	c.vboxc(c0 + b * Vector3(0.09, -h * 0.5 - 0.05, 0), Vector3(0.18, 0.1, w + 0.3), &"trim", b)
	for k in cols + 1:
		c.vboxc(c0 + b * Vector3(0.07, 0, (k - cols * 0.5) * pw), Vector3(0.05, h, 0.07), &"trim", b)
	for k in cols:
		var center_z := (k - (cols - 1) * 0.5) * pw
		c.vboxc(c0 + b * Vector3(0.07, 0, center_z), Vector3(0.05, 0.07, pw - 0.07), &"trim", b)

## Roof truss across x0..x1 at z: top and bottom chord, zigzag web, king post. y_top = underside of the roof.
static func truss_span(c: ChunkBase, x0: float, x1: float, z: float, y_top: float, depth := 2.0, mat: StringName = &"trim") -> void:
	var yb := y_top - depth
	c.vbar(Vector3(x0, y_top - 0.08, z), Vector3(x1, y_top - 0.08, z), 0.16, mat, 0.16)
	c.vbar(Vector3(x0, yb, z), Vector3(x1, yb, z), 0.14, mat, 0.14)
	var n := maxi(4, int((x1 - x0) / 3.0))
	for i in n:
		var xa := lerpf(x0, x1, float(i) / n)
		var xb := lerpf(x0, x1, float(i + 1) / n)
		if i % 2 == 0:
			c.vbar(Vector3(xa, yb, z), Vector3(xb, y_top - 0.08, z), 0.08, mat)
		else:
			c.vbar(Vector3(xa, y_top - 0.08, z), Vector3(xb, yb, z), 0.08, mat)
		c.vbar(Vector3(xa, yb, z), Vector3(xa, y_top - 0.08, z), 0.06, mat)
	c.vbar(Vector3(x1, yb, z), Vector3(x1, y_top - 0.08, z), 0.06, mat)
