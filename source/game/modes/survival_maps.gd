extends RefCounted
## Finds the zombie map. Tests may name another scene script through tree meta `oms_zombie_map`.
const DEPOT := "res://game/world/zmap/depot.tscn"
const STUB := "res://tests/zmap_stub.gd"
const OVERRIDE := &"oms_zombie_map"

static var _task := -1
static var _path := ""
static var _built: Node3D

## Starts building on a worker thread, so the loading screen stays alive. create() takes the result.
static func begin(tree: SceneTree) -> void:
	if _task >= 0:
		return
	ChunkMats.warm()
	ChunkLvl.warm_hazards()
	_path = path_for(tree)
	var path := _path
	_task = WorkerThreadPool.add_task(func() -> void: _built = build(path), true, "zombie map")

static func waiting() -> bool:
	return _task >= 0 and not WorkerThreadPool.is_task_completed(_task)

static func create(tree: SceneTree) -> Node3D:
	var path := path_for(tree)
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var map := _built
		_built = null
		if map != null and _path == path:
			return map
		if map != null:
			map.free()
	ChunkMats.warm()
	return build(path)

static func path_for(tree: SceneTree) -> String:
	var path := str(tree.get_meta(OVERRIDE, "")) if tree != null else ""
	if path.is_empty():
		path = DEPOT if ResourceLoader.exists(DEPOT) else STUB
	return path

## Safe on a worker thread once ChunkMats and the hazard scenes are warm: nothing enters the tree here.
static func build(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		push_error("No zombie map: %s" % path)
		return null
	if path == DEPOT:
		return ZombieMap.create()
	var source: Resource = load(path)
	var map: Node3D = (source as PackedScene).instantiate() if source is PackedScene else (source as GDScript).new()
	if map.has_method(&"build_static") and not map.get(&"built"):
		map.build_static()
	return map
