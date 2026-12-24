extends CanvasLayer
## What a match for two needs to say about the other side: he lost the connection, is coming back, left, or is back.
## Only listens to Net. Lives above the scenes from the first shared second until the session ends.
const Text := preload("res://game/ui/online_text.gd")
const NAME := "OnlineBanner"
const NEWS := 3.5              ## seconds a message stays when nothing is wrong any more

var title := ""                ## empty = nothing to say
var text := ""
var tone := UiStyle.ACCENT
var share := -1.0              ## time left to come back, 1 to 0
var net: Node

var _panel := Control.new()
var _last := &""               ## last known state of the friend
var _friend := "Your friend"
var _until := 0.0
var _was_here := false         ## he played before, so his return is "back" and not "in"
var _clock := 0.0
var _own_lost := false         ## this PC lost the line, so the friend only seems to be gone
var _quiet_until := 0.0        ## after the own return his return is no news
var _longest := 1.0
var _alpha := 0.0

static func show_on(tree: SceneTree) -> void:
	if tree.root.has_node(NAME):
		return
	var layer: CanvasLayer = (load("res://game/ui/online_banner.gd") as GDScript).new()
	layer.name = NAME
	tree.root.add_child.call_deferred(layer)

func _init() -> void:
	layer = 11                 # above the pause menu, UiRoot hides it behind full pages
	process_mode = PROCESS_MODE_ALWAYS

func _ready() -> void:
	net = get_node("/root/Net")
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_paint)
	add_child(_panel)
	net.members_changed.connect(_members)
	net.phase_changed.connect(_phase_changed)
	_last = Text.friend(net).get("state", &"gone")
	_was_here = _last == &"playing"
	_friend = Text.name_of(Text.friend(net))

func _phase_changed(phase: int) -> void:
	visible = true
	if phase in [Text.Phase.OFF, Text.Phase.LOBBY]:
		queue_free()
	elif phase == Text.Phase.RECONNECTING:
		_own_lost = true
	elif phase == Text.Phase.PLAYING and _own_lost:
		_own_lost = false
		_quiet_until = _clock + 1.0
		_news("YOU ARE BACK", "Your weapons and points are still yours.")

func _members() -> void:
	var friend := Text.friend(net)
	var state: StringName = friend.get("state", &"gone")
	if not friend.is_empty():
		_friend = Text.name_of(friend)
	if state == _last:
		return
	if state != &"gone" and (_own_lost or _clock < _quiet_until):
		_last = state
		return
	if state == &"playing":
		_news("%s IS BACK" % _friend.to_upper() if _was_here else "%s IS IN" % _friend.to_upper(), "")
	elif state == &"gone" and Text.phase(net) == Text.Phase.PLAYING:
		_say("%s LEFT" % _friend.to_upper(), "You can play on. Your code still works, the pause menu copies it.", UiStyle.ACCENT)
		_until = _clock + NEWS * 2.0
	_was_here = state != &"gone" and (_was_here or state == &"playing")
	_last = state
	_longest = 1.0

func _say(head: String, body: String, colour: Color) -> void:
	title = head
	text = body
	tone = colour
	share = -1.0
	_until = INF

func _news(head: String, body: String) -> void:
	_say(head, body, UiStyle.VITAL)
	_until = _clock + NEWS

func _process(delta: float) -> void:
	_clock += delta
	var left: float = net.seconds_left
	_longest = maxf(_longest, left)
	if Text.phase(net) == Text.Phase.RECONNECTING:
		_say("CONNECTION LOST", "Reconnecting by itself. Your place is safe for %d s." % ceili(left), UiStyle.DANGER)
		share = left / _longest
	elif _last == &"lost" and _clock >= _quiet_until:
		_say("%s LOST THE CONNECTION" % _friend.to_upper(), "The game keeps their place" + (" for %d s." % ceili(left) if left > 0.0 else ".") + " You can play on.", UiStyle.DANGER)
		share = left / _longest if left > 0.0 else -1.0
	elif _last == &"loading":
		_say("%s IS LOADING" % _friend.to_upper(), "%d %%" % roundi(float(Text.friend(net).get("loading", 0.0)) * 100.0), UiStyle.ACCENT)
	elif _until == INF or _clock >= _until:
		title = ""
	_alpha = move_toward(_alpha, 0.0 if title.is_empty() else 1.0, delta * 6.0)
	_panel.visible = _alpha > 0.0
	if _panel.visible:
		_panel.queue_redraw()

func _paint() -> void:
	if title.is_empty():
		return
	var view := _panel.size
	var k := clampf(view.y / 1080.0, 0.6, 3.0) * float(GameSettings.get_value(&"hud_scale"))
	var big := int(34 * k)
	var small := int(23 * k)
	var body := UiStyle.body_font()
	var width := maxf(UiStyle.text_width(title, big, UiStyle.head_font()), UiStyle.text_width(text, small, body)) + 64.0 * k
	var height := (92.0 if not text.is_empty() else 58.0) * k
	var r := Rect2((view.x - width) * 0.5, view.y * 0.235, width, height)
	UiStyle.hud_plate(_panel, r, k, _alpha, tone)
	UiStyle.hud_text(_panel, title, r.position + Vector2(0, 42 * k), big, Color(tone, _alpha), HORIZONTAL_ALIGNMENT_CENTER, width, UiStyle.head_font())
	if not text.is_empty():
		UiStyle.hud_text(_panel, text, r.position + Vector2(0, 74 * k), small, Color(UiStyle.TEXT, _alpha), HORIZONTAL_ALIGNMENT_CENTER, width, body)
	if share >= 0.0:
		_panel.draw_rect(Rect2(r.position + Vector2(0, height - 4 * k), Vector2(width * clampf(share, 0.0, 1.0), 4 * k)), Color(tone, _alpha))
