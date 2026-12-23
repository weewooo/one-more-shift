class_name UiRoot
extends Node
const LOADING := preload("res://game/ui/shift_loading.gd")
const _ML := preload("res://game/core/mouse_lock.gd")
## Owns HUD + pause menu. Esc ("pause") toggles the pause menu; only offline menus pause the tree.

var hud: Hud
var menu_layer: CanvasLayer
var pause_panel: Control
var options: OptionsMenu
var skill_list: SkillshotList
var feed: SkillshotFeed
var combo: ComboWindow
var bounty: BountyDirector
var best_watch: BestWatch
var stats: RunStats
var hints: HintFeed
var summary: SummaryScreen
var kill_feed: KillFeed
var damage: DamageIndicator
var feedback: CanvasLayer   # HudFeedback (script loaded by path so a stale class cache cannot break the UI)
var fps: FpsCounter
var records: Dictionary = {}   ## RunRecords after the last finished run (summary / pause)
var record_news: Array = []
var _stats_label: Label
var _combo_label: Label
var _style_label: Label
var _first_btn: Button
var _arena_button: Button
var _network_session := false
var _return_focus: Button
var _ending := false
var _pause_box: Control
var _theme := UiStyle.make_theme()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_wire_sfx)
	var net := get_node_or_null("/root/Net")
	_network_session = net != null and net.active
	hud = Hud.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	feed = SkillshotFeed.new()
	add_child(feed)
	combo = ComboWindow.new()
	add_child(combo)
	bounty = BountyDirector.new()
	add_child(bounty)
	stats = RunStats.new()
	add_child(stats)
	var arena := get_parent() as EnemyArena
	stats.begin(arena.room_number if arena != null else 1)
	if _network_session or arena != null or get_tree().get_meta(&"training_mode", false):
		stats.data["ranked"] = false
	kill_feed = KillFeed.new()
	add_child(kill_feed)
	feedback = (load("res://game/ui/hud_feedback.gd") as GDScript).new()
	add_child(feedback)
	damage = DamageIndicator.new()
	add_child(damage)
	fps = FpsCounter.new()
	add_child(fps)
	best_watch = BestWatch.new()
	best_watch.stats = stats
	add_child(best_watch)
	hints = HintFeed.new()
	hints.run_time_source = stats
	add_child(hints)
	if hud.survival != null:
		hints.hide()
		hints.set_process(false)
		best_watch.hide()
		best_watch.set_process(false)
	Events.player_died.connect(_on_player_died)
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 10
	add_child(menu_layer)
	_build_pause()
	options = OptionsMenu.new()
	options.theme = _theme
	options.visible = false
	options.closed.connect(_show_pause)
	menu_layer.add_child(options)
	skill_list = SkillshotList.new()
	skill_list.theme = _theme
	skill_list.visible = false
	skill_list.closed.connect(_show_pause)
	menu_layer.add_child(skill_list)

## Click + hover sounds for every button that ever appears (menus build their controls lazily).
func _wire_sfx(n: Node) -> void:
	if n is BaseButton and not n.has_meta(&"sfx_wired"):
		n.set_meta(&"sfx_wired", true)
		n.pressed.connect(func() -> void: Sfx.play(&"ui_click", 0.03))
		n.mouse_entered.connect(func() -> void: Sfx.play(&"ui_hover", 0.03))

func is_menu_open() -> bool:
	return pause_panel.visible or options.visible or skill_list.visible or summary != null

func _online() -> bool:
	var net := get_node_or_null("/root/Net")
	return net != null and net.active and net.get("online") == true

func _leave_online() -> void:
	if _online():
		_network_session = true
		get_node("/root/Net").shutdown()

func _mute_local_input(muted: bool) -> void:
	var net := get_node_or_null("/root/Net")
	var local: Node = net.local_player() if net != null else get_tree().get_first_node_in_group(&"player")
	var source := InputSource.source_of(local)
	if source is NetLocalSource:
		source = source.inner
	if source is LocalInputSource:
		source.menu_open = muted

func _build_pause() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = _theme
	root.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	UiStyle.menu_shade(root)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 120)
	margin.add_theme_constant_override("margin_top", 80)
	margin.add_theme_constant_override("margin_bottom", 80)
	UiStyle.menu_surface(root, Vector2(1120, 910)).add_child(margin)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.custom_minimum_size = Vector2(520, 0)
	margin.add_child(box)
	box.add_child(UiStyle.masthead("SESSION LIVE" if _online() else "PAUSED", 62))
	_style_label = UiStyle.label("", false, 22)   # running skillshot total: shown here only
	_style_label.add_theme_color_override("font_color", UiStyle.ACCENT)
	box.add_child(_style_label)
	_stats_label = UiStyle.label("", false, 20)
	box.add_child(_stats_label)
	_combo_label = UiStyle.label("", true, 19)
	_combo_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_combo_label.custom_minimum_size = Vector2(520, 0)
	_combo_label.max_lines_visible = 3
	_combo_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(_combo_label)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 22)
	box.add_child(gap)
	var destination := "Training" if get_parent() is EnemyArena else "Arena"
	for item in [["Resume", resume], ["Skillshots", _open_skills], ["Options", _open_options], ["Restart", restart], [destination, _switch_room], ["Title", go_title], ["Quit", quit_game]]:
		if _online() and item[0] in ["Restart", destination]:
			continue
		var text := "LEAVE SESSION" if _online() and item[0] == "Title" else String(item[0]).to_upper()
		var b := UiStyle.big_button(text, item[1], 50.0)
		if item[0] == "Restart" and hud.survival != null:
			b.text = "RESTART ZOMBIE"
		if item[0] == "Title":
			box.add_child(HSeparator.new())
		box.add_child(b)
		if item[0] == "Arena":
			_arena_button = b
			_refresh_arena()
			Events.push_hall_reached.connect(_on_push_hall)
		if _first_btn == null:
			b.custom_minimum_size.y = 66
			b.add_theme_font_size_override("font_size", 36)
			_first_btn = b
	_pause_box = box
	pause_panel = root
	menu_layer.add_child(root)

func _unhandled_input(event: InputEvent) -> void:
	if _ending or summary != null or (get_tree().paused and not is_menu_open()):
		return
	var cancel := event.is_action_pressed("ui_cancel") and is_menu_open()   # pad B closes menus (B is also crouch in play)
	if not (event.is_action_pressed("pause") or cancel):
		return
	get_viewport().set_input_as_handled()
	if options.visible:
		options.request_close()
	elif skill_list.visible:
		_show_pause()
	elif pause_panel.visible:
		resume()
	else:
		open_pause()

func _show_gameplay(on: bool) -> void:
	for hud_layer in [hud, feed, combo, kill_feed, feedback, damage, hints]:
		hud_layer.visible = on and (hud_layer != hints or hud.survival == null)
	if hud.survival != null:
		bounty.visible = on
	var push := get_parent().get_node_or_null("Push") as PushRun
	if push != null:
		for layer in push.get_children():      # score meter and Push banner
			if layer is CanvasLayer:
				layer.visible = on

func _arena_available() -> bool:
	var push := get_parent().get_node_or_null("Push") as PushRun
	return (push != null and push.arena_reached) or ArenaUnlock.is_arena_unlocked()

func _on_push_hall(hall: int, _score: int) -> void:
	if hall >= ArenaUnlock.ROOMS_NEEDED and _arena_button.disabled:
		_refresh_arena()

func _refresh_arena() -> void:
	var unlocked := _arena_available()
	ArenaUnlock.apply_lock(_arena_button, unlocked, "Reach hall %d in Push to unlock Arena." % ArenaUnlock.ROOMS_NEEDED)
	_arena_button.focus_mode = Control.FOCUS_ALL if unlocked else Control.FOCUS_NONE
	if not unlocked:
		_arena_button.text = "ARENA   /   REACH HALL %02d" % ArenaUnlock.ROOMS_NEEDED

func open_pause() -> void:
	_return_focus = _first_btn
	_show_gameplay(false)
	var data := stats.data
	var push := get_parent().get_node_or_null("Push") as PushRun
	var mode := "ARENA" if get_parent() is EnemyArena else "TRAINING"
	if push != null:
		mode = push.title()
		if not push.ranked:
			mode += "   /   UNRANKED"
	_style_label.text = "%s     /     HALL %02d     /     %s" % [mode, data.room, RunStats.format_time(data.time)]
	_stats_label.text = "%d points     ·     %d m     ·     Best combo ×%d" % [data.score, roundi(data.distance), maxi(1, data.best_chain)]
	if feed.total > 0:
		_stats_label.text += "     ·     %d style" % feed.total
	var last := RunStats.last_combo(data)
	_combo_label.text = "" if last.is_empty() else "Last combo     " + RunStats.combo_text(last)
	if _arena_button != null and _arena_button.disabled:
		_refresh_arena()
	var rec := RunRecords.load_records(push.records_path()) if push != null and push.solo_progress else {}
	if int(rec.get("runs", 0)) > 0:
		if not _combo_label.text.is_empty():
			_combo_label.text += "\n"
		_combo_label.text += "Personal best     %s points  /  %s  /  hall %s" % [RunRecords.format_value("score", rec["best"]["score"]),
			RunRecords.format_value("distance", rec["best"]["distance"]), RunRecords.format_value("room", rec["best"]["room"])]
	if _online():
		var net := get_node("/root/Net")
		var session_mode := "ONLINE TRAINING"
		if net.deathmatch:
			session_mode = "1V1 DEATHMATCH"
		elif net.cooperative:
			session_mode = "ENDLESS CO-OP" if net.endless_coop else "CO-OP"
			if net.coop_game != null and net.coop_game.wave > 0:
				session_mode += "     /     WAVE %02d" % net.coop_game.wave
		_style_label.text = session_mode
		_stats_label.text = "Match continues while this menu is open."
		_combo_label.text = ""
	elif hud.survival != null and is_instance_valid(hud.survival.run):
		var run: Node = hud.survival.run
		_style_label.text = "ZOMBIE     /     ROUND %02d     /     %s" % [run.wave, RunStats.format_time(data.time)]
		_stats_label.text = "%d points available     ·     %d kills" % [run.points, run.total_kills]
		_combo_label.text = "Score    %d     ·     Personal best    %d" % [run.score, run.best_score]
	elif get_parent() is EnemyArena and get_parent().rogue != null:
		var arena_run: Node = get_parent().rogue
		_style_label.text = "ARENA     /     WAVE %02d     /     %s" % [arena_run.wave, RunStats.format_time(data.time)]
		_stats_label.text = "%d points     ·     %d kills     ·     %d goals" % [arena_run.score, arena_run.total_kills, arena_run.progress.completed]
		_combo_label.text = "Personal best    %d" % arena_run.best_score
	elif push == null and not get_parent() is EnemyArena:
		_style_label.text = "TRAINING     /     %s" % RunStats.format_time(data.time)
	_mute_local_input(true)
	get_tree().paused = not _online()
	_ML.release()
	_show_pause()

func _show_pause() -> void:
	options.visible = false
	skill_list.visible = false
	pause_panel.visible = true
	UiStyle.intro(_pause_box.get_children(), 0.0, 0.025)
	(_return_focus if is_instance_valid(_return_focus) else _first_btn).grab_focus()

func _open_skills() -> void:
	_return_focus = get_viewport().gui_get_focus_owner() as Button
	pause_panel.visible = false
	skill_list.open(stats.data.get("awards_seen", {}))

func _open_options() -> void:
	_return_focus = get_viewport().gui_get_focus_owner() as Button
	pause_panel.visible = false
	options.open()

func resume() -> void:
	_mute_local_input(false)
	_show_gameplay(true)
	pause_panel.visible = false
	options.visible = false
	skill_list.visible = false
	get_tree().paused = false
	_ML.capture()

## Only solo Push can set personal bests. Practice still counts toward the skillshot codex.
func finish_run() -> void:
	if bool(stats.data.get("recorded", false)):
		return
	stats.data["recorded"] = true
	if _network_session or _online():
		return
	records = RunRecords.load_records()
	var daily := DailySeed.active(get_tree())
	var run := stats.data.duplicate()
	var push := get_parent().get_node_or_null("Push") as PushRun
	var eligible := push != null and push.solo_progress
	var own_path := push.records_path() if eligible else RunRecords.PATH
	var ranked: bool = eligible and push.ranked
	run["ranked"] = ranked and own_path == RunRecords.PATH
	if not eligible or push.mode == &"roaming":
		run.erase("room")          # Arena opens through halls, not through the open world
	run["date"] = Time.get_datetime_string_from_system(false, true)
	if not daily.is_empty():
		run["daily"] = str(daily["key"])
		stats.data["daily_key"] = str(daily["key"])
	record_news = RunRecords.merge_run(records, run, (stats.data.get("awards_seen", {}) as Dictionary).keys())
	if RunRecords.save_records(records) != OK:
		push_warning("RunRecords: could not save " + RunRecords.PATH)
	if own_path == RunRecords.PATH:
		return
	# Push and Roaming keep their own bests, ranks and Daily bests. The summary shows those beside the shared codex.
	var codex: Dictionary = records["codex"]
	var own := RunRecords.load_records(own_path)
	run["ranked"] = ranked
	run["room"] = stats.data["room"]
	record_news = RunRecords.merge_run(own, run)
	if RunRecords.save_records(own, own_path) != OK:
		push_warning("RunRecords: could not save " + own_path)
	records = own
	records["codex"] = codex

func restart() -> void:
	_leave_online()
	finish_run()
	stats.reset_run()
	if ArenaRun.active(get_tree()):
		ArenaRun.begin(get_tree(), randi())
	resume()
	if LOADING.go(get_tree(), get_tree().current_scene.scene_file_path, "restart") != OK:
		open_pause()

func _switch_room() -> void:
	var training := get_parent() is EnemyArena
	if _network_session or (not training and not _arena_available()):
		return
	_leave_online()
	finish_run()
	stats.reset_run()
	DailySeed.clear(get_tree())
	var path := "res://game/main.tscn" if training else "res://game/world/enemy_arena.tscn"
	if training:
		ArenaRun.end(get_tree())
		get_tree().set_meta(&"training_mode", true)
	else:
		ArenaRun.begin(get_tree(), randi())
		if get_tree().has_meta(&"training_mode"):
			get_tree().remove_meta(&"training_mode")
	resume()
	if LOADING.go(get_tree(), path) != OK:
		push_error("Cannot load " + path)
		open_pause()

func quit_game() -> void:
	_leave_online()
	get_node("/root/AudioDirector").quit_game()

const TITLE_SCENE := "res://game/ui/title_screen.tscn"

func go_title() -> void:
	_leave_online()
	finish_run()
	stats.reset_run()
	DailySeed.clear(get_tree())
	ArenaRun.end(get_tree())
	if get_tree().has_meta(&"training_mode"):
		get_tree().remove_meta(&"training_mode")
	resume()
	if LOADING.go(get_tree(), TITLE_SCENE) != OK:
		push_error("Cannot load " + TITLE_SCENE)

## Death: opt out of the gameplay auto-restart (we restart from the summary), wait a beat, then show the run summary.
func _on_player_died() -> void:
	_leave_online()
	_ending = true
	var ps := get_tree().get_nodes_in_group(&"player")
	if not ps.is_empty() and ps[0].get("health") != null:
		ps[0].health.auto_restart = false
	await get_tree().create_timer(1.1, true).timeout
	if is_inside_tree():
		show_summary()

func show_summary() -> void:
	if summary != null:
		return
	pause_panel.visible = false
	options.visible = false
	skill_list.hide()
	_show_gameplay(false)
	var run: Node = get_parent().rogue if get_parent() is EnemyArena else null
	finish_run()
	if run != null and run.survival:
		summary = preload("res://game/ui/survival_summary.gd").new()
		summary.theme = _theme
		summary.setup_survival(run, stats.data.time)
	elif run != null:
		summary = load("res://game/ui/arena_summary.gd").new()
		summary.theme = _theme
		summary.setup_arena(run, stats.data.time)
	else:
		summary = SummaryScreen.new()
		summary.theme = _theme
		summary.setup(stats.data, records if get_parent().has_node("Push") else {}, record_news)
	summary.restart_pressed.connect(restart)
	summary.title_pressed.connect(go_title)
	menu_layer.add_child(summary)
	get_tree().paused = true
	_ML.release()
