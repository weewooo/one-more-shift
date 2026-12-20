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


# The old 6 m gate rooms are the vestibules of two L-shaped halls. Their
# thresholds share the original shutters, point costs and network mask.
static func production_hall(c: ChunkBase, side: int) -> void:
	var west := side < 0
	var panel := &"brick_dark" if west else &"panel_blue"
	var stripe := &"paint_yellow" if west else &"paint_white"
	var raised := &"lamp_warm" if west else &"lamp_cool_dim"
	var tint := Color("ffaf6a") if west else Color("92d9ff")
	var left := -34 if west else 10
	var right := -10 if west else 34
	# Split at z=0. The entry court beside this wing ends at |x|=13.5.
	for h: float in [0, 8.5]:
		var finish := &"steel" if h > 0 else (&"concrete_wet" if west else &"concrete")
		c.floor_(left, right, 0, 7, h, finish)
		c.floor_(-34 if west else 14, -14 if west else 34, -11, 0, h, finish)
	c.wall_x(10 * side, 0, 6.6, 4, 8, [], panel, 0.4)
	c.wall_x(14 * side, -11, 0, 0, 8, [], panel, 0.4)
	c.wall_x(34 * side, -11, 7, 0, 8, [], panel, 0.4)
	var ports := [17.5 * side, 30.1 * side]
	c.wall_z(-10.8, -34 if west else 14, -14 if west else 34, 0, 8, ports, panel, 0.4, true, 2.4, 3.0)
	for x: float in ports:
		c.call(&"add_window", Vector3(x, 0, -10.8), Vector3.BACK, 5 * side)
	c.wall_z(6.8, -34 if west else 16, -16 if west else 34, 0, 8, [], panel, 0.4)
	c.wall_z(0, -14 if west else 10, -10 if west else 14, 0, 8, [], panel, 0.4)
	c.colbox(Vector3(side * 33.65, 0, -6.2 if west else 3.3), Vector3(1.46, 4.0, 6.6))
	for z: float in [-8.7, -3.4, 2.8]:
		ChunkDress.truss_span(c, -33.8 if west else 14.2, -14.2 if west else 33.8, z, 7.9, 0.79)
		c.box(Vector3(side * 24, 6.96, z), Vector3(19.65, 0.28, 0.29), &"steel")
		c.anchor(Vector3(side * 24, 6.96, z))
		for x: float in [16.5, 29]:
			c.vbox(Vector3(side * x, 6.9, z), Vector3(2.6, 0.095, 0.38), raised)
	for x: float in [17.5, 23.8, 30.1]:
		ChunkDress.bay_window(c, Vector3(side * x, 4.9, -10.6), 5.35, 3.02, Vector3.BACK, 3)
		ChunkDress.pipe_collars(c, Vector3(side * (x + 2.9), 0, -10.35),
			Vector3(side * (x + 2.9), 7.8, -10.35), 0.14, &"steel_light")
	for point: Vector3 in [Vector3(14, 4.1, 3.5), Vector3(21, 5.8, -5.7), Vector3(29, 5.9, 2.1)]:
		_hall_light(c, Vector3(point.x * side, point.y, point.z), tint)
	# Paint leads around the equipment bank. The induction press is hidden
	# from the front door behind the pour line, but can be found from either side.
	ChunkDress.lane_x(c, 3.53, -30 if west else 10.1, -10.1 if west else 30, 0.12, 0, stripe)
	for x: float in [12.4, 16.4, 20.4, 24.4, 28.4]:
		var tip := Vector3(x * side, 0.026, 3.53)
		for dz: float in [-0.39, 0.39]:
			c.vbar(tip, tip + Vector3(-0.45 * side, 0, dz), 0.11, stripe, 0.012)
	ChunkDress.lane(c, 30 * side, -6.1 if west else 3.53, 3.53 if west else 5.63, 0.12, 0, stripe)
	c.vboxc(Vector3(side * 10.17, 3.58, 3.4), Vector3(0.39, 0.75, 5.84), &"trim")
	_sign(c, "UPGRADES    /    FOUNDRY" if west else "WEAPON BOX    /    SECURITY",
		Vector3(9.93 * side, 3.58, 3.4), -side * PI / 2, tint)
	_sign(c, "W  /  INDUCTION PRESS" if west else "E  /  WEAPON BOX",
		Vector3(-32.94, 3.74, -6.2) if west else Vector3(30.57, 4.19, 6.42), PI / 2 if west else PI, tint)
	_sign(c, "YARD    /    EXIT", Vector3(10.43 * side, 3.58, 3.4), side * PI / 2, Color("b8f5ce"))
	ChunkDress.stain(c, 18.1 * side, -4.7, 3.41, 5.63, 0, true)
	if west:
		_pour_line(c)
	else:
		_inspection(c)

static func _sign(c: ChunkBase, message: String, p: Vector3, yaw: float, color: Color) -> void:
	var signboard := Label3D.new()
	signboard.font = UiStyle.head_font()
	signboard.text = message
	signboard.font_size = 82
	signboard.pixel_size = 0.0048
	signboard.outline_size = 0
	signboard.position = p
	signboard.rotation.y = yaw
	signboard.modulate = color
	signboard.visibility_range_end = 32
	signboard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(signboard)

static func _hall_light(c: ChunkBase, at: Vector3, tint: Color) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = tint
	lamp.position = at
	lamp.light_energy = 3.25
	lamp.omni_range = 11.6
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 20
	lamp.distance_fade_length = 9
	c.add_child(lamp)

static func _pour_line(c: ChunkBase) -> void:
	# Two stepped crucibles, underlit refractory slots and a shared exhaust.
	var bed := Vector3(-23, 0, -3.15)
	c.box(bed, Vector3(6.0, 0.85, 6.7), &"concrete_dark")
	for x: float in [-1.4, 1.4]:
		var p := bed + Vector3(x, 0.85, -0.5)
		c.colbox(p, Vector3(2.42, 4.55, 2.42))
		c.vcyl(p, 1.1, 4.5, &"corrugated_rust", 12, Basis.IDENTITY, 1.25)
		for h: float in [0.24, 1.81, 3.34, 4.28]:
			c.vcyl(p + Vector3.UP*h, 1.29, 0.21, &"steel", 12)
		for h: float in [0.55, 1.46, 3.75]:
			c.vcyl(p + Vector3.UP*h, 1.25, 0.095, &"lamp_warm", 12)
		c.vcyl(p + Vector3.UP*4.5, 1.27, 0.74, &"trim", 12, Basis.IDENTITY, 0.48)
		c.vcyl(p + Vector3.UP*5.24, 0.48, 1.87, &"steel_light", 12)
		c.colbox(p + Vector3.UP*4.55, Vector3(1.14, 2.6, 1.14))
	for i in 12:
		var grate := bed + Vector3(i*0.47-2.58, 0.85, 2.22)
		c.vbox(grate, Vector3(0.28, 0.12, 1.87), &"steel_light")
		c.vbox(grate + Vector3.RIGHT*0.22, Vector3(0.13, 0.025, 1.85), &"lamp_red")
	ChunkDress.trench_drain(c, Vector3(-23, 0.014, 0.96), 7.52)
	_hall_light(c, Vector3(-23, 1.46, -0.58), Color("ff582a"))

static func _inspection(c: ChunkBase) -> void:
	# Raised scanner lane between two banks of signal cabinets.
	var base := Vector3(23, 0, -3.15)
	c.box(base, Vector3(6, 1.12, 6.7), &"panel_blue")
	for dx: float in [-2.32, 2.32]:
		var rack := base + Vector3(dx, 1.12, 0)
		c.box(rack, Vector3(1.32, 2.3, 5.38), &"trim")
		for i in 4:
			var face := rack + Vector3(-0.68 * signf(dx), 0.08, i*1.3-1.95)
			c.vbox(face, Vector3(0.09, 2.14, 1.21), &"steel_light")
			for j in 7:
				c.vbox(face + Vector3(-0.062 * signf(dx), 0.34 + j * 0.21, 0),
					Vector3(0.054, 0.089, 0.93), &"lamp_cool_dim" if j == i else &"cable")
	c.box(base + Vector3.UP*3.42, Vector3(6.12, 0.24, 5.45), &"panel_blue")
	c.vbox(base + Vector3.UP*3.36, Vector3(0.33, 0.07, 4.68), &"lamp_cool")
	for s: float in [-1, 1]:
		var p := base + Vector3.BACK * 3.35 * s
		c.ramp(p + Vector3.BACK * 1.9 * s, p + Vector3.UP * 1.12, 3.1, &"steel_light")
		c.vbox(p + Vector3.UP*1.12, Vector3(3.21, 0.026, 0.14), &"hazard")

static func open_hall(shop: Node3D, side: int) -> void:
	# Coordinates match the neck, machine island and exterior clips. Two extra
	# rows in the east bank carry pursuers all the way through the scanner.
	var east := side > 0
	var xs := [10.55, 14.8, 19.4, 21.96, 24.04, 26.6, 32.25]
	var zs := [-9.92, -8.4, -6.5, 0.2, 2.1, 5.43]
	var verts := PackedVector3Array()
	var faces: Array[PackedInt32Array] = []
	for row in zs.size():
		for col in xs.size():
			var y := 1.12 if east and row in [2,3] and col in [3,4] else 0.0
			verts.append(Vector3(side * xs[col], y, zs[row]))
	for row in zs.size() - 1:
		for col in xs.size() - 1:
			if col == 0 and row < 4:
				continue
			if col in [2,3,4] and row in [1,2,3] and not (east and col == 3):
				continue
			var a := row * xs.size() + col
			var face := PackedInt32Array([a, a+1, a+8, a+7])
			if side < 0:
				face.reverse()
			faces.append(face)
	var mesh := NavigationMesh.new()
	mesh.vertices = verts
	for face in faces:
		mesh.add_polygon(face)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	shop.add_child(region)
