extends Node
## Daily run smoke (headless): with the daily meta set, Endless starts on today's daily seed; finish_run records the
## daily key and a board entry. godot --headless --path . res://tests/smoke_daily.tscn

func _ready() -> void:
	var fails: Array = []
	var want := DailySeed.begin(get_tree())
	var world := (load("res://game/world/gen/push.tscn") as PackedScene).instantiate() as Node3D
	world.enemies = false
	add_child(world)
	for i in 30:
		await get_tree().physics_frame
	var ui := world.get_node("UI") as UiRoot
	var before := RunRecords.load_records(RunRecords.path_for(&"push"))
	ui.stats.data["score"] = 123
	ui.finish_run()
	var rec := RunRecords.load_records(RunRecords.path_for(&"push"))
	if int(rec["daily"].get(DailySeed.today_key(), -1)) < 123:
		fails.append("daily best not recorded: %s" % [rec["daily"]])
	if (rec["top"] as Array).size() < mini(RunRecords.TOP_SIZE, (before["top"] as Array).size() + 1):
		fails.append("board entry missing")
	if str(ui.stats.data.get("daily_key", "")) != DailySeed.today_key():
		fails.append("run must remember the daily key")
	DailySeed.clear(get_tree())
	if not DailySeed.active(get_tree()).is_empty():
		fails.append("clear must end the daily run")
	print("daily seed %d" % want)
	if fails.is_empty():
		print("SMOKE DAILY PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE DAILY FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)
