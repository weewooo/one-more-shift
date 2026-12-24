extends "res://game/ui/menu_page.gd"
## Result of a shared run or a 1 v 1. Both see the same table. The host starts again or goes back to the room with both.
signal leave_wanted

const Text := preload("res://game/ui/online_text.gd")
const VALUE := 150.0           ## width of one player's column

var again_button: Row
var room_button: Row
var leave_button: Button
var notice: Label
var net: Node
var _result := {}
var _friend := ""              ## his name, also after he left
var _names: Array[Label] = []

## result = {title: String, rows: [[label, value of seat 0, value of seat 1], ...]}
func setup(network: Node, result: Dictionary) -> void:
	net = network
	_result = result
	_friend = Text.name_of(Text.friend(net))
	process_mode = PROCESS_MODE_ALWAYS
	net.members_changed.connect(_refresh)

func _ready() -> void:
	super()
	(again_button if again_button.visible else leave_button).grab_focus()

func _fill() -> void:
	masthead(str(Text.mode_info(net.mode, null)[0]).to_upper())
	headline(str(_result.get("title", "RUN OVER")).to_upper().replace("   /   ", "\n"))
	var mine := int(Text.me(net).get("seat", 0))
	_names.clear()
	for i in 2:
		var l := UiStyle.heading("", px(26), UiStyle.TEXT if i == 0 else UiStyle.TEXT_DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		put(l, col + WIDE - VALUE * (2 - i) + 12, 64, VALUE - 12, 36)
		_names.append(l)
	var y := 108.0
	for line: Array in _result.get("rows", []):
		var name_label := UiStyle.label(str(line[0]), true, px(23))
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		put(name_label, col, y, WIDE - VALUE * 2, 50)
		for i in 2:
			var value := UiStyle.label(str(line[1 + (mine if i == 0 else 1 - mine)]), false, px(32))
			value.add_theme_font_override("font", UiStyle.hud_font())
			value.add_theme_color_override("font_color", UiStyle.TEXT if i == 0 else UiStyle.TEXT_DIM)
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			put(value, col + WIDE - VALUE * (2 - i), y, VALUE, 50)
		y += 50.0
	notice = sentence("", 380, 64)
	again_button = row("Again", "PLAY AGAIN", "", func() -> void: net.start(), 452, "", true)
	room_button = row("Room", "Back to the room", "", net.to_lobby, 518, "Pick another mode there. Your friend comes with you.")
	leave_button = word("Leave", "LEAVE", leave_wanted.emit, side - 4)
	again_button.visible = net.is_host()
	room_button.visible = net.is_host()
	for b: Control in [again_button, room_button]:
		b.focus_neighbor_left = b.get_path_to(leave_button)
	leave_button.focus_neighbor_right = leave_button.get_path_to(again_button)
	_refresh()

func _refresh() -> void:
	if notice == null:
		return
	var friend := Text.friend(net)
	if not friend.is_empty():
		_friend = Text.name_of(friend)
	_names[0].text = "YOU"
	_names[1].text = _friend.to_upper()
	if friend.is_empty():
		notice.text = "%s has left. Your code still works in the room." % _friend if net.is_host() else "%s has left." % _friend
	elif friend.get("state") == &"lost":
		notice.text = "%s lost the connection and is coming back." % _friend
	elif net.is_host():
		notice.text = "You decide for both of you."
	else:
		notice.text = "%s decides: play again, or back to the room." % _friend
