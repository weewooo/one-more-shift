extends SectorRecipe
## Harbor, landmark or dense: transit shed with a portal crane over its apron. Wide doors on both long sides make it a
## building to fight through; the crane beam carries hook points, the roof is reached by the fire escape.

static func fits(area: StringName, role: StringName, size: Vector2) -> float:
	if area != &"port" or role == &"open" or minf(size.x, size.y) < 24.0:
		return 0.0
	return 3.0 if role == &"landmark" else 1.5

static func _plan(lot: Dictionary) -> Dictionary:
	var f: Vector3 = lot.front
	var side := OpenKit.right_of(f)
	var body := OpenKit.front_rect((lot.rect as Rect2).grow(-1.0), -f, 52.0, 18.0, 0.5)
	body = OpenKit.grow_side(body, side, -(OpenKit.ESCAPE_OUT + 0.3))
	return {"body": body, "side": side}

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var p := _plan(lot)
	var body: Rect2 = p.body
	var f: Vector3 = lot.front
	var side: Vector3 = p.side
	var y: float = lot.y
	var h := 8.0
	var fw := OpenKit.span(body, f)
	var sw := OpenKit.span(body, side)
	var gap := OpenKit.fire_escape(c, body, side, y, y + h + 0.3, (sw - OpenKit.ESCAPE_LEN) * 0.5)
	var bays: Array = [fw * 0.22, fw * 0.5, fw * 0.78] if fw > 30.0 else [fw * 0.3, fw * 0.7]
	var s := OpenKit.shell(c, body, y, {"h": h, "wall": &"panel_blue", "roof": &"corrugated", "floor": &"concrete", "doors": {f: bays, -f: [fw * 0.5], -side: [sw * 0.5]},
		"door_w": 4.6, "door_h": 4.4, "gaps": [gap]})
	var inner: Rect2 = s.inner
	var along := OpenKit.right_of(f).abs()
	var mid := OpenKit.center3(inner, y)
	for k in [-1.0, 1.0]:
		OpenKit.crates(c, mid + along * (fw * 0.18 * k) - f * 2.0, 3, 2, 2)
		c.post(mid + along * (fw * 0.3 * k) + f * 1.5, &"cover")
	OpenKit.kit_cover(c, &"pallet_stack", mid + f * 3.0)
	c.barrel(mid - f * 5.0)
	c.barrel(OpenKit.wall_point(inner, -side, sw * 0.5 + 3.4, -1.2, y))
	c.hazard_scene(&"fuse_cabinet", OpenKit.wall_point(inner, -f, fw * 0.5 + 4.0, -0.12, y), atan2(f.x, f.z))
	c.post(OpenKit.center3(body, s.roof_y), &"elevated")
	c.post(OpenKit.center3(body, s.roof_y) + along * (fw * 0.3), &"elevated")
	OpenKit.roof_dress(c, body, s.roof_y, 4)
	for t: float in [0.12, 0.36, 0.64, 0.88]:
		ChunkDress.bay_window_cool(c, OpenKit.wall_point(body, f, fw * t, 0.0, y + h - 1.3), 3.0, 1.3, f, int(t * 20.0))
	# portal crane over the apron between the shed and the road
	var apron := OpenKit.depth((lot.rect as Rect2).grow(-1.0), f) - 18.5
	if apron > 9.0:
		var span := minf(apron - 3.0, 14.0)
		var ch := 12.0
		var a := OpenKit.wall_point(body, f, fw * 0.5, 2.0, y)
		var b := a + f * span
		for foot: Vector3 in [a, b]:
			for k in [-1.0, 1.0]:
				c.box(foot + along * (2.2 * k), Vector3(0.6, ch, 0.6), &"paint_yellow")
			c.vbox(foot + Vector3(0, ch - 1.0, 0), along * 5.0 + Vector3(0, 0.5, 0) + f.abs() * 0.6, &"paint_yellow")
			c.vbox(foot, along * 5.4 + Vector3(0, 0.4, 0) + f.abs() * 1.0, &"trim")
		var beam := (a + b) * 0.5 + Vector3(0, ch, 0)
		c.box(beam, f.abs() * (span + 3.0) + along * 1.2 + Vector3(0, 1.2, 0), &"paint_yellow")
		c.vbox(beam + Vector3(0, -0.5, 0) + f * 1.5, Vector3(1.8, 0.5, 1.8), &"trim")
		c.vbar(beam + f * 1.5, beam + f * 1.5 - Vector3(0, 5.0, 0), 0.06, &"cable")
		c.anchor(beam - Vector3(0, 0.3, 0))
		c.anchor(beam - Vector3(0, 0.3, 0) + f * (span * 0.35))
		c.anchor(beam - Vector3(0, 0.3, 0) - f * (span * 0.35))
		OpenKit.container(c, (a + b) * 0.5 + along * 4.5, f.x != 0.0, "red")
		OpenKit.container(c, (a + b) * 0.5 - along * 5.0, f.x != 0.0, "blue")
		c.post((a + b) * 0.5 + along * 1.5, &"ground")
		c.hazard_scene(&"cargo", (a + b) * 0.5 + Vector3(0, ch - 2.0, 0), 0.0)

static func far(lot: Dictionary) -> Array:
	var p := _plan(lot)
	return [OpenKit.far_box(p.body, lot.y, 9.2, &"panel_blue")]
