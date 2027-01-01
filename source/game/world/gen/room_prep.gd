extends RefCounted
## What Push needs before its scene opens, done behind the loading picture in single steps, so that the picture keeps moving:
## shared models, the list of rooms and the first rooms of the chain. The scene itself then only has to put them in place.
## Files are read by the engine's loader, rooms are built on other threads. Guessing wrong costs time, never the result:
## endless.gd decides about the seed, the streamer builds whatever is missing.

const Vegetation := preload("res://game/world/dress/vegetation.gd")
const PushRoute := preload("res://game/world/gen/push_route.gd")
const FIRST := 8                       ## pieces of the chain built ahead: what the streamer asks for from the first door
const Locker := preload("res://game/world/props/gun_locker.gd")
const PipelineWarm := preload("res://game/fx/pipeline_warm.gd")
const PLACE := "res://game/world/chunks/places/%s.gd"
## Every room asks for these while it is being built. Read there, the main thread waited 0.3 s for them.
const SCRIPTS := ["res://game/world/chunks/kit_fit.gd", "res://game/world/props/loose_fill.gd", "res://game/world/chunks/exit_sign.gd"]
const LOOK := 90                       ## pieces whose files are read during the first quiet seconds, in the order of the chain
static var _scripts := {}              ## path -> script, kept: otherwise every room would read them anew
static var _busy := false
static var _seed := -1
static var _scenes := {}               ## id -> PackedScene

static func begin(tree: SceneTree) -> void:
	if not _busy:
		_busy = true
		_run(tree)

static func waiting() -> bool:
	return _busy

static func _run(tree: SceneTree) -> void:
	# Read by the engine's loader first: what waits for the graphics driver then waits there.
	for path: String in SCRIPTS:
		_ask(path)
	var held: Array = []
	for path: String in Vegetation.paths() + ChunkBase.shared_paths() + ChunkLvl.hazard_paths():
		if ResourceLoader.load_threaded_request(path) == OK:
			held.append(path)
	var keep: Array = []                # until the jobs below have taken them over
	for path: String in held:
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await tree.process_frame
		keep.append(ResourceLoader.load_threaded_get(path))
	await _fetch(tree)
	for job: Callable in [ChunkMats.warm, Vegetation.warm, ChunkBase.hold_resources, ChunkLvl.warm_hazards]:
		var t := GenProf.t()
		job.call()
		GenProf.mark("prep.shared", t)
		await tree.process_frame
	await _rehearse(tree)
	while ChunkLibrary.step(true):
		await tree.process_frame
	if ChunkLibrary.all().is_empty():
		_busy = false                  # the streamer reports it and leads back to the menu
		return
	_seed = _pick_seed(tree)
	var t1 := GenProf.t()
	var first := order(_seed, FIRST)
	GenProf.mark("prep.chain", t1)
	await tree.process_frame
	for id in first:
		_ask(PLACE % id)
		if not _scenes.has(id):
			ResourceLoader.load_threaded_request(ChunkLibrary.scene_path(id))
	await _fetch(tree)
	# Built on another thread. Here each room held the picture for 60 to 250 ms. One after the other: the tables the rooms fill together
	# (materials, stored models) do not stand two builders at once, side by side it crashed or lost its tasks in every third start.
	var todo := {}
	for id in first:
		if not _scenes.has(id):
			while ResourceLoader.load_threaded_get_status(ChunkLibrary.scene_path(id)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await tree.process_frame
			_scenes[id] = ResourceLoader.load_threaded_get(ChunkLibrary.scene_path(id))
		if not ChunkLibrary.has_spare(id):
			todo[id] = _scenes[id]
	var out := {}                       # only the thread writes into it
	var task := WorkerThreadPool.add_task(_build.bind(todo, out), true, "first rooms")
	while not WorkerThreadPool.is_task_completed(task):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	for id: StringName in out:
		ChunkLibrary.keep_spare(id, out[id])
	_busy = false

static var _rehearsed := false

## The first machine of a kind reads its sounds and has its shapes built by the physics engine: up to 230 ms for the electric fence, in the
## middle of a hall. So each stands far below the world once, for one frame, behind the loading picture. The gun locker as well.
static func _rehearse(tree: SceneTree) -> void:
	if _rehearsed:
		return
	_rehearsed = true
	var stage := Node3D.new()
	stage.position.y = -900.0
	tree.root.add_child(stage)
	var all: Array = ChunkBase.HAZARD_SCENES.values().filter(func(p: String) -> bool: return ResourceLoader.exists(p))
	for path: String in all + [""]:
		var t := GenProf.t()
		var thing: Node = (load(path) as PackedScene).instantiate() if path != "" else Locker.new()
		stage.add_child(thing)
		await tree.process_frame
		if thing is Node3D:
			PipelineWarm.shaders(thing, {}, true)       # a shader that dies with its machine is built anew for the next one, and freeing it waits for that
		thing.free()
		GenProf.mark("prep.rehearse %s" % path.get_file(), t)
	stage.free()

static func _build(todo: Dictionary, out: Dictionary) -> void:
	for id: StringName in todo:
		out[id] = ChunkLibrary.build_node(todo[id])

static func _ask(path: String) -> void:
	if not _scripts.has(path) and ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
		_scripts[path] = null

static func _fetch(tree: SceneTree) -> void:
	for path: String in _scripts:
		if _scripts[path] == null:
			while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await tree.process_frame
			_scripts[path] = ResourceLoader.load_threaded_get(path)

## The same answer endless.gd gives, except for a free run: there the number is drawn here and handed over.
static func _pick_seed(tree: SceneTree) -> int:
	var daily := DailySeed.active(tree)
	if not daily.is_empty():
		return int(daily["seed"])
	var net := tree.root.get_node_or_null("Net")
	if net != null and net.active:
		return net.seed_value
	return randi()

## Seed for a free run: the one the rooms were prepared for, once.
static func take_seed() -> int:
	var s := _seed if _seed >= 0 else randi()
	_seed = -1
	return s

## Rooms of the chain in the order they are met, each once. An own generator, the one of the run is not touched.
static func order(seed_value: int, pieces: int) -> Array[StringName]:
	var out: Array[StringName] = []
	var chain := PushRoute.lay(seed_value)
	chain.ensure_depth(pieces)
	for p: ChunkGenerator.Placed in chain.placed.slice(0, pieces):
		if p.def.id not in out:
			out.append(p.def.id)
	return out

static func take_scenes() -> Dictionary:
	var out := _scenes
	_scenes = {}
	return out
