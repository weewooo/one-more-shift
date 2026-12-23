class_name RipProp
extends LashableProp
## The torn-off part as an ordinary loose prop: it can be hooked again, kicked and thrown into enemies. Removes itself.

const LIFE := 25.0
const MAX_LOOSE := 8
static var _loose: Array[RipProp] = []

const BRAKE := 0.3          ## share of the speed left when it reaches the spot in front of the player
var brake_in := 0.0         ## s until it drops, 0 = never
var _box := Vector3.ONE
var _kg := 10.0
var _looks: Array[MeshInstance3D] = []

func setup(part: RipPart) -> void:
	_box = part.box
	_kg = part.weight
	surface = part.surface
	size = part.box
	respawn_time = 0.0
	name = "Loose" + String(part.kind).capitalize()
	for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		copy.material_override = mesh.material_override
		copy.transform = Transform3D(Basis.IDENTITY, -part.box_centre) * (part.global_transform.affine_inverse() * mesh.global_transform)
		_looks.append(copy)

func _build_body() -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = _box
	cs.shape = shape
	add_child(cs)
	for mesh in _looks:
		add_child(mesh)
	target_radius = maxf(0.3, minf(_box.x, _box.y) * 0.6)
	_half = _box * 0.5

func _ready() -> void:
	super._ready()
	mass = _kg
	var grip := PhysicsMaterial.new()
	grip.friction = 1.0
	physics_material_override = grip
	add_to_group(StringName("surface_" + String(surface)))
	_loose = _loose.filter(func(p: Variant) -> bool: return is_instance_valid(p))
	_loose.append(self)
	if _loose.size() > MAX_LOOSE:
		_loose.pop_front().queue_free()
	get_tree().create_timer(LIFE, false, true).timeout.connect(queue_free)

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if brake_in > 0.0:
		brake_in -= dt * local_time.scale
		if brake_in <= 0.0:
			linear_velocity = Vector3(linear_velocity.x * BRAKE, linear_velocity.y, linear_velocity.z * BRAKE)

func launch(vel: Vector3, info: Dictionary = {}) -> void:
	if info.get("source") != "rip":
		brake_in = 0.0      # a kick or a second hook owns the flight from here
	super.launch(vel, info)

func _exit_tree() -> void:
	_loose.erase(self)
