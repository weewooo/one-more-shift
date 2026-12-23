extends SectorRecipe
## Industry (and harbor), dense or landmark: corrugated warehouse. Truck doors front, doors back and side, racks and a
## mezzanine inside, fire escape to the roof. Fights happen through the doors and from the mezzanine down.

const WALLS: Array[StringName] = [&"corrugated", &"panel_green", &"panel_sand", &"corrugated_rust", &"panel_blue"]

static func fits(area: StringName, role: StringName, size: Vector2) -> float:
	if role == &"open" or minf(size.x, size.y) < 18.0:
		return 0.0
	return 3.0 if area == &"freight" else (1.5 if area == &"depot" else (1.0 if area == &"port" else 0.0))

static func _plan(lot: Dictionary) -> Dictionary:
	var g := OpenKit.lot_rng(lot)
	var f: Vector3 = lot.front
	var side := OpenKit.right_of(f) * (1.0 if g.randi() % 2 == 0 else -1.0)
	var body := OpenKit.front_rect((lot.rect as Rect2).grow(-0.6), f, 46.0, 30.0, 1.0)
	body = OpenKit.grow_side(body, side, -(OpenKit.ESCAPE_OUT + 0.3))
	return {"body": body, "side": side, "h": 7.0 + g.randi() % 3, "wall": WALLS[g.randi() % WALLS.size()]}

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var p := _plan(lot)
	var body: Rect2 = p.body
	var f: Vector3 = lot.front
	var side: Vector3 = p.side
	var y: float = lot.y
	var h: float = p.h
	var fw := OpenKit.span(body, f)
	var sw := OpenKit.span(body, side)
	var gap := OpenKit.fire_escape(c, body, side, y, y + h + 0.3, (sw - OpenKit.ESCAPE_LEN) * 0.5)
	var doors := {f: [fw * 0.5] if fw < 22.0 else [fw * 0.27, fw * 0.73], -f: [fw * 0.5], -side: [sw * 0.5]}
	var s := OpenKit.shell(c, body, y, {"h": h, "wall": p.wall, "roof": &"corrugated", "floor": &"concrete", "doors": doors,
		"door_w": 4.2, "door_h": 4.0, "gaps": [gap]})
	var inner: Rect2 = s.inner
	var along := OpenKit.right_of(f).abs()
	# mezzanine in the back corner on the fire-escape side, its stair runs forward along that side wall
	var mz := 3.6
	var at_max := side.x + side.z > 0.0
	var mw := minf(fw * 0.4, 12.0)
	var mrect := OpenKit.front_rect(OpenKit.front_rect(inner, side, sw, mw), -f, 99.0, minf(5.0, sw * 0.3))
	c.floor_(mrect.position.x, mrect.end.x, mrect.position.y, mrect.end.y, y + mz, &"steel", 0.2)
	var lane := minf(mw - 0.8, 2.0)
	var mspan := OpenKit.span(mrect, f)
	var st := mspan - 0.2 - lane * 0.5 if at_max else 0.2 + lane * 0.5
	var top := OpenKit.wall_point(mrect, f, st, 0.0, y + mz)
	c.stairs(top + f * 6.2 - Vector3(0, mz, 0), top, lane, &"steel")
	var r0 := 0.0 if at_max else lane + 0.4
	var r1 := mspan - lane - 0.4 if at_max else mspan
	if r1 - r0 > 0.5:
		c.railing(OpenKit.wall_point(mrect, f, r0, 0.0, y + mz), OpenKit.wall_point(mrect, f, r1, 0.0, y + mz))
	var free_t := 0.3 if at_max else mspan - 0.3
	c.box(OpenKit.wall_point(mrect, f, free_t, -0.3, y), Vector3(0.25, mz - 0.2, 0.25), &"steel")
	c.post(OpenKit.center3(mrect, y + mz), &"elevated")
	# racks along the back wall on the other half
	var back := OpenKit.span(inner, -f)
	for i in int((back - mw - 3.0) / 5.0):
		var t := (i + 0.5) * 5.0 + 1.0 if at_max else back - (i + 0.5) * 5.0 - 1.0
		if absf(t - (fw * 0.5 - 0.4)) > 4.8:
			OpenKit.kit_cover(c, &"rack_bay_loaded", OpenKit.wall_point(inner, -f, t, -1.3, y), f.x != 0.0)
	var mid := OpenKit.center3(inner, y)
	OpenKit.crates(c, mid - side * (fw * 0.12), 2, 2, 2)
	OpenKit.crates(c, mid - side * (fw * 0.3) + f * 3.0, 2, 1, 1)
	c.post(mid + f * -2.0, &"cover")
	c.post(OpenKit.wall_point(body, f, fw * 0.5, 5.0, y), &"ground")
	c.post(OpenKit.center3(body, s.roof_y), &"elevated")
	OpenKit.roof_dress(c, body, s.roof_y, 3)
	for t: float in [0.2, 0.5, 0.8]:
		ChunkDress.bay_window_cool(c, OpenKit.wall_point(body, f, fw * t, 0.0, y + h - 1.4), 3.2, 1.4, f, int(t * 10.0))
		ChunkDress.bay_window_cool(c, OpenKit.wall_point(body, -f, fw * t, 0.0, y + h - 1.4), 3.2, 1.4, -f, int(t * 10.0) + 3)
	c.barrel(mid - side * (fw * 0.2) - f * 3.0)
	c.barrel(OpenKit.wall_point(inner, -side, sw * 0.5 + 3.5, -1.0, y))
	c.hazard_scene(&"fuse_cabinet", OpenKit.wall_point(inner, -side, sw * 0.25, -0.12, y), atan2(side.x, side.z))
	c.hazard_scene(&"forklift", mid + f * 4.0, atan2(f.x, f.z))

static func far(lot: Dictionary) -> Array:
	var p := _plan(lot)
	return [OpenKit.far_box(p.body, lot.y, float(p.h) + 1.2, p.wall)]
