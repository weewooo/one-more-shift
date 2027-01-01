extends Node
## GP-2.5 leg capture (GUI, background). Deterministic: drives KickLeg poses directly.
##   .\tools\bg.ps1 res://tests/manual/qa_gp25_legs.tscn --audio-driver Dummy --resolution 1920x1080 -- <tag>
## Writes docs/reports/GP-2.5/legs_<tag>_<kick|slide|slidekick>.jpg
const TILE := Vector2i(640, 360)
const COLS := 4
var _frames: Array[Image] = []
var leg: KickLeg

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _grab() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var s := img.get_size()
	img = img.get_region(Rect2i(0, int(s.y * 0.3), s.x, int(s.y * 0.7)))
	img.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
	img.convert(Image.FORMAT_RGB8)
	_frames.append(img)

func _sheet(tag: String, nm: String) -> void:
	var rows := ceili(float(_frames.size()) / COLS)
	var out := Image.create_empty(TILE.x * COLS, TILE.y * rows, false, Image.FORMAT_RGB8)
	for i in _frames.size():
		out.blit_rect(_frames[i], Rect2i(Vector2i.ZERO, TILE), Vector2i(i % COLS * TILE.x, i / COLS * TILE.y))
		for k in i + 1:
			out.fill_rect(Rect2i(i % COLS * TILE.x + 4 + k * 7, i / COLS * TILE.y + 4, 5, 5), Color.WHITE)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/reports/GP-2.5"))
	out.save_jpg(ProjectSettings.globalize_path("res://docs/reports/GP-2.5/legs_%s_%s.jpg" % [tag, nm]), 0.85)
	_frames.clear()

func _pose(since: float, slide: float) -> void:
	leg.since_kick = since
	leg.sliding = slide > 0.0
	leg._slide = slide
	leg._landing = 0.0
	leg.visible = true
	leg._pose()
	pass
	if leg.has_method("_post_pose"):
		leg.call("_post_pose")
	await _grab()

func _ready() -> void:
	var tag := "cap"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		tag = args[0]
	Loadout.set_slots(&"ar", &"revolver")
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _wait(50)
	var player := main.get_node("Player") as Player
	player.global_position = Vector3(2, 0.1, 9)
	player.reset_physics_interpolation()
	player.camera_rig.yaw = 0.0
	player.camera_rig.pitch = 0.0
	await _wait(30)
	leg = player.kick.leg
	leg.set_process(false)
	for t in [0.0, 0.04, 0.08, 0.11, 0.14, 0.19, 0.26, 0.34]:
		await _pose(t, 0.0)
	await _sheet(tag, "kick")
	for s in [0.0, 0.25, 0.5, 0.75, 1.0, 1.0, 0.5, 0.15]:
		await _pose(99.0, s)
	await _sheet(tag, "slide")
	for t in [0.0, 0.04, 0.08, 0.11, 0.14, 0.19, 0.26, 0.34]:
		await _pose(t, 1.0)
	await _sheet(tag, "slidekick")
	get_tree().quit(0)
