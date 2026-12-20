extends HBoxContainer
## Save commits the staged weapons, sights and fittings. Switching recalls the saved setup.
signal committed
signal feedback(message: String)

var picker := OptionButton.new()
var title := LineEdit.new()
var actions := {}
var pending := ""

func _init() -> void:
	add_theme_constant_override("separation", 6)
	var label := UiStyle.heading("PROFILE", 20)
	label.size_flags_vertical = SIZE_SHRINK_CENTER
	add_child(label)
	picker.fit_to_longest_item = false
	picker.clip_text = true
	picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	picker.custom_minimum_size.x = 158
	picker.size_flags_horizontal = SIZE_EXPAND_FILL
	picker.tooltip_text = "Switch profile and discard unsaved changes"
	picker.item_selected.connect(_select)
	add_child(picker)
	title.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.INK, UiStyle.EDGE, 1, 2, 6))
	title.placeholder_text = "New name"
	title.max_length = Loadout.NAME_LIMIT
	title.custom_minimum_size.x = 140
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.text_changed.connect(func(_value: String) -> void: _cancel())
	add_child(title)
	for action in ["New", "Duplicate", "Rename", "Save", "Defaults", "Delete"]:
		var button := Button.new()
		button.text = action
		button.pressed.connect(_press.bind(action))
		button.focus_exited.connect(_cancel)
		actions[action] = button
		add_child(button)
	actions.New.tooltip_text = "Create a default profile with the new name"
	actions.Duplicate.tooltip_text = "Copy the current setup under the new name"
	actions.Rename.tooltip_text = "Save this setup under the new name"
	actions.Defaults.tooltip_text = "Reset weapons, optics and attachments for this profile"

func refresh() -> void:
	_cancel()
	picker.clear()
	var names := Loadout.profile_names()
	for entry in names:
		picker.add_item(entry)
	picker.select(names.find(Loadout.active_profile()))
	picker.tooltip_text = Loadout.active_profile() + "  ·  Save before switching to keep changes."
	actions.Delete.disabled = names.size() <= 1
	title.clear()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed("ui_cancel"):
		return
	if title.has_focus() or not pending.is_empty():
		get_viewport().set_input_as_handled()
		_cancel()
		title.clear()
		picker.grab_focus()
		feedback.emit("Cancelled")

func _cancel() -> void:
	if not pending.is_empty():
		actions[pending].text = pending
		pending = ""

func _select(index: int) -> void:
	_finish(Loadout.select_profile(picker.get_item_text(index)))

func _press(action: String) -> void:
	var value := title.text.strip_edges()
	if action in ["New", "Duplicate", "Rename"]:
		if not Loadout.valid_name(value, Loadout.active_profile() if action == "Rename" else ""):
			feedback.emit("Enter a unique profile name.")
			if is_inside_tree():
				title.grab_focus()
			return
	if action in ["Delete", "Defaults"] and pending != action:
		_cancel()
		pending = action
		actions[action].text = "Confirm"
		feedback.emit("Press Confirm to %s this profile." % ("delete" if action == "Delete" else "reset"))
		return
	match action:
		"New", "Duplicate": _finish(Loadout.create_profile(value, action == "Duplicate"))
		"Rename": _finish(Loadout.rename_profile(value))
		"Save": _finish(Loadout.save())
		"Defaults": _finish(Loadout.restore_defaults())
		"Delete": _finish(Loadout.delete_profile())

func _finish(success: bool) -> void:
	refresh()
	if success:
		committed.emit()
		feedback.emit("Profile saved")
	else:
		feedback.emit("Could not save this profile.")
