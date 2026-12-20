extends RefCounted

const Drop := preload("res://game/modes/survival_perk.gd")
const Models := preload("res://game/modes/survival_pickup_model.gd")

func run() -> Array:
	var failures := []
	var ammo := Models.model("ammo")
	var perk := Models.model("movement")
	if ammo == perk or ammo.get_aabb().size.x <= perk.get_aabb().size.x:
		failures.append("MAX AMMO must have its own wider case silhouette")
	for kind in ["ammo", "weapon", "movement", "lash", "kick", "supply", "survive"]:
		var mesh := Models.model(kind)
		if mesh != Models.model(kind) or mesh.get_surface_count() != 2:
			failures.append("pickup geometry must be cached with a separate light surface")
			continue
		for i in 2:
			var arrays := mesh.surface_get_arrays(i)
			if arrays[Mesh.ARRAY_VERTEX].size() == 0 or arrays[Mesh.ARRAY_VERTEX].size() != arrays[Mesh.ARRAY_COLOR].size():
				failures.append("missing pickup geometry or colour data")
	if Drop.opacity(0.0, 30.0) != 1.0 or Drop.opacity(30.0, 30.0) != 0.0 or not is_equal_approx(Drop.opacity(28.5, 30.0), 0.5):
		failures.append("pickup expiration must fade continuously")
	return failures
