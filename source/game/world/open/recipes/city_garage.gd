extends SectorRecipe
## City, landmark: open parking deck, two levels above the street. Open on all sides at ground level, ramps inside
## lead to the roof deck. Long sightlines under the slabs, parked cars and columns as cover.

static func fits(area: StringName, role: StringName, size: Vector2) -> float:
	return 4.0 if area == &"town" and role == &"landmark" and minf(size.x, size.y) >= 34.0 else 0.0

static func _body(lot: Dictionary) -> Rect2:
	var r: Rect2 = (lot.rect as Rect2).grow(-1.5)
	return OpenKit.front_rect(r, lot.front, 56.0, 44.0)

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var b := _body(lot)
	var y: float = lot.y
	var h := 4.2
	var x0 := b.position.x
	var x1 := b.end.x
	var z0 := b.position.y
	var z1 := b.end.y
	OpenKit.pad(c, b, y, &"asphalt")
	# ramps run along z on the low-x side: ground -> deck 1 in the front half, deck 1 -> roof in the back half
	var rw := 6.0
	var lane := x0 + 1.3
	var run := minf(16.0, (b.size.y - 6.0) * 0.5)
	var zr0 := z0 + 2.0
	var zr1 := z1 - 2.0
	c.floor_hole(x0, x1, z0, z1, y + h, lane, lane + rw, zr0, zr0 + run, &"concrete", 0.4)
	c.floor_hole(x0, x1, z0, z1, y + h * 2.0, lane, lane + rw, zr1 - run, zr1, &"concrete", 0.4)
	c.ramp(Vector3(lane + rw * 0.5, y, zr0 + run), Vector3(lane + rw * 0.5, y + h, zr0), rw, &"concrete_dark", 0.4)
	c.ramp(Vector3(lane + rw * 0.5, y + h, zr1 - run), Vector3(lane + rw * 0.5, y + h * 2.0, zr1), rw, &"concrete_dark", 0.4)
	# columns on a grid of about 8 m, both levels; the ramp lane stays clear
	var nx := maxi(2, int(b.size.x / 8.0))
	var nz := maxi(2, int(b.size.y / 8.0))
	var dx := (b.size.x - 1.0) / nx
	var dz := (b.size.y - 1.0) / nz
	for ix in nx + 1:
		for iz in nz + 1:
			var p := Vector3(x0 + 0.5 + ix * dx, y, z0 + 0.5 + iz * dz)
			if ix > 0 and p.x < lane + rw + 0.6:
				continue
			c.box(p, Vector3(0.7, h * 2.0 - 0.4, 0.7), &"concrete_dark")
	# deck edges: low walls on both decks, a rail along the open side of each ramp well
	for lv in [1, 2]:
		var dy: float = y + h * lv
		for side: Vector3 in OpenKit.SIDES:
			var a := OpenKit.wall_point(b, side, 0.0, -0.15, dy)
			var e := OpenKit.wall_point(b, side, OpenKit.span(b, side), -0.15, dy)
			c.box((a + e) * 0.5, Vector3(absf(e.x - a.x) + 0.3, 1.0, absf(e.z - a.z) + 0.3), &"concrete")
		c.railing(Vector3(lane + rw, dy, zr0 if lv == 1 else zr1 - run), Vector3(lane + rw, dy, zr0 + run if lv == 1 else zr1))
	# parked cars in the bays between columns, posts on every level
	var mats: Array[StringName] = [&"car_a", &"car_b", &"car_c", &"trim"]
	for lv in 3:
		var dy: float = y + h * lv
		var used := {}
		for k in 5:
			var ix := 1 + c.rng.randi() % maxi(1, nx - 1)
			var iz := c.rng.randi() % nz
			var p := Vector3(x0 + 0.5 + (ix + 0.5) * dx, dy, z0 + 0.5 + (iz + 0.5) * dz)
			if used.has(Vector2i(ix, iz)) or p.x < lane + rw + 3.2:
				continue
			used[Vector2i(ix, iz)] = true
			OpenKit.car(c, p, PI * 0.5 * (1 + 2 * (k % 2)), mats[c.rng.randi() % mats.size()])
		c.post(Vector3(lerpf(x0, x1, 0.62), dy, lerpf(z0, z1, 0.3 + 0.2 * lv)) + Vector3(dx * 0.5, 0, 0), &"elevated" if lv > 0 else &"ground")
		c.post(Vector3(lerpf(x0, x1, 0.4), dy, lerpf(z0, z1, 0.75 - 0.2 * lv)), &"flank" if lv == 0 else &"elevated")
	c.light(Vector3(b.get_center().x, y + h - 0.6, b.get_center().y), 26.0, 1.4, Color(0.86, 0.93, 1.0))
	c.light(Vector3(b.get_center().x, y + h * 2.0 - 0.6, b.get_center().y), 26.0, 1.4, Color(0.86, 0.93, 1.0))
	c.barrel(Vector3(x1 - 2.0, y, z0 + 2.0))
	c.barrel(Vector3(x1 - 2.0, y + h, z1 - 2.0))
	c.hazard_scene(&"car_alarm", Vector3(lerpf(x0, x1, 0.7), y, lerpf(z0, z1, 0.5)), 0.0)

static func far(lot: Dictionary) -> Array:
	return [OpenKit.far_box(_body(lot), lot.y, 9.6, &"concrete")]
