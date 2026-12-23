extends SectorRecipe
## Forest, landmark: fire lookout. A 13.6 m steel tower with a zig-zag stair, a roofed deck with a cabin on top and
## hook points under the deck; a supply shed and woodpiles at the foot. The best view in the woods, and the most exposed.

const TOP := 13.6

static func fits(area: StringName, role: StringName, size: Vector2) -> float:
	return 4.0 if (area == &"sawmill" or area == &"wilds") and role == &"landmark" and minf(size.x, size.y) >= 18.0 else 0.0

static func _core(lot: Dictionary) -> Rect2:
	var m := (lot.rect as Rect2).get_center()
	return Rect2(m.x - 2.6, m.y - 4.7, 5.2, 9.4)

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var r: Rect2 = lot.rect
	var core := _core(lot)
	var y: float = lot.y
	var top := y + TOP
	for q in 4:
		var p := Vector3(core.position.x + 0.25 + (q % 2) * 4.7, y, core.position.y + 0.25 + (q / 2) * 8.9)
		c.box(p, Vector3(0.4, TOP - 0.2, 0.4), &"steel")
	for lv in 4:
		var h := y + 3.4 * lv + 0.4
		for q in 2:
			var z := core.position.y + 0.25 + q * 8.9
			c.vbar(Vector3(core.position.x + 0.25, h, z), Vector3(core.end.x - 0.25, h + 3.0, z), 0.09, &"steel_light")
			c.vbar(Vector3(core.end.x - 0.25, h, z), Vector3(core.position.x + 0.25, h + 3.0, z), 0.09, &"steel_light")
		c.vbar(Vector3(core.position.x + 0.25, h + 3.0, core.position.y), Vector3(core.position.x + 0.25, h + 3.0, core.end.y), 0.1, &"steel_light")
	# stair on the +X face, deck above everything
	var gap := OpenKit.fire_escape(c, core, Vector3.RIGHT, y, top, 0.0)
	var deck := Rect2(core.position.x - 2.2, core.position.y - 0.6, 7.4, 10.6)   # ends at the stair side: nothing hangs over the flights
	c.floor_(deck.position.x, deck.end.x, deck.position.y, deck.end.y, top, &"steel", 0.2)
	c.railing(Vector3(deck.position.x, top, deck.position.y), Vector3(deck.position.x, top, deck.end.y))
	c.railing(Vector3(deck.position.x, top, deck.position.y), Vector3(deck.end.x, top, deck.position.y))
	c.railing(Vector3(deck.position.x, top, deck.end.y), Vector3(deck.end.x, top, deck.end.y))
	c.railing(Vector3(deck.end.x, top, core.position.y + float(gap[2]) + 0.2), Vector3(deck.end.x, top, deck.end.y))
	# watch cabin on the deck: two doors, windows all round
	var cab := Rect2(deck.position.x + 0.8, core.position.y + 1.6, 4.4, 6.0)
	var s := OpenKit.shell(c, cab, top, {"h": 2.6, "wall": &"panel_green", "roof": &"corrugated", "floor": &"wood", "doors": {Vector3.RIGHT: [3.0], Vector3.FORWARD: [2.2]},
		"door_w": 1.6, "door_h": 2.2, "parapet": 0.0})
	c.vbox(Vector3(cab.get_center().x, s.roof_y, cab.get_center().y), Vector3(5.4, 0.12, 7.0), &"corrugated")
	OpenKit.windows(c, cab, Vector3.LEFT, top, [1.6], 2.6, 1.6, 0.9, 1.0)
	OpenKit.windows(c, cab, Vector3.BACK, top, [1.6], 2.6, 1.6, 0.9, 1.0)
	c.post(Vector3(deck.end.x - 1.2, top, deck.end.y - 1.2), &"elevated")
	c.post(Vector3(cab.get_center().x, top, cab.get_center().y), &"elevated")
	for a: Vector3 in [Vector3(deck.position.x - 0.3, top - 0.4, deck.get_center().y), Vector3(deck.get_center().x, top - 0.4, deck.position.y - 0.3), Vector3(deck.get_center().x, top - 0.4, deck.end.y + 0.3)]:
		c.anchor(a)
	# foot of the tower: supply shed, woodpiles, a clear ring, pines beyond
	c.cover(Vector3(core.position.x - 3.0, y, core.get_center().y), Vector3(1.0, 1.2, 3.4), &"wood")
	OpenKit.crates(c, Vector3(core.get_center().x, y, core.end.y + 2.4), 2, 1, 2)
	c.post(Vector3(core.get_center().x, y, core.get_center().y), &"cover")
	c.post(Vector3(core.position.x - 5.0, y, core.position.y - 1.0), &"ground")
	c.barrel(Vector3(core.end.x + OpenKit.ESCAPE_OUT + 1.0, y, core.position.y - 1.0))
	c.barrel(Vector3(core.position.x - 1.5, y, core.end.y + 1.0))
	for i in int(r.get_area() / 60.0):
		var px := c.rng.randf_range(r.position.x + 1.0, r.end.x - 1.0)
		var pz := c.rng.randf_range(r.position.y + 1.0, r.end.y - 1.0)
		if deck.grow(4.0).has_point(Vector2(px, pz)):
			continue
		c.pine(Vector3(px, y, pz), c.rng.randf_range(9.0, 15.0))

static func far(lot: Dictionary) -> Array:
	var core := _core(lot)
	return [[OpenKit.center3(core, lot.y + TOP * 0.5), Vector3(1.6, TOP, 1.6), OpenKit.TINT[&"steel"]],
		[OpenKit.center3(core, lot.y + TOP + 1.6) - Vector3(1.1, 0, 0), Vector3(7.4, 3.2, 10.6), OpenKit.TINT[&"panel_green"]]]
