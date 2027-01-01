extends Node3D

var failures: Array[String] = []

func _ready() -> void:
	_plans()
	_role()
	await _routes()
	await _visibility()
	for message in failures:
		printerr("SENTINEL FAIL ", message)
	if failures.is_empty():
		print("SMOKE SENTINEL PASSED")
	AudioDirector.quit_game(int(not failures.is_empty()))

func _plans() -> void:
	var sentinels := 0
	for seed_id in 32:
		for depth in 72:
			var total := 0
			var guards := 0
			for lane in ["A", "B"]:
				var plan := EncounterPlan.plan(seed_id, depth, depth, 6, lane)
				total += plan.want
				guards += plan.kinds.count(&"sentinel")
				if plan.compact_slot >= 0 and plan.kinds[plan.compact_slot] != &"rifleman":
					failures.append("compact weapon assigned to a specialist")
					return
			if guards > 1 or (depth < 18 and guards > 0) or total != EncounterPlan.plan(seed_id, depth, depth, 6).want:
				failures.append("fork quota or opening difficulty changed")
				return
			sentinels += guards
	if sentinels == 0:
		failures.append("sentinel never selected")
	print("SENTINEL 2304 fork pairs, guards=", sentinels)

func _role() -> void:
	var actor := preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
	actor.variant = &"sentinel"
	actor.ai_enabled = false
	add_child(actor)
	var cfg := actor.config
	if cfg.role != &"sentinel" or cfg.weapon != &"carbine" or cfg.burst_min != 3 or cfg.burst_max != 3:
		failures.append("wrong sentinel loadout")
	var skin := actor._mesh.material_override as ShaderMaterial
	if skin == null or skin.get_shader_parameter("band") != EnemySkin.ROLE[&"sentinel"].band:
		failures.append("missing sentinel armband")
	var plan := SquadBoard.plan([
		{"id": 1, "role": &"heavy", "hostile": true, "dist": 8.0, "aggression": 0.1},
		{"id": 2, "role": cfg.role, "hostile": true, "dist": 14.0, "aggression": cfg.aggression}
	], 1.0, 2)
	if plan[2] == SquadBoard.Order.FLANK:
		failures.append("sentinel should guard instead of flanking")
	var brain := actor.brain
	brain.tick(0.01, true, Vector3.FORWARD, 1.0)
	brain.tick(cfg.reaction_max, true, Vector3.FORWARD, 1.0)
	brain.after_burst()
	if brain.state != EnemyBrain.State.COVER:
		failures.append("sentinel failed to break contact")
	brain.tick(cfg.cover_time_max, true, Vector3.FORWARD, 1.0)
	brain.after_burst()
	brain.tick(1.0, false, Vector3.BACK, 1.0)
	if brain.state != EnemyBrain.State.ENGAGE or brain.ready_to_pursue() or brain.wants_fire(false):
		failures.append("sentinel ignored cooldown or pursued a hidden target")
	brain.tick(cfg.lose_sight_time, false, Vector3.BACK, 1.0)
	brain.tick(0.3, false, Vector3.BACK, 1.0)
	if brain.state != EnemyBrain.State.SEARCH or not brain.ready_to_pursue():
		failures.append("sentinel held its lane forever")
	actor.free()

func _routes() -> void:
	var room := ChunkBase.new()
	room.entry(Vector3.ZERO)
	room.slot(Vector3(0, 0, -6))
	room.slot(Vector3(1, 0, -2))
	room._covers.append(Vector3(1, 0, -1.5))
	var enc := ChunkEncounters.new()
	if enc._position_order(room, [0, 1], {}, &"sentinel") != [1, 0]:
		failures.append("sentinel ignored nearby cover")
	enc.free()
	var nav := NavigationRegion3D.new()
	nav.name = "Nav"
	var mesh := NavigationMesh.new()
	mesh.vertices = PackedVector3Array([
		Vector3(-2, 0, 0), Vector3(2, 0, 0), Vector3(2, 0, -8), Vector3(-2, 0, -8),
		Vector3(6, 0, 0), Vector3(10, 0, 0), Vector3(10, 0, -8), Vector3(6, 0, -8)])
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	mesh.add_polygon(PackedInt32Array([4, 5, 6, 7]))
	nav.navigation_mesh = mesh
	room.add_child(nav)
	add_child(room)
	# Navigation sync can span several physics ticks in one slow render frame.
	var map := nav.get_navigation_map()
	for i in 120:
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point_owner(map, Vector3(0, 0, -6)) == nav.get_rid():
			break
		await get_tree().physics_frame
	if not ChunkEncounters._reachable(room, Vector3(0, 0, -6)):
		failures.append("valid entrance route rejected")
	if ChunkEncounters._reachable(room, Vector3(8, 0, -6)) or ChunkEncounters._reachable(room, Vector3(0, 3, -6)):
		failures.append("disconnected or upper-floor slot accepted")
	room.free()

func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	add_child(body)
	return body

func _visibility() -> void:
	var player := Node3D.new()
	var rig := Node3D.new()
	rig.name = "CameraRig"
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	camera.position.y = 1.6
	rig.add_child(camera)
	player.add_child(rig)
	add_child(player)
	var enc := ChunkEncounters.new()
	enc._spawn_body.radius = 0.3
	enc._spawn_body.height = 1.75
	var slot := Vector3(0, 0, -20)
	_box(Vector3(0, -0.5, -12), Vector3(8, 1, 26))
	var pole := _box(Vector3(0, 1, -10), Vector3(0.10, 2, 0.25))
	await get_tree().physics_frame
	if enc._allowed(player, slot):
		failures.append("narrow post left shoulders visible")
	const Cover := preload("res://game/enemies/cover_plan.gd")
	var actor := preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
	actor.ai_enabled = false
	actor.position = Vector3(0, 0, -12)
	add_child(actor)
	var far_wall := _box(Vector3(0, 1, -5), Vector3(4, 2, 0.25))
	await get_tree().physics_frame
	if Cover.shields(actor, actor.position, camera.global_position):
		failures.append("distant wall disguised a narrow post as local cover")
	far_wall.free()
	pole.free()
	var barrier := _box(Vector3(0, 1, -10), Vector3(1, 2, 0.25))
	await get_tree().physics_frame
	var left := Cover.exit_step(actor, actor.position, camera.global_position)
	var right := Cover.exit_step(actor, actor.position, camera.global_position, left)
	if not Cover.shields(actor, actor.position, camera.global_position) or left.dot(right) >= 0:
		failures.append("safe two-sided cover failed to alternate peeks")
	barrier.free()
	actor.free()
	_box(Vector3(0, 1, -10), Vector3(4, 2, 0.25))
	await get_tree().physics_frame
	if not enc._allowed(player, slot) or enc._allowed(player, Vector3(0, 0, -12)):
		failures.append("occlusion or 16 m spawn distance failed")
	_box(slot + Vector3.UP, Vector3.ONE)
	await get_tree().physics_frame
	if enc._allowed(player, slot):
		failures.append("occupied spawn accepted")
	enc.free()
