class_name ChunkLibrary
extends RefCounted
## Registry of all chunk scenes + cached ChunkDefs (extracted once by instantiating each scene and running its layout).

const DIR := "res://game/world/chunks/"
const IDS: Array[StringName] = [
	&"start_room", &"warehouse_hall", &"warehouse_fork", &"warehouse_merge", &"factory_floor", &"factory_fork", &"factory_merge",
	&"street_segment", &"street_gate", &"loading_dock", &"stairwell_up", &"stairwell_down", &"corridor_straight", &"service_tunnel",
	&"lab_corridor", &"lab_relay", &"corridor_elbow_r", &"corridor_elbow_l",
	&"roof_access", &"rooftop_run_a", &"rooftop_run_b", &"roof_descent", &"shaft_up", &"shaft_top",
	# LVL-2: long multi-level rooms + split-level fork bundles (ChunkLvl)
	&"atrium_hall", &"atrium_garden", &"atrium_rise", &"atrium_sink", &"garage_deck", &"garage_climb", &"street_courtyard", &"switchyard",
	&"split_fork_up", &"split_fork_down", &"split_merge_up", &"split_merge_down", &"skybridge", &"underpass",
	&"pumphouse", &"turbine_hall", &"freight_terminal",
	&"works_crossing", &"bunker_exchange",
	&"tram_depot", &"signal_tower", &"roof_helipad", &"quarry_edge",
	&"drydock", &"press_foundry", &"pumping_station", &"water_treatment",
	&"dispatch_sorter", &"dispatch_control",
	&"railway_fork", &"shop_street", &"pine_trail", &"walkup_block", &"ranger_outpost",
	# Push only: straight, door to door
	&"old_town", &"timber_camp", &"sand_yard", &"dry_road", &"canyon_mouth", &"canyon_gorge", &"forest_trail", &"ranger_lodge",
]

const BOOK := "res://game/data/chunks/room_defs.res"      ## room_book.gd, only in exported games
static var use_book := OS.has_feature("template")
static var _defs: Dictionary = {}
static var _list: Array = []
static var _loaded := {}                ## id -> ChunkDef while the registry is being built
static var _spare := {}                 ## id -> ChunkBase, built ahead (room_prep.gd) for the next streamer

## Every room. A streamer takes over the rooms that were built on the way or behind the loading picture.
static func all(retain: Callable = Callable()) -> Array:
	while _list.is_empty() and step(retain.is_valid()):
		pass
	if retain.is_valid():
		for id: StringName in _spare:
			if not retain.call(id, _spare[id]):
				_spare[id].free()
		_spare.clear()
	return _list

## One room more for the registry, or all at once out of the book. False when there is nothing left to do or a room is broken.
static func step(keep: bool) -> bool:
	if not _list.is_empty():
		return false
	if use_book and _read_book():
		return false
	ChunkMats.warm()
	var id := IDS[_loaded.size()]
	var n := build_node(load(scene_path(id)) as PackedScene)
	if n == null or n.chunk_id != id:
		if n != null:
			n.free()
		_loaded.clear()
		push_error("Cannot register room " + scene_path(id))
		return false
	var m := n.meta()
	_loaded[id] = n.make_def(id, m["biome"], m["weight"], m["tags"])
	if keep and not _spare.has(id):
		_spare[id] = n
	else:
		n.free()
	# Publish only complete registries. A partial set may have a start but no matching exits.
	if _loaded.size() == IDS.size():
		_defs = _loaded
		_list = _defs.values()
		_loaded = {}
	return _list.is_empty()

static func _read_book() -> bool:
	ChunkBase.Lifts.read()
	var book: Resource = load(BOOK) if ResourceLoader.exists(BOOK) else null
	var rooms: Dictionary = book.rooms(IDS) if book != null else {}
	if rooms.is_empty():
		use_book = false
		push_warning("No room book in this export, building all rooms instead.")
		return false
	_defs = rooms
	_list = rooms.values()
	return true

## A room built ahead for the next streamer. One per room, the streamer builds further copies itself.
static func has_spare(id: StringName) -> bool:
	return _spare.has(id)

static func keep_spare(id: StringName, room: ChunkBase) -> void:
	if room == null:
		return
	if _spare.has(id):
		room.free()
	else:
		_spare[id] = room

## Nobody came for the rooms built ahead.
static func drop_spare() -> void:
	for room: ChunkBase in _spare.values():
		room.free()
	_spare.clear()

static func get_def(id: StringName) -> ChunkDef:
	all()
	return _defs.get(id)

static func scene_path(id: StringName) -> String:
	return DIR + String(id) + ".tscn"

## A PackedScene with a broken script can still instantiate a plain Node3D.
## On other threads one room at a time, the shared tables do not stand two builders. The main thread never waits here: the engine may
## need it to finish what the other thread is doing.
static var _builder := Mutex.new()

static func build_node(scene: PackedScene) -> ChunkBase:
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		return _build(scene)
	_builder.lock()
	var room := _build(scene)
	_builder.unlock()
	return room

static func _build(scene: PackedScene) -> ChunkBase:
	if scene == null or not scene.can_instantiate():
		return null
	var root := scene.instantiate()
	var room := root as ChunkBase
	if room == null:
		if root != null:
			root.free()
		return null
	room.build_static()
	if not room.built or not room.bounds.has_volume() or room._ext.is_empty():
		room.free()
		return null
	return room

## Navmesh of a def, baked from its collision boxes (once; shared by all instances). Thread-safe: callable from workers.
static func bake_nav(def: ChunkDef) -> void:
	if def.nav_mesh != null:
		return
	var nm := NavigationMesh.new()
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 40.0
	var data := NavigationMeshSourceGeometryData3D.new()
	data.add_faces(def.nav_verts, Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(nm, data)
	def.nav_mesh = nm

## Bakes every def's navmesh on worker threads and waits (first run only; results persist in the static defs).
static func bake_all_nav() -> void:
	var todo: Array = all().filter(func(d: ChunkDef) -> bool: return d.nav_mesh == null)
	if todo.is_empty():
		return
	var gid := WorkerThreadPool.add_group_task(func(i: int) -> void: bake_nav(todo[i]), todo.size(), -1, true, "chunk navmesh")
	WorkerThreadPool.wait_for_group_task_completion(gid)
