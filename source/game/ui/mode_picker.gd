extends "res://game/ui/menu_page.gd"
## Which mode, and with whom: the modes as big words on the left, for the open one ALONE, WITH A FRIEND or 1 V 1 on the right.
signal closed
## Opens a room for two. mode is a name of Net.modes().
signal together(mode: StringName, options: Dictionary)

const Text := preload("res://game/ui/online_text.gd")
const ACTIONS: Array[StringName] = [&"alone", &"friend", &"duel"]

var choices: Dictionary = {}   ## id -> the word on the left
var info: Dictionary = {}      ## id -> [title, category, text], also read by the two-player room
var selected := ""
var rows := {}                 ## &"alone", &"friend", &"duel" -> Row
var offered: Array[StringName] = []    ## modes Net can open for two, empty = no network code in this build
var _modes := {}               ## id -> what ALONE does
var _hint := ""
var _about: Label
var _back: Button

func add_mode(id: String, title: String, category: String, description: String, action: Callable) -> void:
	info[id] = [title, category, description]
	_modes[id] = action

func finish_list(arena_locked: bool) -> void:
	_hint = "Reach hall %d in Push to unlock Arena." % ArenaUnlock.ROOMS_NEEDED if arena_locked else ""
	if selected.is_empty():
		selected = info.keys()[0]
	rebuild()

func _fill() -> void:
	choices.clear()
	rows.clear()
	if info.is_empty():
		return
	masthead("PLAY")
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", px(4))
	put(list, side - 4, 122, col - side - 60, 480)
	for id: String in info:
		var b := Button.new()
		b.name = "Mode_" + id
		b.text = str(info[id][0]).to_upper()
		b.accessibility_description = info[id][2]
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", UiStyle.head_font())
		b.focus_entered.connect(_show_mode.bind(id))
		b.pressed.connect(func() -> void: rows[&"alone"].grab_focus())
		list.add_child(b)
		choices[id] = b
	if not _hint.is_empty():
		var hint := UiStyle.label(_hint, true, px(18))
		hint.name = "ArenaHint"
		hint.mouse_filter = MOUSE_FILTER_IGNORE
		list.add_child(hint)
	_about = sentence("", 144, 96)
	rows[&"alone"] = row("Alone", "ALONE", "", func() -> void: play_alone(selected), 262, "", true)
	rows[&"friend"] = row("Friend", "WITH A FRIEND", "", _play_together, 330, "", true)
	rows[&"duel"] = row("Duel", "1 V 1", "", func() -> void: together.emit(&"duel", {"map": 0}), 398, "", true)
	for i in ACTIONS.size():
		var r: Button = rows[ACTIONS[i]]
		r.focus_neighbor_top = r.get_path_to(rows[ACTIONS[i - 1]])
		r.focus_neighbor_bottom = r.get_path_to(rows[ACTIONS[(i + 1) % ACTIONS.size()]])
	_back = word("Back", "BACK", close, side - 4)
	var order := choices.values()
	order.append(_back)
	for i in order.size():
		var current: Button = order[i]
		var below := current.get_path_to(order[(i + 1) % order.size()])
		var above := current.get_path_to(order[i - 1])
		current.focus_neighbor_top = above
		current.focus_previous = above
		current.focus_neighbor_bottom = below
		current.focus_next = below
		current.focus_neighbor_right = current.get_path_to(rows[&"alone"])
	_show_mode(selected)

func _show_mode(id: String) -> void:
	selected = id
	for other: String in choices:
		var b: Button = choices[other]
		b.add_theme_color_override("font_color", UiStyle.TEXT if other == id else Color(UiStyle.TEXT_DIM, 0.62))
		b.add_theme_font_size_override("font_size", px(64 if other == id else 38))
	_about.text = info[id][2]
	for r: Button in rows.values():
		r.focus_neighbor_left = r.get_path_to(choices[id])
	var editor := id == "route"
	rows[&"alone"].say("OPEN THE EDITOR" if editor else "ALONE")
	rows[&"alone"].set_meta(&"tell", "Build a map or a route, then test it." if editor else "Start right away.")
	var why := _no_friend(id)
	rows[&"friend"].disabled = not why.is_empty()
	rows[&"friend"].focus_mode = FOCUS_ALL if why.is_empty() else FOCUS_NONE
	rows[&"friend"].say("WITH A FRIEND", why)
	rows[&"friend"].set_meta(&"tell", "The same game for two. You get a code, your friend types it in.")
	rows[&"duel"].disabled = not offered.has(&"duel")
	rows[&"duel"].focus_mode = FOCUS_ALL if offered.has(&"duel") else FOCUS_NONE
	rows[&"duel"].set_meta(&"tell", "You against your friend on a small map of its own. The first to five kills wins.")
	help.text = ""

## Why this mode does not work for two, "" when it does.
func _no_friend(id: String) -> String:
	if offered.is_empty():
		return "NOT IN THIS BUILD"
	if id == "route":
		return "" if not _own_map().is_empty() else "SAVE A MAP FIRST"
	return "" if offered.has(net_mode(id)) else "ONLY ALONE"

static func net_mode(id: String) -> StringName:
	var found: Variant = {"push": &"push", "daily": &"daily", "survival": &"zombie", "arena": &"arena", "roaming": &"roam"}.get(id, &"")
	return found

## What the route editor saved last: a map of its own, or three halls.
func _own_map() -> Array:
	var saved: GDScript = load("res://game/net/shared_mode.gd")
	var map: Dictionary = saved.host_data("course")
	if not map.is_empty():
		return [&"course", {"map": map}]
	var route: Dictionary = saved.host_data("custom")
	return [] if route.is_empty() else [&"custom", {"route": route}]

func _play_together() -> void:
	if selected == "route":
		var own := _own_map()
		together.emit(own[0], own[1])
	else:
		together.emit(net_mode(selected), {})

func play_alone(id: String) -> void:
	(_modes[id] as Callable).call()

func open() -> void:
	show()
	_fit()
	if not choices.has(selected):
		selected = choices.keys()[0]
	_show_mode(selected)
	(choices[selected] as Button).grab_focus()
	UiStyle.arrive(self)

func close() -> void:
	hide()
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		if get_viewport().gui_get_focus_owner() in rows.values():
			(choices[selected] as Button).grab_focus()
		else:
			close()
