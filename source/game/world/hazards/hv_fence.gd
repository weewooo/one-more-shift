class_name HvFence
extends ElectricHazard
## High-voltage fence segment (environment:live_wire): 3.0 m along X, 2.45 m tall, six live wires on the +Z face.
## Segments can be placed end to end (post spacing 2.9 m). Telegraph: hum, blinking blue status lamp, sparks along wires.

const MODEL := "res://assets/models/hazards/hv_fence.glb"
const WIRES := [0.35, 0.7, 1.05, 1.4, 1.75, 2.1]

# The live wires sag between posts. Preserve their exact static geometry and
# separate the thin warning plate from the concave mesh for projectile sweeps.
static var _fence_shape: ConcavePolygonShape3D
const PLATE := Vector3(0.3, 1.22, 0.185)
const ANGLE := -4.0
const RIM := Vector3(0.434, 0.314, 0.006)

static func _wire_mesh(mesh: Mesh) -> ConcavePolygonShape3D:
	# Only the plate occupies the 182–188 mm band within its local bounds.
	# Wire vertices stop at 175 mm here. Keep the original triangle winding.
	var panel := AABB(Vector3(0.079, 1.055, 0.181), Vector3(0.442, 0.33, 0.008))
	var all := mesh.get_faces()
	var faces := PackedVector3Array()
	for i in range(0, all.size(), 3):
		if panel.has_point(all[i]) and panel.has_point(all[i + 1]) and panel.has_point(all[i + 2]):
			continue
		faces.append(all[i])
		faces.append(all[i + 1])
		faces.append(all[i + 2])
	var result := ConcavePolygonShape3D.new()
	result.set_faces(faces)
	result.backface_collision = true
	return result

static var _lock := Mutex.new()
static var _physics_ready := false

## Jolt builds its triangle acceleration structure only when the shape first
## enters a world. A direct room start skips the loading screen's rehearsal.
## Do this once, before streaming, with no contacts or gameplay callbacks.
static func prepare_collision(host: Node3D) -> void:
	if _physics_ready:
		return
	warm()
	if _fence_shape == null:
		return
	var probe := StaticBody3D.new()
	probe.collision_layer = 0
	probe.collision_mask = 0
	var wire := CollisionShape3D.new()
	wire.shape = _fence_shape
	probe.add_child(wire)
	host.add_child(probe)
	probe.free()
	_physics_ready = true

## Reading the triangles back and sorting them takes up to 230 ms. The thread that builds a room with a fence calls this first.
static func warm(mesh: Mesh = null) -> void:
	_lock.lock()
	var known := _fence_shape != null
	_lock.unlock()
	if known:
		return
	var model_: Node = null
	if mesh == null and ResourceLoader.exists(MODEL):
		model_ = (load(MODEL) as PackedScene).instantiate()
		var body := model_.find_child("Body", true, false) as MeshInstance3D
		mesh = body.mesh if body != null else null
	var shape: ConcavePolygonShape3D = _wire_mesh(mesh) if mesh != null else null      # not under the lock: the engine may wait for the main thread here
	if model_ != null:
		model_.free()
	_lock.lock()
	if _fence_shape == null:
		_fence_shape = shape
	_lock.unlock()

func _plate(frame: Transform3D) -> void:
	# The old corner at x=0.08005 grazed an 80 mm half-width grenade by
	# less than a motion margin, masking the wire behind it. A visible
	# 7 mm folded steel border and one convex box give a definite contact.
	var plate := frame * Transform3D(Basis(Vector3.BACK, deg_to_rad(ANGLE)), PLATE)
	var lip := MeshInstance3D.new()
	lip.name = "WarningPlateRim"
	var profile := preload("res://game/world/hazards/trap_profiles.gd").new()
	profile.plate(Vector3.ZERO, RIM, &"steel_dark", 0.004)
	lip.mesh = profile.mesh()
	lip.set_surface_override_material(0, HazardMats.get_mat(&"steel_dark"))
	lip.transform = plate.translated_local(Vector3.FORWARD * 0.005)
	add_child(lip)
	var box := add_box_shape(Vector3(RIM.x, RIM.y, 0.011), plate.origin - plate.basis.z * 0.0025, plate.basis)
	box.name = "WarningPlateCollision"

func _build() -> void:
	super()
	var body := model.find_child("Body", true, false) as MeshInstance3D if model else null
	if body == null or body.mesh == null:
		push_error("Missing HV fence body. Using a solid safety barrier.")
		add_box_shape(Vector3(3.0, 2.45, 0.24), Vector3(0, 1.225, 0.06))
		return
	if _fence_shape == null:
		warm(body.mesh)
	var shape := CollisionShape3D.new()
	shape.shape = _fence_shape
	shape.transform = model.transform * body.transform
	add_child(shape)
	_physics_ready = is_inside_tree()
	_plate(shape.transform)
	# At the sag minimum two shallow wire segments share an edge. A box
	# swept squarely into this seam can miss both triangles. Bridge it with
	# a convex core inside the 10 mm wire, leaving the openings unchanged.
	for height: float in WIRES:
		add_box_shape(Vector3(0.18, 0.005, 0.005), Vector3(0, height - 0.035, 0.17))

func _init() -> void:
	hazard_type = "live_wire"
	model_path = MODEL
	repaint = {&"galv": &"iron", &"steel": &"iron"}   # live wires must stand out against pale walls and sky
	arc_interval = Vector2(0.6, 1.8)
	hum_db = -12.0
	kill_zone_size = Vector3(2.8, 1.95, 0.5)
	kill_zone_offset = Vector3(0, 1.25, 0.25)
	feedback_radius = 1.5
	arc_points = []
	for z in WIRES:
		for x in [-1.38, -0.7, 0.0, 0.7, 1.38]:
			arc_points.append(Vector3(x, z, 0.17))
