extends Node
## A sidecar save keeps old records and loadouts intact. Counters are the only unlock authority.
## Read on demand so replacing or clearing a profile cannot leak equipped items into the next one.
## Only during a counted run the profile stays in memory (`_run`): a kill changes it there and the file follows on a worker
## thread, at most every SAVE_GAP seconds and always when the run ends. Everyone reads the same live copy meanwhile.
const Mods := preload("res://game/weapons/attachment_catalog.gd")
const PATH := "user://attachments.cfg"
const VERSION := 1
const Safe := preload("res://game/core/safe_config.gd")
const ACHIEVEMENTS := {
	"dispatch": ["First shift", "Defeat 10 enemies with guns", 10],
	"sightline": ["Sightline", "Land 12 lethal headshots", 12],
	"rigging": ["Rigging crew", "Get 5 kick or trap kills", 5],
	"rotation": ["Rotation", "Reach 5 kills on 4 weapons", 4],
	"expert": ["Specialist", "Reach 30 kills on one weapon", 30],
}
const TASKS := {
	"brake": [1, "Get a gun kill"],
	"extension": [3, "Get gun kills from 15 m or more"],
	"brace": [3, "Get gun kills within 7 m"],
	"rail": [3, "Get headshot kills"],
	"wrap": [2, "Get kick or trap kills"],
	"quickgrip": [2, "Get two kills within 5 seconds"],
}
const CREDIT := &"workbench_kill_counted"
const SAVE_GAP := 2.0
static var _run: ConfigFile
static var _run_owner := 0
var _unsaved := false
var _save_left := 0.0
var _listening := false
var _time := 0.0
var _last_kill := -INF

static func _validate(cfg: ConfigFile) -> Error:
	var version: Variant = cfg.get_value("meta", "version", 0)
	if not version is int or version < 0:
		return ERR_FILE_CORRUPT
	if version > VERSION:
		return ERR_UNAVAILABLE
	return OK if cfg.has_section("counts") or cfg.has_section("equipped") or cfg.has_section("mastery") else ERR_FILE_CORRUPT

static func _read(path := PATH) -> ConfigFile:
	if path == PATH and _run != null:
		return _run
	var cfg := ConfigFile.new()
	var error := Safe.read(path, cfg, _validate)
	return cfg if error in [OK, ERR_FILE_NOT_FOUND] else null

static func _write(cfg: ConfigFile, path := PATH) -> bool:
	cfg.set_value("meta", "version", VERSION)
	return Safe.write(path, cfg, _validate) == OK

static func mastery(cfg: ConfigFile, id: String) -> int:
	var value: Variant = cfg.get_value("mastery", id, 0) if cfg else 0
	return value if value is int and value >= 0 and value <= 30 else 0

static func achievement(cfg: ConfigFile, id: String) -> int:
	var value := mastery(cfg, id)
	if id in ["rotation", "expert"]:
		for weapon in Mods.WEAPONS:
			var kills := mastery(cfg, weapon)
			if id == "expert":
				value = maxi(value, kills)
			elif kills >= 5:
				value += 1
	return mini(value, ACHIEVEMENTS[id][2])

static func credit(cfg: ConfigFile, weapon: StringName, headshot: bool, forced: bool, overclocked := false) -> bool:
	var goals := {}
	if weapon in Mods.WEAPONS and not overclocked:
		goals[String(weapon)] = 30
	# A real direct kill can earn a universal milestone. Exclusive receivers
	# and run-only upgrades must never unlock mastery for a bench weapon.
	if weapon in Mods.WEAPONS or weapon in [&"pistol", &"kiln_arc", &"kiln_scatter"]:
		goals["dispatch"] = ACHIEVEMENTS.dispatch[2]
		if headshot:
			goals["sightline"] = ACHIEVEMENTS.sightline[2]
	if forced:
		goals["rigging"] = ACHIEVEMENTS.rigging[2]
	var changed := false
	for key in goals:
		var before := mastery(cfg, key)
		if before < goals[key]:
			cfg.set_value("mastery", key, before + 1)
			changed = true
	return changed

static func _count(cfg: ConfigFile, id: String) -> int:
	if cfg == null or not TASKS.has(id):
		return 0
	var n: Variant = cfg.get_value("counts", id, 0)
	return n if n is int and n >= 0 and n <= TASKS[id][0] else 0

static func _earned(cfg: ConfigFile, id: String, weapon := &"") -> bool:
	if Mods.MASTERY.has(id):
		return weapon in Mods.WEAPONS and mastery(cfg, weapon) >= Mods.MASTERY[id]
	return TASKS.has(id) and _count(cfg, id) == TASKS[id][0]

static func unlocked(id: StringName, weapon := &"") -> bool:
	return _earned(_read(), String(id), weapon)

static func status(id: StringName, weapon := &"") -> Dictionary:
	var key := String(id)
	if Mods.MASTERY.has(key):
		var goal: int = Mods.MASTERY[key]
		var kills := mastery(_read(), weapon)
		return {"current": mini(kills, goal), "goal": goal, "task": "Solo kills with this weapon", "unlocked": kills >= goal}
	var task: Array = TASKS.get(key, [0, ""])
	var n := _count(_read(), key)
	return {"current": n, "goal": task[0], "task": task[1], "unlocked": n > 0 and n == task[0]}

static func _validated(cfg: ConfigFile, weapon: StringName, ids: Array) -> Array[String]:
	var valid: Array[String] = []
	var slots := {}
	for value in ids:
		if not (value is String or value is StringName):
			continue
		var id := String(value)
		if not _earned(cfg, id, weapon) or not Mods.compatible(weapon, id):
			continue
		var slot := Mods.slot_of(id)
		if slot.is_empty() or slots.has(slot):
			continue
		slots[slot] = true
		valid.append(id)
		if valid.size() == Mods.MAX_EQUIPPED:
			break
	return valid

static func equipped(weapon_id: StringName) -> Array[String]:
	var cfg := _read()
	if cfg == null or not weapon_id in Loadout.WEAPONS:
		return []
	var saved: Variant = cfg.get_value("equipped", String(weapon_id), [])
	if not saved is Array:
		return []
	return _validated(cfg, weapon_id, saved)

## Transactional: a rejected selection preserves the previous setup, including other weapons.
static func equip(weapon_id: StringName, ids: Array) -> bool:
	if not weapon_id in Loadout.WEAPONS or ids.size() > Mods.MAX_EQUIPPED:
		return false
	var cfg := _read()
	if cfg == null:
		return false
	var valid := _validated(cfg, weapon_id, ids)
	if valid.size() != ids.size():
		return false
	cfg.set_value("equipped", String(weapon_id), valid)
	return _write(cfg)

## Only Push and Arena create this node. Daily can earn progress, but uses the neutral loadout.
func start(events: Node) -> void:
	if _listening:
		return
	_listening = true
	process_mode = Node.PROCESS_MODE_PAUSABLE
	events.killed.connect(_on_killed)
	events.player_died.connect(_end)
	_run = _read()
	_run_owner = get_instance_id()

func _end() -> void:
	var net := get_node_or_null("/root/Net")
	if net != null and net.get("active") == true:
		return               # for two he may be helped up again
	_listening = false
	set_physics_process(false)
	_close()

func _exit_tree() -> void:
	_close()

func _physics_process(dt: float) -> void:
	_time += dt
	_save_left -= dt
	if _unsaved and _save_left <= 0.0 and not Safe.saving(PATH):
		_save()

func _save() -> void:
	_unsaved = false
	_save_left = SAVE_GAP
	if _run != null:
		_run.set_value("meta", "version", VERSION)
		Safe.write_later(PATH, _run, _validate)

func _close() -> void:
	if _run_owner != get_instance_id():
		return
	if _unsaved:
		_save()
	_run = null
	_run_owner = 0

func _on_killed(target: Node, info: Dictionary) -> void:
	if not _listening or not is_inside_tree() or get_tree().paused or not is_instance_valid(target):
		return
	if not target.is_inside_tree() or not target.is_in_group(&"enemy") or target is TargetDummy or target.has_meta(CREDIT):
		return
	var net := get_node_or_null("/root/Net")
	if net != null and net.get("active") == true and not NetShare.mine(info):
		return               # a kill of the partner counts on his PC
	var source := str(info.get("source", ""))
	if source == "enemy" or info.get("kiln_secondary", false):
		return
	var tags: Array = info.get("tags", []) if info.get("tags") is Array else []
	var shot: bool = info.get("player_shot") == true
	var forced := source in ["kick", "slide_kick"] or tags.has("kick") or tags.has("slide_kick")
	var trapped := source == "hazard" and (forced or tags.has("lash") or tags.has("prop_impact"))
	if not shot and not forced and not trapped:
		return
	target.set_meta(CREDIT, true)
	var gains: Array[String] = ["quickgrip"]
	if shot:
		gains.append("brake")
		if tags.has("headshot"):
			gains.append("rail")
		var distance: Variant = info.get("distance")
		if (distance is int or distance is float) and is_finite(float(distance)) and distance >= 0:
			if distance <= 7.0:
				gains.append("brace")
			elif distance >= 15.0:
				gains.append("extension")
	if forced or trapped:
		gains.append("wrap")
	var pair := _time - _last_kill <= 5.0
	_last_kill = _time
	var cfg := _read()
	if cfg == null:
		return
	var gun := info.get("weapon") as WeaponDef
	var overclocked := gun != null and int(gun.get_meta(&"kiln_tier", 0)) > 0
	var changed := credit(cfg, gun.id if shot and gun else &"", tags.has("headshot"), forced or trapped, overclocked)
	for id in gains:
		var n := _count(cfg, id)
		var next := 2 if pair else 1
		if id != "quickgrip":
			next = mini(n + 1, int(TASKS[id][0]))
		if next > n:
			cfg.set_value("counts", id, next)
			changed = true
	_unsaved = _unsaved or changed
