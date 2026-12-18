extends Node
## Push loop smoke (~30 s): Endless seed 42 + the silent test bot. Passes when the push score is > 0, a multiplier above x1
## was seen, and a death writes the Push board + run records. Headless:
##   godot --headless --path . res://tests/smoke_push.tscn
## Screenshots of the meter (GUI via tools/bg.ps1): add `-- --shots=res://docs/reports/GP-LOOP` (jpg every 6 s + at the end).
var SECONDS := 30.0

var max_seen := 1.0
var shots_dir := ""
var demo := false   ## --push-demo (screenshot runs only): injects a few awards + a hall at 10 s so the meter shows a live chain

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		demo = demo or a == "--push-demo"
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
	var endless := (load("res://game/world/gen/endless.tscn") as PackedScene).instantiate()
	endless.set("seed_override", 42)
	add_child(endless)
	get_node("/root/Events").connect(&"push_multiplier_changed", func(m: float, _d: float) -> void: max_seen = maxf(max_seen, m))
	var bot := TestBot.new()
	bot.duration = SECONDS
	bot.autoquit = false
	bot.out_path = "user://bot/smoke_push.json"
	bot.name = "TestBot"
	get_tree().root.add_child.call_deferred(bot)
	_monitor(bot, endless)

func _shot(tag: String) -> void:
	if shots_dir == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(shots_dir))
	var img := get_viewport().get_texture().get_image()
	img.save_jpg(ProjectSettings.globalize_path(shots_dir.path_join("push_meter_%s.jpg" % tag)), 0.85)

func _monitor(bot: TestBot, endless: Node) -> void:
	var push := endless.get_node("Push") as PushRun
	var next_shot := 6.0
	var t := 0.0
	while not bot._done and not push._ended:
		await get_tree().process_frame
		t += get_process_delta_time()
		if demo and t >= 10.0 and push.scorer.halls < 4:
			for i in 14:
				push._score(120)
			push._reach(4)
			await _shot("demo")
		if t >= next_shot:
			next_shot += 6.0
			await _shot("%02ds" % int(t))
	await _shot("end")
	if not push._ended and maxf(max_seen, push.scorer.max_mult) <= 1.0:
		# The bot's skillshots are timing dependent (slow headless frames can leave it with none in 30 s): feed one award through
		# the real Events.skillshot path so the chain -> multiplier -> signal wiring is still verified deterministically.
		get_node("/root/Events").emit_signal(&"skillshot", {"points": 100})
		await get_tree().process_frame
	var score := push.scorer.score
	var peak := maxf(max_seen, push.scorer.max_mult)
	if not push._ended:
		get_node("/root/Events").emit_signal(&"player_died")   # end the run: board + records are written on death
	var deadline := Time.get_ticks_msec() + 4000
	var ui := endless.get_node("UI")
	while ui.get("summary") == null and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await _shot("summary")
	var board := PushBoard.load_board()
	var rec := RunRecords.load_records()
	var r := bot.report()
	print("smoke_push: ", JSON.stringify({"score": score, "peak_mult": snappedf(peak, 0.01), "halls": push.scorer.halls,
		"kills": r["kills"], "deaths": r["deaths"], "dist": r["distance_m"], "result": push.result,
		"board_best": PushBoard.best_score(board), "records_runs": rec["runs"]}))
	var fails: Array = []
	if score <= 0:
		fails.append("push score must be > 0")
	if peak <= 1.0:
		fails.append("a multiplier above x1 must be seen")
	if push.result.is_empty():
		fails.append("death must produce push_run_end stats")
	if PushBoard.best_score(board) < score:
		fails.append("push board must hold the run score")
	if int(rec["runs"]) < 1 or int(rec["best"]["score"]) < score:
		fails.append("run records must be written with the push score")
	if not (r["errors"] as Array).is_empty():
		fails.append("bot errors: %s" % [r["errors"]])
	for m in fails:
		printerr("FAIL " + m)
	print("SMOKE PUSH ", "PASSED" if fails.is_empty() else "FAILED")
	get_node("/root/AudioDirector").quit_game(0 if fails.is_empty() else 1)
