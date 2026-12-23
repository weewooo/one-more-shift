extends SectorRecipe
## Industry, landmark: tank farm. A row of storage tanks inside a low bund, a catwalk across the tank tops reached by a
## stair tower, a pipe rack along the front and a control hut. High ground is the catwalk; the bund is knee-high cover.

const RAD := 4.2

static func fits(area: StringName, role: StringName, size: Vector2) -> float:
	if role != &"landmark" or minf(size.x, size.y) < 34.0:
		return 0.0
	return 6.0 if area == &"depot" else (0.5 if area == &"freight" else 0.0)

## Tank field at the back of the lot; tanks in a row along the frontage.
static func _field(lot: Dictionary) -> Rect2:
	var r: Rect2 = (lot.rect as Rect2).grow(-2.0)
	return OpenKit.front_rect(r, -(lot.front as Vector3), 62.0, 16.0)

static func _tanks(lot: Dictionary) -> Array:
	var field := _field(lot)
	var f: Vector3 = lot.front
	var w := OpenKit.span(field, f)
	var n := clampi(int((w - 14.0) / 11.0) + 1, 2, 5)
	var out: Array = []
	for i in n:
		out.append(OpenKit.wall_point(field, f, 12.0 + (w - 18.0) * (float(i) / (n - 1)), -8.0, lot.y))
	return out

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var field := _field(lot)
	var tanks := _tanks(lot)
	var f: Vector3 = lot.front
	var y: float = lot.y
	var along := OpenKit.right_of(f).abs()
	var top := y + 10.2
	OpenKit.pad(c, field, y, &"concrete_dark")
	for i in tanks.size():
		var p: Vector3 = tanks[i]
		c.vcyl(p, RAD, 10.0, &"paint_white" if i % 2 == 0 else &"steel_light", 20)
		c.vcyl(p + Vector3(0, 10.0, 0), RAD, 0.5, &"steel", 20, Basis.IDENTITY, RAD * 0.6)
		for k in 4:
			c._col_xf(Transform3D(Basis(Vector3.UP, k * PI * 0.25), p + Vector3(0, 5.0, 0)), Vector3(RAD * 1.85, 10.0, RAD * 0.77), false)
		for ring in 3:
			c.vcyl(p + Vector3(0, 2.4 + ring * 3.0, 0), RAD * 1.02, 0.12, &"trim", 20)
		c.post(p + f * (RAD + 2.2) + along * 3.0, &"cover" if i % 2 == 0 else &"ground")
	# catwalk across the tops, stair tower in front of the first tank
	var first: Vector3 = tanks[0]
	var last: Vector3 = tanks[-1]
	var lo := Vector3(minf(first.x, last.x), top, minf(first.z, last.z)) - along * (RAD + 1.9) - f.abs() * 1.1
	var hi := Vector3(maxf(first.x, last.x), top, maxf(first.z, last.z)) + along * RAD + f.abs() * 1.1
	c.floor_(lo.x, hi.x, lo.z, hi.z, top, &"steel", 0.15)
	var walk := Rect2(lo.x, lo.z, hi.x - lo.x, hi.z - lo.z)
	for side: Vector3 in [f, -f]:
		c.railing(OpenKit.wall_point(walk, side, 0.0 if side == -f else 2.0, 0.0, top), OpenKit.wall_point(walk, side, OpenKit.span(walk, side), 0.0, top))
	c.post(OpenKit.center3(walk, top), &"elevated")
	c.post(OpenKit.center3(walk, top) + along * (OpenKit.span(walk, f) * 0.35), &"elevated")
	OpenKit.fire_escape(c, walk, f, y, top, -(OpenKit.ESCAPE_LEN - 1.9))
	# bund: knee-high wall around the field with a gap in the middle of every side
	for side: Vector3 in OpenKit.SIDES:
		var w := OpenKit.span(field, side)
		for part: Array in [[0.0, w * 0.5 - 2.5], [w * 0.5 + 2.5, w]]:
			var p0 := OpenKit.wall_point(field, side, part[0], -0.2, y)
			var p1 := OpenKit.wall_point(field, side, part[1], -0.2, y)
			c.box((p0 + p1) * 0.5, Vector3(absf(p1.x - p0.x) + 0.4, 0.8, absf(p1.z - p0.z) + 0.4), &"concrete")
	# pipe rack between the field and the road
	var fw := OpenKit.span(field, f)
	var p0 := OpenKit.wall_point(field, f, 1.0, 5.0, y + 3.6)
	var p1 := OpenKit.wall_point(field, f, fw - 1.0, 5.0, y + 3.6)
	for k in 3:
		ChunkDress.pipe_run(c, p0 + f * (k * 0.45), p1 + f * (k * 0.45), 0.14, &"steel_light" if k != 1 else &"rust", 6.0, Vector3.DOWN * 0.3)
	var legs := maxi(1, int(fw / 8.0))
	for k in legs + 1:
		var leg := p0.lerp(p1, float(k) / legs)
		c.box(Vector3(leg.x, y, leg.z) + f * 0.45, Vector3(0.3, 3.3, 0.3), &"trim")
		c.vboxc(leg + f * 0.45 - Vector3(0, 0.38, 0), f.abs() * 1.6 + along * 0.2 + Vector3(0, 0.16, 0), &"trim")
	# control hut at the road
	var hut := OpenKit.front_rect((lot.rect as Rect2).grow(-3.0), f, 9.0, 5.0)
	var hw := OpenKit.span(hut, f)
	var rs := OpenKit.right_of(f)
	var gap := OpenKit.roof_stair(c, hut, -f, y, y + 3.5, 0.2, 1.0, 1.0)
	var s := OpenKit.shell(c, hut, y, {"h": 3.2, "wall": &"panel_green", "doors": {f: [hw * 0.5], -rs: [2.5]},
		"door_w": 2.0, "door_h": 2.4, "gaps": [gap], "parapet": 0.6})
	c.post(OpenKit.center3(hut, s.roof_y), &"elevated")
	c.barrel(OpenKit.wall_point(hut, -f, 1.5, 1.2, y))
	c.barrel((first + last) * 0.5 + f * (RAD + 1.5))
	c.hazard_scene(&"gas_tank", last + f * (RAD + 2.5) - along * 4.0, 0.0)

static func far(lot: Dictionary) -> Array:
	var out: Array = []
	var tanks := _tanks(lot)
	for i in tanks.size():
		out.append([(tanks[i] as Vector3) + Vector3(0, 5.2, 0), Vector3(7.6, 10.4, 7.6), OpenKit.TINT[&"concrete"] if i % 2 == 0 else OpenKit.TINT[&"steel"]])
	return out
