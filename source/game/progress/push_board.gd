class_name PushBoard
extends RefCounted
## Local Push leaderboards in user://push_board.cfg: an all-time top list and one top list per Daily Push day
## (DailySeed date key; only Daily Push runs enter it, so everyone on that board played the same seed).
## Pure helpers are static; load/save do the file I/O.

const SafeConfig := preload("res://game/core/safe_config.gd")
const VERSION := 1
const PATH := "user://push_board.cfg"

static func new_board() -> Dictionary:
	return {"all": [], "days": {}}

## Inserts `entry` (score, halls, max_mult, best_chain, date) into `list`, keeps the best `size`, returns the 1-based rank
## or 0 when it did not make the list (score 0 never does).
static func insert(list: Array, entry: Dictionary, size: int) -> int:
	if int(entry.get("score", 0)) <= 0:
		return 0
	list.append(entry)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]))
	var rank := list.find(entry) + 1
	while list.size() > size:
		list.pop_back()
	return rank if rank <= size else 0

## Folds a finished run in. `day_key` = DailySeed key of a Daily Push run, "" for a normal Endless run.
## Returns {all_rank, daily_rank, best (all-time best score before this run), daily_best (that day, before)}.
static func add_run(board: Dictionary, entry: Dictionary, day_key: String, t: PushTuning) -> Dictionary:
	var out := {"best": best_score(board), "daily_best": day_best(board, day_key), "daily_rank": 0, "all_rank": 0}
	if not entry.get("ranked", true):
		return out
	var all: Array = board.get_or_add("all", [])
	out["all_rank"] = insert(all, entry.duplicate(), t.board_size)
	if day_key != "":
		var days: Dictionary = board.get_or_add("days", {})
		var list: Array = days.get_or_add(day_key, [])
		out["daily_rank"] = insert(list, entry.duplicate(), t.board_size)
		var keys := days.keys()
		keys.sort()
		while keys.size() > t.board_days:
			days.erase(keys.pop_front())
	return out

static func best_score(board: Dictionary) -> int:
	var all: Array = board.get("all", [])
	return int(all[0]["score"]) if not all.is_empty() else 0

static func day_best(board: Dictionary, day_key: String) -> int:
	var list: Array = (board.get("days", {}) as Dictionary).get(day_key, [])
	return int(list[0]["score"]) if not list.is_empty() else 0

static func _valid_rows(rows: Variant) -> bool:
	if not rows is Array:
		return false
	for row in rows:
		if not row is Dictionary or not row.get("score") is int or row.score <= 0:
			return false
		for key in ["halls", "best_chain", "distance"]:
			if not row.get(key, 0) is int or row.get(key, 0) < 0:
				return false
		var mult: Variant = row.get("max_mult", 1.0)
		if not (mult is int or mult is float) or not is_finite(mult) or mult < 0:
			return false
		if not row.get("date", "") is String or not row.get("daily", "") is String or not row.get("ranked", true) is bool:
			return false
	return true

static func _validate(cf: ConfigFile) -> Error:
	# Legacy boards used the same two fields without a version header.
	var version: Variant = cf.get_value("meta", "version", 0)
	if not version is int or version < 0:
		return ERR_FILE_CORRUPT
	if version > VERSION:
		return ERR_UNAVAILABLE
	if not cf.has_section_key("board", "all") or not cf.has_section_key("board", "days"):
		return ERR_FILE_CORRUPT
	var days: Variant = cf.get_value("board", "days")
	if not days is Dictionary or not _valid_rows(cf.get_value("board", "all")):
		return ERR_FILE_CORRUPT
	for key in days:
		if not key is String or not _valid_rows(days[key]):
			return ERR_FILE_CORRUPT
	return OK

static func load_board(path := PATH) -> Dictionary:
	var cf := ConfigFile.new()
	if SafeConfig.read(path, cf, _validate) != OK:
		return new_board()
	return {"all": cf.get_value("board", "all"), "days": cf.get_value("board", "days")}

static func save_board(b: Dictionary, path := PATH) -> int:
	if not b.has("all") or not b.has("days"):
		return ERR_INVALID_DATA
	var cf := ConfigFile.new()
	cf.set_value("meta", "version", VERSION)
	cf.set_value("board", "all", b.all)
	cf.set_value("board", "days", b.days)
	return SafeConfig.write(path, cf, _validate)
