extends Node
## Animation QA capture (GUI, silent, background): frame sequences as contact sheets for review.
##   .\tools\bg.ps1 res://tests/manual/qa_anim_shots.tscn --audio-driver Dummy --resolution 1280x720 -- <tag> [fp|enemy|all]
## Writes docs/reports/anim/<tag>_<sheet>.jpg (4 columns of 480x270 tiles, frame label in the corner).

const TILE := Vector2i(480, 270)
const COLS := 4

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
	if OS.get_environment("ANIM_FULL") != "":   # debug: full-res lower-right quarter (viewmodel) per frame
		img.get_region(Rect2i(img.get_size() / 2, img.get_size() / 2)).save_jpg("%s/%s_%08d.jpg" % [OS.get_environment("ANIM_FULL"), tag, Time.get_ticks_msec()], 0.85)
	img.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
	_frames.append(img)

func _sheet(nm: String) -> void:
	var rows := ceili(float(_frames.size()) / COLS)
	var out := Image.create_empty(TILE.x * COLS, TILE.y * rows, false, Image.FORMAT_RGB8)
	for i in _frames.size():
		var f := _frames[i]
		f.convert(Image.FORMAT_RGB8)
		out.blit_rect(f, Rect2i(Vector2i.ZERO, TILE), Vector2i(i % COLS * TILE.x, i / COLS * TILE.y))
		# frame index marker: i+1 small white blocks in the top-left corner
		for k in i + 1:
			out.fill_rect(Rect2i(i % COLS * TILE.x + 4 + k * 7, i / COLS * TILE.y + 4, 5, 5), Color.WHITE)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/reports/anim"))
	out.save_jpg(ProjectSettings.globalize_path("res://docs/reports/anim/%s_%s.jpg" % [tag, nm]), 0.82)
	print("ANIM SHEET ", nm, " frames=", _frames.size())
	_frames.clear()

func _aim_at(p: Vector3) -> void:
	var cam_pos := player.global_position + Vector3(0.0, player.locomotion.eye_height, 0.0)
	var d := (p - cam_pos).normalized()
	rig.yaw = atan2(-d.x, -d.z)
	rig.pitch = asin(clampf(d.y, -0.999, 0.999))
	await get_tree().process_frame

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() and OS.get_environment("ANIM_TAG") != "":
		args = OS.get_environment("ANIM_TAG").split(" ")
	if args.size() > 0:
		tag = args[0]
	var what := args[1] if args.size() > 1 else "all"
	if what == "fp" or what == "all":
		await _fp()
	if what == "enemy" or what == "all":
		await _enemy()
	if what == "read":
		await _readability()
	get_tree().quit(0)

# ---------------------------------------------------------------- first person

func _fp() -> void:
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _wait(60)
	player = main.get_node("Player") as Player
	rig = player.camera_rig
	var h := player.weapon_holder
	player.global_position = Vector3(2, 0.1, 9)
	player.reset_physics_interpolation()
	await _wait(10)
	await _aim_at(player.global_position + Vector3(0, 1.5, -10))
	await _wait(40)
	# --- movement sheet: idle, idle+0.8 s (breathing), sway during a fast turn, after it, walk, sprint, slide, air, landing
	await _grab()
	await _secs(0.8)
	await _grab()
	for i in 5:
		rig.yaw += 0.06
		await get_tree().process_frame
	await _grab()
	await _secs(0.12)
	await _grab()
	Input.action_press("move_forward")
	await _secs(0.5)
	await _grab()
	Input.action_press("sprint")
	await _secs(0.7)
	await _grab()
	Input.action_press("crouch")
	await _secs(0.25)
	await _grab()
	Input.action_release("crouch")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await _secs(0.6)
	Input.action_press("jump")
	await _wait(2)
	Input.action_release("jump")
	await _secs(0.25)
	await _grab()
	var landed := [false]
	player.locomotion.landed.connect(func(_s): landed[0] = true, CONNECT_ONE_SHOT)
	for i in 120:
		if landed[0]:
			break
		await get_tree().physics_frame
	await _wait(3)
	await _grab()
	await _wait(8)
	await _grab()
	await _sheet("fp_move")
	# --- revolver: fire frames, reload timeline
	player.global_position = Vector3(2, 0.1, 9)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _aim_at(player.global_position + Vector3(0, 1.5, -10))
	await _secs(0.6)
	h._fire_buffer = 0.3
	h._try_fire()
	for f in [1, 2, 3, 5, 9, 16]:
		await get_tree().process_frame
		if f in [1, 3, 5, 9, 16]:
			await _grab()
	await _secs(0.6)
	h.states[0].mag = 1
	h._start_reload()
	var t0 := Time.get_ticks_msec()
	for k in [0.15, 0.35, 0.6, 0.85, 1.1, 1.4, 1.7, 1.95, 2.2]:
		var left: float = k - (Time.get_ticks_msec() - t0) / 1000.0
		if left > 0.0:
			await _secs(left)
		await _grab()
	await _secs(0.6)
	await _sheet("fp_revolver")
	# --- pump: equip, fire + rack, reload
	h._swap(1)
	for gap in [2, 3, 4, 11]:
		await _wait(gap)
		await _grab()
	await _secs(0.5)
	h._fire_buffer = 0.3
	h._try_fire()
	t0 = Time.get_ticks_msec()
	for k in [0.03, 0.12, 0.3, 0.45, 0.62]:
		var left: float = k - (Time.get_ticks_msec() - t0) / 1000.0
		if left > 0.0:
			await _secs(left)
		await _grab()
	await _secs(0.8)
	h.states[1].mag = 2
	h._start_reload()
	t0 = Time.get_ticks_msec()
	var rt: float = h.state().def.reload_time
	for k in [0.1, 0.25, 0.4, 0.55, 0.7, 0.85, 0.97]:
		var left: float = k * rt - (Time.get_ticks_msec() - t0) / 1000.0
		if left > 0.0:
			await _secs(left)
		await _grab()
	await _secs(0.6)
	await _sheet("fp_pump")
	# --- kick and hook
	h._swap(0)
	await _secs(0.6)
	player.kick.cooldown = 0.0
	player.kick.try_kick()
	t0 = Time.get_ticks_msec()
	for k in [0.03, 0.08, 0.14, 0.22, 0.32]:
		var left: float = k - (Time.get_ticks_msec() - t0) / 1000.0
		if left > 0.0:
			await _secs(left)
		await _grab()
	await _secs(0.6)
	await _aim_at(player.global_position + Vector3(0, 6, -10))
	await _wait(5)
	Input.action_press("grapple")
	t0 = Time.get_ticks_msec()
	for k in [0.04, 0.12, 0.25, 0.45, 0.7]:
		var left: float = k - (Time.get_ticks_msec() - t0) / 1000.0
		if left > 0.0:
			await _secs(left)
		await _grab()
	Input.action_release("grapple")
	await _secs(0.15)
	await _grab()
	await _sheet("fp_kick_hook")
	main.queue_free()
	await _wait(5)

# ---------------------------------------------------------------- enemies (third-person observer camera)

func _enemy() -> void:
	var arena := (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	await _wait(60)
	player = arena.get_node("Player") as Player
	rig = player.camera_rig
	player.global_position = Vector3(-21, 0.1, 15)
	player.reset_physics_interpolation()
	var cam := Camera3D.new()
	cam.fov = 55.0
	arena.add_child(cam)
	cam.current = true
	var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	e.ai_enabled = true
	arena.add_child(e)
	e.global_position = Vector3(-13, 0, 15)
	e.rotation.y = PI * 0.5
	var follow := func() -> void:
		var p := e.aim_point()
		cam.global_position = p + Vector3(3.2, 0.6, 2.4)
		cam.look_at(p + Vector3(0, -0.1, 0))
	# engage: the player stands in view, enemy turns, aims, strafes and fires
	player.global_position = Vector3(-24, 0.1, 15)
	player.reset_physics_interpolation()
	player.health.auto_restart = false
	player.health.damageable.damaged.connect(func(_a, _i): player.health.damageable.heal(1000.0))
	for i in 8:
		await _secs(0.3)
		follow.call()
		await _grab()
	await _sheet("en_engage")
	# hit reactions: chest, arm, head
	follow.call()
	for spec in [["HitSpine2", 12.0], ["HitRightArm", 10.0], ["HitHead", 8.0]]:
		for hb in e.hitboxes:
			if String(hb.get_parent().name) == spec[0]:
				hb.apply_hit(spec[1], {"dir": Vector3(1, 0, 0), "point": hb.global_position})
		for k in [0.04, 0.15]:
			await _secs(k)
			follow.call()
			await _grab()
		await _secs(1.0)
	e.damageable.heal(100.0)
	await _sheet("en_hits")
	# kick launch -> tumble -> landing -> getup
	e.launch(Vector3(-6.0, 5.0, 0.0), {"tags": ["kick"]})
	for k in 12:
		await _secs(0.28 if k < 8 else 0.6)
		follow.call()
		await _grab()
	await _sheet("en_kick_getup")
	await _secs(3.0)
	# lash: pulled up and held in slow motion
	e.launch(Vector3(0, 7.0, 0), {"tags": ["lash"]})
	await _secs(0.2)
	e.suspend(2.0)
	for k in 8:
		await _secs(0.2)
		follow.call()
		await _grab()
	await _sheet("en_lash")
	await _secs(4.0)
	# death
	for hb in e.hitboxes:
		if String(hb.get_parent().name) == "HitHead":
			hb.apply_hit(500.0, {"dir": Vector3(1, 0, 0), "point": hb.global_position, "impulse": 1.0})
			break
	for k in 6:
		await _secs(0.15)
		follow.call()
		await _grab()
	await _sheet("en_death")

# ---------------------------------------------------------------- readability at 10 / 25 / 40 m (player camera)

func _readability() -> void:
	var arena := (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	await _wait(60)
	player = arena.get_node("Player") as Player
	rig = player.camera_rig
	player.health.auto_restart = false
	# fixed observer: the player (its rig keeps re-taking the current camera) and the HUD are switched off
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.visible = false
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.fov = 75.0
	arena.add_child(cam)
	cam.make_current()
	# row 1 against the pale hall, row 2 with a dark backdrop (crate-dark wall) behind every enemy
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.07, 0.075, 0.08)
	dark.roughness = 0.9
	for spec in [[Vector3(18, 0.1, 0), Vector3(-1, 0, 0), false], [Vector3(18, 0.1, 0), Vector3(-1, 0, 0), true]]:
		var origin: Vector3 = spec[0]
		var dir: Vector3 = spec[1]
		var walls: Array[Node] = []
		player.global_position = origin
		player.reset_physics_interpolation()
		var row: Array[Rifleman] = []
		var side := dir.cross(Vector3.UP)
		for d in [10.0, 25.0, 40.0]:
			var i := row.size()
			var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
			e.ai_enabled = false
			e.variant = [&"rifleman", &"rifleman", &"heavy"][i]
			e.skin_b = i == 1
			arena.add_child(e)
			e.global_position = Vector3(origin.x, 0.0, origin.z) + dir.rotated(Vector3.UP, deg_to_rad([10.0, -6.0, -12.0][i])) * d
			e.look_at(origin, Vector3.UP)
			row.append(e)
			if spec[2]:
				var w := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(4.0, 3.2, 0.3)
				w.mesh = bm
				w.material_override = dark
				arena.add_child(w)
				w.global_position = e.global_position + (e.global_position - origin).normalized() * 2.0 + Vector3(0, 1.6, 0)
				w.look_at(origin + Vector3(0, 1.6, 0), Vector3.UP)
				walls.append(w)
		await _wait(30)
		cam.global_position = Vector3(origin.x, 1.65, origin.z)
		for e in row:
			print("READ pos ", e.global_position, " d=", e.global_position.distance_to(origin))
		cam.make_current()
		# game view (fov 75), then a 4x tele crop per enemy (10 / 25 / 40 m) to judge separation in pixels
		cam.fov = 75.0
		cam.look_at(Vector3(origin.x, 1.4, origin.z) + dir * 20.0)
		await _wait(4)
		await _grab()
		cam.fov = 19.0
		for e in row:
			cam.look_at(e.global_position + Vector3(0, 1.0, 0))
			await _wait(4)
			await _grab()
		for e in row:
			e.queue_free()
		for w in walls:
			w.queue_free()
		await _wait(5)
	await _sheet("en_read")
