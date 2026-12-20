extends RefCounted
## Two rooms share the original shop's rear wall and a separately paid
## east-west tunnel. Every door leaf and navigation link belongs to the shop.

static func build(c: ChunkBase) -> void:
	# Flush directory above the common workbench. Its text is updated by
	# the same gate mask on the host and guest, with no viewport or polling.
	c.vboxc(Vector3(0, 3.32, 6.51), Vector3(5.96, 1.18, 0.16), &"trim")
	c.vboxc(Vector3(0, 3.32, 6.416), Vector3(5.82, 1.08, 0.036), &"cable")
	for x: float in [-0.75, 0.75]:
		c.vboxc(Vector3(x, 3.32, 6.39), Vector3(0.019, 1.02, 0.018), &"trim_light")
	for side: int in [-1, 1]:
		var west := side < 0
		var finish := &"brick_dark" if west else &"panel_blue"
		var left := -16 if west else 1
		var right := -1 if west else 16
		c.floor_(left, right, 7.0, 24.0, 0, &"concrete_dark" if west else &"concrete")
		c.floor_(left, right, 6.6, 24.0, 8.5, &"steel")
		c.wall_z(6.8, -16 if west else 4, -4 if west else 16, 0, 8,
			[5.0 * side, 8.14 * side], finish, 0.4, false, 1.56, 3.25)
		c.wall_z(6.8, -4 if west else 1, -1 if west else 4, 4, 8, [], finish, 0.4)
		c.wall_z(24, left, right, 0, 8, [side * 4, side * 12], finish, 0.4, false, 2.4, 3.25)
		c.wall_x(side, 7, 24, 0, 8, [20], finish, 0.4, false, 2.4, 3.25)
		var ports := [11.0, 20.0] if west else [10.0, 18.5]
		c.wall_x(side * 16, 7, 24, 0, 8, ports, finish, 0.4, false, 2.4, 3.0)
		for z: float in ports:
			c.call(&"add_window", Vector3(16 * side, 0, z), Vector3.LEFT * side, side)
		# Mark both return passages so buyers can identify a way out from either aisle.
		for x: float in [5.0, 8.14]:
			c.vboxc(Vector3(side * x, 3.43, 6.8), Vector3(1.48, 0.11, 0.51), &"lamp_dim" if west else &"lamp_cool_dim")
			ChunkDress.lane(c, side * x, 7.02, 9.5, 0.09, 0, &"paint_white")
		for z: float in [30, 47, 64]:
			_ammo(c, Vector3(side * 1.2, 1.35, z), side * PI / 2)
	# The middle air gap is sealed on all sides outside the crossover.
	c.floor_(-1, 1, 18.8, 21.2, 0, &"steel")
	c.floor_(-1, 1, 18.8, 21.2, 3.75, &"steel")
	for z: float in [18.7, 21.3]:
		c.box(Vector3(0, 0, z), Vector3(2, 3.25, 0.2), &"panel_green")
	c.vboxc(Vector3(0, 3.22, 20), Vector3(1.75, 0.05, 0.18), &"lamp_cool")
	_ammo(c, Vector3(-9.45, 1.35, 23.8), PI)
	_high_route(c)
	preload("res://game/world/kiln_casting.gd").build(c)
	preload("res://game/world/kiln_dispatch.gd").build(c)

static func _ammo(c: ChunkBase, wall: Vector3, yaw: float) -> void:
	var frame := Basis(Vector3.UP, yaw)
	c.vboxc(wall + frame.z * 0.115, Vector3(1.12, 0.78, 0.23), &"paint_green", frame)
	c.vboxc(wall + frame.z * 0.234, Vector3(0.94, 0.59, 0.032), &"trim", frame)
	for x: float in [-0.18, 0, 0.18]:
		var p := wall + frame * Vector3(x, -0.035, 0.263)
		c.vboxc(p, Vector3(0.10, 0.26, 0.023), &"lamp_dim", frame)
		c.vboxc(p + Vector3.UP * 0.17, Vector3(0.06, 0.08, 0.023), &"lamp_dim", frame)

static func _high_route(c: ChunkBase) -> void:
	var a := Vector3(-11.6, 0, 8.5)
	var b := Vector3(-11.6, 2, 14)
	var d := Vector3(-11.6, 2, 18)
	var e := Vector3(-11.6, 0, 22.5)
	c.ramp(a, b, 4, &"steel_light", 2.1)
	c.box(Vector3(-11.6, 0, 16), Vector3(4, 2, 4), &"panel_blue")
	c.ramp(d, e, 4, &"steel_light", 2.1)
	var points := [a, b, d, e]
	for i in 3:
		var start: Vector3 = points[i]
		var finish: Vector3 = points[i + 1]
		for dx: float in [-1.87, 1.87]:
			var edge := Vector3(dx, 0.01, 0)
			c.vbar(start + edge, finish + edge, 0.12, &"paint_yellow", 0.01)
		var rail := Vector3(-1.92, 0.88, 0)
		c.vpipe(start + rail, finish + rail, 0.045, &"paint_yellow")
		for t: float in [0.0, 0.5, 1.0]:
			if t == 1.0 and i != 2:
				continue
			var p := start.lerp(finish, t) + rail
			c.vpipe(p - Vector3.UP * 0.89, p, 0.036, &"steel")

## Split the floor at each inflated obstacle boundary. Only matching edges
## connect, so the two ends of the raised casting lane remain its entrances.
static func open_nav(shop: Node3D, side: int) -> void:
	var west := side < 0
	var xs := [-15.3, -14.05, -13.18, -10.02, -9.15, -8.13, -5.05, -4.57, -2.57, -1.68] if west else [1.68, 4.55, 7.45, 9.55, 12.45, 15.3]
	var zs := [7.55, 8.5, 12.9, 14.0, 15.9, 17.34, 18.0, 19.26, 22.5, 23.2] if west else [7.55, 12.05, 13.55, 16.95, 17.95, 22.75]
	var mesh := NavigationMesh.new()
	var verts := PackedVector3Array()
	var faces: Array[PackedInt32Array] = []
	var indices := {}
	for i in xs.size() - 1:
		var x := (float(xs[i]) + float(xs[i+1])) * 0.5
		for j in zs.size() - 1:
			var z := (float(zs[j]) + float(zs[j+1])) * 0.5
			if west:
				if (x > -8.13 and x < -4.57 and z > 12.9 and z < 15.9) or (x > -5.05 and x < -2.57 and z > 17.34 and z < 19.26):
					continue
				if (i == 1 or i == 3) and z > 8.5 and z < 22.5:
					continue
			elif (i == 1 and z > 13.55 and z < 16.95) or (i == 3 and z > 12.05 and z < 17.95):
				continue
			var face := PackedInt32Array()
			for corner: Vector2i in [Vector2i(i,j), Vector2i(i+1,j), Vector2i(i+1,j+1), Vector2i(i,j+1)]:
				if not indices.has(corner):
					var depth: float = zs[corner.y]
					var height := 0.0
					if west and corner.x in [2,3]:
						height = 2.0 * minf(inverse_lerp(8.5, 14.0, depth), inverse_lerp(22.5, 18.0, depth))
						height = clampf(height, 0.0, 2.0)
					indices[corner] = verts.size()
					verts.append(Vector3(xs[corner.x], height, depth))
				face.append(indices[corner])
			faces.append(face)
	mesh.vertices = verts
	for face in faces:
		mesh.add_polygon(face)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	shop.add_child(region)
