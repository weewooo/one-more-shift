extends RefCounted
## A validator distinguishes damaged data from a newer schema (ERR_UNAVAILABLE).
## The marker pair makes even a syntactically valid truncation detectable.
const START := "; One More Shift save\n"
const END := "; End of save\n"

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
	var error: Error = validate.call(cfg)
	if error != OK:
		return error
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
