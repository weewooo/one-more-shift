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
	await get_tree().physics_frame
	await get_tree().physics_frame
	_probe(Vector3(-5.7, 0.73, 0), true)
	_probe(Vector3(-5.7, 0.47, 0), false)
	_probe(Vector3(-5, 0.73, 0), false)
	_probe(Vector3(5, 0.65, 0), true)
	_probe(Vector3(5, 0.45, 0), false)
	_probe(Vector3(5.975, 0.65, 0), false)
	_probe(Vector3(0, 1.22, 0.17), true)
	_probe(Vector3(0, 1.015, 0.17), false)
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
	print("FENCE HIT ", checks, " rifle casts, 3 capsule sweeps, ", failures, " failures")
	AudioDirector.quit_game(int(failures != 0))

func _probe(point: Vector3, open: bool) -> void:
	for slope: float in [-0.5, 0, 0.5]:
		for side: float in [-1, 1]:
			var dir := Vector3(slope, 0, side).normalized()
			var hit := rifle._cast(point - dir * 2, dir, rifle.defs[0])
			checks += 1
			if hit.is_empty() or hit.collider.is_in_group(&"backstop") != open:
				printerr("Wrong rifle hit at ", point, " from ", dir)
				failures += 1
