extends SceneTree
## Runs tests/test_gp_wld_geometry.gd alone: godot --headless --path . -s tests/smoke_gp_wld_geometry.gd

func _init() -> void:
	var t = load("res://tests/test_gp_wld_geometry.gd").new()
	var f: Array = t.run()
	for m in f:
		printerr("FAIL " + str(m))
	print("GP-WLD GEOMETRY %s (%d)" % ["PASSED" if f.is_empty() else "FAILED", f.size()])
	quit(0 if f.is_empty() else 1)
