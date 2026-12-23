extends RefCounted
## Relay mast (core, not a recipe): 46 m lattice tower on the 12 x 12 m mast lot of a sector, with a light beam that reads
## through the haze. Purely a landmark here: the goal logic (bank, refill, heat) hooks onto WorldPlan.masts() later.
## Small footprint: four legs and a low plinth, nothing that blocks a route.

const HEIGHT := 46.0

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var r: Rect2 = lot.rect
	var o := Vector3(r.get_center().x, lot.y, r.get_center().y)
	c.box(o, Vector3(5.2, 0.5, 5.2), &"concrete_dark")
	var base := 1.9
	var top := 0.55
	var levels := 8
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var a := o + Vector3(sx * base, 0.5, sz * base)
			var b := o + Vector3(sx * top, HEIGHT, sz * top)
			c.vbar(a, b, 0.24, &"steel")
			var d := b - a
			var up := d.normalized()
			var side := up.cross(Vector3.RIGHT).normalized()
			c._col_xf(Transform3D(Basis(side.cross(up), up, side), (a + b) * 0.5), Vector3(0.26, d.length(), 0.26), false)
	for l in levels + 1:
		var t := float(l) / levels
		var y := 0.5 + (HEIGHT - 0.5) * t
		var w := lerpf(base, top, t)
		var t2 := float(l + 1) / levels
		var y2 := 0.5 + (HEIGHT - 0.5) * t2
		var w2 := lerpf(base, top, t2)
		for q in 4:
			var ca := Vector3(w if q == 0 or q == 3 else -w, 0, w if q < 2 else -w)
			var cb := Vector3(w if q < 2 else -w, 0, -w if q == 1 or q == 2 else w)
			c.vbar(o + ca + Vector3(0, y, 0), o + cb + Vector3(0, y, 0), 0.1, &"steel_light")
			if l < levels:
				var cb2 := Vector3(w2 if q < 2 else -w2, 0, -w2 if q == 1 or q == 2 else w2)
				c.vbar(o + ca + Vector3(0, y, 0), o + cb2 + Vector3(0, y2, 0), 0.07, &"steel_light")
	# Service deck with a hook point at two heights: a swing line across the lot.
	for y in [12.0, 24.0]:
		var w := lerpf(base, top, (y - 0.5) / (HEIGHT - 0.5)) + 0.5
		c.vbox(o + Vector3(0, y, 0), Vector3(w * 2.0, 0.12, w * 2.0), &"trim")
		c.anchor(o + Vector3(0, y - 0.3, w + 0.2))
		c.anchor(o + Vector3(0, y - 0.3, -w - 0.2))
	for k in 3:
		var y := HEIGHT - 4.0 - k * 3.5
		c.vcyl(o + Vector3(0.9, y, 0), 0.75, 0.3, &"paint_white", 12, Basis(Vector3.FORWARD, PI * 0.5))
	c.vbox(o + Vector3(0, HEIGHT, 0), Vector3(1.4, 0.3, 1.4), &"trim")
	c.vcyl(o + Vector3(0, HEIGHT + 0.3, 0), 0.32, 0.7, &"lamp_red", 10)
	c.vcyl(o + Vector3(0, HEIGHT + 1.0, 0), 0.5, 150.0, &"ow_beam", 8, Basis.IDENTITY, 0.25)
	# cabinet at the foot: the place the goal interaction will sit
	c.cover(o + Vector3(1.6, 0.5, -1.6), Vector3(1.1, 1.5, 0.7), &"panel_green")
	c.vbox(o + Vector3(1.6, 1.3, -1.24), Vector3(0.5, 0.3, 0.03), &"lamp_green")

## Far silhouette: [centre, size, tint] boxes in sector-local space.
static func far(lot: Dictionary) -> Array:
	var r: Rect2 = lot.rect
	var o := Vector3(r.get_center().x, lot.y, r.get_center().y)
	return [[o + Vector3(0, HEIGHT * 0.5, 0), Vector3(1.8, HEIGHT, 1.8), Color("4a5a5c")]]
