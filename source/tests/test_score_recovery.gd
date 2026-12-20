extends RefCounted
## Migration, previous-generation recovery and future schema protection.
const Arena := preload("res://game/modes/arena_progress.gd")
const Survival := preload("res://game/modes/survival_records.gd")
const LEGACY := "[best]\nwave=7\nscore=890\n"
const FUTURE := "[meta]\nversion=999\n"

func _put(path: String, data: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(data)
	file.close()

func _backup_ok(path: String, legacy: String) -> bool:
	var file := ConfigFile.new()
	return file.load(path) == OK and file.get_value("meta", "version", 0) == 1 and FileAccess.get_file_as_string(path + ".bak") == legacy

func _board(path: String, failures: Array) -> void:
	var legacy := "[board]\nall=[{\"score\": 69}]\ndays={\"2026-12-20\": [{\"score\": 60}]}\n"
	_put(path, legacy)
	var board := PushBoard.load_board(path)
	if PushBoard.best_score(board) != 69 or PushBoard.day_best(board, "2026-12-20") != 60:
		failures.append("legacy Push totals")
	PushBoard.add_run(board, {"score": 99}, "", PushTuning.new())
	if PushBoard.save_board(board, path) != OK or not _backup_ok(path, legacy):
		failures.append("Push board migration")
	_put(path, "[board]\nall=[{\"score\": 99}]\ndays={\"2026-12-20\":[{}]}\n")
	if PushBoard.best_score(PushBoard.load_board(path)) != 69:
		failures.append("nested Daily corruption did not restore backup")
	var bad := "[board]\nall=[false]\ndays={}\n"
	_put(path, bad)
	_put(path + ".bak", bad)
	if PushBoard.best_score(PushBoard.load_board(path)) != 0 or PushBoard.save_board(board, path) == OK or FileAccess.get_file_as_string(path) != bad:
		failures.append("unrecoverable Push record overwritten")
	_put(path + ".bak", legacy)
	_put(path, FUTURE + legacy)
	if PushBoard.best_score(PushBoard.load_board(path)) != 0 or PushBoard.save_board(board, path) == OK or FileAccess.get_file_as_string(path) != FUTURE + legacy:
		failures.append("future Push board replaced")

func _arena(path: String, failures: Array) -> void:
	_put(path, LEGACY)
	var arena := Arena.new()
	arena.record(8, 200, path)
	if arena.record_wave != 8 or arena.record_score != 890 or not _backup_ok(path, LEGACY):
		failures.append("Arena migration and independent high scores")
	_put(path, "[best]\nwave=-1\nscore=123\n")
	var recovered := Arena.new()
	recovered.read_best(path)
	if recovered.record_wave != 7 or recovered.record_score != 890:
		failures.append("corrupt Arena record did not restore backup")
	_put(path, FUTURE + LEGACY)
	var future := Arena.new()
	future.record(10, 999, path)
	if future.record_wave != 0 or FileAccess.get_file_as_string(path) != FUTURE + LEGACY:
		failures.append("future Arena record replaced")

func _survival(path: String, failures: Array) -> void:
	_put(path, LEGACY)
	var best := Survival.save(4, 940, 12, 4, 1, path)
	var saved := ConfigFile.new()
	if best.wave != 7 or best.score != 940 or not _backup_ok(path, LEGACY) or saved.load(path) != OK or saved.get_value("last", "kills", -1) != 12:
		failures.append("Survival migration and last run")
	_put(path, FileAccess.get_file_as_string(path).trim_suffix("; End of save\n"))
	if Survival.read(path).score != 890:
		failures.append("truncated Survival record did not restore backup")
	_put(path, FUTURE + LEGACY)
	if Survival.save(9, 999, 13, 2, 0, path).wave != 0 or FileAccess.get_file_as_string(path) != FUTURE + LEGACY:
		failures.append("future Survival record replaced")

func run() -> Array:
	var failures := []
	var root := "user://score_recovery_%d" % Time.get_ticks_usec()
	if DirAccess.make_dir_absolute(ProjectSettings.globalize_path(root)) != OK:
		return ["cannot create score test folder"]
	_board(root + "/board.cfg", failures)
	_arena(root + "/arena.cfg", failures)
	_survival(root + "/survival.cfg", failures)
	for name in DirAccess.get_files_at(root):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(root.path_join(name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root))
	return failures
