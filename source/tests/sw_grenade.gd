extends Node3D

const PLAYER := preload("res://game/player/player.tscn")
var failed := false

class Dummy extends Node3D:
	var damageable := Damageable.new()
	var hits := 0
	var last := {}

	func _ready() -> void:
		add_to_group(&"launchable")
		add_to_group(&"enemy")
		damageable.max_health = 250.0
		add_child(damageable)
		damageable.damaged.connect(func(_amount: float, info: Dictionary) -> void:
			hits += 1
			last = info)

	func hear_blast(_pos: Vector3) -> void:
		pass

	func aim_point() -> Vector3:
		return global_position

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("GRENADE FAIL ", message)

func wall(p: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	body.position = p
	add_child(body)

func dummy(pos: Vector3) -> Dummy:
	var d := Dummy.new()
	d.position = pos
	add_child(d)
	return d

func _ready() -> void:
	wall(Vector3(0,-0.5,0), Vector3(100,1,100))
	wall(Vector3(0,2,-4), Vector3(8,4,0.2))
	wall(Vector3(30,2,-2), Vector3(4,4,0.2))
	var p := PLAYER.instantiate() as Player
	add_child(p)
	var grenade := p.grenade
	var near := dummy(Vector3(31,1,0))
	var far := dummy(Vector3(34,1,0))
	var hidden := dummy(Vector3(30,1,-3))
	var barrel := ExplosiveBarrel.new()
	barrel.position = Vector3(30,1,1.5)
	add_child(barrel)
	for i in 8:
		await get_tree().physics_frame
	check(grenade.try_throw() and not grenade.try_throw(), "throw and cooldown")
	var ball := grenade.projectile
	if not is_instance_valid(ball):
		AudioDirector.quit_game(1)
		return
	var initial := ball.global_position
	for i in 12:
		await get_tree().physics_frame
	check(grenade.throw_phase > 0.0 and grenade.throw_phase < 0.48 and ball.remaining == ball.FUSE, "windup")
	check(is_instance_valid(p.weapon_holder.view._throw_model) and p.weapon_holder.view._throw_model.visible, "held model")
	for i in 12:
		await get_tree().physics_frame
	check(ball.global_position.z < initial.z and ball.remaining < ball.FUSE, "forward release")
	check(not p.weapon_holder.view._throw_model.visible, "held model after release")
	var before := ball.remaining
	get_tree().paused = true
	for i in 4:
		await get_tree().process_frame
	check(ball.remaining == before and not grenade.try_throw(), "pause")
	get_tree().paused = false
	for i in 45:
		await get_tree().physics_frame
	check(ball.bounces > 0 and ball.global_position.z > -4, "swept wall collision")
	for i in 155:
		await get_tree().physics_frame
	check(grenade.projectile == null and grenade.cooldown_left > 9.0, "fuse and cooldown")
	check(p.health.damageable.health < p.health.damageable.max_health, "nearby blast did not hurt thrower")
	var tuning := CombatTuning.new()
	tuning.explosion_damage = 145.0
	Explosion.detonate(self, Vector3(30,1,0), ["player_grenade"], tuning, true)
	check(near.hits == 1 and far.hits == 1 and hidden.hits == 0, "cover and chain")
	check(near.damageable.health < far.damageable.health and near.last.get("player_grenade", false), "falloff")
	check(not barrel.damageable.alive, "barrel chain")
	print("GRENADE remaining hp near=", near.damageable.health, " far=", far.damageable.health,
			" cover=", hidden.damageable.health, " thrower=", p.health.damageable.health)
	grenade.tick(12.0)
	check(grenade.try_throw(), "ready again")
	p.reset_traversal()
	check(grenade.projectile == null and not grenade.is_ready(), "room reset")
	grenade.reset()
	check(grenade.try_throw(), "new run")
	p.health.damageable.take_damage(999)
	check(grenade.projectile == null and not grenade.try_throw(), "death")
	if not failed:
		print("SW GRENADE PASSED")
	AudioDirector.quit_game(int(failed))
