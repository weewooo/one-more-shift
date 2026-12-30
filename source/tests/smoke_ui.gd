extends Node
const _ML := preload("res://game/core/mouse_lock.gd")
## UI smoke (headless or GUI): godot --path . res://tests/smoke_ui.tscn [-- --shots]
## Pause/resume, options build, risky-change revert. Saves screenshots to user://ui_*.png with --shots (GUI only).

var fails: Array = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(3)

func _shot(name: String) -> void:
	if "--shots" in OS.get_cmdline_user_args() and not DisplayApplier.headless():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://ui_%s.png" % name)

func _ready() -> void:
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _frames(20)
	var ui := main.get_node("UI") as UiRoot
	var hl := DisplayApplier.headless()   ## headless has no real mouse mode
	_check(hl or _ML.is_captured(), "mouse not captured in game")
	var rev: Resource = load("res://game/data/weapons/revolver.tres")
	Events.weapon_changed.emit(rev)
	Events.ammo_changed.emit(6, 36)
	await _frames(40)
	await _shot("hud")
	if not DisplayApplier.headless():
		print("viewport ", get_viewport().get_visible_rect().size, " effective: ", DisplayApplier.effective_report())
	# low health + low ammo state, and a second weapon in the other slot
	var other := WeaponDef.new()
	other.display_name = "Carbine"
	Events.weapon_changed.emit(other)
	Events.weapon_changed.emit(rev)
	Events.health_changed.emit(22.0, 100.0)
	Events.ammo_changed.emit(1, 18)
	await _frames(60)
	_check(ui.hud.hp_shown < 40.0, "health bar did not drain smoothly toward target")
	await _shot("hud_low")
	Events.health_changed.emit(100.0, 100.0)
	Events.ammo_changed.emit(6, 36)
	await _frames(60)
	Events.health_changed.emit(63.0, 100.0)
	Events.ammo_changed.emit(4, 18)
	await _press("pause")
	_check(get_tree().paused, "not paused after Esc")
	_check(hl or not _ML.is_captured(), "mouse not visible in pause")
	_check(ui.pause_panel.visible, "pause panel hidden")
	await _shot("pause")
	ui._open_options()
	await _frames(3)
	_check(ui.options.visible, "options not visible")
	_check(ui.options._tabs.size() == 5 and ui.options.rows.has(&"difficulty"), "groups or difficulty missing")
	await _shot("options_game")
	ui.options.show_group("Picture")
	await _frames(2)
	await _shot("options_picture")
	# risky change then revert
	var before: int = GameSettings.get_value(&"window_mode")
	ui.options._risky(&"window_mode", 1 if before != 1 else 0)
	_check(ui.options._confirm.visible, "confirm dialog missing")
	ui.options._revert_display()
	_check(GameSettings.get_value(&"window_mode") == before, "risky change not reverted")
	# confirm countdown: no answer within the timeout reverts
	ui.options._risky(&"window_mode", 1 if before != 1 else 0)
	ui.options.tick(OptionsMenu.REVERT_SECONDS + 0.1)
	_check(not ui.options._confirm.visible and GameSettings.get_value(&"window_mode") == before, "confirm timeout did not revert")
	# keep path persists
	ui.options._risky(&"window_mode", before)
	ui.options._keep_display()
	_check(not ui.options._confirm.visible, "keep did not close the confirm")
	_check(ui.options.preview != null and ui.options.preview.shape_lists().size() == 2, "crosshair preview missing")
	ui.options.request_close()
	_check(ui.pause_panel.visible, "pause panel not shown after options close")
	ui._open_loadout()
	await _frames(3)
	_check(ui.loadout.visible and not ui.pause_panel.visible and ui.is_menu_open(), "loadout did not open from pause")
	await _press("ui_cancel")
	_check(not ui.loadout.visible and ui.pause_panel.visible and get_tree().paused, "Esc did not go back from the loadout to pause")
	ui.resume()
	_check(not get_tree().paused and (hl or _ML.is_captured()), "resume failed")
	await _press("pause")
	await _press("pause")
	_check(not get_tree().paused, "Esc twice should resume")
	# death summary: stats, combo, restart and title buttons
	Events.skillshot.emit({"name": "Headshot", "points": 100, "total": 100})
	Events.skillshot.emit({"name": "Barrel", "points": 250, "chain": 2, "total": 350})
	ui.stats.data["time"] = 75.0
	ui.stats.data["distance"] = 321.0
	Events.player_died.emit()
	var after: float = preload("res://game/fx/juice.gd").result_after()          # first the stop moment, then the report
	_check(after < 2.5, "the summary comes only after %.1f s" % after)
	await get_tree().create_timer(after + 0.3, true).timeout
	_check(ui.summary != null and ui.summary.visible, "summary not shown after death")
	_check(ui.summary != null and ui.summary.restart_button != null and ui.summary.title_button != null, "summary buttons missing")
	_check(ui.stats.data["best_chain"] == 2 and RunStats.rows(ui.stats.data)[0][1] == "1:15", "run stats wrong")
	await _shot("summary")
	if fails.is_empty():
		print("UI SMOKE PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("UI SMOKE FAIL: ", m)
		get_node("/root/AudioDirector").quit_game(1)