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
const Art := preload("res://game/ui/loading_art.gd")
var _path := TITLE
var _mode := "startup"
var _caption := ""
var _tip := ""
var _art: Art                  ## draws everything, shared with the cover that follows
var _step := Art.Step.READ
var _elapsed := 0.0
var _progress := 0.0
var _failed := false
var _cover_only := false
var _packed: PackedScene
var _share := 1.0              ## part of the bar the scene file takes, the map takes the rest
var _maps: GDScript            ## what builds the map meanwhile, loaded only for Zombie and Push: the start of the game stays light
const ONLINE := preload("res://game/ui/online_loading.gd")
var _online := false           ## both players load, online_loading.gd shows them and stays until the match starts
const MAP_SECONDS := 5.0       ## usual build time, only shapes the bar
var _to_build := false
var _build_time := 0.0
const PICTURE_WAIT := 0.06     ## seconds, the most the picture may cost
var _open_wait := 0.0
var _warm_part := 0.0          ## part of the bar for the graphics, 0 when they were ready from the start
var _note := ""
var _buttons: VBoxContainer
var _both: ONLINE
var _opened := 0.0             ## s since the new world stands behind the picture, the last part of the bar
var bare := false              ## only picture, name and tip: the online screen draws the rest

## Effects and materials that would freeze the first fight are drawn once behind the picture (FxDirector).
const WARM_LINE := "Preparing graphics, just once"
const WARM_AGAIN := "Preparing graphics"
const WARM_DONE := "user://graphics_ready.txt"   ## for which game version and graphics card it was finished once
static var warm_limit := 60000 ## ms, then the game starts anyway
static var warm_source: Object ## tests only
static var _warm_since := -1
static var _warm_given_up := false

static func _warmer(tree: SceneTree) -> Object:
	var fx: Object = warm_source
	if fx == null and DisplayServer.get_name() != "headless":   # nothing is drawn there, so nothing to prepare
		fx = tree.root.get_node_or_null("FxDirector")
	return fx if fx != null and fx.has_method("warm_done") and fx.has_method("warm_progress") else null

static func warm_share(tree: SceneTree) -> float:
	var fx := _warmer(tree)
	return 1.0 if fx == null or fx.warm_done() else clampf(fx.warm_progress(), 0.0, 1.0)

## True once nothing is left to prepare. Never holds a player longer than warm_limit.
static func warm_ready(tree: SceneTree) -> bool:
	var fx := _warmer(tree)
	if fx == null or _warm_given_up or fx.warm_done():
		_warm_since = -1
		return true
	if _warm_since < 0:
		_warm_since = Time.get_ticks_msec()
	if Time.get_ticks_msec() - _warm_since > warm_limit:
		push_warning("Graphics preparation stopped at %d %% after %d s, starting anyway." % [roundi(fx.warm_progress() * 100.0), warm_limit / 1000])
		_warm_given_up = true
		return true
	return false

## Only worth a sentence when it takes noticeably long.
static func warm_note(tree: SceneTree) -> String:
	if warm_ready(tree) or Time.get_ticks_msec() - _warm_since <= 1000:
		return ""
	return WARM_AGAIN if warmed_before() else WARM_LINE

static var _known := -1

static func _warm_key() -> String:
	return "%s | %s | %s" % [ProjectSettings.get_setting("application/config/version", ""), RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()]

## The driver keeps what it built, so the long wait comes once per version and card. Later starts take a few seconds.
static func warmed_before() -> bool:
	if _known < 0:
		_known = int(FileAccess.file_exists(WARM_DONE) and FileAccess.get_file_as_string(WARM_DONE) == _warm_key())
	return _known == 1

static func _remember_warm() -> void:
	if _warm_given_up or warmed_before():
		return
	var file := FileAccess.open(WARM_DONE, FileAccess.WRITE)
	if file != null:
		file.store_string(_warm_key())

const ONLINE_MODES := {&"zombie": "zombie", &"push": "push", &"daily": "push", &"arena": "arena", &"custom": "endless", &"course": "custom map"}

## The name of the loading screen for a scene. For two the scene alone does not tell it.
static func mode_of(tree: SceneTree, path: String, transition := "") -> String:
	if transition == "online":
		return ONLINE_MODES.get(tree.root.get_node("Net").mode, "private session")
	var mode: String = MODES.get(path, "shift")
	return "zombie" if mode == "arena" and tree.get_meta(&"oms_survival", false) else mode

static func go(tree: SceneTree, path: String, transition := "") -> Error:
	if path.is_empty() or path == SCENE:
		return ERR_INVALID_PARAMETER
	if tree.has_meta(TARGET):
		return ERR_BUSY
	tree.set_meta(TARGET, [path, transition])
	Art.prepare(mode_of(tree, path, transition))
	var result := tree.change_scene_to_file(SCENE)
	if result != OK:
		tree.remove_meta(TARGET)
	return result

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

func _ready() -> void:
	if _cover_only:
		if _art == null:
			_art = Art.new(_mode)
		set_process(false)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tree := get_tree()
	var request: Array = tree.get_meta(TARGET, [])
	if not request.is_empty():
		tree.remove_meta(TARGET)
		_path = request[0]
		_mode = mode_of(tree, _path)
		_online = request[1] == "online"
		if _builder() != "":
			_share = 0.3
		_caption = "RESTARTING" if request[1] == "restart" else "LOADING"
		var fx := _warmer(tree)
		if _path != TITLE and fx != null and "warm_mode" in fx:
			fx.warm_mode = _mode       # from now on only what this mode needs
	else:
		_caption = "STARTING UP"
	var recent: Array = tree.get_meta(HISTORY, [])
	_tip = pick_tip("private session" if _online else _mode, recent)
	tree.set_meta(HISTORY, recent)
	_art = Art.new(mode_of(tree, _path, "online") if _online else _mode)
	if _online:
		_both = ONLINE.show_on(tree, _tip, _art)
	_request()

func _request() -> void:
	_failed = false
	_progress = 0.0
	_warm_part = 0.0 if warm_ready(get_tree()) else (0.9 if _path == TITLE else 0.6)
	_step = Art.Step.READ
	_art.restart()
	set_process(true)
	if not ResourceLoader.exists(_path, "PackedScene") or ResourceLoader.load_threaded_request(_path, "PackedScene") != OK:
		_error()

func _process(delta: float) -> void:
	if _online:
		_both.own_share = bar() * 0.8
	_note = warm_note(get_tree())
	_elapsed += delta
	if _elapsed > 8.0 and not _online:
		_elapsed = 0.0
		_tip = pick_tip(_mode, get_tree().get_meta(HISTORY))
	if not _online:                # the shared screen draws the same picture and moves it
		_art.advance(delta, bar())
		queue_redraw()
	if _to_build:
		# Not while surfaces are drawn for the first time: both would wait for the driver, and the picture with them.
		var fx := _warmer(get_tree())
		if not warm_ready(get_tree()) and not (fx.has_method("warm_drawn") and fx.warm_drawn()):
			return
		_to_build = false
		_maps = load(_builder())
		_maps.begin(get_tree())
		_step = Art.Step.BUILD
	if _packed != null:
		_build_time += delta
		if _step == Art.Step.BUILD:
			_progress = _share + (1.0 - _share) * (1.0 - exp(-2.2 * _build_time / MAP_SECONDS))
		else:
			_progress = 1.0
		if (_maps == null or not _maps.waiting()) and warm_ready(get_tree()):
			# The window stands still while the scene opens. Say so first, that costs one frame.
			# A restart opens faster than the picture is read. A few frames more, or that second would be black.
			if _step == Art.Step.OPEN and (_art.settled() or _open_wait > PICTURE_WAIT):
				_open(_packed)
			_open_wait += minf(delta, 1.0 / 60.0)       # the frame before was a long one
			_step = Art.Step.OPEN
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
			elif _builder() != "":
				_to_build = true
				_packed = packed
			elif _path != TITLE and not warm_ready(get_tree()):
				_packed = packed   # opened as soon as the graphics are prepared
			else:
				_step = Art.Step.OPEN
				_packed = packed
		_:
			_error()

func _builder() -> String:
	if _path == "res://game/world/gen/push.tscn":
		return "res://game/world/gen/room_prep.gd"
	return "res://game/modes/survival_maps.gd" if _mode == "zombie" else ""

func _open(packed: PackedScene) -> void:
	set_process(false)
	_packed = null
	if _warmer(get_tree()) != null:
		_remember_warm()
	var cover := _offline_cover()
	if _online:
		_both.world_next(5 if _mode in ["push", "endless"] else 1)
	var fx := _warmer(get_tree())
	if _path != TITLE and fx != null and fx.has_method("veil"):
		fx.veil()
	if get_tree().change_scene_to_packed(packed) != OK:
		if cover != null:
			cover.queue_free()
		_error()

# Hold a drawing-only copy over deferred offline level construction.
func _offline_cover() -> CanvasLayer:
	if _mode not in ["arena", "zombie", "push", "endless", "training", "custom map"] or DisplayServer.get_name() == "headless":
		return null
	if _online:
		return null
	var layer := CanvasLayer.new()
	layer.layer = 120
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var cover = get_script().new()
	cover._cover_only = true
	cover._art = _art
	cover._step = _step
	cover._mode = _mode
	cover._path = _path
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
	var chain: Node = get_tree().current_scene.get("streamer")
	if chain != null and _veils():
		frames = 90                # the first rooms take their places meanwhile, one after the other
	for i in frames:
		await get_tree().process_frame
		_art.advance(get_process_delta_time(), bar())
		queue_redraw()
		await RenderingServer.frame_post_draw
		if i > 4 and (not is_instance_valid(chain) or chain.settled()):
			break
	# A new world can ask for more graphics. The run stands still meanwhile, nobody is shot behind the picture.
	var held := not warm_ready(get_tree()) and not get_tree().paused
	if held:
		get_tree().paused = true
	if not warm_ready(get_tree()) and not (_veils() and _warmer(get_tree()).veiled()):
		_warm_part = 1.0
		_art.restart()
	while not warm_ready(get_tree()):
		_opened += get_process_delta_time()
		_note = warm_note(get_tree())
		_art.advance(get_process_delta_time(), bar())
		queue_redraw()
		await get_tree().process_frame
	if held:
		get_tree().paused = false
	get_parent().queue_free()

## What the bar shows: reading the scene and preparing the graphics.
func bar() -> float:
	var share := lerpf(_progress, warm_share(get_tree()), _warm_part)
	return share if _path == TITLE or not _veils() else share * lerpf(0.85, 1.0, 1.0 - exp(-_opened / 3.0))

static func _veils() -> bool:
	var fx := _warmer(Engine.get_main_loop() as SceneTree)
	return fx != null and fx.has_method("veil")

func _error() -> void:
	set_process(false)
	_failed = true
	push_warning("Scene load failed for " + _path)
	if _online:
		_both.hide()               # the friend waits behind this message, MAIN MENU ends the session
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not _buttons:
		theme = UiStyle.make_theme()
		_buttons = VBoxContainer.new()
		add_child(_buttons)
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
	if _online:
		_both.show()
	_request()

func _menu() -> void:
	var net := get_node_or_null("/root/Net")
	if net != null and net.active:
		net.leave()
	go(get_tree(), TITLE)

func _draw() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	if _failed:
		var at := _art.paint_error(self)
		if _buttons != null:
			_buttons.position = at * _art.unit
			_buttons.size = Vector2(Art.COLUMN, 0) * _art.unit
			for button: Button in _buttons.get_children():
				button.custom_minimum_size.y = 50.0 * _art.unit
				button.add_theme_font_size_override("font_size", roundi(20 * _art.unit))
		return
	var line := "Restarting" if _caption == "RESTARTING" else Art.line_of(_mode, _step)
	_art.paint(self, line if _note.is_empty() else _note, format_tip(_tip), bare)
