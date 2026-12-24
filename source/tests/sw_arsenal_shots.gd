extends Node
## Silent tools/bg.ps1 capture at --fixed-fps 60 --resolution 2560x1440.
## ARSENAL_STAGE=before reproduces the former empty-mag animation clock.

const OUT := "res://docs/reports/SWARM/arsenal"
var before := OS.get_environment("ARSENAL_STAGE") == "before"
var cubic := OS.get_environment("ARSENAL_STAGE") == "cubic"
var final_pass := cubic or OS.get_environment("ARSENAL_STAGE") == "final"
var failed := false

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	var stage := "cubic" if cubic else ("final" if final_pass else ("before" if before else "after"))
	var file := "%s/%s_%s.jpg" % [OUT, stage, label]
	if frame.get_size() != Vector2i(2560, 1440) or frame.save_jpg(file, 0.96) != OK:
		failed = true
	print("ARSENAL ", file, " ", frame.get_size())

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	seed(72)
	Loadout.reset(false)
	Loadout.set_slots(&"smg", &"ar")
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	arena.spawn_on_start = false
	arena.build_hazards = false
	add_child(arena)
	var pl := arena.get_node("Player") as Player
	var h := pl.weapon_holder
	pl.camera_rig.yaw = -PI / 2
	pl.camera_rig.pitch = deg_to_rad(-29.0)
	var box := AmmoDrop.new()
	arena.add_child(box)
	box.global_position = Vector3(-18.65, 0.05, 15)
	await _frames(44)
	if not before:
		var bounds := ChunkBase.model_aabb(box)
		var paint := box._case.material_override as ShaderMaterial
		if absf(bounds.position.y) > 0.015 or not box.find_children("*", "CollisionObject3D", true, false).is_empty():
			failed = true
		for parameter in [&"diffuse_map", &"orm_map", &"normal_map"]:
			if paint.get_shader_parameter(parameter) == null:
				printerr("ARSENAL missing ", parameter)
				failed = true
		print("ARSENAL case ", bounds)
	await _shot("pickup")
	var close := Camera3D.new()
	add_child(close)
	close.fov = 35.0
	close.global_position = Vector3(-19.33, 0.79, 16.03)
	close.look_at(Vector3(-18.65, 0.21, 15))
	close.current = true
	await _frames(12)
	await _shot("detail")
	close.queue_free()
	pl.camera_rig.camera.current = true
	pl.camera_rig.pitch = deg_to_rad(-2.0)
	box.queue_free()
	for slot in 2:
		h._swap(slot)
		await _frames(32)
		var s := h.state()
		s.mag = 0
		h._start_reload()
		if before:
			h.view.reload_time = s.def.reload_time
		var mechanism := h.view.anim as MagAnim
		var hand := h.view.arms.left
		if final_pass:
			await _frames(roundi((s.def.reload_time * WeaponState.MAG_IN_FRAC - 0.23) * 60))
			var gap: float = hand.position.distance_to(h.view.arms.grip(&"mag")[0].origin)
			print("ARSENAL ", s.def.id, " magazine gap mm=", snappedf(gap * 1000.0, 0.1))
			if gap > 0.015 or not mechanism.mag.visible:
				failed = true
			await _shot("grip_" + String(s.def.id))
		await _frames(roundi((s.reload_left - 0.27) * 60))
		var amount := mechanism.charge_amount()
		if not before and (mechanism.handle == null or mechanism.handle.position.z - mechanism._handle_z < 0.04):
			printerr("ARSENAL charging handle did not move for ", s.def.id)
			failed = true
		if final_pass and mechanism.handle != null:
			var gap: float = hand.position.distance_to(h.view.arms.grip(&"handle")[0].origin)
			print("ARSENAL ", s.def.id, " handle gap mm=", snappedf(gap * 1000.0, 0.1))
			if gap > 0.008:
				failed = true
		print("ARSENAL ", s.def.id, " charge=", amount, " elapsed=", s.reload_total - s.reload_left)
		if before and amount > 0.01 or not before and amount < 0.8:
			failed = true
		await _shot(String(s.def.id))
		await _frames(20)
	AudioDirector.quit_game(int(failed))
