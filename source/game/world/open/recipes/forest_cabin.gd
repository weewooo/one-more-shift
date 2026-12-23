extends SectorRecipe
## Forest, dense (also landmark and open): timber cabin among the pines. Doors front and back, a plank ramp from the
## woodpile onto the flat roof, log stacks as cover. Small, close fights with the trees as extra cover.

static func fits(area: StringName, role: StringName, size: Vector2) -> float:
	if (area != &"sawmill" and area != &"wilds") or minf(size.x, size.y) < 18.0:
		return 0.0
	return (3.0 if role == &"dense" else 1.0) * (1.0 if area == &"sawmill" else 0.5)

static func _body(lot: Dictionary) -> Rect2:
	return OpenKit.front_rect((lot.rect as Rect2).grow(-3.5), lot.front, 9.0, 7.0, 1.0)

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var r: Rect2 = lot.rect
	var body := _body(lot)
	var f: Vector3 = lot.front
	var y: float = lot.y
	var side := OpenKit.right_of(f)
	var fw := OpenKit.span(body, f)
	var sw := OpenKit.span(body, side)
	var roof := y + 3.3
	# plank ramp behind the cabin: from the ground up to the roof edge, propped on a post
	var behind := -f
	var foot := OpenKit.wall_point(body, behind, 1.0, 5.9, y)
	var head := OpenKit.wall_point(body, behind, 1.0, 0.0, roof)
	c.ramp(foot, head, 1.5, &"wood", 0.14)
	c.box(OpenKit.wall_point(body, behind, 1.0, 3.0, y), Vector3(0.2, 1.5, 0.2), &"wood")
	var s := OpenKit.shell(c, body, y, {"h": 3.0, "wall": &"wood", "roof": &"corrugated_rust", "floor": &"wood", "doors": {f: [fw * 0.5], behind: [fw - 2.2]},
		"door_w": 1.8, "door_h": 2.3, "parapet": 0.35, "gaps": [[behind, 0.2, 1.8]], "windows": {side: [sw * 0.5], -side: [sw * 0.5]}})
	# porch
	var porch := OpenKit.wall_point(body, f, fw * 0.5, 1.0, y)
	c.vbox(porch, OpenKit.right_of(f).abs() * fw + Vector3(0, 0.03, 0) + f.abs() * 2.0, &"wood")
	for k in [-1.0, 1.0]:
		c.box(porch + f * 0.9 + OpenKit.right_of(f) * (fw * 0.5 - 0.2) * k, Vector3(0.18, 2.6, 0.18), &"wood")
	c.vbox(porch + Vector3(0, 2.6, 0), OpenKit.right_of(f).abs() * (fw + 0.3) + Vector3(0, 0.1, 0) + f.abs() * 2.2, &"corrugated_rust")
	# woodpiles as cover, a table inside
	c.cover(OpenKit.wall_point(body, side, sw * 0.5, 1.2, y), side.abs() * 0.9 + Vector3(0, 1.1, 0) + f.abs() * 3.0, &"wood")
	c.cover(OpenKit.wall_point(body, f, fw * 0.5 - 3.4, 2.6, y), OpenKit.right_of(f).abs() * 2.2 + Vector3(0, 0.9, 0) + f.abs() * 0.9, &"wood")
	c.cover(OpenKit.center3(s.inner, y) - f * 1.0, OpenKit.right_of(f).abs() * 2.0 + Vector3(0, 0.85, 0) + f.abs() * 0.9, &"wood")
	c.post(OpenKit.center3(s.inner, y) + f * 1.2, &"cover")
	c.post(OpenKit.wall_point(body, f, fw * 0.5 + 2.0, 3.4, y), &"ground")
	c.post(OpenKit.center3(body, s.roof_y), &"elevated")
	c.barrel(OpenKit.wall_point(body, -side, sw * 0.5, 1.0, y))
	c.hazard_scene(&"chipper", OpenKit.wall_point(body, -side, sw * 0.5, 2.6, y), 0.0)
	# pines and ferns on the rest of the lot
	var n := int(r.get_area() / 55.0)
	for i in n:
		var px := c.rng.randf_range(r.position.x + 1.0, r.end.x - 1.0)
		var pz := c.rng.randf_range(r.position.y + 1.0, r.end.y - 1.0)
		if body.grow(7.0).has_point(Vector2(px, pz)):
			continue
		c.pine(Vector3(px, y, pz), c.rng.randf_range(9.0, 15.0))
		c.forest().ferns(Vector3(px + 1.0, y, pz + 0.5), 0.7)

static func far(lot: Dictionary) -> Array:
	return [OpenKit.far_box(_body(lot), lot.y, 3.7, &"wood")]
