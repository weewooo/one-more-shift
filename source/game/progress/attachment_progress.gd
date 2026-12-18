extends Node
## A sidecar save keeps old records and loadouts intact. Counters are the only unlock authority.
## Read on demand so replacing or clearing a profile cannot leak equipped items into the next one.
const Mods := preload("res://game/weapons/attachment_catalog.gd")
const PATH := "user://attachments.cfg"
const VERSION := 1
const TASKS := {
	"brake": [1, "Get a gun kill"],
	"extension": [3, "Get gun kills from 15 m or more"],
	"brace": [3, "Get gun kills within 7 m"],
	"rail": [3, "Get headshot kills"],
	"wrap": [2, "Get kick or trap kills"],
	"quickgrip": [2, "Get two kills within 5 seconds"],
}
const CREDIT := &"workbench_kill_counted"
var _listening := false
var _time := 0.0
var _last_kill := -INF

static func _read() -> ConfigFile:
	var cfg := ConfigFile.new()
	if not FileAccess.file_exists(PATH):
		return cfg
	if cfg.load(PATH) != OK:
		return null
	var version: Variant = cfg.get_value("meta", "version", 0)
	return cfg if version is int and version >= 0 and version <= VERSION else null

static func _write(cfg: ConfigFile) -> bool:
	cfg.set_value("meta", "version", VERSION)
	var temp := ProjectSettings.globalize_path(PATH + ".tmp")
	if cfg.save(temp) != OK:
		return false
	return DirAccess.rename_absolute(temp, ProjectSettings.globalize_path(PATH)) == OK

static func _count(cfg: ConfigFile, id: String) -> int:
	if cfg == null or not TASKS.has(id):
		return 0
	var n: Variant = cfg.get_value("counts", id, 0)
	return n if n is int and n >= 0 and n <= TASKS[id][0] else 0

static func _earned(cfg: ConfigFile, id: String) -> bool:
	return TASKS.has(id) and _count(cfg, id) == TASKS[id][0]

static func unlocked(id: StringName) -> bool:
	return _earned(_read(), String(id))

static func status(id: StringName) -> Dictionary:
	var key := String(id)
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
		if not _earned(cfg, id) or not Mods.compatible(weapon, id):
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

func _end() -> void:
	_listening = false
	set_physics_process(false)

func _physics_process(dt: float) -> void:
	_time += dt

func _on_killed(target: Node, info: Dictionary) -> void:
	if not _listening or not is_inside_tree() or get_tree().paused or not is_instance_valid(target):
		return
	if not target.is_inside_tree() or not target.is_in_group(&"enemy") or target is TargetDummy or target.has_meta(CREDIT):
		return
	var source := str(info.get("source", ""))
	if source == "enemy":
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
	var changed := false
	for id in gains:
		var n := _count(cfg, id)
		var next := 2 if pair else 1
		if id != "quickgrip":
			next = mini(n + 1, int(TASKS[id][0]))
		if next > n:
			cfg.set_value("counts", id, next)
			changed = true
	if changed and not _write(cfg):
		push_warning("Could not save workbench progress")
