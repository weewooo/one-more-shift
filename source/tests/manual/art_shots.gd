extends Node
## Environment-art capture (run via tools\bg.ps1): res://tests/manual/art_shots.tscn --resolution 1600x900 -- <tag> [chunk_id ...]
## Builds each chunk scene alone at the origin and writes docs/reports/qa-shots/art_<tag>_<chunk>_<n>.png.
const VIEWS := {
	"split_fork_down": [[Vector3(0, 1.7, -1), Vector3(3, 0, -18)], [Vector3(11.7, 1.7, -2), Vector3(11.7, -4, -15)]],
	"split_fork_up": [[Vector3(0, 1.7, -1), Vector3(3, 3, -18)]],
	"atrium_hall": [[Vector3(0, 1.7, -1), Vector3(0, 3, -18)]],
	"garage_deck": [[Vector3(0, 1.7, -1), Vector3(0, 2, -18)]],
	"street_courtyard": [[Vector3(0, 1.7, -1), Vector3(0, 2, -18)]],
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
	"roof_access": [[Vector3(0, 11.7, -19), Vector3(0, 11.5, -26)], [Vector3(0, 11.7, -19), Vector3(-4, 14, -26)], [Vector3(0, 1.7, -1), Vector3(0, 7, -20)]],
	"street_segment": [[Vector3(0, 1.7, -1), Vector3(0, 2.0, -30)], [Vector3(4.4, 1.7, -2), Vector3(6.6, 6, -14)], [Vector3(-2, 1.7, -20), Vector3(6, 1.0, -24)], [Vector3(4.5, 1.7, -8), Vector3(-8, 3.0, -14)], [Vector3(-6.5, 1.7, -30), Vector3(-9, 2.0, -20)], [Vector3(-14, 1.7, -2), Vector3(-12, 3.5, -34)], [Vector3(0, 11.7, -3), Vector3(12, 11.0, -22)]],
	"street_gate": [[Vector3(0, 1.7, -1), Vector3(0, 2.0, -28)], [Vector3(0, 1.7, -17), Vector3(0, 4.0, -30)], [Vector3(6, 11.7, -4), Vector3(-9, 10.8, -16)]],
	"loading_dock": [[Vector3(0, 1.7, -1), Vector3(0, 2.5, -12.5)], [Vector3(-12, 1.7, -2), Vector3(8, 1.5, -12)], [Vector3(0, 1.7, -14), Vector3(0, 3, -28)], [Vector3(12, 1.7, -15), Vector3(-8, 3, -22)]],
	"corridor_elbow_r": [[Vector3(0, 1.7, -0.6), Vector3(1, 1.6, -8)], [Vector3(2, 1.7, -8), Vector3(10, 1.6, -7.5)], [Vector3(10, 1.7, -9), Vector3(-1, 2.5, -3)]],
	"test_room": [[Vector3(0, 1.7, 17), Vector3(0, 3.5, -15)], [Vector3(-10, 1.7, 12), Vector3(8, 0.2, -4)]],
}

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var tag := OS.get_environment("ART_TAG") if OS.get_environment("ART_TAG") != "" else (args[0] if args.size() > 0 else "x")
	var only := OS.get_environment("ART_ONLY")
	var ids: Array = only.split(",") if only != "" else VIEWS.keys()
	var out := ProjectSettings.globalize_path("res://docs/reports/qa-shots")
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
			chunk = (load("res://game/world/chunks/%s.tscn" % id) as PackedScene).instantiate() as ChunkBase
			chunk.build_static()
			add_child(chunk)
			chunk.build_dynamic()
		if chunk is ChunkBase and has_node("/root/FxDirector"):
			get_node("/root/FxDirector").set_biome((chunk as ChunkBase).fx_biome(), false)   # real game grade/fog/exposure (GP-2.6)
		if chunk.has_meta(&"fx_biome"):
			set_meta(&"fx_biome", chunk.get_meta(&"fx_biome"))
		var n := 0
		for v in VIEWS[id]:
			cam.global_position = v[0]
			cam.look_at(v[1])
			await _wait(90 if n == 0 else 25)
			await RenderingServer.frame_post_draw
			n += 1
			var path := "%s/art_%s_%s_%d.png" % [out, tag, id, n]
			get_viewport().get_texture().get_image().save_png(path)
			print("ART SHOT ", path)
		chunk.queue_free()
		await _wait(3)
	get_tree().quit(0)
