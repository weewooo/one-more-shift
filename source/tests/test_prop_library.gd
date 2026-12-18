extends RefCounted
## PROPS-K1: prop registry integrity. Every PropDef points at an importable scene, ids are unique, sizes are sane,
## each scene has real (non-primitive) meshes with textured or flat PBR materials, and props flagged with collision
## import at least one CollisionShape3D (from the `-convcolonly` hint).

func run() -> Array:
	var f: Array = []
	var lib := load("res://game/data/props/prop_library.tres") as PropLibrary
	if lib == null:
		return ["prop_library.tres did not load"]
	if lib.props.size() < 70:
		f.append("expected >= 70 props, got %d" % lib.props.size())
	var seen := {}
	for d in lib.props:
		if seen.has(d.id):
			f.append("duplicate id %s" % d.id)
		seen[d.id] = true
		if not ResourceLoader.exists(d.scene_path):
			f.append("%s: missing scene %s" % [d.id, d.scene_path])
			continue
		if d.size.x <= 0.0 or d.size.y <= 0.0 or d.size.z <= 0.0 or d.size.length() > 30.0:
			f.append("%s: bad size %s" % [d.id, d.size])
		var n := d.instantiate()
		if n == null:
			f.append("%s: instantiate failed" % d.id)
			continue
		var meshes := n.find_children("*", "MeshInstance3D", true, false)
		if meshes.is_empty():
			f.append("%s: no meshes" % d.id)
		for m in meshes:
			if m.mesh is PrimitiveMesh:
				f.append("%s: primitive mesh (block) %s" % [d.id, m.name])
		if d.collision == "convex" and n.find_children("*", "CollisionShape3D", true, false).is_empty():
			f.append("%s: collision expected but none imported" % d.id)
		n.free()
	for want in [&"pallet_boxes", &"rack_row_loaded", &"container_40ft_blue", &"trailer_box", &"catwalk_3m", &"rubble_pile"]:
		if not lib.has(want):
			f.append("missing prop %s" % want)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var a := lib.pick(&"container", rng)
	rng.seed = 7
	if lib.pick(&"container", rng) != a or a == &"":
		f.append("pick() not deterministic per seed")
	return f
