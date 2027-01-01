extends SectorRecipe
## Forest, open (and any small lot): camp in a clearing. Tents and log benches around a fire ring, a hunting stand with
## a stair as the high ground, pines only at the rim so the middle stays an open fight.

static func fits(area: StringName, role: StringName, size: Vector2) -> float:
	if area != &"sawmill" and area != &"wilds":
		return 0.0
	return 3.0 if role == &"open" else (2.0 if minf(size.x, size.y) < 15.0 else 0.6)

static func build(c: SectorCanvas, lot: Dictionary) -> void:
	var r: Rect2 = (lot.rect as Rect2).grow(-1.5)
	var y: float = lot.y
	var rng := c.rng
	var mid := OpenKit.center3(r, y)
	var reach := minf(r.size.x, r.size.y) * 0.5
	OpenKit.pad(c, Rect2(mid.x - reach * 0.6, mid.z - reach * 0.6, reach * 1.2, reach * 1.2), y, &"earth")
	# fire ring
	c.vcyl(mid, 0.9, 0.25, &"rock_dark", 9)
	c.vcyl(mid + Vector3(0, 0.25, 0), 0.6, 0.06, &"cable", 9)
	c.vbox(mid + Vector3(0, 0.3, 0), Vector3(0.5, 0.12, 0.5), &"lamp_dim", 0.6)
	c.colbox(mid, Vector3(1.6, 0.3, 1.6))
	# A 30 cm lip can quantize to one traversable 25 cm voxel. The
	# capsule cannot climb it. Keep paths outside the fire ring.
	c._nav_box(Transform3D(Basis.IDENTITY, mid + Vector3.UP * 0.5), Vector3(1.6, 1.0, 1.6))
	# log benches around it
	for k in 3:
		var a := TAU * k / 3.0 + rng.randf() * 0.5
		var p := mid + Vector3(cos(a), 0, sin(a)) * 2.9
		var along_x := absf(sin(a)) > absf(cos(a))
		c.cover(p, Vector3(2.4, 0.55, 0.55) if along_x else Vector3(0.55, 0.55, 2.4), &"wood")
	# tents: ridge tents as low cover
	var tents := 1 if reach < 9.0 else 2 + rng.randi() % 2
	for k in tents:
		var a := TAU * (k + 0.5) / tents + 0.6
		var p := mid + Vector3(cos(a), 0, sin(a)) * minf(reach * 0.62, 9.0)
		var along_x := k % 2 == 0
		var size := Vector3(3.2, 1.5, 2.2) if along_x else Vector3(2.2, 1.5, 3.2)
		c.cover_col(p, size)
		var ridge := Vector3.RIGHT if along_x else Vector3.BACK
		var lean := Vector3.BACK if along_x else Vector3.RIGHT
		for s: float in [-1.0, 1.0]:
			c.vboxc(p + lean * (0.55 * s) + Vector3(0, 0.75, 0), ridge * 3.2 + Vector3(0, 0.06, 0) + lean * 1.86, &"panel_green" if k % 2 == 0 else &"panel_sand",
				Basis(ridge, 0.94 * s * (1.0 if along_x else -1.0)))
		c.vbar(p - ridge * 1.6 + Vector3(0, 1.5, 0), p + ridge * 1.6 + Vector3(0, 1.5, 0), 0.06, &"wood")
	c.post(mid + Vector3(reach * 0.35, 0, -reach * 0.2), &"ground")
	c.post(mid + Vector3(-reach * 0.3, 0, reach * 0.35), &"cover")
	if reach >= 9.0:
		# hunting stand: deck on four posts with a stair, the high ground of the clearing
		var d := Rect2(r.position.x + 1.5, r.position.y + 1.5, 3.6, 3.6)
		var top := y + 3.4
		c.floor_(d.position.x, d.end.x, d.position.y, d.end.y, top, &"wood", 0.18)
		for q in 4:
			c.box(Vector3(d.position.x + 0.2 + (q % 2) * 3.2, y, d.position.y + 0.2 + (q / 2) * 3.2), Vector3(0.25, 3.3, 0.25), &"wood")
		c.stairs(Vector3(d.end.x + 5.8, y, d.position.y + 0.9), Vector3(d.end.x, top, d.position.y + 0.9), 1.4, &"wood")
		c.railing(Vector3(d.position.x, top, d.position.y), Vector3(d.position.x, top, d.end.y))
		c.railing(Vector3(d.position.x, top, d.position.y), Vector3(d.end.x, top, d.position.y))
		c.railing(Vector3(d.position.x, top, d.end.y), Vector3(d.end.x, top, d.end.y))
		c.vbox(Vector3(d.get_center().x, top + 2.3, d.get_center().y), Vector3(4.2, 0.12, 4.2), &"corrugated_rust")
		for q in 4:
			c.vbar(Vector3(d.position.x + 0.2 + (q % 2) * 3.2, top, d.position.y + 0.2 + (q / 2) * 3.2), Vector3(d.position.x + 0.2 + (q % 2) * 3.2, top + 2.3, d.position.y + 0.2 + (q / 2) * 3.2), 0.12, &"wood")
		c.post(Vector3(d.get_center().x, top, d.get_center().y), &"elevated")
		c.anchor(Vector3(d.get_center().x, top + 2.2, d.end.y + 0.4))
		OpenKit.crates(c, mid + Vector3(-reach * 0.5, 0, -reach * 0.1), 2, 1, 1)
		c.barrel(mid + Vector3(reach * 0.45, 0, reach * 0.3))
	# pines at the rim
	for i in int(r.get_area() / 70.0):
		var a := rng.randf() * TAU
		var p := mid + Vector3(cos(a) * r.size.x * 0.5, 0, sin(a) * r.size.y * 0.5) * rng.randf_range(0.82, 0.98)
		if reach >= 9.0 and Rect2(r.position.x, r.position.y, 12.0, 6.0).has_point(Vector2(p.x, p.z)):
			continue
		c.pine(p, rng.randf_range(9.0, 14.0))
