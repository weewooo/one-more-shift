extends RefCounted
## Shared words and small helpers of the two-player screens. Net (/root/Net) owns the session, these screens only show it.

## Same order as Net.Phase. Kept here because the title screen must load without the network code.
enum Phase { OFF, OPENING, LOBBY, JOINING, LOADING, PLAYING, RECONNECTING }
const LETTERS := "23456789ABCDEFGHJKMNPQRSTUVWXYZ"
const CODE_LENGTH := 6
const PRIVACY := "Your friend sees your name and may see your IP address. Only share codes with people you trust."
const DUEL_MAPS := ["Training Hall", "Freight Yard", "Turbine Bay", "Skybridge", "Relay Court"]
## Net's mode name -> entry of the solo mode picker, which owns title, text and picture.
const PICKER_ID := {&"push": "push", &"daily": "daily", &"zombie": "survival", &"arena": "arena", &"duel": "duel",
	&"roam": "roaming", &"custom": "route", &"course": "route"}
## Modes the solo picker does not list, or not always.
const OWN := {
	&"duel": ["1 v 1", "One against one", "You against your friend. The first to five kills wins."],
	&"arena": ["Arena", "Upgrades", "Clear waves of enemies and choose upgrades between fights."],
	&"daily": ["Daily Push", "Daily challenge", ""],
	&"roam": ["Roaming", "Open world", ""],
	&"custom": ["Your route", "Custom route", "Play the three halls you saved in the route editor."],
	&"course": ["Your map", "Custom map", "Play the map you built in the route editor."],
}
## id -> [headline, one plain sentence, helping button, what it does]
const FAILURES := {
	&"bad_code": ["THIS CODE IS NOT COMPLETE", "A code has six letters or digits. Copy it again or type it.", "ENTER THE CODE", &"code"],
	&"not_found": ["NO GAME WITH THIS CODE", "The code is mistyped, or your friend has closed the game.", "ENTER THE CODE AGAIN", &"code"],
	&"full": ["THIS GAME IS FULL", "Two players are already in there.", "OPEN YOUR OWN GAME", &"open"],
	&"busy_playing": ["YOUR FRIEND IS IN A MATCH", "You can join as soon as the match is over.", "TRY AGAIN", &"again"],
	&"version": ["YOUR VERSIONS DO NOT MATCH", "Your friend has a different version of the game. Both need the newest one.", "LOOK FOR AN UPDATE", &"update"],
	&"no_service": ["NO CONNECTION TO THE GAME SERVICE", "Check your internet connection, then try again.", "TRY AGAIN", &"again"],
	&"no_connection": ["YOUR PCS CANNOT REACH EACH OTHER", "A firewall or a strict network is in the way. Trying again often helps.", "TRY AGAIN", &"again"],
	&"host_left": ["YOUR FRIEND LEFT THE GAME", "The game was running on their PC, so it has ended.", "OPEN YOUR OWN GAME", &"open"],
	&"lost": ["THE CONNECTION IS GONE", "Reconnecting did not work. The game may still be open.", "JOIN AGAIN", &"again"],
	&"kicked": ["YOU WERE REMOVED FROM THE GAME", "Your friend closed your place.", "OPEN YOUR OWN GAME", &"open"],
	&"load_failed": ["THE MAP COULD NOT BE LOADED", "Nothing is lost. Try again, or pick another mode.", "TRY AGAIN", &"again"],
}

static var own_codes := {}                ## codes this PC gave out, never offered as "your friend's code"
static var clip_read := Callable()        ## tests only: automated runs must not touch the owner's clipboard
static var clip_write := Callable()

static func clipboard() -> String:
	return str(clip_read.call()) if clip_read.is_valid() else DisplayServer.clipboard_get()

static func copy(text: String) -> void:
	if clip_write.is_valid():
		clip_write.call(text)
	else:
		DisplayServer.clipboard_set(text)

## Puts the invitation into the clipboard and remembers the code as our own.
static func copy_invitation(net: Node) -> void:
	own_codes[str(net.code)] = true
	# net.gd still names the button of the old menu
	copy(str(net.invitation()).replace("PLAY TOGETHER", "JOIN A FRIEND"))

static func supported(net: Node) -> bool:
	return net != null and net.has_method("to_lobby") and "members" in net

static func phase(net: Node) -> Phase:
	return int(net.phase) as Phase if supported(net) else Phase.OFF

## In a match, or on the way into one.
static func in_match(net: Node) -> bool:
	return phase(net) >= Phase.LOADING

static func alone(net: Node) -> bool:
	return net.members.size() < 2

static func me(net: Node) -> Dictionary:
	return net.members[0] if supported(net) and not net.members.is_empty() else {}

static func friend(net: Node) -> Dictionary:
	return net.members[1] if supported(net) and net.members.size() > 1 else {}

static func name_of(member: Dictionary, fallback := "Your friend") -> String:
	var title := str(member.get("name", "")).strip_edges()
	return title if not title.is_empty() else fallback

static func failure(id: StringName, text: String) -> Array:
	var row: Array = FAILURES.get(id, ["THE GAME HAS ENDED", "", "TYPE A CODE", &"code"]).duplicate()
	# Net knows both version numbers, and any reason that is newer than this table.
	if not text.is_empty() and (id == &"version" or str(row[1]).is_empty()):
		row[1] = text
	return row

## [title, category, text] of a mode, taken from the solo picker wherever it has the entry.
static func mode_info(mode: StringName, picker: Object) -> Array:
	var id: String = PICKER_ID.get(mode, String(mode))
	if picker != null and picker.info.has(id) and mode not in [&"custom", &"course"]:
		var row: Array = picker.info[id]
		return [row[0], str(row[1]).get_slice("/", 1).strip_edges(), row[2]]
	return OWN.get(mode, [String(mode).capitalize(), "", ""])

## Why the host cannot pick this mode, "" when he can.
static func mode_lock(mode: StringName) -> String:
	if mode == &"arena" and not ArenaUnlock.is_arena_unlocked():
		return "Reach hall %d in Push to unlock Arena." % ArenaUnlock.ROOMS_NEEDED
	return ""

## Numbers of the running match, [name, seat 0, seat 1]: the rows its result would have right now.
static func live_rows(net: Node) -> Array:
	if net.get("live_rows") is Array:
		return net.live_rows           # stand-in session of the tests
	if not is_instance_valid(net.world) or net.crew == null:
		return []
	var duel: Node = net.crew.get_node_or_null(^"Duel")
	if duel != null:
		return [["Points", duel.score[0], duel.score[1]]]
	var rows: Array = (load("res://game/net/net_modes.gd") as GDScript).result(net).rows
	# Only the host counts who went down how often.
	return rows if net.is_host() else rows.filter(func(row: Array) -> bool: return row[0] != "Times down")

## Like UiStyle.menu_surface, but it grows with the window: code and names must be readable from the sofa.
static func surface(parent: Control, units: Vector2) -> Control:
	var area := Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(area)
	var fit := func() -> void:
		var k := maxf(0.01, minf(parent.size.x / units.x, parent.size.y / units.y))
		area.scale = Vector2.ONE * k
		area.size = parent.size / k
	parent.resized.connect(fit)
	fit.call()
	return area

static func wrapped(text: String, size := 22, dim := true) -> Label:
	var label := UiStyle.label(text, dim, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

## Badge shapes of the player card, for every place that shows a player.
static func emblem(c: CanvasItem, badge: String, at: Vector2, r: float, tone: Color) -> void:
	var line := maxf(1.5, r * 0.3)
	match badge:
		"WING":
			for i in 3:
				var p := at + Vector2(-1.0 + i * 0.2, -0.55 + i * 0.5) * r
				c.draw_line(p, p + Vector2(2.0 - i * 0.42, 0) * r, tone, line, true)
		"BOLT":
			c.draw_polyline(PackedVector2Array([at + Vector2(0.5, -1.05) * r, at + Vector2(-0.5, 0.05) * r,
				at + Vector2(0.5, -0.05) * r, at + Vector2(-0.5, 1.05) * r]), tone, line, true)
		"STAR":
			var star := PackedVector2Array()
			for i in 10:
				star.append(at + Vector2.UP.rotated(i * PI / 5.0) * r * (1.15 if i % 2 == 0 else 0.53))
			c.draw_colored_polygon(star, tone)
		"FANG":
			for x in [-0.55, 0.55]:
				c.draw_colored_polygon(PackedVector2Array([at + Vector2(x - 0.42, -0.85) * r,
					at + Vector2(x + 0.42, -0.85) * r, at + Vector2(x, 0.95) * r]), tone)
		_:
			c.draw_rect(Rect2(at - Vector2.ONE * r * 0.7, Vector2.ONE * r * 1.4), tone)
