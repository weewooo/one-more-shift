class_name UnlockAccount
extends RefCounted
## The wages account of this player profile (user://account.cfg) and what it has unlocked (S18).
## Every mode pays through settle(). The file keeps what was ever earned and the price paid per item, the balance is the
## difference, so wages and purchases cannot drift apart. SafeConfig adds the backup and the checked atomic write.
## Everything here reads the file fresh. Screens ask UnlockShop, which keeps the answer until the account changes.

class Bus:
	signal changed

const Safe := preload("res://game/core/safe_config.gd")
const PATH := "user://account.cfg"
const VERSION := 1
const KEEP_RUNS := 40
const MOST := 1000000000   ## no real account gets there. Larger numbers are an edited file, adding to them would overflow
## Any of these files means the profile played before the account existed. Its weapons were free and stay unlocked.
const OLDER := ["records.cfg", "attachments.cfg", "loadout.cfg", "survival.cfg", "push_board.cfg", "push_halls.cfg",
	"records_push.cfg", "records_roaming.cfg", "roaming_board.cfg", "arena_best.cfg"]
static var bus := Bus.new()   ## `changed` after every saved change: paid, unlocked, looked at

# ---------------------------------------------------------------- file

static func _validate(cfg: ConfigFile) -> Error:
	var version: Variant = cfg.get_value("meta", "version", 0)
	if not version is int or version < 1:
		return ERR_FILE_CORRUPT
	if version > VERSION:
		return ERR_UNAVAILABLE
	var earned: Variant = cfg.get_value("account", "earned", -1)
	if not earned is int or earned < 0 or earned > MOST or not cfg.get_value("meta", "notice", "") is String:
		return ERR_FILE_CORRUPT
	for key in ["owned", "counts", "fresh", "runs", "days"]:
		if not cfg.get_value("account", key, {}) is Dictionary:
			return ERR_FILE_CORRUPT
	var spent := 0
	var owned: Dictionary = cfg.get_value("account", "owned", {})
	for id in owned:
		if not id is String or not owned[id] is int or owned[id] < 0 or owned[id] > MOST:
			return ERR_FILE_CORRUPT
		spent += owned[id]
	if spent > earned:
		return ERR_FILE_CORRUPT
	if not _counts(cfg.get_value("account", "counts", {})):
		return ERR_FILE_CORRUPT
	var runs: Dictionary = cfg.get_value("account", "runs", {})
	for id in runs:
		if not id is String or not runs[id] is Dictionary or not runs[id].get("points") is int or not _counts(runs[id].get("tasks")):
			return ERR_FILE_CORRUPT
	var days: Dictionary = cfg.get_value("account", "days", {})
	for key in days:
		if not key is String or not days[key] is Dictionary or not _counts(days[key].get("counts")) or not days[key].get("paid") is Array:
			return ERR_FILE_CORRUPT
	return OK

static func _counts(value: Variant) -> bool:
	return value is Dictionary and value.values().all(func(n: Variant) -> bool: return n is int and n >= 0 and n <= MOST)

static func _write(cfg: ConfigFile, path: String) -> bool:
	if Safe.write(path, cfg, _validate) != OK:
		return false
	bus.changed.emit()
	return true

## The account, a new one when there is none yet, or null when the file must not be touched.
static func _open(path: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	var error := Safe.read(path, cfg, _validate)
	if error == OK:
		if cfg.get_meta(&"recovered", false):
			cfg.set_value("meta", "notice", "Your unlock save was damaged and restored from its backup. The last change may be missing.")
			if not _write(cfg, path):
				return null
		return cfg
	if error == ERR_FILE_NOT_FOUND:
		return _fresh(path)
	if error != ERR_FILE_CORRUPT:
		return null
	# Both generations are unreadable. Keep the damaged files next to the new account and say so.
	for file in [path, path + ".bak"]:
		if FileAccess.file_exists(file):
			if Safe._archive(file) != OK or DirAccess.remove_absolute(ProjectSettings.globalize_path(file)) != OK:
				return null
	cfg = _fresh(path, true)
	cfg.set_value("meta", "notice", "Your unlock save was damaged and could not be restored. The damaged file was kept as %s.corrupt. The guns of version 0.4.1 stay unlocked, wages start again." % path.get_file())
	return cfg if _write(cfg, path) else null

static func _fresh(path: String, veteran := false) -> ConfigFile:
	for file in OLDER:
		veteran = veteran or FileAccess.file_exists(path.get_base_dir().path_join(file))
	var owned := {}
	for entry: Dictionary in UnlockCatalog.items():
		if veteran and entry.get("start", "") == "veteran":
			owned[entry.id] = 0
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", VERSION)
	cfg.set_value("account", "earned", 0)
	cfg.set_value("account", "owned", owned)
	return cfg

static func _balance(cfg: ConfigFile) -> int:
	var spent := 0
	for price: int in cfg.get_value("account", "owned", {}).values():
		spent += price
	return int(cfg.get_value("account", "earned")) - spent

# ---------------------------------------------------------------- reading

## Call once when the title opens, before the first run writes any record: a brand-new player must not look like an old one.
static func ensure(path := PATH) -> bool:
	var cfg := _open(path)
	if cfg == null:
		return false
	return FileAccess.file_exists(path) or _write(cfg, path)

## {ok, balance, earned, owned, counts, fresh, days, notice}. ok = false: from a newer version or not readable.
static func state(path := PATH) -> Dictionary:
	var cfg := _open(path)
	if cfg == null:
		return {"ok": false, "balance": 0, "earned": 0, "owned": {}, "counts": {}, "fresh": {}, "days": {},
			"notice": "Your unlock save could not be opened. It was left untouched. Wages are not counted until it can be read."}
	return {"ok": true, "balance": _balance(cfg), "earned": cfg.get_value("account", "earned"),
		"owned": cfg.get_value("account", "owned", {}), "counts": cfg.get_value("account", "counts", {}),
		"fresh": cfg.get_value("account", "fresh", {}), "days": cfg.get_value("account", "days", {}),
		"notice": cfg.get_value("meta", "notice", "")}

## An account that cannot be read locks nothing: a save problem must not take guns away.
static func owns(id: String, view: Dictionary) -> bool:
	return not view.ok or view.owned.has(id) or UnlockCatalog.item(id).is_empty()

## Why an item cannot be bought right now, or "" when it can.
static func blocked(id: String, view: Dictionary) -> String:
	var entry := UnlockCatalog.item(id)
	if entry.is_empty():
		return "Not for sale"
	if not view.ok:
		return view.notice
	if owns(id, view):
		return "Already unlocked"
	var missing := int(entry.price) - int(view.balance)
	return "%s wages missing" % UnlockShop.amount(missing) if missing > 0 else ""

# ---------------------------------------------------------------- changing

## The one payout for every mode. `points` (wages) and `tasks` {daily task or item id: amount} are the totals of this run so
## far. The account remembers what a run id was already paid, so a repeated or late call only adds the difference.
## Returns {ok, gained, balance, tasks, unlocked}: gained includes the rewards of the daily tasks in `tasks`, unlocked are
## the items whose challenge was completed by this call.
static func settle(run_id: String, points: int, day := "", tasks := {}, path := PATH) -> Dictionary:
	var out := {"ok": false, "gained": 0, "balance": 0, "tasks": [], "unlocked": []}
	var cfg := _open(path)
	if cfg == null or run_id.is_empty():
		return out
	var runs: Dictionary = cfg.get_value("account", "runs", {})
	var before: Dictionary = runs.get(run_id, {"points": 0, "tasks": {}})
	var gained := maxi(0, points - before.points)
	var added := {}
	for id: String in tasks:
		var n: int = tasks[id] - before.tasks.get(id, 0)
		if n > 0:
			added[id] = n
	out.ok = true
	out.balance = _balance(cfg)
	if gained == 0 and added.is_empty():
		return out
	var days: Dictionary = cfg.get_value("account", "days", {})
	if not added.is_empty() and not day.is_empty():
		out.tasks = DailyTasks.fold(days, day, added)
		cfg.set_value("account", "days", days)
	for task: Dictionary in out.tasks:
		gained += int(task.points)
	_challenges(cfg, added, out.unlocked)
	runs.erase(run_id)   # newest last
	runs[run_id] = {"points": maxi(points, before.points), "tasks": tasks.merged(before.tasks)}
	while runs.size() > KEEP_RUNS:
		runs.erase(runs.keys()[0])
	cfg.set_value("account", "runs", runs)
	cfg.set_value("account", "earned", mini(MOST, int(cfg.get_value("account", "earned")) + gained))
	if not _write(cfg, path):
		push_warning("Could not save the wages of this run")
		return {"ok": false, "gained": 0, "balance": out.balance, "tasks": [], "unlocked": []}
	out.gained = gained
	out.balance = _balance(cfg)
	return out

static func _challenges(cfg: ConfigFile, added: Dictionary, unlocked: Array) -> void:
	var owned: Dictionary = cfg.get_value("account", "owned", {})
	var counts: Dictionary = cfg.get_value("account", "counts", {})
	var fresh: Dictionary = cfg.get_value("account", "fresh", {})
	for id: String in added:
		var goal := int(UnlockCatalog.item(id).get("goal", 0))
		if goal == 0 or owned.has(id):
			continue
		counts[id] = mini(goal, int(counts.get(id, 0)) + int(added[id]))
		if counts[id] == goal:
			counts.erase(id)
			owned[id] = 0
			fresh[id] = true
			unlocked.append(id)
	cfg.set_value("account", "owned", owned)
	cfg.set_value("account", "counts", counts)
	cfg.set_value("account", "fresh", fresh)

## Returns "" when bought, otherwise the reason shown to the player.
static func buy(id: String, path := PATH) -> String:
	var why := blocked(id, state(path))
	if not why.is_empty():
		return why
	var cfg := _open(path)
	if cfg == null:
		return "Could not save"
	var owned: Dictionary = cfg.get_value("account", "owned", {})
	owned[id] = int(UnlockCatalog.item(id).price)
	cfg.set_value("account", "owned", owned)
	return "" if _write(cfg, path) else "Could not save"

static func mark_seen(id: String, path := PATH) -> void:
	var cfg := _open(path)
	if cfg == null:
		return
	var fresh: Dictionary = cfg.get_value("account", "fresh", {})
	if fresh.erase(id):
		cfg.set_value("account", "fresh", fresh)
		_write(cfg, path)

static func clear_notice(path := PATH) -> void:
	var cfg := _open(path)
	if cfg != null and cfg.get_value("meta", "notice", "") != "":
		cfg.set_value("meta", "notice", "")
		_write(cfg, path)
