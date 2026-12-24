extends CanvasLayer
## Board on Tab, shown while the key is held: numbers of this run, for two also ping and lost packets.
## The game goes on behind it. Look of the menu pages: a dark plane with the leaning edge, rows without boxes.
const Text := preload("res://game/ui/online_text.gd")
const ACTION := &"stats_board"
const SLOW_PING := 150         ## ms, from here on the number turns red
const BAD_LOSS := 0.03

var ui: Node                   ## UiRoot
var _panel := Control.new()
var _next := 0.0
var _title := ""
var _time := ""
var _heads: Array = []         ## names over the columns, empty when alone
var _rows: Array = []          ## [name, [value, ...], [colour, ...]]

func _init() -> void:
	layer = 9                  # under the pause menu
	process_mode = PROCESS_MODE_ALWAYS
	visible = false

func _ready() -> void:
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_paint)
	add_child(_panel)

func _process(delta: float) -> void:
	var on: bool = Input.is_action_pressed(ACTION) and not ui.is_menu_open() and not get_tree().paused
	if on != visible:
		visible = on
		_next = 0.0
	if not on:
		return
	_next -= delta
	if _next <= 0.0:
		_next = 0.25
		_collect()
		_panel.queue_redraw()

func _collect() -> void:
	var net := get_node_or_null("/root/Net")
	var data: Dictionary = ui.stats.data
	_heads = []
	_rows = []
	if Text.in_match(net):
		_shared(net)
	else:
		_alone(data)
	_time = RunStats.format_time(data.time)

func _shared(net: Node) -> void:
	_title = str(Text.mode_info(net.mode, null)[0]).to_upper()
	var mine := int(Text.me(net).get("seat", 0))
	var friend := Text.friend(net)
	_heads = ["YOU", Text.name_of(friend).to_upper() if not friend.is_empty() else "NOBODY"]
	for line: Array in Text.live_rows(net):
		var values := [str(line[1 + mine]), str(line[2 - mine]) if not friend.is_empty() else "–"]
		_rows.append([line[0], values, [UiStyle.TEXT, UiStyle.TEXT]])
	var pings := []
	var losses := []
	var ping_tones := []
	var loss_tones := []
	for m: Dictionary in [Text.me(net), friend]:
		var known: bool = not friend.is_empty() and m.get("state") != &"lost" and Text.phase(net) == Text.Phase.PLAYING
		var ping := int(m.get("ping_ms", 0))
		var loss := float(m.get("loss", 0.0))
		pings.append("%d ms" % ping if known and ping > 0 else "–")
		losses.append("%.1f %%" % (loss * 100.0) if known else "–")
		ping_tones.append(UiStyle.DANGER if known and ping >= SLOW_PING else UiStyle.TEXT)
		loss_tones.append(UiStyle.DANGER if known and loss >= BAD_LOSS else UiStyle.TEXT)
	_rows.append(["Ping", pings, ping_tones])
	_rows.append(["Packet loss", losses, loss_tones])

func _alone(data: Dictionary) -> void:
	var values := []
	var push := ui.get_parent().get_node_or_null("Push") as PushRun
	var run: Variant = ui.hud.survival.run if ui.hud.survival != null else null
	if is_instance_valid(run):
		_title = "ZOMBIE"
		values = [["Round", run.wave], ["Points", run.points], ["Kills", run.total_kills], ["Score", run.score]]
	elif ui.get_parent() is EnemyArena and ui.get_parent().rogue != null:
		var arena: Node = ui.get_parent().rogue
		_title = "ARENA"
		values = [["Wave", arena.wave], ["Points", arena.score], ["Kills", arena.total_kills]]
	else:
		_title = push.title().to_upper() if push != null else "TRAINING"
		if push != null and push.mode != &"roaming":
			values.append(["Hall", data.room])
		values.append_array([["Points", data.score], ["Kills", data.kills], ["Distance", "%d m" % roundi(data.distance)],
				["Best combo", "x%d" % maxi(1, data.best_chain)]])
	for v: Array in values:
		_rows.append([v[0], [str(v[1])], [UiStyle.TEXT]])

func _paint() -> void:
	var view := _panel.size
	var k := minf(view.x / 1280.0, view.y / 720.0)
	var w := view.x / k
	var wide := 460.0
	var x := w - maxf(90.0, (w - 1500.0) * 0.5) - wide
	var edge := func(y: float) -> Vector2: return Vector2(x - 40.0 - 0.24 * (y - 60.0), y) * k
	_panel.draw_colored_polygon(PackedVector2Array([edge.call(0.0), Vector2(view.x, 0), view, edge.call(720.0)]), Color(UiStyle.INK, 0.86))
	var head := UiStyle.head_font()
	var y := 92.0
	_text(head, Vector2(x, y), _title, 38, UiStyle.TEXT, k)
	_right(UiStyle.hud_font(), x + wide, y, _time, 30, UiStyle.TEXT_DIM, k)
	y += 26.0
	var column := 130.0
	if not _heads.is_empty():
		y += 26.0
		for i in _heads.size():
			var fs := 20
			while fs > 13 and head.get_string_size(_heads[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > column - 14.0:
				fs -= 1
			_right(head, x + wide - column * (_heads.size() - 1 - i), y, _heads[i], fs, UiStyle.TEXT if i == 0 else UiStyle.TEXT_DIM, k)
		y += 6.0
	for line: Array in _rows:
		y += 42.0
		_text(UiStyle.body_font(), Vector2(x, y), line[0], 23, UiStyle.TEXT_DIM, k)
		for i in line[1].size():
			_right(UiStyle.hud_font(), x + wide - column * (line[1].size() - 1 - i), y, line[1][i], 24, line[2][i], k)

func _text(font: Font, at: Vector2, text: String, size: int, tone: Color, k: float) -> void:
	_panel.draw_string(font, (at * k).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size * k), tone)

func _right(font: Font, x: float, y: float, text: String, size: int, tone: Color, k: float) -> void:
	var fs := roundi(size * k)
	_panel.draw_string(font, (Vector2(x * k - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, y * k)).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tone)
