extends RefCounted
## Bought doors. One body per passage with a full-size box collider and one merged mesh, freed on purchase.
## Local frame: origin at the passage centre on the floor, x across, +Z towards zones[0].

const Plan := preload("res://game/world/zmap/zmap_data.gd")

static func build(m: ZombieMap, id: StringName) -> StaticBody3D:
	var d: Array = Plan.DOORS[id]
	var body := StaticBody3D.new()
	body.name = "Door_" + id
	body.collision_layer = 1
	body.position = Plan.door_pos(id)
	body.rotation.y = Plan.wall_yaw(d[2])
	body.add_to_group(&"surface_wood" if d[5] == &"debris" else &"surface_metal")
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(Plan.DOOR_W, Plan.DOOR_H, 0.9)
	cs.shape = shape
	cs.position.y = Plan.DOOR_H * 0.5
	body.add_child(cs)
	var draw: Callable = {&"debris": _debris, &"shutter": _shutter, &"gate": _gate}[d[5]]
	var mesh := m.detached_mesh(draw.bind(m, hash(id)))
	body.add_child(mesh)
	body.set_meta(BulletRay.PICTURE, mesh.get_meta(BulletRay.PICTURE))
	return body

static func _debris(m: ZombieMap, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	# Backing boards close the view, the heap in front gives it a silhouette from both sides.
	for i in 7:
		m.vboxc(Vector3(-1.5 + i * 0.5, 1.62, 0), Vector3(0.47, 3.2, 0.07), &"wood", Basis(Vector3.BACK, rng.randf_range(-0.02, 0.02)))
	for s: float in [-1.0, 1.0]:
		for i in 4:
			var y := 0.55 + i * 0.72
			m.vboxc(Vector3(rng.randf_range(-0.1, 0.1), y, s * 0.066), Vector3(3.3, 0.24, 0.06), &"wood" if i % 2 else &"packing_board", Basis(Vector3.BACK, rng.randf_range(-0.24, 0.24)))
		var x := -1.35
		while x < 1.4:
			var size := Vector3(rng.randf_range(0.5, 0.8), rng.randf_range(0.35, 0.95), 0.3)
			var mat: StringName = [&"packing_board", &"concrete", &"steel", &"paint_blue", &"wood"][rng.randi() % 5]
			m.vbox(Vector3(x + size.x * 0.4, 0, s * 0.29), size, mat, rng.randf_range(-0.12, 0.12))
			x += size.x * 0.95
		m.vbar(Vector3(-1.55, 0.1, s * 0.42), Vector3(1.2, 2.7, s * 0.2), 0.13, &"steel_light")
		m.vbar(Vector3(1.55, 0.1, s * 0.42), Vector3(-0.7, 2.2, s * 0.24), 0.1, &"steel")

static func _shutter(m: ZombieMap, _seed: int) -> void:
	m.vboxc(Vector3(0, 1.62, 0), Vector3(3.46, 3.2, 0.08), &"corrugated")
	for i in 16:
		for s: float in [-1.0, 1.0]:
			m.vboxc(Vector3(0, 0.26 + i * 0.19, s * 0.055), Vector3(3.4, 0.13, 0.05), &"steel_light")
	for s: float in [-1.0, 1.0]:
		m.vboxc(Vector3(0, 0.1, s * 0.07), Vector3(3.46, 0.2, 0.12), &"trim")
		m.vboxc(Vector3(0, 1.1, s * 0.11), Vector3(0.7, 0.1, 0.07), &"steel_light")
		for x: float in [-1.66, 1.66]:
			m.vboxc(Vector3(x, 1.62, s * 0.08), Vector3(0.14, 3.2, 0.2), &"steel_light")

static func _gate(m: ZombieMap, _seed: int) -> void:
	# See-through on purpose: the yard behind it is the advert.
	for y: float in [0.12, 1.5, 3.05]:
		m.vboxc(Vector3(0, y, 0), Vector3(3.44, 0.12, 0.1), &"steel_light")
	for i in 15:
		m.vboxc(Vector3(-1.61 + i * 0.23, 1.6, 0), Vector3(0.045, 3.0, 0.045), &"steel")
	for e: float in [-1.0, 1.0]:
		m.vbar(Vector3(0.05 * e, 0.15, 0), Vector3(1.66 * e, 1.45, 0), 0.06, &"steel_light")
		m.vboxc(Vector3(1.68 * e, 1.6, 0), Vector3(0.12, 3.15, 0.14), &"trim")
	for s: float in [-1.0, 1.0]:
		m.vboxc(Vector3(0, 1.62, s * 0.08), Vector3(1.0, 0.5, 0.05), &"paint_ochre")
		m.vboxc(Vector3(0, 1.62, s * 0.112), Vector3(0.86, 0.09, 0.02), &"cable")
		m.vboxc(Vector3(0.1, 1.2, s * 0.09), Vector3(0.24, 0.3, 0.12), &"rust")
