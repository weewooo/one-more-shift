class_name TitleScreen
extends Node
const _ML := preload("res://game/core/mouse_lock.gd")
## Title: a slow tracking shot through the warehouse, a left menu column
## with a separate game mode picker, a fade-to-black on start, credits in Options,
## and the version number. `background` can be turned off for headless runs of other tests.

const PLAY_SCENE := "res://game/world/enemy_arena.tscn"
const PUSH_SCENE := "res://game/world/gen/push.tscn"
const ENDLESS_SCENE := "res://game/world/gen/endless.tscn"      ## Roaming, and own routes
const TRAINING_SCENE := "res://game/main.tscn"
const CREDITS_SCENE := "res://game/ui/credits_screen.tscn"
const FALLBACK_VERSION := "0.3.4"
const ARENA_RUN := preload("res://game/modes/arena_run.gd")
const PICKER := preload("res://game/ui/mode_picker.gd")
const MASTERY := "res://game/ui/mastery_panel.gd"
const EDITOR := "res://game/ui/route_editor.gd"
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
var picker: PICKER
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
var notes: PanelContainer
var notes_button: Button
const UpdateCheck := preload("res://game/ui/update_check.gd")
const ONLINE := preload("res://game/ui/online_text.gd")
var together_button: Button
const SEEN_NOTES := "user://last_patch_notes.txt"

static func version() -> String:
	var v := str(ProjectSettings.get_setting("application/config/version", ""))
	return v if v != "" else FALLBACK_VERSION

## Accept a revision supplied by the exporter or the first line of the
## distribution's BUILD.txt. Never render arbitrary manifest contents.
static func revision(line: String) -> String:
	for part in line.strip_edges().split(" ", false):
		if part.length() >= 7 and part.length() <= 64 and part.is_valid_hex_number(false):
			return part.left(7).to_lower()
	return ""

static func version_text() -> String:
	var label := "v" + version()
	if not OS.has_feature("private_preview") and not OS.has_feature("editor"):
		return label
	var build := revision(str(ProjectSettings.get_setting("application/config/build_id", "")))
	var exe := OS.get_executable_path()
	var manifest := exe.get_base_dir().path_join("BUILD.txt")
	if build.is_empty() and FileAccess.file_exists(manifest):
		var file := FileAccess.open(manifest, FileAccess.READ)
		if file != null and file.get_length() <= 16384:
			build = revision(file.get_line())
	if build.is_empty():
		# Local builds lacking a manifest get a timestamp ID, never a fake commit.
		var path := "res://game/ui/title_screen.gd" if OS.has_feature("editor") else exe
		build = "local-%x" % FileAccess.get_modified_time(path)
	return "%s   /   INTERNAL   %s" % [label, build]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	UnlockAccount.ensure()
	get_tree().remove_meta(&"custom_route")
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
	var surface := UiStyle.menu_surface(root, Vector2(1350, 880))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 90)
	margin.add_theme_constant_override("margin_top", 48)
	margin.add_theme_constant_override("margin_bottom", 70)
	surface.add_child(margin)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.custom_minimum_size = Vector2(506, 0)
	margin.add_child(box)
	box.add_child(UiStyle.masthead("MAIN MENU", 22))
	var title := UiStyle.heading(UiStyle.PRODUCT_NAME, 86, UiStyle.TEXT)
	box.add_child(title)
	_push_context = UiStyle.label("", true, 20)
	box.add_child(_push_context)
	_update_difficulty()
	_spacer(box, 28)
	var net := get_node_or_null("/root/Net")
	play_button = _button(box, "Play", open_modes)
	play_button.custom_minimum_size.y = 68.0
	play_button.add_theme_font_size_override("font_size", 40)
	if ONLINE.supported(net):
		together_button = _button(box, "Join a friend", open_lobby)
	_spacer(box, 4)
	if ResourceLoader.exists(MASTERY):
		_button(box, "Progression", _open_mastery)
	_button(box, "Loadout", func() -> void:
		_return_focus = get_viewport().gui_get_focus_owner() as Button
		loadout_panel.open())
	_spacer(box, 14)
	box.add_child(_hairline())
	_spacer(box, 14)
	for item in [["Options", open_options], ["Patch notes", _toggle_notes], ["Quit", func() -> void: get_node("/root/AudioDirector").quit_game()]]:
		var q := _button(box, item[0], item[1])
		if item[0] == "Patch notes":
			notes_button = q
		q.custom_minimum_size.y = 46.0
		q.add_theme_font_size_override("font_size", 26)
		q.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	version_label = UiStyle.label(version_text(), true, 23)
	version_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version_label.offset_left = -596.0
	version_label.offset_top = -60.0
	version_label.offset_right = -68.0
	version_label.offset_bottom = -26.0
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	surface.add_child(version_label)
	var updates := UpdateCheck.new()
	updates.name = "UpdateCheck"
	updates.installed = version()
	updates.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	updates.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	updates.grow_vertical = Control.GROW_DIRECTION_BEGIN
	updates.offset_left = -340
	updates.offset_right = -68
	updates.offset_top = -126
	updates.offset_bottom = -72
	surface.add_child(updates)
	_build_notes(surface, updates)
	version_label.visibility_changed.connect(func() -> void:
		updates.title_visible = version_label.is_visible_in_tree()
		updates.refresh_visibility())
	options = OptionsMenu.new()
	options.theme = _theme
	options.visible = false
	options.closed.connect(_menu_back)
	root.add_child(options)
	_menu = surface
	_build_modes(net)
	loadout_panel = LoadoutPanel.new()
	loadout_panel.theme = _theme
	loadout_panel.visibility_changed.connect(func() -> void:
		_menu.visible = not loadout_panel.visible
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
	if ONLINE.supported(net) and (net.phase != ONLINE.Phase.OFF or not net.failure.is_empty()):
		open_lobby()               # back from a match, or it ended with a reason
	elif get_tree().has_meta(&"course_reopen") and picker.choices.has("route"):
		_return_focus = play_button
		_menu.hide()
		version_label.hide()
		picker.selected = "route"
		_open_editor.call_deferred()
	else:
		play_button.grab_focus.call_deferred()
	_ML.release()

func _build_notes(surface: Control, updates: UpdateCheck) -> void:
	notes = PanelContainer.new()
	notes.name = "PatchNotes"
	notes.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	notes.offset_left = -642
	notes.offset_right = -68
	notes.offset_top = -386
	notes.offset_bottom = 273
	notes.grow_vertical = Control.GROW_DIRECTION_BOTH
	surface.add_child(notes)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	notes.add_child(column)
	column.add_child(UiStyle.masthead("PATCH NOTES", 32))
	var schedule := "Checks once per session and on request." if UpdateCheck.automatic() else "Checks only when you select Check releases."
	for item in [
		["HITS AND WOUNDS", "Enemies stagger, fall and get up again. Badly wounded ones limp or crawl. New blood."],
		["ZOMBIE AND PUSH", "Zombie: new look, they surround you, more points and ammo. Push: new halls, desert and canyon, faster start."],
		["GUNS", "New hands and reloads. One loadout screen, guns and skins to unlock with wages or challenges."],
		["WITH A FRIEND", "The same game as alone, plus 1 v 1. Both need this version. Your friend sees your display name and may see your IP address."],
		["PUBLIC RELEASES", schedule + " GitHub receives your IP address. On installed Windows builds, Update downloads the installer, checks it and restarts the game. View release opens GitHub."]
	]:
		column.add_child(UiStyle.heading(item[0], 24, UiStyle.TEXT))
		var body := UiStyle.label(item[1], true, 20)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var check := Button.new()
	check.name = "CheckReleases"
	check.text = "CHECK RELEASES"
	check.custom_minimum_size = Vector2(206, 44)
	check.add_theme_font_size_override("font_size", 19)
	row.add_child(check)
	var status := UiStyle.label("", false, 19)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(status)
	updates.bind_details(check, status)
	var last := FileAccess.open(SEEN_NOTES, FileAccess.READ)
	notes.visible = last == null or last.get_length() > 128 or last.get_line() != version_text()
	if last != null:
		last.close()
	notes_button.text = "HIDE PATCH NOTES" if notes.visible else "PATCH NOTES"
	if notes.visible:
		# Keep the first view non-modal. A failed write only repeats the notes.
		preload("res://game/core/safe_config.gd")._replace(SEEN_NOTES, version_text().to_utf8_buffer())

func _toggle_notes() -> void:
	notes.visible = not notes.visible
	notes_button.text = "HIDE PATCH NOTES" if notes.visible else "PATCH NOTES"

func _build_modes(net: Node) -> void:
	picker = PICKER.new()
	picker.name = "ModePicker"
	picker.hide()
	_root.add_child(picker)
	picker.closed.connect(_menu_back)
	if ONLINE.supported(net):
		picker.offered = net.modes()
	picker.together.connect(_open_room)
	picker.add_mode("push", "Push", "Solo   /   Straight ahead", "Fight straight ahead, hall after hall, for as long as you last.", _start_push)
	picker.add_mode("roaming", "Roaming", "Solo   /   Open world", "Roam one large open world and pick your own way through it.", _start_roaming)
	picker.add_mode("daily", "Daily Push", "Solo   /   Daily challenge", "Play the same halls as everybody else today and beat your best score.", _start_daily)
	if ArenaUnlock.is_arena_unlocked():
		picker.add_mode("arena", "Arena", "Solo   /   Upgrades", "Clear waves of enemies and choose upgrades between fights.", play)
	if ResourceLoader.exists("res://game/modes/survival_rules.gd"):
		picker.add_mode("survival", "Zombie", "Solo   /   Calder Freight", "Survive round after round. Kills pay for doors, weapons and perks. Find the power, then the refit press.", _start_survival)
	picker.add_mode("training", "Training", "Solo   /   Practice", "Test your loadout on the range. Practice wallruns, swings and shots on moving targets.", play_training)
	if ResourceLoader.exists(EDITOR):
		picker.add_mode("route", "Route editor", "Solo   /   Custom route", "Build a map of your own on the grid, or put three halls in a row.", _open_editor)
	picker.finish_list(not picker.info.has("arena"))

func open_modes() -> void:
	_return_focus = play_button
	_menu.hide()
	version_label.hide()
	picker.open()

func _open_mastery() -> void:
	_return_focus = get_viewport().gui_get_focus_owner() as Button
	_menu.hide()
	version_label.hide()
	var panel: Control = load(MASTERY).new()
	panel.theme = _theme
	_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.closed.connect(_menu_back)
	panel.closed.connect(panel.queue_free)
	panel.open()

func _open_editor() -> void:
	picker.hide()
	var editor: Control = load(EDITOR).new()
	editor.theme = _theme
	_root.add_child(editor)
	editor.closed.connect(picker.open)
	editor.course_requested.connect(func() -> void:
		DailySeed.clear(get_tree())
		get_tree().remove_meta(&"oms_survival")
		ARENA_RUN.end(get_tree())
		_set_training(false)
		_go("res://game/world/editor/course.tscn"))
	editor.play_requested.connect(func(_seed: int) -> void:
		DailySeed.clear(get_tree())
		play_endless())

func _start_push() -> void:
	DailySeed.clear(get_tree())
	play_push()

func _start_roaming() -> void:
	DailySeed.clear(get_tree())
	play_endless()

func _start_daily() -> void:
	DailySeed.begin(get_tree())
	play_push()

func _start_survival() -> void:
	DailySeed.clear(get_tree())
	get_tree().set_meta(&"oms_survival", true)
	ARENA_RUN.begin(get_tree(), randi())
	_set_training(false)
	_go(PLAY_SCENE)

## A room of our own for the mode that was picked. BACK leads to the mode page again.
func _open_room(mode: StringName, options: Dictionary) -> void:
	picker.hide()
	open_lobby()
	var lobby := _root.get_node("Lobby")
	lobby.closed.disconnect(_menu_back)
	lobby.closed.connect(picker.open)
	lobby.open_game(mode, options)

func open_lobby() -> void:
	_return_focus = together_button
	_menu.hide()
	version_label.hide()
	var old := _root.get_node_or_null("Lobby")
	if old != null:
		old.name = "OldLobby"
	var lobby := preload("res://game/ui/online_lobby.gd").new()
	lobby.name = "Lobby"
	lobby.picker = picker
	lobby.closed.connect(_menu_back)
	lobby.update_wanted.connect(func() -> void:
		notes.show()
		notes_button.text = "HIDE PATCH NOTES"
		var check := notes.find_child("CheckReleases", true, false) as Button
		_return_focus = check
		check.pressed.emit())
	_root.add_child(lobby)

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
	if notes != null and notes.is_visible_in_tree() and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		_toggle_notes()
		play_button.grab_focus()
		return
	if options == null or not options.visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		options.request_close()

func _update_difficulty() -> void:
	var id := GameSettings.difficulty_preset()
	_push_context.text = "Choose Play, then Training to try the controls." if id == 1 else "%s   /   Unranked     ·     Daily uses Standard" % GameSettings.DIFFICULTY_NAMES[id]

func _menu_back() -> void:
	_update_difficulty()
	_menu.visible = true
	version_label.visible = true
	var target := _return_focus if is_instance_valid(_return_focus) else play_button
	target.grab_focus.call_deferred()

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

func play_push() -> void:
	ARENA_RUN.end(get_tree())
	_set_training(false)
	_go(PUSH_SCENE)

func play_endless() -> void:
	ARENA_RUN.end(get_tree())
	_set_training(false)
	_go(ENDLESS_SCENE)

func play() -> void:
	get_tree().remove_meta(&"oms_survival")
	if not ArenaUnlock.is_arena_unlocked():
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
	const LOADING := preload("res://game/ui/shift_loading.gd")
	LOADING.Art.prepare(LOADING.mode_of(get_tree(), path))
	if get_tree().has_meta(RunStats.META):
		get_tree().remove_meta(RunStats.META)
	if _fade != null and background:
		_fade.mouse_filter = Control.MOUSE_FILTER_STOP
		var tw := _fade.create_tween()
		tw.tween_property(_fade, "color:a", 1.0, 0.25).set_trans(Tween.TRANS_SINE)
		await tw.finished
	if preload("res://game/ui/shift_loading.gd").go(get_tree(), path) != OK:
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
	var fx := get_node_or_null("/root/FxDirector")
	if fx != null:
		fx.warm_mode = ""
		fx.veil(self)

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
