extends Node
## Title screen smoke: builds with the blurred arena background, shows the version, Options opens. Headless friendly.

func _ready() -> void:
	var t := (load("res://game/ui/title_screen.tscn") as PackedScene).instantiate()
	add_child(t)
	for i in 30:
		await get_tree().process_frame
	var fails: Array = []
	if t.version_label == null or not t.version_label.text.begins_with("v"): fails.append("version label missing")
	if t.arena == null or t.camera == null: fails.append("3D background not built")
	elif t.arena.get_node_or_null("Player") != null or t.arena.get_node_or_null("UI") != null: fails.append("player/UI left in background")
	t.options.open()
	if not t.options.visible: fails.append("options did not open")
	if fails.is_empty():
		print("TITLE SMOKE PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("TITLE SMOKE FAIL: ", m)
		get_node("/root/AudioDirector").quit_game(1)
