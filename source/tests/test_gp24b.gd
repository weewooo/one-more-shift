extends RefCounted

func run() -> Array:
	var failures := []
	for id in ["ar", "smg", "pump"]:
		var scene := load("res://assets/models/weapons_v2/%s_v2.glb" % id) as PackedScene
		var root := scene.instantiate()
		for part in ["Body", "Muzzle", "SightPoint", "Trigger", "Pump" if id == "pump" else "Magazine"]:
			if not root.find_child(part, true, false):
				failures.append("%s lacks %s" % [id, part])
		var body := root.find_child("Body", true, false) as MeshInstance3D
		if body:
			var steel := body.mesh.surface_get_material(0) as StandardMaterial3D
			if steel == null or steel.metallic < 0.7 or steel.albedo_color.v > 0.5:
				failures.append("%s lost its blued steel material" % id)
		root.free()
	return failures
