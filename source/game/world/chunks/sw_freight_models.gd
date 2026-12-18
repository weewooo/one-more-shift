extends RefCounted
## Static dressing for the original load IDs. The physics envelopes remain owned by the rooms.
## Reuse a single vertex-coloured mesh per type so a stocked rack does not multiply material draws.

const LOADS := [&"ibc_tote", &"crate_wood_large", &"crate_wood_long", &"pallet_boxes", &"pallet_boxes_open", &"pallet_drums"]
static var _models := {}
static var _lock := Mutex.new()

static func instance(id: StringName, size: Vector3, yaw: float) -> MeshInstance3D:
	_lock.lock()
	var mesh: ArrayMesh = _models.get(id)
	if mesh == null:
		var parts := ChunkBase.new()
		match id:
			&"ibc_tote":
				_liquid_tote(parts)
			&"crate_wood_large", &"crate_wood_long":
				_transit_case(parts, id == &"crate_wood_long")
			&"pallet_drums":
				_drum_pallet(parts)
			_:
				_cartons(parts, id == &"pallet_boxes_open")
		mesh = _combine(parts)
		parts.free()
		_models[id] = mesh
	_lock.unlock()
	var model := MeshInstance3D.new()
	model.name = id
	model.mesh = mesh
	# Both case variants are authored long side along X, independent of the scanned props' pivots.
	if id in [&"crate_wood_large", &"crate_wood_long"] and size.z > size.x:
		yaw += PI * 0.5
		size = Vector3(size.z, size.y, size.x)
	model.rotation.y = yaw
	model.scale = size / mesh.get_aabb().size
	return model

static func _combine(parts: ChunkBase) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var colors := PackedColorArray()
	for key in parts._meshes:
		var part: Dictionary = parts._meshes[key]
		var tint := (ChunkMats.get_mat(key) as StandardMaterial3D).albedo_color.srgb_to_linear()
		var offset := vertices.size()
		for index: int in part["i"]:
			indices.append(offset + index)
		for p: Vector3 in part["v"]:
			# Ambient occlusion at the pallet feet, independent of room lighting or shadow quality.
			var darkening := 0.64 + 0.36 * smoothstep(0.0, 0.33, p.y)
			colors.append(Color(tint.r * darkening, tint.g * darkening, tint.b * darkening))
		vertices.append_array(part["v"])
		normals.append_array(part["n"])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.surface_set_material(0, ChunkMats.get_mat(&"freight"))
	return result

## Two fork pockets along X. Separated stringers and visible crossboards retain clear gaps.
static func _pallet(c: ChunkBase, depth: float, polymer := false) -> void:
	var mat := &"trim" if polymer else &"wood"
	for x: float in [-0.525, 0.0, 0.525]:
		c.vbox(Vector3(x, 0, 0), Vector3(0.15, 0.022, depth), mat)
		for z: float in [-0.42, 0.0, 0.42]:
			c.vbox(Vector3(x, 0.022, z * depth), Vector3(0.134, 0.096, 0.15 * depth), &"cable" if polymer else mat)
	if polymer:
		ChunkDress.bevel_box(c, Vector3(0, 0.138, 0), Vector3(1.2, 0.04, depth), &"trim", 0.009)
	else:
		for j in 5:
			c.vbox(Vector3(0, 0.118, (j - 2) * depth * 0.206), Vector3(1.2, 0.026, depth * 0.176), &"packing_board")

## Rotomoulded tank with a tapered shoulder, deep top cap, recessed outlet and welded cage.
static func _liquid_tote(c: ChunkBase) -> void:
	_pallet(c, 1.0, true)
	ChunkDress.bevel_box(c, Vector3(0, 0.628, 0), Vector3(1.102, 0.94, 0.894), &"drum_poly", 0.105)
	c.vcyl(Vector3(0, 1.098, 0), 0.163, 0.03, &"trim", 16)
	c.vcyl(Vector3(0, 1.128, 0), 0.137, 0.052, &"paint_red", 16)
	c.vboxc(Vector3(0, 1.175, 0), Vector3(0.21, 0.018, 0.041), &"rust")
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			c.vcyl(Vector3(s * 0.536, 0.158, t * 0.436), 0.025, 0.96, &"trim", 8)
		for i in 5:
			var bottom := 0.431 if i == 2 else 0.158
			c.vcyl(Vector3((i - 2) * 0.18, bottom, s * 0.46), 0.01, 1.118 - bottom, &"steel", 6)
		for i in 4:
			c.vcyl(Vector3(s * 0.56, 0.158, (i - 1.5) * 0.172), 0.01, 0.96, &"steel", 6)
		for y: float in [0.19, 0.431, 0.658, 0.885, 1.105]:
			var rail := &"trim" if y < 0.2 or y > 1 else &"steel_light"
			c.vboxc(Vector3(0, y, s * 0.467), Vector3(1.09, 0.024, 0.022), rail)
			c.vboxc(Vector3(s * 0.572, y, 0), Vector3(0.022, 0.024, 0.89), rail)
			for t: float in [-1.0, 1.0]:
				c.vbar(Vector3(t * 0.535, y, s * 0.467), Vector3(t * 0.572, y, s * 0.433), 0.024, rail)
		# Two flush inspection plates and a simple colour-coded loading band.
		c.vboxc(Vector3(0.157, 0.77, s * 0.482), Vector3(0.334, 0.207, 0.018), &"trim")
		c.vboxc(Vector3(0.157, 0.77, s * 0.494), Vector3(0.294, 0.167, 0.009), &"paint_white")
		c.vboxc(Vector3(0.048, 0.77, s * 0.50), Vector3(0.054, 0.156, 0.007), &"paint_yellow")
		c.vpipe(Vector3(0, 0.306, 0.436 * s), Vector3(0, 0.306, 0.54 * s), 0.069, &"trim", 10)
		c.vpipe(Vector3(0, 0.306, 0.54 * s), Vector3(0, 0.306, 0.56 * s), 0.047, &"steel", 8)
		c.vboxc(Vector3(0.043, 0.37, 0.524 * s), Vector3(0.125, 0.021, 0.032), &"paint_red")

## Road cases use contrasting skids, protected corners, a recessed lid seam and over-centre catches.
static func _transit_case(c: ChunkBase, green: bool) -> void:
	var panel := &"paint_green" if green else &"wood"
	var frame := &"steel" if green else &"packing_board"
	ChunkDress.bevel_box(c, Vector3(0, 0.483, 0), Vector3(1.90, 0.746, 0.912), panel, 0.033)
	c.vboxc(Vector3(0, 0.863, 0), Vector3(1.89, 0.02, 0.90), &"cable")
	ChunkDress.bevel_box(c, Vector3(0, 0.908, 0), Vector3(1.96, 0.07, 0.962), frame, 0.015)
	for x: float in [-0.785, 0.0, 0.785]:
		ChunkDress.bevel_box(c, Vector3(x, 0.055, 0), Vector3(0.135, 0.11, 0.952), &"trim", 0.012)
	for s: float in [-1.0, 1.0]:
		for y: float in [0.153, 0.794]:
			c.vboxc(Vector3(0, y, s * 0.473), Vector3(1.96, 0.085, 0.034), frame)
			c.vboxc(Vector3(s * 0.97, y, 0), Vector3(0.04, 0.085, 0.91), frame)
		for y: float in [0.335, 0.48, 0.625]:
			c.vboxc(Vector3(0, y, s * 0.456), Vector3(1.78, 0.006, 0.004), &"trim")
			c.vboxc(Vector3(s * 0.95, y, 0), Vector3(0.004, 0.006, 0.78), &"trim")
		for t: float in [-1.0, 1.0]:
			c.vboxc(Vector3(s * 0.951, 0.477, t * 0.459), Vector3(0.098, 0.69, 0.082), &"trim")
			c.vboxc(Vector3(t * 0.594, 0.49, s * 0.474), Vector3(0.064, 0.724, 0.033), &"steel")
			c.vboxc(Vector3(t * 0.594, 0.844, s * 0.489), Vector3(0.1, 0.142, 0.022), &"trim")
			c.vboxc(Vector3(t * 0.594, 0.851, s * 0.499), Vector3(0.054, 0.094, 0.012), &"steel_light")
		c.vboxc(Vector3(s * 0.956, 0.5, 0), Vector3(0.02, 0.176, 0.348), &"trim")
		c.vboxc(Vector3(s * 0.975, 0.5, 0), Vector3(0.02, 0.037, 0.26), &"steel_light")
		for z: float in [-0.132, 0.132]:
			c.vboxc(Vector3(s * 0.969, 0.5, z), Vector3(0.037, 0.096, 0.033), &"steel")
		c.vboxc(Vector3(0.27 * s, 0.57, s * 0.46), Vector3(0.308, 0.19, 0.008), &"paint_white")
		c.vboxc(Vector3(0.27 * s, 0.621, s * 0.466), Vector3(0.26, 0.027, 0.006), &"paint_blue")
	for x: float in [-0.785, 0.0, 0.785]:
		c.vboxc(Vector3(x, 0.94, 0), Vector3(0.056, 0.014, 0.914), &"trim")

static func _cartons(c: ChunkBase, open: bool) -> void:
	_pallet(c, 0.8)
	var rows := 2 if open else 3
	for row in rows:
		for col in 3:
			for s: float in [-1.0, 1.0]:
				if open and row == 1 and col == 2 and s > 0.0:
					continue
				var p := Vector3((col - 1) * 0.4, 0.293 + row * 0.298, s * 0.198)
				var tint := &"wood" if (col + row + int(s)) % 3 == 0 else &"packing_board"
				ChunkDress.bevel_box(c, p, Vector3(0.39, 0.298, 0.388), tint, 0.012)
				if row == rows - 1 or (open and row == 0 and col == 2 and s > 0.0):
					c.vboxc(p + Vector3(0, 0.15, 0), Vector3(0.044, 0.004, 0.37), &"wood")
				if (col + row) % 2 == 0:
					c.vboxc(p + Vector3(-0.094, 0.018, s * 0.195), Vector3(0.14, 0.096, 0.005), &"paint_white")
	if not open:
		for x: float in [-0.41, 0.41]:
			for z: float in [-0.397, 0.397]:
				c.vboxc(Vector3(x, 0.584, z), Vector3(0.029, 0.92, 0.008), &"trim")
				c.vboxc(Vector3(x, 0.56, z * 1.012), Vector3(0.05, 0.066, 0.008), &"steel_light")
			c.vboxc(Vector3(x, 1.046, 0), Vector3(0.029, 0.008, 0.798), &"trim")

## Diameter and deck spacing leave a real gap between all four drums.
static func _drum_pallet(c: ChunkBase) -> void:
	_pallet(c, 1.15)
	for x: float in [-0.292, 0.292]:
		for z: float in [-0.281, 0.281]:
			var p := Vector3(x, 0.144, z)
			var color := &"paint_blue" if z < 0 else (&"paint_green" if x < 0 else &"rust")
			c.vcyl(p, 0.261, 0.874, color, 18)
			for y: float in [0.0, 0.264, 0.59, 0.853]:
				c.vcyl(p + Vector3.UP * y, 0.269, 0.022, &"trim" if y == 0.0 or y > 0.8 else &"steel", 18)
			c.vcyl(p + Vector3.UP * 0.875, 0.247, 0.004, color, 18)
			c.vcyl(p + Vector3(0.14, 0.879, -0.07), 0.034, 0.016, &"steel_light", 8)
			c.vcyl(p + Vector3(-0.141, 0.879, 0.07), 0.021, 0.013, &"trim", 8)
