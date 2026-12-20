extends Node
## Scene smoke (autoloads ready): runs the full view tests of test_viewmodels_m5.gd. Prints PASSED / FAILED.

func _ready() -> void:
	await get_tree().process_frame   # the root is busy setting up children during _ready
	var t = load("res://tests/test_viewmodels_m5.gd").new()
	var f: Array = t.run_pure()
	f.append_array(t.run_views())
	for suite in ["test_holo", "test_survival_inventory", "test_throw_lock"]:
		f.append_array(load("res://tests/" + suite + ".gd").new().run())
	if f.is_empty():
		print("SMOKE VIEWMODELS M5 PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in f:
			printerr("FAIL ", m)
		print("SMOKE VIEWMODELS M5 FAILED")
		get_node("/root/AudioDirector").quit_game(1)
