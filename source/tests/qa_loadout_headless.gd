extends SceneTree
## godot --headless --path . -s res://tests/qa_loadout_headless.gd : runs the loadout / skillshot UI logic tests only.
func _init() -> void:
	var fails := 0
	for t in ["test_art_ui_loadout", "test_loadout_ui", "test_skillshot_list"]:
		var r: Array = load("res://tests/%s.gd" % t).new().run()
		print(t, ": ", "ok" if r.is_empty() else str(r))
		fails += r.size()
	quit(1 if fails else 0)
