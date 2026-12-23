extends SectorRecipe
## Quarry, open or dense, any size: site camp. Two office containers with a third on top and a stair up, a trailer,
## drum pallets, barriers and a light mast on a gravel pad. Low cover everywhere, one small high point.

static func fits(area: StringName, role: StringName, size: Vector2) -> float:
	if area != &"quarry":
		return 0.0
	return 3.0 if role == &"open" else (2.0 if role == &"dense" else (1.0 if minf(size.x, size.y) < 26.0 else 0.3))

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var r: Rect2 = (lot.rect as Rect2).grow(-1.5)
	var y: float = lot.y
	var rng := c.rng
	var mid := OpenKit.center3(r, y)
	OpenKit.pad(c, r, y, &"roof_gravel")
	var big := r.size.x >= 21.0 and r.size.y >= 15.0
	if big:
		# two containers side by side along x, one on top, stair on the +Z side
		var base := Vector3(r.position.x + 4.6, y, r.position.y + 3.0)
		OpenKit.container(c, base, true, "grey")
		OpenKit.container(c, base + Vector3(6.4, 0, 0), true, "green")
		OpenKit.container(c, base + Vector3(0, 2.59, 0), true, "rust")
		var stack := Rect2(base.x - 3.03, base.z - 1.22, 12.46, 2.44)
		OpenKit.roof_stair(c, stack, Vector3.BACK, y, y + 2.59, 12.2, -1.0, 1.1)
		c.post(base + Vector3(6.4, 2.59, 0), &"elevated")
		c.post(base + Vector3(3.0, 0, 5.0), &"ground")
		OpenKit.lamp(c, Vector3(r.end.x - 1.5, y, r.position.y + 1.5), Vector3.LEFT)
	OpenKit.crates(c, mid + Vector3(1.5, 0, 2.0), 2, 2, 1)
	OpenKit.barrier(c, mid + Vector3(-3.5, 0, 0.5), false)
	c.post(mid + Vector3(-1.0, 0, -2.5) if big else mid + Vector3(0, 0, -3.0), &"cover")
	c.barrel(mid + Vector3(3.6, 0, -1.0))
	if big:
		if r.size.x >= 30.0 and r.size.y >= 20.0:
			OpenKit.kit_cover(c, &"trailer_box", Vector3(r.end.x - 7.6, y, r.end.y - 2.2))      # 13.8 m long, along x
		OpenKit.barrier(c, mid + Vector3(2.0, 0, 6.0), true)
		c.barrel(Vector3(r.position.x + 2.0, y, r.end.y - 2.0))
		c.post(Vector3(r.end.x - 8.5, y, r.end.y - 3.0), &"flank")
		c.forest().boulder(Vector3(r.position.x + 3.5, y - 0.2, r.end.y - 5.0), Vector3(rng.randf_range(2.0, 3.0), 1.5, rng.randf_range(2.0, 3.0)), false)
		c.hazard_scene(&"saw_bench", mid + Vector3(-5.0, 0, 5.0), 0.0)
