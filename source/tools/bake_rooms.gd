extends Node
## Writes game/data/chunks/room_defs.res and plane_lifts.res for an export: tools\bake_rooms.ps1 runs this, every export script calls that.

const Book := preload("res://game/world/gen/room_book.gd")
const LiftBook := preload("res://game/world/gen/lift_book.gd")
const Lifts := preload("res://game/world/chunks/plane_lifts.gd")

func _ready() -> void:
	ChunkLibrary.use_book = false
	var book := Book.new()
	ChunkLibrary.bake_all_nav()
	for def: ChunkDef in ChunkLibrary.all():
		book.put(def)
	var code := ResourceSaver.save(book, ChunkLibrary.BOOK, ResourceSaver.FLAG_COMPRESS)
	var again := ResourceLoader.load(ChunkLibrary.BOOK, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as Book if code == OK else null
	var good := again != null and not ChunkLibrary.IDS.is_empty() and again.rooms(ChunkLibrary.IDS).size() == ChunkLibrary.IDS.size()
	var wrong := _lifts()
	good = good and wrong.is_empty()
	print("BAKE ROOMS %s: %d rooms, %d faces moved%s" % ["ok" if good else "FAILED", book.defs.size(), Lifts.stored.values().reduce(func(n: int, r: Array) -> int: return n + (r[1] as PackedFloat32Array).size() / 2, 0), "" if wrong.is_empty() else ", drawn differently from the file: " + ", ".join(wrong)])
	get_node("/root/AudioDirector").quit_game(int(not good))

## Every room and the zombie map once with the search, once from what it found: both must be the same to the last corner.
func _lifts() -> PackedStringArray:
	var wrong := PackedStringArray()
	var makers := {"zombie map": ZombieMap.create}
	for id: StringName in ChunkLibrary.IDS:
		makers[String(id)] = ChunkLibrary.build_node.bind(load(ChunkLibrary.scene_path(id)))
	Lifts.stored = {}
	for id: String in makers:
		if not same(makers[id]):
			wrong.append(id)
	var book := LiftBook.new()
	book.rooms = Lifts.stored
	if ResourceSaver.save(book, Lifts.BOOK, ResourceSaver.FLAG_COMPRESS) != OK:
		wrong.append("no file")
	return wrong

## Also for tests/test_plane_lifts.gd.
static func same(make: Callable) -> bool:
	Lifts.recording = true
	var searched := _look(make.call())
	Lifts.recording = false
	return searched == _look(make.call())

static func _look(room: Node) -> int:
	var all := []
	for mi: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is ArrayMesh and mi.mesh.resource_path == "":
			for s in mi.mesh.get_surface_count():
				all.append(hash(mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]))
	room.free()
	return hash(all)
