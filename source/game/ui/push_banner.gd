extends CanvasLayer
## Short messages of the straight Push chain: sector and theme at its first door, elite halls, the gun locker, the hall
## without light, the countdown of the hunters. One plate under the score meter, never two at once.

const Juice := preload("res://game/fx/juice.gd")
const Sound := preload("res://game/fx/juice_sound.gd")
const SHOW := 4.2
const FADE := 0.35

var _enc: PushEncounters
var _ctl: Control
var _title := ""
var _text := ""
var _tint := Color.WHITE
var _left := 0.0
var _age := 0.0
var _room := -1                ## room the player stands in
var _waiting := ""             ## "locker" or "dark": said as soon as the plate is free, while he is still there
var _told := -1                ## room whose locker or darkness another line has already named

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
		show_line("SECTOR %d   /   %s" % [n, theme], text + _also(&"locker", "   Gun locker here: take one of two."), UiStyle.ACCENT))
	enc.elite_entered.connect(func(hall: int) -> void:
		show_line("HALL %02d   /   ELITE" % hall, "Take out the brute for the bounty." + _also(&"blackout", "   The lights go out."), UiStyle.DANGER))
	enc.hunters_arrived.connect(func(group: int) -> void:
		show_line("HUNTERS", "They come through the door behind you. Move on to lose them." if group == 1 else "Three more behind you.", UiStyle.DANGER, 2.8))

## Two things at one door share the line: a sprint through the locker room is shorter than the sector message.
func _also(what: StringName, text: String) -> String:
	var idx: int = _enc.streamer.cur
	var info: Array = _enc.route().info
	if idx < 0 or idx >= info.size() or not info[idx][what]:
		return ""
	_told = idx
	return text

## Read from the rooms and not from the host, so both players get it in the room they stand in.
func _look_around() -> void:
	if not is_instance_valid(_enc) or not is_instance_valid(_enc.streamer) or _enc.streamer.gen == null:
		return
	var idx: int = _enc.streamer.cur
	var info: Array = _enc.route().info
	if idx != _room and idx >= 0 and idx < info.size():
		_waiting = "" if idx < _room else ("locker" if info[idx].locker else ("dark" if info[idx].blackout else ""))
		_room = idx
	if _told == _room:
		_waiting = ""
	if _waiting == "" or _left > 0.0:
		return
	if _waiting == "dark":
		show_line("LIGHTS OUT", "Your lamp comes on by itself.", UiStyle.DANGER, 2.8)
	else:
		var box: Node = _enc.fixtures.lockers.get(idx) if _enc.fixtures != null else null
		if box == null:
			return                              # it is still being built
		if not box.used:
			show_line("GUN LOCKER", "Take one of the two guns.", UiStyle.ACCENT, 2.8)
	_waiting = ""

func show_line(title: String, text: String, tint: Color, seconds := SHOW) -> void:
	_title = title
	_text = text
	_tint = tint
	_left = seconds
	_age = 0.0
	if not Juice.on(&"hall"):
		return
	if tint == UiStyle.DANGER:                 # a threat: the gate falls twice
		Sound.play(&"juice_gate_strike")
		Sound.play(&"juice_gate_strike", 0.88, -4.0, 0.12)
		Juice.pad(&"threat")
	else:
		Sound.play(&"juice_press_lock", 1.0, -1.0)
		if title.begins_with("SECTOR"):
			Sound.play(&"juice_hall_bell", 0.85, -5.0, 0.095)
		Juice.pad(&"sector")

## Seconds until the first group, or -1 when nothing has to be shown.
func countdown() -> float:
	if not is_instance_valid(_enc) or _enc.hunts > 0 or _enc.streamer.cur == 0:
		return -1.0
	var left := _enc._next_hunt - _enc.hall_time
	return left if left <= PushEncounters.Rules.HUNT_WARN and left > 0.0 else -1.0

func _process(dt: float) -> void:
	_age += dt
	_left = maxf(0.0, _left - dt)
	_look_around()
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
		if Juice.on(&"hall") and not HudFeedback.reduced():
			top -= Juice.PLATE_SLIDE * k * Juice.motion() * (1.0 - Juice.out(_age / Juice.PLATE_TIME))
			a = minf(clampf(_age / 0.06, 0.0, 1.0), clampf(_left / FADE, 0.0, 1.0))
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
