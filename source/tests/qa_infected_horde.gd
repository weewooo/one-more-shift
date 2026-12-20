extends Node3D
## Static survival geometry and normal enemy physics ticks. No gameplay damage or spawn overrides.
const Yard := preload("res://game/world/survival_compound.gd")
var camera := Camera3D.new()
var actors: Array[Rifleman] = []
var failures := []
var shots := {}
var capture := false

func _ready() -> void:
	capture = DisplayServer.get_name() != "headless"
	var data := Yard.definition()
	ChunkLibrary.bake_nav(data)
	var yard := (load(Yard.PATH) as PackedScene).instantiate()
	yard.build_static()
	add_child(yard)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = data.nav_mesh
	add_child(region)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42, 155, 0)
	light.light_energy = 1.35
	add_child(light)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.81, 1)
	env.ambient_light_energy = 0.75
	camera.environment = env
	camera.fov = 52
	add_child(camera)
	camera.global_position = Vector3(-4.2, 1.63, -32)
	camera.look_at(Vector3(-2.5, 1.4, -36))
	var target := StaticBody3D.new()
	target.collision_layer = 8
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	target.add_child(shape)
	target.position = Vector3(0, 0, -19)
	var hp := Damageable.new()
	hp.max_health = 5000
	hp.name = "Damageable"
	target.add_child(hp)
	add_child(target)
	target.add_to_group(&"player")
	for i in 4:
		await get_tree().physics_frame
	NavigationServer3D.map_force_update(get_world_3d().navigation_map)
	var entries: Array = yard.survival_windows()
	for i in entries.size():
		var e := Rifleman.new()
		e.variant = [&"infected_runner", &"infected", &"infected_elite"][i % 3]
		e.equipment_seed = i
		e.position = entries[i].outside
		add_child(e)
		e.brain.notify_hurt(target.position, 1.0)
		e.enter_window(entries[i].outside, entries[i].inside, 0.9)
		actors.append(e)
	var landed := {}
	var reached := {}
	var warnings := {}
	var strikes := 0
	var hz := Engine.physics_ticks_per_second
	for tick in hz * 18:
		await get_tree().physics_frame
		if capture and tick == int(hz * 0.46):
			_capture("window")
		if capture and tick == int(hz * 0.62):
			_capture("lift")
		if capture and tick == int(hz * 0.76):
			_capture("landing")
		for i in actors.size():
			var e := actors[i]
			if e.is_entering_window():
				if e.melee_strikes or e._melee_t > 0.0:
					failures.append("strike during entry")
					break
				continue
			if not landed.has(i):
				landed[i] = tick
				if e.global_position.distance_to(entries[i].inside) > 0.08:
					failures.append("missed landing")
			if e.global_position.distance_to(target.position) < 3.2:
				reached[i] = true
			if e._melee_t > 0.0:
				if not warnings.has(i):
					warnings[i] = tick
					if capture and not shots.has("strike"):
						camera.global_position = target.position + Vector3(3.2, 1.65, 2.85)
						camera.look_at(e.global_position + Vector3.UP * 1.27)
				if capture and not shots.has("strike") and e._melee_t < e.config.melee_windup * 0.6:
					_capture("strike")
			if e.melee_strikes > 0 and not warnings.has(i):
				failures.append("unannounced hit")
				break
		if reached.size() == actors.size() and warnings.size() >= 3 and hp.health < hp.max_health and tick > 7 * hz:
			break
	for e in actors:
		strikes += e.melee_strikes
		if e.shots_fired != 0 or e.config.weapon != &"claws" or e._gear.get_child_count() != 0 or not e._mesh.visible:
			failures.append("infected was armed or missing a custom skin")
		print("HORDE ", e.config.role, " pos=", e.global_position, " hits=", e.melee_strikes, " state=", e.brain.state)
	if landed.size() != 6 or reached.size() != 6 or strikes == 0:
		failures.append("six vaults must lead to pursuit and a real hit")
	print("HORDE landed=", landed.size(), " reached=", reached.size(), " warnings=", warnings.size(), " strikes=", strikes, " failures=",failures)
	await get_tree().process_frame
	AudioDirector.quit_game(int(not failures.is_empty()))

func _capture(label: String) -> void:
	shots[label] = true
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("APPDATA").path_join(label + ".png")
	print("CAPTURE ", path, " err=", get_viewport().get_texture().get_image().save_png(path))
