class_name RunRecords
extends RefCounted
## Personal bests across runs (user://records.cfg) and the skillshot codex (which named awards were ever earned).
## Totals, skillshot discoveries and Arena progress count for all runs. Personal bests and boards require ranked play.
## Pure helpers (`merge_run`, `new_records`) are static and headless-testable; `load_records`/`save_records` do file I/O.

const SafeConfig := preload("res://game/core/safe_config.gd")
const PATH := "user://records.cfg"
const VERSION := 1
## Personal bests, local ranks and Daily bests of the two endless modes. Totals, codex and unlocks stay in PATH.
const MODE_PATHS := {&"push": "user://records_push.cfg", &"roaming": "user://records_roaming.cfg"}

static func path_for(mode: StringName) -> String:
	return MODE_PATHS.get(mode, PATH)

## Run stat keys that are compared as "higher is better" (RunStats.data keys).
const BEST_KEYS := ["score", "distance", "room", "best_chain", "kills", "time"]
const LABELS := {"score": "Score", "distance": "Distance", "room": "Hall reached", "best_chain": "Best chain",
	"kills": "Kills", "time": "Survived"}

static func new_records() -> Dictionary:
	var best := {}
	for k in BEST_KEYS:
		best[k] = 0
	return {"version": VERSION, "runs": 0, "total_kills": 0, "total_score": 0, "best": best, "codex": {}, "top": [],
		"daily": {}, "last_rank": 0, "arena_room": 0}

const TOP_SIZE := 10
const DAILY_KEEP := 14

## Local leaderboard: inserts a run (score, distance, room, best_chain, date, daily) into rec.top (best TOP_SIZE by
## score). Returns the 1-based rank, or 0 when it did not make the board (score 0 never does).
static func add_to_board(rec: Dictionary, run: Dictionary) -> int:
	var score := int(run.get("score", 0))
	if score <= 0:
		return 0
	var e := {"score": score, "distance": roundi(float(run.get("distance", 0.0))), "room": int(run.get("room", 1)),
		"chain": int(run.get("best_chain", 0)), "date": str(run.get("date", "")), "daily": str(run.get("daily", ""))}
	var top: Array = rec.get_or_add("top", [])
	top.append(e)
	top.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]))
	var rank := top.find(e) + 1
	while top.size() > TOP_SIZE:
		top.pop_back()
	return rank if rank <= TOP_SIZE else 0

## Daily best per date key (only the last DAILY_KEEP days are kept). Returns true for a new best of that day.
static func add_daily(rec: Dictionary, key: String, score: int) -> bool:
	if key == "":
		return false
	var daily: Dictionary = rec.get_or_add("daily", {})
	var better := score > int(daily.get(key, -1))
	if better:
		daily[key] = score
	var keys := daily.keys()
	keys.sort()
	while keys.size() > DAILY_KEEP:
		daily.erase(keys.pop_front())
	return better

## Folds one finished run into the records. Returns the keys that set a new personal best (empty on the first run with
## all-zero stats). `awards` = skillshot ids earned in the run (codex counts every id ever earned).
static func merge_run(rec: Dictionary, run: Dictionary, awards: Array = []) -> Array:
	var news: Array = []
	rec["runs"] = int(rec.get("runs", 0)) + 1
	rec["total_kills"] = int(rec.get("total_kills", 0)) + int(run.get("kills", 0))
	rec["total_score"] = int(rec.get("total_score", 0)) + int(run.get("score", 0))
	rec["arena_room"] = maxi(int(rec.get("arena_room", 0)), int(run.get("room", 0)))
	var codex: Dictionary = rec["codex"]
	for id in awards:
		codex[str(id)] = int(codex.get(str(id), 0)) + 1
	if not run.get("ranked", true):
		rec["last_rank"] = 0
		return news
	var best: Dictionary = rec["best"]
	for k in BEST_KEYS:
		var v: float = float(run.get(k, 0))
		if v > float(best.get(k, 0)) and v > 0.0:
			news.append(k)
			best[k] = v if k in ["distance", "time"] else int(v)
	rec["last_rank"] = add_to_board(rec, run)
	if str(run.get("daily", "")) != "" and add_daily(rec, str(run["daily"]), int(run.get("score", 0))):
		news.append("daily")
	return news

## "12 / 27" style codex progress against the shipped skillshot set.
static func codex_count(rec: Dictionary, set: SkillshotSet) -> Vector2i:
	var found := 0
	var codex: Dictionary = rec.get("codex", {})
	for d in set.defs:
		if codex.has(str(d.id)):
			found += 1
	return Vector2i(found, set.defs.size())

## Display text for a stat value (same units as RunStats.rows).
static func format_value(key: String, v: Variant) -> String:
	match key:
		"distance":
			return "%d m" % roundi(float(v))
		"time":
			return RunStats.format_time(float(v))
		"room":
			return "%02d" % int(v)
		"best_chain":
			return "x%d" % maxi(1, int(v))
	return str(int(v))

static func _validate_records(cf: ConfigFile) -> Error:
	var version: Variant = cf.get_value("meta", "version", 1)
	if not version is int or version < 1:
		return ERR_FILE_CORRUPT
	if version > VERSION:
		return ERR_UNAVAILABLE
	if not cf.has_section("totals") and not cf.has_section("best"):
		return ERR_FILE_CORRUPT
	for section in ["totals", "best", "codex"]:
		if not cf.has_section(section):
			continue
		for key in cf.get_section_keys(section):
			var value: Variant = cf.get_value(section, key)
			if not (value is int or value is float) or not is_finite(value) or value < 0:
				return ERR_FILE_CORRUPT
	var top: Variant = cf.get_value("board", "top", [])
	var daily: Variant = cf.get_value("board", "daily", {})
	if not top is Array or not daily is Dictionary:
		return ERR_FILE_CORRUPT
	for row in top:
		if not row is Dictionary or not row.get("score") is int:
			return ERR_FILE_CORRUPT
		for key in ["distance", "room", "chain"]:
			if not row.get(key, 0) is int:
				return ERR_FILE_CORRUPT
	for key in daily:
		if not key is String or not daily[key] is int:
			return ERR_FILE_CORRUPT
	return OK

static func load_records(path := PATH) -> Dictionary:
	var rec := new_records()
	var cf := ConfigFile.new()
	if SafeConfig.read(path, cf, _validate_records) != OK:
		return rec
	rec["runs"] = int(cf.get_value("totals", "runs", 0))
	rec["arena_room"] = int(cf.get_value("totals", "arena_room", 0))
	rec["total_kills"] = int(cf.get_value("totals", "kills", 0))
	rec["total_score"] = int(cf.get_value("totals", "score", 0))
	for k in BEST_KEYS:
		rec["best"][k] = cf.get_value("best", k, 0)
	rec["top"] = cf.get_value("board", "top", [])
	rec["daily"] = cf.get_value("board", "daily", {})
	if cf.has_section("codex"):
		for id in cf.get_section_keys("codex"):
			rec["codex"][id] = int(cf.get_value("codex", id, 0))
	return rec

static func save_records(rec: Dictionary, path := PATH) -> int:
	var cf := ConfigFile.new()
	cf.set_value("meta", "version", VERSION)
	cf.set_value("totals", "runs", int(rec.get("runs", 0)))
	cf.set_value("totals", "arena_room", int(rec.get("arena_room", 0)))
	cf.set_value("totals", "kills", int(rec.get("total_kills", 0)))
	cf.set_value("totals", "score", int(rec.get("total_score", 0)))
	for k in BEST_KEYS:
		cf.set_value("best", k, rec["best"].get(k, 0))
	cf.set_value("board", "top", rec.get("top", []))
	cf.set_value("board", "daily", rec.get("daily", {}))
	for id in rec.get("codex", {}):
		cf.set_value("codex", str(id), int(rec["codex"][id]))
	return SafeConfig.write(path, cf, _validate_records)
