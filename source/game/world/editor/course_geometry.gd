extends ChunkLvl
## All modules are in metres and share the same port table as the validator.
## Each open edge has a clear central lane in both directions. The only
## obstructions are physical props outside this lane and full-height walls.
const Map := preload("res://game/world/editor/course_data.gd")
const T := Map.Tile
const H := 11.0
const R := Map.SIZE / 2.0
var cells: Array

func build(data: Dictionary) -> bool:
	if built or not Map.issue(data).is_empty():
		return false
	cells = data.cells.map(func(n): return int(n))
	ChunkMats.warm()
	build_static()
	return true

func _layout() -> void:
	set_bounds(-R, Map.WIDTH * Map.SIZE - R, -1.2, H + 0.5, -R, Map.HEIGHT * Map.SIZE - R)
	for i in Map.COUNT:
		var kind: int = cells[i]
		if kind == T.VOID:
			continue
		var p := Map.center(i)
		var y := Map.RISE if kind == T.DECK else 0.0
		if kind >= T.NORTH:
			var dir := _normal(kind - T.NORTH)
			ramp(p - dir * R, p + dir * R + Vector3.UP * Map.RISE, Map.SIZE, &"steel_light", 1.2)
			for k in range(-4, 6, 2):
				var mid := p + dir * k + Vector3.UP * (Map.RISE * (k + R) / Map.SIZE + 0.012)
				var across := dir.cross(Vector3.UP)
				for s in [-1, 1]:
					vbar(mid + across * s * 1.3, mid + dir * 0.6 + Vector3.UP * 0.2, 0.16, &"paint_yellow", 0.012)
		else:
			floor_(p.x - R, p.x + R, p.z - R, p.z + R, y, &"steel_light" if y > 0 else &"concrete", 1.2)
			_detail(p + Vector3.UP * y, kind)
		for side in 4:
			if not Map.connects(cells, i, side):
				var j := Map.neighbor(i, side)
				# At touching, non-traversable sides place one dividing wall. It is
				# centred on the grid line so both sides see its physical surface.
				if j < 0 or cells[j] == T.VOID or i < j:
					_course_boundary(p, side)
		floor_(p.x - R, p.x + R, p.z - R, p.z + R, H + 0.5, &"corrugated")
		box(p + Vector3.UP * (H - 0.65), Vector3(Map.SIZE, 0.65, 0.38), &"steel")
		vbox(p + Vector3.UP * (H - 0.78), Vector3(3.2, 0.13, 0.32), &"lamp_cool_dim")
		anchor(p + Vector3.UP * (H - 0.67))
		if i % 2 == 0 or kind in [T.START, T.FINISH]:
			light(p + Vector3.UP * 9.75, 15, 2.5, Color("fbd7ad") if y < 1 else Color("bce6ff"))

func _normal(side: int) -> Vector3:
	var d: Vector2i = Map.DIRECTIONS[side]
	return Vector3(d.x, 0, d.y)

func _course_boundary(p: Vector3, side: int) -> void:
	var dir := _normal(side)
	var mid := p + dir * R
	var along := dir.cross(Vector3.UP).abs()
	box(mid, along * Map.SIZE + dir.abs() * 0.4 + Vector3.UP * H, &"brick" if side % 2 == 0 else &"concrete_dark", true)
	for y in [0.35, 4.35, 9.75]:
		vbox(mid + Vector3.UP * y, along * Map.SIZE + dir.abs() * 0.425 + Vector3.UP * 0.18, &"paint_blue" if y < 6 else &"steel_light")
	for dx in [-4.25, 4.25]:
		vbox(mid + along * dx, Vector3(0.52, H, 0.52), &"steel")
		vbox(mid + along * dx + Vector3.UP * 0.8, Vector3(0.54, 0.32, 0.54), &"hazard")

func _detail(p: Vector3, kind: int) -> void:
	for s in [-1.0, 1.0]:
		for z in [-4.0, 4.0]:
			vbox(p + Vector3(2.0 * s, 0.004, z), Vector3(0.09, 0.008, 3.8), &"paint_yellow")
	match kind:
		T.COVER:
			prop_cover(p + Vector3(3.4, 0, -3.4), &"ibc_tote", Vector3(1.42, 1.35, 1.42))
			prop_cover(p + Vector3(-3.4, 0, 3.4), &"crate_wood_large", Vector3(2.0, 2.0, 2.0))
		T.TARGET:
			prop_cover(p + Vector3(-3.3, 0, -3.3), &"tool_chest", Vector3(1.2, 1.04, 0.9))
		T.START, T.FINISH:
			var mat := &"lamp_green" if kind == T.FINISH else &"lamp_warm"
			for s in [-1, 1]:
				vbox(p + Vector3(s * 2, 0.012, 0), Vector3(0.18, 0.018, 4.18), mat)
				vbox(p + Vector3(0, 0.012, s * 2), Vector3(4.18, 0.018, 0.18), mat)
			light(p + Vector3.UP * 3.1, 7, 2.1, Color("87efad") if kind == T.FINISH else Color("ffc984"))
