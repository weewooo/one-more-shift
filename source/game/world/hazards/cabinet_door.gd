class_name CabinetDoor
extends LashableProp
## Cabinet door held on its hinges (frozen) until the lash or a kick launches it: then it tears off, becomes a free prop
## and emits `yanked` once (FuseCabinet arms itself). Origin = hinge axis; the 0.98 x 1.78 m panel extends along +X.

signal yanked

var torn := false

func _ready() -> void:
	size = Vector3(0.98, 1.78, 0.05)
	super._ready()
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	mass = 18.0

func _build_body() -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = Vector3(0.5, 1.0, 0.0)
	add_child(cs)
	target_radius = 0.6

func aim_point() -> Vector3:
	return to_global(Vector3(0.6, 1.0, 0.0))

func launch(vel: Vector3, info: Dictionary = {}) -> void:
	if not torn:
		torn = true
		top_level = true
		freeze = false
		yanked.emit()
	super.launch(vel, info)
