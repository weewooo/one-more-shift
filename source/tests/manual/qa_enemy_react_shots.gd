extends Node
## QA capture of enemy aim + reactions from a fixed side observer (silent: --audio-driver Dummy).
## .\tools\bg.ps1 res://tests/manual/qa_enemy_react_shots.tscn --audio-driver Dummy -- --out=<dir>

var arena: EnemyArena
var player: Player
var out := "user://qa_enemy_react"
var cam: Camera3D

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join("enemy_%s.png" % n))
	print("QA SHOT ", n)

func _spawn(variant: StringName, pos: Vector3, ai := true) -> Rifleman:
	var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	e.variant = variant
	e.ai_enabled = ai
	arena.add_child(e)
	e.global_position = pos
	e.rotation.y = PI * 0.5
	return e

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	arena = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	await _wait(60)
	player = arena.get_node("Player") as Player
	player.global_position = Vector3(-21, 0.1, 15)
	(player.get_node("Damageable") as Damageable).max_health = 100000.0
	(player.get_node("Damageable") as Damageable).reset()
	cam = Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	var e := _spawn(&"rifleman", Vector3(-12, 0, 15))
	await _wait(200)
	cam.global_position = e.global_position + Vector3(-1.5, 1.6, 4.5)
	cam.look_at(e.global_position + Vector3(-1.5, 1.2, 0))
	cam.make_current()
	for i in 600:
		await get_tree().physics_frame
		if e._burst_left > 0:
			break
	cam.global_position = e.global_position + Vector3(-1.5, 1.6, 4.5)
	cam.look_at(e.global_position + Vector3(-1.5, 1.2, 0))
	await _shot("aim_side")
	cam.global_position = e.global_position + Vector3(-4.0, 1.7, 1.2)
	cam.look_at(e.global_position + Vector3(0, 1.3, 0))
	await _shot("aim_front")
	# stagger
	for hb in e.hitboxes:
		if String(hb.get_parent().name).contains("Spine"):
			hb.apply_hit(50.0, {"dir": Vector3(1, 0, 0), "point": hb.global_position})
			break
	await _wait(18)
	cam.global_position = e.global_position + Vector3(-1.0, 1.6, 4.0)
	cam.look_at(e.global_position + Vector3(0, 1.1, 0))
	await _shot("stumble")
	await _wait(420)
	for hb in e.hitboxes:
		if String(hb.get_parent().name).contains("Leg"):
			hb.apply_hit(35.0, {"dir": Vector3(1, 0, 0), "point": hb.global_position})
			break
	await _wait(40)
	cam.global_position = e.global_position + Vector3(-1.0, 1.6, 4.0)
	cam.look_at(e.global_position + Vector3(0, 1.0, 0))
	await _shot("knee")
	e.queue_free()
	var m := _spawn(&"marksman", Vector3(-4, 0, 15))
	for i in 900:
		await get_tree().physics_frame
		if m._tele_t > 0.0 and m._tele_t < m._tele_len * 0.4:
			break
	cam.global_position = m.global_position + Vector3(-3.0, 2.2, 6.0)
	cam.look_at(m.global_position + Vector3(-6.0, 1.3, 0))
	await _shot("marksman_laser")
	for hb in m.hitboxes:
		if hb.zone == WeaponDef.Zone.HEAD:
			hb.apply_hit(999.0, {"dir": Vector3(1, 0, 0), "point": hb.global_position})
			break
	await _wait(150)
	var dp: Vector3 = m._drop.global_position if is_instance_valid(m._drop) else m.global_position
	print("drop at ", dp, " corpse ", m.global_position)
	cam.global_position = dp + Vector3(-1.2, 1.4, 2.0)
	cam.look_at(dp)
	await _shot("weapon_drop")
	get_tree().quit()
