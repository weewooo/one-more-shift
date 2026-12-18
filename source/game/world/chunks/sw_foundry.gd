extends RefCounted
## Physical envelopes are independent of GLB import so a new checkout has the same routes.
const DIR := "res://assets/models/sw_foundry/"

static func mount(c: ChunkBase, id: StringName, p: Vector3, yaw := 0.0) -> bool:
	var path := DIR + String(id) + ".glb"
	if OS.has_feature("editor") and not FileAccess.file_exists(path + ".import"):
		return false
	var scene := ChunkLvl._scene(path)
	if scene == null:
		return false
	var model := scene.instantiate() as Node3D
	var keys := ChunkMats.keys()
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		for surface in mi.mesh.get_surface_count():
			var source := mi.mesh.surface_get_material(surface)
			if source != null and keys.has(StringName(source.resource_name)):
				mi.set_surface_override_material(surface, ChunkMats.get_mat(source.resource_name))
	model.position = p
	model.rotation.y = yaw
	model.set_meta(&"machine", id)
	c.add_child(model)
	c._register_kit(model, id)
	return true

static func part(c: ChunkBase, fitted: bool, p: Vector3, size: Vector3, mat: StringName) -> void:
	c._prop_cols[c._cols.size()] = true
	if fitted:
		c.colbox(p, size)
	else:
		c.box(p, size, mat)

static func roller(c: ChunkBase, p: Vector3, across := false) -> void:
	var yaw := 0.0 if across else PI * 0.5
	if mount(c, &"roller", p, yaw):
		ChunkDress.contact(c, p, Vector3(3, 0.94, 1.11), yaw)
	else:
		ChunkDress.kit(c, &"conveyor_3m", p, Vector3(3, 0.94, 1.11) if across else Vector3(1.11, 0.94, 3), not across)

static func press(c: ChunkBase, p: Vector3) -> void:
	var fitted := mount(c, &"press", p)
	if fitted:
		# Junction from the lower control-cable loop into the upright casting.
		var socket := p + Vector3(1.23, 1.49, 0.715)
		c.vpipe(socket - Vector3.BACK * 0.12, socket, 0.042, &"trim_light")
		c.vpipe(socket - Vector3.UP * 0.04, socket + Vector3.UP * 0.03, 0.036, &"trim")
	for side in [-1, 1]:
		var foot := p + Vector3(side * 1.08, 0, 0)
		ChunkDress.contact(c, foot, Vector3(0.53, 0.22, 1.67))
		ChunkDress.bevel_box(c, foot + Vector3.UP * 0.032, Vector3(0.59, 0.064, 1.71), &"steel", 0.023)
		for z in [-0.795, 0.795]:
			c.vcyl(foot + Vector3(0, 0.064, z), 0.046, 0.034, &"trim_light", 6)
		part(c, fitted, foot, Vector3(0.38, 4.45, 1.45), &"paint_green")
	part(c, fitted, p + Vector3.UP * 3.51, Vector3(2.96, 0.96, 1.42), &"paint_blue")
	part(c, fitted, p + Vector3.UP * 3.02, Vector3(1.65, 0.49, 1.21), &"steel")
	part(c, fitted, p + Vector3(1.08, 1.72, 0.84), Vector3(0.48, 0.74, 0.22), &"trim")

static func hoist(c: ChunkBase, p: Vector3) -> void:
	var fitted := mount(c, &"hoist", p)
	part(c, fitted, p + Vector3.UP * 2.32, Vector3(1.95, 0.54, 0.82), &"panel_sand")
	part(c, fitted, p, Vector3(1.94, 0.18, 0.65), &"hazard")
	if not fitted:
		for x in [-0.55, 0.55]:
			c.vpipe(p + Vector3(x, 0.15, 0), p + Vector3(x, 2.36, 0), 0.03, &"cable")

# Catch launched targets at the actual roller mouth. The moving bodies belong to the hazard scene.
# Yaw defines the outward normal, so the floor slot is four metres in front of the intake.
static func feed(c: ChunkBase, center: Vector3, yaw: float) -> void:
	var frame := Basis(Vector3.UP, yaw)
	c.hazard_scene(&"press_feed", center, yaw)
	c.slot(Vector3(center.x, 0, center.z) + frame.z * 4.0, &"ground")
	# Striped channel is bolted to the front of the side beam, below the roller plane.
	var lip := center - frame.z * 0.073 - Vector3.UP * 0.122
	ChunkDress.bevel_box(c, lip, Vector3(1.81, 0.168, 0.085), &"paint_yellow", 0.012, frame)
	for i in 8:
		var stripe := lip + frame * Vector3((i - 3.5) * 0.198, 0, 0.045)
		c.vboxc(stripe, Vector3(0.082, 0.136, 0.009), &"trim", frame * Basis(Vector3.BACK, 0.45))
	for side: float in [-1, 1]:
		var bolt := lip + frame.x * (side * 0.837)
		c.vpipe(bolt, bolt + frame.z * 0.058, 0.029, &"steel_light", 6)

# Separate the service footprint from the running lane without an additional solid wall.
static func guards(c: ChunkBase, pos: Vector3, yaw: float, spikes := false) -> void:
	var frame := Basis(Vector3.UP, yaw)
	var floor_point := Vector3(pos.x, 0, pos.z)
	var h := 1.86 if spikes else 2.98
	var depth := 0.24 if spikes else 0.68
	var half := 1.6 if spikes else 1.71
	c.hazard_scene(&"spikes" if spikes else &"roller", pos, yaw)
	c.slot(floor_point + frame.z * 4.0, &"ground")
	for side: float in [-1, 1]:
		var end := floor_point + frame.x * (half * side)
		var post := end - frame.z * depth
		c.boxx(Transform3D(frame, post + Vector3.UP * (h * 0.5)), Vector3(0.18, h, 0.13), &"trim")
		ChunkDress.bevel_box(c, post + Vector3.UP * 0.47, Vector3(0.21, 0.59, 0.16), &"hazard", 0.018, frame)
		c.vboxc(post + frame * Vector3(0, 0.1, 0.13), Vector3(0.25, 0.2, 0.36), &"steel", frame)
		var border := end + frame.z * 1.15 + Vector3.UP * 0.005
		c.vboxc(border, Vector3(0.083, 0.01, 1.32), &"paint_yellow", frame)
		var lens := post + frame * Vector3(0, h - 0.15, 0.094)
		ChunkDress.bevel_box(c, lens, Vector3(0.11, 0.2, 0.08), &"lamp_red", 0.015, frame)
	c.vboxc(floor_point + frame * Vector3(0, 0.005, 1.76), Vector3(2 * half, 0.01, 0.085), &"paint_yellow", frame)
	if spikes:
		# The mounting plate spans the gap below the spike rail, down to its concrete footing.
		c.boxx(Transform3D(frame, floor_point + frame * Vector3(0, 0.19, -0.07)),
				Vector3(3.0, 0.38, 0.4), &"steel")

# Two raised machine beds leave a lowered trough for the rollers. All edges taper to ground.
static func bed(c: ChunkBase, p: Vector3, length: float, height: float) -> void:
	const EDGE := 1.6
	const RUN := 1.05
	var half := length * 0.5
	c.cover_col(p, Vector3(1.12, 0.94, length))
	for i in roundi(length / 3):
		roller(c, p + Vector3(0, 0, 1.5 + 3 * i - half))
	for side in [-1.0, 1.0]:
		var inner := p + Vector3(side * 0.64, 0, 0)
		var outer := p + Vector3(side * EDGE, 0, 0)
		c.box(inner.lerp(outer, 0.5), Vector3(0.96, height, length), &"concrete_dark")
		c.vbox(inner + Vector3.UP * height, Vector3(0.085, 0.024, length), &"hazard")
		c.ramp(outer + Vector3(side * RUN, 0, 0), outer + Vector3.UP * height,
				length, &"concrete_dark", height)
		var rim := outer + Vector3.UP * height
		c.vbox(rim, Vector3(0.066, 0.01, length), &"trim_light")
		var end := p + Vector3(0, 0, side * half)
		for edge: float in [-1, 1]:
			var offset := Vector3((EDGE - 0.04) * edge, 0.008, 0)
			c.vbar(end + Vector3(0, 0, side * RUN) + offset, end + Vector3.UP * height + offset, 0.07, &"trim_light", 0.012)
		c.ramp(end + Vector3(0, 0, side * RUN), end + Vector3.UP * height,
				2 * EDGE, &"concrete_dark", height)
		for dz in [-half, half]:
			_corner(c, outer + Vector3(0, 0, dz), height, side * RUN, signf(dz) * RUN)
		for i in roundi(length / 1.5):
			var seam := inner + Vector3(side * 0.48, height, 0.75 + 1.5 * i - half)
			c.vbox(seam, Vector3(0.91, 0.006, 0.025), &"trim")

# A triangular wedge fills the corner between perpendicular ramps without a vertical step.
static func _corner(c: ChunkBase, p: Vector3, h: float, dx: float, dz: float) -> void:
	var a := p + Vector3.UP * h
	var b := p + Vector3.RIGHT * dx
	var d := p + Vector3.BACK * dz
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([Vector3.ZERO, a - p, b - p, d - p])
	shape.margin = 0.003
	var collider := CollisionShape3D.new()
	collider.position = p
	collider.shape = shape
	c._solid.add_child(collider)
	var face := PackedVector3Array([a, b, d] if dx * dz > 0 else [a, d, b])
	var normal := (face[2] - a).cross(face[1] - a).normalized()
	var surface := c._surf(&"concrete_dark")
	var vertices: PackedVector3Array = surface.v
	var normals: PackedVector3Array = surface.n
	var indices: PackedInt32Array = surface.i
	var base := vertices.size()
	vertices.append_array(face)
	normals.append_array(PackedVector3Array([normal, normal, normal]))
	indices.append_array(PackedInt32Array([base, base + 1, base + 2]))
	surface.v = vertices
	surface.n = normals
	surface.i = indices
	c._nav_v.append_array(face)
