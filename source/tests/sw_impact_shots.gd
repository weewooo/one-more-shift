extends Node
## Fixed camera in EnemyArena, real weapon rays. Run via tools/bg.ps1 with --fixed-fps 60 --resolution 2560x1440 '--' before (or after).
const GUNS := [preload("res://game/data/weapons/smg.tres"), preload("res://game/data/weapons/revolver.tres"), preload("res://game/data/weapons/sniper.tres")]
const PUMP := preload("res://game/data/weapons/pump.tres")
var ok := true

func _ready() -> void:
	seed(72)
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	arena.spawn_on_start = false
	arena.build_hazards = false
	add_child(arena)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 34.0
	cam.global_position = Vector3(-19.5, 1.55, 15)
	cam.look_at(Vector3(-15, 1, 15))
	cam.current = true
	var targets: Array[Rifleman] = []
	for i in 3:
		var e := preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
		e.ai_enabled = false
		e.skin_b = i == 1
		arena.add_child(e)
		e.global_position = Vector3(-15, 0.1, 13.45 + 1.55 * i)
		e.rotation.y = PI * 0.5
		targets.append(e)
	for tick in 65:
		await get_tree().physics_frame
	var holder := (arena.get_node("Player") as Player).weapon_holder
	for stage in ["hit", "kill"]:
		seed(7)
		for i in targets.size():
			var e := targets[i]
			e.damageable.health = 1000.0 if stage == "hit" else 1.0
			var gun: WeaponDef = PUMP if stage == "kill" and i == 1 else GUNS[i]
			var bone := "HitLeftForeArm" if gun == PUMP else "HitSpine2"
			var hb := e.skeleton.get_node(bone + "/Hitbox") as Hitbox
			var point := (hb.get_child(0) as CollisionShape3D).global_position
			var dir := (e.aim_point() - point).normalized() if gun == PUMP else Vector3.RIGHT
			var hit := holder._cast(point - dir * 0.8, dir, gun)
			var col := hit.get("collider") as Hitbox
			ok = ok and col != null and col.damageable == e.damageable and e.damageable.alive == (stage == "hit")
			print("IMPACT ", stage, " ", gun.id, " ", col.get_parent().name if col else "miss")
		for tick in 14:
			await get_tree().physics_frame
		await _capture(stage)
		for tick in 76:
			await get_tree().physics_frame
	print("IMPACT arena ", "PASS" if ok else "FAIL")
	get_node("/root/AudioDirector").quit_game(int(not ok))

func _capture(stage: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://docs/reports/SWARM/impact")
	DirAccess.make_dir_recursive_absolute(dir)
	var tag := "before" if OS.get_cmdline_user_args().has("before") else "after"
	var file := dir.path_join(tag + "_" + stage + ".jpg")
	if frame.get_size() != Vector2i(2560, 1440) or frame.save_jpg(file, 0.95) != OK:
		ok = false
	print("IMPACT ", frame.get_size(), " ", file, " bursts=", FxDirector.impacts.counts.blood, " decals=", FxDirector.decals.placed)
