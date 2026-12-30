class_name SkillshotFeed
extends CanvasLayer
## Up to three recent skillshots under the style counter. All values come from the scorer.
## Give the second line of an environmental finish a little more reading time.
const Juice := preload("res://game/fx/juice.gd")
const LIFE := 2.25
const SINGLE_LINE_LIFE := 1.6
const FADE := 0.4
const MAX_VISIBLE := 3
const SLIDE := 0.12
const STAGGER := 0.065

var entries: Array[Dictionary] = []
var total := 0
var _draw_ctl: Control

func _ready() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_draw_ctl = Control.new()
	_draw_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_ctl.draw.connect(_draw_feed)
	add_child(_draw_ctl)
	Events.skillshot.connect(push)

func push(award: Dictionary) -> void:
	var delay := 0.0
	if not entries.is_empty():
		delay = clampf(float(entries.back().delay) + STAGGER - float(entries.back().age), 0.0, STAGGER * (MAX_VISIBLE - 1))
	var points := int(award.get("points", 0))
	var caption := str(award.get("note", SkillshotScorer.cause(award)))
	entries.append({"name": str(award.get("name", "")).to_upper(), "kind": symbol(award),
		"points": points, "unit": str(award.get("unit", "PTS")), "detail": detail(award), "cause": caption,
		"life": SINGLE_LINE_LIFE if caption.is_empty() else LIFE,
		"highlight": award.get("highlight", false), "age": 0.0, "delay": delay,
		"cue": award.get("sound", &"skillshot")})
	total = int(award.get("total", total + points))
	while entries.size() > MAX_VISIBLE:
		entries.pop_front()
	_draw_ctl.queue_redraw()

## A queued award can be evicted before it becomes visible. Consume its cue
## only once, on the same frame the caption becomes eligible to draw.
static func take_cue(entry: Dictionary) -> StringName:
	var elapsed := float(entry.age) - float(entry.delay)
	if elapsed < 0.0 or elapsed >= float(entry.life):
		return &""
	var sound := StringName(entry.get("cue", &""))
	entry.erase("cue")
	return sound

static func detail(award: Dictionary) -> String:
	var tags: PackedStringArray = []
	var multi := int(award.get("multi", 1))
	if multi > 1:
		tags.append("TRIPLE" if multi == 3 else "DOUBLE")
	var factor := float(award.get("trap_factor", 1.0))
	if factor < 1.0:
		tags.append("REPEAT %d%%" % roundi(factor * 100.0))
	if award.has("flow"):
		tags.append("%s ×%s" % [award.flow.name, String.num(award.flow.factor, 2)])
	var ammo := int(award.get("ammo", 0))
	if ammo > 0:
		tags.append("+%d AMMO" % ammo)
	return "  ".join(tags)

static func symbol(award: Dictionary) -> String:
	if award.has("environment"):
		return str(award.environment)
	match str(award.get("id", "")):
		"fireworks", "chain_reaction", "special_delivery": return "explosion"
		"spike_dinner", "corkboard", "pin_finish", "spike_rack": return "spikes"
		"scrap_feed", "scrap_finish": return "roller"
		"flat_pack", "clockwork", "press_finish": return "press"
		"ground_fault", "short_circuit", "live_wire": return "electric"
		"line_check": return "live_wire"
		"air_mail", "cross_breeze", "meat_grinder": return "fan"
		"gravity_check", "shove_off": return "void"
		"hung_out_to_dry", "tether_kill", "reel_and_deal": return "hook"
	return "shot"

func visible_count() -> int:
	return entries.size()

func _process(dt: float) -> void:
	if entries.is_empty():
		return
	for e in entries:
		e["age"] += dt
		if visible and e.has("cue"):
			var cue := take_cue(e)
			if cue == &"skillshot" and int(e.points) > 0 and Juice.on(&"chain") and get_tree().has_group(&"push_meter"):
				continue                       # the kill has just sounded and the multiplier answers, a third signal is too much
			if cue != &"":
				Sfx.play_or(cue, &"skillshot", 0.03, 2.0)
	entries = entries.filter(func(e: Dictionary) -> bool: return e.age < e.life + e.delay)
	_draw_ctl.queue_redraw()

func _draw_feed() -> void:
	if entries.is_empty():
		return
	var k := clampf(_draw_ctl.size.y / 1080.0, 0.6, 3.0) * float(GameSettings.get_value(&"hud_scale"))
	var reduced: bool = GameSettings.get_value(&"flash_reduction") == true
	var name_size := maxi(13, roundi(21.0 * k))
	var pts_size := maxi(16, roundi(26.0 * k))
	var sub_size := maxi(10, roundi(15.0 * k))
	var caption_size := maxi(13, roundi(18.0 * k))
	var h := maxf(23.0, 34.0 * k)
	var pad := maxf(5.0, 9.0 * k)
	var radius := maxf(7.0, 10.0 * k)
	var anchor := UiStyle.award_anchor(_draw_ctl.size, k)
	anchor.y += maxf(18.0, 28.0 * k) + 4.0 * k
	var row_y := anchor.y
	for i in entries.size():
		var e := entries[i]
		var age := float(e.age)
		var elapsed := age - float(e.delay)
		if elapsed < 0.0:
			continue
		var a := clampf((float(e.life) - elapsed) / FADE, 0.0, 1.0)
		var travel := 0.0 if reduced else 1.0 - clampf(elapsed / SLIDE, 0.0, 1.0)
		var nm := str(e.name)
		var pts := "+%d %s" % [int(e.points), e.unit] if not str(e.cause).is_empty() else "+%d" % int(e.points)
		if int(e.points) == 0:
			pts = ""   # news without points, such as an unlocked gun
		var extra := str(e.detail)
		var name_w := UiStyle.text_width(nm, name_size)
		var points_w := UiStyle.text_width(pts, pts_size, UiStyle.head_font())
		var w := 2.0 * radius + 4.0 * pad + name_w + points_w
		var sub_w := UiStyle.text_width(extra, sub_size) + pad
		if w + sub_w > _draw_ctl.size.x * 0.34:
			extra = ""
		if not extra.is_empty():
			w += sub_w
		var caption := str(e.cause)
		var row_h := h
		var lines := PackedStringArray()
		if not caption.is_empty():
			# Wrap at action boundaries, leaving the central sightline clear.
			var limit := maxf(w, _draw_ctl.size.x * 0.41) - 2.0 * pad
			var line := ""
			for step in caption.split(" > "):
				var candidate: String = step if line.is_empty() else line + " > " + step
				if not line.is_empty() and UiStyle.text_width(candidate, caption_size) > limit:
					lines.append(line)
					line = "> " + step
				else:
					line = candidate
			lines.append(line)
			for part in lines:
				row_h += caption_size + pad
				w = maxf(w, UiStyle.text_width(part, caption_size) + pad * 2.0)
		var r := Rect2(anchor.x - w + travel * travel * 14.0 * k, row_y, w, row_h)
		row_y += row_h + 3.0 * k
		UiStyle.hud_plate(_draw_ctl, r, k, a * (0.72 if caption.is_empty() else 0.94))
		var cy := r.position.y + h * 0.5
		var x := r.position.x + pad
		var col := Color(UiStyle.ACCENT, a)
		for j in lines.size():
			var baseline := r.position.y + h + caption_size + j * (caption_size + pad)
			UiStyle.hud_text(_draw_ctl, lines[j], Vector2(x, baseline), caption_size, Color(UiStyle.TEXT, a))
		if e.highlight:
			_draw_ctl.draw_line(r.position, Vector2(r.position.x, r.end.y), col, 2.0 * k)
		_symbol(str(e.kind), Vector2(x + radius, cy), radius, col)
		x += 2.0 * radius + pad
		UiStyle.hud_text(_draw_ctl, nm, Vector2(x, cy + name_size * 0.35), name_size, col)
		x += name_w + pad
		if not extra.is_empty():
			UiStyle.hud_text(_draw_ctl, extra, Vector2(x, cy + sub_size * 0.35), sub_size, Color(UiStyle.TEXT, a))
		x = r.end.x - pad - points_w
		UiStyle.hud_text(_draw_ctl, pts, Vector2(x, cy + pts_size * 0.35), pts_size, col, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.head_font())

## Original line symbols built in a local square. Restore the transform before drawing text.
func _symbol(kind: String, center: Vector2, radius: float, col: Color) -> void:
	_draw_ctl.draw_set_transform(center, 0.0, Vector2.ONE * radius)
	match kind:
		"spikes":
			for i in [-1, 0, 1]:
				var x := float(i) * 0.68
				_draw_ctl.draw_colored_polygon(PackedVector2Array([Vector2(x - 0.26, 0.77), Vector2(x, -0.85), Vector2(x + 0.26, 0.77)]), col)
		"roller":
			for i in [-1, 1]:
				var c := Vector2(0, i * 0.52)
				_draw_ctl.draw_arc(c, 0.38, 0, TAU, 12, col, 0.20, true)
				_draw_ctl.draw_circle(c, 0.12, col)
		"wall":
			_draw_ctl.draw_line(Vector2(0.82, -0.96), Vector2(0.82, 0.96), col, 0.22)
			_draw_ctl.draw_line(Vector2(-1, 0), Vector2(0.4, 0), col, 0.22)
			_draw_ctl.draw_polyline(PackedVector2Array([Vector2(-0.2, -0.57), Vector2(0.4, 0), Vector2(-0.2, 0.57)]), col, 0.22, true)
		"cargo_drop":
			_draw_ctl.draw_line(Vector2(0, -1), Vector2(0, -0.5), col, 0.18)
			_draw_ctl.draw_rect(Rect2(-0.88, -0.5, 1.76, 1.36), col, false, 0.18)
			_draw_ctl.draw_line(Vector2(-0.78, -0.42), Vector2(0.78, 0.78), col, 0.16)
			_draw_ctl.draw_line(Vector2(0.78, -0.42), Vector2(-0.78, 0.78), col, 0.16)
		"press":
			_draw_ctl.draw_rect(Rect2(-0.2, -1, 0.4, 0.6), col)
			_draw_ctl.draw_rect(Rect2(-0.86, -0.43, 1.72, 0.5), col)
			_draw_ctl.draw_rect(Rect2(-0.95, 0.55, 1.9, 0.26), col)
		"electric", "live_wire":
			_draw_ctl.draw_colored_polygon(PackedVector2Array([Vector2(0.52, -1), Vector2(-0.81, 0.15), Vector2(-0.1, 0.15), Vector2(-0.48, 1), Vector2(0.84, -0.15), Vector2(0.13, -0.15)]), col)
			if kind == "live_wire":
				_draw_ctl.draw_line(Vector2(-1, -0.8), Vector2(-0.38, -0.8), col, 0.15)
		"fan":
			for i in 4:
				var d := Vector2.UP.rotated(PI * 0.5 * i)
				_draw_ctl.draw_line(d * 0.22, d * 0.89 + d.orthogonal() * 0.28, col, 0.34)
			_draw_ctl.draw_circle(Vector2.ZERO, 0.16, col)
		"void":
			_draw_ctl.draw_polyline(PackedVector2Array([Vector2(-0.95, -0.5), Vector2(-0.3, -0.5), Vector2(-0.3, 0.88)]), col, 0.2, true)
			_draw_ctl.draw_line(Vector2(0.48, -0.8), Vector2(0.48, 0.46), col, 0.2)
			_draw_ctl.draw_polyline(PackedVector2Array([Vector2(0.1, 0.05), Vector2(0.48, 0.62), Vector2(0.88, 0.05)]), col, 0.2, true)
		"hook":
			_draw_ctl.draw_line(Vector2(0.45, -0.95), Vector2(0.45, 0.24), col, 0.23)
			_draw_ctl.draw_arc(Vector2(-0.1, 0.24), 0.55, 0, PI, 12, col, 0.23, true)
			_draw_ctl.draw_line(Vector2(-0.65, 0.27), Vector2(-0.65, -0.1), col, 0.23)
		"explosion":
			for i in 7:
				var d := Vector2.UP.rotated(TAU * i / 7.0)
				_draw_ctl.draw_line(d * 0.32, d * 0.98, col, 0.23)
		_:
			_draw_ctl.draw_arc(Vector2.ZERO, 0.78, 0, TAU, 16, col, 0.18, true)
			_draw_ctl.draw_circle(Vector2.ZERO, 0.23, col)
	_draw_ctl.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
