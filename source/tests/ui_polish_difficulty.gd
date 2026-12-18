extends Node
## Isolated profile or temporary settings path only.
var fails: Array[String] = []

func _ready() -> void:
	var old_path: String = GameSettings.path
	GameSettings.path = "user://__ui_difficulty_test.cfg"
	var menu := OptionsMenu.new()
	add_child(menu)
	menu.open()
	menu._tabs.current_tab = 6
	await get_tree().process_frame
	var p := menu.find_child("DifficultyPreset", true, false) as OptionButton
	p.item_selected.emit(2)
	await get_tree().process_frame
	p = menu.find_child("DifficultyPreset", true, false) as OptionButton
	var sliders := menu._tabs.get_current_tab_control().find_children("*", "HSlider", true, false)
	if p.selected != 2 or sliders.size() != 7 or not p.has_focus():
		fails.append("preset did not rebuild the page with seven controls and restore focus")
	sliders[0].value = 0.65
	if p.selected != 3 or GameSettings.difficulty_preset() != 3:
		fails.append("manual tuning needs to select Custom")
	menu.request_close()
	GameSettings.reset_category(&"difficulty", false)
	if not GameSettings.load_settings() or GameSettings.difficulty_preset() != 3:
		fails.append("custom difficulty not saved when leaving options")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	GameSettings.path = old_path
	var summary := SummaryScreen.new()
	var result := RunStats.new_data()
	result["push"] = {"ranked": false, "all_rank": 1, "new_best": true}
	summary.setup(result, RunRecords.new_records(), ["score"])
	add_child(summary)
	await get_tree().process_frame
	var labels := summary.find_children("*", "Label", true, false)
	var found := false
	for l in labels:
		if l.text.contains("UNRANKED"):
			found = true
		if l.text.contains("NEW BEST") or l.text.contains("#1"):
			fails.append("unranked run displayed a record")
	if not found:
		fails.append("unranked run label missing")
	print("UI DIFFICULTY PASSED" if fails.is_empty() else "UI DIFFICULTY FAIL %s" % [fails])
	get_tree().quit(int(not fails.is_empty()))