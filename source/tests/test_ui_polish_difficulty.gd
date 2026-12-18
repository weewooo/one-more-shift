extends RefCounted

const SETTINGS := preload("res://game/core/game_settings.gd")

func run() -> Array:
	var fails: Array = []
	var first := SETTINGS.new()
	first.path = "user://__ui_polish_difficulty.cfg"
	var other := SETTINGS.new()
	other.path = first.path
	if first.difficulty_preset() != 1 or SETTINGS.CATEGORIES.difficulty.size() != 7:
		fails.append("expected seven difficulty controls, default Standard")
	for i in [0, 1, 2]:
		first.apply_difficulty(i)
		if not other.load_settings() or other.difficulty_preset() != i:
			fails.append("difficulty preset %d did not survive reload" % i)
	for key in SETTINGS.CATEGORIES.difficulty:
		first.set_value(key, 99.0, false)
		if first.get_value(key) != SETTINGS.RANGES[key].y:
			fails.append("missing upper bound on %s" % key)
		first.set_value(key, -1.0, false)
		if first.get_value(key) != SETTINGS.RANGES[key].x:
			fails.append("missing lower bound on %s" % key)
		first.set_value(key, NAN, false)
		if first.get_value(key) != 1.0:
			fails.append("unsafe nonfinite value for %s" % key)
	first.set_value(&"difficulty_ammo", 1.15)
	if not other.load_settings() or other.difficulty_preset() != 3:
		fails.append("a custom multiplier should persist")
	other.set_value(&"fov", 83.0, false)
	other.reset_category(&"difficulty")
	if not first.load_settings() or first.difficulty_preset() != 1 or first.get_value(&"fov") != 83.0:
		fails.append("difficulty reset must restore only this page")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(first.path))
	first.free()
	other.free()
	return fails