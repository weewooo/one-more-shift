class_name DressD
extends RefCounted
## Interior fittings and guards shared by the corridor and shaft chunks.

## Keep the deck edge closed to navigation. Only the steel blocks a ray.
static func guard(c: ChunkBase, a: Vector3, b: Vector3) -> void:
	var run := b - a
	var mid := (a + b) * 0.5
	c._nav_box(Transform3D(Basis.IDENTITY, mid + Vector3.UP * 0.51), run.abs() + Vector3(0.06, 1.02, 0.06))
	var n := ceili(run.length() / 1.55)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		c.box(p, Vector3(0.06, 1.0, 0.06), &"steel")
		c.vbox(p + Vector3.UP * 0.82, Vector3(0.065, 0.09, 0.065), &"paint_yellow")
	for y in [0.47, 1.0]:
		c.vpipe(a + Vector3.UP * y, b + Vector3.UP * y, 0.035, &"steel_light")
		c.colbox(mid + Vector3.UP * (y - 0.035), run.abs().max(Vector3.ONE * 0.07))
	c.box(mid, run.abs().max(Vector3(0.05, 0.14, 0.05)), &"trim")

## Twin tubes, housing and end caps, mounted directly below a ceiling or girder.
static func strip_light(c: ChunkBase, mount: Vector3, lamp: StringName) -> void:
	c.vboxc(mount + Vector3.DOWN * 0.05, Vector3(1.32, 0.1, 0.32), &"trim")
	for s in [-1.0, 1.0]:
		c.vboxc(mount + Vector3(0.6 * s, -0.13, 0), Vector3(0.06, 0.1, 0.29), &"trim_light")
		c.vpipe(mount + Vector3(-0.6, -0.14, 0.075 * s), mount + Vector3(0.6, -0.14, 0.075 * s), 0.033, lamp)

## Louvered intake mounted on an x-facing wall.
static func grille(c: ChunkBase, p: Vector3, inward: float, w: float, h: float) -> void:
	c.vboxc(p + Vector3.RIGHT * inward * 0.035, Vector3(0.07, h, w), &"trim_light")
	c.vboxc(p + Vector3.RIGHT * inward * 0.075, Vector3(0.02, h - 0.12, w - 0.12), &"cable")
	for i in 6:
		c.vboxc(p + Vector3(inward * 0.11, (i - 2.5) * (h - 0.18) / 6, 0), Vector3(0.11, 0.035, w - 0.16), &"steel", Basis(Vector3.BACK, -0.34 * inward))

# ---- painted steel column ------------------------------------------------------------------------------------------------
## Dressing for a square column (collision/body drawn by the caller in &"paint_blue"): corner angles, plinth, hazard band, collars.
static func column(c: ChunkBase, p: Vector3, s: float, h: float) -> void:
	c.vbox(p, Vector3(s + 0.22, 0.14, s + 0.22), &"concrete_dark")
	c.vbox(p + Vector3(0, 0.14, 0), Vector3(s + 0.04, 0.9, s + 0.04), &"paint_ochre")
	c.vbox(p + Vector3(0, 1.04, 0), Vector3(s + 0.08, 0.06, s + 0.08), &"trim_light")
	c.vbox(p + Vector3(0, 1.1, 0), Vector3(s + 0.04, 0.12, s + 0.04), &"paint_white")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			c.vboxc(p + Vector3(sx * s * 0.5, (1.22 + h - 0.5) * 0.5, sz * s * 0.5), Vector3(0.07, h - 1.72, 0.07), &"trim_light")
	c.vbox(p + Vector3(0, h - 0.62, 0), Vector3(s + 0.1, 0.12, s + 0.1), &"trim_light")
	c.vbox(p + Vector3(0, h - 0.5, 0), Vector3(s + 0.2, 0.5, s + 0.2), &"paint_blue")

# ---- lab -----------------------------------------------------------------------------------------------------------------
## Suspended ceiling: tile plane with a T-grid and recessed light panels. lamps = [[x, z, mat], ...].
static func drop_ceiling(c: ChunkBase, x0: float, x1: float, z0: float, z1: float, y: float, lamps: Array) -> void:
	var w := x1 - x0
	var l := z1 - z0
	var xc := (x0 + x1) * 0.5
	var zc := (z0 + z1) * 0.5
	c.boxc(Vector3(xc, y, zc), Vector3(w, 0.05, l), &"lab")
	for k in 4:
		c.vboxc(Vector3(x0 + w * (k + 0.5) / 4.0, y - 0.035, zc), Vector3(0.05, 0.03, l), &"paint_white")
	var n := int(l / 1.2)
	for i in n + 1:
		c.vboxc(Vector3(xc, y - 0.035, z0 + l * float(i) / n), Vector3(w, 0.03, 0.05), &"paint_white")
	for lp in lamps:
		var p := Vector3(lp[0], y - 0.05, lp[1])
		c.vboxc(p, Vector3(0.62, 0.04, 1.22), &"trim_light")
		c.vboxc(p + Vector3(0, -0.012, 0), Vector3(0.52, 0.03, 1.12), lp[2])

## Lab bench along a wall: wooden top, drawer block + modesty panel (solid look matching a cover box), monitor, lamp.
## Footprint: depth d (x), length l (z), against the wall at sx (-1 left / +1 right).
static func bench(c: ChunkBase, sx: float, xwall: float, z: float, d: float, l: float, with_lamp := false) -> void:
	var xc: float = xwall - sx * (d * 0.5 + 0.02)
	c.vbox(Vector3(xc, 0, z), Vector3(d, 0.7, l), &"paint_white")
	c.vbox(Vector3(xc, 0.7, z), Vector3(d + 0.05, 0.05, l + 0.05), &"wood")
	for k in 3:
		c.vboxc(Vector3(xc - sx * (d * 0.5 + 0.006), 0.15 + k * 0.2, z), Vector3(0.012, 0.15, l * 0.86), &"trim_light")
		c.vboxc(Vector3(xc - sx * (d * 0.5 + 0.03), 0.19 + k * 0.2, z), Vector3(0.04, 0.03, l * 0.24), &"trim")
	# monitor on a stand
	var mx: float = xc + sx * d * 0.1
	c.vbox(Vector3(mx, 0.75, z), Vector3(0.18, 0.02, 0.22), &"trim")
	c.vbox(Vector3(mx, 0.77, z), Vector3(0.05, 0.2, 0.05), &"trim")
	var face := -sx
	c.vboxc(Vector3(mx, 1.12, z), Vector3(0.04, 0.34, 0.6), &"trim")
	c.vboxc(Vector3(mx + face * 0.022, 1.12, z), Vector3(0.012, 0.29, 0.54), &"glass_dark")
	for k in 5:
		c.vboxc(Vector3(mx + face * 0.029, 1.20 - k * 0.04, z - 0.08), Vector3(0.004, 0.01, 0.19 + (k % 3) * 0.05), &"lamp_cool_dim")
	for k in 3:
		var sample := Vector3(xc + face * 0.12, 0.75, z - l * 0.34 + k * 0.1)
		c.vcyl(sample, 0.04, 0.14, &"paint_white", 8)
		c.vcyl(sample + Vector3.UP * 0.14, 0.035, 0.03, &"paint_blue", 8)
	c.vbox(Vector3(xc + face * d * 0.25, 0.75, z), Vector3(0.14, 0.015, 0.42), &"trim")
	if with_lamp:
		var lx: float = xc + sx * d * 0.25
		c.vbox(Vector3(lx, 0.75, z + l * 0.32), Vector3(0.14, 0.02, 0.14), &"trim")
		c.vbar(Vector3(lx, 0.77, z + l * 0.32), Vector3(lx + face * 0.12, 1.12, z + l * 0.32), 0.02, &"trim")
		c.vboxc(Vector3(lx + face * 0.16, 1.12, z + l * 0.32), Vector3(0.2, 0.04, 0.12), &"lamp_warm")

# ---- shaft ---------------------------------------------------------------------------------------------------------------
## Horizontal steel band across a side wall at height y (floor-level read in a tall shaft).
static func wall_band_x(c: ChunkBase, xface: float, nx: float, y: float, z0: float, z1: float) -> void:
	c.vboxc(Vector3(xface + nx * 0.05, y, (z0 + z1) * 0.5), Vector3(0.1, 0.22, z1 - z0), &"trim_light")

## Split low cladding and cross rails at the real opening, including elevated shaft doors.
static func face_wall(c: ChunkBase, zface: float, into: float, x0: float, x1: float, y0: float, y1: float, dado: StringName, bands: Array, step: float, door_y: float) -> void:
	var l := x1 - x0
	var n := maxi(1, int(l / step))
	for i in n + 1:
		var x := clampf(x0 + l * float(i) / n, x0 + 0.2, x1 - 0.2)
		if absf(x) < ChunkBase.DOOR_W * 0.5 + 0.2:
			continue
		c.vboxc(Vector3(x, (y0 + y1) * 0.5, zface + into * 0.09), Vector3(0.3, y1 - y0, 0.18), &"trim")
		c.vboxc(Vector3(x, y0 + 0.07, zface + into * 0.12), Vector3(0.42, 0.14, 0.24), &"trim_light")
	var rows := [[y0 + 0.09, 0.18, 0.10, &"trim"], [y0 + 0.7, 1.4, 0.05, dado],
		[y0 + 1.43, 0.06, 0.12, &"trim_light"], [y1 - 0.09, 0.18, 0.14, &"trim"]]
	for y in bands:
		rows.append([y, 0.22, 0.1, &"trim_light"])
	for row in rows:
		var p := Vector3(0, row[0], zface + into * row[2] * 0.5)
		if p.y + row[1] * 0.5 <= door_y or p.y - row[1] * 0.5 >= door_y + ChunkBase.DOOR_H:
			c.vboxc(p, Vector3(l, row[1], row[2]), row[3])
		else:
			var w := (l - ChunkBase.DOOR_W) * 0.5
			for side in [-1.0, 1.0]:
				c.vboxc(p + Vector3.RIGHT * side * (l - w) * 0.5, Vector3(w, row[1], row[2]), row[3])
