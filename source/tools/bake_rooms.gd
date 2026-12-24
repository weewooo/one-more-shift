extends Node
## Writes game/data/chunks/room_defs.res for an export: tools\bake_rooms.ps1 runs this, every export script calls that.

const Book := preload("res://game/world/gen/room_book.gd")

func _ready() -> void:
	ChunkLibrary.use_book = false
	var book := Book.new()
	ChunkLibrary.bake_all_nav()
	for def: ChunkDef in ChunkLibrary.all():
		book.put(def)
	var code := ResourceSaver.save(book, ChunkLibrary.BOOK, ResourceSaver.FLAG_COMPRESS)
	var again := ResourceLoader.load(ChunkLibrary.BOOK, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as Book if code == OK else null
	var good := again != null and not ChunkLibrary.IDS.is_empty() and again.rooms(ChunkLibrary.IDS).size() == ChunkLibrary.IDS.size()
	print("BAKE ROOMS %s: %d rooms" % ["ok" if good else "FAILED", book.defs.size()])
	get_node("/root/AudioDirector").quit_game(int(not good))
