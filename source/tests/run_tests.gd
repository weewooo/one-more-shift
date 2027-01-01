extends SceneTree
## Headless test runner. Usage: .\tools\gd.ps1 -s res://tests/run_tests.gd
## Discovers tests/test_*.gd; each exposes `func run() -> Array` returning failure strings (empty = pass).

func _init() -> void:
	# In -s mode SceneTree construction precedes autoload registration and
	# Engine.get_main_loop(). Load test dependencies only after startup.
	_run.call_deferred()

func _run() -> void:
	var profile := OS.get_environment("OMS_TEST_PROFILE")
	if OS.get_name() == "Windows" and not profile.is_empty():
		var expected := profile.replace("\\", "/").path_join("Godot/app_userdata/Endless FPS").simplify_path()
		var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
		if actual.to_lower() != expected.to_lower():
			printerr("FAIL user:// is outside the isolated test profile: ", actual, " vs ", expected)
			quit(1)
			return
		print("Isolated user:// ", actual)
	if Engine.get_main_loop() != self or not root.has_node("Events") or not root.has_node("GameSettings"):
		printerr("FAIL test runner started without the project SceneTree and autoloads")
		quit(1)
		return
	var failures: Array = []
	var count := 0
	var dir := DirAccess.open("res://tests")
	if dir == null:
		printerr("FAIL cannot open res://tests")
		quit(1)
		return
	var files: Array = []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()
	for f in files:
		var script = load("res://tests/" + f)
		if script == null or not (script is GDScript) or not script.can_instantiate():
			failures.append("%s: failed to load/compile (script error above)" % f)
			continue
		var t = script.new()
		if t == null or not t.has_method("run"):
			failures.append("%s: no instance or no run() method" % f)
			continue
		var result = t.run()   # NOTE: a runtime error inside run() is swallowed by GDScript; tools/test.ps1 fails on SCRIPT ERROR output
		if not (result is Array):
			failures.append("%s: run() did not return an Array" % f)
			continue
		for msg in result:
			failures.append("%s: %s" % [f, msg])
		count += 1
	if failures.is_empty():
		print("TESTS PASSED (%d files)" % count)
		quit(0)
	else:
		for m in failures:
			printerr("FAIL " + m)
		print("TESTS FAILED (%d failures)" % failures.size())
		quit(1)
