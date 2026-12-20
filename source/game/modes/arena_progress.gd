extends RefCounted
## Pure, per-run Arena milestones. Wave goals are optional and pay once.
const TUNE := preload("res://game/data/arena_rewards.tres")
const SafeConfig := preload("res://game/core/safe_config.gd")
const VERSION := 1
const RECORD := "user://arena_best.cfg"
const GOALS := [
	{"id": &"marks", "name": "Headshot kills", "tags": ["headshot"], "needed": 2},
	{"id": &"velocity", "name": "Kills while sliding or wallrunning", "tags": ["slide", "slide_kick", "wallrun"], "needed": 1},
	{"id": &"close", "name": "Kick or lash kills", "tags": ["kick", "slide_kick", "lash"], "needed": 1},
	{"id": &"flight", "name": "Airborne or grapple kills", "tags": ["airborne", "grapple"], "needed": 2},
	{"id": &"finish", "name": "Last bullet or headshot kills", "tags": ["last_bullet", "headshot"], "needed": 2},
]
var goal: Dictionary
var goal_count := 0
var required := 0
var completed := 0
var cleared := 0
var wave_score := 0
var skill_score := 0
var _charges := {}
var record_wave := 0
var record_score := 0

func begin(seed_value: int, wave: int, quota: int) -> void:
	goal = GOALS[posmod(seed_value + wave - 1, GOALS.size())]
	required = mini(quota, int(goal.needed))
	goal_count = 0
	wave_score = 0
	_charges.clear()

func goal_met() -> bool:
	return required > 0 and goal_count >= required

func _use(id: StringName, mods: RunModifiers) -> bool:
	var count := int(_charges.get(id, 0))
	if mods.count(id) == 0 or count >= TUNE.build_triggers:
		return false
	_charges[id] = count + 1
	return true

func kill(info: Dictionary, mods: RunModifiers) -> Dictionary:
	var tags: Array = info.get("tags", []).duplicate()
	if info.get("last_bullet", false):
		tags.append("last_bullet")
	var head := tags.has("headshot")
	var kick := tags.has("kick") or tags.has("slide_kick")
	var styled: bool = head or kick or tags.has("wallrun") or info.get("source") == "hazard"
	var gain := int(TUNE.kill_points) + (int(TUNE.style_points) if styled else 0)
	var heal := 0.0
	var ammo := 0.0
	var effects := PackedStringArray()
	if not goal_met():
		for tag in goal.tags:
			if tags.has(tag):
				goal_count += 1
				if goal_met():
					completed += 1
					gain += TUNE.goal_points
					ammo += TUNE.goal_ammo
					effects.append("GOAL +%d" % TUNE.goal_points)
				break
	if tags.has("wallrun") and _use(&"wall_relay", mods):
		ammo += TUNE.wall_ammo
		if mods.count(&"sling") > 0:
			ammo += TUNE.wall_ammo
		effects.append("WALLRUNNER")
	if head and _use(&"deadeye", mods):
		ammo += TUNE.precision_ammo
		if mods.count(&"headshot") > 0:
			heal += TUNE.melee_health
		effects.append("DEADEYE")
	if kick and _use(&"heel_hook", mods):
		heal += TUNE.melee_health
		if mods.count(&"kick_force") > 0 and mods.super_kick_charges < TUNE.trap_charge_limit:
			mods.super_kick_charges += 1
		effects.append("HEEL HOOK")
	wave_score += gain
	return {"points": gain, "ammo": ammo, "heal": heal, "effects": effects, "headshot": head}

func finish_wave() -> int:
	cleared += 1
	wave_score += TUNE.wave_points
	return TUNE.wave_points

static func _validate(file: ConfigFile) -> Error:
	var version: Variant = file.get_value("meta", "version", 0)
	if not version is int or version < 0:
		return ERR_FILE_CORRUPT
	if version > VERSION:
		return ERR_UNAVAILABLE
	for key in ["wave", "score"]:
		var value: Variant = file.get_value("best", key, -1)
		if not value is int or value < 0:
			return ERR_FILE_CORRUPT
	return OK

func read_best(path := RECORD) -> void:
	var file := ConfigFile.new()
	if SafeConfig.read(path, file, _validate) == OK:
		record_wave = file.get_value("best", "wave")
		record_score = file.get_value("best", "score")

func record(wave: int, score: int, path := RECORD) -> void:
	# The on-disk score may have changed during this run.
	read_best(path)
	if wave <= record_wave and score <= record_score:
		return
	var file := ConfigFile.new()
	file.set_value("meta", "version", VERSION)
	file.set_value("best", "wave", maxi(wave, record_wave))
	file.set_value("best", "score", maxi(score, record_score))
	if SafeConfig.write(path, file, _validate) != OK:
		push_warning("Arena record could not be saved")
		return
	record_wave = file.get_value("best", "wave")
	record_score = file.get_value("best", "score")

## A path to the nearest island can end short. Require both endpoints and a bounded detour.
static func reachable(path: PackedVector3Array, start: Vector3, end: Vector3) -> bool:
	if path.size() < 2 or path[0].distance_to(start) > TUNE.path_tolerance or path[-1].distance_to(end) > TUNE.path_tolerance:
		return false
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length <= start.distance_to(end) * TUNE.maximum_path_ratio
