extends RefCounted
## Headless logic: settings version migration (1280x720 old default -> native), new defaults, remap list discovery.

const SettingsScript := preload("res://game/core/game_settings.gd")
const P := "user://test_settings_migration.cfg"

func _write(version: int, res: Vector2i, mode: int) -> void:
	var cfg := ConfigFile.new()
	if version > 0:
		cfg.set_value("meta", "version", version)
	cfg.set_value("settings", "resolution", res)
	cfg.set_value("settings", "window_mode", mode)
	cfg.save(P)

func _load() -> Node:
	var s = SettingsScript.new()
	s.path = P
	s.load_settings()
	return s

func run() -> Array:
	var f: Array = []
	var saved := Keybinds.serialize()
	var native := DisplayApplier.native_size(0)

	# defaults
	var d = SettingsScript.new()
	d.path = "user://does_not_exist.cfg"
	if d.get_value(&"aim_assist") != false: f.append("aim_assist default not false")
	if not is_equal_approx(d.get_value(&"aim_assist_strength"), 0.35): f.append("aim_assist_strength default")
	if d.get_value(&"speed_fov") != true: f.append("speed_fov missing")
	if d.get_value(&"window_mode") != DisplayApplier.WindowMode.BORDERLESS: f.append("default mode not borderless")
	if d.get_value(&"resolution") != native: f.append("default resolution not native: %s" % d.get_value(&"resolution"))
	d.set_value(&"aim_assist_strength", 3.0, false)
	if not is_equal_approx(d.get_value(&"aim_assist_strength"), 1.0): f.append("aim_assist_strength not clamped")
	d.free()

	# v1 file with the old defaults: both migrate, and the file is rewritten as v2
	_write(0, Vector2i(1280, 720), 0)
	var s = _load()
	if s.get_value(&"resolution") != native: f.append("old default res not migrated to native")
	if s.get_value(&"window_mode") != 1: f.append("old default mode not migrated")
	var cfg := ConfigFile.new()
	cfg.load(P)
	if int(cfg.get_value("meta", "version", 0)) != SettingsScript.SETTINGS_VERSION: f.append("version not saved")
	s.free()

	# v1 with a resolution the user picked: kept
	_write(0, Vector2i(1920, 1080), 0)
	s = _load()
	if s.get_value(&"resolution") != Vector2i(1920, 1080): f.append("user resolution overwritten")
	if s.get_value(&"window_mode") != 0: f.append("user windowed mode overwritten")
	s.free()

	# v1 1280x720 but exclusive chosen: resolution -> native, mode kept
	_write(1, Vector2i(1280, 720), 2)
	s = _load()
	if s.get_value(&"resolution") != native or s.get_value(&"window_mode") != 2: f.append("v1 exclusive migration wrong")
	s.free()

	# v2 file with 1280x720: deliberate choice, never migrated again
	_write(2, Vector2i(1280, 720), 0)
	s = _load()
	if s.get_value(&"resolution") != Vector2i(1280, 720): f.append("v2 choice migrated")
	s.free()

	# remap list discovers new project actions automatically
	var acts := Keybinds.actions()
	for a in Keybinds.ACTIONS:
		if not a in acts: f.append("fixed action missing: %s" % a)
	if &"pause" in acts or &"ui_accept" in acts: f.append("hidden action listed")
	ProjectSettings.set_setting("input/zz_test_action", {"deadzone": 0.5, "events": []})
	InputMap.add_action(&"zz_test_action")
	if not &"zz_test_action" in Keybinds.actions(): f.append("new InputMap action not listed")
	InputMap.erase_action(&"zz_test_action")
	ProjectSettings.set_setting("input/zz_test_action", null)

	Keybinds.deserialize(saved)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(P))
	return f
