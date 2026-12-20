extends SummaryScreen
## Keep the normal restart and title flow. Survival records are kept by ArenaRun.
func setup_survival(run: Node, duration: float) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	process_mode = PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(UiStyle.INK, 0.83)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UiStyle.menu_surface(self, Vector2(1100, 700)).add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 960
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 1, 0, 34))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	panel.add_child(column)
	var heading := UiStyle.masthead("ZOMBIE   /   RUN OVER", 30, UiStyle.DANGER)
	var time := UiStyle.heading(RunStats.format_time(duration), 28, UiStyle.TEXT_DIM)
	time.size_flags_horizontal = SIZE_EXPAND_FILL
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_child(time)
	column.add_child(heading)
	var rounds := HBoxContainer.new()
	column.add_child(rounds)
	rounds.add_child(_stat("ROUND REACHED", run.wave, run.best_wave))
	rounds.add_child(_stat("SCORE", run.score, run.best_score))
	column.add_child(HSeparator.new())
	var results := HBoxContainer.new()
	column.add_child(results)
	for row in [["KILLS", run.total_kills], ["HEADSHOTS", run.headshots], ["ASSISTS", run.assists], ["PERKS", run.mods.taken.size()]]:
		results.add_child(_stat(row[0], row[1]))
	column.add_child(HSeparator.new())
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 20)
	column.add_child(actions)
	restart_button = _button("Restart Zombie", func() -> void: restart_pressed.emit())
	title_button = _button("Main menu", func() -> void: title_pressed.emit())
	UiStyle.primary(restart_button)
	actions.add_child(restart_button)
	actions.add_child(title_button)
	restart_button.grab_focus.call_deferred()

func _stat(title: String, value: int, record := -1) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_child(UiStyle.heading(title, 23, UiStyle.TEXT_DIM))
	box.add_child(UiStyle.heading(str(value), 86 if record >= 0 else 44, UiStyle.TEXT))
	if record >= 0:
		box.add_child(UiStyle.heading("PERSONAL BEST    %d" % record, 22))
	return box
