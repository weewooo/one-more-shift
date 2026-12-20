extends RefCounted
## Only the canonical, bounded payload is sent in WELCOME. No client file
## names or imported resources are used to reconstruct an editor layout.
const Course := preload("res://game/world/editor/course_data.gd")
const MAX_BYTES := 2000

static func host_data(mode: String) -> Dictionary:
	if mode == "course":
		return sanitize(mode, Course.read_map())
	if mode in ["push","daily","custom"]:
		return sanitize(mode, preload("res://game/net/coop_push.gd").host_data(mode))
	return {}

static func sanitize(mode: String, data: Dictionary) -> Dictionary:
	if data.size() > 3:
		return {}
	for key in data:
		if typeof(key) != TYPE_STRING or key.length() > 6:
			return {}
	var clean := {}
	match mode:
		"course":
			# Includes both ends of each ramp and flood-fill from the sole
			# spawn. This bounds all loops before any scene is constructed.
			if not Course.issue(data).is_empty():
				return {}
			var cells: Array = data.cells
			clean = {"schema":1,"cells":cells.map(func(n): return int(n))}
		"custom":
			if data.size() != (3 if data.has("schema") else 2):
				return {}
			if not Course._integer(data.get("schema",1),1,1) or not ChunkGenerator.valid_route(data):
				return {}
			var rooms: Array = data.rooms
			clean = preload("res://game/net/coop_push.gd").sanitize(mode,{"rooms":rooms.duplicate(),"seed":int(data.seed)})
		"daily":
			if data.size() != 2 or not data.get("key") is String or data.key.length() != 10:
				return {}
			if typeof(data.get("seed")) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(data.seed)):
				return {}
			clean = preload("res://game/net/coop_push.gd").sanitize(mode,data)
		"push","arena":
			return {}
		_:
			return {}
	return clean if JSON.stringify(clean).to_utf8_buffer().size() <= MAX_BYTES else {}
