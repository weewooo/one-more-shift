extends Node
const Gore := preload("res://game/fx/gore_parts.gd")
const PUMP := preload("res://game/data/weapons/pump.tres")
const SMG := preload("res://game/data/weapons/smg.tres")

func shot(tag: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://docs/reports/GORE")
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_jpg(dir.path_join(tag+".jpg"),0.92)

func _ready() -> void:
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_position = Vector3(-19,1.35,15)
	cam.look_at(Vector3(-15,1,15))
	cam.current = true
	var targets: Array[Rifleman] = []
	for i in 2:
		var e := preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
		e.ai_enabled = false
		e.skin_b = i == 1
		arena.add_child(e)
		e.global_position = Vector3(-15,0.1,14 + i*2)
		e.rotation.y = PI*0.5
		targets.append(e)
	for i in 65:
		await get_tree().physics_frame
	await shot("before")
	await get_tree().physics_frame
	var sk := targets[0].skeleton
	var arm := sk.get_node("HitLeftForeArm/Hitbox") as Hitbox
	var point := (arm.get_child(0) as CollisionShape3D).global_position
	var side := (point - targets[0].aim_point()).normalized()
	var hit := {}
	var blast := {}
	targets[0].damageable.died.connect(func(info): hit.merge(info))
	targets[1].damageable.died.connect(func(info): blast.merge(info))
	targets[0].damageable.health = 1.0
	targets[1].damageable.health = 1.0
	var holder := (arena.get_node("Player") as Player).weapon_holder
	holder._cast(point + side * 0.8, -side, PUMP)
	var tuning := CombatTuning.new()
	tuning.explosion_radius = 1.0
	Explosion.detonate(arena, targets[1].aim_point() - Vector3.RIGHT * 0.05, [], tuning)
	var ok: bool = hit.get("weapon") == PUMP and hit.get("hit_bone") == arm.get_parent().bone_name
	ok = ok and Gore.cuts(hit, 1.0, sk) == [1] and is_equal_approx(blast.get("blast_falloff", 0.0), 0.96)
	ok = ok and Gore.cuts(blast, 0.0, sk).is_empty() and Gore.cuts({"weapon": SMG}, 1.0, sk).is_empty()
	ok = ok and Gore.cuts({"weapon": PUMP, "hit_bone": "mixamorig_Spine2"}, 1.0, sk).is_empty()
	for i in [1, 2, 3, 4, 5]:
		var origin := sk.to_global(sk.get_bone_global_pose(sk.find_bone(EnemyRig.P + Gore.PARTS[i])).origin)
		var weak := {"source": "explosion", "blast_origin": origin}
		ok = ok and Gore.cuts(weak, 0.55, sk) == [i] and Gore.cuts(weak, 0.38, sk).is_empty()
	print("GORE hit=", hit.get("hit_bone"), " falloff=", blast.get("blast_falloff"))
	for i in 18:
		await get_tree().physics_frame
	await shot("impact")
	var n := get_tree().get_node_count_in_group(&"gore_parts")
	if FxQuality.gore() >= 0.95:
		ok = ok and n == 6 and targets[0].trauma.is_severed(&"arm_l") and targets[0].trauma.view.limbs.x < 1.0
	for i in 40:
		await get_tree().physics_frame
	await shot("fall")
	for i in 720:
		await get_tree().physics_frame
	ok = ok and get_tree().get_node_count_in_group(&"gore_parts") in range(1, 15)     # lost limbs stay lying
	print("SMOKE GORE ", "PASSED" if ok else "FAILED", " parts=", n)
	get_node("/root/AudioDirector").quit_game(int(not ok))
