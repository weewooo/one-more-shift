extends Node
## QA GUI capture of the enemy roles (silent: run with --audio-driver Dummy).
## .\tools\bg.ps1 res://tests/manual/qa_enemy_shots.tscn --audio-driver Dummy  ->  docs/reports/qa-shots/enemy_*.png

var arena: EnemyArena
var player: Player

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://docs/reports/qa-shots/enemy_%s.png" % n))
	print("QA SHOT ", n, " ", img.get_size())

func _aim_at(p: Vector3) -> void:
	var rig := player.camera_rig
	var cam_pos := player.global_position + Vector3(0.0, player.locomotion.eye_height, 0.0)
	var d := (p - cam_pos).normalized()
	rig.yaw = atan2(-d.x, -d.z)
	rig.pitch = asin(clampf(d.y, -0.999, 0.999))
	await get_tree().process_frame
	await get_tree().process_frame

func _spawn(variant: StringName, pos: Vector3, skin_b := false) -> Rifleman:
	var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	e.variant = variant
	e.skin_b = skin_b
	e.ai_enabled = false
	arena.add_child(e)
	e.global_position = pos
	e.rotation.y = PI * 0.5
	return e

func _ready() -> void:
	arena = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	await _wait(60)
	player = arena.get_node("Player") as Player
	player.global_position = Vector3(-21, 0.1, 15)
	player.reset_physics_interpolation()
	var row: Array[Rifleman] = []
	var z := 10.4
	for spec in [[&"rifleman", false], [&"rifleman", true], [&"flanker", false], [&"shotgunner", false], [&"rusher", false], [&"heavy", false]]:
		row.append(_spawn(spec[0], Vector3(-15, 0, z), spec[1]))
		z += 1.8
	await _wait(60)
	await _aim_at(Vector3(-15, 1.0, 15.5))
	await _shot("roles")
	# helmet knocked off + arm hit reaction on the heavy, rusher stabbing wind-up pose
	var heavy := row[5]
	for hb in heavy.hitboxes:
		if hb.zone == WeaponDef.Zone.HEAD:
			hb.apply_hit(40.0, {"dir": Vector3(-1, 0, 0), "point": hb.global_position})
	for hb in row[3].hitboxes:
		if String(hb.get_parent().name) == "HitRightArm":
			hb.apply_hit(14.0, {"dir": Vector3(-1, 0, 0.3), "point": hb.global_position})
	row[4].look.stab(0.5)
	row[0].look.surprise(1.0)
	await _wait(8)
	player.global_position = Vector3(-18.5, 0.1, 13.5)
	player.reset_physics_interpolation()
	await _wait(3)
	await _aim_at(Vector3(-15, 1.3, 17.0))
	await _shot("reactions")
	get_tree().quit()
