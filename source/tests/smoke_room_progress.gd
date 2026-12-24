extends Node
## Exercises actual death signals, door collisions and scene reloads.
const U := preload("res://tests/combat_util.gd")

func _ready() -> void:
	get_tree().create_timer(120).timeout.connect(func() -> void: get_node("/root/AudioDirector").quit_game(1))
	_run.call_deferred()

func _shot(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	frame.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	assert(frame.save_png("res://docs/reports/qa-shots/T3.3x-room-%s.png" % id) == OK)

func _run() -> void:
	var tree := get_tree()
	tree.current_scene = null
	tree.change_scene_to_file("res://game/world/enemy_arena.tscn")
	await tree.scene_changed
	var score := 0
	for number in [1, 2, 3]:
		var arena := tree.current_scene as EnemyArena
		assert(arena.room_number == number)
		var player: Player = arena.get_node("Player")
		await U.wait(self, 15)
		if number == 1:
			var env := get_viewport().world_3d.environment
			var pref := bool(GameSettings.get_value(&"post_processing"))
			for enabled in [false, true, pref]:
				GameSettings.set_value(&"post_processing", enabled, false)
				# FxDirector gathers all changed keys of one frame and rebuilds once, deferred.
				await tree.process_frame
				await tree.process_frame
				if DisplayServer.get_name() == "headless":
					continue          # without a screen FxDirector builds no picture, only the switch itself is tried
				assert(env.glow_enabled == enabled and env.ssao_enabled == enabled and env.fog_enabled == enabled, "post_processing=%s: glow %s ssao %s fog %s" % [enabled, env.glow_enabled, env.ssao_enabled, env.fog_enabled])
			var lamp: Node3D = tree.get_nodes_in_group("hanging_fixtures").filter(func(n: Node) -> bool: return n is SwingingFixture)[0]
			lamp.blast(lamp.global_position + Vector3(1, -12, 0))
			await U.wait(self, 5)
			assert(not lamp.rotation.is_zero_approx())
			var at := player.camera_rig.camera.global_position
			Sfx.play_at(player, at + Vector3.UP, &"land")
			var direct := Sfx._spatial.get_child((Sfx._cursor + Sfx.POOL_SIZE - 1) % Sfx.POOL_SIZE) as AudioStreamPlayer3D
			Sfx._last_ms.clear()   # same-sound gap (MIN_GAP_MS) would drop the second play
			Sfx.play_at(player, at + Vector3.LEFT * 8, &"land")
			var blocked := Sfx._spatial.get_child((Sfx._cursor + Sfx.POOL_SIZE - 1) % Sfx.POOL_SIZE) as AudioStreamPlayer3D
			assert(blocked.volume_db < direct.volume_db and blocked.attenuation_filter_cutoff_hz < direct.attenuation_filter_cutoff_hz)
		if number == 1:
			# Check the opening group before moving enemies can free spawn markers.
			var homes := {}
			for enemy in tree.get_nodes_in_group("enemy"):
				if not enemy.is_dead():
					homes[enemy.home] = true
			assert(homes.size() >= 4, "hall 1 needs 4+ distinct opening positions")
			await U.wait(self, 480)
			var alive := tree.get_nodes_in_group("enemy").filter(func(e: Node) -> bool: return not e.is_dead())
			assert(alive.size() <= EnemyArena.TARGET_ALIVE, "initial timers overfilled hall 1")
			assert(alive.size() >= 4 and alive.any(func(e: Node) -> bool: return e.variant != &"rifleman"), "hall 1 needs 4+ enemies incl. a non-rifleman")
		for enemy in tree.get_nodes_in_group("enemy"):
			enemy.ai_enabled = false
		# The goal is a bonus: it starts open-route (main exit zone exists, door locked) and never gates the exit.
		assert(arena.goal.kills == 0 and not arena.goal.unlocked)
		assert(arena.goal.starting_points == score and arena.goal.shutter.collision_layer == 1)
		assert(arena.exit_zone.size.x > 1.0 and not arena.goal.in_exit(Vector3(26.5, 0.1, 0.0)))
		assert(RoomTransitions.variant_for(number) == number % 3)
		if number == 1:
			# Window route: skip the goal entirely, kill a few for score, break the glass by gunfire and jump through.
			for i in 3:
				var enemy: Rifleman = EnemyArena.RIFLEMAN.instantiate()
				enemy.ai_enabled = false
				arena.add_child(enemy)
				enemy.global_position = Vector3(-15, 0.1, 6)
				enemy.damageable.take_damage(9999, {"tags": ["headshot", "target_airborne", "lash"], "player_shot": true})
				await U.wait(self, 4)
			assert(arena.goal.kills == 3 and not arena.goal.unlocked)
			score = player.skillshots.total
			assert(score > 0)
			var pane := tree.get_first_node_in_group("glass") as BreakableGlass
			assert(pane != null and not pane.broken and pane.collision_layer == 1)
			U.place(player, Vector3(15, 0.1, 7.5))
			U.aim(player, pane.global_position)
			await U.wait(self, 10)
			await _shot("window%d" % number)
			pane.apply_hit(30.0, {"player_shot": true, "dir": Vector3.RIGHT, "tags": []})
			assert(pane.broken and pane.collision_layer == 0 and GlassShards.active_count(tree) > 0)
			await U.wait(self, 12)
			await _shot("window_broken%d" % number)
			U.aim(player, Vector3(30, 1.6, 7.5))
			Input.action_press("move_forward")
			for i in 400:
				await U.wait(self, 1)
				if player.global_position.x > 23.2 and player.is_on_floor():
					Input.action_press("jump")
				else:
					Input.action_release("jump")
				if player.global_position.x > 26.0:
					break
			Input.action_release("jump")
			await tree.scene_changed
			assert(tree.current_scene.scene_file_path == "res://game/ui/shift_loading.tscn")
			await tree.scene_changed
			Input.action_release("move_forward")
		elif number == 2:
			# Breach route is open from the start; complete the goal for the roller-door bonus and cache, then use the shortcut.
			var open_wall := Vector3(25.5, 1.0, 7.5)
			var q := PhysicsRayQueryParameters3D.create(Vector3(22, 1.0, 7.5), open_wall, 1)
			assert(arena.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "breach must be open")
			for i in 12:
				if arena.goal.unlocked:
					break
				var enemy: Rifleman = EnemyArena.RIFLEMAN.instantiate()
				enemy.ai_enabled = false
				arena.add_child(enemy)
				enemy.global_position = Vector3(-15, 0.1, 6)
				enemy.damageable.take_damage(9999, {"tags": ["kick", "environment:spikes"], "source": "kick"} if i % 2 else {"tags": ["headshot", "target_airborne", "lash"], "player_shot": true})
				await U.wait(self, 4)
			assert(arena.goal.unlocked and arena.goal.kills <= 10 or player.skillshots.total - arena.goal.starting_points >= 500)
			score = player.skillshots.total
			await tree.create_timer(0.95).timeout
			assert(arena.goal.shutter.collision_layer == 0)
			assert(not tree.get_nodes_in_group(&"ammo_drop").is_empty())
			await _shot("open%d" % number)
			U.place(player, Vector3(24.2, 0.1, 0))
			U.aim(player, Vector3(27, 1.6, 0))
			Input.action_press("move_forward")
			await tree.scene_changed
			assert(tree.current_scene.scene_file_path == "res://game/ui/shift_loading.tscn")
			await tree.scene_changed
			Input.action_release("move_forward")
		else:
			# Catwalk route from the mezzanine; the explosion opens the roller door without the goal.
			assert(not arena.goal.shutter.is_open)
			arena.goal.shutter.blast(Vector3(22, 1, 0))
			assert(arena.goal.shutter.is_open and not arena.goal.unlocked)
			U.place(player, Vector3(23.5, 3.7, -12.5))
			U.aim(player, Vector3(30, 5.0, -12.5))
			await U.wait(self, 8)
			await _shot("catwalk%d" % number)
			Input.action_press("move_forward")
			await tree.scene_changed
			assert(tree.current_scene.scene_file_path == "res://game/ui/shift_loading.tscn")
			await tree.scene_changed
			Input.action_release("move_forward")
	var last := tree.current_scene as EnemyArena
	assert(last.room_number == 4 and last.get_node("Player").skillshots.total == score)
	print("ROOM SMOKE PASSED: optional goal, window / breach / catwalk routes, door bonus, score carry")
	tree.root.get_node("AudioDirector").quit_game(0)
