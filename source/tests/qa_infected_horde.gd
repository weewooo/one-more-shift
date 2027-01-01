extends Node3D
## All six Sorting Hall windows on Calder Freight. Real pursuit and melee damage.
const RIFLEMAN := preload("res://game/enemies/rifleman.tscn")
var camera := Camera3D.new()
var actors: Array[Rifleman] = []
var failures := []
var shots := {}
var capture := false

func _ready() -> void:
	capture = DisplayServer.get_name() != "headless"
	get_tree().set_meta(&"oms_survival", true)
	var yard := ZombieMap.create()
	add_child(yard)
	yard.build_dynamic()
	yard.set_zone_open(&"hall", true)
	var entries: Array = yard.layout().windows.filter(func(w: Dictionary) -> bool: return w.zone == &"hall")
	if entries.size() != 6:
		printerr("Expected six Sorting Hall windows, found ", entries.size())
		AudioDirector.quit_game(1)
		return
	camera.fov = 52
	add_child(camera)
	var landing: Vector3 = entries[0].inside
	var inward: Vector3 = (landing - entries[0].outside).normalized()
	camera.global_position = landing + inward * 2.0 + Vector3.UP * 1.6 + inward.cross(Vector3.UP) * 1.5
	camera.look_at(landing - inward * 1.4 + Vector3.UP * 1.2)
	var target := StaticBody3D.new()
	target.collision_layer = 8
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	target.add_child(shape)
	target.position = Vector3(-9.5, 0, 8)
	var hp := Damageable.new()
	hp.max_health = 5000
	hp.name = "Damageable"
	target.add_child(hp)
	add_child(target)
	target.add_to_group(&"player")
	# Wait for the hall region. Before the first sync a closest-point query returns zero.
	var nav := get_world_3d().navigation_map
	var nav_ready := false
	for tick in 240:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(nav) == 0:
			continue
		var point := NavigationServer3D.map_get_closest_point(nav, target.position)
		if point.distance_to(target.position) < 4.0:
			target.position = Vector3(point.x, 0.0, point.z)
			nav_ready = true
			break
	if not nav_ready:
		printerr("Sorting Hall navigation unavailable")
		AudioDirector.quit_game(1)
		return
	print("HORDE target=", target.position)
	for i in entries.size():
		var e := RIFLEMAN.instantiate() as Rifleman
		e.variant = [&"infected_runner", &"infected", &"infected_elite"][i % 3]
		e.equipment_seed = i
		e.position = entries[i].outside
		add_child(e)
		e.brain.notify_hurt(target.position, 1.0)
		e.enter_window(entries[i].outside, entries[i].inside, entries[i].sill)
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
						camera.global_position = target.position + Vector3.UP * 1.65
						camera.look_at(e.global_position + Vector3.UP * 1.27)
						camera.reset_physics_interpolation()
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
	if landed.size() != 6 or reached.size() != 6 or strikes == 0 or hp.health >= hp.max_health:
		failures.append("six vaults must lead to pursuit and a real hit")
	print("HORDE landed=", landed.size(), " reached=", reached.size(), " warnings=", warnings.size(), " strikes=", strikes, " failures=",failures)
	await get_tree().process_frame
	AudioDirector.quit_game(int(not failures.is_empty()))

func _capture(label: String) -> void:
	shots[label] = true
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("APPDATA").path_join(label + ".png")
	print("CAPTURE ", path, " err=", get_viewport().get_texture().get_image().save_png(path))
