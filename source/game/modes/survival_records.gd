extends RefCounted

const SafeConfig := preload("res://game/core/safe_config.gd")
const PATH := "user://survival.cfg"
const VERSION := 1

static func _validate(file: ConfigFile) -> Error:
	var version: Variant = file.get_value("meta", "version", 0)
	if not version is int or version < 0:
		return ERR_FILE_CORRUPT
	if version > VERSION:
		return ERR_UNAVAILABLE
	for section in ["best", "last"]:
		if section == "last" and version == 0 and not file.has_section(section):
			continue
		var keys := ["wave", "score"] if section == "best" else ["wave", "score", "kills", "headshots", "assists"]
		for key in keys:
			var value: Variant = file.get_value(section, key, -1)
			if not value is int or value < 0:
				return ERR_FILE_CORRUPT
	return OK

static func read(path := PATH) -> Dictionary:
	var file := ConfigFile.new()
	if SafeConfig.read(path, file, _validate) != OK:
		return {"wave": 0, "score": 0}
	return {"wave": file.get_value("best", "wave"), "score": file.get_value("best", "score")}

static func save(wave: int, score: int, kills: int, headshots: int, assists: int, path := PATH) -> Dictionary:
	var previous := read(path)
	var best := {"wave": maxi(previous.wave, wave), "score": maxi(previous.score, score)}
	var file := ConfigFile.new()
	file.set_value("meta", "version", VERSION)
	for key in best:
		file.set_value("best", key, best[key])
	var result := {"wave": wave, "score": score, "kills": kills, "headshots": headshots, "assists": assists}
	for key in result:
		file.set_value("last", key, result[key])
	if SafeConfig.write(path, file, _validate) != OK:
		push_warning("Could not save survival results")
		return previous
	return best
