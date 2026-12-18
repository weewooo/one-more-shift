extends Node3D
## Cosmetic pendulum. No bodies or additional dynamic lights.
var _velocity := Vector3.ZERO

func _ready() -> void:
	add_to_group(&"hanging_fixtures")
	set_physics_process(false)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("252a2c")
	var strip := StandardMaterial3D.new()
	strip.emission_enabled = true
	strip.emission = Color("f7e9cc")
	strip.emission_energy_multiplier = 1.8
	for x in [-1, 1]:
		_part(Vector3(x, -1.65, 0), Vector3(0.028, 3.3, 0.028), steel)
	_part(Vector3(0, -3.32, 0), Vector3(2.6, 0.18, 0.54), steel)
	_part(Vector3(0, -3.43, 0), Vector3(2.45, 0.055, 0.45), strip)

func _part(at: Vector3, size: Vector3, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var node := MeshInstance3D.new()
	node.mesh = box
	node.position = at
	add_child(node)

func blast(origin: Vector3) -> void:
	var offset := global_position - origin
	offset.y = 0
	if offset.length() >= 14:
		return
	var axis := offset.cross(Vector3.DOWN).normalized()
	_velocity += (axis if not axis.is_zero_approx() else Vector3.RIGHT) * 0.8 * (1.0 - offset.length() / 14.0)
	_velocity = _velocity.limit_length(1.0)
	set_physics_process(true)

func _physics_process(dt: float) -> void:
	_velocity -= (rotation * 3.0 + _velocity * 1.15) * dt
	rotation += _velocity * dt
	if rotation.length_squared() + _velocity.length_squared() < 0.00001:
		rotation = Vector3.ZERO
		_velocity = Vector3.ZERO
		set_physics_process(false)
