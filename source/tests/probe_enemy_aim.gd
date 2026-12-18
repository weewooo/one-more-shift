extends Node
## Probe (headless): logs, while an AI rifleman engages a standing player, the body facing error, the weapon barrel
## error (muzzle axis vs direction to the player) at every shot, and the speed when hit reactions play.
## godot --headless --path . res://tests/probe_enemy_aim.tscn

var arena: EnemyArena
var player: Player

func _ready() -> void:
	arena = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	for i in 60:
		await get_tree().physics_frame
	player = arena.get_node("Player") as Player
	player.global_position = Vector3(-21, 0.1, 15)
	(player.get_node("Damageable") as Damageable).max_health = 100000.0
	(player.get_node("Damageable") as Damageable).reset()
	for variant in [&"rifleman", &"shotgunner", &"flanker", &"heavy"]:
		var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
		e.variant = variant
		arena.add_child(e)
		e.global_position = Vector3(-6, 0, 12)
		e.rotation.y = PI * 0.5
		var body_err: Array = []
		var gun_err: Array = []
		e.shot.connect(func(en, from, _to):
			var to_p: Vector3 = player.global_position + Vector3(0, 1.2, 0) - en.muzzle()
			var fwd: Vector3 = -en.global_basis.z
			body_err.append(rad_to_deg(Vector2(fwd.x, fwd.z).angle_to(Vector2(to_p.x, to_p.z))))
			var barrel: Vector3 = -en._gear.global_basis.z
			var aim: Vector3 = player.global_position + Vector3(0, 1.0, 0).lerp(Vector3(0, 1.55, 0), 0.3) - en._gear.global_position
			gun_err.append(rad_to_deg(barrel.angle_to(aim.normalized()))))
		for i in 1200:
			await get_tree().physics_frame
		var mb := 0.0
		var mg := 0.0
		for v in body_err: mb = maxf(mb, absf(v))
		for v in gun_err: mg = maxf(mg, absf(v))
		var avg_g := 0.0
		for v in gun_err: avg_g += absf(v)
		print("PROBE %s shots %d max body err %.1f  max gun err %.1f avg gun err %.1f state %s" % [variant, body_err.size(), mb, mg, avg_g / maxf(gun_err.size(), 1), e.state_name()])
		e.queue_free()
		for i in 5:
			await get_tree().physics_frame
	AudioDirector.quit_game(0)
