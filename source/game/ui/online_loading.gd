extends CanvasLayer
## Shared loading screen for two: both names, both bars, a plain sentence, and a way out at any time.
## Lives above the scenes from the moment the loading starts until Net reports that both play. Nobody is dropped here.
const Text := preload("res://game/ui/online_text.gd")
const Member := preload("res://game/ui/online_member.gd")
const Banner := preload("res://game/ui/online_banner.gd")
const Art := preload("res://game/ui/loading_art.gd")
const NAME := "OnlineLoading"
const PATIENCE := 8.0          ## seconds one side waits before the screen explains why
const TITLE := "res://game/ui/title_screen.tscn"

var own_share := 0.0           ## set by shift_loading.gd while it reads the scene
var notice := Text.wrapped("", 20, false)
var cancel := Button.new()
var net: Node

var _view: Control             ## picture, name and tip, drawn by shift_loading.gd
var _rows: Array[Member] = []
var _heading := UiStyle.heading("", 17, UiStyle.TEXT_DIM)
var _tip := ""
var _art: Art
var _frames := -1              ## frames the new world still needs before this PC counts as loaded
var _world_time := 0.0
var _waiting := 0.0
var _leaving := false
var _asked := false            ## first press of the way out only asks

static func show_on(tree: SceneTree, tip: String, art: Art) -> CanvasLayer:
	var old := tree.root.get_node_or_null(NAME)
	if old != null:
		old.name = NAME + "Old"
		old.queue_free()
	var layer: CanvasLayer = (load("res://game/ui/online_loading.gd") as GDScript).new()
	layer.name = NAME
	layer._tip = tip
	layer._art = art
	# The scene tree is busy while a scene enters it.
	tree.root.add_child.call_deferred(layer)
	return layer

func _init() -> void:
	layer = 120
	process_mode = PROCESS_MODE_ALWAYS

func _ready() -> void:
	net = get_node("/root/Net")
	_view = (load("res://game/ui/shift_loading.gd") as GDScript).new()
	_view._cover_only = true
	_view.bare = true
	_view._tip = _tip
	_view._art = _art
	_view._mode = _art.mode
	_view.theme = UiStyle.make_theme()
	add_child(_view)
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_view.add_child(_heading)
	for i in 2:
		var line := Member.new()
		_view.add_child(line)
		_rows.append(line)
	_view.add_child(notice)
	cancel.flat = true
	cancel.alignment = HORIZONTAL_ALIGNMENT_LEFT
	cancel.add_theme_font_override("font", UiStyle.head_font())
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		cancel.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	cancel.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	for tone in ["font_hover_color", "font_focus_color"]:
		cancel.add_theme_color_override(tone, UiStyle.ACCENT)
	cancel.pressed.connect(_cancel)
	_view.add_child(cancel)
	_view.resized.connect(_fit)
	_fit()
	net.phase_changed.connect(_phase_changed)
	net.started.connect(_lift)
	_refresh()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_phase_changed(net.phase)

## Everything in the column of the loading screen, at its real size on every window.
func _fit() -> void:
	var unit := minf(_view.size.x / 1280.0, _view.size.y / 720.0)
	if unit <= 0.0:
		return
	var x := Art.column_x(_view.size / unit)
	var y := 150.0
	for item: Array in [[_heading, 24.0, 17], [_rows[0], 52.0, 0], [_rows[1], 52.0, 0], [notice, 96.0, 20], [cancel, 34.0, 20]]:
		var c: Control = item[0]
		if item[2] > 0:
			c.add_theme_font_size_override("font_size", roundi(item[2] * unit))
		if c is Member:
			c.k = unit
			c.custom_minimum_size = Vector2.ZERO
		if c == cancel:
			y = 650.0
		elif c == notice:
			y += 14.0
		c.position = (Vector2(x, y) * unit).round()
		c.size = (Vector2(Art.COLUMN, item[1]) * unit).round()
		y += item[1] + 8.0

## shift_loading.gd opens the scene now. The world counts as loaded when it stood for some frames.
func world_next(frames: int) -> void:
	own_share = 0.8
	await get_tree().scene_changed
	_frames = frames

func _process(delta: float) -> void:
	if _leaving:
		return
	_art.advance(delta, own_share)
	_view.queue_redraw()
	if _frames > 0:
		_frames -= 1
	elif _frames == 0:
		# The new world can ask for more graphics, both wait for that as well.
		var tree := get_tree()
		own_share = 1.0 if _view.warm_ready(tree) else maxf(own_share, 0.8 + 0.19 * _view.warm_share(tree))
	if Text.phase(net) == Text.Phase.LOADING:
		net.report_loading(own_share)
	_refresh()
	_explain(delta)

func _refresh() -> void:
	_heading.text = "LOADING FOR BOTH OF YOU" if not Text.friend(net).is_empty() else "LOADING"
	if not _asked:
		cancel.text = "%s   [%s]" % ["BACK TO THE ROOM" if net.is_host() else "LEAVE", "B" if ToggleState.using_pad else "Esc"]
	_rows[0].show_member(Text.me(net), net.is_host())
	_rows[1].show_member(Text.friend(net), not net.is_host(), _seconds())

func _seconds() -> int:
	return ceili(net.seconds_left) if net.seconds_left > 0.0 else -1

func _explain(delta: float) -> void:
	var own := Text.me(net)
	var friend := Text.friend(net)
	var title := Text.name_of(friend)
	var own_done: bool = own.get("state") in [&"ready", &"playing"]
	var friend_done: bool = friend.get("state") in [&"ready", &"playing"]
	_waiting = _waiting + delta if own_done != friend_done else 0.0
	if friend.get("state") == &"lost":
		notice.text = "%s lost the connection and is coming back. The game waits." % title
	elif friend.is_empty():
		notice.text = "Your friend is not here right now. You can go back and wait for them."
	elif own_done and friend_done:
		notice.text = "Both ready. Here we go."
	elif own_done:
		notice.text = "%s's PC needs a little longer. The game waits for both of you." % title if _waiting > PATIENCE else "You are ready. Waiting for %s." % title
	elif friend_done:
		notice.text = "Your PC needs a little longer. %s waits, nothing is lost." % title if _waiting > PATIENCE else "%s is ready. Your PC is still loading." % title
	else:
		notice.text = "The game starts when both of you are ready."
	var note: String = _view.warm_note(get_tree())
	if not note.is_empty() and not own_done:
		notice.text = note + ("" if friend.is_empty() else " %s waits for you." % title if friend_done else "")

func _phase_changed(phase: int) -> void:
	if phase == Text.Phase.PLAYING:
		_lift()
	elif phase in [Text.Phase.OFF, Text.Phase.LOBBY] and not _leaving:
		_leaving = true
		_to_title()

func _lift() -> void:
	if _leaving:
		return
	_leaving = true
	Banner.show_on(get_tree())
	for i in 2:
		await get_tree().process_frame
	queue_free()

## Host: both go back to the room. Guest: only he leaves, the host keeps the room.
func _cancel() -> void:
	cancel.disabled = true
	notice.text = "One moment."
	if net.is_host():
		net.to_lobby()
	else:
		net.leave()

## Net loads the title by itself. This only makes sure that nobody stays behind an old picture.
func _to_title() -> void:
	for i in 120:
		await get_tree().process_frame
		var scene := get_tree().current_scene
		if scene != null and scene.scene_file_path == TITLE:
			queue_free()
			return
		if i == 30 and not get_tree().has_meta(&"shift_loading_request") \
				and (scene == null or scene.scene_file_path != "res://game/ui/shift_loading.tscn"):
			get_tree().paused = false
			get_tree().change_scene_to_file(TITLE)
	queue_free()

## The button has no focus at first, so that a hasty Enter does not end the loading.
func _input(event: InputEvent) -> void:
	if _leaving or not visible or not (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		return
	get_viewport().set_input_as_handled()
	if _asked:
		_cancel()
		return
	_asked = true
	cancel.text = "STOP LOADING?"
	cancel.grab_focus()
