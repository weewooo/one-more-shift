extends SectorRecipe
## City, open: paved square. Planters and trees break the sightlines, a kiosk with two doors and a stair to its roof
## overlooks it, a plinth in the middle is the hard cover.

static func fits(area: StringName, role: StringName, size: Vector2) -> float:
	if area != &"town":
		return 0.0
	return 2.0 if role == &"open" else (1.0 if minf(size.x, size.y) < 14.0 else 0.25)

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var r: Rect2 = lot.rect
	var y: float = lot.y
	var f: Vector3 = lot.front
	var rng := c.rng
	OpenKit.pad(c, r.grow(-0.3), y, &"concrete")
	var mid := OpenKit.center3(r, y)
	var small := minf(r.size.x, r.size.y) < 18.0
	# plinth: the hard cover in the middle
	c.cover(mid, Vector3(2.4, 1.3, 2.4), &"concrete_dark")
	c.vbox(mid + Vector3(0, 1.3, 0), Vector3(1.5, 0.18, 1.5), &"trim")
	c.vcyl(mid + Vector3(0, 1.48, 0), 0.45, 2.4, &"steel_light", 10, Basis.IDENTITY, 0.3)
	c.post(mid + f * -3.0, &"cover")
	# planters around it
	var n := 4 if small else 6 + rng.randi() % 3
	for i in n:
		var a := TAU * i / n + rng.randf() * 0.4
		var rad := minf(r.size.x, r.size.y) * rng.randf_range(0.26, 0.4)
		var p := mid + Vector3(cos(a) * rad, 0, sin(a) * rad)
		if not r.grow(-2.5).has_point(Vector2(p.x, p.z)):
			continue
		if i % 2 == 0:
			OpenKit.planter(c, p, i % 4 == 0)
			c._covers.append(p + Vector3(0, 0, 1.9))
		else:
			c.vbox(p, Vector3(1.6, 0.03, 1.6), &"earth_dark")
			c.tree(p, rng.randf_range(5.0, 6.6))
	if not small:
		# kiosk on the side away from the road, two doors, stair to the roof
		var k := OpenKit.front_rect(r.grow(-2.5), -f, 9.0, 5.0, 1.6)
		var kw := OpenKit.span(k, f)
		var side := OpenKit.right_of(f)
		var gap := OpenKit.roof_stair(c, k, -f, y, y + 3.5, 0.2, 1.0, 1.0)
		var s := OpenKit.shell(c, k, y, {"h": 3.2, "wall": &"panel_blue", "doors": {f: [kw * 0.5], side: [OpenKit.span(k, side) * 0.5]},
			"door_w": 2.2, "door_h": 2.5, "gaps": [gap], "parapet": 0.7})
		c.post(OpenKit.center3(k, s.roof_y), &"elevated")
		c.post(OpenKit.wall_point(k, f, kw * 0.5, 4.0, y), &"ground")
		c.barrel(OpenKit.wall_point(k, side, 1.0, 1.0, y))
		c.hazard_scene(&"shop_window", OpenKit.wall_point(k, f, kw * 0.5 + 2.4, 0.1, y), atan2(f.x, f.z))
	if not small:
		# market stalls between the plinth and the road: cover in a row, a lane behind them
		var fr2 := OpenKit.span(r, f)
		for t2: float in [fr2 * 0.3, fr2 * 0.5, fr2 * 0.7]:
			OpenKit.stall(c, OpenKit.wall_point(r, f, t2, -7.0, y), f.x == 0.0, &"panel_green" if t2 < fr2 * 0.4 else &"panel_sand")
		OpenKit.crates(c, OpenKit.wall_point(r, f, fr2 * 0.86, -6.0, y), 2, 1, 1)
		c.barrel(OpenKit.wall_point(r, f, fr2 * 0.14, -6.5, y))
	# parked cars along the two sides: cover in rows, the square stays open in the middle
	var sside := OpenKit.right_of(f)
	var sdepth := OpenKit.span(r, sside)
	var cars: Array[StringName] = [&"car_a", &"car_b", &"car_c", &"paint_white", &"trim"]
	for edge: Vector3 in ([sside, -sside] if not small else []):
		var tt := 6.0
		while tt < sdepth - 5.0:
			if rng.randi() % 3 != 0:
				OpenKit.car(c, OpenKit.wall_point(r, edge, tt, -3.4, y), atan2(edge.x, edge.z) + (PI if rng.randi() % 2 == 0 else 0.0), cars[rng.randi() % cars.size()])
			tt += 3.1
	# benches as low cover along the road side
	var fr := OpenKit.span(r, f)
	for t: float in [fr * 0.25, fr * 0.75]:
		var b := OpenKit.wall_point(r, f, t, -2.2, y)
		c.cover(b, OpenKit.right_of(f).abs() * 2.4 + Vector3(0, 0.55, 0) + f.abs() * 0.6, &"wood")
	c.post(OpenKit.wall_point(r, f, fr * 0.5, -5.0, y), &"ground")
