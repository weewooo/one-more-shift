extends SectorRecipe
## Freight, depot and port, outer ring or small lots: a working storage yard, composed as a place. A drive lane runs
## through the middle; the back band is a container row with gaps, the front band is a line of work bays, each a tight
## cluster (crates and pallets, a van being loaded, a caged tank, a barrier nest). Barriers frame the road side and
## leave an opening every bay. Cover is never more than a few steps away, the lane is the kill line.

const COLORS := ["blue", "green", "grey", "red", "rust"]

static func fits(area: StringName, role: StringName, size: Vector2) -> float:
	var small := minf(size.x, size.y) < 18.0
	if area == &"freight" or area == &"depot":
		return 3.0 if role == &"open" else (2.0 if small else 0.4)
	if area == &"port":
		return 1.0 if role == &"open" else (0.6 if small else 0.0)
	return 0.0

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var r: Rect2 = (lot.rect as Rect2).grow(-1.0)
	var y: float = lot.y
	var rng := c.rng
	var f: Vector3 = lot.front
	var along := OpenKit.right_of(f).abs()
	var len_ := OpenKit.span(r, f)
	var deep := OpenKit.depth(r, f)
	var x_axis := along.x > 0.5
	OpenKit.pad(c, r, y, &"asphalt")
	var lane := deep * 0.5
	# lane markings: two worn edge lines
	for off: float in [lane - 2.4, lane + 2.4]:
		var a := OpenKit.wall_point(r, f, 1.5, -off, y + 0.026)
		var b := OpenKit.wall_point(r, f, len_ - 1.5, -off, y + 0.026)
		c.vbox((a + b) * 0.5, along * (len_ - 3.0) + f.abs() * 0.12 + Vector3(0, 0.008, 0), &"paint_white")
	# back band: container row with a gap every second box, stacked here and there
	var back_at := deep - 2.2
	var t := 4.0
	var k := 0
	var posts := 0
	while t + 3.2 < len_ and deep > 12.0:
		if k % 3 == 2:
			var gap := OpenKit.wall_point(r, f, t - 1.4, -back_at, y)
			if posts < 2:
				c.post(gap, &"cover")
				posts += 1
			else:
				c.barrel(gap)
			t += 3.0
		else:
			var base := OpenKit.wall_point(r, f, t, -back_at, y)
			OpenKit.container(c, base, x_axis, COLORS[rng.randi() % COLORS.size()])
			if rng.randi() % 3 == 0:
				OpenKit.container(c, base + Vector3(0, 2.59, 0), x_axis, COLORS[rng.randi() % COLORS.size()])
				c.post(base + Vector3(0, 5.18, 0), &"elevated")
			t += 6.5
		k += 1
	# front band: work bays, each one cluster
	var bays := maxi(1, int(len_ / 10.0)) if deep >= 11.0 else 0
	var front_at := clampf(lane - 3.6, 2.2, 3.6)
	for i in bays:
		var mid := OpenKit.wall_point(r, f, (i + 0.5) * len_ / bays, -front_at, y)
		match (rng.randi() + i) % 4:
			0:
				OpenKit.crates(c, mid - along * 1.3, 2, 2, 2)
				OpenKit.kit_cover(c, &"pallet_stack", mid + along * 1.6 + f * 0.4)
				OpenKit.kit_cover(c, &"ibc_tote", mid + along * 1.5 - f * 1.1)
			1:
				OpenKit.van(c, mid - along * 0.8, atan2(along.x, along.z) + (PI if i % 2 == 0 else 0.0), rng.randi() % 4)
				OpenKit.crates(c, mid + along * 2.6 - f * 0.4, 1, 2, 1)
				c.hazard_scene(&"forklift", mid + along * 2.6 + f * 1.4, 0.0)
			2:
				c.cover_col(mid, Vector3(2.6, 3.4, 2.6))
				ChunkDress.tank_caged(c, mid, 2.6, 3.4)
				OpenKit.barrier(c, mid - along * 2.6, not x_axis)
				c.barrel(mid + along * 2.2 - f * 0.6)
				c.hazard_scene(&"gas_tank", mid + along * 2.4 + f * 0.8, 0.0)
			_:
				OpenKit.barrier(c, mid - along * 1.7 - f * 0.9, x_axis)
				OpenKit.barrier(c, mid + along * 1.7 - f * 0.9, x_axis)
				OpenKit.kit_cover(c, &"pallet_stack", mid + f * 0.6)
				c.barrel(mid - along * 0.2 - f * 2.0)
		if i % 2 == 0:
			c.post(OpenKit.wall_point(r, f, (i + 0.5) * len_ / bays, -lane, y) + along * 2.0, &"ground")
	# road side: barriers with an opening at every bay, a lamp at one end
	if deep > 14.0:
		for i in bays:
			OpenKit.barrier(c, OpenKit.wall_point(r, f, (i + 0.18) * len_ / bays, -0.5, y), x_axis)
		OpenKit.lamp(c, OpenKit.wall_point(r, f, 1.0, -1.2, y), -f)
	c.hazard_scene(&"transformer", OpenKit.wall_point(r, f, len_ - 2.2, -(deep - 1.6), y), 0.0)
