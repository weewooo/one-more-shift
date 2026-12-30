extends Control
## HUD of the 1 v 1: score plate, countdown, who won the round, warning outside the field. Only draws what duel.gd tells it.
## Measures are pixels of 1080 lines. Nothing covers the middle while both fight.

const GO_HOLD := 0.22
const GO_FADE := 0.12
const VERDICT := 1.6            ## s, as long as the pause between two rounds
const SLIDE := 0.12

var mine := 0
var theirs := 0
var goal := 5
var rival := "RIVAL"
var waiting := false
var countdown := 0              ## the digit, 0 = none
var outside := -1.0             ## s left to go back, below 0 = inside
var outside_share := 0.0
var _go := 0.0                  ## s left of GO
var _verdict := 0.0             ## s left of ROUND WON / ROUND LOST
var _won := false
var _last := false              ## it was the last point

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func go() -> void:
	_go = GO_HOLD + GO_FADE

func verdict(won: bool, last := false) -> void:
	_won = won
	_last = last
	_verdict = VERDICT
	_go = 0.0

func clear_verdict() -> void:
	_verdict = 0.0

## The words in the middle of the screen, empty when it is free (tests).
func headline() -> String:
	if _verdict > 0.0:
		return ("MATCH" if _last else "ROUND") + (" WON" if _won else " LOST")
	if waiting:
		return "WAITING FOR %s" % rival
	if countdown > 0:
		return str(countdown)
	return "GO" if _go > 0.0 else ""

func footer() -> String:
	if maxi(mine, theirs) >= goal:
		return "FINAL SCORE"
	if mine == goal - 1 and theirs == goal - 1:
		return "FINAL ROUND"
	return "MATCH POINT" if maxi(mine, theirs) == goal - 1 else "FIRST TO %d" % goal

func _process(dt: float) -> void:
	_go = maxf(0.0, _go - dt)
	_verdict = maxf(0.0, _verdict - dt)
	queue_redraw()

func _k() -> float:
	return clampf(size.y / 1080.0, 0.6, 3.0) * _hud_scale()

static func _hud_scale() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	var gs := tree.root.get_node_or_null(^"GameSettings")
	return float(gs.get_value(&"hud_scale")) if gs != null else 1.0

func _draw() -> void:
	var k := _k()
	_draw_score(k)
	if outside >= 0.0:
		_draw_outside(k)
	elif _verdict > 0.0:
		var a := minf(1.0, _verdict / 0.16)
		var slide := (1.0 - clampf((VERDICT - _verdict) / SLIDE, 0.0, 1.0)) * -8.0
		_plate(headline(), Vector2(440, 96) if _last else Vector2(336, 72), slide, 60 if _last else 44, UiStyle.VITAL if _won else UiStyle.DANGER, a, k, true)
	elif waiting:
		_plate(headline(), Vector2(336, 60), 0.0, 32, UiStyle.TEXT, 1.0, k, true)
	elif countdown > 0:
		_plate(headline(), Vector2(100, 100), 0.0, 80, UiStyle.ACCENT, 1.0, k, false)
	elif _go > 0.0:
		_plate("GO", Vector2(150, 72), 0.0, 52, UiStyle.TEXT, minf(1.0, _go / GO_FADE), k, true, UiStyle.ACCENT)

## Between the score plate and an announcement there are always 16.
func _under() -> float:
	return 36.0 + _height()

func _height() -> float:
	return 88.0 if footer().begins_with("FIRST") else 98.0

## One dark plate below the score, moved by `shift`.
func _plate(text: String, extent: Vector2, shift: float, fs: int, tint: Color, a: float, k: float, bar: bool, bar_tint := Color(0, 0, 0, 0)) -> void:
	var font := UiStyle.head_font()
	var px := maxi(12, roundi(fs * k))
	var w := maxf(extent.x * k, UiStyle.text_width(text, px, font) + 48.0 * k)
	var r := Rect2((size.x - w) * 0.5, (_under() + shift) * k, w, extent.y * k)
	UiStyle.hud_plate(self, r, k, a, (bar_tint if bar_tint.a > 0.0 else tint) if bar else Color(0, 0, 0, 0))
	draw_string(font, Vector2(r.position.x, r.get_center().y + px * 0.35), text, HORIZONTAL_ALIGNMENT_CENTER, w, px, Color(tint, a))

## Large while something is announced, a narrow line while both fight.
func _draw_score(k: float) -> void:
	var calm := headline() != "" or outside >= 0.0
	var extent := Vector2(520, _height()) if calm else Vector2(360, 48)
	var r := Rect2(size.x * 0.5 - extent.x * 0.5 * k, 20.0 * k, extent.x * k, extent.y * k)
	UiStyle.hud_plate(self, r, k)
	var mid := r.get_center().x
	var line := (52.0 if calm else 44.0) * k                 # middle of the row
	var big := maxi(18, roundi((52.0 if calm else 32.0) * k))
	var small := maxi(12, roundi((24.0 if calm else 18.0) * k))
	var step := (43.0 if calm else 28.0) * k
	for side: Array in [[str(mine), -step], [str(theirs), step]]:
		draw_string(UiStyle.head_font(), Vector2(mid + float(side[1]) - 40.0 * k, line + big * 0.35), side[0], HORIZONTAL_ALIGNMENT_CENTER, 80.0 * k, big, UiStyle.TEXT)
	var half := (14.0 if calm else 9.0) * k
	draw_line(Vector2(mid + 3.0 * k, line - half), Vector2(mid - 3.0 * k, line + half), UiStyle.ACCENT, maxf(1.5, 3.0 * k), true)
	var room := (160.0 if calm else 108.0) * k
	var place := (166.0 if calm else 110.0) * k
	for side: Array in [["YOU", -place, UiStyle.TEXT, mine], [_short(rival, small, room), place, UiStyle.TEXT.lerp(UiStyle.TEXT_DIM, 0.5), theirs]]:
		var x := mid + float(side[1]) - room * 0.5
		draw_string(UiStyle.hud_font(), Vector2(x, line + small * 0.35), side[0], HORIZONTAL_ALIGNMENT_CENTER, room, small, side[2])
		if int(side[3]) == goal - 1:
			var w := UiStyle.text_width(side[0], small)
			draw_rect(Rect2(x + (room - w) * 0.5, line + small * 0.62, w, maxf(2.0, 3.0 * k)), UiStyle.ACCENT)
	if calm:
		var foot := footer()
		var plain := foot.begins_with("FIRST")
		var fs := maxi(12, roundi((18.0 if plain else 30.0) * k))
		draw_string(UiStyle.hud_font() if plain else UiStyle.head_font(), Vector2(r.position.x, (91.0 if plain else 95.0) * k + fs * 0.35), foot, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs,
				UiStyle.TEXT_DIM if plain else UiStyle.ACCENT)

func _draw_outside(k: float) -> void:
	var left := "GO BACK   "
	var secs := "%d s" % ceili(outside)
	var font := UiStyle.head_font()
	var a := maxi(14, roundi(32.0 * k))
	var b := maxi(16, roundi(36.0 * k))
	var r := Rect2(size.x * 0.5 - 162.0 * k, _under() * k, 324.0 * k, 64.0 * k)
	UiStyle.hud_plate(self, r, k, 1.0, UiStyle.DANGER)
	var w := UiStyle.text_width(left, a, font)
	var x := r.get_center().x - (w + UiStyle.text_width(secs, b, font)) * 0.5
	var y := r.get_center().y + 12.0 * k
	draw_string(font, Vector2(x, y), left, HORIZONTAL_ALIGNMENT_LEFT, -1, a, UiStyle.TEXT)
	draw_string(font, Vector2(x + w, y), secs, HORIZONTAL_ALIGNMENT_LEFT, -1, b, UiStyle.DANGER)
	draw_rect(Rect2(r.position.x, r.end.y - 3.0 * k, r.size.x * clampf(outside_share, 0.0, 1.0), 3.0 * k), UiStyle.DANGER)

static func _short(text: String, fs: int, room: float) -> String:
	var out := text
	while out.length() > 3 and UiStyle.text_width(out, fs) > room:
		out = out.trim_suffix("…").left(-1) + "…"
	return out
