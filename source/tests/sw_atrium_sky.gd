extends Node3D
## A visual skyline from a different chunk must never cover the west basement descent.
func _ready() -> void:
	ChunkMats.warm()
	var hall := (load("res://game/world/chunks/atrium_rise.tscn") as PackedScene).instantiate() as ChunkBase
	var city := (load("res://game/world/chunks/bunker_exchange.tscn") as PackedScene).instantiate() as ChunkBase
	hall.build_static()
	city.build_static()
	add_child(hall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var misses := 0
	for x: float in [-13.9, -12.75, -11.6]:
		for i in 12:
			var p := Vector3(x, 0, -27).lerp(Vector3(x, -4.5, -33.3), (i + 0.5) / 12.0)
			if not _supported(space, p):
				misses += 1
		if not _supported(space, Vector3(x, -4.5, -34.5)):
			misses += 1
	# Neighbouring scenery covers this stair in plan. Reuse at two different levels.
	for drop: float in [0.0, 29.0, 0.0]:
		var occupied := hall.bounds
		occupied.position += Vector3(0, -drop, -62)
		city.skyline_avoid([occupied])
		var mesh := city._sky_mi.mesh
		var ground := false
		for surface in mesh.get_surface_count():
			if mesh.surface_get_material(surface) == ChunkMats.get_mat(&"skyline_ground"):
				ground = true
				var verts: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				for v in verts:
					if v.y >= occupied.position.y:
						misses += 1
						break
		if not ground:
			misses += 1
	hall.free()
	city.free()
	print("ATRIUM SKY ", "PASSED" if misses == 0 else "FAILED", " rays=39 placements=3 misses=", misses)
	AudioDirector.quit_game(0 if misses == 0 else 1)

func _supported(space: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.45, p - Vector3.UP * 0.45, 1)
	var hit := space.intersect_ray(ray)
	return not hit.is_empty() and (hit.position as Vector3).distance_to(p) < 0.06 and hit.normal.y > 0.7
