extends Node
## A repeatable material strip and a close explosion. Run on a private desktop at --fixed-fps 60.
var ok := true

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	seed(72)
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	arena.spawn_on_start = false
	arena.build_hazards = false
	add_child(arena)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 39.0
	cam.global_position = Vector3(-20.0, 1.6, 15)
	cam.look_at(Vector3(-15, 0.9, 15))
	cam.current = true
	await _frames(42)
	var kinds := [&"metal", &"wood", &"glass", &"concrete"]
	var sample := StaticBody3D.new()
	for i in kinds.size():
		sample.set_meta(&"surface", kinds[i])
		var pos := Vector3(-15, 0.01, 12.9 + 1.4 * i)
		var kind := FxDirector.impacts.bullet(sample, pos, Vector3.UP, true, preload("res://game/data/weapons/revolver.tres"))
		ok = ok and kind == kinds[i]
	sample.free()
	await _frames(8)
	await _capture("materials")
	await _frames(60)
	FxDirector.blast(Vector3(-15, 0.12, 15))
	await _frames(8)
	await _capture("fire")
	await _frames(27)
	await _capture("smoke")
	await _frames(85)
	GameSettings.set_value(&"flash_reduction", true, false)
	await _frames(4)
	ok = ok and FxDirector.explosions.flash_scale < 1.0
	FxDirector.blast(Vector3(-15, 0.12, 15))
	await _frames(8)
	await _capture("reduced")
	print("BLAST GUI ", "PASS" if ok else "FAIL")
	get_node("/root/AudioDirector").quit_game(int(not ok))

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _capture(stage: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://docs/reports/SWARM/blast")
	DirAccess.make_dir_recursive_absolute(dir)
	var tag := "before" if OS.get_cmdline_user_args().has("before") else "after"
	var file := dir.path_join(tag + "_" + stage + ".jpg")
	if frame.get_size() != Vector2i(2560, 1440) or frame.save_jpg(file, 0.93) != OK:
		ok = false
	var white := 0
	for y in range(0, frame.get_height(), 8):
		for x in range(0, frame.get_width(), 8):
			var c := frame.get_pixel(x, y)
			if minf(c.r, minf(c.g, c.b)) > 0.96:
				white += 1
	print("BLAST ", tag, " ", stage, " ", frame.get_size(), " near_white=", white, "/57600 energy=", FxDirector.explosions._lights.map(func(l): return l.light_energy))
