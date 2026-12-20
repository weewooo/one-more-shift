class_name ArenaUpgrade
extends CanvasLayer
const _ML := preload("res://game/core/mouse_lock.gd")
## Arena upgrade pick: 3 cards, mouse + keyboard/gamepad focus. Shows on Events.mode_upgrade_offer, pauses the tree
## (same path as the menus: get_tree().paused, this layer runs ALWAYS) and answers with Events.mode_upgrade_picked(id).

var _root: Control
var _box: HBoxContainer
var _buttons: Array[Button] = []
var _ids: Array[StringName] = []
var _result: Label
var _resource_line: Label
var _prev_captured := true

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.theme = UiStyle.make_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(UiStyle.INK, 0.76)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiStyle.menu_surface(_root, Vector2(1140, 640)).add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 24)
	center.add_child(column)
	_result = UiStyle.heading("", 28, UiStyle.VITAL)
	column.add_child(_result)
	column.add_child(UiStyle.masthead("CHOOSE AN UPGRADE", 44))
	_resource_line = UiStyle.label("", true, 21)
	column.add_child(_resource_line)
	_box = HBoxContainer.new()
	_box.add_theme_constant_override("separation", 20)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_box)
	_events().mode_upgrade_offer.connect(show_offer)

func is_open() -> bool:
	return _root != null and _root.visible

func show_offer(options: Array) -> void:
	var run := get_parent().get_node_or_null("ArenaRun") as ArenaRun
	_result.visible = run != null
	_resource_line.visible = run != null
	if run != null:
		var result := "GOAL COMPLETE" if run.progress.goal_met() else "GOAL MISSED"
		_result.text = "WAVE %02d CLEARED   /   +%d PTS   /   %s" % [run.wave, run.progress.wave_score, result]
		var health: Damageable = run._player.health.damageable
		_resource_line.text = "%d / %d HP     ·     %d ROUNDS     ·     %d TOTAL PTS" % [ceili(health.health), ceili(health.max_health), run._player.weapon_holder.total_ammo(), run.score]
		if not run._notice.is_empty():
			_resource_line.text += "     ·     " + run._notice
	for c in _box.get_children():
		c.queue_free()
	_buttons.clear()
	_ids.clear()
	for o in options:
		var b := Button.new()
		b.custom_minimum_size = Vector2(332, 244)
		b.text = "%02d    %s\n\n%s" % [_buttons.size() + 1, str(o["name"]).to_upper(), o["desc"]]
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 1, 2, 20))
		b.add_theme_stylebox_override("focus", UiStyle.box(Color(UiStyle.ACCENT, 0.08), UiStyle.ACCENT, 3, 2, 20))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.focus_mode = Control.FOCUS_ALL
		var id: StringName = o["id"]
		b.pressed.connect(func() -> void: _pick(id))
		_box.add_child(b)
		_buttons.append(b)
		_ids.append(id)
	_prev_captured = _ML.is_captured()
	_ML.release()
	_root.visible = true
	get_tree().paused = true
	if not _buttons.is_empty():
		_buttons[0].grab_focus.call_deferred()

func _unhandled_input(event: InputEvent) -> void:
	if not is_open():
		return
	# digits 1..3 as shortcuts; everything else is swallowed so the pause menu does not open on top
	if event is InputEventKey and event.pressed and not event.echo:
		var i: int = event.keycode - KEY_1
		if i >= 0 and i < _ids.size():
			_pick(_ids[i])
	get_viewport().set_input_as_handled()

func _pick(id: StringName) -> void:
	if not is_open():
		return
	_root.visible = false
	if _prev_captured:
		_ML.capture()
	else:
		_ML.release()
	get_tree().paused = false
	_events().mode_upgrade_picked.emit(id)

func _events() -> Node:
	return get_node("/root/Events")
