extends RefCounted

func run() -> Array:
	var errors := []
	var room := ChunkBase.new()
	room.vbox(Vector3.ZERO, Vector3.ONE, &"steel")
	room.vbox(Vector3.ZERO, Vector3.ONE, &"steel")
	if room._meshes[&"steel"].i.size() != 36:
		errors.append("duplicate closed box was not suppressed")
	# A taller box has the same bottom face only.
	room.vbox(Vector3.ZERO, Vector3(1, 2, 1), &"steel")
	if room._meshes[&"steel"].i.size() != 66:
		errors.append("different thickness lost noncoincident faces")
	room.vbox(Vector3.UP * 2, Vector3.ONE, &"steel")
	if room._meshes[&"steel"].i.size() != 102:
		errors.append("touching opposite faces must be independent")
	room.vbox(Vector3.ZERO, Vector3.ONE, &"brick")
	room.vbox(Vector3.ZERO, Vector3.ONE, &"glass_dark")
	room.vbox(Vector3.ZERO, Vector3.ONE, &"glass_dark")
	if room._meshes[&"brick"].i.size() != 36 or room._meshes[&"glass_dark"].i.size() != 72:
		errors.append("material boundaries or transparent layers collapsed")
	room.free()
	return errors
