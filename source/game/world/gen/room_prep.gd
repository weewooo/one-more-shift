extends RefCounted
## What Push needs before its scene opens, done behind the loading picture in single steps, so that the picture keeps moving:
## shared models, the list of rooms and the first rooms of the chain. The scene itself then only has to put them in place.
## Everything stays on the main thread; only files are read by the engine's loader. Guessing wrong costs time, never the result:
## endless.gd decides about the seed, the streamer builds whatever is missing.

const Vegetation := preload("res://game/world/dress/vegetation.gd")
const PushRoute := preload("res://game/world/gen/push_route.gd")
const FIRST := 8                       ## pieces of the chain built ahead: what the streamer asks for from the first door
const LOOK := 90                       ## pieces whose files are read during the first quiet seconds, in the order of the chain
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
	var held: Array = []
	for path: String in Vegetation.paths() + ChunkBase.shared_paths() + ChunkLvl.hazard_paths():
		if ResourceLoader.load_threaded_request(path) == OK:
			held.append(path)
	var keep: Array = []                # until the jobs below have taken them over
	for path: String in held:
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await tree.process_frame
		keep.append(ResourceLoader.load_threaded_get(path))
	for job: Callable in [ChunkMats.warm, Vegetation.warm, ChunkBase.hold_resources, ChunkLvl.warm_hazards]:
		var t := GenProf.t()
		job.call()
		GenProf.mark("prep.shared", t)
		await tree.process_frame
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
		if not _scenes.has(id):
			ResourceLoader.load_threaded_request(ChunkLibrary.scene_path(id))
	for id in first:
		if not _scenes.has(id):
			while ResourceLoader.load_threaded_get_status(ChunkLibrary.scene_path(id)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await tree.process_frame
			_scenes[id] = ResourceLoader.load_threaded_get(ChunkLibrary.scene_path(id))
		t1 = GenProf.t()
		ChunkLibrary.prepare(id, _scenes[id])
		GenProf.mark("prep.room %s" % id, t1)
		await tree.process_frame
	_busy = false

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
	var chain := PushRoute.new(seed_value)
	chain.ensure_depth(pieces)
	for p: ChunkGenerator.Placed in chain.placed.slice(0, pieces):
		if p.def.id not in out:
			out.append(p.def.id)
	return out

static func take_scenes() -> Dictionary:
	var out := _scenes
	_scenes = {}
	return out
