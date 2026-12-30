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
## A 1 v 1 adds winner: seat and rounds: "0110", the seat that won each round.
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
	var mine := int(Text.me(net).get("seat", 0))
	_names.clear()
	var rows: Array = _result.get("rows", [])
	var top := 64.0
	if _result.has("winner"):
		_fill_duel(mine)
		rows = rows.filter(func(line: Array) -> bool: return str(line[0]) != "Points")
		var duel: Node = net.crew.get_node_or_null(^"Duel") if is_instance_valid(net.get("crew")) else null
		if duel != null:                 # each PC only counts its own trigger
			rows.append(["Your shots", duel._shots[mine], ""] if mine == 0 else ["Your shots", "", duel._shots[mine]])
		top = 226.0
	else:
		headline(str(_result.get("title", "RUN OVER")).to_upper().replace("   /   ", "\n"))
	for i in 2:
		var l := UiStyle.heading("", px(26), UiStyle.TEXT if i == 0 else UiStyle.TEXT_DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		put(l, col + WIDE - VALUE * (2 - i) + 12, top, VALUE - 12, 36)
		_names.append(l)
	var y := top + 44.0
	for line: Array in rows:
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

## 1 v 1: who won, in the words of the reader, the score with his points first, and every round as a bar in his row or the other's.
func _fill_duel(mine: int) -> void:
	var won := int(_result["winner"]) == mine
	var rounds := str(_result.get("rounds", ""))
	headline("YOU WIN" if won else "YOU LOSE", 132.0).add_theme_color_override("font_color", UiStyle.VITAL if won else UiStyle.DANGER)
	var mine_won := rounds.count(str(mine))
	var score := UiStyle.heading("%d   %d" % [mine_won, rounds.length() - mine_won], px(88), UiStyle.TEXT)
	put(score, side, 206, 300, 104)
	var slash := Control.new()
	slash.mouse_filter = MOUSE_FILTER_IGNORE
	slash.draw.connect(func() -> void: UiStyle.leaning(slash, Rect2(Vector2.ZERO, slash.size), UiStyle.ACCENT))
	var digit := UiStyle.text_width(str(mine_won), px(88), UiStyle.head_font()) / k
	var gap := UiStyle.text_width("   ", px(88), UiStyle.head_font()) / k
	put(slash, side + digit + (gap - 14.0) * 0.5, 238, 14, 46)       # halfway between both numbers
	var title := UiStyle.heading("ROUNDS", px(17), UiStyle.TEXT_DIM)
	put(title, col, 64, 120, 28)
	var history := Control.new()
	history.name = "History"
	history.mouse_filter = MOUSE_FILTER_IGNORE
	put(history, col, 64, WIDE, 140)
	history.draw.connect(_draw_rounds.bind(history, rounds, mine))

func _draw_rounds(c: Control, rounds: String, mine: int) -> void:
	var font := UiStyle.hud_font()
	var label := 130.0
	var step := minf(56.0, (WIDE - label) / maxf(rounds.length(), 1.0))
	for i in 2:
		var y := (62.0 + 38.0 * i) * k
		var who := "YOU" if i == 0 else _friend.to_upper()
		c.draw_string(font, Vector2(0, y + 6 * k), who, HORIZONTAL_ALIGNMENT_LEFT, (label - 16.0) * k, px(20), UiStyle.TEXT if i == 0 else UiStyle.TEXT_DIM)
		for n in rounds.length():
			var x := (label + step * n) * k
			var w := (step - 10.0) * k
			if (int(rounds[n]) == mine) == (i == 0):
				UiStyle.leaning(c, Rect2(x, y - 7.0 * k, w, 14.0 * k), UiStyle.VITAL if i == 0 else UiStyle.DANGER)
			else:
				c.draw_line(Vector2(x, y), Vector2(x + w, y), Color(UiStyle.TEXT_DIM, 0.22), maxf(1.0, k))
	for n in rounds.length():
		c.draw_string(font, Vector2((label + step * n) * k, 26.0 * k), str(n + 1), HORIZONTAL_ALIGNMENT_CENTER, (step - 10.0) * k, px(16), UiStyle.TEXT_DIM)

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
