class_name FuseCabinet
extends ElectricHazard
## Exposed fuse cabinet (environment:electric). 1.0 x 1.95 x 0.45 m, open face toward +Z.
## door_mode OPEN: door hangs open, always live. CLOSED: door shut and the cabinet is dead until the player lashes the
## door off (CabinetDoor is a LashableProp): the yank tears it from the hinges, exposes the breakers and arms the hazard.
## The torn door is a normal lashable/kickable prop afterwards.

enum DoorMode { OPEN, CLOSED }
const MODEL := "res://assets/models/hazards/fuse_cabinet.glb"

@export var door_mode := DoorMode.OPEN
@export var door_open_deg := -115.0

var door: Node3D          ## the Door mesh (OPEN) or the CabinetDoor body (CLOSED / torn off)

func _init() -> void:
	hazard_type = "electric"
	model_path = MODEL
	arc_points = [Vector3(0.06, 0.48, 0.425), Vector3(-0.2, 1.45, 0.05), Vector3(0.2, 0.75, 0.05), Vector3(-0.26, 0.38, 0.1)]
	collision_boxes = [AABB(Vector3(0, 1.0, 0), Vector3(1.0, 1.95, 0.45))]
	kill_zone_size = Vector3(1.1, 1.75, 0.6)
	kill_zone_offset = Vector3(0, 1.0, 0.45)
	feedback_radius = 2.0

func _build() -> void:
	super._build()
	if model == null:
		return
	var mesh := model.find_child("Door", true, false) as MeshInstance3D
	if mesh == null:
		return
	if door_mode == DoorMode.OPEN:
		mesh.rotation.y = deg_to_rad(door_open_deg)
		door = mesh
		return
	var body := CabinetDoor.new()
	body.name = "CabinetDoor"
	add_child(body)
	body.transform = mesh.transform
	mesh.get_parent().remove_child(mesh)
	mesh.transform = Transform3D.IDENTITY
	body.add_child(mesh)
	body.add_collision_exception_with(self)
	body.yanked.connect(_on_door_yanked)
	door = body
	active = false

func _on_door_yanked() -> void:
	HazardKit.sfx(self, global_position + Vector3(0, 1.0, 0.3), "hazard_door_rip", 0.0)
	HazardKit.fx(get_tree(), "spark", to_global(Vector3(-0.5, 1.0, 0.25)), global_basis.z, 0.8)
	active = true
	_next_arc = 0.05
