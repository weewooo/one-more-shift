class_name SwingingFixture
extends Node3D
## Hanging chain or pendulum lamp. Swings when an explosion goes off nearby (Explosion calls `blast` on the group
## "hanging_fixtures"). Costs nothing while at rest (physics process off). The lamp's light is a child, so it follows.
enum Kind { CHAIN, LAMP }

@export var kind := Kind.CHAIN
@export var length := 3.0
var _velocity := Vector3.ZERO

func _ready() -> void:
	add_to_group(&"hanging_fixtures")
	set_physics_process(false)
	_share()
	var steel := _steel
	if kind == Kind.CHAIN:
		var links := int(length / 0.16)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var link := BoxMesh.new()
		link.size = Vector3(0.05, 0.2, 0.025)
		link.material = steel
		mm.mesh = link
		mm.instance_count = links
		for i in links:
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI * 0.5 * (i % 2)), Vector3(0, -0.1 - i * 0.16, 0)))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		if ChunkBase.tracing:
			node.set_meta(&"boxes", range(links).map(func(i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, PI * 0.5 * (i % 2)), Vector3(0, -0.1 - i * 0.16, 0))))
		add_child(node)
		_part(Vector3(0, -length - 0.1, 0), Vector3(0.22, 0.2, 0.22), steel)   # load block
	else:
		_part(Vector3(0, -length * 0.5, 0), Vector3(0.025, length, 0.025), steel)
		var cone := MeshInstance3D.new()
		cone.mesh = _shade
		cone.position.y = -length - 0.12
		add_child(cone)
		_part(Vector3(0, -length - 0.3, 0), Vector3(0.2, 0.06, 0.2), _bulb)
		var light := OmniLight3D.new()
		light.light_color = Color("ffd9a0")
		light.light_energy = 1.4
		light.omni_range = 7.0
		light.shadow_enabled = false
		light.position.y = -length - 0.5
		add_child(light)

func _part(at: Vector3, size: Vector3, material: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _block
	node.material_override = material
	node.position = at
	node.scale = size
	add_child(node)

static var _steel: StandardMaterial3D
static var _bulb: StandardMaterial3D
static var _shade: CylinderMesh
static var _block: BoxMesh

## One mesh and one material for all fixtures: what is equal is drawn together, a hall has up to fifteen of these parts in view.
static func _share() -> void:
	if _block != null:
		return
	_steel = StandardMaterial3D.new()
	_steel.albedo_color = Color("2b3033")
	_steel.metallic = 0.7
	_steel.roughness = 0.5
	_bulb = StandardMaterial3D.new()
	_bulb.emission_enabled = true
	_bulb.emission = Color("ffe2b0")
	_bulb.emission_energy_multiplier = 2.5
	_shade = CylinderMesh.new()
	_shade.top_radius = 0.08
	_shade.bottom_radius = 0.38
	_shade.height = 0.3
	_shade.material = _steel
	_block = BoxMesh.new()

func blast(origin: Vector3) -> void:
	var offset := global_position - origin
	offset.y = 0
	if offset.length() >= 16.0:
		return
	var axis := offset.cross(Vector3.DOWN).normalized()
	_velocity += (axis if not axis.is_zero_approx() else Vector3.RIGHT) * 1.1 * (1.0 - offset.length() / 16.0) / sqrt(length * 0.5 + 0.5)
	_velocity = _velocity.limit_length(1.2)
	set_physics_process(true)

func _physics_process(dt: float) -> void:
	_velocity -= (rotation * (9.8 / length) + _velocity * 0.45) * dt
	rotation += _velocity * dt
	if rotation.length_squared() + _velocity.length_squared() < 0.00002:
		rotation = Vector3.ZERO
		_velocity = Vector3.ZERO
		set_physics_process(false)
