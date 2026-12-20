extends Node
## Run headless at 120 fixed FPS. Exercise actual input, both weapon slots and the pickup nodes.

const DROP := preload("res://game/combat/weapon_drop.gd")
const PLAYER := preload("res://game/player/player.tscn")
var failures: Array[String] = []
var _stationary_player: Player

func _physics_process(_dt: float) -> void:
	# The fixture has no floor. Sample actual local commands while gravity is off.
	if is_instance_valid(_stationary_player):
		_stationary_player.cmd = _stationary_player.input.sample(_stationary_player.tick)
		_stationary_player.tick += 1

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _fire(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"fire"
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _feedback_probe(h: WeaponHolder) -> void:
	var target := Node3D.new()
	add_child(target)
	target.global_position = h.rig.camera.to_global(Vector3.FORWARD * 4.0)
	var health := Damageable.new()
	target.add_child(health)
	var area := Hitbox.new()
	area.damageable = health
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.6
	collision.shape = shape
	area.add_child(collision)
	target.add_child(area)
	var frames: Array[int] = []
	var listener := func(who: Node, info: Dictionary) -> void:
		if who == target and info.get("player_shot", false):
			frames.append(Engine.get_process_frames())
	Events.hit.connect(listener)
	await _wait(3)
	var input_frame := Engine.get_process_frames()
	var before := h.shots_fired
	_fire(true)
	_fire(false)
	_check(h.shots_fired == before + 1 and frames.size() == 1 and frames[0] == input_frame,
			"confirmed hit must reach HUD and FX signal in the input frame")
	print("ARSENAL input frame=", input_frame, " damage events=", frames)
	Events.hit.disconnect(listener)
	target.queue_free()
	await _wait(ceili(h.current_def().fire_interval * Engine.physics_ticks_per_second) + 2)

func _exercise(h: WeaponHolder, slot: int) -> void:
	h._swap(slot)
	var s := h.state()
	var id := s.def.id
	var shots := h.shots_fired
	var total := h.total_ammo()
	var interval := ceili(s.def.fire_interval * Engine.physics_ticks_per_second)
	_fire(true)
	await _wait(3)
	_fire(false)
	_check(h.shots_fired == shots + 1, "%s did not fire immediately" % id)
	await _wait(interval + 2)
	_check(h.shots_fired == shots + 1, "%s fired again after trigger release" % id)
	_check(h._start_reload(), "%s could not start a partial reload" % id)
	h._swap(1 - slot)
	_check(not s.reloading and h._rl_times.is_empty(), "%s retained a pending reload" % id)
	h._swap(slot)
	_check(h._start_reload(), "%s could not restart reload" % id)
	if s.def.auto:
		await _check_hook_during_reload(h)
	await _wait(ceili(s.reload_left * Engine.physics_ticks_per_second) + 2)
	_check(s.mag == s.mag_cap() and h.total_ammo() == total - 1, "%s ammunition after reload" % id)

	if s.def.auto:
		shots = h.shots_fired
		_fire(true)
		await _wait(interval + 3)
		_fire(false)
		await _wait(interval + 2)
		_check(h.shots_fired == shots + 2, "%s sustained fire cadence" % id)
		_fire(true)
		_fire(false)
		await _wait(2)
		_fire(true)
		_fire(false)
		await _wait(interval + 2)
		_check(h.shots_fired == shots + 4, "%s dropped an explicit second tap" % id)
		await _wait(interval + 1)
		var ticks := roundi(0.975 * Engine.physics_ticks_per_second)
		var expected := 1 + floori(float(ticks) / Engine.physics_ticks_per_second / s.def.fire_interval)
		shots = h.shots_fired
		_fire(true)
		await _wait(ticks)
		_fire(false)
		await _wait(interval + 2)
		print("ARSENAL ", id, " held ticks=", ticks, " shots=", h.shots_fired - shots, " expected=", expected)
		_check(h.shots_fired - shots == expected, "%s skipped or repeated a held shot" % id)

func _check_hook_during_reload(h: WeaponHolder) -> void:
	var player := h.player as Player
	var s := h.state()
	var arms := h.view.arms
	var mechanism := h.view.anim as MagAnim
	var ticks := Engine.physics_ticks_per_second
	var palm := Vector3(0.03, 0.0, -0.02)
	# The weapon pose uses the presence of the lash beam. Only exercise that animation signal here.
	var beam := Node3D.new()
	await _wait(ceili((0.15 * s.def.reload_time + 0.02) * ticks))
	player.lash.add_child(beam)
	await _wait(ceili(0.16 * ticks))
	var grip := mechanism.mag.to_global(mechanism.grip_point())
	_check(s.reloading and arms.emitter.visible, "%s reload interrupted by hook" % s.def.id)
	_check(not mechanism.mag.visible and arms.left.to_global(palm).distance_to(grip) > 0.05,
			"%s carried loose magazine with hook" % s.def.id)
	beam.free()
	var return_at := WeaponState.MAG_IN_FRAC * s.def.reload_time - 0.23
	await _wait(roundi((return_at - (s.reload_total - s.reload_left)) * ticks))
	grip = mechanism.mag.to_global(mechanism.grip_point())
	_check(mechanism.mag.visible and arms.left.to_global(palm).distance_to(grip) < 0.015,
			"%s lost magazine grip after hook" % s.def.id)

func _exchange(h: WeaponHolder, id: StringName, slot: int) -> void:
	h._swap(slot)
	var old := h.state()
	var other := h.states[1 - slot]
	var gun := DROP.new()
	gun.freeze = true
	add_child(gun)
	gun.global_position = h.rig.camera.to_global(Vector3.FORWARD * 1.6)
	gun.offer(id, Vector3.ZERO)
	await _wait(3)
	_check(h.state() == old and h.pickup_candidate() == gun.weapon, "%s offer" % id)
	old.mag -= 1
	h._start_reload()
	Input.action_press(&"weapon_pickup")
	await _wait(2)
	Input.action_release(&"weapon_pickup")
	await _wait(2)
	_check(h.current_def().id == id and h.states[1 - slot] == other, "%s replaced wrong slot" % id)
	_check(not gun.visible and not gun.is_in_group(DROP.GROUP), "%s was not consumed" % id)
	_check(h.state().mag == h.current_def().mag_size and h.state().reserve == 0, "%s pickup ammo" % id)
	_check(h._rl_times.is_empty() and not h.state().reloading, "%s inherited old reload" % id)
	gun.queue_free()

func _supplies(h: WeaponHolder) -> void:
	# Both test weapons have 30-round magazines.
	var original := float(GameSettings.get_value(&"difficulty_ammo"))
	for s in h.states:
		s.reserve = s.def.reserve_max
	GameSettings.set_value(&"difficulty_ammo", 0.5, false)
	var box := AmmoDrop.new()
	add_child(box)
	box.global_position = h.player.global_position
	await _wait(2)
	_check(is_instance_valid(box) and not box.collected, "full reserves wasted a pickup")
	for s in h.states:
		s.reserve = 0
	await _wait(3)
	_check(not is_instance_valid(box), "nearby ammo was not collected")
	for s in h.states:
		_check(s.reserve == 15, "%s half ammo pickup" % s.def.id)
	_check(h.reward_points(200) == 30, "half ammo reward")
	GameSettings.set_value(&"difficulty_ammo", 1.5, false)
	DailySeed.begin(get_tree())
	h.add_ammo(1.0)
	_check(h.reward_points(200) == 60, "custom reward affected Daily")
	for s in h.states:
		_check(s.reserve == 90, "%s custom pickup affected Daily" % s.def.id)
	DailySeed.clear(get_tree())
	RunModifiers.install(get_tree(), RunModifiers.new())
	_check(h.reward_points(400) == 90, "arena scarcity and custom ammo did not stack")
	for s in h.states:
		s.reserve = 0
	h.add_ammo(1.5, false)
	for s in h.states:
		_check(s.reserve == 45, "%s fixed Resupply amount was scaled" % s.def.id)
	RunModifiers.clear(get_tree())
	GameSettings.set_value(&"difficulty_ammo", original, false)
	h.add_ammo(100)
	_check(h.reward_points(200) == 0 and not h.add_ammo(1), "reserve cap was ignored")

func _ready() -> void:
	Loadout.reset(false)
	for file in ["test_weapon", "test_weapons_m5", "test_gp_wpn_reload", "test_player_polish_reload"]:
		for problem in load("res://tests/%s.gd" % file).new().run():
			failures.append("%s: %s" % [file, problem])
	for pair in [[&"smg", &"ar"], [&"pump", &"revolver"], [&"revolver", &"sniper"], [&"dmr", &"lmg"]]:
		_check(Loadout.set_slots(pair[0], pair[1]), "invalid test pair")
		var player := PLAYER.instantiate() as Player
		add_child(player)
		player.set_physics_process(false)
		_stationary_player = player
		await _wait(3)
		var h := player.weapon_holder
		if pair[0] == &"revolver":
			await _feedback_probe(h)
		await _exercise(h, 0)
		if pair[0] != &"pump":
			await _exercise(h, 1)
		if pair[0] == &"smg":
			await _supplies(h)
		if pair[1] == &"sniper":
			await _exchange(h, &"smg", 1)
			await _exchange(h, &"ar", 0)
			await _exchange(h, &"pump", 1)
			_check(Loadout.slots() == pair, "pickup changed saved loadout")
		player.queue_free()
		await _wait(3)
	for failure in failures:
		printerr("ARSENAL FAIL ", failure)
	if failures.is_empty():
		print("SW ARSENAL PASSED")
	AudioDirector.quit_game(0 if failures.is_empty() else 1)
