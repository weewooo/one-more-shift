extends SceneTree
## Silent GUI capture via tools/bg.ps1 --resolution 1280x720 -s res://tests/qa_loadout_preview.gd -- <tag>
## Writes docs/reports/ART-02/ui_<what>_<tag>.jpg (loadout per weapon, options tabs, skillshot list, credits).

var _tag := "720p"

func _init() -> void:
	for a in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if a in ["720p", "1440p"]:
			_tag = a
	if OS.get_environment("QA_TAG") != "":
		_tag = OS.get_environment("QA_TAG")
	_run.call_deferred()

func _shot(name: String) -> void:
	for frame in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://docs/reports/ART-02/ui_%s_%s.jpg" % [name, _tag]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/reports/ART-02"))
	if root.get_texture().get_image().save_jpg(ProjectSettings.globalize_path(path), 0.88) != OK:
		printerr("save failed ", path)

func _run() -> void:
	Loadout.reset(false)
	var title := (load("res://game/ui/title_screen.gd") as GDScript).new() as Node
	root.add_child(title)
	await create_timer(1.0).timeout
	if _tag in ["720p", "gp2"]:
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(960, 540) if _tag == "gp2" else Vector2i(1280, 720)
		await create_timer(0.5).timeout
	var panel := title.get("loadout_panel") as Control
	panel.open()
	await create_timer(0.5).timeout
	for id in Loadout.available():
		panel.toggle(id)
		if id == &"ar":
			panel.cycle_optic(id)
		await create_timer(0.3).timeout
		await _shot("loadout_" + String(id))
	panel.visible = false
	var opts := title.get("options") as Control
	title.call("open_options")
	await create_timer(0.3).timeout
	var tc := opts.find_children("*", "TabContainer", true, false)[0] as TabContainer
	for i in tc.get_tab_count():
		tc.current_tab = i
		await create_timer(0.2).timeout
		await _shot("options_%d" % i)
	tc.current_tab = tc.get_tab_count() - 1
	opts.open_credits()
	await create_timer(0.3).timeout
	await _shot("credits")
	opts.visible = false
	var sl := (load("res://game/ui/skillshot_list.gd") as GDScript).new() as Control
	sl.theme = title.get("_theme")
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	layer.add_child(sl)
	sl.open({"skeet": 2, "dome_shot": 3})
	await create_timer(0.3).timeout
	await _shot("skillshots")
	quit()
