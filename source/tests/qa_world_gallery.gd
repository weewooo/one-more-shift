extends Node3D
## Rendered part of the integrated review, launched only by tools/world_gallery.ps1.
## Static assembly, dynamic attachment and render intervals are separate measurements.
## Intervals include the renderer and OS scheduling, exclude image readback and encoding.
const VIEWS := ["entry", "player", "raised", "exit"]
const EYE := 1.65
const SIZE := Vector2i(1280, 720)
var camera := Camera3D.new()
var space: PhysicsDirectSpaceState3D
var shape := PhysicsShapeQueryParameters3D.new()
var output := ""
var failed := []
var records: Array = []

func _ready() -> void:
	output = OS.get_environment("OMS_GALLERY_OUT").replace(String.chr(92), "/")
	if not output.is_absolute_path() or not DirAccess.dir_exists_absolute(output.path_join("frames")):
		push_error("Missing private gallery directory")
		AudioDirector.quit_game(1)
		return
	if DisplayServer.get_name() == "headless":
		push_error("World gallery needs the hidden rendered desktop")
		AudioDirector.quit_game(1)
		return
	# A fresh profile applies its fullscreen default a few frames after start.
	for _i in 30:
		await get_tree().process_frame
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = SIZE
	for _i in 10:
		await get_tree().process_frame
	_environment()
	ChunkMats.warm()
	# OMS_GALLERY_SHARD="1/4" captures every fourth room, so several processes can share the work.
	var shard := OS.get_environment("OMS_GALLERY_SHARD").split_floats("/", false)
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	shape.shape = cap
	shape.collision_mask = 25
	for id in ChunkLibrary.IDS:
		if shard.size() == 2 and ChunkLibrary.IDS.find(id) % int(shard[1]) != int(shard[0]):
			continue
		var record := await _capture(id)
		if record.is_empty():
			failed.append(id)
		else:
			records.append(record)
		# Save each completed room even when a later room fails to render.
		var file := FileAccess.open(output.path_join("gallery.json"), FileAccess.WRITE)
		if file == null:
			push_error("Could not save gallery metadata")
			AudioDirector.quit_game(1)
			return
		file.store_string(JSON.stringify({"ids": ChunkLibrary.IDS, "rooms": records, "failed": failed}, "  "))
		file.close()
	print("WORLD GALLERY rooms=", records.size(), " expected=", ChunkLibrary.IDS.size(), " failed=", failed)
	AudioDirector.quit_game(int(not failed.is_empty() or records.size() < 53))

func _environment() -> void:
	# Same initial light, sky and exposure as Endless and sw_rooms.
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.36, 0.45, 0.58)
	sky.sky_horizon_color = Color(0.66, 0.68, 0.7)
	sky.ground_horizon_color = Color(0.5, 0.5, 0.5)
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.64, 0.6)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	camera.fov = 80
	camera.near = 0.07
	camera.far = 600
	add_child(camera)
	camera.current = true

## FxDirector graded this scene before the environment and the room existed. Let it grade again, then set the room's air.
func _grade(room: ChunkBase) -> void:
	FxDirector._scene = null
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(FxDirector._world):
		push_error("Gallery scene was not graded")
		return
	FxDirector.set_biome(room.fx_biome(), false)
	PostFx.daylight(FxDirector._world, room.fx_biome() in [&"street", &"roof"], FxDirector.quality)
	if FxDirector.has_method(&"look_of"):   # district looks, once that branch is merged
		FxDirector.call(&"set_biome", FxDirector.call(&"look_of", room), false)

func _capture(id: StringName) -> Dictionary:
	var scene := load(ChunkLibrary.scene_path(id)) as PackedScene
	var t := Time.get_ticks_usec()
	var room := ChunkLibrary.build_node(scene)
	var build_us := Time.get_ticks_usec() - t
	if room == null or room.chunk_id != id:
		if room != null:
			room.free()
		printerr("GALLERY: invalid scene ", id)
		return {}
	t = Time.get_ticks_usec()
	add_child(room)
	room.build_dynamic()
	var attach_us := Time.get_ticks_usec() - t
	set_meta(&"fx_biome", room.fx_biome())
	await _grade(room)
	await get_tree().physics_frame
	await get_tree().physics_frame
	space = get_world_3d().direct_space_state
	var views := _views(room)
	var record := {
		"id": String(id), "biome": room.meta().biome, "size_m": _xyz(room.bounds.size),
		"build_us": build_us, "attach_us": attach_us,
		"meshes": room.find_children("*", "MeshInstance3D", true, false).size(),
		"colliders": room.find_children("*", "CollisionShape3D", true, false).size(),
		"lights": room.find_children("*", "Light3D", true, false).size(),
		"entries": room._ent.size(), "exits": room._ext.size(), "spawn_slots": room._slots.size(),
		"cover": room._covers.size(), "grapples": room._anchors.size(), "wallruns": room._wallrun_n,
		"stairs": room.stair_runs.size(), "alternatives": room._alts, "skipped_props": room.skipped_kits,
		"frames": []
	}
	for view in views:
		var shot := await _shoot(String(id), view)
		if not shot.is_empty():
			record.frames.append(shot)
	room.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	if record.frames.size() != VIEWS.size():
		printerr("GALLERY: missing camera or capture for ", id, " views=", record.frames.size())
		return {}
	print("GALLERY ", records.size() + 1, "/", ChunkLibrary.IDS.size(), " ", id, " build_us=", build_us, " attach_us=", attach_us)
	return record

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 25)
	q.hit_from_inside = true
	return space.intersect_ray(q)

func _clearance(a: Vector3, b: Vector3) -> float:
	var hit := _ray(a, b)
	return a.distance_to(hit.get("position", b))

func _stand(p: Vector3, bounds: AABB) -> Vector3:
	var hit := _ray(p + Vector3.UP * 0.55, p - Vector3.UP * 0.85)
	if hit.is_empty() or hit.normal.y < 0.7:
		return Vector3.INF
	var foot: Vector3 = hit.position
	if not bounds.grow(-0.15).has_point(foot + Vector3.UP):
		return Vector3.INF
	shape.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * 0.96)
	if not space.intersect_shape(shape, 1).is_empty():
		return Vector3.INF
	return foot

func _views(room: ChunkBase) -> Array:
	var first := Vector3(0, 0, -2.5)
	var forward := Vector3.FORWARD
	if not room._ent.is_empty():
		var entry := room._ent[0] as ConnectorDef
		forward = -entry.facing
		first = entry.pos + forward * 1.8
	var end := room._ext[0] as ConnectorDef
	var last := end.pos - end.facing * 1.8
	var middle := room.bounds.get_center()
	middle.y = (first.y + last.y) * 0.5
	var probes: Array[Vector3] = [first, last, middle]
	for c: ConnectorDef in room._ent + room._ext:
		for d in [1.1, 3.2, 4.7]:
			probes.append(c.pos - c.facing * d)
	for slot in room._slots:
		probes.append(slot.pos)
	for run in room.stair_runs:
		probes.append(run.a)
		probes.append(run.b)
	for fraction in [0.27, 0.5, 0.73]:
		var station := first.lerp(last, fraction)
		for offset in [0, -1.5, 1.5]:
			probes.append(station + Vector3.RIGHT * offset)
	var valid: Array[Vector3] = []
	for p in probes:
		var feet := _stand(p, room.bounds)
		if feet.is_finite() and not valid.has(feet):
			valid.append(feet)
	if valid.is_empty():
		return []
	var used: Array[Vector3] = []
	var views := []
	for kind: String in VIEWS:
		var base := first if kind == "entry" else (last if kind == "exit" else middle)
		var best := -INF
		var pick := {}
		for foot in valid:
			var eye := foot + Vector3.UP * EYE
			if kind == "raised":
				var headroom := _clearance(eye, eye + Vector3.UP * 3.5)
				var lift := maxf(0, minf(headroom - 0.5, room.bounds.end.y - eye.y - 0.5))
				eye.y += lift
			var desired := middle + Vector3.UP * 1.45 - eye
			var score := 0.0
			match kind:
				"entry", "exit":
					desired = forward if kind == "entry" else -end.facing
					score -= foot.distance_to(base) * 8.0
				"player":
					desired = last + Vector3.UP * 1.45 - eye
					score -= foot.distance_to(middle) * 0.52 + absf(foot.y - first.y)
				"raised":
					score += (eye.y - first.y) * 1.8 + minf(12, foot.distance_to(middle)) * 0.3
			for earlier in used:
				score -= maxf(0, 5.0 - eye.distance_to(earlier)) * 2.0
			var flat := Vector3(desired.x, 0, desired.z)
			if flat.length_squared() < 1:
				flat = forward
			var slope := clampf(desired.y / maxf(6, flat.length()), -0.5, 0.2)
			if kind == "raised":
				slope = minf(-0.18, slope)
			var direction := (flat.normalized() + Vector3.UP * slope).normalized()
			for angle in [0.0, -0.35, 0.35, -0.85, 0.85]:
				var aim := direction.rotated(Vector3.UP, angle)
				var sight := _clearance(eye, eye + aim * 25)
				var value := score + minf(sight, 19.0) * 0.42 - absf(angle) * 3
				if sight < 2:
					value -= 25
				if value > best:
					best = value
					pick = {"view": kind, "eye": eye, "aim": aim, "foot": foot, "sight": sight,
						"offset": foot.distance_to(base)}
		views.append(pick)
		used.append(pick.eye)
	return views

func _xyz(p: Vector3) -> Array:
	return [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)]

func _shoot(id: String, view: Dictionary) -> Dictionary:
	camera.global_position = view.eye
	camera.look_at(view.eye + view.aim)
	camera.reset_physics_interpolation()
	for i in 8:
		await RenderingServer.frame_post_draw
	var ms: Array[float] = []
	var begin := Time.get_ticks_usec()
	for i in 5:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		ms.append((now - begin) * 0.001)
		begin = now
	ms.sort()
	var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var image := get_viewport().get_texture().get_image()
	var file := "%s_%s.jpg" % [id, view.view]
	if image == null or image.get_size() != SIZE or image.save_jpg(output.path_join("frames").path_join(file), 0.93) != OK:
		printerr("GALLERY: expected ", SIZE, " at ", file)
		return {}
	image.resize(40, 24, Image.INTERPOLATE_BILINEAR)
	var lum := 0.0
	var dark := 0
	var bright := 0
	for y in 24:
		for x in 40:
			var v := image.get_pixel(x, y).get_luminance()
			lum += v
			dark += int(v < 0.055)
			bright += int(v > 0.94)
	return {"view": view.view, "file": file, "eye": _xyz(view.eye), "foot": _xyz(view.foot),
		"aim": _xyz(view.aim), "sight_m": snappedf(view.sight, 0.01), "offset_m": snappedf(view.offset, 0.01),
		"draw_calls": calls, "primitives": primitives, "median_ms": snappedf(ms[2], 0.001), "peak_ms": snappedf(ms[4], 0.001),
		"mean_luma": snappedf(lum / 960.0, 0.001), "dark_pct": snappedf(dark / 9.6, 0.1), "bright_pct": snappedf(bright / 9.6, 0.1)}
