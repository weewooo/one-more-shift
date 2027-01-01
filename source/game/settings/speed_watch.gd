extends Node
## Notices when the game runs clearly too slowly for some seconds of real play and asks ONCE whether a lighter preset is wanted
## (speed_offer.gd). Loading, menus, a stopped world and a window in the background do not count, and nothing is changed without
## a yes. The answer is stored in the setting `speed_offer`. For two the match goes on, so the question waits for the main menu.

## Loaded late, and the classes of the menus are never named here: the start of the game stays light.
const OFFER := "res://game/settings/speed_offer.gd"
const TITLE := "res://game/ui/title_screen.tscn"
const SLOW_FPS := 45.0         ## below this a second counts as slow
const SLOW_SECONDS := 8        ## slow seconds of play, a good one takes two of them back
const SETTLE := 8.0            ## s of play after the world has opened, the first rooms still arrive
const STALL_MS := 400.0        ## one such frame is a stop, not a slow game: that second does not count

var need_focus := true         ## tests run on a desktop without focus
var slow := 0
var offer: Control
var waiting := 0.0             ## measured frame rate, once the question is due
var _scene: Node
var _ui: Node                  ## UiRoot
var _played := 0.0
var _last := 0
var _sum := 0.0
var _frames := 0
var _worst := 0.0
var _rates := PackedFloat32Array()

func _ready() -> void:
	name = "SpeedWatch"
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameSettings.changed.connect(func(key: StringName) -> void:
		if key in [&"gfx_preset", &"speed_offer", &"fps_cap", &"vsync"]:
			_restart())
	_restart()

func _restart() -> void:
	slow = 0
	waiting = 0.0
	_rates.clear()
	_forget()
	set_process(int(GameSettings.get_value(&"speed_offer")) == 0 and lighter(SLOW_FPS) >= 0)

func _forget() -> void:
	_sum = 0.0
	_frames = 0
	_worst = 0.0

## The preset worth asking for, -1 when nothing lighter is left.
static func lighter(fps: float) -> int:
	var now := int(GameSettings.get_value(&"gfx_preset"))
	var laptop: int = GameSettings.LAPTOP_PRESET
	if now == laptop:
		return -1
	if now == GameSettings.CUSTOM_PRESET and int(GameSettings.get_value(&"gfx_shadows")) == 0 and not GameSettings.get_value(&"gfx_bloom") \
			and float(GameSettings.get_value(&"render_scale")) <= GameSettings.laptop_scale(GameSettings.get_value(&"resolution")):
		return -1
	return laptop if now in [0, 5] or fps < 30.0 or DisplayApplier.weak_gpu() else 0

## Slow for this player: a limit he set himself is no fault.
static func limit() -> float:
	var cap := int(GameSettings.get_value(&"fps_cap"))
	var out := SLOW_FPS if cap <= 0 else minf(SLOW_FPS, cap * 0.75)
	if GameSettings.get_value(&"vsync"):
		var hz := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
		if hz > 0.0:
			out = minf(out, hz * 0.75)
	return out

func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	if offer != null:
		return
	if waiting > 0.0:
		var title := get_tree().current_scene
		if title != null and title.scene_file_path == TITLE and title._menu != null and title._menu.is_visible_in_tree():
			_ask(null)
		return
	if not _playing():
		_forget()
		return
	_played += delta
	if _played < SETTLE:
		return
	add_frame(ms)

## The world runs, he can see it and act in it.
func _playing() -> bool:
	var scene := get_tree().current_scene
	if scene != _scene:
		_scene = scene
		_ui = null
		_played = 0.0
	if scene == null or get_tree().paused:
		return false
	if _ui == null:
		_ui = scene.get_node_or_null(^"UI")
	if _ui == null or not _ui.has_method(&"is_menu_open") or not _ui.is_node_ready() or _ui._ending or _ui.is_menu_open():
		return false
	return (not need_focus or get_window().has_focus()) and FxDirector.warm_done()

func add_frame(ms: float) -> void:
	_sum += ms
	_frames += 1
	_worst = maxf(_worst, ms)
	if _sum < 1000.0:
		return
	var fps := 1000.0 * _frames / _sum
	var stopped := _worst > STALL_MS
	_forget()
	if stopped:
		return
	if fps >= limit():
		slow = maxi(0, slow - 2)
		_rates.resize(slow)
		return
	slow += 1
	_rates.append(fps)
	if slow < SLOW_SECONDS:
		return
	waiting = 0.0
	for rate in _rates:
		waiting += rate / _rates.size()
	if lighter(waiting) >= 0 and _ui != null and not Net.active:
		_ask(_ui)

func _ask(ui: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	offer = (load(OFFER) as GDScript).new()
	offer.setup(waiting, lighter(waiting), ui != null)
	offer.answered.connect(func(yes: bool) -> void:
		var to := lighter(waiting)
		layer.queue_free()
		offer = null
		GameSettings.set_value(&"speed_offer", 1 if yes else 2, false)
		if yes:
			GameSettings.apply_preset(to, false)
		GameSettings.save_settings())
	layer.add_child(offer)
