extends Node
## Use tools/bg.ps1 with --resolution 2560x1440 --fixed-fps 60 and ART_TAG=after.
## ART_ONLY selects comma-separated room IDs in stable order. Captures go to docs/reports/SWARM/rooms.
const SETTLE_FRAMES := 150
const VIEWS := {
	"split_merge_up": [[Vector3(0, 1.7, -1), Vector3(3, 3, -18)]],
	"split_merge_down": [[Vector3(0, 1.7, -1), Vector3(3, 0, -18)]],
	"split_fork_down": [[Vector3(0, 1.7, -1), Vector3(3, 0, -18)], [Vector3(11.7, 1.7, -2), Vector3(11.7, -4, -15)]],
	"split_fork_up": [[Vector3(0, 1.7, -1), Vector3(3, 3, -18)]],
	"atrium_hall": [[Vector3(0, 1.7, -1), Vector3(0, 3, -18)]],
	"garage_deck": [[Vector3(0, 1.7, -1), Vector3(0, 2, -18)]],
	"street_courtyard": [[Vector3(0, 1.7, -1), Vector3(0, 2, -18)], [Vector3(-9.1, 5.7, -9.5), Vector3(0, 3.4, -18)]],
	"warehouse_hall": [[Vector3(0, 1.7, -1), Vector3(0, 2.5, -20)], [Vector3(-4, 1.7, -12), Vector3(6, 0.5, -12)]],
	"factory_floor": [[Vector3(0, 1.7, -1), Vector3(0, 2, -20)], [Vector3(-10, 1.7, -3), Vector3(6, 2.5, -24)]],
	"corridor_straight": [[Vector3(0, 1.7, -0.6), Vector3(0, 1.6, -11)], [Vector3(-1.5, 1.7, -10.5), Vector3(0.5, 2.4, -1)]],
	"stairwell_up": [[Vector3(0, 1.7, -1), Vector3(-1, 4, -14)], [Vector3(3, 1.7, -4), Vector3(-2, 5, -18)]],
	"lab_corridor": [[Vector3(0, 1.7, -0.6), Vector3(0, 1.6, -11)]],
	"service_tunnel": [[Vector3(0, 1.7, -0.6), Vector3(0, 1.3, -11)], [Vector3(-1.5, 1.7, -10.5), Vector3(0.5, 2.8, -1)]],
	"shaft_up": [[Vector3(0, 1.7, -1), Vector3(0, 6, -12)], [Vector3(4.5, 4.7, -3), Vector3(-3, 9, -11)]],
	"shaft_top": [[Vector3(0, 1.7, -2), Vector3(0, -8, -26)], [Vector3(0, -10.3, -37), Vector3(0, -9, -6)]],
	"rooftop_run_a": [[Vector3(0, 1.7, -1), Vector3(0, 1.0, -24)], [Vector3(0, 1.7, -14), Vector3(-10, 3, -17)], [Vector3(0, 1.8, -14), Vector3(5, 0.5, -24)], [Vector3(0, 1.7, -22), Vector3(-1, 0.6, -11.5)], [Vector3(-2, 1.7, -12.5), Vector3(-7, 0.4, -20)]],
	"rooftop_run_b": [[Vector3(0, 1.7, -1), Vector3(0, 1.0, -26)], [Vector3(-3, 1.7, -16), Vector3(9, 3.5, -24)]],
	"street_segment": [[Vector3(0, 1.7, -1), Vector3(0, 2.0, -30)], [Vector3(4.4, 1.7, -2), Vector3(6.6, 6, -14)], [Vector3(-2, 1.7, -20), Vector3(6, 1.0, -24)], [Vector3(4.5, 1.7, -8), Vector3(-8, 3.0, -14)], [Vector3(-6.5, 1.7, -30), Vector3(-9, 2.0, -20)], [Vector3(-14, 1.7, -2), Vector3(-12, 3.5, -34)], [Vector3(0, 11.7, -3), Vector3(12, 11.0, -22)]],
	"street_gate": [[Vector3(0, 1.7, -1), Vector3(0, 2.0, -28)], [Vector3(0, 1.7, -17), Vector3(0, 4.0, -30)], [Vector3(6, 11.7, -4), Vector3(-9, 10.8, -16)]],
	"loading_dock": [[Vector3(0, 1.7, -1), Vector3(0, 2.5, -12.5)], [Vector3(-12, 1.7, -2), Vector3(8, 1.5, -12)], [Vector3(0, 1.7, -14), Vector3(0, 3, -28)], [Vector3(12, 1.7, -15), Vector3(-8, 3, -22)]],
	"corridor_elbow_r": [[Vector3(0, 1.7, -0.6), Vector3(1, 1.6, -8)], [Vector3(2, 1.7, -8), Vector3(10, 1.6, -7.5)], [Vector3(10, 1.7, -9), Vector3(-1, 2.5, -3)]],
	"test_room": [[Vector3(0, 1.7, 17), Vector3(0, 3.5, -15)], [Vector3(-10, 1.7, 12), Vector3(8, 0.2, -4)]],
}

## New rooms and extensions have no earlier camera. Keep their images separate from comparison pairs.
const NEW_VIEWS := {
	"pumphouse": [[Vector3(0, 1.7, -1), Vector3(0, 2.4, -26)], [Vector3(7.7, 5.7, -13), Vector3(-5.4, 1, -28)], [Vector3(-5.6, 0.3, -18), Vector3(-8.2, 1.3, -29)]],
	"turbine_hall": [[Vector3(0, 1.65, -2), Vector3(1, 2.4, -26)], [Vector3(-9.8, 5.65, -16), Vector3(2, 1.9, -32)], [Vector3(3.17, 2.76, -38.1), Vector3(6, 2.5, -42.2)]],
	"freight_terminal": [[Vector3(0, 1.7, -1.6), Vector3(1, 2.3, -23)], [Vector3(-4.6, 1.7, -14), Vector3(3, 1.9, -23)], [Vector3(3, 3.1, -32), Vector3(0, 1.9, -54)]],
	"start_room": [[Vector3(0, 1.7, -2.5), Vector3(-1, 2.5, -28)], [Vector3(-1.1, 1.66, -7.2), Vector3(-4.1, 1.85, -12.1)]],
	"warehouse_hall": [[Vector3(0, 1.7, -25.5), Vector3(-1.5, 2.4, -35.5)], [Vector3(11.8, 5.7, -24.4), Vector3(-4, 2.8, -34)], [Vector3(-2, 1.7, -2.5), Vector3(-10.5, 3.2, -9.6)], [Vector3(0.5, 1.63, -8.25), Vector3(-0.65, 0.94, -11.6)]],
	"warehouse_fork": [[Vector3(0, 1.7, -23), Vector3(0, 2, -40)]],
	"warehouse_merge": [[Vector3(-9, 1.7, -1.5), Vector3(1.2, 1.8, -27)]],
	"factory_floor": [[Vector3(0, 1.7, -28.5), Vector3(0, 2.8, -39)], [Vector3(-12.7, 7.2, -29.3), Vector3(3, 3.5, -39.8)]],
	"factory_fork": [[Vector3(0, 1.7, -27), Vector3(0, 2, -42)]],
	"factory_merge": [[Vector3(9, 1.7, -2), Vector3(-1, 2, -27)]],
	"garage_deck": [[Vector3(1.4, 1.7, -10), Vector3(-9.8, 1.5, -16.3)], [Vector3(0, 1.7, -39.4), Vector3(-2, 1.55, -48.3)]],
	"garage_climb": [[Vector3(0, 7.7, -39.7), Vector3(3.4, 7.4, -49)]],
	"loading_dock": [[Vector3(-1, 1.7, -3.9), Vector3(-11.6, 3.8, -9.6)], [Vector3(0, 1.7, -26.2), Vector3(1, 2.4, -35.5)], [Vector3(-12, 5.1, -9.7), Vector3(2, 1.4, -9.8)], [Vector3(0, 1.67, -1), Vector3(2, 1.2, -11)]],
	"atrium_hall": [[Vector3(0, 6.65, -35.5), Vector3(-6.6, 6.8, -41.3)]],
	"atrium_rise": [[Vector3(0, 6.65, -35), Vector3(1.5, 6.1, -46)]],
	"atrium_sink": [[Vector3(0, -2.85, -34), Vector3(3.4, -2.7, -43)]],
	"street_courtyard": [[Vector3(0, 1.65, -35.8), Vector3(3.3, 1.8, -44)], [Vector3(6.6, 9.65, -25.5), Vector3(-0.5, 5.6, -14)]],
	"split_fork_up": [[Vector3(9, 7.65, -26), Vector3(6, 6.7, -34)]],
	"split_fork_down": [[Vector3(9, -3.35, -26.5), Vector3(10.4, -3.1, -34)]],
	"split_merge_up": [[Vector3(9, 7.65, -14), Vector3(6, 6.7, -6)]],
	"split_merge_down": [[Vector3(9, -3.35, -13.5), Vector3(10.4, -3.1, -6)]],
	"street_segment": [[Vector3(0, 1.7, -35), Vector3(-2, 2.4, -47)], [Vector3(-6.6, 5.85, -47), Vector3(10, 2.4, -46)], [Vector3(-0.6, 1.66, -3.6), Vector3(-7.35, 1.45, -8.4)]],
	"rooftop_run_a": [[Vector3(0, 1.7, -21.5), Vector3(-4.2, 2, -30)], [Vector3(-4.3, 1.7, -29), Vector3(1, 1.8, -31)], [Vector3(-6.9, 1.66, -17.65), Vector3(-5.4, 0.84, -15)]],
	"rooftop_run_b": [[Vector3(0, 1.7, -23.5), Vector3(4.2, 2, -32)], [Vector3(7.5, 6.2, -35), Vector3(-5, 0.5, -31)]],
	"roof_access": [[Vector3(0, 11.7, -19), Vector3(0, 11.5, -26)], [Vector3(0.55, 11.67, -23.45), Vector3(-2, 10.77, -19.4)], [Vector3(0, 1.7, -1), Vector3(0, 7, -20)]],
	"roof_descent": [[Vector3(0.3, 1.7, -5.75), Vector3(-0.3, -7.8, -21.5)]],
	"stairwell_down": [[Vector3(0, 1.7, -1), Vector3(-1, -3, -12)]],
	"stairwell_up": [[Vector3(-2.7, 5.3, -11), Vector3(3.2, 4.6, -11)]],
	"shaft_top": [[Vector3(-2.6, -4.3, -23.5), Vector3(-7, -8, -33)]],
	"shaft_up": [[Vector3(-3.2, 9.7, -5.7), Vector3(0, 12.6, -12.7)], [Vector3(0, 13.7, -14.5), Vector3(-0.2, 13.5, -25.5)]],
	"lab_corridor": [[Vector3(1.2, 1.7, -6.8), Vector3(-2.1, 1.1, -5.9)]],
	"corridor_elbow_l": [[Vector3(-1, 1.7, -8), Vector3(-10, 1.6, -7.5)]],
	"skybridge": [[Vector3(0, 1.7, -0.9), Vector3(0.45, 1.9, -11)]],
	"underpass": [[Vector3(0, 1.7, -1), Vector3(0.3, 1, -9)]],
	# Crossing 1–4 central transfer, 5–7 city terrace, 8–11 forest return.
	"works_crossing": [
		[Vector3(0, 1.7, -5.7), Vector3(-0.5, 4.7, -28)],
		[Vector3(9.4, 5.7, -24.3), Vector3(20.8, 0.1, -17.5)],
		[Vector3(-0.74, 9.7, -39.8), Vector3(0, 9.1, -23.2)],
		[Vector3(7, 5.7, -31), Vector3(-4, 5.2, -34)],
		[Vector3(-9.57, 9.65, -40), Vector3(-20, 2.85, -36.1)],
		[Vector3(-18, -1.3, -9.5), Vector3(-21.7, -0.5, -24)],
		[Vector3(-18.8, 3.3, -38.5), Vector3(-23.5, -0.8, -20.3)],
		[Vector3(18.7, -1.3, -10.65), Vector3(20.8, -0.65, -20.4)],
		[Vector3(10.4, 5.6, -24), Vector3(22, -1.3, -23.5)],
		[Vector3(24.65, -1.3, -53), Vector3(19, -0.4, -36)],
		[Vector3(26.45, 0, -23), Vector3(22.5, -1, -31)],
	],
	"bunker_exchange": [
		[Vector3(0.2, 1.7, -4.1), Vector3(-4, 1.3, -13)],
		[Vector3(-6, -1.65, -14.5), Vector3(0, -2.1, -21)],
		[Vector3(6, -2.3, -32.2), Vector3(6, -2.2, -19)],
		[Vector3(-11.6, 5.9, -25.5), Vector3(4, 2.4, -30)],
	],
}

## Optional staged views. The streamer timing and collision are checked separately.
const RouteSeal := preload("res://game/world/chunks/route_seal.gd")
const SEAL_VIEWS := {
	"seal_door": ["corridor_straight", Vector3(-0.49, 1.65, -3.2), Vector3(0, 1.7, 0)],
	"seal_street": ["street_segment", Vector3(0.82, 1.67, -10.35), Vector3(0, 3.9, 0)],
	"seal_rooftop": ["rooftop_run_a", Vector3(0.56, 1.68, -4.66), Vector3(0, 2.44, 0)],
}

func _wait(n: int) -> void:
	for i in n:
		# Godot's fixed simulation step bypasses the project's display cap.
		OS.delay_msec(18)
		await get_tree().process_frame

func _ready() -> void:
	var tag := OS.get_environment("ART_TAG")
	var only := OS.get_environment("ART_ONLY")
	var requests := OS.get_environment("ART_DATED_ONLY").split(",", false)
	var new_tag := "new_" + Time.get_date_string_from_system(true)
	var ids := Array(only.split(",", false)) if not only.is_empty() else VIEWS.keys()
	if only.is_empty():
		for id in NEW_VIEWS:
			if not VIEWS.has(id):
				ids.append(id)
	var out := ProjectSettings.globalize_path("res://docs/reports/SWARM/rooms")
	if not tag.is_valid_identifier() or ids.is_empty() or DirAccess.make_dir_recursive_absolute(out) != OK:
		push_error("Invalid capture tag, empty room list or unavailable output directory")
		AudioDirector.quit_game(1)
		return
	for id in ids:
		if not VIEWS.has(id) and not NEW_VIEWS.has(id) and not SEAL_VIEWS.has(id):
			push_error("Unknown room camera: " + str(id))
			AudioDirector.quit_game(1)
			return
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.36, 0.45, 0.58)
	sm.sky_horizon_color = Color(0.66, 0.68, 0.7)
	sm.ground_horizon_color = Color(0.5, 0.5, 0.5)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.64, 0.6)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	set_meta(&"fx_biome", &"industrial")
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 80.0
	cam.far = 600.0
	add_child(cam)
	cam.current = true
	ChunkMats.warm()
	await _wait(5)
	for id in ids:
		var chunk: Node
		if id == "test_room":
			chunk = (load("res://game/world/test_room.tscn") as PackedScene).instantiate()
			add_child(chunk)
			cam.current = true
		else:
			var scene_id := str(SEAL_VIEWS[id][0]) if SEAL_VIEWS.has(id) else str(id)
			chunk = (load("res://game/world/chunks/%s.tscn" % scene_id) as PackedScene).instantiate() as ChunkBase
			chunk.build_static()
			add_child(chunk)
			chunk.build_dynamic()
		if chunk is ChunkBase and has_node("/root/FxDirector"):
			get_node("/root/FxDirector").set_biome((chunk as ChunkBase).fx_biome(), false)   # real game grade/fog/exposure (GP-2.6)
		if chunk.has_meta(&"fx_biome"):
			set_meta(&"fx_biome", chunk.get_meta(&"fx_biome"))
		var paired: Array = VIEWS.get(id, [])
		var angles := paired + (NEW_VIEWS.get(id, []) as Array)
		if SEAL_VIEWS.has(id):
			var seal := RouteSeal.new()
			chunk.add_child(seal)
			seal.setup((chunk as ChunkBase)._ent[0])
			angles = [[SEAL_VIEWS[id][1], SEAL_VIEWS[id][2]]]
		for i: int in (1 if tag == "preview" else angles.size()):
			var dated_id := "%s_%d" % [id, i - paired.size() + 1]
			if not requests.is_empty() and (i < paired.size() or not requests.has(dated_id)):
				continue
			cam.global_position = angles[i][0]
			cam.look_at(angles[i][1])
			await _wait(SETTLE_FRAMES)
			await RenderingServer.frame_post_draw
			var prefix := tag if i < paired.size() else new_tag
			if tag == "preview":
				prefix = "preview_" + Time.get_date_string_from_system(true)
			var index := i + 1 if i < paired.size() else i - paired.size() + 1
			var path := "%s/%s_%s_%d.jpg" % [out, prefix, id, index]
			if SEAL_VIEWS.has(id):
				path = out.get_base_dir().path_join("visual/%s.jpg" % id)
			var image := get_viewport().get_texture().get_image()
			if image == null or image.get_size() != Vector2i(2560, 1440) or image.save_jpg(path, 0.94) != OK:
				push_error("Failed to capture a 2560x1440 frame: " + path)
				AudioDirector.quit_game(1)
				return
			print("ART SHOT ", path)
		chunk.queue_free()
		await _wait(3)
	AudioDirector.quit_game(0)
