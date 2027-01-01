extends "res://tests/sw_arsenal.gd"
## Fixed 60 FPS. Compare all five at the same player position before and after the handling pass.

const REPORT := "res://docs/reports/SWARM/arsenal"
var stage := "cubic" if OS.get_environment("ARSENAL_STAGE") == "cubic" else (
		"before" if OS.get_environment("ARSENAL_STAGE") == "before" else "after")

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(id: StringName, mode: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	var file := "%s/%s_%s_%s.jpg" % [REPORT, stage, id, mode]
	_check(frame.get_size() == Vector2i(2560, 1440) and frame.save_jpg(file, 0.91) == OK, file)

func _mechanism(action: ViewAnim) -> float:
	if action is MagAnim:
		return (action as MagAnim)._carrier
	if action is PumpAnim:
		return (action as PumpAnim).rack_amount()
	if action is SniperAnim:
		return (action as SniperAnim).back_amount()
	return (action as RevolverAnim).catch_amount()

func _test_weapon(h: WeaponHolder) -> void:
	var v := h.view
	var id := h.current_def().id
	var slot := h.current
	if id in [&"smg", &"ar", &"pump"]:
		var finishes := {}
		for mat in v._gun_mats:
			var texture := mat.get_shader_parameter(&"finish_map") as Texture2D
			if texture:
				finishes[texture.resource_path] = true
		_check(finishes.has("res://assets/textures/painted/painted_steel.png"), "%s missing painted steel grain" % id)
	await _frames(42)
	var hands := v.arms
	var trigger := v.model.find_child("Trigger", true, false) as MeshInstance3D
	if trigger == null or hands.right.skeleton.get_bone_count() != 18 or hands.left.skeleton.get_bone_count() != 18:
		failures.append("%s incomplete glove or trigger rig" % id)
		return
	var pad := hands.right.to_global(hands.right.pad(0))
	var gap := pad.distance_to(trigger.to_global(trigger.get_aabb().get_center()))
	_check(gap < 0.020, "%s index pad is %.1f mm from trigger" % [id, gap * 1000])
	var rest := hands.right.to_local(pad)
	await _shot(id, "hip")
	var settled := 0
	Input.action_press("ads")
	for tick in 28:
		await _frames(1)
		if settled == 0 and v._ads_t >= 0.999:
			settled = tick + 1
	_check(settled > 0, "%s ADS never settled" % id)
	var sight := h.rig.camera.to_local(v.to_global(v.sight_local()))
	_check(Vector2(sight.x, sight.y).length() < 0.001, "%s ADS center" % id)
	await _shot(id, "ads")
	Input.action_release("ads")
	await _frames(24)
	var start := h.shots_fired
	var aim := -h.rig.camera.global_basis.z
	_fire(true)
	_check(h.shots_fired == start + 1 and aim.is_equal_approx(h.last_shot["dir"]), "%s trigger deferred or ray displaced" % id)
	_fire(false)
	var peak := 0.0
	var peak_back := 0.0
	var pull := 0.0
	var action_peak := 0.0
	var peak_frame := 0
	var recovery := 0
	for tick in ceili(60.0 * maxf(1.5, h.current_def().fire_interval + 0.5)):
		await _frames(1)
		var offset := h.rig.recoil_residual_deg()
		peak = maxf(offset, peak)
		if offset > 0.02:
			recovery = tick + 1
		if v.snap.pos.z * 1000 > peak_back:
			peak_back = v.snap.pos.z * 1000
			peak_frame = tick + 1
		action_peak = maxf(action_peak, _mechanism(v.anim))
		if tick < 3:
			var current := hands.right.pad(0)
			pull = maxf(pull, rest.distance_to(current))
		if tick == 1:
			await _shot(id, "fire")
	_check(h.shots_fired == start + 1 and peak > 0.0 and peak_back > 0.0, "%s missing shot" % id)
	_check(pull > 0.0005, "%s index did not follow trigger" % id)
	_check(action_peak > 0.80 and _mechanism(v.anim) < 0.001, "%s incomplete mechanism cycle" % id)
	_check(peak_frame > 0 and peak_frame <= 3, "%s delayed impulse" % id)
	_check(h.rig.recoil_residual_deg() < 0.02 and v.snap.settled(), "%s recoil return" % id)

	# Fire and immediately holster. A second muzzle flash on the next draw has no corresponding shot.
	GameSettings.set_value(&"motion_scale", 0.0, false)
	GameSettings.set_value(&"fov_kick_scale", 0.0, false)
	_fire(true)
	_fire(false)
	h._swap(1 - slot)
	await _frames(82)
	h._swap(slot)
	await _frames(1)
	var replay := v._flash_mesh.visible or v._flash_light.visible
	_check(not replay, "%s replayed muzzle flash on draw" % id)
	_check(v.snap.settled(), "%s replayed stowed recoil" % id)
	_check(h.shots_fired == start + 2 and h.state().can_fire(), "%s cooldown did not expire" % id)
	print("HANDLING ", id, " ADS frames=", settled, " camera deg=", snappedf(peak, 0.001),
			" push mm=", snappedf(peak_back, 0.1), " replay=", replay,
			" trigger gap mm=", snappedf(gap * 1000, 0.1), " pull mm=", snappedf(pull * 1000, 0.1),
			" peak frame=", peak_frame, " return frames=", recovery, " action=", snappedf(action_peak, 0.001))
	GameSettings.set_value(&"flash_reduction", true, false)
	await _frames(ceili(h.current_def().feel.ready_time * 60.0) + 1)
	var fov := h.rig.camera.fov
	_fire(true)
	_fire(false)
	_check(h.shots_fired == start + 3, "%s failed comfort-mode shot" % id)
	_check(not v._flash_mesh.visible and not v._flash_light.visible, "%s ignored flash reduction" % id)
	_check(is_equal_approx(h.rig.camera.fov, fov), "%s ignored disabled FOV kick" % id)
	await _frames(2)
	_check(v.layers.recoil[0] == Vector3.ZERO and v.layers.recoil[1] == Vector3.ZERO, "%s ignored disabled motion" % id)
	GameSettings.set_value(&"flash_reduction", false, false)
	GameSettings.set_value(&"motion_scale", 1.0, false)
	GameSettings.set_value(&"fov_kick_scale", 1.0, false)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT))
	seed(72)
	Loadout.reset(false)
	Loadout.set_slots(&"revolver", &"sniper")
	Loadout.set_optic(&"smg", &"red_dot")
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	arena.spawn_on_start = false
	arena.build_hazards = false
	add_child(arena)
	var pl := arena.get_node("Player") as Player
	pl.camera_rig.yaw = -PI / 2
	pl.camera_rig.pitch = deg_to_rad(-2.0)
	var h := pl.weapon_holder
	for slot in 2:
		h._swap(slot)
		await _test_weapon(h)
	for id in [&"smg", &"ar", &"pump"]:
		await _exchange(h, id, 0)
		await _test_weapon(h)
	for failure in failures:
		printerr("HANDLING FAIL ", failure)
	if failures.is_empty():
		print("SW HANDLING PASSED")
	AudioDirector.quit_game(int(not failures.is_empty()))
