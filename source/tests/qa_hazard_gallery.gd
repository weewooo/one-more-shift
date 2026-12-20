extends Node3D
## Combined, privately rendered acceptance only. bg.ps1 supplies silent audio.
## Set an isolated APPDATA and --fixed-fps 60. No damage or kill callbacks are forced.
const U := preload("res://tests/combat_util.gd")
const OUT := "user://hazards"
const RIFLE := preload("res://game/enemies/rifleman.tscn")
const DEVICES := {
	"electric": preload("res://game/world/hazards/fuse_cabinet.tscn"),
	"spikes": preload("res://game/world/hazards/spike_wall.tscn"),
	"press": preload("res://game/world/hazards/hydraulic_press.tscn")
}
var camera := Camera3D.new()
var actor: Rifleman
var trap: EnvHazard
var case_id := ""
var shots := []
var failures := []
var mark := -1
var contact := {}
var events := []

class Workshop extends ChunkBase:
	func _layout() -> void:
		set_bounds(-12, 12, -1.2, 9.5, -4, 17)
		floor_(-12, 12, -4, 17, 0, &"concrete", 1.2)
		wall_z(-3.75, -12, 12, 0, 9, [], &"brick")
		for x in [-11.75, 11.75]:
			wall_x(x, -4, 17, 0, 9, [], &"corrugated")
		for x in [-7, -3.4, 3.4, 7]:
			box(Vector3(x, 0, -3.3), Vector3(0.35, 9, 0.4), &"steel")
			vbox(Vector3(x, 0.65, -3.3), Vector3(0.38, 0.22, 0.42), &"paint_yellow")
		for y in [0.35, 3.85]:
			ChunkDress.pipe_run(self, Vector3(-11, y, -3), Vector3(11, y, -3), 0.11, &"steel_light", 3, Vector3.FORWARD * 0.45)
		for s in [-1, 1]:
			vbox(Vector3(s * 2.0, 0.004, 1.1), Vector3(0.12, 0.008, 5.2), &"paint_yellow")
			vbox(Vector3(s * 4.65, 3.15, -3.4), Vector3(2.0, 0.17, 0.19), &"lamp_warm")
			light(Vector3(s * 4.65, 3, -2.9), 6, 2.4, Color("f6ce9a"))

func _ready() -> void:
	if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT)) != OK:
		printerr("HAZARD GALLERY FAIL rendered desktop and writable output required")
		AudioDirector.quit_game(1)
		return
	seed(812)
	GameSettings.set_value(&"gore", 1.0, false)
	GameSettings.set_value(&"flash_reduction", false, false)
	GameSettings.set_value(&"gfx_particles", 1.0, false)
	GameSettings.set_value(&"gfx_decals", 256, false)
	GameSettings.set_value(&"gfx_motion_blur", false, false)
	GameSettings.set_value(&"render_scale", 1.0, false)
	_stage()
	await U.wait(self, 24)
	if FxQuality.gore() < 0.99:
		failures.append("High gore setting was not applied")
	for id: String in DEVICES:
		await _device(id)
	await _lash()
	if shots.size() != 22:
		failures.append("Expected 22 captures")
	var file := FileAccess.open(OUT.path_join("manifest.json"), FileAccess.WRITE)
	if file == null:
		failures.append("Could not write manifest")
	else:
		file.store_string(JSON.stringify({"physics_hz": Engine.physics_ticks_per_second, "gore": FxQuality.gore(),
			"events": events, "shots": shots, "failures": failures}, "  "))
		file.close()
	print("HAZARD GALLERY ", "PASS" if failures.is_empty() else "FAIL", " frames=", shots.size(), " errors=", failures)
	AudioDirector.quit_game(int(not failures.is_empty()))

func _stage() -> void:
	ChunkMats.warm()
	var room := Workshop.new()
	room.build_static()
	add_child(room)
	room.build_dynamic()
	set_meta(&"fx_biome", &"hall")
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("293337")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d4e4f2")
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 25, 0)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	add_child(sun)
	for i in 2:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(2.8, 3.1, 3.6) if i == 0 else Vector3(-2, 3.2, -1.3)
		lamp.light_color = Color("ffe4bc") if i == 0 else Color("acd3ff")
		lamp.light_energy = 4.0
		lamp.omni_range = 9.0
		add_child(lamp)
	camera.near = 0.05
	camera.fov = 46.0
	add_child(camera)
	camera.make_current()
	if has_node("/root/FxDirector"):
		get_node("/root/FxDirector").set_biome(&"hall", false)

func _spawn(pos: Vector3) -> void:
	actor = RIFLE.instantiate() as Rifleman
	actor.ai_enabled = false
	actor.position = pos
	actor.rotation.y = PI
	add_child(actor)

func _hit(target: Node, info: Dictionary) -> void:
	if target != actor:
		return
	mark = Engine.get_physics_frames()
	contact = {"case": case_id, "frame": mark, "environment": info.get("environment", ""),
		"device": info.get("hazard_id", 0) == trap.get_instance_id(), "tags": info.get("tags", []),
		"point": str(info.get("point", Vector3.ZERO))}
	events.append(contact)

func _device(id: String) -> void:
	case_id = id
	mark = -1
	contact = {}
	trap = DEVICES[id].instantiate() as EnvHazard
	var start := Vector3(0, 0.02, 2.35)
	var speed := Vector3(0, 1.2, -13)
	var tags := ["lash", "kick"]
	if id == "spikes":
		trap.position.y = 1.04
		start = Vector3(-0.65, 0.02, 2.3)
		speed.y = 1.36
	elif id == "press":
		(trap as HydraulicPress).auto_sense = true
		start = Vector3(0, 0.02, 1.8)
		speed = Vector3(0, 5.1, -5.3)
		tags = ["lash"]
	add_child(trap)
	_spawn(start)
	trap.hazard_kill.connect(_hit)
	_pose(Vector3(0, 1.24, 1.2), Vector3(3.35, 1.0, 3.6))
	await U.wait(self, 28)
	await _shot("00_ready")
	await get_tree().physics_frame
	Launch.launch(actor, speed, {"tags": tags})
	# Keep the approach legible during the press warning. Only this body slows.
	if id == "press":
		Launch.slowmo(actor, &"kick", 0.38, 1.25)
	for i in 360:
		if mark >= 0:
			break
		await get_tree().physics_frame
	if mark < 0 or trap.kills != 1 or not actor.is_dead() or contact.get("environment") != id or not contact.get("device", false):
		failures.append(id + " did not report its own physical contact kill")
		_focus(false)
		await _shot("miss")
	else:
		_focus(false)
		await _shot("01_contact")
		await _phase(0.23)
		_focus(false)
		await _shot("02_response")
		await _phase(0.57)
		_focus(true)
		await _shot("03_side")
		await _elapsed(1.55)
		_focus(false)
		await _shot("04_aftermath")
		await _elapsed(3.2)
		_focus(true)
		await _shot("05_retained")
		if not _visible_body():
			failures.append(id + " body missing before 3.2 s")
		elif id == "spikes" and not actor.physical.is_pinned():
			failures.append("Spike body detached with the fixture still loaded")
	if is_instance_valid(actor):
		actor.queue_free()
	trap.queue_free()
	await U.wait(self, 12)

func _elapsed(seconds: float) -> void:
	while Engine.get_physics_frames() - mark < ceili(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame

func _phase(progress: float) -> void:
	if case_id != "electric":
		await _elapsed(Launch.response.recoil_time * progress)
		return
	for i in 220:
		var shock := actor.get_node_or_null("ShockResponse")
		if shock == null:
			failures.append("Missing local shock response")
			return
		if float(shock.get("_age")) >= progress * float(shock.get("_duration")):
			return
		await get_tree().physics_frame
	failures.append("Shock clock stalled")

func _visible_body() -> bool:
	return is_instance_valid(actor) and actor.is_inside_tree() and is_instance_valid(actor._mesh) and actor._mesh.is_visible_in_tree() and actor.aim_point().is_finite()

func _focus(side: bool) -> void:
	if not _visible_body():
		return
	var focus := actor.aim_point()
	focus.y = maxf(0.78, focus.y)
	var angle := Vector3(3.8, 0.98, 1.52) if side else Vector3(1.08, 0.75, 3.74)
	if case_id == "press":
		# Stay on the open side of the ram's columns.
		angle = Vector3(2.15, 0.64, 3.72) if side else Vector3(-0.9, 0.94, 4.32)
	_pose(focus, angle)

func _pose(focus: Vector3, offset: Vector3) -> void:
	camera.global_position = focus + offset
	camera.look_at(focus)
	camera.reset_physics_interpolation()

func _lash() -> void:
	case_id = "lash"
	mark = -1
	var player := preload("res://game/player/player.tscn").instantiate() as Player
	player.position = Vector3(0, 0.05, 9)
	add_child(player)
	player.camera_rig.camera.make_current()
	_spawn(Vector3(0, 0.02, 1))
	await U.wait(self, 45)
	Launch.launch(actor, Vector3(0, 6.4, 0.7), {"tags": ["kick"]})
	await U.wait(self, 17)
	U.aim(player, actor.aim_point())
	await _shot("00_airborne")
	mark = Engine.get_physics_frames()
	if not player.lash.try_fire(actor):
		failures.append("Airborne lash rejected")
		return
	await U.wait(self, 7)
	await _shot("01_reel")
	for i in 140:
		if actor.is_suspended():
			break
		await get_tree().physics_frame
	if not actor.is_suspended():
		failures.append("Airborne lash never entered suspension")
	await _shot("02_caught")
	await U.wait(self, 30)
	await _shot("03_float")

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var filename := case_id + "_" + label + ".jpg"
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty() or image.save_jpg(OUT.path_join(filename), 0.95) != OK:
		failures.append("Capture failed " + filename)
		return
	var frame := Engine.get_physics_frames()
	var shot := {"file": filename, "physics_frame": frame, "since_event": (frame - mark) / float(Engine.physics_ticks_per_second) if mark >= 0 else -1.0,
		"visible_body": _visible_body(), "parts": get_tree().get_node_count_in_group(&"gore_parts")}
	if is_instance_valid(actor):
		shot.position = str(actor.aim_point())
		shot.dead = actor.is_dead()
		shot.local_scale = actor.local_time.scale
		shot.suspended = actor.is_suspended()
		shot.pinned = actor.physical.is_pinned()
		if shot.pinned and actor.physical.has_method("pin_error"):
			shot.pin_error_m = actor.physical.call("pin_error")
		var shock := actor.get_node_or_null("ShockResponse")
		if shock != null:
			shot.shock_age = shock.get("_age")
			shot.shock_pulse = shock.get("_pulse")
	if is_instance_valid(trap) and trap is HydraulicPress:
		shot.ram_height = (trap as HydraulicPress).ram_bottom()
	shots.append(shot)
	print("HAZARD SHOT ", filename, " ", shot)
