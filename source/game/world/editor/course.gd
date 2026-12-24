extends Node3D
## Time trial on an own map. Test maps do not write progression or run records.
## For two the same scene, clock and goal belong to game/net/modes/course_link.gd, and nothing pauses.
const Map := preload("res://game/world/editor/course_data.gd")
const Geometry := preload("res://game/world/editor/course_geometry.gd")
const Load := preload("res://game/ui/shift_loading.gd")
const TITLE := "res://game/ui/title_screen.tscn"
const COURSE := "res://game/world/editor/course.tscn"
var data := {}
var player: Player
var target: Vector3
var plan: Control
var timer: Label
var hint: Label
var overlay: ColorRect
var caption: Label
var resume: Button
var retry: Button
var elapsed := 0.0
var ended := false
var leaving := false
var start: Vector3
var shared := false     ## played by two

func _ready() -> void:
	var tree := get_tree()
	var request: Variant = tree.get_meta(&"course_data", {})
	if tree.has_meta(&"course_data"):
		tree.remove_meta(&"course_data")
	var net := get_node_or_null("/root/Net")
	if not Map.issue(request).is_empty():
		_leave.bind(TITLE).call_deferred()
		return
	data = request
	var room := Geometry.new()
	if not room.build(data):
		room.free()
		_leave.bind(TITLE).call_deferred()
		return
	add_child(room)
	room.build_dynamic()
	var light := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("29343d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ccdeef")
	env.ambient_light_energy = 0.65
	light.environment = env
	add_child(light)
	var cells := room.cells
	var spawn := cells.find(Map.Tile.START)
	start = Map.center(spawn)
	target = Map.center(cells.find(Map.Tile.FINISH))
	for i in Map.COUNT:
		if cells[i] != Map.Tile.TARGET:
			continue
		var dummy := preload("res://game/world/dummy.tscn").instantiate() as Node3D
		dummy.position = Map.center(i) + Vector3(3.2, 0, -3.2)
		add_child(dummy)
	add_child(Hud.new())
	player = preload("res://game/player/player.tscn").instantiate()
	player.name = "Player"
	player.position = start + Vector3.UP * 0.15
	add_child(player)
	player.health.auto_restart = false
	for side in 4:
		if Map.connects(cells, spawn, side):
			player.camera_rig.yaw = -side * PI / 2.0
			break
	shared = net != null and net.active
	_ui()
	MouseLock.capture()
	if shared:
		net.world_ready.call_deferred(self, player, "course")

func _ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	timer = UiStyle.heading("", 26)
	timer.position = Vector2(26, 22)
	layer.add_child(timer)
	hint = UiStyle.label("", false, 20)
	hint.position = Vector2(26, 60)
	layer.add_child(hint)
	plan = Control.new()
	plan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(plan)
	plan.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	plan.offset_left = -192
	plan.offset_right = -24
	plan.offset_top = 24
	plan.offset_bottom = 156
	plan.draw.connect(_draw_plan)
	overlay = ColorRect.new()
	overlay.theme = UiStyle.make_theme()
	overlay.color = Color("071014ed")
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	UiStyle.menu_surface(overlay, Vector2(720, 600)).add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 470
	col.add_theme_constant_override("separation", 13)
	center.add_child(col)
	col.add_child(UiStyle.masthead("TOGETHER   /   YOUR MAP" if shared else "SOLO   /   LOCAL MAP", 20))
	caption = UiStyle.heading("", 46, UiStyle.TEXT)
	col.add_child(caption)
	resume = UiStyle.big_button("RESUME", _resume)
	retry = UiStyle.big_button("RETRY", _retry)
	var buttons: Array = [resume, retry, UiStyle.big_button("EDIT MAP", _edit), UiStyle.big_button("MAIN MENU", _leave.bind(TITLE))]
	if shared:
		retry.free()
		retry = resume
		buttons[2].free()
		buttons[3].free()
		buttons = [resume, UiStyle.big_button("LEAVE THE GAME", func() -> void: get_node(^"/root/Net").leave())]
	for b: Button in buttons:
		col.add_child(b)
	overlay.hide()
	# Only pause input and the overlay remain active during a pause.
	set_process_input(true)
	process_mode = Node.PROCESS_MODE_ALWAYS
	for child in get_children():
		if child != layer:
			child.process_mode = Node.PROCESS_MODE_PAUSABLE

func _input(event: InputEvent) -> void:
	if overlay == null or leaving or not event.is_action_pressed(&"pause"):
		return
	get_viewport().set_input_as_handled()
	if overlay.visible:
		if not ended:
			_resume()
	else:
		_show("PAUSED", false)

func at_goal(who: Node3D) -> bool:
	var at := who.global_position
	return absf(at.x - target.x) <= 2 and absf(at.z - target.z) <= 2 and absf(at.y) < 0.3 and (who != player or player.is_on_floor())

func _physics_process(dt: float) -> void:
	if player == null or (overlay.visible and not shared) or leaving:
		return
	plan.queue_redraw()
	var pos := player.global_position
	if not shared and (elapsed > 0.0 or pos.distance_to(start) > 0.35):
		elapsed += dt
	timer.text = "%s    /    %.2f s" % ["YOUR MAP" if shared else "LOCAL MAP", elapsed]
	var local := Basis(Vector3.UP, -player.camera_rig.yaw) * (target - pos)
	var angle := atan2(local.x, -local.z)
	var bearing := "AHEAD" if absf(angle) < 0.35 else ("RIGHT" if angle > 0 else "LEFT")
	if absf(angle) > 2.7:
		bearing = "BEHIND"
	hint.text = "GREEN FINISH    %d m    /    %s" % [roundi(local.length()), bearing]
	if shared:
		return
	if player.dead or pos.y < -2:
		_show("RUN ENDED", true)
	elif at_goal(player):
		_show("FINISH    /    %.2f s" % elapsed, true)

func _draw_plan() -> void:
	var step := 17.0
	var pad := (plan.size - Vector2(Map.WIDTH, Map.HEIGHT) * step) * 0.5
	plan.draw_rect(Rect2(Vector2.ZERO, plan.size), Color("091419cf"))
	for i in Map.COUNT:
		var kind: int = data.cells[i]
		if kind == Map.Tile.VOID:
			continue
		var cell := Map.center(i)
		var origin := pad + Vector2(cell.x, cell.z) * step / Map.SIZE
		var tint := Color("365968") if kind >= Map.Tile.DECK else UiStyle.EDGE
		if kind == Map.Tile.FINISH:
			tint = UiStyle.VITAL
		elif kind == Map.Tile.START:
			tint = UiStyle.ACCENT_DIM
		plan.draw_rect(Rect2(origin, Vector2.ONE * (step - 1)), tint)
		if kind == Map.Tile.TARGET:
			plan.draw_circle(origin + Vector2.ONE * step * 0.5, 2.0, UiStyle.DANGER)
	var pos := player.global_position
	var here := pad + (Vector2(pos.x, pos.z) / Map.SIZE + Vector2.ONE * 0.5) * step
	plan.draw_line(here, here + Vector2.UP.rotated(-player.camera_rig.yaw) * 12.0, UiStyle.ACCENT, 3.0)
	plan.draw_circle(here, 4.0, UiStyle.TEXT)

func _show(title: String, done: bool) -> void:
	ended = done
	caption.text = title
	resume.visible = not done
	overlay.show()
	get_tree().paused = not shared
	MouseLock.release()
	(retry if done else resume).grab_focus()

func _resume() -> void:
	overlay.hide()
	get_tree().paused = false
	MouseLock.capture()

func _retry() -> void:
	get_tree().set_meta(&"course_data", data)
	_leave(COURSE)

func _edit() -> void:
	get_tree().set_meta(&"course_draft", data)
	get_tree().set_meta(&"course_reopen", true)
	_leave(TITLE)

func _leave(path: String) -> void:
	if leaving:
		return
	leaving = true
	get_tree().paused = false
	MouseLock.release()
	if Load.go(get_tree(), path) != OK:
		leaving = false
		if overlay != null:
			_show("COULD NOT LOAD", true)
