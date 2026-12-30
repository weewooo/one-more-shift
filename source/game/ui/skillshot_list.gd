class_name SkillshotList
extends Control
## Pause-menu skillshot list (MISSING G "Pause mit Kombo-Liste"): every named award with its points, a short how-to and
## whether it was earned this run / ever (RunRecords codex). Earned ones are bright, unknown ones dim. Built in code.

signal closed

const HOW := {
	&"dome_shot": "Land a fatal headshot.",
	&"skeet": "Headshot an airborne enemy.",
	&"wall_dancer": "Shoot or kick an enemy while wallrunning.",
	&"tether_kill": "Shoot or kick an enemy while swinging.",
	&"low_rider": "Shoot or kick an enemy during a slide.",
	&"reel_and_deal": "Hook an enemy and shoot them in midair.",
	&"spike_rack": "Catch an enemy on the spike rack.",
	&"spike_dinner": "Kick an enemy onto spikes.",
	&"pin_finish": "Pull an enemy close and kick them onto spikes.",
	&"scrap_feed": "Feed an enemy into the rollers.",
	&"scrap_finish": "Pull an enemy close and kick them into the rollers.",
	&"press_finish": "Pull an enemy close and kick them under the press.",
	&"brick_hello": "Kick an enemy into a wall.",
	&"fireworks": "Kill an enemy with an explosion.",
	&"chain_reaction": "Chain two explosive kills within 0.6 seconds.",
	&"slide_tackle": "Finish an enemy with a slide kick.",
	&"two_fer": "Get two kills within 1.5 seconds.",
	&"final_word": "Use the last round in the magazine.",
	&"far_sight": "Land a revolver headshot from over 35 m.",
	&"zenith": "Strike while mantling or at the peak of a double jump.",
	&"domino": "Launch one enemy into another.",
	&"special_delivery": "Kick a red barrel into a group. A hard impact sets it off.",
	&"window_shopping": "Send an enemy through glass.",
	&"hung_out_to_dry": "Impale an enemy on a crane hook.",
	&"pane_crasher": "Get a kill while jumping through glass.",
	&"shard_aftermath": "Get a kill just after breaking glass.",
	&"short_circuit": "Send an enemy into an electrical hazard.",
	&"line_check": "Hit an enemy with a live wire.",
	&"ground_fault": "Pull an enemy close and kick them into electricity.",
	&"cross_breeze": "Send an enemy into a spinning fan.",
	&"air_mail": "Pull an enemy close and kick them into a fan.",
	&"flat_pack": "Crush an enemy in a press.",
	&"clockwork": "Time the hit as the press closes.",
	&"gravity_check": "Knock an enemy over a ledge.",
	&"shove_off": "Kick an enemy over a ledge.",
	&"corkboard": "Pull an enemy onto spikes with the hook.",
	&"bank_shot": "Use a flying prop to knock an enemy into a hazard.",
	&"pull_and_punt": "Hook an enemy and finish them with a kick.",
	&"drop_kick": "Kick an enemy while airborne.",
	&"pendulum": "Land a kick while swinging from your hook.",
	&"live_wire": "Kick an enemy into an electrical hazard.",
	&"meat_grinder": "Kick an enemy straight into a fan without pulling them first.",
	&"yard_sale": "Kill an enemy with a flying prop.",
	&"hat_trick": "Get three kills within 2.5 seconds.",
	&"point_blank": "Shoot an enemy from under 2.5 m away.",
	&"second_wind": "Get a direct kill while your health is below 30%.",
	&"bounty_hunter": "Take out the marked bounty target.",
	&"stampede": "Finish an enemy with a charged kick.",
}

const GROUPS := ["Environment", "Hook and Kick", "Movement", "Shooting"]
const MOVE_TAGS := ["wallrun", "grapple", "slide", "airborne", "apex", "mantle", "glass_jump", "glass_breach"]
const HOOK_TAGS := ["lash", "kick", "slide_kick", "barrel_kick", "overdrive", "dummy_collision", "prop_impact"]

var _rows: VBoxContainer
var _head: Label
var _search: LineEdit
var _scroll: ScrollContainer
var _mode := 0                   ## 0 all, 1 found, 2 locked
var _list: Array = []
var _mode_buttons: Array[Button] = []

## Pure: group name of a def.
static func category(d: SkillshotDef) -> String:
	var tags: Array = []
	tags.append_array(d.tags_all)
	tags.append_array(d.tags_any)
	for t in tags:
		if str(t).begins_with("environment:"):
			return "Environment"
	for t in tags:
		if t in HOOK_TAGS:
			return "Hook and Kick"
	for t in tags:
		if t in MOVE_TAGS:
			return "Movement"
	return "Shooting"

static func describe(d: SkillshotDef, timing: SkillshotSet = null) -> String:
	if timing != null:
		match d.id:
			&"two_fer": return "Get two kills within %s seconds." % timing.double_kill_window
			&"hat_trick": return "Get three kills within %s seconds." % timing.triple_kill_window
			&"chain_reaction": return "Chain two explosive kills within %s seconds." % timing.blast_window
	return d.how_to if not d.how_to.is_empty() else HOW.get(d.id, d.display_name)

## Pure: rows sorted earned-first then by points. Each {id, name, points, how, run, ever, group}.
static func entries(set: SkillshotSet, run_seen: Dictionary, codex: Dictionary) -> Array:
	var out: Array = []
	for d in set.defs:
		var id := str(d.id)
		out.append({"id": id, "name": d.display_name, "points": d.points, "how": describe(d, set), "group": category(d),
			"launch": d.launch_points, "run": int(run_seen.get(id, 0)), "ever": int(codex.get(id, 0)) + int(run_seen.get(id, 0))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a["ever"] > 0) != (b["ever"] > 0):
			return a["ever"] > 0
		return int(a["points"]) > int(b["points"]))
	return out

## Pure: entries matching a search text (name, how-to or group) and a mode (0 all, 1 found, 2 locked).
static func filtered(list: Array, query: String, mode: int) -> Array:
	var q := query.strip_edges().to_lower()
	return list.filter(func(e: Dictionary) -> bool:
		var known := int(e["ever"]) > 0
		if (mode == 1 and not known) or (mode == 2 and known):
			return false
		return q == "" or str(e["name"]).to_lower().contains(q) or str(e["how"]).to_lower().contains(q) \
			or str(e["group"]).to_lower().contains(q))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var fit := func() -> void:
		var vs := get_viewport_rect().size
		panel.custom_minimum_size = Vector2(clampf(vs.x * 0.78, 700.0, 1200.0), clampf(vs.y * 0.86, 480.0, 960.0))
	fit.call()
	get_viewport().size_changed.connect(fit)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var top := UiStyle.masthead("SKILLSHOTS", 34)
	col.add_child(top)
	_head = UiStyle.heading("", 24)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_head)
	for i in 3:
		var fb := Button.new()
		fb.text = ["All", "Found", "Locked"][i]
		fb.toggle_mode = true
		fb.custom_minimum_size = Vector2(96, 40)
		fb.pressed.connect(func() -> void:
			_mode = i
			_rebuild())
		_mode_buttons.append(fb)
		top.add_child(fb)
	_search = LineEdit.new()
	_search.placeholder_text = "Search"
	_search.clear_button_enabled = true
	_search.custom_minimum_size = Vector2(200, 40)
	_search.text_changed.connect(func(_t: String) -> void: _rebuild())
	top.add_child(_search)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	col.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	_scroll.add_child(_rows)
	var back := Button.new()
	back.name = "Back"
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 48)
	back.pressed.connect(func() -> void: closed.emit())
	col.add_child(back)

func open(run_seen: Dictionary) -> void:
	visible = true
	UiStyle.arrive(self)
	var set := load(SkillshotScorer.SET_PATH) as SkillshotSet
	if set == null:
		return
	var rec := RunRecords.load_records()
	_list = entries(set, run_seen, rec.get("codex", {}))
	var found := _list.filter(func(e: Dictionary) -> bool: return int(e["ever"]) > 0).size()
	_head.text = "%d / %d" % [found, _list.size()]
	_mode = 0
	_search.text = ""
	_rebuild()
	var back := find_child("Back", true, false) as Button
	if back != null:
		back.grab_focus.call_deferred()

func _rebuild() -> void:
	for i in _mode_buttons.size():
		_mode_buttons[i].set_pressed_no_signal(i == _mode)
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	var shown := filtered(_list, _search.text, _mode)
	if shown.is_empty():
		_rows.add_child(UiStyle.label("Nothing matches.", true, 20))
		return
	for g in GROUPS:
		var in_group := shown.filter(func(e: Dictionary) -> bool: return e["group"] == g)
		if in_group.is_empty():
			continue
		_rows.add_child(UiStyle.heading(g.to_upper(), 23))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rows.add_child(grid)
		for e in in_group:
			grid.add_child(_card(e))

func _card(e: Dictionary) -> Control:
	var known := int(e["ever"]) > 0
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 74)
	b.clip_text = true
	b.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.PANEL_LIGHT if known else UiStyle.INK,
		UiStyle.ACCENT_DIM if known else UiStyle.EDGE, 1, 2, 8))
	var help := "%s. %s (+%d)" % [e["name"], e["how"], int(e["points"])]
	if int(e.get("launch", 0)) > 0:
		help += " With a pull or kick: +%d." % int(e["launch"])
	b.accessibility_name = help
	b.tooltip_text = help
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12
	v.offset_right = -12
	v.offset_top = 6
	v.offset_bottom = -6
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	b.add_child(v)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(line)
	var nm := UiStyle.heading(str(e["name"]), 24, UiStyle.TEXT if known else UiStyle.TEXT_DIM)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(nm)
	var tail := "+%d" % int(e["points"])
	if int(e["run"]) > 0:
		tail = "x%d   %s" % [int(e["run"]), tail]
	var pts := UiStyle.heading(tail, 22, UiStyle.ACCENT if known else UiStyle.TEXT_DIM)
	pts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(pts)
	var how := UiStyle.label(str(e["how"]), true, 17)
	how.mouse_filter = Control.MOUSE_FILTER_IGNORE
	how.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(how)
	return b
