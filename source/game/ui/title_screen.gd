class_name TitleScreen
extends Node
const _ML := preload("res://game/core/mouse_lock.gd")
## Title: a slow tracking shot through the warehouse, a left menu column
## (Endless / Arena / Training / Options / Credits / Quit) that fades in, a fade-to-black on start, Credits (CC-BY attribution),
## and the version number. `background` can be turned off for headless runs of other tests.

const PLAY_SCENE := "res://game/world/enemy_arena.tscn"
const ENDLESS_SCENE := "res://game/world/gen/endless.tscn"
const TRAINING_SCENE := "res://game/main.tscn"
const CREDITS_SCENE := "res://game/ui/credits_screen.tscn"
const FALLBACK_VERSION := "0.3.2"
const ARENA_RUN := preload("res://game/modes/arena_run.gd")
const BLUR := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
void fragment() {
	float shade = 1.0 - smoothstep(0.05, 0.67, SCREEN_UV.x);
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.4 + 2.0 * shade).rgb;
	float vignette = smoothstep(0.32, 0.8, distance(SCREEN_UV, vec2(0.5)));
	COLOR = vec4(c * (1.0 - 0.28 * shade - 0.42 * vignette), 1.0);
}
"""

var background := true
var arena: Node3D
var camera: Camera3D
var options: OptionsMenu
var version_label: Label
var play_button: Button
var arena_button: Button
var credits: CreditsScreen
var loadout_panel: LoadoutPanel
var _root: Control
var _menu: Control
var _return_focus: Button
var _push_context: Label
var _fade: ColorRect
var _leaving := false
var _t := 0.0
var _theme := UiStyle.make_theme()

static func version() -> String:
	var v := str(ProjectSettings.get_setting("application/config/version", ""))
	return v if v != "" else FALLBACK_VERSION

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	if background and _route_args():
		return
	if background:
		_build_background()
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	if background:
		var blur := ColorRect.new()
		blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = BLUR
		var mat := ShaderMaterial.new()
		mat.shader = sh
		blur.material = mat
		layer.add_child(blur)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = _theme
	layer.add_child(root)
	_root = root
	UiStyle.menu_shade(root)
	var surface := UiStyle.menu_surface(root, Vector2(1180, 960))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 120)
	margin.add_theme_constant_override("margin_top", 48)
	margin.add_theme_constant_override("margin_bottom", 70)
	surface.add_child(margin)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.custom_minimum_size = Vector2(506, 0)
	margin.add_child(box)
	box.add_child(UiStyle.masthead("SINGLE PLAYER", 22))
	var title := UiStyle.heading(UiStyle.PRODUCT_NAME, 86, UiStyle.TEXT)
	box.add_child(title)
	_push_context = UiStyle.label("", true, 20)
	box.add_child(_push_context)
	_update_difficulty()
	_spacer(box, 28)
	# hierarchy: one primary action, a mode group, then the quiet system group
	play_button = _button(box, "Push", func() -> void:
		DailySeed.clear(get_tree())
		play_endless())
	play_button.custom_minimum_size.y = 68.0
	play_button.add_theme_font_size_override("font_size", 40)
	_spacer(box, 4)
	_button(box, "Daily Push", func() -> void:
		DailySeed.begin(get_tree())
		play_endless())
	arena_button = _button(box, "Arena", play)
	ArenaUnlock.apply_lock(arena_button, ArenaUnlock.is_arena_unlocked(), ArenaUnlock.hint())
	if arena_button.disabled:
		arena_button.focus_mode = Control.FOCUS_NONE
		arena_button.text = "ARENA   /   REACH HALL %02d" % ArenaUnlock.ROOMS_NEEDED
	_button(box, "Training", play_training)
	_button(box, "Loadout", func() -> void:
		_return_focus = get_viewport().gui_get_focus_owner() as Button
		loadout_panel.open())
	_spacer(box, 14)
	box.add_child(_hairline())
	_spacer(box, 14)
	for item in [["Options", open_options], ["Quit", func() -> void: get_node("/root/AudioDirector").quit_game()]]:
		var q := _button(box, item[0], item[1])
		q.custom_minimum_size.y = 40.0
		q.add_theme_font_size_override("font_size", 26)
		q.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	var hint := UiStyle.label("Daily Push uses the same layout all day.", true, 19)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.offset_left = 120.0
	hint.offset_top = -44.0
	hint.offset_bottom = -18.0
	hint.offset_right = 600.0
	surface.add_child(hint)
	version_label = UiStyle.label("v" + version(), true, 18)
	version_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version_label.offset_left = -200.0
	version_label.offset_top = -44.0
	version_label.offset_right = -32.0
	version_label.offset_bottom = -18.0
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(version_label)
	options = OptionsMenu.new()
	options.theme = _theme
	options.visible = false
	options.closed.connect(_menu_back)
	root.add_child(options)
	_menu = surface
	loadout_panel = LoadoutPanel.new()
	loadout_panel.theme = _theme
	loadout_panel.start_pressed.connect(play_endless)
	loadout_panel.visibility_changed.connect(func() -> void:
		_menu.visible = not loadout_panel.visible and not is_instance_valid(loadout_panel.bench)
		version_label.visible = _menu.visible)
	loadout_panel.closed.connect(_menu_back)
	root.add_child(loadout_panel)
	credits = (load(CREDITS_SCENE) as PackedScene).instantiate() as CreditsScreen
	credits.theme = _theme
	credits.visible = false
	credits.closed.connect(_menu_back)
	root.add_child(credits)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade)
	var tw := _fade.create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.6 if background else 0.01).set_trans(Tween.TRANS_SINE)
	UiStyle.intro(box.get_children(), 0.05, 0.025)
	play_button.grab_focus.call_deferred()
	_ML.release()

func open_options() -> void:
	_return_focus = get_viewport().gui_get_focus_owner() as Button
	loadout_panel.visible = false
	_menu.visible = false
	version_label.visible = false
	options.open()

func open_credits() -> void:
	_return_focus = get_viewport().gui_get_focus_owner() as Button
	loadout_panel.visible = false
	_menu.visible = false
	version_label.visible = false
	credits.open()

func _input(_event: InputEvent) -> void:
	if _leaving:
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if options == null or not options.visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		options.request_close()

func _update_difficulty() -> void:
	var id := GameSettings.difficulty_preset()
	_push_context.text = "Chain skillshots to build your multiplier." if id == 1 else "%s   /   Unranked     ·     Daily uses Standard" % GameSettings.DIFFICULTY_NAMES[id]

func _menu_back() -> void:
	_update_difficulty()
	_menu.visible = true
	version_label.visible = true
	var target := _return_focus if is_instance_valid(_return_focus) else play_button
	target.grab_focus.call_deferred()

## Unattended start (exe QA): user args `--endless [--seed=N]`, `--arena`, `--training` skip the title; `--bot` attaches the test bot.
func _route_args() -> bool:
	var args := OS.get_cmdline_user_args()
	TestBot.attach(get_tree())
	var path := ""
	if args.has("--endless"):
		path = ENDLESS_SCENE
	elif args.has("--arena"):
		path = PLAY_SCENE
		ARENA_RUN.begin(get_tree(), randi())
	elif args.has("--training"):
		path = TRAINING_SCENE
	_set_training(path == TRAINING_SCENE)
	if path == "":
		return false
	if get_tree().has_meta(RunStats.META):
		get_tree().remove_meta(RunStats.META)
	get_tree().change_scene_to_file.call_deferred(path)
	return true

func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := UiStyle.big_button(text.to_upper(), cb, 52.0)
	parent.add_child(b)
	return b

## Training mode flag read by test_room.gd (it adds the TrainingRange aim trainer only when set).
func _set_training(on: bool) -> void:
	if on:
		get_tree().set_meta(&"training_mode", true)
	elif get_tree().has_meta(&"training_mode"):
		get_tree().remove_meta(&"training_mode")

func play_endless() -> void:
	ARENA_RUN.end(get_tree())
	_set_training(false)
	_go(ENDLESS_SCENE)

func play() -> void:
	if arena_button != null and arena_button.disabled:
		return
	DailySeed.clear(get_tree())
	ARENA_RUN.begin(get_tree(), randi())
	_set_training(false)
	_go(PLAY_SCENE)

func play_training() -> void:
	DailySeed.clear(get_tree())
	ARENA_RUN.end(get_tree())
	_set_training(true)
	_go(TRAINING_SCENE)

## Fade to black, then switch. Headless (no background) switches at once.
func _go(path: String) -> void:
	if _leaving:
		return
	_leaving = true
	if get_tree().has_meta(RunStats.META):
		get_tree().remove_meta(RunStats.META)
	if _fade != null and background:
		_fade.mouse_filter = Control.MOUSE_FILTER_STOP
		var tw := _fade.create_tween()
		tw.tween_property(_fade, "color:a", 1.0, 0.25).set_trans(Tween.TRANS_SINE)
		await tw.finished
	if get_tree().change_scene_to_file(path) != OK:
		push_error("Cannot load " + path)
		_leaving = false
		if _fade != null:
			_fade.color.a = 0.0
			_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE

## Reuse the playable warehouse instead of spawning an arena, training HUD and player on the title.
func _build_background() -> void:
	ChunkMats.warm()
	var hall := (load("res://game/world/chunks/warehouse_hall.tscn") as PackedScene).instantiate() as ChunkBase
	hall.build_static()
	add_child(hall)
	hall.build_dynamic()
	arena = hall
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = UiStyle.TEXT_DIM
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	add_child(world)
	camera = Camera3D.new()
	camera.fov = 63.0
	camera.current = true
	add_child(camera)
	_orbit()

func _orbit() -> void:
	if camera == null:
		return
	var pan := sin(_t * 0.07)
	camera.position = Vector3(1.8 + 1.4 * pan, 2.0 + 0.1 * pan, -3.2)
	camera.look_at(Vector3(-3.3, 3.1, -18.0))

func _process(dt: float) -> void:
	_t += dt
	_orbit()

func _spacer(parent: Control, h: float) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	parent.add_child(g)

func _hairline() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(1, 1, 1, 0.1)
	r.custom_minimum_size = Vector2(0, 1)
	return r
