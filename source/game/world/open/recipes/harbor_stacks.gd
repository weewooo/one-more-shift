extends SectorRecipe
## Harbor, any role: container stack field. Rows of 20 ft boxes one to three high with 3.6 m aisles and a cross aisle
## every two boxes; a steel stair on the first row leads onto the stacks. Close fights in the aisles, long ones on top.

const COLORS := ["blue", "green", "grey", "red", "rust"]
const LEN := 6.06
const WID := 2.44
const HGT := 2.59

static func fits(area: StringName, role: StringName, _size: Vector2) -> float:
	if area == &"port":
		return 3.0 if role == &"dense" else 2.0
	return 0.5 if area == &"freight" and role == &"open" else 0.0

static func _field(lot: Dictionary) -> Rect2:
	return OpenKit.front_rect((lot.rect as Rect2).grow(-1.5), -(lot.front as Vector3), 42.0, 42.0)

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var r := _field(lot)
	var y: float = lot.y
	var rng := c.rng
	OpenKit.pad(c, (lot.rect as Rect2).grow(-0.5), y, &"concrete_dark")
	# boxes lie along x; rows step along z
	var rows := maxi(1, int((r.size.y + 3.6) / (WID + 3.6)))
	var per := maxi(1, int((r.size.x - 2.0) / (LEN + 0.3)))
	var stair_done := false
	for row in rows:
		var z := r.position.y + WID * 0.5 + row * (WID + 3.6)
		var x := r.position.x + (2.0 if r.size.x > 12.0 else 0.0) + LEN * 0.5
		for k in per:
			if k > 0 and k % 2 == 0:
				x += 3.2                       # cross aisle
			if x + LEN * 0.5 > r.end.x:
				break
			var levels := 1 + rng.randi() % 3
			if rng.randi() % 7 == 0:
				levels = 0                     # a gap in the row: a way through, a place for a post
			for lv in levels:
				OpenKit.container(c, Vector3(x, y + lv * HGT, z), true, COLORS[rng.randi() % COLORS.size()])
			if levels == 0:
				c.post(Vector3(x, y, z), &"cover")
				if rng.randi() % 2 == 0:
					c.barrel(Vector3(x + 1.6, y, z + 0.5))
			elif levels == 2 and not stair_done and row < rows - 1 and r.size.x > 18.0:
				# stair along the aisle side of this two-high stack, then the stack is a platform
				var box := Rect2(x - LEN * 0.5, z - WID * 0.5, LEN + (LEN + 0.3 if k % 2 == 0 and x + LEN * 1.5 + 0.3 < r.end.x else 0.0), WID)
				if box.size.x > LEN:
					OpenKit.container(c, Vector3(x + LEN + 0.3, y, z), true, "grey")
					OpenKit.container(c, Vector3(x + LEN + 0.3, y + HGT, z), true, "rust")
					OpenKit.roof_stair(c, box, Vector3.BACK, y, y + HGT * 2.0, 0.3, 1.0, 1.1)
					c.post(Vector3(x + 1.0, y + HGT * 2.0, z), &"elevated")
					stair_done = true
					x += LEN + 0.3
			elif levels == 1 and rng.randi() % 3 == 0:
				c.post(Vector3(x, y + HGT, z), &"elevated")
			x += LEN + 0.3
	# the apron in front of the stacks: crates and a barrier, a post watching the road
	var f: Vector3 = lot.front
	var whole: Rect2 = (lot.rect as Rect2).grow(-2.0)
	var fw := OpenKit.span(whole, f)
	if OpenKit.depth(whole, f) > OpenKit.depth(r, f) + 7.0:
		OpenKit.crates(c, OpenKit.wall_point(whole, f, fw * 0.3, -3.0, y), 2, 1, 2)
		OpenKit.barrier(c, OpenKit.wall_point(whole, f, fw * 0.62, -2.5, y), f.x == 0.0)
		c.post(OpenKit.wall_point(whole, f, fw * 0.5, -4.5, y), &"ground")
		c.barrel(OpenKit.wall_point(whole, f, fw * 0.75, -3.5, y))
	c.post(OpenKit.center3(r, y) + Vector3(0, 0, WID * 0.5 + 1.8), &"flank")
	c.hazard_scene(&"cargo", OpenKit.center3(r, y + 9.0), 0.0)

static func far(lot: Dictionary) -> Array:
	var r := _field(lot)
	return [[OpenKit.center3(r, lot.y + 2.6), Vector3(r.size.x - 3.0, 5.2, r.size.y - 2.0), OpenKit.TINT[&"corrugated_rust"]]]
