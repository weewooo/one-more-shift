extends Control
## Transient scene for major transitions only. The previous world leaves the tree
## before the next one is instantiated. Room streaming never enters this path.
const SCENE := "res://game/ui/shift_loading.tscn"
const TITLE := "res://game/ui/title_screen.tscn"
const TARGET := &"shift_loading_request"
const HISTORY := &"shift_tip_history"
const TIPS := preload("res://game/data/loading_tips.json")
const MODES := {
	"res://game/world/enemy_arena.tscn": "arena",
	"res://game/world/gen/push.tscn": "push",
	"res://game/world/gen/endless.tscn": "endless",
	"res://game/main.tscn": "training",
	"res://game/world/editor/course.tscn": "custom map",
	TITLE: "main menu",
}
const SKIES := [Color("c47246"), Color("568697"), Color("927691")]
var _path := TITLE
var _mode := "startup"
var _caption := ""
var _tip := ""
var _sky := 0
var _elapsed := 0.0
var _progress := 0.0
var _failed := false
var _cover_only := false
var _live_cover := false       ## keeps moving while something loads behind it
var _packed: PackedScene
var _share := 1.0              ## part of the bar the scene file takes, the Zombie map takes the rest
var _maps: GDScript            ## loaded only for Zombie, the start of the game stays light
const MAP_SECONDS := 5.0       ## usual build time, only shapes the bar
var _build_time := 0.0
var _buttons: HBoxContainer

static func go(tree: SceneTree, path: String, transition := "") -> Error:
	if path.is_empty() or path == SCENE:
		return ERR_INVALID_PARAMETER
	if tree.has_meta(TARGET):
		return ERR_BUSY
	tree.set_meta(TARGET, [path, transition])
	var result := tree.change_scene_to_file(SCENE)
	if result != OK:
		tree.remove_meta(TARGET)
	return result

## Moving cover over a session that builds its map while the connection stays up. The caller frees the returned layer.
static func cover(parent: Node, mode: String, caption := "LOADING") -> CanvasLayer:
	if DisplayServer.get_name() == "headless":
		return null
	var layer := CanvasLayer.new()
	layer.layer = 120
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var view = (load("res://game/ui/shift_loading.gd") as GDScript).new()
	view._cover_only = true
	view._live_cover = true
	view._share = 0.0
	view._mode = mode
	view._caption = caption
	var tree := parent.get_tree()
	var recent: Array = tree.get_meta(HISTORY, [])
	view._tip = pick_tip(mode, recent)
	tree.set_meta(HISTORY, recent)
	view._sky = int(tree.get_meta(&"shift_sky", 0)) % SKIES.size()
	parent.add_child(layer)
	layer.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return layer

static func format_tip(raw: String) -> String:
	for key in Keybinds.ACTIONS + [&"weapon_pickup"]:
		var token := "{%s}" % key
		if raw.contains(token):
			raw = raw.replace(token, "[%s]" % Keybinds.prompt(key))
	return raw

static func pick_tip(mode: String, history: Array) -> String:
	# Use an independent RNG so loading never changes a seeded run.
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var menu := mode in ["startup", "main menu"]
	var choices: Array = TIPS.data["interface" if menu else "all"].duplicate()
	if mode in ["arena", "endless", "push"]:
		choices.append_array(TIPS.data.combat)
	var local: Array = TIPS.data.get(mode, []).duplicate()
	for recent in history:
		choices.erase(recent)
		local.erase(recent)
	# Online and Zombie rules differ from ordinary solo runs. Recycle the
	# oldest relevant tip instead of showing an unrelated weapon mechanic.
	if mode in ["private session", "zombie"]:
		if local.is_empty():
			var oldest := history.size()
			for tip in TIPS.data[mode]:
				oldest = mini(oldest, history.rfind(tip))
			local.append(history[oldest])
		choices = local
	elif not local.is_empty() and rng.randf() < 0.65:
		choices = local
	var picked: String = choices[rng.randi_range(0, choices.size() - 1)]
	history.append(picked)
	if history.size() > 10:
		history.pop_front()
	return picked

# The packaged game has a fixed main scene. The optional LAN host uses that
# same executable, without entering the title, update lookup or player flow.
func _start_friends_host() -> void:
	if get_tree().change_scene_to_file("res://game/net/dedicated/friends_server.tscn") != OK:
		get_tree().quit(2)

func _ready() -> void:
	if _cover_only:
		set_process(_live_cover)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	if DisplayServer.get_name() == "headless" and OS.get_cmdline_user_args().has("--friends-host"):
		set_process(false)
		if AudioServer.get_driver_name() != "Dummy" or not OS.has_environment("OMS_FRIENDS_TOKEN"):
			get_tree().quit(2)
			return
		_start_friends_host.call_deferred()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tree := get_tree()
	var request: Array = tree.get_meta(TARGET, [])
	if not request.is_empty():
		tree.remove_meta(TARGET)
		_path = request[0]
		_mode = "private session" if request[1] == "online" else MODES.get(_path, "shift")
		if _mode == "arena" and tree.get_meta(&"oms_survival", false):
			_mode = "zombie"
			_share = 0.3
		_caption = "RESTARTING" if request[1] == "restart" else "LOADING"
	else:
		_caption = "STARTING UP"
	var recent: Array = tree.get_meta(HISTORY, [])
	_tip = pick_tip(_mode, recent)
	tree.set_meta(HISTORY, recent)
	_sky = (int(tree.get_meta(&"shift_sky", -1)) + 1) % SKIES.size()
	tree.set_meta(&"shift_sky", _sky)
	_request()

func _request() -> void:
	_failed = false
	_progress = 0.0
	set_process(true)
	if not ResourceLoader.exists(_path, "PackedScene") or ResourceLoader.load_threaded_request(_path, "PackedScene") != OK:
		_error()

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed > 8.0:
		_elapsed = 0.0
		_tip = pick_tip(_mode, get_tree().get_meta(HISTORY))
	queue_redraw()
	if _live_cover or _packed != null:
		_build_time += delta
		_progress = _share + (1.0 - _share) * (1.0 - exp(-2.2 * _build_time / MAP_SECONDS))
		if _packed != null and not _maps.waiting():
			_open(_packed)
		return
	var progress: Array = []
	match ResourceLoader.load_threaded_get_status(_path, progress):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not progress.is_empty():
				_progress = clampf(progress[0], 0.0, 1.0) * _share
		ResourceLoader.THREAD_LOAD_LOADED:
			var packed := ResourceLoader.load_threaded_get(_path) as PackedScene
			if packed == null:
				_error()
			elif _mode == "zombie":
				_maps = load("res://game/modes/survival_maps.gd")
				_maps.begin(get_tree())
				_packed = packed
			else:
				_open(packed)
		_:
			_error()

func _open(packed: PackedScene) -> void:
	set_process(false)
	_packed = null
	var cover := _offline_cover()
	if get_tree().change_scene_to_packed(packed) != OK:
		if cover != null:
			cover.queue_free()
		_error()

# Hold a drawing-only copy over deferred offline level construction.
func _offline_cover() -> CanvasLayer:
	if _mode not in ["arena", "zombie", "push", "endless", "training", "custom map"] or DisplayServer.get_name() == "headless":
		return null
	var net := get_node_or_null("/root/Net")
	if net != null and net.active:
		return null
	var layer := CanvasLayer.new()
	layer.layer = 120
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var cover = get_script().new()
	cover._cover_only = true
	cover._sky = _sky
	cover._mode = _mode
	cover._caption = _caption
	cover._tip = _tip
	cover._elapsed = _elapsed
	cover._progress = 1.0
	get_tree().root.add_child(layer)
	layer.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().scene_changed.connect(cover._reveal, CONNECT_ONE_SHOT)
	return layer

func _reveal() -> void:
	# Push installs its material prewarm on the first frame and removes it
	# four process steps later. Never wait for a particular streamer state.
	var frames := 5 if _mode in ["push", "endless"] else 1
	for i in frames:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	get_parent().queue_free()

func _error() -> void:
	set_process(false)
	_failed = true
	push_warning("Scene load failed for " + _path)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not _buttons:
		theme = UiStyle.make_theme()
		_buttons = HBoxContainer.new()
		add_child(_buttons)
		_buttons.set_anchors_preset(Control.PRESET_CENTER)
		_buttons.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_buttons.add_child(UiStyle.big_button("RETRY", _retry))
		if _path != TITLE:
			_buttons.add_child(UiStyle.big_button("MAIN MENU", _menu))
		_buttons.add_child(UiStyle.big_button("QUIT", func() -> void: get_node("/root/AudioDirector").quit_game(1)))
	_buttons.show()
	_buttons.get_child(0).grab_focus()
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if _failed and _path != TITLE and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		_menu()

func _retry() -> void:
	_buttons.hide()
	_request()

func _menu() -> void:
	var net := get_node_or_null("/root/Net")
	if net != null and net.online:
		net.shutdown()
	go(get_tree(), TITLE)

func _draw() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	var unit := minf(size.x / 1280.0, size.y / 720.0)
	var bounds := size / unit
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * unit)
	_skyline(bounds)
	var left := 72.0
	var bottom := bounds.y - 60.0
	var width := bounds.x - left * 2
	var head := UiStyle.head_font()
	var amber := UiStyle.ACCENT
	var white := UiStyle.TEXT
	draw_string(head, Vector2(left, 134), "ONE MORE", 0, -1, 84, white)
	draw_string(head, Vector2(left - 3, 244), "SHIFT", 0, -1, 144, amber)
	if _failed:
		draw_rect(Rect2(0, 0, bounds.x, bounds.y), Color("090e10d9"))
		draw_string(head, Vector2(0, bounds.y / 2 - 24), "COULD NOT LOAD " + _mode.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, bounds.x, 34, white)
		return
	var label := _caption
	if _mode != "startup":
		label += "    /    " + _mode.to_upper()
	draw_string(head, Vector2(left, bottom - 100), label, 0, -1, 26, white)
	for i in 3:
		var opacity := 0.85 if get_node("/root/GameSettings").get_value(&"flash_reduction") else 0.55 + 0.4 * sin(_elapsed * 5 - i)
		var x := bounds.x - left - 36 + i * 14
		draw_line(Vector2(x, bottom - 100), Vector2(x + 8, bottom - 119), Color(amber, opacity), 7, true)
	draw_rect(Rect2(left, bottom - 80, width, 3), UiStyle.EDGE)
	draw_rect(Rect2(left, bottom - 80, width * _progress, 3), amber)
	draw_string(head, Vector2(left, bottom - 28), "TIP", 0, -1, 24, amber)
	draw_multiline_string(UiStyle.body_font(), Vector2(left + 54, bottom - 28), format_tip(_tip), HORIZONTAL_ALIGNMENT_LEFT, width - 54, 23, 2, white)

## Original industrial silhouettes, with alternating skyline, sky and sun positions.
func _skyline(bounds: Vector2) -> void:
	var sky: Color = SKIES[_sky]
	var base := bounds.y - 196
	var ink := UiStyle.INK
	var tint := ink.lerp(sky, 0.22)
	draw_rect(Rect2(Vector2.ZERO, bounds), ink)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(bounds.x, 0), Vector2(bounds.x, base), Vector2(0, base)]),
			PackedColorArray([ink, tint, sky, tint]))
	var sun := Vector2(bounds.x * [0.72, 0.83, 0.63][_sky], base - 224)
	draw_circle(sun, 112, sky.lightened(0.52), true, -1, true)
	for i in range(1, 8):
		var y := sun.y + i * 13
		var r := sqrt(112 * 112 - (i * 13) ** 2)
		draw_line(Vector2(sun.x - r, y), Vector2(sun.x + r, y), sky, i, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + _sky
	for layer in 2:
		var x := 0.0
		while x < bounds.x:
			var w := rng.randf_range(42, 142)
			var h := rng.randf_range(64, 190) - layer * 46
			var color := ink.lerp(sky, 0.24 - layer * 0.15)
			draw_rect(Rect2(x, base - h, w, h + 1), color)
			draw_rect(Rect2(x + 6, base - h - 9, w / 3, 10), color)
			if layer == 1:
				for n in int(w / 18):
					if rng.randf() < 0.65:
						draw_rect(Rect2(x + 5 + n * 16, base - h + 8, 10, 4), UiStyle.ACCENT_DIM)
			x += w
	var center: float = bounds.x * [0.86, 0.61, 0.79][_sky]
	for i in 3:
		var x := center + i * 56
		var top := base - 380 + i * 39
		draw_rect(Rect2(x, top, 24, base - top), ink)
		draw_rect(Rect2(x - 3, top, 30, 7), ink)
		draw_rect(Rect2(x, top + 18, 24, 9), tint)
		draw_circle(Vector2(x + 5, top - 4), 3, UiStyle.ACCENT)
	for i in ceili(bounds.x / 104):
		var a := Vector2(i * 104, base - 66)
		draw_line(a, a + Vector2(0, 66), ink, 12)
		draw_line(a, a + Vector2(104, 0), ink, 10)
		draw_line(a, a + Vector2(0, -22), ink, 3)
		draw_line(a + Vector2(0, -22), a + Vector2(104, -22), ink, 3)
		draw_line(a, a + Vector2(62, 66), ink, 5, true)
