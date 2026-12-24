extends CanvasLayer
## Small line above the own health: who plays with me and how he is. Health and "down" come from his name tag.
const Text := preload("res://game/ui/online_text.gd")
const GROUP := &"partner_tag"
const SLOW_PING := 250         ## ms

var words := ""                ## what the line says about him, "" = healthy
var _net: Node
var _panel := Control.new()
var _shown := []

func _ready() -> void:
	layer = 1
	process_mode = PROCESS_MODE_ALWAYS
	_net = get_node("/root/Net")
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_paint)
	add_child(_panel)

func _process(_delta: float) -> void:
	var friend := Text.friend(_net)
	var tag := get_tree().get_first_node_in_group(GROUP)
	var share := -1.0
	words = ""
	if not friend.is_empty():
		match friend.get("state"):
			&"lost": words = "CONNECTION LOST"
			&"loading": words = "LOADING"
		if tag != null and words.is_empty():
			words = "DOWN" if tag.down else ("OUT" if tag.away else "")
			share = tag.health_share()
		if words.is_empty() and int(friend.get("ping_ms", 0)) > SLOW_PING:
			words = "SLOW CONNECTION"
		if Text.phase(_net) == Text.Phase.RECONNECTING:
			friend = {}            # nothing is known about him right now
	# A duel hides the health of the other one.
	_panel.visible = not friend.is_empty() and (_net.mode != &"duel" or not words.is_empty())
	var now := [friend.get("name"), words, ceili(share * 100.0), _panel.size, _net.mode, tag.down_left() if tag != null else -1]
	if now != _shown:
		_shown = now
		_panel.queue_redraw()

func _paint() -> void:
	var friend := Text.friend(_net)
	if friend.is_empty() or _shown.is_empty():
		return
	var card: Dictionary = friend.get("card", {})
	var tone := Color(str(card.get("accent", "f5a838")))
	var k := clampf(_panel.size.y / 1080.0, 0.6, 3.0) * float(GameSettings.get_value(&"hud_scale"))
	# The Zombie HUD keeps its rounds and perks right above the health.
	var at := Vector2(46.0 * k, _panel.size.y - (286.0 if _net.mode == &"zombie" else 142.0) * k)
	var fs := maxi(13, roundi(23.0 * k))
	var title := Text.name_of(friend)
	var start := at.x + 30.0 * k
	var width := UiStyle.text_width(title, fs)
	var line := ""
	if not words.is_empty():
		line = words if words != "DOWN" or int(_shown[5]) < 0 else "DOWN  %d s" % int(_shown[5])
	var inner := width + UiStyle.text_width(line, fs) + 12.0 * k if not line.is_empty() else maxf(width, 130.0 * k)
	UiStyle.hud_plate(_panel, Rect2(at + Vector2(-10, -27) * k, Vector2(inner + 54.0 * k, 47.0 * k)), k, 0.85, tone)
	Text.emblem(_panel, str(card.get("badge", "")), at + Vector2(9, -8) * k, 9.0 * k, tone)
	UiStyle.hud_text(_panel, title, Vector2(start, at.y), fs, UiStyle.TEXT)
	if not line.is_empty():
		UiStyle.hud_text(_panel, line, Vector2(start + width + 12.0 * k, at.y), fs, UiStyle.ACCENT if words in ["LOADING", "SLOW CONNECTION"] else UiStyle.DANGER)
	elif int(_shown[2]) >= 0:
		var share := float(_shown[2]) / 100.0
		var bar := Rect2(start, at.y + 8.0 * k, 130.0 * k, maxf(4.0, 6.0 * k))
		_panel.draw_rect(bar.grow(maxf(1.0, k)), Color(UiStyle.INK, 0.85))
		_panel.draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), UiStyle.DANGER if share <= 0.3 else UiStyle.VITAL)
