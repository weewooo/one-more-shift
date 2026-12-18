class_name EnemyModelPool
extends RefCounted
## Enemy glb model instances built off-thread ahead of need (Rifleman._build_model took ~15 ms per enemy on the main thread).
## take(path) returns a ready, parentless instance or null (caller then instantiates itself); top_up() refills the stock in the background.

const STOCK := 4
static var _scenes := {}           ## main thread holds strong references for the level
static var _stocked := false
static var _ready_nodes := {}      ## path -> Array[Node]
static var _building := {}         ## path -> int in-flight tasks
static var _tasks: Array[int] = []
static var _mutex := Mutex.new()

static func take(path: String) -> Node:
	_stocked = false
	_mutex.lock()
	_building[path] = _building.get(path, 0)           # remember the path so top_up keeps it stocked
	var arr: Array = _ready_nodes.get(path, [])
	var n: Node = arr.pop_back() if not arr.is_empty() else null
	_ready_nodes[path] = arr
	_mutex.unlock()
	if GenProf.on:
		GenProf.note("pool.hit" if n else "pool.miss")
	return n

static func top_up() -> void:
	for i in range(_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
	if _stocked:
		return
	_mutex.lock()
	var paths := _building.keys()
	_mutex.unlock()
	for path in paths:
		_mutex.lock()
		var have: int = (_ready_nodes.get(path, []) as Array).size() + int(_building[path])
		_mutex.unlock()
		if have >= STOCK:
			continue
		if not _scenes.has(path):
			warm(path)
		var scene := _scenes.get(path) as PackedScene
		if scene == null:
			continue
		_mutex.lock()
		_building[path] += 1
		_mutex.unlock()
		_tasks.append(WorkerThreadPool.add_task(func() -> void:
			var inst := scene.instantiate()
			_mutex.lock()
			(_ready_nodes[path] as Array).append(inst)
			_building[path] -= 1
			_mutex.unlock()))
		return                                          # one task per call keeps the main thread cost flat

	_stocked = true

## Registers a path and loads its scene now (call at level load, not mid-fight).
static func warm(path: String) -> void:
	if _scenes.has(path):
		return
	_scenes[path] = load(path) as PackedScene
	_stocked = false
	_mutex.lock()
	if not _ready_nodes.has(path):
		_ready_nodes[path] = []
	_building[path] = _building.get(path, 0)
	_mutex.unlock()

static func shutdown() -> void:
	# Workers publish under the mutex. Never hold it while joining.
	for task in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()
	for stock in _ready_nodes.values():
		for node in stock:
			node.free()
	_ready_nodes.clear()
	_building.clear()
	_scenes.clear()
	_stocked = false
