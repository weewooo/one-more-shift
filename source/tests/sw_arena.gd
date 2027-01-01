extends Node
## Silent integration check. Use a temporary APPDATA directory, then run res://tests/sw_arena.tscn.

var failures: Array[String] = []

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() != "headless" or OS.get_environment("FPS_NO_MOUSE_LOCK") != "1":
		get_tree().root.get_node("AudioDirector").quit_game(2)
		return
	ArenaRun.begin(get_tree(), 42)
	var scene := load("res://game/world/enemy_arena.tscn") as PackedScene
	var arena := scene.instantiate() as EnemyArena
	get_tree().root.add_child(arena)
	var run := arena.rogue
	run.set_physics_process(false)
	await get_tree().process_frame
	await get_tree().physics_frame
	var rig := arena.get_node("Player/CameraRig")
	var first_room := run.room_id
	var first_quota := run._quota
	if run.state != ArenaRun.State.FIGHT or first_quota != 5 or rig.global_basis.z.z < 0.99:
		failures.append("Wave 1 must face into the room at standard density")
	# Advance only the wave clock. Keep all normal spawn checks and real death signals.
	var spawned := -1
	var first := -1
	var removed := false
	for tick in 360:
		# Riflemen join the enemy group after their deferred body assembly.
		await get_tree().process_frame
		run._physics_process(1.0 / 60.0)
		if spawned < 0 and arena._spawn_count > 0:
			spawned = tick + 1
		if run.state != ArenaRun.State.FIGHT:
			break
		if tick % 30 == 29:
			rig.global_rotation.y += PI
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if e.is_queued_for_deletion() or e.is_dead():
				continue
			if first < 0:
				first = tick + 1
			if e.global_position.distance_to(run._player.global_position) < ArenaRun.MIN_SPAWN_DIST:
				failures.append("Unsafe spawn distance")
			if removed:
				e.damageable.take_damage(9999.0, {"source": "kick"})
			else:
				removed = true
			e.queue_free()
	print("SW_ARENA wave 1 room=", first_room, " spawn=", spawned, " ready=", first, " kills=", run.kills, " quota=", first_quota)
	if spawned <= 0 or spawned > 12:
		failures.append("Opening spawn missed the first 12 ticks")
	# Rifleman builds model, gear, senses, wounds and then wakes up.
	if first < spawned or first - spawned > 5:
		failures.append("Actor did not finish its five build steps")
	if not removed or run.kills != first_quota:
		failures.append("Opening spawn or replacement of a lost actor failed")
	if run.state != ArenaRun.State.PICK or not get_tree().paused or not run._picker.is_open() or run._offered.size() != 3:
		printerr("SW_ARENA FAIL missing upgrade transition")
		get_tree().root.get_node("AudioDirector").quit_game(1)
		return
	var choice := run._offered[0]
	run._on_picked(&"not_offered")
	run._on_picked(&"")
	if run.state != ArenaRun.State.PICK or not run.mods.taken.is_empty():
		failures.append("An invalid choice advanced the wave")
	var dropped := preload("res://game/combat/weapon_drop.gd").new()
	arena.add_child(dropped)
	var debris: Array[Node] = [dropped]
	for group in [&"enemy_grenade", &"ammo_drop", &"health_drop"]:
		var node := Node.new()
		node.add_to_group(group)
		get_tree().root.add_child(node)
		debris.append(node)
	rig.pitch = 1.0
	run._picker._pick(choice)
	run._on_picked(choice)
	if get_tree().paused or run.state != ArenaRun.State.TRANSITION or run.mods.count(choice) != 1:
		failures.append("Pick must resume immediately and apply exactly once")
	for frame in 360:
		if run.state != ArenaRun.State.TRANSITION:
			break
		await get_tree().process_frame
	await get_tree().physics_frame
	for node in debris:
		if is_instance_valid(node):
			failures.append("Previous room debris survived the transition")
	if run.state != ArenaRun.State.FIGHT or run.wave != 2 or run.room_id == first_room or run._quota != 7 \
			or run.kills != 0 or not get_tree().get_nodes_in_group(&"enemy").is_empty() or rig.pitch != 0.0 or rig.global_basis.z.z < 0.99:
		failures.append("Room, camera or counters did not transfer to wave 2")
	print("SW_ARENA wave 2 room=", run.room_id, " upgrade=", choice, " yaw=", rig.yaw, " quota=", run._quota)
	# Simulate a death before a queued room switch can run. It must not revive the finished wave.
	run._build_room.call_deferred()
	run._on_player_died()
	await get_tree().process_frame
	if run.state != ArenaRun.State.OVER or get_tree().get_meta(ArenaRun.META).wave != 1 or not RunModifiers.of(get_tree()).taken.is_empty():
		failures.append("Death reused an upgrade or queued room")
	arena.queue_free()
	await get_tree().process_frame
	arena = scene.instantiate() as EnemyArena
	get_tree().root.add_child(arena)
	await get_tree().process_frame
	await get_tree().physics_frame
	if arena.rogue.wave != 1 or arena.rogue.state != ArenaRun.State.FIGHT or arena.rogue.seed_ == 42 or not arena.rogue.mods.taken.is_empty():
		failures.append("Restart did not create a fresh wave")
	arena.queue_free()
	ArenaRun.end(get_tree())
	await get_tree().process_frame
	await get_tree().process_frame
	for reason in failures:
		printerr("SW_ARENA FAIL ", reason)
	print("SW_ARENA ", "PASS" if failures.is_empty() else "FAIL", " errors=", failures.size())
	get_tree().root.get_node("AudioDirector").quit_game(0 if failures.is_empty() else 1)
