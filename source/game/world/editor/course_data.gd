extends RefCounted
## This is the entire map format. A fixed-size array prevents duplicate
## coordinates, overlapping pieces and unbounded work on imported saves.
const PATH := "user://custom_course.json"
const Storage := preload("res://game/core/safe_config.gd")
const WIDTH := 9
const HEIGHT := 7
const COUNT := WIDTH * HEIGHT
const SIZE := 12.0
const RISE := 4.0
const MAX_TILES := 36
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
enum Tile { VOID, FLOOR, START, FINISH, COVER, TARGET, DECK, NORTH, EAST, SOUTH, WEST }

static func example() -> Array:
	var a := []
	a.resize(COUNT)
	a.fill(Tile.VOID)
	# Two ways across the depot. The elevated path joins the south aisle at both ends.
	for x in range(1, 8):
		a[5 * WIDTH + x] = Tile.FLOOR
		a[2 * WIDTH + x] = Tile.DECK
	for x in [1, 7]:
		a[4 * WIDTH + x] = Tile.NORTH
		a[3 * WIDTH + x] = Tile.DECK
	a[5 * WIDTH + 1] = Tile.START
	a[5 * WIDTH + 3] = Tile.COVER
	a[5 * WIDTH + 4] = Tile.TARGET
	a[5 * WIDTH + 6] = Tile.COVER
	a[5 * WIDTH + 7] = Tile.FINISH
	return a

static func center(i: int) -> Vector3:
	return Vector3(i % WIDTH, 0, floori(float(i) / WIDTH)) * SIZE

static func neighbor(i: int, side: int) -> int:
	var p := Vector2i(i % WIDTH, floori(float(i) / WIDTH)) + (DIRECTIONS[side] as Vector2i)
	return p.y * WIDTH + p.x if p.x >= 0 and p.x < WIDTH and p.y >= 0 and p.y < HEIGHT else -1

## -1 means a solid side. A ramp has just two ports, each at a different height.
static func port(kind: int, side: int) -> int:
	if kind == Tile.VOID:
		return -1
	if kind == Tile.DECK:
		return 1
	if kind < Tile.NORTH:
		return 0
	var up := kind - Tile.NORTH
	if side == up:
		return 1
	return 0 if side == (up + 2) % 4 else -1

static func connects(cells: Array, i: int, side: int) -> bool:
	var j := neighbor(i, side)
	var level := port(cells[i], side)
	return j >= 0 and level >= 0 and level == port(cells[j], (side + 2) % 4)

static func _integer(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) and value >= low and value <= high and int(value) == value

static func _at(i: int) -> String:
	return String.chr(65 + i % WIDTH) + str(1 + floori(float(i) / WIDTH))

static func issue(data: Variant) -> String:
	if not data is Dictionary or data.size() != 2 or not _integer(data.get("schema"), 1, 1):
		return "Unknown map format."
	if not data.get("cells") is Array or data.cells.size() != COUNT:
		return "Map dimensions are invalid."
	var cells: Array = data.cells
	for tile in cells:
		if not _integer(tile, Tile.VOID, Tile.WEST):
			return "Map contains an unknown piece."
	cells = cells.map(func(n): return int(n))
	var total := COUNT - cells.count(Tile.VOID)
	if total > MAX_TILES:
		return "Use up to %d pieces. Erase %d." % [MAX_TILES, total - MAX_TILES]
	if cells.count(Tile.START) != 1 or cells.count(Tile.FINISH) != 1:
		return "Place one start and one finish on the ground."
	if cells.count(Tile.TARGET) > 6:
		return "Use at most six training targets."
	if total < 3:
		return "Add a floor piece between start and finish."
	for i in COUNT:
		if cells[i] == Tile.VOID:
			continue
		for side in 4:
			var a := port(cells[i], side)
			var j := neighbor(i, side)
			if a < 0:
				continue
			var b := port(cells[j], (side + 2) % 4) if j >= 0 else -1
			if cells[i] >= Tile.NORTH and a != b:
				return "%s needs a %s at the %s end." % [_at(i), "deck" if a else "floor", "high" if a else "low"]
			if b >= 0 and a != b:
				return "%s and %s need matching heights. Add a ramp." % [_at(i), _at(j)]
	var start := cells.find(Tile.START)
	var queue := [start]
	var seen := {}
	seen[start] = true
	while not queue.is_empty():
		var i: int = queue.pop_back()
		for side in 4:
			if connects(cells, i, side):
				var j := neighbor(i, side)
				if not seen.has(j):
					seen[j] = true
					queue.append(j)
	for i in COUNT:
		if cells[i] != Tile.VOID and not seen.has(i):
			return "Connect %s to the start." % _at(i)
	return ""

static func read_map() -> Dictionary:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null or file.get_length() > 1536:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not issue(json.data).is_empty():
		return {}
	var cells: Array = json.data.cells
	return {"schema": 1, "cells": cells.map(func(n): return int(n))}

static func save_map(data: Dictionary) -> Error:
	if not issue(data).is_empty():
		return ERR_INVALID_DATA
	if FileAccess.file_exists(PATH):
		if read_map().is_empty():
			return ERR_FILE_CORRUPT
		if Storage._replace(PATH + ".bak", FileAccess.get_file_as_bytes(PATH)) != OK:
			return ERR_FILE_CANT_WRITE
	return Storage._replace(PATH, JSON.stringify(data).to_utf8_buffer())
