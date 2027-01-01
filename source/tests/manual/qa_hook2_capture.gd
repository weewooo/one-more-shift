extends Node
## HOOK-2 visual + numeric capture (non-headless via tools\bg.ps1):
##   .\tools\bg.ps1 res://tests/manual/qa_hook2_capture.tscn --audio-driver Dummy --resolution 1280x720 -- --prefix=before
## Per scenario: a contact sheet of frames every ~50 ms (sim time), a few full-size key frames and a CSV of the enemy
## (observed point / speed, LocalTime) and player (position / velocity) every physics tick. Output: docs/reports/HOOK-2/.
const OUT := "res://docs/reports/HOOK-2/"
const FRAME_TICKS := 6          ## 6 ticks at 120 Hz = 50 ms
const THUMB := Vector2i(426, 240)
const COLS := 6

var main: Node
var player: Player
var rig: CameraRig
var _rows: Array[String] = []
var _thumbs: Array[Image] = []
var _tick := 0
var _enemy: Node3D
var _prev_pt := Vector3.ZERO
var _rec := false
var _scn := ""

func _prefix() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--prefix="):
			return a.get_slice("=", 1)
	return "before"

func _physics_process(dt: float) -> void:
	if not _rec or player == null:
		return
	_tick += 1
	var ept := Vector3.ZERO
	var espd := 0.0
	var ets := 1.0
	var susp := false
	if is_instance_valid(_enemy):
		ept = Launch.point_of(_enemy)
		espd = (ept - _prev_pt).length() / dt if _tick > 1 else 0.0
		_prev_pt = ept
		var lt: Variant = _enemy.get("local_time")
		if lt is LocalTime:
			ets = (lt as LocalTime).scale
		susp = _enemy.has_method("is_suspended") and bool(_enemy.call("is_suspended"))
	var eye := player.camera_rig.camera.global_position
	_rows.append("%s,%d,%.3f,%.2f,%.2f,%.2f,%.2f,%.2f,%d,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%d,%.2f" % [
		_scn, _tick, _tick / 120.0, ept.x, ept.y, ept.z, espd, ets, int(susp), eye.distance_to(ept) if ept != Vector3.ZERO else 0.0,
		player.global_position.x, player.global_position.y, player.global_position.z,
		player.velocity.x, player.velocity.y, player.velocity.z, player.velocity.length(),
		player.grapple.phase, player.grapple.rope_len])

func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _frame(name: String, full := false) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)   # the viewmodel layer leaves alpha < 1; drop it so viewers do not composite on black
	if full:
		img.save_png(ProjectSettings.globalize_path(OUT) + "%s_%s.png" % [_prefix(), name])
	img.resize(THUMB.x, THUMB.y, Image.INTERPOLATE_BILINEAR)
	_thumbs.append(img)

func _sheet(name: String) -> void:
	if _thumbs.is_empty():
		return
	var rows := int(ceil(_thumbs.size() / float(COLS)))
	var sheet := Image.create_empty(THUMB.x * COLS, THUMB.y * rows, false, _thumbs[0].get_format())
	for i in _thumbs.size():
		sheet.blit_rect(_thumbs[i], Rect2i(Vector2i.ZERO, THUMB), Vector2i((i % COLS) * THUMB.x, (i / COLS) * THUMB.y))
	sheet.save_png(ProjectSettings.globalize_path(OUT) + "%s_%s_sheet.png" % [_prefix(), name])
	print("HOOK2 sheet ", name, " frames ", _thumbs.size())
	_thumbs.clear()

## Records `frames` thumbnails every FRAME_TICKS ticks; full-size copies for the indices in `full`.
func _film(name: String, frames: int, full: Array = [], each: Callable = Callable()) -> void:
	for i in frames:
		if each.is_valid():
			each.call(i)
		await _frame("%s_%02d" % [name, i], full.has(i))
		await _ticks(FRAME_TICKS)
	_sheet(name)

func _release_all() -> void:
	for a in ["move_forward", "move_back", "sprint", "crouch", "jump", "move_left", "move_right", "grapple", "fire"]:
		Input.action_release(a)

func _place(pos: Vector3, look: Vector3) -> void:
	_release_all()
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _ticks(20)
	_aim(look)
	await _ticks(4)

func _aim(p: Vector3) -> void:
	for k in ["_kick_pitch", "_kick_yaw", "_recoil_pitch", "_recoil_yaw", "_trauma"]:
		rig.set(k, 0.0)
	var d := (p - rig.camera.global_position).normalized()
	rig.yaw = atan2(-d.x, -d.z)
	rig.pitch = asin(clampf(d.y, -0.999, 0.999))
	rig._process(1.0 / 60.0)

func _spawn_enemy(pos: Vector3) -> Node3D:
	var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Node3D
	e.set("ai_enabled", false)
	main.add_child(e)
	e.global_position = pos
	e.rotation.y = PI
	await _ticks(40)
	return e

func _begin(scn: String, enemy: Node3D) -> void:
	_scn = scn
	_enemy = enemy
	_tick = 0
	_rec = true

func _end() -> void:
	_rec = false
	if is_instance_valid(_enemy):
		_enemy.queue_free()
	_enemy = null
	_release_all()
	await _ticks(30)

func _lash_scenario(scn: String, strafe: bool, kick_after: bool) -> void:
	player.lash.cooldown = 0.0
	player.kick.cooldown = 0.0
	var start := Vector3(-4, 0.1, 14)
	await _place(start, Vector3(-4, 1.2, 2))
	var e := await _spawn_enemy(Vector3(-4, 0.0, 2))
	_aim(Launch.point_of(e))
	await _ticks(2)
	_begin(scn, e)
	await _frame("%s_pre" % scn)
	Input.action_press("grapple")
	var kicked := [false]
	await _film(scn, 48, [1, 3, 6, 10, 16], func(i: int) -> void:
		if i == 2:
			Input.action_release("grapple")
		if strafe and i == 3:
			Input.action_press("move_right")
		if kick_after and not kicked[0] and i >= 4 and is_instance_valid(e) and player.kick.targets_in_cone(rig.camera.global_position, -rig.camera.global_basis.z).has(e):
			kicked[0] = player.kick.try_kick()
			print("HOOK2 ", scn, " kick at frame ", i, " hit ", kicked[0]))
	print("HOOK2 ", scn, " lashed launched=", Launch.is_launched(e) if is_instance_valid(e) else false)
	await _end()

func _grapple_scenario(scn: String, start: Vector3, aim: Vector3, hold_frames: int, frames: int) -> void:
	await _place(start, aim)
	_begin(scn, null)
	Input.action_press("grapple")
	await _film(scn, frames, [1, 3, 8, hold_frames + 2], func(i: int) -> void:
		if i == hold_frames:
			Input.action_release("grapple"))
	await _end()

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	main = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _ticks(60)
	GameSettings.set_value(&"sprint_toggle", false, false)
	player = main.get_node("Player") as Player
	rig = player.camera_rig
	for en in get_tree().get_nodes_in_group(&"enemy"):
		en.queue_free()
	await _ticks(10)
	await _lash_scenario("lash_stand", false, false)
	await _lash_scenario("lash_strafe", true, false)
	await _lash_scenario("lash_kick", false, true)
	await _grapple_scenario("grapple_beam", Vector3(3, 0.1, 14), Vector3(3, 10.7, 0), 22, 36)
	await _grapple_scenario("grapple_swing", Vector3(10, 0.1, 10), Vector3(3, 10.7, 0), 26, 36)
	var f := FileAccess.open(ProjectSettings.globalize_path(OUT) + "%s_log.csv" % _prefix(), FileAccess.WRITE)
	f.store_line("scn,tick,t,ex,ey,ez,espeed,escale,susp,edist,px,py,pz,pvx,pvy,pvz,pspeed,gphase,ropelen")
	for r in _rows:
		f.store_line(r)
	f.close()
	print("HOOK2 CAPTURE DONE rows ", _rows.size())
	get_tree().quit(0)
