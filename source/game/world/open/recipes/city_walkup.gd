extends SectorRecipe
## City, dense: brick walk-up block of 3 to 6 storeys. Shop floor open front and back (plus a side door on wide lots),
## fire escape up the side to the roof, roof units as cover. The bread-and-butter building of the city.

const WALLS: Array[StringName] = [&"brick", &"brick_dark", &"concrete", &"brick"]

static func fits(area: StringName, role: StringName, size: Vector2) -> float:
	if area != &"town" or minf(size.x, size.y) < 14.0:
		return 0.0
	return 3.0 if role != &"open" else 2.2      # the outer ring of a town is still built up, with squares between

static func _plan(lot: Dictionary) -> Dictionary:
	var g := OpenKit.lot_rng(lot)
	var f: Vector3 = lot.front
	var side := OpenKit.right_of(f) * (1.0 if g.randi() % 2 == 0 else -1.0)
	var body := OpenKit.front_rect((lot.rect as Rect2).grow(-0.5), f, 34.0, 26.0)   # big lots keep a paved court behind
	body = OpenKit.grow_side(body, side, -(OpenKit.ESCAPE_OUT + 0.3))
	return {"body": body, "side": side, "floors": 3 + g.randi() % 4, "wall": WALLS[g.randi() % WALLS.size()]}

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var p := _plan(lot)
	var body: Rect2 = p.body
	var f: Vector3 = lot.front
	var side: Vector3 = p.side
	var y: float = lot.y
	var fw := OpenKit.span(body, f)
	var sw := OpenKit.span(body, side)
	var doors := {f: [fw * 0.5], -f: [fw * (0.3 if fw > 12.0 else 0.5)]}
	if fw > 22.0:
		doors[f] = [fw * 0.28, fw * 0.72]
	if sw > 18.0:
		doors[-side] = [sw * 0.5]
	var b := OpenKit.block(c, body, y, {"floors": p.floors, "wall": p.wall, "base": &"concrete_dark", "doors": doors,
		"escape": [side, (sw - OpenKit.ESCAPE_LEN) * 0.5]})
	var inner: Rect2 = b.inner
	# shop floor: a counter across the room and shelving along one wall, both cover
	var mid := OpenKit.center3(inner, y)
	var across := OpenKit.right_of(f).abs()
	c.cover(mid + f * -1.5, across * minf(fw * 0.35, 5.0) + Vector3(0, 1.1, 0) + f.abs() * 0.8, &"wood")
	OpenKit.kit_cover(c, &"shelf_steel_frame", OpenKit.wall_point(inner, -side, sw * 0.3, -0.8, y), side.x == 0.0)
	c.post(mid + f * -3.0, &"cover")
	c.post(OpenKit.wall_point(body, -f, fw * 0.5, 3.0, y), &"flank")
	c.post(OpenKit.center3(body, b.roof_y) + f * (OpenKit.depth(body, f) * 0.3), &"elevated")
	OpenKit.roof_dress(c, body, b.roof_y, 3 + c.rng.randi() % 3)
	c.hazard_scene(&"fuse_cabinet", OpenKit.wall_point(body, f, fw * 0.5 + 2.6, 0.12, y), atan2(f.x, f.z))
	c.barrel(OpenKit.wall_point(body, -f, fw * 0.5 + 3.0, 1.2, y))

static func far(lot: Dictionary) -> Array:
	var p := _plan(lot)
	return [OpenKit.far_box(p.body, lot.y, 4.5 + (int(p.floors) - 1) * OpenKit.STOREY, p.wall)]
