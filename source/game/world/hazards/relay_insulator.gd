extends StaticBody3D
## Sacrificial porcelain column between the fixed transformer and its overhead bus.
const HEIGHT := 0.74
const BLAST_RANGE := 3.5
const NET_CALLS: Array[StringName] = [&"net_hit"]
var broken := false

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"hanging_fixtures")
	NetProp.bind(self, [&"broken"], func() -> void:
		if broken and visible:
			_break(Vector3.UP))
	var stem := CylinderMesh.new()
	stem.top_radius = 0.11
	stem.bottom_radius = 0.11
	stem.height = HEIGHT
	stem.radial_segments = 14
	stem.material = ChunkMats.get_mat(&"trim")
	_piece(stem, stem.create_convex_shape(), HEIGHT * 0.5)
	var ring := CylinderMesh.new()
	ring.bottom_radius = 0.21
	ring.top_radius = 0.14
	ring.height = 0.07
	ring.radial_segments = 14
	ring.material = ChunkMats.get_mat(&"paint_white")
	var profile := ring.create_convex_shape()
	for i in 6:
		_piece(ring, profile, 0.095 + 0.105 * i)

func _piece(mesh: CylinderMesh, profile: Shape3D, y: float) -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position.y = y
	add_child(visual)
	var shape := CollisionShape3D.new()
	shape.position.y = y
	shape.shape = profile
	add_child(shape)

func blast(origin: Vector3) -> void:
	var center := global_position + Vector3.UP * HEIGHT * 0.5
	if broken or origin.distance_squared_to(center) > BLAST_RANGE * BLAST_RANGE:
		return
	var ray := PhysicsRayQueryParameters3D.create(origin, center, 1, [get_rid()])
	if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		apply_hit(1.0, {"dir": (center - origin).normalized()})

func apply_hit(amount: float, info: Dictionary = {}) -> bool:
	if broken or amount <= 0.0:
		return false
	if NetShare.guest():
		return NetProp.forward(self, amount, info)      # breaks when the host says so
	broken = true
	_break(info.get("dir", Vector3.UP))
	return true

func net_hit(amount: float, packed: Dictionary, who: Node) -> void:
	apply_hit(amount, NetProp.unpack(packed, who))

func _break(dir: Vector3) -> void:
	collision_layer = 0
	hide()
	if is_inside_tree():
		remove_from_group(&"hanging_fixtures")
		var point := global_position + Vector3.UP * HEIGHT * 0.5
		HazardKit.fx(get_tree(), "glass", point, dir, 0.65)
		if not bool(FxQuality.read_setting(&"flash_reduction")):
			HazardKit.fx(get_tree(), "spark", point, Vector3.UP, 0.4)
		Sfx.play_at(self, point, &"glass_break", &"hit_body")
