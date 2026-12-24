class_name WageLine
extends HBoxContainer
## What a run paid and what comes next, one line at the end of every mode:
## [card] +412 WAGES   3 100 to spend          NEXT   RIDGEBACK .45: 340 TO GO   or 18 / 25  Kill 25 enemies with headshots

const HEIGHT := 64.0

## Above the buttons of any summary.
static func attach(summary: SummaryScreen, payout: RunPayout) -> void:
	var row := summary.restart_button.get_parent()
	var box := row.get_parent()
	var line := WageLine.new()
	line._fill(payout)
	box.add_child(line)
	box.move_child(line, row.get_index())
	var rule := HSeparator.new()
	box.add_child(rule)
	box.move_child(rule, row.get_index())

## The same line as a plate at the lower edge, for online matches.
static func card(payout: RunPayout) -> Control:
	var plate := PanelContainer.new()
	plate.theme = UiStyle.make_theme()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 1, 3, 18))
	plate.custom_minimum_size.x = 1040
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	plate.offset_bottom = -150
	plate.offset_top = -150
	var line := WageLine.new()
	line._fill(payout)
	plate.add_child(line)
	return plate

func _fill(payout: RunPayout) -> void:
	var shop := UnlockShop.new(payout.path)
	add_theme_constant_override("separation", 14)
	custom_minimum_size.y = HEIGHT
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(40, HEIGHT)
	icon.draw.connect(func() -> void: UnlockShop.draw_icon(icon, Rect2(Vector2(0, 6), icon.size - Vector2(0, 12)), UiStyle.ACCENT))
	add_child(icon)
	var paid := VBoxContainer.new()
	paid.alignment = BoxContainer.ALIGNMENT_CENTER
	paid.add_theme_constant_override("separation", -4)
	add_child(paid)
	paid.add_child(UiStyle.heading("+%s %s" % [UnlockShop.amount(payout.gained), UnlockShop.NAME], 34))
	var total := "%s to spend" % UnlockShop.amount(shop.balance())
	for task: Dictionary in payout.tasks_done:
		total += "   ·   daily task +%d" % int(task.points)
	paid.add_child(UiStyle.label(total, true, 18))
	var goal := VBoxContainer.new()
	goal.size_flags_horizontal = SIZE_EXPAND_FILL
	goal.alignment = BoxContainer.ALIGNMENT_CENTER
	goal.add_theme_constant_override("separation", -2)
	add_child(goal)
	var text := texts(shop, payout.unlocked)
	for i in text.size():
		if text[i].is_empty():
			continue
		var l := UiStyle.heading(text[i], 26, UiStyle.TEXT) if i == 0 else UiStyle.label(text[i], true, 18)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		goal.add_child(l)
	shop.clear_notice()

## Headline and small line on the right side: what this run unlocked, otherwise the next gun or skin.
static func texts(shop: UnlockShop, unlocked: Array) -> Array[String]:
	var note := shop.notice()
	if not note.is_empty():
		return ["UNLOCK SAVE", note]
	if not unlocked.is_empty():
		var names := unlocked.map(func(id: String) -> String: return str(UnlockCatalog.item(id).title).to_upper())
		return ["UNLOCKED   " + ",  ".join(names), "Challenge done. It waits in the loadout."]
	var next := shop.next()
	if next.is_empty():
		return ["EVERYTHING UNLOCKED", ""]
	var small := "or %d / %d   %s" % [next.current, next.goal, next.task] if next.goal > 0 else ""
	if next.missing == 0:
		return ["%s: READY TO UNLOCK" % str(next.title).to_upper(), "Hold UNLOCK in the loadout."]
	return ["%s: %s TO GO" % [str(next.title).to_upper(), UnlockShop.amount(next.missing)], small]
