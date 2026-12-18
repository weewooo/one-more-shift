extends RefCounted
## Compact work van. Chunks supply the ground-level cover envelope.
## The imported mesh has a +Z nose and metres as units, shared by every instance.

const PATH := "res://assets/models/sw_vehicle/utility_van.glb"
const FITTINGS := [[], ["Service", "ToolBay"], ["Refrigeration"], ["Crew"]]
static var _parts := {}
static var _lock := Mutex.new()

static func available() -> bool:
	_lock.lock()
	if _parts.is_empty() and ResourceLoader.exists(PATH):
		var source := load(PATH) as PackedScene
		if source:
			var root := source.instantiate()
			var meshes := {}
			for item: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
				meshes[String(item.name)] = item.mesh
			root.free()
			if meshes.has_all(["Shell", "SlidingDoor", "Service", "ToolBay", "Refrigeration", "Crew"]):
				_parts = meshes
	var ready := not _parts.is_empty()
	_lock.unlock()
	return ready

static func place(c: ChunkBase, p: Vector3, yaw: float, paint: StringName, variant_id := 0) -> void:
	var pose := Transform3D(Basis(Vector3.UP, yaw), p)
	ChunkDress.contact(c, p, Vector3(1.9, 0.9, 4.4), yaw)
	c._prop_cols[c._cols.size()] = true
	if not available():
		# A fresh checkout can be opened before Godot has imported the model.
		c._col_xf(pose.translated_local(Vector3(0, 1.25, 0)), Vector3(1.7, 0.7, 2.3), false)
		DressLvl.car_at(c, p, yaw, paint)
		return
	c._col_xf(pose.translated_local(Vector3(0, 1.375, -0.5)), Vector3(1.72, 0.95, 3.2), false)
	var model := Node3D.new()
	model.name = "UtilityVan"
	model.transform = pose
	var kit: Array = ["Shell", "SlidingDoor"] + FITTINGS[variant_id]
	for part in kit:
		var mi := MeshInstance3D.new()
		mi.name = part
		mi.mesh = _parts[part]
		if part == "Shell" or part == "SlidingDoor":
			# The generator emits the body paint as the first surface of both parts.
			mi.set_surface_override_material(0, ChunkMats.get_mat(paint))
		if part == "SlidingDoor" and variant_id == 1:
			mi.position = Vector3(0.054, 0, -0.78)
		model.add_child(mi)
	c.add_child(model)
	c._register_kit(model, &"utility_van")
