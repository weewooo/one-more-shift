class_name SummaryScreen
extends Control
## Death summary: run stats, best combos, Restart and Title buttons. Built from a RunStats data dictionary.

signal restart_pressed
signal title_pressed

var restart_button: Button
var title_button: Button

## `rec` = RunRecords after this run was merged, `news` = keys that set a new personal best (both optional).
func setup(d: Dictionary, rec: Dictionary = {}, news: Array = []) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(UiStyle.INK, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiStyle.menu_surface(self, Vector2(1120, 828)).add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1040, 0)
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 1, 3, 28))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var has_rec := not rec.is_empty()
	var push: Dictionary = d.get("push", {})
	var is_push := not push.is_empty()
	var ranked := bool(push.get("ranked", true))
	var by_hall := is_push and str(push.get("mode", "")) == "push"      # there the way counts first, then the points
	var title := UiStyle.masthead("RUN OVER", 48, UiStyle.DANGER)
	var kills := "%d KILLS" % int(d.get("kills", 0))
	var sub := UiStyle.heading(kills if by_hall else "HALL %02d    /    %s" % [int(d["room"]), kills], 24, UiStyle.TEXT_DIM)
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.add_child(sub)
	box.add_child(title)
	box.add_child(HSeparator.new())
	# hero: the hall in Push, else the score
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation", 18)
	var score_v := UiStyle.heading("%02d" % int(d["room"]) if by_hall else str(int(d["score"])), 96, UiStyle.TEXT)
	hero.add_child(score_v)
	var hero_col := VBoxContainer.new()
	hero_col.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_col.add_child(UiStyle.heading("HALL REACHED" if by_hall else "SCORE", 20, UiStyle.TEXT_DIM))
	if not ranked:
		hero_col.add_child(UiStyle.label("UNRANKED   /   Standard required", true, 20))
	elif by_hall:
		if has_rec:
			hero_col.add_child(_best_label("room", rec, news, 20))
	elif is_push:
		var nb := bool(push.get("new_best", false))
		var pb_l := UiStyle.label("NEW BEST" if nb else "best %d" % int(push.get("best", 0)), not nb, 20)
		if nb:
			pb_l.add_theme_color_override("font_color", UiStyle.ACCENT)
		hero_col.add_child(pb_l)
		var rl := push_rank_text(push)
		if rl != "":
			hero_col.add_child(UiStyle.label(rl, false, 20))
	elif has_rec:
		var new_score := news.has("score")
		var best := UiStyle.label("NEW BEST" if new_score else "best " + RunRecords.format_value("score", rec["best"].get("score", 0)), not new_score, 20)
		if new_score:
			best.add_theme_color_override("font_color", UiStyle.ACCENT)
		hero_col.add_child(best)
	hero.add_child(hero_col)
	if is_push:
		var streak := UiStyle.label(push_line(push), true, 20)
		streak.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		streak.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hero.add_child(streak)
	box.add_child(hero)
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	var rows := RunStats.rows(d)
	for i in rows.size():
		var r: Array = rows[i]
		var key: String = RunStats.ROW_KEYS[i] if i < RunStats.ROW_KEYS.size() else ""
		if key == ("room" if by_hall else "score"):
			continue
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL_LIGHT, UiStyle.EDGE, 1, 2, 14))
		var tb := VBoxContainer.new()
		tb.add_theme_constant_override("separation", 0)
		tile.add_child(tb)
		var label := "SKILLSHOT CHAIN" if key == "best_chain" else str(r[0]).to_upper()
		tb.add_child(UiStyle.heading(label, 18, UiStyle.TEXT_DIM))
		tb.add_child(UiStyle.heading(str(r[1]), 38, UiStyle.TEXT))
		if ranked and has_rec and key != "":
			tb.add_child(_best_label(key, rec, news, 16, "   " + push_rank_text(push) if by_hall and key == "score" else ""))
		tiles.add_child(tile)
	box.add_child(tiles)
	var board := PackedStringArray()
	if has_rec:
		var set := load(SkillshotScorer.SET_PATH) as SkillshotSet
		var cx := RunRecords.codex_count(rec, set) if set != null else Vector2i.ZERO
		var foot_text := "Run %d     ·     Skillshots found %d / %d" % [int(rec.get("runs", 0)), cx.x, cx.y]
		if ranked and int(rec.get("last_rank", 0)) > 0:
			foot_text += "     ·     Local rank #%d" % int(rec["last_rank"])
		box.add_child(UiStyle.label(foot_text, true, 18))
		if ranked:
			board = board_lines(rec, str(d.get("daily_key", "")), news.has("daily"))
	box.add_child(HSeparator.new())
	var details := HBoxContainer.new()
	details.add_theme_constant_override("separation", 28)
	box.add_child(details)
	if not board.is_empty():
		var ranks := VBoxContainer.new()
		ranks.custom_minimum_size.x = 350
		details.add_child(ranks)
		ranks.add_child(UiStyle.heading("LOCAL RECORDS", 24))
		for line in board:
			ranks.add_child(UiStyle.label(line, true, 17))
	var combos := VBoxContainer.new()
	combos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(combos)
	combos.add_child(UiStyle.heading("BEST COMBOS", 24))
	var best_c := RunStats.best_combos(d)
	if best_c.is_empty():
		combos.add_child(UiStyle.label("None this run", true, 18))
	for c in best_c:
		var l := UiStyle.label(RunStats.combo_text(c), false, 18)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.max_lines_visible = 2
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.tooltip_text = l.text
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		combos.add_child(l)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	box.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	restart_button = _button("Retry", func() -> void: restart_pressed.emit())
	UiStyle.primary(restart_button)
	title_button = _button("Main menu", func() -> void: title_pressed.emit())
	row.add_child(restart_button)
	row.add_child(title_button)
	box.add_child(row)
	restart_button.grab_focus.call_deferred()
	UiStyle.intro.call_deferred(box.get_children(), 0.05, 0.025)

func _best_label(key: String, rec: Dictionary, news: Array, size_: int, more := "") -> Label:
	var is_new := news.has(key)
	var l := UiStyle.label(("NEW BEST" if is_new else "best " + RunRecords.format_value(key, rec["best"].get(key, 0))) + more.rstrip(" "), not is_new, size_)
	if is_new:
		l.add_theme_color_override("font_color", UiStyle.ACCENT)
	return l

## Pure: "#3 today" for a Daily Push, "#5 all time" otherwise; "" when the run did not place.
static func push_rank_text(p: Dictionary) -> String:
	if str(p.get("daily", "")) != "" and int(p.get("daily_rank", 0)) > 0:
		return "#%d today" % int(p["daily_rank"])
	if int(p.get("all_rank", 0)) > 0:
		return "#%d all time" % int(p["all_rank"])
	return ""

## Push awards build a separate streak from the timed skillshot chain.
static func push_line(p: Dictionary) -> String:
	return "Peak multiplier  ×%.1f\nLongest Push streak  %d" % [float(p.get("max_mult", 1.0)), int(p.get("best_chain", 0))]

## Pure: daily line + the top 5 local runs, compact.
static func board_lines(rec: Dictionary, daily_key: String, daily_new: bool) -> PackedStringArray:
	var out: PackedStringArray = []
	if daily_key != "":
		out.append("Daily %s   best %d%s" % [daily_key, int(rec.get("daily", {}).get(daily_key, 0)), "   NEW" if daily_new else ""])
	var top: Array = rec.get("top", [])
	for i in mini(5, top.size()):
		var e: Dictionary = top[i]
		out.append("%d.  %d   %d m   hall %02d%s" % [i + 1, int(e["score"]), int(e["distance"]), int(e["room"]),
			"   daily" if str(e.get("daily", "")) != "" else ""])
	return out

func _button(text: String, cb: Callable) -> Button:
	var b := UiStyle.big_button(text.to_upper(), cb, 52.0)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b
