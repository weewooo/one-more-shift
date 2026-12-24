class_name UnlockCatalog
extends RefCounted
## Guns and skins that must be unlocked, what a run pays and the pool of daily tasks. All numbers live in unlocks.json,
## so prices and texts change without code. Price logic: docs/SCORING.md. Whatever is not in the list is free for everybody.
## Item fields: id "weapon/<id>" or "skin/<id>", title, price in wages, guns before skins, cheapest first
##   task, count, goal   optional challenge that unlocks it for nothing: text, event name (DailyTasks.kill_events), amount
##   start               "veteran" = profiles from before the account own it
##   instead             free gun that takes its place when a loadout names it although it is locked

const PATH := "res://game/data/unlocks.json"
static var _data := {}

static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = parsed if parsed is Dictionary else {"rates": {}, "items": [], "tasks": []}
	return _data

static func items() -> Array:
	return data()["items"]

static func item(id: String) -> Dictionary:
	for entry: Dictionary in items():
		if entry.id == id:
			return entry
	return {}

## Wages of a whole run. Unknown modes and Training pay nothing. `style` = sum of all skillshot points.
static func run_wages(mode: String, kills: int, style: int, stages: int) -> int:
	var rate: Dictionary = data().rates.get(mode, {})
	return maxi(0, roundi(kills * float(rate.get("kill", 0)) + style * float(rate.get("style", 0)) + stages * float(rate.get("stage", 0))))
