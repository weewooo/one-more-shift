extends Node3D
## Run the real rifle cast against fixtures in isolation. Backstops on both
## sides distinguish a shot through an opening from a miss into empty space.
class Deck extends ChunkBase:
	func _layout() -> void:
		DressD.guard(self, Vector3(-1.5, 0, 0), Vector3(1.5, 0, 0))

class Street extends "res://game/world/chunks/chunk_street.gd":
	func _layout() -> void:
		_guard()

var rifle := WeaponHolder.new()
const Cell := preload("res://game/combat/player_grenade.gd")
var cell := Cell.new()
var hostile := EnemyGrenade.new()
var projectile_checks := 0
var checks := 0
var failures := 0

func _ready() -> void:
	ChunkMats.warm()
	rifle.defs.append(preload("res://game/data/weapons/ar.tres"))
	rifle.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(rifle)
	for side in [-1, 1]:
		var stop := StaticBody3D.new()
		stop.add_to_group(&"backstop")
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(18, 5, 0.1)
		cs.shape = shape
		stop.add_child(cs)
		stop.position.z = side * 4
		add_child(stop)
	var deck := Deck.new()
	deck.build_static()
	deck.position.x = -5
	add_child(deck)
	var street := Street.new()
	street.build_static()
	street.rotation.y = PI / 2
	street.position = Vector3(5, 0, 0) - street.basis * Vector3(-5.27, 0.15, -4.325)
	add_child(street)
	add_child(preload("res://game/world/hazards/hv_fence.tscn").instantiate())
	# Real projectile bodies, masks and shapes. Keep the enemy body outside
	# the fixtures while testing its transform so it cannot block other probes.
	cell.position = Vector3(0, 8, 0)
	add_child(cell)
	cell.set_physics_process(false)
	hostile.freeze = true
	hostile.position = Vector3(0, 9, 0)
	add_child(hostile)
	hostile.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_probe(Vector3(-5.7, 0.73, 0), true)
	_probe(Vector3(-5.7, 0.47, 0), false)
	_probe(Vector3(-5, 0.73, 0), false)
	_probe(Vector3(5, 0.65, 0), true)
	_probe(Vector3(5, 0.45, 0), false)
	_probe(Vector3(5.975, 0.65, 0), false)
	_probe(Vector3(0, 1.22, 0.17), true)
	_probe(Vector3(-0.68, 1.20, 0.17), true)
	_probe(Vector3(0, 1.015, 0.17), false)
	# Repeat the same strand away from the lower left corner of the plate,
	# then verify full projectile clearance in the window directly above.
	_probe(Vector3(-0.2, 1.015, 0.17), false)
	_probe(Vector3(-0.2, 1.22, 0.17), true)
	# Second wire seam clear of the warning plate, plus the gap below it.
	_probe(Vector3(0, 0.665, 0.17), false)
	_probe(Vector3(0, 0.49, 0.17), true, true)
	_probe(Vector3(0.3, 1.22, 0.185), false)
	_probe(Vector3(1.45, 1.22, 0), false)
	var capsule := CapsuleShape3D.new()
	capsule.radius = Locomotion.RADIUS
	capsule.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 25
	for x: float in [-5.7, 0, 5]:
		query.transform = Transform3D(Basis.IDENTITY, Vector3(x, 0.9, 1.5))
		query.motion = Vector3.FORWARD * 3
		if get_world_3d().direct_space_state.cast_motion(query)[0] >= 1.0:
			printerr("Player crossed barrier at ", x)
			failures += 1
	print("FENCE HIT ", checks, " rifle casts, ", projectile_checks, " projectile sweeps, 3 capsule sweeps, ", failures, " failures")
	AudioDirector.quit_game(int(failures != 0))

func _probe(point: Vector3, open: bool, clear_of_plate := false) -> void:
	for slope: float in [-0.5, 0, 0.5]:
		for side: float in [-1, 1]:
			var dir := Vector3(slope, 0, side).normalized()
			for distance: float in [0.75, 2.0]:
				var start := point - dir * distance
				var hit := rifle._cast(start, dir, rifle.defs[0])
				checks += 1
				if hit.is_empty() or hit.collider.is_in_group(&"backstop") != open:
					printerr("Wrong rifle hit at ", point, " from ", dir, " range ", distance)
					failures += 1
				# At x=0 a ray clears the edge of the angled warning plate.
				# The offset window probes the same wires with full body clearance.
				if open and is_zero_approx(point.x) and not clear_of_plate:
					continue
				var motion := dir * (distance + 0.55)
				cell.global_position = start
				var blocked := cell.move_and_collide(motion) != null
				cell.global_position = Vector3(0, 8, 0)
				var contact := KinematicCollision3D.new()
				var enemy_blocked := hostile.test_move(Transform3D(Basis.IDENTITY, start), motion, contact)
				projectile_checks += 2
				if blocked == open or enemy_blocked == open:
					printerr("Projectile mismatch at ", point, " dir ", dir, " range ", distance,
							" open ", open, " player blocked ", blocked, " enemy blocked ", enemy_blocked,
							" enemy travel ", contact.get_travel() if enemy_blocked else motion)
					failures += 1
