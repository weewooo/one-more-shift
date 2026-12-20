class_name HvFence
extends ElectricHazard
## High-voltage fence segment (environment:live_wire): 3.0 m along X, 2.45 m tall, six live wires on the +Z face.
## Segments can be placed end to end (post spacing 2.9 m). Telegraph: hum, blinking blue status lamp, sparks along wires.

const MODEL := "res://assets/models/hazards/hv_fence.glb"
const WIRES := [0.35, 0.7, 1.05, 1.4, 1.75, 2.1]

# The live wires sag between posts. Reuse their exact static geometry, including
# the angled warning plate, while keeping the electrical kill zone independent.
static var _fence_shape: ConcavePolygonShape3D

func _build() -> void:
	super()
	var body := model.find_child("Body", true, false) as MeshInstance3D if model else null
	if body == null or body.mesh == null:
		push_error("Missing HV fence body. Using a solid safety barrier.")
		add_box_shape(Vector3(3.0, 2.45, 0.24), Vector3(0, 1.225, 0.06))
		return
	if _fence_shape == null:
		_fence_shape = body.mesh.create_trimesh_shape()
		_fence_shape.backface_collision = true
	var shape := CollisionShape3D.new()
	shape.shape = _fence_shape
	shape.transform = model.transform * body.transform
	add_child(shape)

func _init() -> void:
	hazard_type = "live_wire"
	model_path = MODEL
	arc_interval = Vector2(0.6, 1.8)
	hum_db = -12.0
	kill_zone_size = Vector3(2.8, 1.95, 0.5)
	kill_zone_offset = Vector3(0, 1.25, 0.25)
	feedback_radius = 1.5
	arc_points = []
	for z in WIRES:
		for x in [-1.38, -0.7, 0.0, 0.7, 1.38]:
			arc_points.append(Vector3(x, z, 0.17))
