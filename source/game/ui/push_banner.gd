extends CanvasLayer
## Short messages of the straight Push chain: sector and theme at its first door, elite halls, the countdown of the
## hunters. One plate under the score meter, never two at once.

const SHOW := 4.2
const FADE := 0.35

var _enc: PushEncounters
var _ctl: Control
var _title := ""
var _text := ""
var _tint := Color.WHITE
var _left := 0.0
var _age := 0.0

func _ready() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ctl = Control.new()
	_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctl.draw.connect(_paint)
	add_child(_ctl)

func listen(enc: PushEncounters) -> void:
	_enc = enc
	enc.sector_entered.connect(func(n: int, theme: String, text: String) -> void:
		show_line("SECTOR %d   /   %s" % [n, theme], text, UiStyle.ACCENT))
	enc.elite_entered.connect(func(hall: int) -> void:
		show_line("HALL %02d   /   ELITE" % hall, "Take out the brute for the bounty.", UiStyle.DANGER))
	enc.hunters_arrived.connect(func(group: int) -> void:
		show_line("HUNTERS", "They come through the door behind you. Move on to lose them." if group == 1 else "Three more behind you.", UiStyle.DANGER, 2.8))

func show_line(title: String, text: String, tint: Color, seconds := SHOW) -> void:
	_title = title
	_text = text
	_tint = tint
	_left = seconds
	_age = 0.0

## Seconds until the first group, or -1 when nothing has to be shown.
func countdown() -> float:
	if not is_instance_valid(_enc) or _enc.hunts > 0 or _enc.streamer.cur == 0:
		return -1.0
	var left := _enc._next_hunt - _enc.hall_time
	return left if left <= PushEncounters.Rules.HUNT_WARN and left > 0.0 else -1.0

func _process(dt: float) -> void:
	_age += dt
	_left = maxf(0.0, _left - dt)
	_ctl.queue_redraw()

func _paint() -> void:
	var gs := get_node_or_null("/root/GameSettings")
	var k := clampf(_ctl.size.y / 1080.0, 0.6, 3.0) * (float(gs.get_value(&"hud_scale")) if gs != null else 1.0)
	var top := 118.0 * k
	if _left > 0.0:
		var a := minf(clampf(_age / FADE, 0.0, 1.0), clampf(_left / FADE, 0.0, 1.0))
		var big := maxi(16, roundi(30 * k))
		var small := maxi(12, roundi(19 * k))
		var pad := 16.0 * k
		var w := maxf(UiStyle.text_width(_title, big, UiStyle.head_font()), UiStyle.text_width(_text, small)) + 2.0 * pad
		var r := Rect2((_ctl.size.x - w) * 0.5, top, w, big + small + 1.7 * pad)
		_ctl.modulate.a = a
		UiStyle.hud_plate(_ctl, r, k, 1.0, _tint)
		UiStyle.hud_text(_ctl, _title, r.position + Vector2(0, pad * 0.55 + big * 0.82), big, _tint, HORIZONTAL_ALIGNMENT_CENTER, w, UiStyle.head_font())
		UiStyle.hud_text(_ctl, _text, r.position + Vector2(0, pad * 0.95 + big + small * 0.82), small, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, w)
		return
	_ctl.modulate.a = 1.0
	var left := countdown()
	if left < 0.0:
		return
	var text := "HUNTERS IN %d" % ceili(left)
	var size := maxi(13, roundi(22 * k))
	var w := UiStyle.text_width(text, size, UiStyle.head_font()) + 32.0 * k
	var r := Rect2((_ctl.size.x - w) * 0.5, top, w, size + 14.0 * k)
	UiStyle.hud_plate(_ctl, r, k, 1.0, UiStyle.DANGER)
	_ctl.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(left / PushEncounters.Rules.HUNT_WARN, 0.0, 1.0), 3.0 * k)), UiStyle.DANGER)
	UiStyle.hud_text(_ctl, text, r.position + Vector2(0, 7.0 * k + size * 0.82), size, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, w, UiStyle.head_font())
