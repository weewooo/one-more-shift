extends RefCounted

func run() -> Array:
	var f: Array = []
	if 1 + 1 != 2:
		f.append("arithmetic broken")
	if ProjectSettings.get_setting("application/config/name") != "One More Shift":
		f.append("project name mismatch")
	if OS.get_name() == "Windows":
		var path := OS.get_user_data_dir().replace("\\", "/")
		var expected := OS.get_environment("APPDATA").replace("\\", "/").path_join("Godot/app_userdata/Endless FPS")
		if path.simplify_path().to_lower() != expected.simplify_path().to_lower():
			f.append("existing Windows save path changed: %s vs %s" % [path, expected])
	if ProjectSettings.get_setting("physics/3d/physics_engine") != "Jolt Physics":
		f.append("Jolt Physics not configured")
	if not ProjectSettings.get_setting("physics/common/physics_interpolation"):
		f.append("physics interpolation off")
	return f
