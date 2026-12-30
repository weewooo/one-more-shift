class_name KillFeed
extends CanvasLayer
## Top-right kill feed: one pill per enemy death, "HOW  >  WHO" plus a HEADSHOT / MULTI tag. Newest on top, older ones
## slide down and fade after LIFE seconds, at most MAX_VISIBLE. Drawn procedurally (UiStyle fonts, 1080 p = scale 1.0).
## Off with setting `kill_feed`.

const LIFE := 4.5
const FADE := 0.6
const MAX_VISIBLE := 5
const POP := 0.16

const Juice := preload("res://game/fx/juice.gd")
var entries: Array[Dictionary] = []   ## {how, who, tag, age, player}
var streak := 0                       ## kills in a row on show, 0 = none
var streak_age := 0.0
var _draw_ctl: Control

func _ready() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_draw_ctl = Control.new()
	_draw_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_ctl.draw.connect(_draw_feed)
	add_child(_draw_ctl)
	Events.killed.connect(_on_killed)
	add_to_group(&"kill_feed")

## "DOUBLE", "TRIPLE", "5 KILLS" under the newest rows. Above four only the number changes.
func show_streak(n: int) -> void:
	streak_age = Juice.MULTI[4].time if n > 4 and streak >= 4 else 0.0
	streak = n
	_draw_ctl.queue_redraw()

func _on_killed(target: Node, info: Dictionary) -> void:
	if target == null or target.is_in_group(&"player") or not NetShare.mine(info):
		return
	push(describe(target, info))

## Turns a kill into the strings shown. Static so tests can check it without a tree.
static func describe(target: Node, info: Dictionary) -> Dictionary:
	var who := "ENEMY"
	if target != null:
		var cfg: Variant = target.get("config")
		if cfg is Resource and cfg.get("display_name") != null:
			who = String(cfg.get("display_name"))
	var how := method_name(info)
	var tag := ""
	if bool(info.get("player_shot", false)) and info.get("zone", -1) == WeaponDef.Zone.HEAD:
		tag = "HEADSHOT"
	var player := bool(info.get("player_shot", false)) or str(info.get("source", "")) in ["kick", "slide_kick", "lash"]
	return {"how": how.to_upper(), "who": who.to_upper(), "tag": tag, "player": player}

static func method_name(info: Dictionary) -> String:
	if bool(info.get("player_shot", false)) or (info.get("source") == "impact" and info.has("weapon")):      # Launch.fall_credit
		var w: Variant = info.get("weapon")
		if w is Resource and w.get("display_name") != null:
			return String(w.get("display_name"))
		return "Shot"
	var tags: Array = info.get("tags", [])
	# Both machines use the press damage type. The roller adds its own subtype.
	if tags.has("roller") and tags.has("environment:press"):
		return "Roller"
	for t in tags:
		if str(t).begins_with("environment:"):
			return str(t).substr(12).capitalize()
	match str(info.get("source", "")):
		"kick": return "Kick"
		"slide_kick": return "Slide kick"
		"lash": return "Lash"
		"explosion": return "Explosion"
		"hazard": return "Hazard"
		"impact": return "Impact"
		"glass": return "Glass"
		"prop": return "Thrown prop"
		"enemy": return "Friendly fire"
	return "Environment"

func push(e: Dictionary) -> void:
	e = e.duplicate()
	e["age"] = 0.0
	entries.push_front(e)
	while entries.size() > MAX_VISIBLE:
		entries.pop_back()
	_draw_ctl.queue_redraw()

func _process(dt: float) -> void:
	if entries.is_empty() and streak == 0:
		return
	streak_age += dt
	if streak_age >= Juice.MULTI_END:
		streak = 0
	for e in entries:
		e["age"] += dt
	entries = entries.filter(func(e: Dictionary) -> bool: return e["age"] < LIFE)
	_draw_ctl.queue_redraw()

func _draw_feed() -> void:
	var k := clampf(_draw_ctl.size.y / 1080.0, 0.6, 3.0) * float(GameSettings.get_value(&"hud_scale"))
	var listed: bool = GameSettings.get_value(&"kill_feed") != false
	if streak >= 2:
		_draw_streak(k, 24.0 * k + (maxf(16.0, 23.0 * k) + 3.0 * k) * (mini(entries.size(), MAX_VISIBLE - 1) if listed else 0) + 3.0 * k)
	if entries.is_empty() or not listed:
		return
	var font := UiStyle.hud_font()
	var fs := maxi(11, roundi(16.0 * k))
	var tag_fs := maxi(10, roundi(14.0 * k))
	var right := _draw_ctl.size.x - 40.0 * k
	var y := 24.0 * k
	var h := maxf(16.0, 23.0 * k)
	var pad := 8.0 * k
	for i in entries.size():
		var e := entries[i]
		var age := float(e["age"])
		var a := 1.0 - clampf((age - (LIFE - FADE)) / FADE, 0.0, 1.0)
		var pop: float = 0.0 if GameSettings.get_value(&"flash_reduction") == true else 1.0 - clampf(age / POP, 0.0, 1.0)
		var how := String(e["how"])
		var who := String(e["who"])
		var tag := String(e["tag"])
		var sep := "  /  "
		var hw := font.get_string_size(how, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var sw := font.get_string_size(sep, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var ww := font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tw := 0.0
		if tag != "":
			tw = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_fs).x + 12.0 * k
		var w := pad * 2.0 + hw + sw + ww + tw
		var x := right - w + pop * 30.0 * k
		var r := Rect2(x, y, w, h)
		var bar := UiStyle.ACCENT if bool(e["player"]) else UiStyle.TEXT_DIM
		UiStyle.hud_plate(_draw_ctl, r, k, a * 0.72, bar)
		if pop > 0.0:
			_draw_ctl.draw_rect(r, Color(1, 1, 1, 0.18 * pop * a))
		var base_y := y + h * 0.5 + fs * 0.36
		var cx := x + pad
		_draw_ctl.draw_string(font, Vector2(cx, base_y), how, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UiStyle.TEXT_DIM.r, UiStyle.TEXT_DIM.g, UiStyle.TEXT_DIM.b, a))
		cx += hw
		_draw_ctl.draw_string(font, Vector2(cx, base_y), sep, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.3 * a))
		cx += sw
		_draw_ctl.draw_string(font, Vector2(cx, base_y), who, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UiStyle.TEXT.r, UiStyle.TEXT.g, UiStyle.TEXT.b, a))
		cx += ww + 12.0 * k
		if tag != "":
			_draw_ctl.draw_string(font, Vector2(cx, base_y - 1.0 * k), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_fs, Color(UiStyle.ACCENT, a))
		y += h + 3.0 * k

func _draw_streak(k: float, y: float) -> void:
	var step := mini(streak, 4)
	var d: Dictionary = Juice.MULTI[step]
	var text := String(d.text) % streak if step == 4 else String(d.text)
	var still: bool = GameSettings.get_value(&"flash_reduction") == true
	var fs := maxi(15, roundi(float(d.size) * k))
	var a := 1.0 - clampf((streak_age - Juice.MULTI_HOLD) / (Juice.MULTI_END - Juice.MULTI_HOLD), 0.0, 1.0)
	a *= clampf(streak_age / (0.08 if still else 0.03), 0.0, 1.0)
	var bars := 7.0 * k
	var w := UiStyle.text_width(text, fs, UiStyle.head_font()) + 26.0 * k + bars * step
	var slide := 0.0 if still else float(d.slide) * Juice.motion() * k * (1.0 - Juice.out(streak_age / float(d.time)))
	var r := Rect2(_draw_ctl.size.x - 40.0 * k - w + slide, y, w, 32.0 * k)
	UiStyle.hud_plate(_draw_ctl, r, k, a)
	for i in step:
		UiStyle.leaning(_draw_ctl, Rect2(r.position + Vector2(8.0 * k + bars * i, 7.0 * k), Vector2(8.0, 18.0) * k), Color(UiStyle.ACCENT, a))
	UiStyle.hud_text(_draw_ctl, text, Vector2(r.position.x + 16.0 * k + bars * step, r.get_center().y + fs * 0.35), fs, Color(UiStyle.ACCENT, a), HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.head_font())
