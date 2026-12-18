extends Node
## GUI screenshots of the options pages, pause, summary and title into docs/reports/qa-shots/ui_*.png.
## Run silent: godot --path . res://tests/shot_ui.tscn --audio-driver Dummy --resolution 2560x1440

const OUT := "res://docs/reports/qa-shots/"

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(name: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + "ui_%s.png" % name))

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var title := (load("res://game/ui/title_screen.tscn") as PackedScene).instantiate()
	add_child(title)
	await _frames(40)
	await _shot("title")
	title.queue_free()
	await _frames(3)
	var arena: Node = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate()
	arena.spawn_on_start = false
	add_child(arena)
	await _frames(20)
	var ui := arena.get_node("UI") as UiRoot
	Events.skillshot.emit({"name": "Headshot", "points": 100, "total": 100})
	Events.skillshot.emit({"name": "Barrel Blast", "points": 250, "chain": 2, "total": 350, "ammo": 2})
	ui.stats.data["time"] = 75.0
	ui.stats.data["distance"] = 321.0
	ui.hints.show_hint(HintFeed.KICK)
	await _frames(20)
	await _shot("hint")
	ui.open_pause()
	await _frames(3)
	await _shot("pause")
	ui._open_options()
	var tabs: TabContainer = ui.options._tabs
	for i in tabs.get_tab_count():
		tabs.current_tab = i
		await _frames(3)
		await _shot("options_%d_%s" % [i, tabs.get_child(i).name.to_lower().replace(" ", "_")])
	ui.options.request_close()
	ui.show_summary()
	await _frames(5)
	await _shot("summary")
	print("UI SHOTS DONE")
	get_tree().quit(0)
