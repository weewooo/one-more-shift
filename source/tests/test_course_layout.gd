extends RefCounted
## Pure validation and static collision checks. Never write the owner's save slots.
const Map := preload("res://game/world/editor/course_data.gd")
const Geometry := preload("res://game/world/editor/course_geometry.gd")
const T := Map.Tile

func run() -> Array:
	var failures := []
	var layout := {"schema": 1, "cells": Map.example()}
	var saved: Variant = JSON.parse_string(JSON.stringify(layout))
	if not Map.issue(saved).is_empty():
		failures.append("Example rejected after JSON round trip")
	for invalid in [null, [], {}, {"schema": 1, "cells": []}, {"schema": 2, "cells": Map.example()},
			{"schema": 1, "cells": Map.example(), "scene": "res://game/main.tscn"}]:
		if Map.issue(invalid).is_empty():
			failures.append("Unknown schema accepted")
	for bad in [-1, 11, 0.5, NAN, INF, null, false, "res://game/main.tscn", [], {}]:
		var data := layout.duplicate(true)
		data.cells[0] = bad
		if Map.issue(data).is_empty():
			failures.append("Unknown tile accepted")
	for change in [[0, T.FLOOR], [46, T.VOID], [52, T.TARGET], [47, T.START],
			[49, T.FINISH], [37, T.SOUTH], [47, T.DECK]]:
		var data := layout.duplicate(true)
		data.cells[change[0]] = change[1]
		if Map.issue(data).is_empty():
			failures.append("Accepted invalid placement %s" % [change])
	var row := Map.example()
	row.fill(T.VOID)
	row[7] = T.START
	row[8] = T.FLOOR
	row[9] = T.FINISH
	if Map.issue({"schema": 1, "cells": row}).is_empty():
		failures.append("Grid allowed wrapping between rows")
	row.fill(T.FLOOR)
	row[0] = T.START
	row[10] = T.FINISH
	if Map.issue({"schema": 1, "cells": row}).is_empty():
		failures.append("Piece budget ignored")
	row.fill(T.VOID)
	for i in 9:
		row[i] = T.TARGET
	row[0] = T.START
	row[8] = T.FINISH
	if Map.issue({"schema": 1, "cells": row}).is_empty():
		failures.append("Target budget ignored")
	var sample := Geometry.new()
	if not sample.build(saved):
		failures.append("Default saved layout did not build")
	else:
		_check_geometry(sample, failures)
	sample.free()
	for side in 4:
		var cells := Map.example()
		cells.fill(T.VOID)
		var delta: int = [-Map.WIDTH, 1, Map.WIDTH, -1][side]
		var mid := 3 * Map.WIDTH + 4
		cells[mid - 2 * delta] = T.START
		cells[mid - delta] = T.NORTH + side
		cells[mid] = T.DECK
		cells[mid + delta] = T.NORTH + ((side + 2) % 4)
		cells[mid + 2 * delta] = T.FINISH
		var room := Geometry.new()
		if not room.build({"schema": 1, "cells": cells}):
			failures.append("Ramp orientation %d did not connect" % side)
		else:
			_check_geometry(room, failures)
		room.free()
	return failures

func _check_geometry(room: ChunkLvl, failures: Array) -> void:
	var cells: Array = room.get("cells")
	for i in Map.COUNT:
		if cells[i] == T.VOID:
			continue
		var p := Map.center(i)
		for side in 4:
			var dir: Vector2i = Map.DIRECTIONS[side]
			var edge := p + Vector3(dir.x, 0, dir.y) * Map.SIZE * 0.5
			if not Map.connects(cells, i, side):
				if not room._solid_at(edge + Vector3.UP * 5):
					failures.append("No boundary at %d side %d" % [i, side])
				continue
			var y := 0.0
			if cells[i] == T.DECK:
				y = Map.RISE
			elif cells[i] >= T.NORTH:
				y = Map.RISE * 0.5
			for step in range(13):
				var t := float(step) / 12.0
				var feet := p.lerp(edge, t) + Vector3.UP * lerpf(y, Map.port(cells[i], side) * Map.RISE, t)
				if not room._solid_at(feet - Vector3.UP * 0.1) or room._solid_at(feet + Vector3.UP * 0.25) or room._solid_at(feet + Vector3.UP * 1.8):
					failures.append("Missing ground or blocked crossing at %s" % feet)
					break
