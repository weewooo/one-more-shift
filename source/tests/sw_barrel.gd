extends Node3D
const U := preload("res://tests/combat_util.gd")
var errors := 0

func _expect(condition: bool, why: String) -> void:
	if not condition:
		errors += 1
		printerr("SW-BARREL FAIL ", why)

func _drum(x: float) -> ExplosiveBarrel:
	var b := ExplosiveBarrel.new()
	b.position = Vector3(x, 0.48, 0)
	add_child(b)
	return b

func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var base := BoxShape3D.new()
	base.size = Vector3(80, 1, 25)
	shape.shape = base
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	add_child(floor_body)
	var drum := _drum(0)
	var other := _drum(12)
	var shot := _drum(24)
	var drop := _drum(-12)
	var enemy := Rifleman.new()
	enemy.position = Vector3(0, 0.01, 2.8)
	enemy.ai_enabled = false
	add_child(enemy)
	var prop := LashableProp.new()
	prop.position = Vector3(12, 0.6, 2.8)
	add_child(prop)
	await U.wait(self, 60)
	var pl := CharacterBody3D.new()
	add_child(pl)
	pl.add_to_group(&"player")
	drum._on_contact(pl, Vector3.BACK, 31.0, Vector3.FORWARD * 31)
	drum._on_contact(floor_body, Vector3.UP, 0.4, Vector3.DOWN * 0.4)
	drum.linear_velocity = Vector3.RIGHT * 0.25
	await U.wait(self, 30)
	_expect(drum.visible and drum.damageable.alive, "spawn, bump or player contact detonated")
	pl.free()
	shot.apply_hit(20, {"player_shot": true})
	_expect(shot.visible and shot.damageable.health == 10, "player shot bypassed HP")
	shot.apply_hit(1, {"source": "enemy"})
	_expect(not shot.visible and not shot.damageable.alive, "enemy ray was delayed")
	drop.global_position = Vector3(-12, 4.5, 0)
	drop.linear_velocity = Vector3.DOWN * 0.1
	Launch.launch(enemy, Vector3(0, 0.35, -16), {"tags": ["lash", "kick"]})
	Launch.launch(prop, Vector3(0, 1, -17), {"tags": ["kick"]})
	await U.wait(self, 100)
	_expect(not drop.visible, "hard fall onto ground")
	_expect(not drum.visible, "thrown enemy")
	_expect(not other.visible, "thrown prop")
	print("SW-BARREL ", "PASS" if errors == 0 else "FAIL", " errors=", errors)
	AudioDirector.quit_game(0 if errors == 0 else 1)
