extends Node
## Silent GUI-only review via tools/bg.ps1 with a clean, temporary APPDATA. Loadout and options: qa_menu.tscn.
var tag := OS.get_environment("UI_POLISH_TAG")
var output := ProjectSettings.globalize_path("res://docs/reports/UI-POLISH")
var fails := 0

func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func shot(id: String, wait := 4) -> void:
	await frames(wait)
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var file := "%s/%s_%d_%s.jpg" % [output, tag, image.get_height(), id]
	var ok := image.save_jpg(file, 0.94) == OK
	print("UI SHOT " if ok else "UI FAIL ", file, " ", image.get_size())
	fails += int(not ok)

func check_action(button: Button) -> void:
	var bounds := button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size)
	if not button.is_visible_in_tree() or not get_viewport().get_visible_rect().encloses(bounds):
		printerr("UI FAIL ", button.text, " ", bounds)
		fails += 1

## The arena has no active enemies in this capture. Use the real award evaluator and weapon holder
## with deterministic kill tags. No fabricated score, multiplier or charge goes into these HUD rows.
func combo_shots(arena: EnemyArena, ui: UiRoot) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.skillshots == null:
		printerr("UI FAIL No player skillshot evaluator")
		fails += 1
		return
	var push := PushRun.new()
	push.name = "Push"
	arena.add_child(push)
	Events.health_changed.emit(83.0, 100.0)
	var traps := ["spikes", "roller", "press", "electric", "fan", "fan"]
	var expected := ["pin_finish", "scrap_finish", "press_finish", "ground_fault", "air_mail", "air_mail"]
	for i in traps.size():
		var kind := str(traps[i])
		var tags := ["lash", "kick", "environment:" + kind]
		if kind == "roller":
			tags = ["lash", "kick", "environment:press", "roller"]
		var info := {"source":"hazard", "tags":tags, "hazard_id":100 + traps.find(kind)}
		var paid := player.skillshots.handle_kill(info, 1.0 + i * 0.22)
		ui.kill_feed.push(KillFeed.describe(null, info))
		if paid.is_empty() or str(paid[0].id) != expected[i] or ui.feed.entries.is_empty():
			printerr("UI FAIL Expected ", expected[i], " from ", info)
			fails += 1
			continue
		var shown: Dictionary = ui.feed.entries.back()
		if shown.kind != kind or int(shown.points) != int(paid[0].points) or ui.combo.level != int(paid.back().combo):
			printerr("UI FAIL Award and HUD differ ", shown, " ", paid[0])
			fails += 1
		if i == 2:
			ui.hud._on_hit(null, {"player_shot":true, "zone":WeaponDef.Zone.HEAD})
			await shot("combo", 10)
		elif i == 4:
			if not ui.combo._charged() or ui.feed.visible_count() != 3:
				printerr("UI FAIL No charged kick or wrong award count")
				fails += 1
			await shot("combo_max", 10)
		elif i == 5:
			if not str(shown.detail).contains("REPEAT") or ui.combo.level != 1:
				printerr("UI FAIL Repeated trap should show decay and break variety")
				fails += 1
			await shot("combo_repeat", 10)
		else:
			await frames(5)
	player.skillshots.handle_kill({"player_shot":true, "tags":[]}, 8.0)
	ui.combo._sync_chain()
	if ui.combo.level != 0:
		printerr("UI FAIL Plain kill left a stale combo")
		fails += 1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute(output)
	for size in [Vector2i(2560, 1440), Vector2i(1280, 720)]:
		get_window().mode = Window.MODE_WINDOWED
		get_window().size = size
		await frames(5)
		var title := (load("res://game/ui/title_screen.tscn") as PackedScene).instantiate() as TitleScreen
		add_child(title)
		await shot("title", 85)
		for button in title._menu.find_children("*", "Button", true, false):
			check_action(button)
		title.open_options()
		title.options.open_credits()
		await shot("credits")
		if title.options._content.is_visible_in_tree() or not title.options._credits.is_visible_in_tree():
			printerr("UI FAIL Credits overlap options")
			fails += 1
		title.options._credits.call("request_close")
		if not title.options._content.is_visible_in_tree() or not title.options._tabs.Game.has_focus():
			printerr("UI FAIL Credits did not restore options focus")
			fails += 1
		title.options.request_close()
		title.queue_free()
		await frames(5)
		var arena := (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
		arena.spawn_on_start = false
		add_child(arena)
		var ui := arena.get_node("UI") as UiRoot
		await frames(15)
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_RIGHT_X
		stick.axis_value = 0.75
		Input.parse_input_event(stick)
		await frames(1)
		var release := InputEventJoypadMotion.new()
		release.axis = JOY_AXIS_RIGHT_X
		Input.parse_input_event(release)
		# Exercise the real meter with a deterministic chain. Leave persistent records untouched.
		var push := PushRun.new()
		push.name = "Push"
		arena.add_child(push)
		await shot("push_idle")
		push.scorer.reach_hall(4)
		for points in [135, 120, 100, 90, 150, 100]:
			push.scorer.add_points(points)
		push.meter.pulse(push.scorer.add_points(125))
		await shot("push", 9)
		push.scorer.tick(push.tuning.hold_time + 0.01)
		await shot("push_drain")
		push.queue_free()
		await frames(2)
		Events.health_changed.emit(18.0, 100.0)
		Events.ammo_changed.emit(0, 18)
		ui.hints.show_hint(HintFeed.KICK)
		await frames(26)
		Events.player_damaged.emit(17.0, {})
		await shot("critical", 9)
		Events.grenade_cooldown.emit(7.5, 12.0)
		GameSettings.set_value(&"flash_reduction", true, false)
		await shot("reduced", 8)
		GameSettings.set_value(&"flash_reduction", false, false)
		ui.open_pause()
		await shot("pause", 45)
		for button in ui.pause_panel.find_children("*", "Button", true, false):
			check_action(button)
		if ui.hud.visible:
			printerr("UI FAIL HUD visible during pause")
			fails += 1
		ui._open_skills()
		await shot("skills", 15)
		ui._show_pause()
		ui.pause_panel.hide()
		var result := RunStats.new_data()
		var rec := RunRecords.new_records()
		var awards := SkillshotScorer.new()
		var score_fixture := PushScorer.new()
		var traps := ["spikes", "electric", "fan", "press"]
		for i in 8:
			result.time += 31.0
			result.distance += 72.0
			result.room += 1
			score_fixture.tick(31.0)
			score_fixture.reach_hall(int(result.room))
			for j in 3:
				var trap := str(traps[(i + j) % traps.size()])
				var info := {"source":"hazard", "tags":["lash", "kick", "environment:" + trap]}
				for award in awards.score(info, float(result.time) + 0.3 * j):
					RunStats.record_award(result, award)
					score_fixture.add_points(int(award.points))
				result.kills += 1
			result.score = score_fixture.score
			RunRecords.merge_run(rec, result, result.awards_seen.keys())
		result.push = score_fixture.stats()
		result.push.all_rank = rec.last_rank
		result.push.new_best = rec.last_rank == 1
		var summary := SummaryScreen.new()
		summary.theme = UiStyle.make_theme()
		summary.setup(result, rec, ["score", "room"])
		ui.menu_layer.add_child(summary)
		await shot("summary", 60)
		check_action(summary.restart_button)
		check_action(summary.title_button)
		summary.hide()
		var upgrade := ArenaUpgrade.new()
		arena.add_child(upgrade)
		upgrade.show_offer([UpgradePool.get_option(&"dmg"), UpgradePool.get_option(&"regen_on"), UpgradePool.get_option(&"mag")])
		await shot("upgrade")
		for button in upgrade._buttons:
			check_action(button)
		upgrade.queue_free()
		ui.resume()
		await frames(2)
		await combo_shots(arena, ui)
		arena.queue_free()
		await frames(5)
	print("UI SHOTS PASSED" if fails == 0 else "UI SHOTS FAIL")
	get_node("/root/AudioDirector").quit_game(int(fails > 0))