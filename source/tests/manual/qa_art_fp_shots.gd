extends Node
## First-person art capture (GUI, silent, background). Contact sheets in docs/reports/ART-02/fp_<tag>_<sheet>.jpg
##   .\tools\bg.ps1 res://tests/manual/qa_art_fp_shots.tscn --audio-driver Dummy --resolution 1920x1080 -- <tag> <ar|smg|hands|kick|hook|all>
const TILE := Vector2i(800, 450)
const COLS := 3
var tag := "cap"
var player: Player
var rig: CameraRig
var _frames: Array[Image] = []

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _grab() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	# viewmodel lives in the lower right: crop the right 60 % x lower 70 %
	var s := img.get_size()
	img = img.get_region(Rect2i(int(s.x * 0.15), int(s.y * 0.3), int(s.x * 0.7), int(s.y * 0.7)))
	img.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
	_frames.append(img)

func _sheet(nm: String) -> void:
	var rows := ceili(float(_frames.size()) / COLS)
	var out := Image.create_empty(TILE.x * COLS, TILE.y * rows, false, Image.FORMAT_RGB8)
	for i in _frames.size():
		var f := _frames[i]
		f.convert(Image.FORMAT_RGB8)
		out.blit_rect(f, Rect2i(Vector2i.ZERO, TILE), Vector2i(i % COLS * TILE.x, i / COLS * TILE.y))
		for k in i + 1:
			out.fill_rect(Rect2i(i % COLS * TILE.x + 4 + k * 7, i / COLS * TILE.y + 4, 5, 5), Color.WHITE)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/reports/ART-02"))
	out.save_jpg(ProjectSettings.globalize_path("res://docs/reports/ART-02/fp_%s_%s.jpg" % [tag, nm]), 0.85)
	print("FP SHEET ", nm, " frames=", _frames.size())
	_frames.clear()

func _boot(first: StringName) -> Node:
	Loadout.set_slots(first, &"revolver" if first != &"revolver" else &"pump")
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _wait(50)
	player = main.get_node("Player") as Player
	rig = player.camera_rig
	player.global_position = Vector3(2, 0.1, 9)
	player.reset_physics_interpolation()
	var d := Vector3(0, 1.5, -10)
	rig.yaw = atan2(-d.x, -d.z)
	rig.pitch = 0.0
	await _wait(30)
	return main

func _reload_sheet(id: StringName) -> void:
	var main: Node = await _boot(id)
	var h := player.weapon_holder
	await _grab()
	h.states[0].mag = 1
	h._start_reload()
	var t0 := Time.get_ticks_msec()
	var rt: float = h.state().def.reload_time
	for k in 11:
		var at := (0.04 + 0.92 * float(k) / 10.0) * rt
		var left: float = at - (Time.get_ticks_msec() - t0) / 1000.0
		if left > 0.0:
			await _secs(left)
		await _grab()
	await _secs(0.6)
	await _sheet("reload_" + String(id))
	main.queue_free()
	await _wait(5)

func _kick_hook_sheet() -> void:
	var main: Node = await _boot(&"revolver")
	player.kick.cooldown = 0.0
	player.kick.try_kick()
	var t0 := Time.get_ticks_msec()
	for k in [0.03, 0.08, 0.14, 0.22]:
		var left: float = k - (Time.get_ticks_msec() - t0) / 1000.0
		if left > 0.0:
			await _secs(left)
		await _grab()
	await _secs(0.6)
	rig.pitch = 0.5
	await _wait(5)
	Input.action_press("grapple")
	t0 = Time.get_ticks_msec()
	for k in [0.05, 0.15, 0.3, 0.5]:
		var left: float = k - (Time.get_ticks_msec() - t0) / 1000.0
		if left > 0.0:
			await _secs(left)
		await _grab()
	for k in 4:
		await _secs(0.25)
		if k == 1 or k == 3:
			await _grab()
	Input.action_release("grapple")
	await _sheet("kick_hook")
	main.queue_free()
	await _wait(5)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		tag = args[0]
	var what := args[1] if args.size() > 1 else "all"
	if what in ["ar", "all"]:
		await _reload_sheet(&"ar")
	if what in ["smg", "all"]:
		await _reload_sheet(&"smg")
	if what in ["kick", "hook", "hands", "all"]:
		await _kick_hook_sheet()
	get_tree().quit(0)
