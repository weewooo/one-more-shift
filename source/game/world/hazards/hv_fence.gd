class_name HvFence
extends ElectricHazard
## High-voltage fence segment (environment:live_wire): 3.0 m along X, 2.45 m tall, six live wires on the +Z face.
## Segments can be placed end to end (post spacing 2.9 m). Telegraph: hum, blinking blue status lamp, sparks along wires.

const MODEL := "res://assets/models/hazards/hv_fence.glb"
const WIRES := [0.35, 0.7, 1.05, 1.4, 1.75, 2.1]

func _init() -> void:
	hazard_type = "live_wire"
	model_path = MODEL
	arc_interval = Vector2(0.6, 1.8)
	hum_db = -12.0
	collision_boxes = [AABB(Vector3(0, 1.25, 0.17), Vector3(2.9, 1.95, 0.12)),
			AABB(Vector3(-1.45, 1.22, 0), Vector3(0.14, 2.45, 0.16)), AABB(Vector3(1.45, 1.22, 0), Vector3(0.14, 2.45, 0.16))]
	kill_zone_size = Vector3(2.8, 1.95, 0.5)
	kill_zone_offset = Vector3(0, 1.25, 0.25)
	feedback_radius = 1.5
	arc_points = []
	for z in WIRES:
		for x in [-1.38, -0.7, 0.0, 0.7, 1.38]:
			arc_points.append(Vector3(x, z, 0.17))
