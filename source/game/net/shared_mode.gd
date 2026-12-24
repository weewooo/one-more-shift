extends RefCounted
## Routes and maps the host built himself. Only their numbers travel, in the options of the session; the guest checks them
## again before anything is built from them.

const Course := preload("res://game/world/editor/course_data.gd")

## What the host saved for this mode, {} when there is nothing or it cannot be read.
static func host_data(mode: String) -> Dictionary:
	match mode:
		"custom":
			return route_of((load("res://game/ui/route_editor.gd") as GDScript)._read_route())
		"course":
			return map_of(Course.read_map())
	return {}

static func route_of(data: Variant) -> Dictionary:
	if not ChunkGenerator.valid_route(data):
		return {}
	return {"seed": int(data.seed), "rooms": (data.rooms as Array).duplicate()}

## issue() bounds everything: size, pieces, ramps, one start, one finish that can be reached.
static func map_of(data: Variant) -> Dictionary:
	if not Course.issue(data).is_empty():
		return {}
	return {"schema": 1, "cells": (data.cells as Array).map(func(n: Variant) -> int: return int(n))}
