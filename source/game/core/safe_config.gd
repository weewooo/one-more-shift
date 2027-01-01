extends RefCounted
## A validator distinguishes damaged data from a newer schema (ERR_UNAVAILABLE).
## The marker pair makes even a syntactically valid truncation detectable.
const START := "; One More Shift save\n"
const END := "; End of save\n"

## Unfinished background writes: path -> task id. Every other access to the same file waits for them, so the order of
## writes never changes and a reader never sees the previous generation. Main thread only.
static var _tasks := {}

## Set for the rest of the program by a test build once one of its cheats was used. Everything goes on as usual, but only the
## settings still reach the disk: no record, wage, unlock, daily result or statistic of such a session.
static var practice := false
const KEPT := ["settings.cfg"]

## The same checked write on a worker thread, for saves during play. `cfg` is copied here and may change afterwards.
static func write_later(path: String, cfg: ConfigFile, validate: Callable) -> void:
	settle(path)
	var copy := ConfigFile.new()
	for section in cfg.get_sections():
		for key in cfg.get_section_keys(section):
			var value: Variant = cfg.get_value(section, key)
			copy.set_value(section, key, value.duplicate(true) if value is Array or value is Dictionary else value)
	_tasks[path] = WorkerThreadPool.add_task(func() -> void:
		var error := _write(path, copy, validate)
		if error != OK:
			push_warning("Could not save %s: %s" % [path, error_string(error)]), false, "save")

static func saving(path: String) -> bool:
	return _tasks.has(path) and not WorkerThreadPool.is_task_completed(_tasks[path])

static func settle(path: String) -> void:
	if _tasks.has(path):
		WorkerThreadPool.wait_for_task_completion(_tasks[path])
		_tasks.erase(path)

static func settle_all() -> void:
	for path: String in _tasks.keys():
		settle(path)

static func _read(path: String, cfg: ConfigFile, validate: Callable) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ERR_FILE_CANT_READ
	var text := file.get_as_text().replace("\r\n", "\n")
	file.close()
	if text.is_empty() or (text.begins_with(START) and not text.ends_with(END)):
		return ERR_FILE_CORRUPT
	if cfg.parse(text) != OK:
		return ERR_FILE_CORRUPT
	return validate.call(cfg)

static func _replace(path: String, data: PackedByteArray) -> Error:
	var dest := ProjectSettings.globalize_path(path)
	var temp := dest + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var written := file.store_buffer(data)
	file.flush()
	var error := file.get_error()
	file.close()
	if not written or error != OK or FileAccess.get_file_as_bytes(temp) != data:
		DirAccess.remove_absolute(temp)
		return ERR_FILE_CANT_WRITE
	error = DirAccess.rename_absolute(temp, dest)
	if error != OK:
		DirAccess.remove_absolute(temp)
	return error

static func _archive(path: String) -> Error:
	var dest := ProjectSettings.globalize_path(path)
	var copy := dest + ".corrupt." + str(Time.get_unix_time_from_system())
	if FileAccess.file_exists(copy):
		return ERR_ALREADY_EXISTS
	var error := DirAccess.copy_absolute(dest, copy)
	if error == OK:
		if FileAccess.get_file_as_bytes(copy) != FileAccess.get_file_as_bytes(dest):
			return ERR_FILE_CANT_WRITE
		push_warning("Saved damaged file as " + copy)
	return error

static func read(path: String, cfg: ConfigFile, validate: Callable) -> Error:
	settle(path)
	var result := _read(path, cfg, validate)
	if result != ERR_FILE_NOT_FOUND and result != ERR_FILE_CORRUPT:
		return result
	var backup := path + ".bak"
	if not FileAccess.file_exists(backup):
		return result
	cfg.clear()
	var error := _read(backup, cfg, validate)
	if error != OK:
		return error
	if result == ERR_FILE_CORRUPT and _archive(path) != OK:
		return ERR_FILE_CANT_WRITE
	var data := FileAccess.get_file_as_bytes(backup)
	if data.is_empty():
		return ERR_FILE_CANT_READ
	error = _replace(path, data)
	if error == OK:
		cfg.set_meta(&"recovered", true)
	return error

static func write(path: String, cfg: ConfigFile, validate: Callable) -> Error:
	settle(path)
	return _write(path, cfg, validate)

static func _write(path: String, cfg: ConfigFile, validate: Callable) -> Error:
	var error: Error = validate.call(cfg)
	if error != OK:
		return error
	if practice and path.get_file() not in KEPT:
		return OK
	var data := (START + cfg.encode_to_text() + "\n" + END).to_utf8_buffer()
	var backup := path + ".bak"
	# Never replace a damaged or future primary with fallback defaults on a blind save.
	if FileAccess.file_exists(path):
		error = _read(path, ConfigFile.new(), validate)
		if error != OK:
			return error
		if FileAccess.file_exists(backup):
			error = _read(backup, ConfigFile.new(), validate)
			if error == ERR_FILE_CORRUPT:
				error = _archive(backup)
			if error != OK:
				return error
		var old := FileAccess.get_file_as_bytes(path)
		if old.is_empty():
			return ERR_FILE_CANT_READ
		error = _replace(backup, old)
		if error != OK:
			return error
	elif FileAccess.file_exists(backup):
		# Keep the surviving generation intact even when save precedes the first read.
		error = _read(backup, ConfigFile.new(), validate)
		if error != OK:
			return error
	error = _replace(path, data)
	if error == OK and not FileAccess.file_exists(backup):
		if _replace(backup, data) != OK:
			push_warning("Could not create initial backup for " + path)
	return error
