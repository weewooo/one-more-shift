extends ChunkLvl
## Power station on its last live circuit (design Astra, MAP-1): the lid of 01 was off when the mains failed, 02 is shut down, 03 alone
## carries the emergency supply; its big switch and the diagram over the exit say so. The crane aisle stays clear through three offset bays.
## A 4 m service walk overlooks the line. Every plinth has stairs at both ends.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const DressB := preload("res://game/world/chunks/dress_b.gd")
const Ground := preload("res://game/world/zmap/zmap_ground.gd")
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
	_bay(1.0, -14)
	_bay(-1.0, -28)
	_bay(1.0, -42)
	_open_set(Vector3(6.15, 0, -14))
	_cold_set(Vector3(-6.15, 0, -28))
	_live_set(Vector3(6.15, 0, -42))
	_circuit()
	_busbars()
	_floors()
	_service()
	HallFill.run(self, {"tags": "works", "islands": 0, "pieces": false, "floor": 0.0, "way": 1.5, "levels": [0.0, DECK]})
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
		ChunkDress.side_wall(self, face, -s, -L, 0, 0, H, &"paint_green", 3.1, 7.0)
		for y: float in [3.5, 5.5, 5.8]:
			ChunkDress.wall_pipe(self, face, -s, y, -55.5, -0.5, 0.13 if y < 4.0 else 0.07, &"steel_light" if y < 4.0 else &"pipe_brass")
		for bay in 8:
			var z := -(bay + 0.5) * 7.0
			ChunkDress.bay_window_cool(self, Vector3(face, 9.4, z), 5.2, 2.9, Vector3(-s, 0, 0), bay)
		var end := -0.5 if s < 0 else -L + 0.5
		wall_z(end - s * 0.25, -14, 14, 0, H, [0.0], &"brick_dark")
		DressB.wall(self, true, end, s, -13.5, 13.5, 0, H, &"paint_green", 3.1, 4.5, [Vector2(0, 3.2)])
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
			vbox(Vector3(x, 0.85, z), Vector3(0.6, 0.12, 0.6), &"slab_pale")
		ChunkDress.truss_span(self, -13.2, 13.2, z, H, 1.55)
		if i in [5, 7]:
			DressB.pendant(self, Vector3(0, 6.35, z), H - 1.55)
		else:                                                       # no current: the lamp hangs dark
			vbar(Vector3(0, H - 1.55, z), Vector3(0, 6.7, z), 0.04, &"trim")
			vcyl(Vector3(0, 6.35, z), 0.5, 0.36, &"trim", 14, Basis.IDENTITY, 0.12)
		if i % 2:
			if i in [5, 7]:                                     # two pendants near set 03 still have current
				light(Vector3(0, 6.0, z), 11.0, 2.2, Color("ffd9a0"))
		else:
			var x := 10.4 if i == 4 else -10.4
			if i == 4:
				light(Vector3(x, 8.85, z + 3.5), 12.0, 1.1, Color("9cc4ff"))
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
		vbox(Vector3(-10.7, DECK, landing + signf(landing - z) * 0.12), Vector3(3.2, 0.012, 0.18), &"slab_pale")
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
	# Relay panels in the inner rail: cover for whoever looks down, and what the crew was reading off.
	for z: float in [-14.0, -21.0, -28.0, -35.0, -42.0]:
		var panel := _desk(Vector3(-8.98, DECK, z), Vector3(0.42, 1.12, 2.4), &"paint_green", &"steel")
		for i in 6:
			for x: float in [-0.23, 0.23]:
				panel.b(x, 0.72, -0.95 + i * 0.38, 0.06, 0.2, 0.13, &"slab_pale", 0.0, true)
		panel.b(0.23, 0.4, 0, 0.05, 0.06, 2.0, &"pipe_brass", 0.0, true)
	for z: float in [-17.5, -31.5, -38.5]:
		HallKit.new(self).put(&"lockers" if z > -20.0 else &"cabinets", Vector3(-12.2, DECK, z), PI * 0.5)
	slot(Vector3(-10.3, DECK, -16), &"elevated")
	slot(Vector3(-10.3, DECK, -37.5), &"elevated")

func _bay(side: float, z: float) -> void:
	var x := 6.15 * side
	var walk := 3.2 * side
	var foot := Vector3(5.0 * side, 0, z)
	box(foot, Vector3(6.4, PAD, 10), &"concrete_dark")
	vbox(foot + Vector3.UP * 0.14, Vector3(6.46, 0.08, 10.06), &"steel_light")
	vbox(foot + Vector3.UP * (PAD - 0.14), Vector3(6.44, 0.13, 10.04), &"trim")
	vbox(Vector3(1.9 * side, PAD, z), Vector3(0.16, 0.012, 10.0), &"slab_pale")
	var skirt := HallKit.new(self)                         # service doors all round the plinth, its number toward the aisle
	for face: float in [-1.0, 1.0]:
		skirt.at(Vector3(5.0 * side + face * 3.2, 0, z), face * PI * 0.5)
		for i in 5:
			skirt.b(-3.8 + i * 1.9, 0.26, 0.03, 1.6, 0.62, 0.06, &"paint_blue", 0.0, true)
			skirt.b(-3.8 + i * 1.9, 0.56, 0.07, 0.34, 0.05, 0.05, &"steel_light", 0.0, true)
	for end in [-1.0, 1.0]:
		stairs(Vector3(walk, 0, z + end * 7.5), Vector3(walk, PAD, z + end * 5), 2.2, &"steel_light")
		vbox(Vector3(walk, PAD, z + end * 4.88), Vector3(2.2, 0.012, 0.2), &"slab_pale")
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
	# Narrow rear generator, middle casing and shoulder. The inner service lane stays open.
	colbox(bed + Vector3.FORWARD * 2.02, Vector3(2.14, 2.85, 3.28))
	colbox(bed + Vector3.BACK * 1.62, Vector3(2.25, 3.22, 4))
	colbox(bed + Vector3(0, 0.93, 1.62), Vector3(2.88, 1.8, 4))
	_feed(x, z + 0.45, 7.35, 0.38, &"rust")
	_feed(x, z + 2.25, 6.75, 0.24, &"steel_light")

## Straight shell pieces round the shaft: arcs of flat plates, `half` 1 above, -1 below the split line.
func _shell_half(o: Vector3, z0: float, z1: float, radius: float, half: float, mat: StringName) -> void:
	for i in 6:
		var a := half * PI * (i + 0.5) / 6.0
		vboxc(o + Vector3(cos(a) * radius, sin(a) * radius, (z0 + z1) * 0.5), Vector3(0.09, radius * 0.535, z1 - z0), mat, Basis(Vector3.BACK, a))
	for s: float in [-1.0, 1.0]:                            # bolted flange along the split
		vboxc(o + Vector3(s * (radius + 0.08), 0.05 * half, (z0 + z1) * 0.5), Vector3(0.26, 0.1, z1 - z0), &"steel_light")

## Bladed wheel on the shaft, seen from the front as a star of brass.
func _wheel(k: HallKit, z: float, radius: float, blades: int, mat: StringName) -> void:
	k.drum(Vector3(0, 0, z), 0.42, 0.24, &"steel", 1, 16)
	for i in blades:
		var a := TAU * i / blades + z
		var out := Vector3(cos(a), sin(a), 0)
		var lean := Vector3(-sin(a), cos(a), 0) * 0.12
		k.bar(out * 0.36 + Vector3(0, 0, z - 0.05), out * radius + lean + Vector3(0, 0, z + 0.06), 0.24, mat, 0.06)

## 01: front half closed under steam, rear half open. The lid hangs locked on four screw posts, the rotor lies bare.
func _open_set(p: Vector3) -> void:
	var o := p + Vector3(0, 2.92, 0)
	var k := HallKit.new(self)
	k.at(o)
	k.drum(Vector3(0, 0, 1.75), 1.4, 3.3, &"paint_blue", 1, 24)
	for z: float in [0.12, 1.4, 3.3]:
		k.drum(Vector3(0, 0, z), 1.49, 0.13, &"pipe_brass" if z > 1.0 else &"steel", 1, 24)
	k.drum(Vector3(0, 0, 3.42), 1.3, 0.05, &"cable", 1, 24)
	_wheel(k, 3.5, 1.24, 16, &"pipe_brass")
	k.drum(Vector3(0, 0, 3.62), 0.3, 0.3, &"paint_ochre", 1, 14)
	_shell_half(o, -4.0, 0.0, 1.36, -1.0, &"paint_blue")
	k.drum(Vector3(0, 0, -2.0), 0.2, 4.2, &"steel_light", 1, 14)
	for i in 5:
		_wheel(k, -0.45 - i * 0.75, 1.24 - i * 0.07, 14, &"pipe_brass" if i % 2 == 0 else &"steel_light")
	k.b(0, -1.6, -4.1, 1.5, 2.1, 0.4, &"steel")
	k.drum(Vector3(0, 0.1, -4.1), 0.62, 0.5, &"paint_blue", 1, 18)
	k.drum(Vector3(0, 0.1, -4.3), 0.3, 0.2, &"pipe_brass", 1, 14)
	var lid := o + Vector3(0, 2.05, 0)
	_shell_half(lid, -4.1, -0.3, 1.4, 1.0, &"paint_blue")
	for z: float in [-0.6, -2.2, -3.8]:
		for i in 6:
			var a := PI * (i + 0.5) / 6.0
			vboxc(lid + Vector3(cos(a) * 1.46, sin(a) * 1.46, z), Vector3(0.1, 0.8, 0.22), &"slab_pale", Basis(Vector3.BACK, a))
	for z: float in [-0.7, -3.7]:
		for x: float in [-1.5, 1.5]:
			k.cyl(x, -1.6, z, 0.08, 3.75, &"steel_light", 10)
			for y: float in [-1.55, -0.11, 1.86]:
				k.cyl(x, y, z, 0.17, 0.2, &"pipe_brass", 10)
	light(o + Vector3(-2.3, 1.9, 4.4), 7.0, 3.2, Color("ffcb7a"))

## 02: shut down and wrapped in white, shutters closed, two oil coolers behind.
func _cold_set(p: Vector3) -> void:
	var k := HallKit.new(self)
	k.at(p + Vector3(0, 2.92, 0))
	k.drum(Vector3(0, 0, 1.6), 1.4, 3.6, &"paint_white", 1, 24)
	k.drum(Vector3(0, 0, -2.0), 1.05, 3.4, &"paint_white", 1, 24)
	for z: float in [0.75, 2.6]:
		k.drum(Vector3(0, 0, z), 1.46, 0.36, &"pipe_brass", 1, 24)
	k.b(0, -1.5, -0.4, 2.9, 2.95, 0.7, &"paint_blue", 0.0, true)
	k.drum(Vector3(0, 0, 3.42), 1.28, 0.06, &"cable", 1, 24)
	for i in 6:
		var y := -0.95 + i * 0.38
		k.b(0, y - 0.13, 3.5, 2.0 * sqrt(maxf(0.1, 1.5 - y * y)), 0.26, 0.09, &"steel" if i % 2 else &"steel_light", 0.0, true)
	for x: float in [-0.6, 0.6]:
		k.b(x, -1.6, -3.75, 0.8, 2.7, 0.7, &"paint_white")
		for i in 9:
			k.b(x, -1.35 + i * 0.27, -4.05, 0.94, 0.09, 0.3, &"steel_light", 0.0, true)
	k.b(0, 1.1, -3.75, 2.3, 0.18, 0.8, &"paint_blue", 0.0, true)

## 03: the one that runs. Three gold bands, a lit window in the exciter, and behind it the switch of the emergency circuit.
func _live_set(p: Vector3) -> void:
	var k := HallKit.new(self)
	k.at(p + Vector3(0, 2.92, 0))
	k.drum(Vector3(0, 0, 1.3), 1.4, 4.2, &"paint_green", 1, 24)
	k.drum(Vector3(0, 0, -2.2), 1.05, 2.9, &"paint_green", 1, 24)
	for z: float in [-0.5, 1.1, 2.9]:
		k.drum(Vector3(0, 0, z), 1.47, 0.26, &"paint_ochre", 1, 24)
	k.drum(Vector3(0, 0, 3.4), 1.2, 0.1, &"steel", 1, 24)
	k.b(0, -0.8, 3.6, 1.7, 1.6, 0.5, &"paint_blue", 0.0, true)
	for i in 3:
		k.drum(Vector3(-0.52 + i * 0.52, 0.1, 3.88), 0.2, 0.08, &"pipe_brass", 1, 16)
		k.drum(Vector3(-0.52 + i * 0.52, 0.1, 3.91), 0.15, 0.08, &"lamp_warm" if i == 2 else &"cable", 1, 16)
	# Switch: stepped green boards, porcelain, two blades out, the third one in. It looks at the way out.
	var w := HallKit.new(self)
	w.at(Vector3(p.x, PAD, p.z - 4.5), PI)
	_col_xf(Transform3D(Basis.IDENTITY, Vector3(p.x, PAD + 1.7, p.z - 4.42)), Vector3(3.3, 3.4, 0.5), false)
	for i in 3:
		var x := -1.08 + i * 1.08
		var high: float = [3.35, 3.75, 4.3][i]
		w.b(x, 0, -0.1, 1.04, high, 0.16, &"paint_green")
		w.b(x, high, -0.1, 1.08, 0.1, 0.22, &"slab_pale")
		for y: float in [1.0, 2.7]:
			for j in 3:
				w.drum(Vector3(x, y, 0.06 + j * 0.12), 0.24 - 0.05 * (j % 2), 0.12, &"paint_white", 1, 14)
			w.b(x, y - 0.16, 0.46, 0.34, 0.32, 0.12, &"pipe_brass", 0.0, true)
		var tilt := 0.0 if i == 2 else 0.5
		var foot := Vector3(x, 1.0, 0.56)
		var head := foot + Vector3(0, cos(tilt), sin(tilt)) * 1.8
		w.bar(foot, head, 0.12, &"paint_ochre" if i == 2 else &"pipe_brass", 0.2)
		w.b(x, 0.2, 0.0, 0.7, 0.36, 0.1, &"lamp_warm" if i == 2 else &"cable", 0.0, true)
		w.pipe(Vector3(x, high - 0.3, 0.05), Vector3(x, high - 0.3, -1.0), 0.09, &"pipe_brass", 8)
	w.bar(Vector3(-1.0, 1.9, 1.32), Vector3(0.2, 1.9, 1.32), 0.07, &"paint_red", 0.07)
	light(Vector3(p.x - 0.4, 4.5, p.z - 6.2), 7.0, 2.3, Color("ffd9a8"))

## What the switch means, drawn on the wall over the exit: three mains, two of them cut, the third runs lit down to the door.
func _circuit() -> void:
	var k := HallKit.new(self)
	k.at(Vector3(0, 0, -55.46))
	k.b(0, 5.1, 0.06, 5.9, 5.4, 0.12, &"paint_green", 0.0, true)
	for y: float in [5.02, 10.5]:
		k.b(0, y, 0.08, 6.1, 0.12, 0.2, &"slab_pale", 0.0, true)
	for i in 3:
		var x := -1.9 + i * 1.9
		var live := i == 2
		var mat := &"lamp_warm" if live else &"slab_pale"
		k.b(x, 8.2, 0.14, 0.16, 1.9, 0.06, mat, 0.0, true)
		k.b(x, 5.7, 0.14, 0.16, 1.5, 0.06, mat, 0.0, true)
		for y: float in [7.2, 8.2]:
			k.drum(Vector3(x, y, 0.16), 0.17, 0.08, mat, 1, 14)
		k.bar(Vector3(x, 7.2, 0.18), Vector3(x + (0.0 if live else 0.66), 8.2 if live else 8.0, 0.18), 0.06, mat, 0.12)
		k.drum(Vector3(x, 10.1, 0.14), 0.32, 0.08, &"pipe_brass", 1, 18)
		k.drum(Vector3(x, 10.1, 0.17), 0.22, 0.08, mat, 1, 18)
	k.b(0.95, 5.62, 0.14, 2.06, 0.16, 0.06, &"lamp_warm", 0.0, true)
	k.b(0, 4.3, 0.14, 0.16, 1.48, 0.06, &"lamp_warm", 0.0, true)
	# Over the way in, for the look back: the glazed relay loft with its copper combs.
	k.at(Vector3(0, 0, -0.5), PI)
	k.b(0, 5.1, 0.4, 5.9, 5.4, 0.8, &"paint_blue", 0.0, true)
	for row in 3:
		for i in 5:
			k.b(-2.24 + i * 1.12, 5.6 + row * 1.6, 0.82, 0.96, 1.3, 0.05, &"pane_cool" if (row + i) % 4 else &"glass_dark", 0.0, true)
	for x: float in [-1.4, 0.0, 1.4]:
		for i in 4:
			k.pipe(Vector3(x - 0.24 + i * 0.16, 5.12, 0.5), Vector3(x - 0.24 + i * 0.16, 4.5 - 0.1 * i, 0.5), 0.035, &"pipe_brass", 6)
	k.b(0, 5.0, 0.5, 6.2, 0.14, 1.0, &"steel", 0.0, true)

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

# ---- floor and furniture ----------------------------------------------------------------------------------------------
## Laid fields instead of guide lines: blue at both doors, sand between the plinths, steel lids where the cables cross.
func _floors() -> void:
	Ground.coat(self, &"floor_worn", -13.2, -8.7, -9.8, -0.6, 0.003)
	for w: Array in [[0.2, -3.2, 4.6, 1.2, 1.5], [-3.4, -10.4, 3.4, 1.0, 0.7], [0.4, -21.4, 5.0, 1.1, 1.5], [0.2, -35.4, 5.0, 1.1, 1.5], [-0.6, -47.2, 4.4, 1.2, 1.7], [0.3, -53.0, 4.0, 1.3, 1.5], [9.8, -20.0, 5.0, 0.9, 1.5]]:
		Ground.wear(self, Vector3(w[0], 0.008, w[1]), w[2], w[3], w[4])
	for q: Array in [[4.6, -11.6, 1.2], [6.4, -22.2, 0.9], [-4.4, -33.8, 1.1], [8.9, -47.4, 1.3]]:
		Ground.oil(self, Vector3(q[0], 0, q[1]), q[2], q[0])
	var lids := HallKit.new(self)
	for q: Array in [[&"floor_hatch", -4.6, -3.6, 0.2], [&"floor_drain", 4.4, -4.0, 0.0], [&"floor_hatch", 5.2, -52.4, -0.3], [&"floor_drain", -5.6, -51.6, 0.0]]:
		lids.at(Vector3(q[1], 0, q[2]), q[3])
		lids.draw(q[0])
	for z: float in [-10.2, -31.2, -45.4]:
		HallKit.inlay(self, 8.5, 11.7, z - 2.0, z + 2.0, 0.0, 0.8, [&"slab_pale", &"floor_worn"], true)
	for z: float in [-15.0, -24.0, -33.0, -42.0]:
		Ground.coat(self, &"floor_worn", -12.9, -8.7, z - 2.6, z + 2.6, 0.003)
	for d: Array in [[-7.6, -9.0, 11.8], [-20.4, -8.6, 6.4], [-22.0, 1.4, 11.8], [-34.6, -8.6, 11.8], [-37.6, -8.6, 2.6], [-49.4, -5.4, 11.8]]:
		var w: float = d[2] - d[1]
		vbox(Vector3((d[1] + d[2]) * 0.5, 0.004, d[0]), Vector3(w, 0.012, 0.8), &"steel_light")
		for i in int(w / 1.4):
			for z: float in [-0.3, 0.3]:
				vcyl(Vector3(d[1] + 0.7 + i * 1.4, 0.016, d[0] + z), 0.05, 0.01, &"trim", 6)
	var n := HallKit.new(self)                             # numbers of the sets beside their stairs, 1.4 m high
	for i in 3:
		var side := -1.0 if i == 1 else 1.0
		n.at(Vector3(side * 0.15, 0, -9.6 - i * 14.0))
		_figure(n, 0, -0.62)
		_figure(n, i + 1, 0.62)

func _figure(k: HallKit, n: int, x: float) -> void:
	const SEG := {0: "abcdef", 1: "bc", 2: "abged", 3: "abgcd"}
	const AT := {"a": [0, -0.62, 1], "b": [0.34, -0.31, 0], "c": [0.34, 0.31, 0], "d": [0, 0.62, 1], "e": [-0.34, 0.31, 0], "f": [-0.34, -0.31, 0], "g": [0, 0, 1]}
	for c_: String in SEG[n]:
		var s: Array = AT[c_]
		k.b(x + s[0], 0.006, s[1], 0.5 if s[2] else 0.18, 0.006, 0.18 if s[2] else 0.5, &"paint_white")

## Cover and furniture at once: foot, body, slab on top. Returns the kit standing at its foot.
func _desk(p: Vector3, size: Vector3, body: StringName, top: StringName) -> HallKit:
	var k := HallKit.new(self)
	k.at(p)
	_prop_cols[_cols.size()] = true
	cover_col(p, size)
	k.contact(size.x + 0.3, size.z + 0.3)
	k.b(0, 0, 0, size.x - 0.12, 0.13, size.z - 0.12, &"trim")
	k.b(0, 0.13, 0, size.x - 0.05, size.y - 0.21, size.z - 0.05, body)
	k.b(0, size.y - 0.08, 0, size.x, 0.08, size.z, top)
	return k

## Row of porcelain fuses in a slot of the lid, the last one lit where the circuit lives.
func _fuses(k: HallKit, y: float, n: int, step: float, lit: bool, along_z := false) -> void:
	for i in n:
		var o := (i - (n - 1) * 0.5) * step
		var p := Vector3(0, y, o) if along_z else Vector3(o, y, 0)
		k.cyl(p.x, y, p.z, 0.1, 0.2, &"slab_pale", 10)
		k.cyl(p.x, y + 0.2, p.z, 0.07, 0.07, &"lamp_warm" if lit and i == n - 1 else &"pipe_brass", 10)

func _doors(k: HallKit, size: Vector3, n: int, mat: StringName) -> void:
	for s: float in [-1.0, 1.0]:
		for i in n:
			var x := (i + 0.5) * size.x / n - size.x * 0.5
			k.b(x, 0.22, s * (size.z * 0.5 - 0.01), size.x / n - 0.14, size.y - 0.44, 0.05, mat, 0.0, true)
			k.b(x + size.x / n * 0.28, size.y * 0.5, s * (size.z * 0.5 + 0.03), 0.05, 0.22, 0.04, &"steel_light", 0.0, true)

func _service() -> void:
	var size := Vector3(1.8, 1.12, 1.3)
	var k: HallKit
	_cable_drum(Vector3(-2.9, 0, -7.2), 0.5, [Vector3(-1.6, 0, -8.4), Vector3(0.6, 0, -9.4), Vector3(1.7, 0, -11.6), Vector3(2.0, 1.1, -13.0)])
	# Operator's desk: three meters on a slanted hood, two needles down, the third stands.
	size = Vector3(3.0, 0.98, 1.45)
	k = _desk(Vector3(-2.9, 0, -14), size, &"paint_blue", &"steel")
	_doors(k, size, 3, &"paint_green")
	k.taper(0, 0.98, -0.28, 2.9, 0.8, 2.9, 0.24, 0.5, &"paint_blue", 0.0, false, Vector3(0, 0, -0.24))
	for i in 3:
		var turn := Basis(Vector3.RIGHT, -0.8)
		var o := Vector3(-0.92 + i * 0.92, 1.24, -0.18)
		for d: Array in [[0.3, &"pipe_brass", 0.02], [0.25, &"lamp_warm" if i == 2 else &"slab_pale", 0.05]]:
			vcyl(k.xf * (o + turn * Vector3(0, 0, d[2])), d[0], 0.05, d[1], 18, turn * _shaft_basis)
		var hand := turn * Vector3(0.02 if i == 2 else -0.17, 0.2 if i == 2 else -0.08, 0)
		k.bar(o + turn * Vector3(0, 0, 0.12), o + hand + turn * Vector3(0, 0, 0.12), 0.03, &"paint_red", 0.04)
	for i in 6:
		k.cyl(-1.2 + i * 0.48, 0.98, 0.5, 0.05, 0.1, &"pipe_brass" if i % 2 else &"paint_red", 8)
	light(Vector3(-3.2, 2.6, -13.4), 4.8, 2.2, Color("ffaf53"))
	# Main breaker, both bars down; the section switch of 03 stands up.
	size = Vector3(3.0, 1.2, 1.4)
	for up in 2:
		k = _desk(Vector3(-2.85, 0, -42) if up else Vector3(2.95, 0, -28), size, &"paint_green" if up else &"paint_blue", &"steel")
		_doors(k, size, 3, &"paint_blue" if up else &"paint_green")
		_fuses(k, 1.2, 5, 0.52, up == 1)
		for x: float in [-1.3, 1.3]:
			k.bar(Vector3(x, 1.2, 0.35), Vector3(x, 1.95 if up else 1.3, 0.35 if up else 1.0), 0.07, &"paint_ochre" if up else &"pipe_brass")
		k.bar(Vector3(-1.36, 1.95 if up else 1.3, 0.35 if up else 1.0), Vector3(1.36, 1.95 if up else 1.3, 0.35 if up else 1.0), 0.1, &"paint_ochre" if up else &"paint_red")
	_transformer(Vector3(-3.0, 0, -48.6), 0.0, false)
	_transformer(Vector3(-4.7, 0, -54.2), 0.0, false)
	_transformer(Vector3(4.7, 0, -54.2), 0.0, true)
	# Beside the plinths, east: bolts of the open lid, oil pump, exciter, takeoff of 03.
	size = Vector3(2.2, 1.17, 2.2)
	k = _desk(Vector3(7.1, 0, -7.8), size, &"paint_blue", &"wood")
	_doors(k, size, 2, &"paint_blue")
	for i in 5:
		for j in 4:
			if (i * 3 + j) % 7:
				k.cyl(-0.8 + i * 0.4, 1.17, -0.66 + j * 0.44, 0.06, 0.34, &"steel_light", 8)
	k = _desk(Vector3(7.1, 0, -20.2), Vector3(2.2, 0.7, 2.2), &"paint_blue", &"steel")
	k.drum(Vector3(0, 1.02, 0), 0.42, 1.8, &"paint_blue", 0, 16)
	for x: float in [-0.6, 0.0, 0.6]:
		k.drum(Vector3(x, 1.02, 0), 0.46, 0.1, &"pipe_brass", 0, 16)
	for x: float in [-0.7, 0.7]:
		k.pipe(Vector3(x, 0.7, 0.9), Vector3(x, 1.3, 0.9), 0.09, &"pipe_brass")
		k.pipe(Vector3(x, 1.3, 0.9), Vector3(x, 1.3, 0.3), 0.09, &"pipe_brass")
	_transformer(Vector3(7.1, 0, -35.9), PI * 0.5, true)
	for q: Array in [[-48.2, &"paint_green", true]]:
		k = _desk(Vector3(7.1, 0, q[0]), size, q[1], &"steel")
		_doors(k, size, 2, &"paint_blue")
		for i in 3:
			k.b(-0.6 + i * 0.6, 1.17, 0, 0.36, 0.1 + 0.08 * i, 1.7, &"paint_ochre" if q[2] and i == 2 else &"pipe_brass")
	# West, below the gallery's edge: spare blades, split bearing, feed box, relay block.
	size = Vector3(1.0, 1.0, 2.6)
	k = _desk(Vector3(-6.6, 0, -7), size, &"paint_blue", &"wood")
	for i in 3:
		for j in 6:
			k.bar(Vector3(-0.1, 1.04 + 0.03 * j, -0.85 + i * 0.85), Vector3(0.28 - 0.12 * j, 1.1 + 0.03 * j, -0.5 + i * 0.85 - 0.04 * j), 0.05, &"pipe_brass" if i != 1 else &"steel_light", 0.12)
	k = _desk(Vector3(-6.6, 0, -19.6), size, &"paint_green", &"wood")
	for z: float in [-0.6, 0.6]:
		for i in 7:
			var a := PI * i / 6.0
			k.b(cos(a) * 0.32, 1.0, z + sin(a) * 0.32, 0.2, 0.22, 0.2, &"pipe_brass", -a)
	_transformer(Vector3(-6.7, 0, -36), PI * 0.5, false)
	_cable_drum(Vector3(-6.6, 0, -48.8), 1.4, [Vector3(-5.2, 0, -47.6), Vector3(-3.6, 0, -45.2), Vector3(-1.0, 0, -44.0), Vector3(1.6, 0, -43.6), Vector3(1.9, 1.1, -43.2)])
	# What the two switches feed: thick cable from their feet to the plinths.
	for run: Array in [[Vector3(2.95, 0, -28.7), Vector3(1.6, 0, -30.2), Vector3(-0.4, 0, -30.6), Vector3(-1.8, 0, -30.4)], [Vector3(-2.85, 0, -42.7), Vector3(-1.2, 0, -40.4), Vector3(0.6, 0, -40.2), Vector3(1.8, 0, -40.6)]]:
		_cable(run)
	# Radiators of the cooling circuit along the east wall, one bay left for the switch cabinet.
	for i in 7:
		var z := -10.5 - i * 7.0
		if i == 2:
			continue
		var bank := HallKit.new(self)
		bank.at(Vector3(12.9, 0, z), -PI * 0.5)
		_prop_cols[_cols.size()] = true
		cover_col(Vector3(12.9, 0, z), Vector3(1.1, 1.25, 3.0))
		bank.b(0, 0, 0, 3.0, 0.16, 1.0, &"trim")
		for j in 11:
			bank.b(-1.35 + j * 0.27, 0.16, 0, 0.13, 1.0, 1.0, &"paint_blue" if j % 5 else &"steel_light")
		bank.b(0, 1.13, 0, 3.0, 0.12, 0.7, &"steel")
		for x: float in [-1.2, 1.2]:
			bank.pipe(Vector3(x, 1.2, -0.3), Vector3(x, 1.7, -0.3), 0.08, &"pipe_brass")
			bank.pipe(Vector3(x, 1.7, -0.3), Vector3(x, 1.7, -0.6), 0.08, &"pipe_brass")
		bank.cyl(0, 1.25, 0, 0.12, 0.1, &"lamp_warm" if i > 4 else &"paint_red", 10)
	hazard_scene(&"electric_closed", Vector3(13.2, 0, -24.5), -PI * 0.5)
	DressB.extinguisher(self, false, 13.5, -1.0, -27.0)
	DressB.junction_box(self, false, 13.5, -1.0, -22.4, 1.4)
	var goods := HallKit.new(self)
	for g: Array in [[&"lockers", -10.5], [&"bench", -17.5], [&"rack", -24.5], [&"bottles", -31.5], [&"bench", -38.5], [&"lockers", -45.5]]:
		goods.put(g[0], Vector3(-13.0, 0, g[1]), PI * 0.5)
	barrel(Vector3(-7.4, 0, -17.2))
	barrel(Vector3(10.4, 0, -33.8))
	for x: float in [-5.3, 5.3]:
		slot(Vector3(x, 0, -12.35 if x < 0.0 else -26.35), &"flank")
	slot(Vector3(10.3, 0, -29))
	slot(Vector3(-5.4, 0, -44.4))
	slot(Vector3(6.6, 0, -50.7))

func _cable(points: Array) -> void:
	for off: float in [0.0, 0.17]:
		for i in points.size() - 1:
			var d := Vector3(off, 0.07, off * 0.6)
			vpipe((points[i] as Vector3) + d, (points[i + 1] as Vector3) + d, 0.07, &"cable", 8)
			vcyl((points[i + 1] as Vector3) + d - Vector3.UP * 0.07, 0.075, 0.14, &"cable", 8)

## Drum of thick cable, its end laid out to the machine it was meant for.
func _cable_drum(p: Vector3, yaw: float, points: Array) -> void:
	var k := HallKit.new(self)
	k.at(p, yaw)
	_prop_cols[_cols.size()] = true
	_col_xf(k.xf.translated_local(Vector3(0, 0.8, 0)), Vector3(1.6, 1.6, 1.1), false)
	for s: float in [-1.0, 1.0]:
		_covers.append(k.xf * Vector3(0, 0, s * 1.35))
		k.drum(Vector3(0, 0.82, s * 0.48), 0.82, 0.08, &"paint_ochre", 1, 20)
		k.drum(Vector3(0, 0.82, s * 0.53), 0.7, 0.04, &"wood_old", 1, 20)
		k.drum(Vector3(0, 0.82, s * 0.55), 0.2, 0.08, &"steel_light", 1, 12)
		k.b(s * 0.7, 0, 0, 0.3, 0.2, 1.2, &"trim")
	for i in 6:
		k.drum(Vector3(0, 0.82, -0.36 + i * 0.145), 0.6, 0.12, &"cable", 1, 18)
	_cable([k.xf * Vector3(0.55, 0.05, 0.2)] + points)

## Transformer: ribbed body, three porcelain horns. live: a lit eye in its panel.
func _transformer(p: Vector3, yaw: float, live: bool) -> void:
	var k := HallKit.new(self)
	k.at(p, yaw)
	_prop_cols[_cols.size()] = true
	_col_xf(k.xf.translated_local(Vector3(0, 0.62, 0)), Vector3(2.3, 1.24, 1.3), false)
	for s: float in [-1.0, 1.0]:
		_covers.append(k.xf * Vector3(0, 0, s * 1.45))
	k.contact(2.6, 1.6)
	k.b(0, 0, 0, 2.3, 0.16, 1.2, &"trim")
	k.b(0, 0.16, 0, 1.9, 1.0, 0.8, &"paint_green")
	for i in 9:
		for s: float in [-1.0, 1.0]:
			k.b(-0.84 + i * 0.21, 0.24, s * 0.52, 0.09, 0.84, 0.26, &"paint_green" if i % 2 else &"steel_light")
	k.b(0, 1.14, 0, 2.1, 0.1, 1.0, &"steel")
	for x: float in [-0.62, 0.0, 0.62]:
		for j in 4:
			k.cyl(x, 1.24 + j * 0.11, 0, 0.15 - 0.05 * (j % 2), 0.11, &"slab_pale", 12)
		k.cyl(x, 1.68, 0, 0.05, 0.14, &"pipe_brass", 8)
	for s: float in [-1.0, 1.0]:
		k.b(s * 1.0, 0.3, 0, 0.12, 0.7, 0.6, &"steel")
		k.drum(Vector3(s * 1.08, 0.8, 0), 0.1, 0.06, &"lamp_warm" if live else &"cable", 0, 12)

## Three copper bars under the roof from the switch of 03 to every set and to the wall over the door: the vein of the whole house.
func _busbars() -> void:
	for i in 3:
		var x := 1.3 + i * 0.62
		var y := 8.1 + 0.24 * i
		vbar(Vector3(x, y, -55.2), Vector3(x, y, -1.4), 0.14, &"pipe_brass" if i < 2 else &"paint_ochre", 0.3)
		for n in 7:
			var z := -7.0 - n * 7.0
			for j in 3:
				vcyl(Vector3(x, y + 0.18 + j * 0.13, z), 0.16 - 0.05 * (j % 2), 0.13, &"slab_pale", 12)
			vbar(Vector3(x, y + 0.56, z), Vector3(x, H - 1.5, z), 0.07, &"steel")
		for q: Array in [[6.15, -17.2], [-6.15, -30.4], [6.15, -45.6]]:
			var end := Vector3(q[0] + (i - 1) * 0.4, 5.9 if i != 1 else 6.1, q[1])
			vbar(Vector3(x, y, end.z), Vector3(end.x, y, end.z), 0.1, &"pipe_brass" if i < 2 else &"paint_ochre", 0.2)
			vbar(Vector3(end.x, y, end.z), end, 0.1, &"pipe_brass" if i < 2 else &"paint_ochre", 0.2)
			vcyl(end - Vector3.UP * 0.3, 0.14, 0.3, &"slab_pale", 12)
	for n in 7:
		vbar(Vector3(0.9, H - 1.5, -7.0 - n * 7.0), Vector3(3.0, H - 1.5, -7.0 - n * 7.0), 0.1, &"steel")
