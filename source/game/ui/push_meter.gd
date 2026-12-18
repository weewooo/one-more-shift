class_name PushMeter
extends CanvasLayer
## The upper segments show Push multiplier progress. The slim underline counts down the hold time.
## Owned by PushRun (game/modes/push_run.gd).

const TOP := 18.0
const PULSE := 0.35

var run: PushRun
var _ctl: Control
var _pulse := 0.0
var _hall_flash := 0.0
var _last_gain := 0

func _ready() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ctl = Control.new()
	_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctl.draw.connect(_draw_meter)
	add_child(_ctl)

func pulse(gained: int) -> void:
	_pulse = PULSE
	_last_gain = gained

func hall_flash() -> void:
	_hall_flash = 1.2

func _process(dt: float) -> void:
	_pulse = maxf(_pulse - dt, 0.0)
	_hall_flash = maxf(_hall_flash - dt, 0.0)
	_ctl.queue_redraw()

## "12,480"
static func group(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out

## White at x1, accent from ~x2, hot red towards the cap.
static func mult_color(mult: float, cap: float) -> Color:
	var k := clampf((mult - 1.0) / maxf(cap - 1.0, 0.01), 0.0, 1.0)
	if mult <= 1.0:
		return UiStyle.TEXT_DIM
	return UiStyle.ACCENT.lerp(UiStyle.DANGER, clampf((k - 0.35) / 0.65, 0.0, 1.0))

func _draw_meter() -> void:
	if run == null or run.scorer == null:
		return
	var gs := get_node_or_null("/root/GameSettings")
	var k := clampf(_ctl.size.y / 1080.0, 0.6, 3.0) * (float(gs.get_value(&"hud_scale")) if gs != null else 1.0)
	var sc := run.scorer
	var tag := "DAILY PUSH" if not run.day_key.is_empty() else "PUSH"
	var score := group(sc.score)
	var delta := sc.score - run.best
	var comparison := "FIRST RUN"
	if not run.ranked:
		comparison = "UNRANKED"
	elif run.best > 0:
		comparison = "PB TIED" if delta == 0 else ("BEST +" + group(delta) if delta > 0 else group(-delta) + " TO PB")
	var goal := goal_line(sc)
	var tag_size := maxi(11, roundi(16 * k))
	var score_size := maxi(16, roundi(24 * k))
	var goal_size := maxi(12, roundi(18 * k))
	var pad := maxf(6.0, 10.0 * k)
	var tag_w := UiStyle.text_width(tag, tag_size)
	var score_w := UiStyle.text_width(score, score_size, UiStyle.head_font())
	var compare_w := UiStyle.text_width(comparison, tag_size)
	var gain := "+" + group(_last_gain) if _last_gain > 0 else ""
	var gain_w := UiStyle.text_width(gain, tag_size) + pad if not gain.is_empty() else 0.0
	var labels := tag_w + score_w + gain_w + compare_w + 5.0 * pad
	var width := maxf(labels + 146.0 * k, UiStyle.text_width(goal, goal_size) + 2.0 * pad)
	var center := _ctl.size.x * 0.5
	var row := Rect2(center - width * 0.5, TOP * k, width, score_size + 2.0 * pad * 0.45)
	UiStyle.hud_plate(_ctl, row, k, 0.82)
	var left := row.position.x + pad
	var sy := row.get_center().y + score_size * 0.35
	var ty := row.get_center().y + tag_size * 0.35
	UiStyle.hud_text(_ctl, tag, Vector2(left, ty), tag_size, UiStyle.TEXT_DIM)
	var sx := left + tag_w + pad
	UiStyle.hud_text(_ctl, score, Vector2(sx, sy), score_size, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.head_font())
	if _pulse > 0.0 and not gain.is_empty():
		UiStyle.hud_text(_ctl, gain, Vector2(sx + score_w + pad, ty), tag_size, Color(UiStyle.ACCENT, _pulse / PULSE))
	var compare_color := UiStyle.ACCENT if run.ranked and run.best > 0 and delta > 0 else UiStyle.TEXT_DIM
	var compare_x := row.end.x - pad - compare_w
	UiStyle.hud_text(_ctl, comparison, Vector2(compare_x, ty), tag_size, compare_color)
	var track_x := sx + score_w + gain_w + pad
	var h := maxf(5.0, roundf(8.0 * k))
	var track := Rect2(track_x, row.get_center().y - h * 0.5, compare_x - pad - track_x, h)
	var cap := maxf(1.0, run.tuning.max_mult)
	UiStyle.segments(_ctl, track, ceili(cap), sc.mult / cap, UiStyle.ACCENT)
	var hold := sc.decay01()
	if hold > 0.0:
		_ctl.draw_rect(Rect2(track.position.x, track.end.y + 2.0 * k, track.size.x * hold, maxf(1.0, k)), UiStyle.TEXT)
	var draining := sc.mult > 1.0 and sc.idle >= sc.t.hold_time
	var marker := UiStyle.DANGER if draining else UiStyle.ACCENT.lerp(UiStyle.TEXT, _hall_flash * 0.5)
	var gw := UiStyle.text_width(goal, goal_size) + 2.5 * pad
	var strip := Rect2(center - gw * 0.5, row.end.y + maxf(1.0, 2.0 * k), gw, goal_size + pad)
	UiStyle.hud_plate(_ctl, strip, k, 1.0, marker)
	UiStyle.hud_text(_ctl, goal, strip.position + Vector2(0, strip.size.y * 0.5 + goal_size * 0.35), goal_size, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, gw)

## One hall label and one action, with the current multiplier shown only during a chain.
static func goal_line(sc: PushScorer) -> String:
	if sc.mult <= 1.0:
		return "HALL %02d    Kill to start a chain" % sc.halls
	if sc.idle >= sc.t.hold_time:
		return "HALL %02d    x%.1f DROPPING    Kill now" % [sc.halls, sc.mult]
	return "HALL %02d    Kill to keep x%.1f" % [sc.halls, sc.mult]
