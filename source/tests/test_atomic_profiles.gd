extends RefCounted

const Settings := preload("res://game/core/game_settings.gd")

func _put(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _preserved(path: String, expected: String) -> bool:
	for name in DirAccess.get_files_at(path.get_base_dir()):
		if name.begins_with(path.get_file() + ".corrupt."):
			if FileAccess.get_file_as_string(path.get_base_dir().path_join(name)) == expected:
				return true
	return false

func run() -> Array:
	var failures := []
	var root := "user://atomic_%d" % Time.get_ticks_usec()
	if DirAccess.make_dir_absolute(ProjectSettings.globalize_path(root)) != OK:
		return ["could not create isolated save directory"]
	var bindings := Keybinds.serialize()
	var s := Settings.new()
	s.path = root + "/settings.cfg"
	var old := "[settings]\nresolution=Vector2i(1280,720)\nwindow_mode=0\nsensitivity=1.5\n"
	_put(s.path, old)
	if not s.load_settings() or FileAccess.get_file_as_string(s.path + ".bak") != old:
		failures.append("migration did not preserve the old generation")
	s.set_value(&"sensitivity", 2.0, false)
	if s.save_settings() != OK:
		failures.append("saving migrated settings failed")
	var truncated := FileAccess.get_file_as_string(s.path).trim_suffix("; End of save\n")
	_put(s.path, truncated)
	if not s.load_settings() or not is_equal_approx(s.get_value(&"sensitivity"), 1.5) or not _preserved(s.path, truncated):
		failures.append("valid-looking truncation lost original or failed recovery")
	var future := "[meta]\nversion=999\n[settings]\nsensitivity=1.8\n"
	_put(s.path, future)
	if s.load_settings() or s.save_settings() == OK or FileAccess.get_file_as_string(s.path) != future:
		failures.append("future settings replaced by backup or defaults")
	s.free()
	Keybinds.deserialize(bindings)

	var path := root + "/records.cfg"
	var rec := RunRecords.new_records()
	rec.runs = 17
	rec.arena_room = 6
	if RunRecords.save_records(rec, path) != OK:
		failures.append("initial records")
	rec.runs = 18
	if RunRecords.save_records(rec, path) != OK:
		failures.append("second records")
	var bad := "[totals]\nruns=\"unknown\"\n"
	_put(path, bad)
	if RunRecords.load_records(path).runs != 17 or not _preserved(path, bad) or not ArenaUnlock.is_arena_unlocked(path):
		failures.append("record backup, damaged original or arena unlock")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if RunRecords.load_records(path).runs != 17 or not FileAccess.file_exists(path):
		failures.append("missing primary not restored")
	_put(path, bad)
	_put(path + ".bak", bad)
	if RunRecords.load_records(path).runs != 0 or RunRecords.save_records(rec, path) == OK or FileAccess.get_file_as_string(path) != bad:
		failures.append("overwrote unrecoverable records")

	Loadout._path = root + "/loadout.cfg"
	Loadout._progress_path = root + "/parts.cfg"
	_put(Loadout._progress_path, "[counts]\nbrake=1\n[equipped]\nar=[\"brake\"]\n")
	Loadout.reset()
	Loadout.set_slots(&"ar", &"pump")
	if not Loadout.save() or not Loadout.create_profile("Backup"):
		failures.append("profile generations")
	_put(Loadout._path, bad)
	Loadout.reset()
	if Loadout.slots() != [&"ar", &"pump"] or not _preserved(Loadout._path, bad):
		failures.append("loadout recovery")
	if Loadout.snapshot().parts.ar != ["brake"]:
		failures.append("recovered equipment did not match profile")
	var intact := FileAccess.get_file_as_string(Loadout._path)
	var blocked := ProjectSettings.globalize_path(Loadout._path + ".tmp")
	DirAccess.make_dir_absolute(blocked)
	if Loadout.create_profile("Must fail") or Loadout.active_profile() != "Standard" or FileAccess.get_file_as_string(Loadout._path) != intact:
		failures.append("failed temporary write changed active loadout")
	DirAccess.remove_absolute(blocked)
	Loadout._path = Loadout.PATH
	Loadout._progress_path = Loadout.Progress.PATH
	Loadout.reset()
	for name in DirAccess.get_files_at(root):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(root.path_join(name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root))
	return failures
