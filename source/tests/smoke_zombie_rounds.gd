extends SceneTree
## Integrated QA only. The caller supplies isolated APPDATA and Dummy audio.
func _init() -> void:
	_start.call_deferred()

func _start() -> void:
	if DisplayServer.get_name() != "headless" or OS.get_environment("FPS_NO_MOUSE_LOCK") != "1":
		printerr("WAVES requires headless mode and FPS_NO_MOUSE_LOCK")
		quit(2)
		return
	var cases = load("res://tests/test_survival_waves.gd").new()
	var failures: Array = cases.balance()
	failures.append_array(load("res://tests/test_infected.gd").new().run_rig(root))
	var rise = load("res://tests/test_infected_rise.gd").new()
	var rise_failures: Array = await rise.play(self)
	print("INFECTED RISE ", rise_failures)
	failures.append_array(rise_failures)
	# Flush the probe's queued actors before the isolated weapon checks.
	await process_frame
	failures.append_array(load("res://tests/test_kiln_arsenal.gd").new().run())
	var hits = load("res://tests/test_kiln_hits.gd").new()
	var hit_failures: Array = await hits.play(self)
	print("KILN HITS ", hit_failures)
	failures.append_array(hit_failures)
	await process_frame
	var flow = load("res://tests/qa_forge_flow.gd").new()
	failures.append_array(await cases.play(self, true, flow))
	# A new arena after the upgraded run must start with stock equipment.
	failures.append_array(await cases.verify_boss(self))
	await process_frame
	var annex = load("res://tests/test_kiln_annex.gd").new()
	var annex_failures: Array = await annex.play(self)
	print("KILN ANNEX ", annex_failures)
	failures.append_array(annex_failures)
	print("WAVES ", failures)
	root.get_node("AudioDirector").quit_game(0 if failures.is_empty() else 1)
