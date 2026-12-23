extends SectorRecipe
## Quarry, landmark (also dense): crushing plant. A crusher house with two doors, a walkable conveyor from the yard up
## to its roof, a hopper on legs, silos and rock piles. The conveyor is the way up and a long exposed line.

static func fits(area: StringName, role: StringName, size: Vector2) -> float:
	if area != &"quarry" or minf(size.x, size.y) < 26.0:
		return 0.0
	return 4.0 if role == &"landmark" else (1.5 if role == &"dense" else 0.0)

static func _body(lot: Dictionary) -> Rect2:
	var m := (lot.rect as Rect2).get_center()
	return Rect2(m.x - 5.0, m.y + 1.0, 10.0, 8.0)

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var r: Rect2 = (lot.rect as Rect2).grow(-2.0)
	var body := _body(lot)
	var y: float = lot.y
	var h := 6.0
	var roof := y + h + 0.3
	OpenKit.pad(c, r, y, &"earth")
	# conveyor: from the yard at -Z up to the roof edge of the crusher house
	var cz0 := body.position.y
	var foot := Vector3(body.get_center().x - 2.0, y, cz0 - 10.8)
	var head := Vector3(body.get_center().x - 2.0, roof, cz0)
	c.ramp(foot, head, 2.2, &"steel", 0.3)
	for s: float in [-1.0, 1.0]:
		c.vbar(foot + Vector3(1.05 * s, 0.9, 0), head + Vector3(1.05 * s, 0.9, 0), 0.06, &"paint_yellow")
		for k in 5:
			var p := foot.lerp(head, k / 4.0) + Vector3(1.05 * s, 0, 0)
			c.vbar(p, p + Vector3(0, 0.9, 0), 0.05, &"steel")
	for k in [0.35, 0.7]:
		var p := foot.lerp(head, k)
		c.box(Vector3(p.x - 0.8, y, p.z), Vector3(0.25, p.y - y - 0.3, 0.25), &"trim")
		c.box(Vector3(p.x + 0.8, y, p.z), Vector3(0.25, p.y - y - 0.3, 0.25), &"trim")
	c.vbox(foot + Vector3(0, 0.02, -1.0), Vector3(3.0, 0.6, 2.0), &"trim")
	var s := OpenKit.shell(c, body, y, {"h": h, "wall": &"corrugated_rust", "roof": &"corrugated", "floor": &"concrete_dark",
		"doors": {Vector3.RIGHT: [4.0], Vector3.LEFT: [4.0], Vector3.BACK: [5.0]}, "door_w": 3.2, "door_h": 3.4,
		"gaps": [[Vector3.FORWARD, body.size.x * 0.5 - 3.2, body.size.x * 0.5 - 0.8]]})
	# crusher inside: a block with a hazard-striped mouth, cover on both sides
	var mid := OpenKit.center3(body, y)
	c.cover(mid, Vector3(3.0, 2.2, 2.6), &"steel")
	c.vbox(mid + Vector3(0, 2.2, 0), Vector3(2.2, 0.5, 1.8), &"trim")
	c.vbox(mid + Vector3(0, 2.7, 0), Vector3(2.6, 0.06, 2.2), &"paint_yellow")
	c.post(mid + Vector3(2.8, 0, 1.5), &"cover")
	c.post(OpenKit.center3(body, roof) + Vector3(2.0, 0, 1.0), &"elevated")
	OpenKit.roof_dress(c, body, roof, 2)
	# hopper on legs east of the house, silos west
	var hp := Vector3(body.end.x + 7.0, y, body.get_center().y)
	if r.has_point(Vector2(hp.x + 3.0, hp.z)):
		for q in 4:
			c.box(hp + Vector3(-1.6 + (q % 2) * 3.2, 0, -1.6 + (q / 2) * 3.2), Vector3(0.35, 4.0, 0.35), &"trim")
		c.box(hp + Vector3(0, 4.0, 0), Vector3(4.4, 2.6, 4.4), &"panel_sand")
		c.vcyl(hp + Vector3(0, 2.4, 0), 0.6, 1.6, &"steel", 8, Basis.IDENTITY, 1.9)
		c.anchor(hp + Vector3(0, 3.8, 2.4))
		c.post(hp + Vector3(0, 0, 3.6), &"ground")
	var sp := Vector3(body.position.x - 6.5, y, body.get_center().y)
	if r.has_point(Vector2(sp.x - 2.5, sp.z)):
		OpenKit.kit_cover(c, &"silo", sp)
		c.barrel(sp + Vector3(2.6, 0, 2.0))
	# rock piles around the yard
	var fm := c.forest()
	for k in 3 + c.rng.randi() % 3:
		var p := Vector3(c.rng.randf_range(r.position.x + 4.0, r.end.x - 4.0), y - 0.2, c.rng.randf_range(r.position.y + 4.0, r.end.y - 4.0))
		if body.grow(6.0).has_point(Vector2(p.x, p.z)) or Rect2(foot.x - 3.0, foot.z - 3.0, 6.0, 14.0).has_point(Vector2(p.x, p.z)) or absf(p.x - hp.x) < 5.0 and absf(p.z - hp.z) < 5.0:
			continue
		fm.boulder(p, Vector3(c.rng.randf_range(2.6, 4.2), c.rng.randf_range(1.4, 2.4), c.rng.randf_range(2.6, 4.2)), false)
		c.post(p + Vector3(5.2, 0.2, 0.0), &"cover")
	c.barrel(mid + Vector3(-2.6, 0, -1.2))
	c.barrel(foot + Vector3(2.4, 0, 1.0))
	c.hazard_scene(&"rebar", mid + Vector3(3.0, 0, 3.2), 0.0)

static func far(lot: Dictionary) -> Array:
	return [OpenKit.far_box(_body(lot), lot.y, 7.2, &"corrugated_rust")]
