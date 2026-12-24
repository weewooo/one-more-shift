extends Control
## One player as a line: badge, name, what he is doing. Used in the room, on the loading screen and in the pause menu.
const Text := preload("res://game/ui/online_text.gd")

var member := {}               ## entry of Net.members, {} = free place
var host := false
var seconds := -1              ## time left to come back, shown while the state is "lost"
var empty_text := "Waiting for your friend"
var k := 1.0                   ## pixels per page pixel, 1 inside a scaled menu
var _t := 0.0
var _share := 0.0

func _init(height := 50.0, unit := 1.0) -> void:
	k = unit
	custom_minimum_size = Vector2(200, height) * k
	mouse_filter = MOUSE_FILTER_IGNORE

func show_member(value: Dictionary, is_host: bool, left := -1) -> void:
	if value.get("seat", -1) != member.get("seat", -1):
		_share = 0.0
	member = value
	host = is_host
	seconds = left
	accessibility_name = empty_text if member.is_empty() else "%s, %s" % [Text.name_of(member), status()[0]]
	queue_redraw()

## [words, colour]
func status() -> Array:
	match member.get("state", &"lobby"):
		&"loading":
			return ["%d %%" % mini(99, roundi(_share * 100.0)), UiStyle.TEXT]
		&"ready":
			return ["LOADED", UiStyle.VITAL]
		&"playing":
			return ["PLAYING", UiStyle.VITAL]
		&"unknown":
			return ["NO CONTACT", UiStyle.TEXT_DIM]
		&"lost":
			return ["CONNECTION LOST" if seconds < 0 else "CONNECTION LOST  %d s" % seconds, UiStyle.DANGER]
	return ["READY", UiStyle.VITAL] if member.get("ready", false) else ["HERE", UiStyle.TEXT]

func _process(delta: float) -> void:
	_t += delta
	_share = maxf(_share, lerpf(_share, float(member.get("loading", 0.0)), 1.0 - exp(-8.0 * delta)))
	if member.is_empty() or member.get("state") == &"loading":
		queue_redraw()

func _draw() -> void:
	var h := size.y
	var body := UiStyle.body_font()
	var hud := UiStyle.hud_font()
	var fs := roundi(23 * k)
	var small := roundi(18 * k)
	var base := roundf(h * 0.5 + fs * 0.34)
	if member.is_empty():
		for i in 3:
			UiStyle.leaning(self, Rect2(i * 9.0 * k, h * 0.5 - 9.0 * k, 12 * k, 18 * k), Color(UiStyle.ACCENT, 0.25 + 0.65 * maxf(0.0, sin(_t * 5.0 - i))))
		draw_string(body, Vector2(roundf(44 * k), base), empty_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 44 * k, fs, UiStyle.TEXT_DIM)
		return
	var card: Dictionary = member.get("card", {})
	var tone := Color(str(card.get("accent", member.get("accent", "f5a838"))))
	Text.emblem(self, str(card.get("badge", member.get("badge", ""))), Vector2(14 * k, h * 0.5), 10.0 * k, tone)
	var words := status()
	var state := UiStyle.text_width(words[0], roundi(22 * k), hud)
	draw_string(hud, Vector2(roundf(size.x - state), roundf(h * 0.5 + 22 * k * 0.34)), words[0], HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(22 * k), words[1])
	var room := size.x - state - 60 * k
	var title := Text.name_of(member)
	while fs > small and UiStyle.text_width(title, fs, body) > room:
		fs -= 1
	draw_string(body, Vector2(roundf(44 * k), base), title, HORIZONTAL_ALIGNMENT_LEFT, room, fs, UiStyle.TEXT)
	var tags := PackedStringArray(["you"] if member.get("local", false) else [])
	if not member.get("local", false) and int(member.get("ping_ms", 0)) > 0:
		tags.append("%d ms" % int(member.ping_ms))
	var pen := 44 * k + UiStyle.text_width(title, fs, body) + 14 * k
	var note := "  ·  ".join(tags)
	if pen + UiStyle.text_width(note, small, body) < size.x - state - 12 * k:
		draw_string(body, Vector2(roundf(pen), base), note, HORIZONTAL_ALIGNMENT_LEFT, -1, small, UiStyle.TEXT_DIM)
	if member.get("state") in [&"loading", &"ready"]:
		var share := _share if member.state == &"loading" else 1.0
		var line := maxf(1.0, roundf(2 * k))
		draw_rect(Rect2(0, h - line, size.x, line), Color(UiStyle.TEXT, 0.22))
		draw_rect(Rect2(0, h - line, roundf(size.x * share), line), UiStyle.ACCENT if share < 1.0 else UiStyle.VITAL)
