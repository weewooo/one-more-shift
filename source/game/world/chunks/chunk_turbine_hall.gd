extends ChunkLvl
## Turbine gallery. The crane aisle stays clear through three offset generator bays.
## A 4 m service walk overlooks the line. Every plinth has stairs at both ends.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const DressB := preload("res://game/world/chunks/dress_b.gd")
const L := 56.0
const H := 12.0
const DECK := 4.0
const PAD := 1.1
var _shaft_basis := Basis(Vector3.RIGHT, PI * 0.5)

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.7, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"factory"

func _layout() -> void:
	set_bounds(-14, 14, -0.5, H + 0.5, -L, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -L))
	_shell()
	_gallery()
	_bay(1.0, -14, &"paint_blue")
	_bay(-1.0, -28, &"paint_green")
	_bay(1.0, -42, &"steel_light")
	_service()
	HallFill.run(self, {"tags": "works", "islands": 3, "way": 1.5, "levels": [0.0, DECK], "island_ids": [&"sandbags", &"drums", &"crates"]})
	alt("catwalk")
	alt("turbine service decks")
	reverb(Vector3(0, H * 0.5, -L * 0.5), Vector3(28, H, L), &"hall")

func _shell() -> void:
	floor_(-14, 14, -L, 0, 0, &"concrete")
	HallKit.open_roof(self, -14, 14, -L, 0, H + 0.5, &"corrugated", 0.5,
		[Rect2(-9.0, -13.4, 9.0, 5.8), Rect2(-11.5, -27.4, 9.0, 5.8), Rect2(-7.0, -41.4, 9.0, 5.8)])
	for s in [-1.0, 1.0]:
		var face: float = 13.5 * s
		wall_x(13.75 * s, -L, 0, 0, H, [], &"brick_dark")
		ChunkDress.side_wall(self, face, -s, -L, 0, 0, H, &"paint_green", 1.65, 7.0)
		ChunkDress.wall_pipe(self, face, -s, 2.85, -55.5, -0.5, 0.14, &"steel_light")
		ChunkDress.lane(self, 1.52 * s, -55.5, -0.5, 0.09)
		for bay in 8:
			var z := -(bay + 0.5) * 7.0
			ChunkDress.bay_window_cool(self, Vector3(face, 9.4, z), 5.2, 2.9, Vector3(-s, 0, 0), bay)
		var end := -0.5 if s < 0 else -L + 0.5
		wall_z(end - s * 0.25, -14, 14, 0, H, [0.0], &"brick_dark")
		DressB.wall(self, true, end, s, -13.5, 13.5, 0, H, &"paint_green", 1.65, 4.5, [Vector2(0, 3.2)])
		ChunkDress.door_surround(self, 0.0, end, s, 0, DOOR_W, DOOR_H, s > 0)
		for x in [-7.0, 7.0]:
			ChunkDress.bay_window_cool(self, Vector3(x, 8.6, end), 7.0, 3.2, Vector3(0, 0, s), int(x + 8))
			DressB.wall_lamp(self, Vector3(x, 3.2, end), Vector3(0, 0, s))
		DressB.beam_z(self, s * 8.4, -55.5, -0.5, H, 0.6)
	for i in range(1, 8):
		var z := -7.0 * i
		for x in [-13.13, 13.13]:
			pillar(Vector3(x, 0, z), H, 0.52, &"steel")
			vbox(Vector3(x, 0, z), Vector3(0.58, 0.85, 0.58), &"concrete_dark")
			vbox(Vector3(x, 0.85, z), Vector3(0.55, 0.28, 0.55), &"hazard")
		ChunkDress.truss_span(self, -13.2, 13.2, z, H, 1.55)
		DressB.pendant(self, Vector3(0, 6.35, z), H - 1.55)
		if i % 2:
			light(Vector3(0, 6.0, z), 12.5, 2.4, Color("ffc27e"))
			ChunkDress.lane_x(self, z, -1.5, 1.5, 0.06, 0, &"paint_white")
		else:
			var x := 10.4 if i == 4 else -10.4
			if i == 4:
				light(Vector3(x, 8.85, z + 3.5), 14.0, 2.0, Color("c2dfff"))
			boxc(Vector3(0, 10.43, z), Vector3(8, 0.24, 0.24), &"steel")
			anchor(Vector3(-2.6, 10.31, z))
	# The far doorway has its own cool light.
	DressB.wall_lamp(self, Vector3(0, 4.3, -55.5), Vector3.BACK, &"lamp_white")
	light(Vector3(0, 4.1, -54.8), 7.5, 1.9, Color("dbeaff"))

func _gallery() -> void:
	floor_(-12.7, -8.7, -45, -11, DECK, &"steel_light", 0.28)
	for z in [-3.0, -53.0]:
		var landing := -11.0 if z > -28 else -45.0
		stairs(Vector3(-10.7, 0, z), Vector3(-10.7, DECK, landing), 3.2, &"steel_light")
		ChunkDress.hazard_edge(self, -12.3, -9.1, landing + signf(landing - z) * 0.15, DECK)
	for x in [-12.64, -8.76]:
		DressB.beam_z(self, x, -45, -11, DECK - 0.28, 0.28)
		railing(Vector3(x, DECK, -11), Vector3(x, DECK, -45))
	for z in [-14, -21, -28, -35, -42]:
		ChunkDress.ceiling_beam(self, -12.65, -8.75, z, DECK - 0.56, 0.2)
		for x in [-12.42, -9.0]:
			pillar(Vector3(x, 0, z), DECK - 0.76, 0.28, &"steel")
			vbar(Vector3(x, 2.35, z), Vector3(-10.7, DECK - 0.7, z), 0.1, &"trim")
		DressB.strip(self, Vector3(-10.7, DECK - 0.83, z), 1.6, true)
	ChunkDress.cable_tray(self, Vector3(-9.45, 3.43, -11), Vector3(-9.45, 3.43, -45))
	prop_cover(Vector3(-11.82, DECK, -19), &"tool_cart", Vector3(0.76, 0.98, 1.25), 0.0, true)
	prop_cover(Vector3(-11.8, DECK, -36), &"tool_chest", Vector3(0.7, 1.05, 1.2), 0.0, true)
	slot(Vector3(-10.3, DECK, -16), &"elevated")
	slot(Vector3(-10.3, DECK, -37.5), &"elevated")

func _bay(side: float, z: float, paint: StringName) -> void:
	var x := 6.15 * side
	var walk := 3.2 * side
	var foot := Vector3(5.0 * side, 0, z)
	box(foot, Vector3(6.4, PAD, 10), &"concrete_dark")
	vbox(foot + Vector3.UP * 0.14, Vector3(6.46, 0.08, 10.06), &"steel_light")
	vbox(foot + Vector3.UP * (PAD - 0.14), Vector3(6.44, 0.13, 10.04), &"trim")
	ChunkDress.lane(self, 1.95 * side, z - 5, z + 5, 0.13, PAD)
	for end in [-1.0, 1.0]:
		stairs(Vector3(walk, 0, z + end * 7.5), Vector3(walk, PAD, z + end * 5), 2.2, &"steel_light")
		ChunkDress.hazard_edge(self, walk - 1.1, walk + 1.1, z + end * 4.87, PAD)
		_covers.append(Vector3(x, PAD, z + end * 4.4))
		ChunkDress.stain(self, x, z + end * 5.85, 2.8, 1.4)
	slot(Vector3(walk, PAD, z), &"elevated")
	# The cast bed has a continuous spine and three bolted bearing saddles.
	var bed := Vector3(x, PAD, z)
	vbox(bed, Vector3(3.12, 0.24, 7.6), &"steel")
	for dz in [-2.8, 0.0, 2.8]:
		vbox(bed + Vector3(0, 0.24, dz), Vector3(2.42, 0.94, 0.72), &"trim_light")
		for sx in [-1.0, 1.0]:
			vcyl(bed + Vector3(1.34 * sx, 0.24, dz), 0.095, 0.12, &"steel_light", 6)
	var axis := Vector3(x, 2.92, z)
	# Stepped shells, tie flanges and the split casing seam share a horizontal shaft.
	vcyl(axis + Vector3.FORWARD * 3.65, 1.02, 2.1, &"steel_light", 24, _shaft_basis)
	vcyl(axis + Vector3.FORWARD * 1.55, 1.02, 1.3, paint, 24, _shaft_basis, 1.4)
	vcyl(axis + Vector3.FORWARD * 0.25, 1.4, 3.6, paint, 24, _shaft_basis)
	for dz in [-3.6, -2.95, -2.3, -1.65, -0.25, 1.4, 3.28]:
		var radius := 1.1 if dz < -1 else 1.49
		vcyl(axis + Vector3.BACK * dz, radius, 0.12, &"steel", 24, _shaft_basis)
	vboxc(axis + Vector3.BACK * 1.52, Vector3(2.99, 0.13, 3.75), &"steel")
	for i in 7:
		for sx in [-1.0, 1.0]:
			vcyl(axis + Vector3(sx * 1.43, 0.065, i * 0.53), 0.05, 0.07, &"trim_light", 6)
	_intake(axis + Vector3.BACK * 3.4)
	# Narrow rear generator, middle casing and shoulder. The inner service lane stays open.
	colbox(bed + Vector3.FORWARD * 2.02, Vector3(2.14, 2.85, 3.28))
	colbox(bed + Vector3.BACK * 1.62, Vector3(2.25, 3.22, 4))
	colbox(bed + Vector3(0, 0.93, 1.62), Vector3(2.88, 1.8, 4))
	_feed(x, z + 0.45, 7.35, 0.38, &"rust")
	_feed(x, z + 2.25, 6.75, 0.24, &"steel_light")

func _intake(center: Vector3) -> void:
	# Recessed impeller behind a bolted radial guard. The hub and vanes are separate depths.
	vcyl(center, 1.32, 0.055, &"trim", 28, _shaft_basis)
	for i in 16:
		var rot := Basis(Vector3.BACK, TAU * i / 16.0)
		vboxc(center + rot * Vector3(0, 0.79, 0.11), Vector3(0.19, 0.77, 0.06), &"steel_light",
				rot * Basis(Vector3.BACK, 0.32) * Basis(Vector3.UP, 0.45))
		vcyl(center + rot * Vector3(0, 1.25, 0.055), 0.055, 0.17, &"pipe_brass", 6, _shaft_basis)
		var rim := Vector3(0, 1.25, 0.21)
		vbar(center + rot * rim, center + rot * Basis(Vector3.BACK, TAU / 16.0) * rim, 0.045, &"steel_light")
		if i % 2 == 0:
			vbar(center + rot * Vector3(0, 0.25, 0.21), center + rot * Vector3(0, 1.29, 0.21), 0.045, &"trim_light")
	vcyl(center, 0.43, 0.23, &"steel", 20, _shaft_basis, 0.31)
	vcyl(center + Vector3.BACK * 0.23, 0.19, 0.045, &"pipe_brass", 16, _shaft_basis)

## Insulated steam line with a continuous swept elbow between the vertical and horizontal runs.
func _feed(x: float, z: float, y: float, radius: float, mat: StringName) -> void:
	const BEND := 1.05
	var a := Vector3(x, 4.12, z)
	var b := Vector3(x, y - BEND, z)
	var c := Vector3(x + BEND, y, z)
	var d := Vector3(13.5, y, z)
	vpipe(a, b, radius, mat, 16)
	vpipe(c, d, radius, mat, 16)
	var size := radius * 1.8
	colbox(a, Vector3(size, b.y - a.y, size))
	_col_xf(Transform3D(Basis.IDENTITY, (c + d) * 0.5), Vector3(d.x - c.x, size, size), false)
	for dy in [0.23, 0.4, b.y - a.y - 0.14]:
		vcyl(a + Vector3.UP * dy, radius * 1.22, 0.085, &"steel", 16)
	var clamps := maxi(2, int(c.distance_to(d) / 3.0))
	for k in clamps + 1:
		var p := c.lerp(d, (k + 0.08) / (clamps + 0.16))
		vpipe(p - Vector3.RIGHT * 0.065, p + Vector3.RIGHT * 0.065, radius * 1.16, &"steel", 16)
		vbar(p + Vector3.UP * radius, Vector3(p.x, H, z), 0.045, &"trim")
	var surface := _surf(mat)
	var vertices: PackedVector3Array = surface.v
	var normals: PackedVector3Array = surface.n
	var indices: PackedInt32Array = surface.i
	var origin := b + Vector3.RIGHT * BEND
	for row in 9:
		var angle := PI * 0.5 * row / 8.0
		var radial := Vector3(-cos(angle), sin(angle), 0)
		var center := origin + radial * BEND
		for k in 16:
			var theta := TAU * k / 16.0
			var normal := radial * cos(theta) + Vector3.FORWARD * sin(theta)
			var i := vertices.size()
			vertices.append(center + normal * radius)
			normals.append(normal)
			if row > 0:
				var j := i - 15 if k == 15 else i + 1
				indices.append_array(PackedInt32Array([i - 16, j - 16, i, i, j - 16, j]))
	surface.v = vertices
	surface.n = normals
	surface.i = indices
	for k in 2:
		var angle := (k + 0.5) * PI * 0.25
		var center := origin + Vector3(-cos(angle), sin(angle), 0) * BEND
		_col_xf(Transform3D(Basis(Vector3.BACK, -angle), center), Vector3(size, 0.84, size), false)

func _service() -> void:
	# Two tooling stations face the aisle. Keep the low service steps and the west stairs clear.
	for x in [-5.3, 5.3]:
		var z := -14.0 if x < 0 else -28.0
		prop_cover(Vector3(x, 0, z), &"storage_cart", Vector3(1.6, 1.38, 1.1))
		prop_cover(Vector3(x, 0, z - 2.8), &"tool_chest", Vector3(1.22, 1.0, 0.72))
		_console(Vector3(x + signf(x) * 1.65, 0, z - 1.4))
		ChunkDress.stain(self, x, z - 1.25, 3.4, 2.4)
		slot(Vector3(x, 0, z + 1.65), &"flank")
	prop_cover(Vector3(-5.4, 0, -42), &"ibc_tote", Vector3(1.2, 1.18, 1.165))
	prop_cover(Vector3(10.7, 0, -21), &"pallet_drums", Vector3(1.21, 1.04, 1.0))
	prop_cover(Vector3(10.6, 0, -36), &"tool_cart", Vector3(1.25, 0.98, 0.76))
	hazard_scene(&"electric_closed", Vector3(13.2, 0, -24.5), -PI * 0.5)
	DressB.extinguisher(self, false, 13.5, -1.0, -26.5)
	DressB.junction_box(self, false, 13.5, -1.0, -23.2, 1.4)
	barrel(Vector3(-6.9, 0, -17.5))
	barrel(Vector3(10.4, 0, -33.8))
	barrel(Vector3(-4, 0, -43.5))
	slot(Vector3(10.3, 0, -29))
	slot(Vector3(-5.4, 0, -44.4))
	slot(Vector3(6.6, 0, -50.5))

func _console(base: Vector3) -> void:
	prop_cover(base, &"electrical_cabinet_wide", Vector3(0.92, 1.12, 0.43))
	box(base + Vector3.UP * 1.12, Vector3(0.96, 0.58, 0.47), &"paint_green")
	var face := base + Vector3(0, 1.47, 0.24)
	for s in [-1, 1]:
		var gauge := face + Vector3(0.21 * s, 0, 0)
		vcyl(gauge, 0.15, 0.036, &"trim", 16, _shaft_basis)
		vcyl(gauge + Vector3.BACK * 0.037, 0.123, 0.01, &"paint_white", 16, _shaft_basis)
		var pin := gauge + Vector3.BACK * 0.05
		vbar(pin, pin + Vector3(s * 0.057, 0.08, 0), 0.015, &"trim")
		vcyl(gauge + Vector3.DOWN * 0.212, 0.047, 0.055, &"paint_red" if s < 0 else &"lamp_dim", 10, _shaft_basis)
	vbox(base + Vector3.UP * 1.7, Vector3(1.02, 0.045, 0.55), &"steel")
