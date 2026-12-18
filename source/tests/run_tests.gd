extends SceneTree
## Headless test runner. Usage: godot --headless --path . -s tests/run_tests.gd
## Discovers tests/test_*.gd; each exposes `func run() -> Array` returning failure strings (empty = pass).

func _init() -> void:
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
