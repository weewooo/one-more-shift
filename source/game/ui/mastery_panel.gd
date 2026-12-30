extends Control
## Solo milestones are derived from the same saved counters the bench validates.
signal closed

const Progress := preload("res://game/progress/attachment_progress.gd")
const Mods := preload("res://game/weapons/attachment_catalog.gd")
const U := preload("res://game/ui/ui_style.gd")
var sheet := PanelContainer.new()
var back: Button

func _init() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(U.INK, 0.88)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sheet.custom_minimum_size = Vector2(1140, 620)
	sheet.add_theme_stylebox_override("panel", U.box(U.PANEL, U.EDGE, 1, 3, 28))
	add_child(sheet)
	resized.connect(_fit)

func _fit() -> void:
	sheet.reset_size()
	var factor := minf(size.x / sheet.size.x, size.y / sheet.size.y)
	sheet.scale = Vector2.ONE * minf(factor * 0.94, 1.65)
	sheet.position = (size - sheet.size * sheet.scale) * 0.5

func open() -> void:
	var cfg := Progress._read()
	for child in sheet.get_children():
		child.free()
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	sheet.add_child(body)
	var header := U.masthead("PROGRESSION", 42)
	body.add_child(header)
	var hint := U.label("Push, Daily Push and Arena   /   Weapon kills unlock parts for your loadout.", true, 19)
	if not cfg:
		hint.text = "Progress unavailable. Your save was left untouched."
	hint.size_flags_vertical = SIZE_SHRINK_CENTER
	header.add_child(hint)
	body.add_child(HSeparator.new())
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 28)
	body.add_child(columns)
	var weapons := VBoxContainer.new()
	weapons.size_flags_horizontal = SIZE_EXPAND_FILL
	weapons.add_theme_constant_override("separation", 9)
	columns.add_child(weapons)
	columns.add_child(VSeparator.new())
	var awards := VBoxContainer.new()
	awards.custom_minimum_size.x = 354
	awards.add_theme_constant_override("separation", 8)
	columns.add_child(awards)
	var row := HBoxContainer.new()
	weapons.add_child(row)
	var title := U.heading("WEAPON", 20, U.TEXT_DIM)
	title.custom_minimum_size.x = 178
	row.add_child(title)
	for part in Mods.MASTERY:
		var col := U.heading(Mods.info(part).name.to_upper(), 19, U.TEXT_DIM)
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(col)
	for weapon in Mods.WEAPONS:
		row = HBoxContainer.new()
		row.size_flags_vertical = SIZE_EXPAND_FILL
		weapons.add_child(row)
		title = U.heading(LoadoutPanel.model_name(weapon), 23, U.TEXT)
		title.custom_minimum_size.x = 178
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(title)
		var kills := Progress.mastery(cfg, weapon)
		for part in Mods.MASTERY:
			var goal: int = Mods.MASTERY[part]
			var earned := kills >= goal
			var cell := U.heading("UNLOCKED" if earned else "%d / %d" % [kills, goal], 19, U.VITAL if earned else U.TEXT_DIM)
			cell.size_flags_horizontal = SIZE_EXPAND_FILL
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cell.add_theme_stylebox_override("normal", U.box(Color(U.VITAL, 0.10) if earned else U.PANEL_LIGHT, Color.TRANSPARENT, 0, 2, 4))
			row.add_child(cell)
	awards.add_child(U.heading("ACHIEVEMENTS", 20))
	for key in Progress.ACHIEVEMENTS:
		var task: Array = Progress.ACHIEVEMENTS[key]
		var n := Progress.achievement(cfg, key)
		var goal: int = task[2]
		var block := VBoxContainer.new()
		block.size_flags_vertical = SIZE_EXPAND_FILL
		awards.add_child(block)
		row = HBoxContainer.new()
		block.add_child(row)
		title = U.heading(task[0], 24, U.TEXT)
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(title)
		row.add_child(U.heading("EARNED" if n >= goal else "%d / %d" % [n, goal], 20, U.VITAL if n >= goal else U.TEXT_DIM))
		block.add_child(U.label(task[1], true, 18))
		var bar := ProgressBar.new()
		bar.max_value = goal
		bar.value = n
		bar.show_percentage = false
		bar.custom_minimum_size.y = 4
		bar.add_theme_stylebox_override("background", U.box(U.EDGE, Color.TRANSPARENT, 0, 0, 0))
		bar.add_theme_stylebox_override("fill", U.box(U.VITAL if n >= goal else U.ACCENT, Color.TRANSPARENT, 0, 0, 0))
		block.add_child(bar)
	body.add_child(HSeparator.new())
	back = U.big_button("BACK", request_close, 48)
	back.custom_minimum_size.x = 180
	back.size_flags_horizontal = SIZE_SHRINK_BEGIN
	body.add_child(back)
	show()
	_fit()
	_fit.call_deferred()
	back.grab_focus.call_deferred()
	U.arrive(self)

func request_close() -> void:
	hide()
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		request_close()
