extends Node
## Run with godot --headless --audio-driver Dummy res://tests/sw_visual.tscn -- --no-music --no-ambience

const RouteSeal := preload("res://game/world/chunks/route_seal.gd")

func _ready() -> void:
	ChunkMats.warm()
	var c := ChunkBase.new()
	var start := Time.get_ticks_usec()
	for i in 100:
		ChunkDress.stain(c, i * 4.0, 0, 2, 1, 0, true)
		ChunkDress.puddle(c, i * 4.0, 5, 2, 1, 0, 0.3)
	ChunkDress._patch(c, Vector3.ZERO, Vector3(0.005, 2, 1))
	ChunkDress._patch(c, Vector3.ZERO, Vector3(1, 2, 0.005))
	var elapsed := Time.get_ticks_usec() - start
	c._flush_mesh()
	var mesh := (c.get_node("Mesh") as MeshInstance3D).mesh
	var vertices := 0
	var errors := 0
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		vertices += a[Mesh.ARRAY_VERTEX].size()
		if a[Mesh.ARRAY_TEX_UV] == null or a[Mesh.ARRAY_TEX_UV].size() != a[Mesh.ARRAY_VERTEX].size():
			printerr("Missing UVs on surface ", s)
			errors += 1
		if not (mesh.surface_get_material(s) as StandardMaterial3D).albedo_texture:
			printerr("Missing alpha mask on surface ", s)
			errors += 1
	if vertices != 302 * 4 or not c._cols.is_empty():
		printerr("Expected one visual quad per patch and no collisions")
		errors += 1
	print("PATCHES 100 stains, 100 puddles, 2 wall streaks: ", vertices, " vertices in ", elapsed, " us")
	c.free()
	for cool in [false, true]:
		c = ChunkBase.new()
		if cool:
			ChunkDress.bay_window_cool(c, Vector3.ZERO, 4, 2, Vector3.RIGHT)
		else:
			ChunkDress.bay_window(c, Vector3.ZERO, 4, 2, Vector3.RIGHT)
		var pane := &"pane_cool" if cool else &"pane_warm"
		if c._surf(pane)["n"].is_empty() or not c._surf(pane)["n"][0].is_equal_approx(Vector3.RIGHT):
			printerr("Pane must face the room")
			errors += 1
		if _front(c, pane) <= _front(c, &"glass_dark") or _front(c, pane) >= _front(c, &"trim" if cool else &"steel"):
			printerr("Lit pane must be in front of backing glass and behind its frame: ", pane)
			errors += 1
		c.free()
	for key in [&"concrete", &"concrete_dark", &"lab", &"paint_red", &"paint_green", &"paint_blue", &"paint_white", &"paint_yellow"]:
		var m := ChunkMats.get_mat(key) as ShaderMaterial
		if m == null or float(m.get_shader_parameter("rough")) < 0.6:
			printerr("Unexpected gloss on ", key)
			errors += 1
	for tone: String in ["pine", "rock", "earth", "moss"]:
		var day := ChunkMats.get_mat(StringName(tone))
		var shadow := ChunkMats.get_mat(StringName(tone + "_dark"))
		if day == ChunkMats.get_mat(&"concrete") or shadow == ChunkMats.get_mat(&"concrete") or ChunkMats.tint_of(StringName(tone)).get_luminance() <= ChunkMats.tint_of(StringName(tone + "_dark")).get_luminance():
			printerr("Missing or indistinguishable crossing materials: ", tone)
			errors += 1
		if tone == "rock" and day.get_shader_parameter("paint_tex") != shadow.get_shader_parameter("paint_tex"):
			printerr("Missing shared terrain texture: ", tone)
			errors += 1
	if not _seals():
		printerr("Route shutter size, facing, material, collision or mesh reuse mismatch")
		errors += 1
	errors += _freight()
	if not _profiles():
		printerr("Invalid profile, valve, drain, door clearance or pipe holder")
		errors += 1
	if not _skyline_bays():
		printerr("Skyline windows must stay aligned to whole bays when a chunk turns or returns from the pool")
		errors += 1
	print("VISUAL: ", errors, " errors")
	get_tree().quit(1 if errors else 0)

func _front(c: ChunkBase, key: StringName) -> float:
	var x := -INF
	for v: Vector3 in c._surf(key)["v"]:
		x = maxf(x, v.x)
	return x

func _skyline_bays() -> bool:
	var c := ChunkBase.new()
	c.set_bounds(-15, 15, -1, 15, -40, 0)
	c.skyline(-30.0)
	c.build_static()
	var uv: PackedVector2Array = c._sky_towers.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var valid := not uv.is_empty() and uv.size() % 20 == 0
	for i in range(0, uv.size(), 20):
		# Two side faces, roof and two end faces. The roof has no windows.
		for offset: int in [0, 4, 12, 16]:
			var opposite: Vector2 = uv[i + offset + 2] - uv[i + offset]
			valid = valid and opposite.x >= 1 and opposite.y <= -1 and opposite == opposite.round()
	c.rotation.y = PI / 2.0
	c.skyline_avoid([AABB(Vector3(-300, -60, -300), Vector3(600, 240, 600))])
	c.skyline_avoid([])
	valid = valid and c._sky_towers.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] == uv
	c.free()
	return valid

func _freight() -> int:
	var errors := 0
	var c := ChunkBase.new()
	var size := Vector3(2.0, 0.94, 1.0)
	var start := Time.get_ticks_usec()
	for id in ChunkDress.Freight.LOADS:
		var mesh: Mesh
		for sideways in [false, true]:
			ChunkDress.kit(c, id, Vector3.ZERO, size, sideways)
			var model := c.get_child(-1) as MeshInstance3D
			var bb := ChunkBase.model_aabb(model)
			if not bb.size.is_equal_approx(size) or bb.get_center().distance_to(Vector3.UP * 0.47) > 0.001:
				printerr("Changed load envelope ", id, " ", bb)
				errors += 1
			if model.mesh.get_surface_count() != 1 or (mesh and mesh != model.mesh):
				printerr("Load must reuse a single surface: ", id)
				errors += 1
			mesh = model.mesh
		var arrays := mesh.surface_get_arrays(0)
		if arrays[Mesh.ARRAY_VERTEX].size() != arrays[Mesh.ARRAY_COLOR].size() or mesh.surface_get_material(0) != ChunkMats.get_mat(&"freight") or mesh.surface_get_material(0).get_shader_parameter(&"vertex_tint") != 1.0:
			printerr("Missing freight palette: ", id)
			errors += 1
	print("FREIGHT 6 types, 12 instances: ", Time.get_ticks_usec() - start, " us")
	if not c._cols.is_empty():
		errors += 1
	c._cols.append([Transform3D(Basis.IDENTITY, Vector3.UP * 0.25), Vector3(4, 0.25, 4)])
	c._resolve_kits()
	ChunkDress.contact(c, Vector3(0, 1, 0), size)
	ChunkDress.contact(c, Vector3(3.9, 0, 0), size)
	if c._surf(&"contact")["v"].size() != 48:
		printerr("Expected 12 supported contacts and no floating or overhanging quads")
		errors += 1
	c.free()
	return errors

func _seals() -> bool:
	var start := Time.get_ticks_usec()
	var valid := true
	var total := 0
	var directions := [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]
	for kind: StringName in [ConnectorDef.DOOR, ConnectorDef.VERTICAL, ConnectorDef.STREET, ConnectorDef.ROOFTOP]:
		var expected := Vector2(3.0, 3.5)
		if kind == ConnectorDef.STREET:
			expected = Vector2(16.0, 6.0)
		if kind == ConnectorDef.ROOFTOP:
			expected = Vector2(8.0, 4.0)
		var room := ChunkBase.new()
		room.set_bounds(-4, 4, -11, 12, -24, 0)
		var seal := RouteSeal.new()
		room.add_child(seal)
		var shared: Mesh
		for facing: Vector3 in directions:
			var port := ConnectorDef.make(kind, true, Vector3(3.4, -4.5, -12.0), facing)
			seal.setup(port)
			var view := seal.get_node("Shutter") as MeshInstance3D
			var bb := view.mesh.get_aabb()
			valid = valid and seal.position.is_equal_approx(port.pos) and seal.basis.z.is_equal_approx(facing)
			valid = valid and bb.position.z >= -0.0001 and bb.position.y <= 0.0001 and bb.end.y >= expected.y - 0.0001
			valid = valid and bb.position.x <= -expected.x * 0.5 + 0.0001 and bb.end.x >= expected.x * 0.5 - 0.0001
			valid = valid and seal.get_child_count() == 1 and seal.find_children("*", "CollisionObject3D", true, false).is_empty()
			valid = valid and (shared == null or shared == view.mesh)
			shared = view.mesh
			total += 1
		var red := false
		for i in shared.get_surface_count():
			red = red or shared.surface_get_material(i) == ChunkMats.get_mat(&"lamp_red")
		valid = valid and red and shared.get_surface_count() <= 8
		if kind == ConnectorDef.ROOFTOP:
			room.set_bounds(-10, 10, -8, 10, -39, 0)
			seal.setup(ConnectorDef.make(kind, true, Vector3.ZERO, Vector3.BACK))
			var wide := (seal.get_node("Shutter") as MeshInstance3D).mesh.get_aabb()
			valid = valid and wide.size.x >= 20.0 and wide.position.y <= -5.0
		room.free()
	print("SEALS ", total, " placements and broad landing in ", Time.get_ticks_usec() - start, " us")
	return valid

func _profiles() -> bool:
	var c := ChunkBase.new()
	ChunkDress.bevel_box(c, Vector3.ZERO, Vector3(2, 1, 0.6), &"steel", 0.035, Basis(Vector3.UP, 0.31))
	var surface := c._surf(&"steel")
	var v: PackedVector3Array = surface["v"]
	var n: PackedVector3Array = surface["n"]
	var ix: PackedInt32Array = surface["i"]
	var good := v.size() == 96 and ix.size() == 132
	for k in range(0, ix.size(), 3):
		var i := ix[k]
		var normal := (v[ix[k + 2]] - v[i]).cross(v[ix[k + 1]] - v[i]).normalized()
		good = good and normal.dot(n[i]) > 0.999 and normal.dot(v[i]) > 0.0
	ChunkDress.trench_drain(c, Vector3.ZERO)
	ChunkDress.valve(c, Vector3.ZERO, Vector3(0.7, 0.4, -0.5))
	for part: Dictionary in c._meshes.values():
		good = good and part["v"].size() == part["n"].size()
		for i: int in part["i"]:
			good = good and i >= 0 and i < part["v"].size()
	for direction: float in [-1.0, 1.0]:
		var door := ChunkBase.new()
		ChunkDress.door_surround(door, 0.0, 0.0, direction, 0.0, 3.0, 3.5)
		for section: Dictionary in door._meshes.values():
			for p: Vector3 in section["v"]:
				good = good and (p.y >= 3.499 or absf(p.x) >= 1.5)
		good = good and not door._surf(&"lamp_green")["v"].is_empty()
		ChunkDress.cage_light(door, Vector3(0, 4, 0))
		ChunkDress.wall_pipe(door, 4, direction, 3.5, 0, -6.5, 0.08, &"steel")
		ChunkDress.hung_pipe(door, Vector3(2, 3, 0), Vector3(2, 3, -6.5), 0.09, &"steel", 4.5)
		good = good and door._cols.is_empty()
		door.free()
	good = good and c._cols.is_empty()
	c.free()
	return good
