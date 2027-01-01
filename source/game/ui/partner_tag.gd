extends CanvasLayer
## The one marker for an online partner: name above the head, revive marker when he is down, arrow when he is off-screen.
## Child of the partner's RemotePlayer body (node name "NameTag"), created by Net for every mode except the duel.
##
## For a mode's HUD:
##   var tag := PartnerTag.of(body)                 # null in a duel
##   tag.set_down(left, total, progress, key)       # every frame while he is down; key "" = too far away to help
##   tag.set_up()                                   # when he is back
##   tag.set_health(hp, hp_max)
##   tag.away = true                                # bled out, waiting for the next round
## The tag then draws the timer, the revive prompt and the progress, so the HUD must not draw its own.
const Rules := preload("res://game/ui/partner_tag_rules.gd")
const LOW_TINT := Color("ffa27a")
const SIGHT_EVERY := 0.1

var text := "Partner"          ## name on the tag
var accent := UiStyle.ACCENT
var badge := ""
var down := false
var away := false              ## true = out until he returns: no marker at all
var place := Rules.Place.PLATE ## last drawn placement
var drawn := Rect2()           ## last drawn box on screen, empty while hidden

var _hp := -1.0
var _hp_max := 100.0
var _left := -1.0
var _total := 0.0
var _progress := 0.0
var _key := ""
var _panel: Control
var _alpha := 0.0
var _solid := 1.0              ## 1 = plate, 0 = name only (behind a wall)
var _clear := true
var _next_sight := 0.0
var _anchor := Vector2.ZERO
var _dir := Vector2.DOWN
var _distance := 0.0

static func of(body: Node) -> CanvasLayer:
	return body.get_node_or_null(^"NameTag") as CanvasLayer if is_instance_valid(body) else null

func setup(nickname: String, colour: Color, emblem := "") -> void:
	text = Rules.shown_name(nickname)
	accent = colour
	badge = emblem

func set_health(hp: float, hp_max: float) -> void:
	_hp = hp
	_hp_max = maxf(hp_max, 1.0)
	if hp > 0.0:
		set_up()
	else:
		down = true

func set_down(left: float, total: float, progress := 0.0, key := "") -> void:
	down = true
	_left = left
	_total = total
	_progress = clampf(progress, 0.0, 1.0)
	_key = key

func set_up() -> void:
	down = false
	_left = -1.0
	_total = 0.0
	_progress = 0.0
	_key = ""

## 0..1, or -1 while nobody has reported it yet.
func health_share() -> float:
	return clampf(_hp / _hp_max, 0.0, 1.0) if _hp >= 0.0 else -1.0

func down_left() -> int:
	return ceili(_left) if down else -1

func _ready() -> void:
	add_to_group(&"partner_tag")   # online_partner.gd reads it
	layer = 0   # below the HUD
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_draw_tag)
	add_child(_panel)

func _physics_process(dt: float) -> void:
	_next_sight -= dt
	if _next_sight > 0.0:
		return
	_next_sight = SIGHT_EVERY
	var body := get_parent() as Node3D
	var camera := get_viewport().get_camera_3d()
	if body == null or camera == null or not body.is_visible_in_tree():
		return
	var space := body.get_world_3d().direct_space_state
	var head: Vector3 = body.head_position()
	_clear = false
	for point: Vector3 in [head, head.lerp(body.global_position, 0.45)]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(camera.global_position, point, 1)).is_empty():
			_clear = true
			return

func _process(dt: float) -> void:
	var body := get_parent() as Node3D
	var camera := get_viewport().get_camera_3d()
	var state := Rules.mood(down, _hp, _hp_max)
	if body == null or camera == null or away or not body.is_visible_in_tree() \
			or not Rules.enabled(GameSettings.get_value(&"name_tags") == true, state):
		_alpha = 0.0
		drawn = Rect2()
		_panel.visible = false
		return
	var view := _panel.size
	var head: Vector3 = body.head_position()
	var feet: Vector3 = body.get_global_transform_interpolated().origin
	var eye := camera.get_camera_transform()
	_distance = eye.origin.distance_to(head)
	var top := head + Vector3.UP * 0.30
	var figure := Rect2()
	var on_screen := false
	if not camera.is_position_behind(top) and not camera.is_position_behind(feet):
		_anchor = camera.unproject_position(top)
		var foot := camera.unproject_position(feet)
		figure = Rect2(_anchor, Vector2.ZERO).expand(foot)
		figure = figure.grow_individual(figure.size.y * 0.16, 0, figure.size.y * 0.16, 0)
		# Slightly tighter while the arrow shows, so the marker does not flip back and forth on the border.
		var inset := view.y * (0.035 if place == Rules.Place.ARROW else 0.01)
		on_screen = Rect2(Vector2.ZERO, view).grow(-inset).intersects(figure, true)
	place = Rules.place(on_screen, _clear)
	_dir = Rules.screen_dir(eye.basis.inverse() * (top - eye.origin))
	var box := _box(state)
	var aim := view * 0.5
	var target := Rules.opacity(state, place, _distance, minf(Rules.gap(aim, figure), Rules.gap(aim, box)), view.y)
	var blend := 1.0 - exp(-14.0 * dt)
	_alpha = lerpf(_alpha, target, blend)
	_solid = lerpf(_solid, 0.0 if place == Rules.Place.GHOST else 1.0, blend)
	_panel.visible = _alpha > 0.01
	drawn = box if _panel.visible else Rect2()
	if _panel.visible:
		_panel.queue_redraw()

func _px(state: Rules.Mood) -> int:
	var near := 0.0 if state == Rules.Mood.DOWN else _distance
	return Rules.text_px(_panel.size.y, near, float(GameSettings.get_value(&"name_tag_size")))

## Text pieces from left to right with their colours.
func _words(state: Rules.Mood) -> Array:
	var out := []
	if state == Rules.Mood.DOWN:
		if not _key.is_empty() and place != Rules.Place.ARROW:
			out.append(["[%s]" % _key, UiStyle.ACCENT])
			out.append(["REVIVE", UiStyle.TEXT])
			out.append([text, UiStyle.TEXT])
		else:
			out.append([text, UiStyle.TEXT])
			out.append(["REVIVING" if _progress > 0.0 else "DOWN", UiStyle.VITAL if _progress > 0.0 else UiStyle.DANGER])
		if _left >= 0.0:
			out.append(["%d s" % ceili(_left), UiStyle.VITAL if _progress > 0.0 else UiStyle.DANGER])
	else:
		out.append([text, LOW_TINT if state == Rules.Mood.LOW else UiStyle.TEXT])
	if place == Rules.Place.ARROW:
		out.append(["%d m" % roundi(_distance), UiStyle.TEXT_DIM])
	return out

func _box(state: Rules.Mood) -> Rect2:
	var fs := _px(state)
	var view := _panel.size
	var width := fs * 2.05   # chip and side padding
	var words := _words(state)
	for word in words:
		width += UiStyle.text_width(word[0], fs)
	width += fs * 0.42 * (words.size() - 1)
	var box := Rect2(Vector2.ZERO, Vector2(width, fs * 1.4).ceil())
	if place == Rules.Place.ARROW:
		var tip := Rules.edge_point(view, _dir, view.y * Rules.EDGE)
		var reach := absf(_dir.x) * box.size.x * 0.5 + absf(_dir.y) * box.size.y * 0.5 + fs * 1.7
		box.position = tip - _dir * reach - box.size * 0.5
		box = Rules.keep_inside(box, view)
	else:
		box.position = _anchor - Vector2(box.size.x * 0.5, box.size.y + view.y * 0.006)
		box = Rules.keep_inside(box, view)
		if state == Rules.Mood.DOWN:
			box = Rules.clear_aim(box, view)
	box.position = box.position.round()
	return box

func _draw_tag() -> void:
	var state := Rules.mood(down, _hp, _hp_max)
	var fs := _px(state)
	var box := _box(state)
	var tone := accent
	if state == Rules.Mood.DOWN:
		tone = UiStyle.VITAL if _progress > 0.0 else UiStyle.DANGER
	if _solid > 0.02:
		UiStyle.hud_plate(_panel, box, _panel.size.y / 1080.0, _alpha * _solid * 0.88, tone)
	var chip := box.position + Vector2(fs * 0.85, box.size.y * 0.5)
	if state == Rules.Mood.DOWN:
		_ring(chip, fs * 0.42, tone)
	else:
		_emblem(chip, fs * 0.36, Color(accent, _alpha))
	var pen := Vector2(box.position.x + fs * 1.6, box.position.y + box.size.y * 0.5 + fs * 0.35).round()
	for word in _words(state):
		UiStyle.hud_text(_panel, word[0], pen, fs, Color(word[1], _alpha))
		pen.x += UiStyle.text_width(word[0], fs) + fs * 0.42
	if state == Rules.Mood.DOWN and _progress > 0.0:
		var h := maxf(2.0, fs * 0.14)
		_panel.draw_rect(Rect2(box.position.x, box.end.y - h, box.size.x * _progress, h), Color(UiStyle.VITAL, _alpha))
	if place == Rules.Place.ARROW:
		_arrow(Rules.edge_point(_panel.size, _dir, _panel.size.y * Rules.EDGE), fs, tone)

## Time left as a closing ring. Without a timer it stays a full ring.
func _ring(at: Vector2, radius: float, tone: Color) -> void:
	var line := maxf(1.5, radius * 0.36)
	var share := clampf(_left / _total, 0.0, 1.0) if _left >= 0.0 and _total > 0.0 else 1.0
	_panel.draw_circle(at, radius + line, Color(UiStyle.INK, 0.6 * _alpha), true, -1.0, true)
	_panel.draw_arc(at, radius, 0.0, TAU, 24, Color(UiStyle.TEXT, 0.25 * _alpha), line, true)
	if share > 0.0:
		_panel.draw_arc(at, radius, -PI * 0.5, -PI * 0.5 + TAU * share, 24, Color(tone, _alpha), line, true)

## The colour chip carries the badge chosen in the lobby, in the shapes of its preview there.
func _emblem(at: Vector2, r: float, tone: Color) -> void:
	var line := maxf(1.5, r * 0.34)
	match badge:
		"WING":
			for i in 3:
				var p := at + Vector2(-1.0 + i * 0.2, -0.62 + i * 0.62) * r
				_panel.draw_line(p, p + Vector2(2.0 - i * 0.42, 0) * r, tone, line, true)
		"BOLT":
			_panel.draw_polyline(PackedVector2Array([at + Vector2(0.5, -1.05) * r, at + Vector2(-0.5, 0.05) * r,
				at + Vector2(0.5, -0.05) * r, at + Vector2(-0.5, 1.05) * r]), tone, line, true)
		"STAR":
			var star := PackedVector2Array()
			for i in 10:
				star.append(at + Vector2.UP.rotated(i * PI / 5.0) * r * (1.2 if i % 2 == 0 else 0.55))
			_panel.draw_colored_polygon(star, tone)
		"FANG":
			for x in [-0.55, 0.55]:
				_panel.draw_colored_polygon(PackedVector2Array([at + Vector2(x - 0.42, -0.85) * r,
					at + Vector2(x + 0.42, -0.85) * r, at + Vector2(x, 0.95) * r]), tone)
		_:
			_panel.draw_rect(Rect2(at - Vector2.ONE * r * 0.85, Vector2.ONE * r * 1.7), tone)

## Long and notched: an even triangle would seem to point somewhere else on the diagonals.
func _arrow(tip: Vector2, fs: int, tone: Color) -> void:
	var side := _dir.orthogonal() * fs
	var ahead := _dir * fs
	for layer_ in 2:
		var grow := 0.16 if layer_ == 0 else 0.0
		var point := tip + ahead * grow * 1.6
		var notch := tip - ahead * (0.82 + grow)
		var tail := tip - ahead * (1.2 + grow)
		var wing := side * (0.44 + grow)
		var color := Color(UiStyle.INK, 0.85 * _alpha) if layer_ == 0 else Color(tone, _alpha)
		_panel.draw_colored_polygon(PackedVector2Array([point, tail + wing, notch]), color)
		_panel.draw_colored_polygon(PackedVector2Array([point, notch, tail - wing]), color)
