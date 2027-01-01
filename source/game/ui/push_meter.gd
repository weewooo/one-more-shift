class_name PushMeter
extends CanvasLayer
## The upper segments show Push multiplier progress. The slim underline counts down the hold time.
## Owned by PushRun (game/modes/push_run.gd).

const TOP := 18.0
const PULSE := 0.35
const Juice := preload("res://game/fx/juice.gd")
const Sound := preload("res://game/fx/juice_sound.gd")

var run: PushRun
var _ctl: Control
var _pulse := 0.0
var _hall_flash := 0.0
var _last_gain := 0
var _mult := 1.0            ## multiplier of the last frame, to notice steps
var _gain_t := 9.0          ## s since it went up
var _gain_from := 1.0
var _warned := false
var _warn_t := 9.0
var _lost_t := 9.0          ## s since it was lost, `_lost_from` = what was there
var _lost_from := 1.0
var _clear_t := 9.0         ## s since the last enemy of a hall
var _clear_hall := 0
var _enter_t := 9.0         ## s since a new hall
var _enter_waits := false

func _ready() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ctl = Control.new()
	_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctl.draw.connect(_draw_meter)
	add_child(_ctl)
	add_to_group(&"push_meter")

## The last enemy of a hall is down (fx/juice_body.gd): the line under the score says so for a moment.
func hall_clear(hall: int) -> void:
	_clear_t = 0.0
	_clear_hall = hall

func pulse(gained: int) -> void:
	_pulse = PULSE
	_last_gain = gained

func hall_flash() -> void:
	_hall_flash = 1.2
	if Juice.on(&"hall"):
		_enter_waits = true

## Steps of the multiplier: up, about to run out, lost. Only seen from outside, the rules stay in PushScorer.
func _watch_chain(dt: float) -> void:
	for key: StringName in [&"_gain_t", &"_warn_t", &"_lost_t", &"_clear_t", &"_enter_t"]:
		set(key, float(get(key)) + dt)
	if _enter_waits and _clear_t >= Juice.CLEAR_END:
		_enter_waits = false
		_enter_t = 0.0
		Sound.play(&"juice_relay_up", 0.91, -1.0)
		Juice.pad(&"hall")
	if run == null or run.scorer == null:
		return
	var sc := run.scorer
	var hold := sc.t.hold_time - sc.idle
	if sc.mult > _mult + 0.001:
		if Juice.on(&"chain"):
			_gain_from = _mult
			_gain_t = 0.0
			_lost_t = 9.0
			Sound.drop(&"juice_relay_up")
			if _clear_t > 0.3 and not _enter_waits:      # the bell of an empty hall and the new hall speak for themselves
				Sound.play(&"juice_relay_up", 1.0, 0.0, 0.035)
				Juice.pad(&"gain")
		_warned = false
	elif sc.mult <= 1.0 and _mult > 1.0:
		if Juice.on(&"chain"):
			_lost_from = _drain_from
			_lost_t = 0.0
			Sound.play(&"juice_relay_down", 0.82, 2.0)
			Juice.pad(&"lost")
	if sc.mult > 1.0:
		if hold > Juice.WARN_LEFT:
			_warned = false
			_drain_from = sc.mult
		elif not _warned:
			_warned = true
			_warn_t = 0.0
			if Juice.on(&"chain"):
				Sound.play(&"juice_relay_down", 1.12, -2.0)
				Juice.pad(&"warn")
	_mult = sc.mult

var _drain_from := 1.0

func _process(dt: float) -> void:
	_watch_chain(dt)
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
	var tag := run.title()
	var score := group(sc.score)
	var delta := sc.score - run.best
	var comparison := "FIRST RUN"
	if not run.ranked:
		comparison = "UNRANKED"
	elif run.best > 0:
		comparison = "LEVEL WITH BEST" if delta == 0 else ("BEST +" + group(delta) if delta > 0 else group(-delta) + " TO BEST")
	var goal := goal_line(sc, run != null and run.get("mode") == &"push")
	var tag_size := maxi(11, roundi(16 * k))
	var score_size := maxi(16, roundi(24 * k))
	var goal_size := maxi(12, roundi(18 * k))
	var pad := maxf(6.0, 10.0 * k)
	var tag_w := UiStyle.text_width(tag, tag_size)
	var score_w := UiStyle.text_width(score, score_size, UiStyle.head_font())
	var compare_w := UiStyle.text_width(comparison, tag_size)
	var gain := "+" + group(_last_gain) if _last_gain > 0 else ""
	var gain_w := UiStyle.text_width(gain, tag_size) + pad if not gain.is_empty() else 0.0
	var still: bool = gs != null and gs.get_value(&"flash_reduction") == true
	var lively := Juice.on(&"chain")
	var times := "x%.1f" % sc.mult
	var times_w := UiStyle.text_width("x8.8", score_size, UiStyle.head_font()) + pad if lively else 0.0     # always kept free: the plate must not jump
	var labels := tag_w + score_w + gain_w + times_w + compare_w + 5.0 * pad
	var width := maxf(labels + 146.0 * k, UiStyle.text_width(goal, goal_size) + 2.0 * pad)
	var center := _ctl.size.x * 0.5
	var row := Rect2(center - width * 0.5, TOP * k, width, score_size + 2.0 * pad * 0.45)
	UiStyle.hud_plate(_ctl, row, k, 0.82)
	var left := row.position.x + pad
	var sy := row.get_center().y + score_size * 0.35
	var ty := row.get_center().y + tag_size * 0.35
	UiStyle.hud_text(_ctl, tag, Vector2(left, ty), tag_size, UiStyle.TEXT_DIM)
	var sx := left + tag_w + pad
	var hop := 0.0 if still or not lively else 2.0 * k * Juice.motion() * (1.0 - Juice.out((PULSE - _pulse) / 0.09))
	UiStyle.hud_text(_ctl, score, Vector2(sx, sy - hop), score_size, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.head_font())
	if _pulse > 0.0 and not gain.is_empty():
		UiStyle.hud_text(_ctl, gain, Vector2(sx + score_w + pad, ty), tag_size, Color(UiStyle.ACCENT, _pulse / PULSE))
	var compare_color := UiStyle.ACCENT if run.ranked and run.best > 0 and delta > 0 else UiStyle.TEXT_DIM
	var compare_x := row.end.x - pad - compare_w
	UiStyle.hud_text(_ctl, comparison, Vector2(compare_x, ty), tag_size, compare_color)
	var track_x := sx + score_w + gain_w + pad
	var h := maxf(5.0, roundf(8.0 * k))
	var track := Rect2(track_x, row.get_center().y - h * 0.5, compare_x - pad - times_w - track_x, h)
	var cap := maxf(1.0, run.tuning.max_mult)
	var level := sc.mult
	if lively and _gain_t < 0.1 and not still:
		level = lerpf(_gain_from, sc.mult, Juice.out(_gain_t / 0.1))
	UiStyle.segments(_ctl, track, ceili(cap), level / cap, UiStyle.ACCENT)
	var hold := sc.decay01()
	if lively:
		_draw_chain(track, cap, times, Vector2(track.end.x + pad, sy), score_size, k, hold, still)
	elif hold > 0.0:
		_ctl.draw_rect(Rect2(track.position.x, track.end.y + 2.0 * k, track.size.x * hold, maxf(1.0, k)), UiStyle.TEXT)
	var draining := sc.mult > 1.0 and sc.idle >= sc.t.hold_time
	var marker := UiStyle.DANGER if draining else UiStyle.ACCENT.lerp(UiStyle.TEXT, _hall_flash * 0.5)
	if _clear_t < Juice.CLEAR_END:
		_draw_clear(center, row.end.y + maxf(1.0, 2.0 * k), k, still)
		return
	var gw := UiStyle.text_width(goal, goal_size) + 2.5 * pad
	var drop := 0.0 if still else Juice.ENTER_SLIDE * k * Juice.motion() * (1.0 - Juice.out(_enter_t / Juice.ENTER_TIME))
	var strip := Rect2(center - gw * 0.5, row.end.y + maxf(1.0, 2.0 * k) - drop, gw, goal_size + pad)
	UiStyle.hud_plate(_ctl, strip, k, 1.0, marker)
	UiStyle.hud_text(_ctl, goal, strip.position + Vector2(0, strip.size.y * 0.5 + goal_size * 0.35), goal_size, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, gw)

## The figure itself, the rest of the hold time as a line, the red last segment, and what falls down when it is lost.
func _draw_chain(track: Rect2, cap: float, times: String, at: Vector2, size: int, k: float, hold: float, still: bool) -> void:
	var count := ceili(cap)
	var gap := maxf(1.0, roundf(track.size.y * 0.28))
	var step := (track.size.x + gap) / count
	var sc := run.scorer
	var line := maxf(2.0, 2.0 * k)
	if hold > 0.0:
		_ctl.draw_rect(Rect2(track.position.x, track.end.y + 2.0 * k, track.size.x * hold, line), UiStyle.TEXT)
	if sc.mult > 1.0:
		if _warned:
			var last := ceili(sc.mult) - 1
			var red := 1.0 if still else smoothstep(0.0, 0.1, _warn_t)
			var pull := 0.0 if still else 4.0 * k * Juice.motion() * (_warn_t / 0.08 if _warn_t < 0.08 else maxf(0.0, 1.0 - (_warn_t - 0.08) / 0.1))
			var w := (step - gap) * clampf(sc.mult - last, 0.0, 1.0)
			_ctl.draw_rect(Rect2(track.position.x + last * step, track.position.y, maxf(1.0, w - pull), track.size.y), Color(UiStyle.DANGER, red))
		var grow := 1.0 if still else Juice.pop(_gain_t, Juice.GAIN_POP * Juice.motion(), Juice.GAIN_UP, Juice.GAIN_DOWN)
		var tint := UiStyle.DANGER if sc.idle >= sc.t.hold_time else UiStyle.ACCENT
		_ctl.draw_set_transform(at + Vector2(0, -size * 0.35), 0.0, Vector2.ONE * grow)
		UiStyle.hud_text(_ctl, times, Vector2(0, size * 0.35), size, tint, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.head_font())
		_ctl.draw_set_transform(Vector2.ZERO)
	elif _lost_t < Juice.LOST_TIME:
		var t := _lost_t / Juice.LOST_TIME
		var fall := 0.0 if still else Juice.LOST_DROP * k * Juice.motion() * t * t
		for i in ceili(_lost_from):
			var w := (step - gap) * clampf(_lost_from - i, 0.0, 1.0)
			_ctl.draw_rect(Rect2(track.position.x + i * step, track.position.y + fall, w, track.size.y), Color(UiStyle.DANGER, 1.0 - t))

func _draw_clear(center: float, y: float, k: float, still: bool) -> void:
	var text := "HALL %02d CLEAR" % _clear_hall
	var size := maxi(15, roundi(24.0 * k))
	var a := 1.0 - clampf((_clear_t - Juice.CLEAR_HOLD) / (Juice.CLEAR_END - Juice.CLEAR_HOLD), 0.0, 1.0)
	if still:
		a *= clampf(_clear_t / 0.08, 0.0, 1.0)
	var way := 1.0 if still else Juice.out(_clear_t / 0.18)
	var w := UiStyle.text_width(text, size, UiStyle.head_font()) + 40.0 * k
	var r := Rect2(center - w * 0.5, y, w, size + 14.0 * k)
	UiStyle.hud_plate(_ctl, r, k, a)
	_ctl.draw_rect(Rect2(r.position, Vector2(5.0 * k * way, r.size.y)), Color(UiStyle.ACCENT, a))
	_ctl.draw_rect(Rect2(r.position.x, r.end.y - 3.0 * k, r.size.x * way, 3.0 * k), Color(UiStyle.ACCENT, a))
	UiStyle.hud_text(_ctl, text, Vector2(r.position.x, r.get_center().y + size * 0.35), size, Color(UiStyle.TEXT, a), HORIZONTAL_ALIGNMENT_CENTER, w, UiStyle.head_font())

## The hall and what to do: the way on and what pays (a plain body shot never does, docs/SCORING.md), during a chain the multiplier.
static func goal_line(sc: PushScorer, runs := false) -> String:
	if sc.mult <= 1.0:
		return "HALL %02d    Next: hall %02d    Headshots and wall kicks score" % [sc.halls, sc.halls + 1]
	if sc.idle >= sc.t.hold_time:
		return "HALL %02d    x%.1f DROPPING    %s now" % [sc.halls, sc.mult, "Run or kill" if runs else "Kill"]
	return "HALL %02d    %s to keep x%.1f" % [sc.halls, "Run or kill" if runs else "Kill", sc.mult]
