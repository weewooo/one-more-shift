extends SceneTree
## Fire across the first west bay at its cargo, open upper slot and deck.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	ChunkMats.warm()
	var hall := preload("res://game/world/chunks/warehouse_hall.tscn").instantiate() as ChunkBase
	hall.build_static()
	root.add_child(hall)
	await physics_frame
	await physics_frame
	var space := hall.get_world_3d().direct_space_state
	for probe in [[0.6, true], [1.54, true], [2.0, true], [3.6, false]]:
		var origin := Vector3(-4, probe[0], -9.85)
		var ray := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.LEFT * 3, 1)
		if space.intersect_ray(ray).is_empty() == probe[1]:
			printerr("Rack collision mismatch at ", origin)
			quit(1)
			return
	print("RACK PASSED (4 physics rays)")
	quit()
