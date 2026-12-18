extends Node
## A real enemy firearm is available to the active slot only, on deliberate input.
## Set PICKUP_SHOT to a local QA prefix to capture both sides of the exchange.

const Drop := preload("res://game/combat/weapon_drop.gd")
var failures: Array[String] = []

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _take() -> void:
	Input.action_press("weapon_pickup")
	await _wait(2)
	Input.action_release("weapon_pickup")
	await _wait(2)

func _capture(suffix: String) -> void:
	var prefix := OS.get_environment("PICKUP_SHOT")
	if prefix.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_check(image.save_jpg(prefix + "_" + suffix + ".jpg", 0.95) == OK, "could not save pickup image")

func _ready() -> void:
	Loadout.reset(false)
	Loadout.set_optic(&"ar", &"red_dot")
	var arena := (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	var pl := arena.get_node("Player") as Player
	var holder := pl.weapon_holder
	pl.global_position = Vector3(6, 0.1, 18)
	pl.camera_rig.yaw = 0.0
	pl.camera_rig.pitch = deg_to_rad(-38.0)
	var enemy := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	enemy.ai_enabled = false
	arena.add_child(enemy)
	enemy.global_position = Vector3(6, 0, 13)
	await _wait(45)
	enemy.damageable.take_damage(999.0, {"dir": Vector3.FORWARD})
	await _wait(4)
	var gun := enemy._drop as Drop
	if gun == null:
		printerr("PICKUP FAIL missing dropped firearm")
		get_node("/root/AudioDirector").quit_game(1)
		return
	gun.freeze = true
	await _wait(3)
	var before := holder.state()
	var inactive := holder.states[1]
	var aim := pl.global_position + Vector3(0, 0.12, -1.85)
	gun.global_basis = Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, PI / 2.0)
	var offset := gun.global_basis * gun.center
	for point in [aim + Vector3.FORWARD * 4, aim + Vector3.BACK * 4]:
		gun.global_position = point - offset
		await _take()
		_check(holder.state() == before and holder.pickup_candidate() == null, "far or rear pickup accepted")
	gun.global_position = aim - offset
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	wall.add_child(shape)
	add_child(wall)
	wall.global_position = aim.lerp(pl.camera_rig.camera.global_position, 0.5)
	await _wait(3)
	await _take()
	_check(holder.state() == before and holder.pickup_candidate() == null, "weapon taken through cover")
	wall.queue_free()
	await _wait(35)
	_check(holder.state() == before and holder.pickup_candidate() != null, "walking up should offer without replacing")
	await _capture("offer")
	before.mag -= 1
	holder._start_reload()
	await _take()
	await _wait(45)
	_check(holder.states.size() == 2 and holder.views.size() == 2 and holder.states[1] == inactive, "inactive slot changed")
	_check(holder.current_def().id == &"ar" and holder.view.optic == &"red_dot", "wrong weapon or optic")
	_check(holder.state().mag == holder.current_def().mag_size and holder.state().reserve == 0, "pickup ammo")
	_check(not gun.visible and not gun.is_in_group(Drop.GROUP) and holder.pickup_candidate() == null, "drop still offered")
	_check(Loadout.slots() == Loadout.DEFAULT_SLOTS, "saved loadout changed")
	await _capture("equipped")
	holder.state().mag -= 1
	await _take()
	_check(holder.state().mag == holder.current_def().mag_size - 1, "same drop grants ammo twice")
	enemy._dead_t = enemy.config.corpse_time
	await _wait(ceili(enemy.config.corpse_fade * Engine.physics_ticks_per_second) + 4)
	_check(not is_instance_valid(gun), "drop outlived corpse")
	if failures.is_empty():
		print("SMOKE PLAYER PICKUP PASSED")
	for message in failures:
		printerr("PICKUP FAIL ", message)
	get_node("/root/AudioDirector").quit_game(0 if failures.is_empty() else 1)
