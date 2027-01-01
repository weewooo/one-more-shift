extends Node
## Run with --audio-driver Dummy --fixed-fps 120 res://tests/manual/qa_m3b.tscn. Headless skips screenshots.
const U := preload("res://tests/combat_util.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(20.0).timeout.connect(func() -> void:
		printerr("Arena scene transition timed out")
		get_tree().quit(1))
	_run.call_deferred()

func _shot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	frame.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	var path := ProjectSettings.globalize_path("res://docs/reports/QA-M3c-%s.png" % label)
	assert(frame.save_png(path) == OK)

func _menu(label: String, expected: String) -> void:
	var ui: UiRoot = get_tree().current_scene.get_node("UI")
	ui.open_pause()
	for button: Button in ui.pause_panel.find_children("*", "Button", true, false):
		if button.text.to_lower() == label.to_lower():
			button.pressed.emit()
			await get_tree().scene_changed
			assert(not get_tree().paused and get_tree().current_scene.name == expected)
			return
	assert(false, "Missing pause menu entry " + label)

func _combo() -> bool:
	var arena := get_tree().current_scene
	var player: Player = arena.get_node("Player")
	var enemy: Rifleman = EnemyArena.RIFLEMAN.instantiate()
	enemy.ai_enabled = false
	arena.add_child(enemy)
	enemy.global_position = player.global_position + Vector3(0, 0, -10)
	await U.wait(self, 30)
	U.aim(player, enemy.aim_point())
	Input.action_press("grapple")
	await U.wait(self, 1)
	Input.action_release("grapple")
	assert(not player.grapple.is_active())
	for tick in 100:
		if enemy.is_suspended():
			break
		await U.wait(self, 1)
	if not enemy.is_suspended():
		printerr("Lash failed to suspend rifleman")
		return false
	var start := enemy.physical.hips_pos()
	await U.wait(self, 5)
	var arrival := enemy.physical.hips_pos()
	Input.action_press("kick")
	await U.wait(self, 1)
	Input.action_release("kick")
	await U.wait(self, 16)
	await _shot("combo")
	var end := enemy.physical.hips_pos()
	print("Combo z positions: ", start.z, " ", arrival.z, " ", end.z, " tags=", enemy.launch_tags)
	return arrival.z > start.z and end.z < arrival.z and enemy.launch_tags.has("kick")

func _run() -> void:
	var tree := get_tree()
	tree.current_scene = null # Keep this driver alive through scene changes.
	tree.change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await tree.scene_changed
	await tree.create_timer(0.35).timeout
	assert(tree.current_scene is EnemyArena)
	assert(tree.has_group(&"enemy"))
	var ui: UiRoot = tree.current_scene.get_node("UI")
	assert(ui.hud.mag > 0 and ui.hud.hp > 0)
	await _shot("arena")
	var player: Player = tree.current_scene.get_node("Player")
	var enemy: Rifleman = EnemyArena.RIFLEMAN.instantiate()
	enemy.ai_enabled = false
	tree.current_scene.add_child(enemy)
	enemy.global_position = player.global_position + Vector3(0, 0, -3)
	enemy.velocity = Vector3.ZERO
	await U.wait(self, 15)
	await _shot("soldier")
	var head: CollisionShape3D
	for hb in enemy.hitboxes:
		if hb.zone == WeaponDef.Zone.HEAD:
			head = hb.get_child(0)
	U.aim(player, head.global_position)
	Input.action_press("ads")
	await tree.create_timer(0.35).timeout
	await _shot("revolver-ads")
	var h := player.weapon_holder
	h.state().mag = 1
	h.state().reserve = 0
	U.aim(player, head.global_position)
	h._fire_buffer = 0.3
	h._try_fire()
	Input.action_release("ads")
	print("Rifleman dead=", enemy.is_dead(), " points=", ui.feed.total, " reserve=", h.state().reserve)
	var awarded := enemy.is_dead() and ui.feed.total > 0 and h.state().reserve > 0
	await tree.create_timer(0.09).timeout
	await _shot("impact")
	await tree.create_timer(0.21).timeout
	await _shot("award")
	U.aim(player, enemy.global_position + Vector3.UP * 0.6)
	await tree.create_timer(1.5).timeout
	await _shot("settled")
	for i in 2:
		var soldier: Rifleman = EnemyArena.RIFLEMAN.instantiate()
		soldier.variant = &"flanker" if i == 0 else &"heavy"
		tree.current_scene.add_child(soldier)
		soldier.global_position = player.global_position + Vector3(-1 if i == 0 else 1, 0, -5)
		soldier.look_at(player.global_position)
	U.aim(player, player.global_position + Vector3(0, 1, -5))
	await U.wait(self, 28)
	await _shot("variants")
	await _menu("Training", "Main")
	player = tree.current_scene.get_node("Player")
	await tree.create_timer(0.4).timeout
	await _shot("training")
	U.aim(player, tree.current_scene.get_node("TestRoom/Dummy0").aim_point())
	player.lash.try_fire()
	await tree.create_timer(0.15).timeout
	await _shot("lash")
	await tree.create_timer(0.45).timeout
	player.kick.try_kick()
	await tree.create_timer(0.14).timeout
	await _shot("kick")
	await tree.create_timer(0.45).timeout
	h = player.weapon_holder
	h.state().mag = 1
	h._start_reload()
	await tree.create_timer(h.state().def.reload_time * 0.52).timeout
	assert(h.state().reloading)
	await _shot("reload")
	player.weapon_holder._swap(1)
	await tree.create_timer(0.5).timeout
	await _shot("pump")
	Input.action_press("ads")
	await tree.create_timer(0.35).timeout
	await _shot("ads")
	Input.action_release("ads")
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await U.wait(self, 40)
	Input.action_press("crouch")
	await U.wait(self, 29)
	assert(player.locomotion.is_sliding())
	await _shot("slide")
	for action in ["move_forward", "sprint", "crouch"]:
		Input.action_release(action)
	U.place(player, Vector3(0, 0.05, 18.8))
	await U.wait(self, 30)
	U.aim(player, Vector3(0.5, 1.7, 20))
	Input.action_press("grapple")
	await U.wait(self, 24)
	assert(player.grapple.is_attached())
	await _shot("hook")
	Input.action_release("grapple")
	await U.wait(self, 30)
	assert(not player.grapple.is_attached())
	U.place(player, Vector3(7, 0.05, 2))
	await U.wait(self, 24)
	var barrel: ExplosiveBarrel = tree.current_scene.find_children("*", "ExplosiveBarrel", true, false)[0]
	U.aim(player, barrel.global_position)
	barrel.apply_hit(999)
	await U.wait(self, 31)
	await _shot("explosion")
	U.aim(player, Vector3(0, 1.6, -15))
	U.place(player, Vector3(0, 6, 12))
	for i in 150:
		await U.wait(self, 1)
		if player.is_on_floor():
			break
	await U.wait(self, 6)
	await _shot("landing")
	await _menu("Arena", "EnemyArena")
	await _menu("Restart", "EnemyArena")
	var combo := await _combo()
	player = tree.current_scene.get_node("Player")
	player.health.damageable.take_damage(9999, {"source": "qa"})
	await tree.scene_changed
	assert(tree.current_scene is EnemyArena and not tree.paused)
	assert(tree.current_scene.get_node("Player").health.damageable.health > 0)
	if not awarded or not combo:
		tree.quit(1)
		return
	print("QA M3c PASSED: arena, training, slide, arena, restart, death")
	tree.quit()
