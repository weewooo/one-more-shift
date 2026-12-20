extends RefCounted
## The 4.2 m galleries and condenser housings offer a launch onto the old 8.4 m
## perimeter. Check all four edges, including the space above both door sockets.
func run() -> Array:
	ChunkMats.warm()
	var room := preload("res://game/world/chunks/bunker_exchange.tscn").instantiate() as ChunkBase
	room.build_static()
	var failures := []
	var roof := room.get_node_or_null("YardGlazing") as MeshInstance3D
	if roof == null or roof.mesh == null or not roof.visible:
		failures.append("Bunker roof collision needs visible glazing")
	else:
		var cover := roof.transform * roof.get_aabb()
		for x: float in [-15.75, -12, 0, 12, 15.75]:
			for z: float in [-0.25, -7, -16, -26, -36, -45, -51.75]:
				var p := Vector3(x, roof.position.y + 0.05, z)
				if not cover.grow(0.06).has_point(p) or not room._solid_at(p):
					failures.append("Open or invisible bunker roof at %s" % p)
				if absf(x) > 15.5 or z > -0.5 or z < -51.5:
					if not room._solid_at(Vector3(x, 8.55, z)):
						failures.append("Gap above bunker wall at %s" % p)
	room.free()
	return failures
