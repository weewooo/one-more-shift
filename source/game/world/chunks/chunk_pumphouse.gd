extends ChunkBase
## Pump hall after the flood, "High Water": the last of three pumps seized, the dive crew set their bell down short of the
## bridge and fled up the gallery stair. The rescue boat lay down on the concrete as the water ran off. A pale mineral lip at
## 1.1 m on every wall, pier and tank shows how high it stood.
## Three ways: the floor between bell, air banks and strainers, the pump pit in the west, the gallery and its bridge at 4 m.

const DressB := preload("res://game/world/chunks/dress_b.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Paint := preload("res://game/world/chunks/room_paint.gd")
const L := 52.0
const H := 13.0
const PIT := -1.4
const DECK := 4.0
const TIDE := 1.1
const WARM := Color("ffd7a0")
const COOL := Color("bcdcff")
var kit: HallKit

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.9, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"factory"

func _layout() -> void:
	set_bounds(-14, 14, PIT - 0.5, H + 0.5, -L, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -L))
	kit = HallKit.new(self)
	_shell()
	_tide()
	_water()
	_pump_line()
	_gallery()
	_switchboard()
	_dyn_specs.append({"kind": &"steam_jet", "pos": Vector3(13.45, DECK + 1.1, -16), "yaw": -PI * 0.5})
	_footbridge()
	_crane()
	_dive()
	_under_gallery()
	_walls()
	alt("gallery")
	alt("pump_trench")
	for p: Vector3 in [Vector3(-1.7, 0, -8.7), Vector3(3.45, 0, -15.25), Vector3(-0.9, 0, -21.8), Vector3(2.6, 0, -26), Vector3(-1.8, 0, -31.2), Vector3(2.95, 0, -39.4), Vector3(-0.85, 0, -44.2), Vector3(4.45, 0, -44.1)]:
		slot(p, &"ground")
	for z: float in [-20, -26, -32]:
		slot(Vector3(-5.42, PIT, z), &"flank")
	for p: Vector3 in [Vector3(7.7, DECK, -15), Vector3(7.7, DECK, -26), Vector3(7.5, DECK, -36.5)]:
		slot(p, &"elevated")
	barrel(Vector3(-2.62, 0, -17.4))
	barrel(Vector3(8.35, 0, -25))
	barrel(Vector3(3.3, 0, -36.98))
	hazard(Vector3(-4.75, 0, -50.95), &"spikes")
	reverb(Vector3(0, 5.8, -26), Vector3(28, 15, L), &"hall")

func _build_spec(s: Dictionary) -> void:
	if s.kind == &"steam_jet":
		preload("res://game/world/hazards/steam_jet.gd").mount(_dyn, s.pos, s.yaw)
	else:
		super._build_spec(s)

func _shell() -> void:
	floor_(-14, 14, -10, 0, 0, &"concrete_dark", 1.2)
	floor_(-14, 14, -L, -42, 0, &"concrete_dark", 1.2)
	floor_(-14, -11.8, -42, -10, 0, &"concrete_dark", 1.2)
	floor_(-3.6, 14, -42, -10, 0, &"concrete_dark", 1.2)
	# Sun through three roof lights: it crosses the pit, the road and the bell as hard bars.
	HallKit.open_roof(self, -14, 14, -L, 0, H + 0.5, &"corrugated", 0.5,
		[Rect2(-11.5, -12.5, 9.0, 6.0), Rect2(-9.5, -25.5, 9.0, 6.5), Rect2(-11.5, -39.0, 9.0, 6.5)])
	for inward: float in [-1.0, 1.0]:
		var z := -0.25 if inward < 0 else -L + 0.25
		wall_z(z, -8, 8, 0, H, [0.0], &"concrete_dark")
		ChunkDress.door_surround(self, 0, z + inward * 0.25, inward, 0, DOOR_W, DOOR_H, inward > 0)
		DressB.wall_lamp(self, Vector3(0, 4.65, z + inward * 0.25), Vector3(0, 0, inward))
		for x: float in [-7.8, -4.9, -2.3, 2.3, 4.9, 7.8]:
			vbox(Vector3(x, 0, z + inward * 0.33), Vector3(0.34, H, 0.2), &"trim")
		for y: float in [5.2, 10.2]:
			vbox(Vector3(0, y, z + inward * 0.31), Vector3(15.8, 0.22, 0.12), &"steel")
		for x: float in [-3.6, 3.6]:
			ChunkDress.bay_window_cool(self, Vector3(x, 8.0, z + inward * 0.25), 2.2, 3.0, Vector3(0, 0, inward), int(x))
		for s: float in [-1.0, 1.0]:
			var a := Vector3(s * 8, 0, z)
			var b := Vector3(s * 13.75, 0, z + inward * 5.75)
			var turn := Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z))
			var mid := (a + b) * 0.5
			boxx(Transform3D(turn, mid + Vector3.UP * H * 0.5), Vector3(0.5, H, a.distance_to(b)), &"concrete_dark", true)
			var face := mid + Vector3(-s, 0, inward).normalized() * 0.25
			_tide_band(face, turn, a.distance_to(b))
			for y: float in [5.2, 10.2]:
				vboxc(face + Vector3.UP * y, Vector3(0.16, 0.22, a.distance_to(b)), &"steel", turn)
			for k: float in [-2.2, 0.0, 2.2]:
				vboxc(face + turn.z * k + Vector3.UP * H * 0.5, Vector3(0.24, H, 0.3), &"trim", turn)
	for s: float in [-1.0, 1.0]:
		wall_x(s * 13.75, -46, -6, 0, H, [], &"concrete_dark")
		ChunkDress.side_wall(self, s * 13.5, -s, -46, -6, 0, H, &"wall_drowned", TIDE - 0.06, 10)
		_tide_band(Vector3(s * 13.5, 0, -26), Basis.IDENTITY, 40.0, false)
		for z: float in [-11, -21, -31, -41]:
			ChunkDress.bay_window_cool(self, Vector3(s * 13.5, 9.2, z), 7.6, 3.0, Vector3.LEFT * s, int(-z))
	for z: float in [-7, -16, -26, -36, -45]:
		ChunkDress.truss_span(self, -13.5, 13.5, z, H, 1.45)
		for x: float in [-4.6, 4.6]:
			anchor(Vector3(x, 11.55, z))

## Everything below the lip was under water: dark dado, and a chipped mineral seam in pale pieces.
func _tide_band(face: Vector3, turn: Basis, length: float, dado := true) -> void:
	if dado:
		vboxc(face + Vector3.UP * TIDE * 0.5, Vector3(0.11, TIDE, length), &"wall_drowned", turn)
	var at := -length * 0.5
	var i := 0
	while at < length * 0.5 - 0.3:
		var piece := minf([1.9, 0.8, 2.6, 1.3, 3.1][i % 5], length * 0.5 - at - 0.05)
		vboxc(face + turn.z * (at + piece * 0.5) + Vector3.UP * (TIDE + 0.012 * (i % 3)), Vector3(0.3, [0.075, 0.05, 0.09][i % 3], piece), &"slab_pale", turn)
		at += piece + [0.22, 0.5, 0.14][i % 3]
		i += 1

func _ring(p: Vector3, size: float, foot := 0.0) -> void:
	vbox(Vector3(p.x, foot, p.z), Vector3(size + 0.05, TIDE - foot, size + 0.05), &"wall_drowned")
	vbox(Vector3(p.x, TIDE - 0.03, p.z), Vector3(size + 0.12, 0.07, size + 0.12), &"slab_pale")

func _tide() -> void:
	# Lime fans under the roof drains and wide wet brush planes: no bay of the high walls stays blank.
	for s: float in [-1.0, 1.0]:
		var o := Vector3(s * 13.5, 0, 0)
		var u := Vector3.FORWARD if s < 0.0 else Vector3.BACK
		for i in 4:
			var at := (11.0 + i * 10.0) * (1.0 if s < 0.0 else -1.0)
			Paint.poly(self, o, u, Vector3.UP, PackedVector2Array([Vector2(at - 3.9, 1.2), Vector2(at - 1.6, 1.2), Vector2(at - 0.4, 3.1), Vector2(at + 0.3, 6.9), Vector2(at - 1.1, 7.4), Vector2(at - 2.4, 5.2), Vector2(at - 3.2, 4.7)]), &"wall_drowned", 0.008)
			Paint.poly(self, o, u, Vector3.UP, PackedVector2Array([Vector2(at + 1.6, 1.2), Vector2(at + 3.6, 1.2), Vector2(at + 3.3, 2.6), Vector2(at + 3.7, 4.4), Vector2(at + 2.9, 7.5), Vector2(at + 2.3, 7.5), Vector2(at + 2.2, 3.9)]), &"concrete", 0.008)
			Paint.poly(self, o, u, Vector3.UP, PackedVector2Array([Vector2(at + 2.2, 2.1), Vector2(at + 2.45, 1.3), Vector2(at + 2.95, 1.3), Vector2(at + 3.1, 2.3), Vector2(at + 2.75, 4.6), Vector2(at + 2.6, 6.8)]), &"slab_pale", 0.012)
		for z: float in [-6.6, -16.6, -25.4, -36.6, -45.4]:
			ChunkDress.pipe_collars(self, Vector3(s * 13.2, 0.4, z), Vector3(s * 13.2, 12.6, z), 0.13, &"trim_light", 3.0)
			vcyl(Vector3(s * 13.2, 0, z), 0.2, 0.42, &"trim", 10)

func _water() -> void:
	# A film over the pit floor that creeps a little way up both ramps, one deep step darker than the concrete.
	vboxc(Vector3(-7.7, PIT + 0.02, -26), Vector3(8.18, 0.04, 18.36), &"flood")
	for end: float in [-1, 1]:
		var z := -26 + end * 9.22
		for i in 6:
			var x := -11.6 + i * 1.36
			vboxc(Vector3(x + 0.55, PIT + 0.045, z + end * 0.03 * (i % 2)), Vector3([1.2, 0.8, 1.3][i % 3], 0.012, 0.09), &"slab_pale")
	for i in 14:
		var at := Vector3(-10.9 + 6.3 * fmod(i * 0.618, 1.0), PIT + 0.04, -17.8 - i * 1.22)
		Paint.poly(self, at, Paint.FLOOR_U, Paint.FLOOR_V, Paint.blob(1.7 - 0.05 * i, 0.16, 500 + i, 0.25 * ((i % 3) - 1), 0.3), &"glaze_pale" if i % 3 else &"glaze_mid", 0.006)
	# What ran off: sheets on the hall floor, all of them drain towards the pit.
	for p: Array in [[1.6, -4.4, 9.5, 5.6], [-7.6, -4.2, 6.0, 4.2], [-0.2, -12.8, 6.2, 5.6], [0.9, -22.4, 7.6, 6.4], [-1.2, -29.0, 4.4, 6.6], [2.3, -35.6, 5.6, 5.4], [-0.3, -43.6, 5.8, 5.0], [9.6, -17.2, 6.6, 8.6], [9.4, -30.4, 6.8, 9.6],
			[9.8, -45.2, 6.0, 5.4], [-8.4, -46.6, 7.8, 5.2], [10.4, -4.6, 4.6, 4.4], [-12.65, -26, 1.5, 22.0]]:
		var n := int(absf(p[0] * 13.0 + p[1] * 7.0))
		Paint.patch(self, p[0], p[1], p[2], p[3], 0, &"concrete_wet", n, 0.0, 0.004, 0.14)
		Paint.patch(self, p[0] - 0.2, p[1] - 0.2, p[2] * 0.62, p[3] * 0.55, 0, &"flood", n + 1, 0.3, 0.008, 0.18)
		for k in 3:
			Paint.patch(self, p[0] + (k - 1) * p[2] * 0.13, p[1] + (k - 1) * p[3] * 0.12, p[2] * 0.22, 0.09, 0, &"glaze_pale", n + 2 + k, 0.2, 0.0145, 0.3)
	# The boat slid to its place: one forked tongue of runoff, two skid marks.
	Paint.ribbon(self, Vector3.ZERO, Paint.FLOOR_U, Paint.FLOOR_V, PackedVector2Array([Vector2(2.2, 6.6), Vector2(-0.4, 7.7), Vector2(-2.8, 9.2), Vector2(-4.4, 9.8)]), PackedFloat32Array([0.9, 0.7, 0.55, 0.15]), &"flood", 0.01)
	for x: float in [2.4, 3.7]:
		Paint.ribbon(self, Vector3.ZERO, Paint.FLOOR_U, Paint.FLOOR_V, PackedVector2Array([Vector2(x - 1.4, 9.6), Vector2(x - 0.5, 8.1), Vector2(x, 6.8)]), PackedFloat32Array([0.02, 0.09, 0.13]), &"slab_pale", 0.014)

func _pump_line() -> void:
	floor_(-11.8, -3.6, -35, -17, PIT, &"concrete_wet")
	for x: float in [-11.95, -3.45]:
		box(Vector3(x, PIT, -26), Vector3(0.3, -PIT, 32), &"concrete")
		DressD.guard(self, Vector3(x, 0, -17), Vector3(x, 0, -35))
	for pair in [[-17, -10], [-35, -42]]:
		ramp(Vector3(-7.7, PIT, pair[0]), Vector3(-7.7, 0, pair[1]), 8.2, &"concrete_wet", 0.65)
	# A common rising main runs along the west wall and into the header tank.
	var tank := Vector3(-9.0, 0, -7.8)
	ChunkDress.wall_pipe(self, -13.5, 1, 5.35, -39.5, tank.z, 0.33, &"steel_light", 0.37)
	cover_col(tank, Vector3(3.0, 4.45, 3.0))
	ChunkDress.tank_caged(self, tank, 3.0, 4.45, &"panel_green")
	for y: float in [0.6, 2.2, 3.7]:
		vcyl(tank + Vector3.UP * y, 1.36, 0.1, &"pipe_brass", 20)
	_ring(tank, 3.0)
	var outlet := tank + Vector3(0.65, 5.35, 0)
	ChunkDress.pipe_collars(self, outlet, Vector3(-12.8, 5.35, tank.z), 0.24, &"steel")
	DressB.pipe_joint(self, outlet, 0.24, &"pipe_brass")
	vpipe(Vector3(-12.8, 5.35, -39.5), Vector3(-13.5, 5.35, -39.5), 0.33, &"steel_light")
	for z: float in [-20.5, -26.0, -31.5]:
		_pump(z)
		DressB.wall_lamp(self, Vector3(-13.5, 2.6, z), Vector3.RIGHT)
	_lamp(Vector3(-7, 3.25, -24), 11.4, &"lamp_cool", COOL, 8.0, 2.4)

## Motor, drive coupling and cast pump casing share one skid. Three risers feed the same header.
func _pump(z: float) -> void:
	var base := Vector3(-9.2, PIT, z)
	cover_col(base, Vector3(4.2, 1.95, 2.0))
	vbox(base, Vector3(4.2, 0.28, 2.0), &"concrete")
	for x in [-10.65, -9.65, -8.1]:
		vbox(Vector3(x, PIT + 0.28, z), Vector3(0.38, 0.53, 1.24), &"trim")
	var motor := Vector3(-11.1, PIT + 1.12, z)
	var axis := Basis(Vector3.FORWARD, PI * 0.5)
	vcyl(motor, 0.58, 1.85, &"paint_green", 16, axis)
	for i in 8:
		vcyl(motor + Vector3.RIGHT * (0.18 + i * 0.19), 0.625, 0.06, &"trim_light", 16, axis)
	var housing := Vector3(-8.08, PIT + 1.12, z)
	vpipe(motor + Vector3.RIGHT * 1.85, housing, 0.22, &"steel_light")
	vcyl(housing - Vector3.RIGHT * 0.54, 0.82, 1.08, &"paint_blue", 16, axis)
	vcyl(housing + Vector3.RIGHT * 0.54, 0.66, 0.12, &"steel", 16, axis)
	vcyl(housing + Vector3.RIGHT * 0.66, 0.36, 0.2, &"trim_light", 16, axis)
	var elbow := Vector3(housing.x, 5.35, z)
	var mid := Vector3(-12.8, 5.35, z)
	ChunkDress.pipe_collars(self, housing, elbow, 0.24, &"steel_light", 1.65)
	ChunkDress.pipe_collars(self, elbow, mid, 0.24, &"steel_light")
	DressB.pipe_joint(self, elbow, 0.24, &"steel")
	DressB.pipe_joint(self, mid, 0.31, &"steel")
	colbox(Vector3(housing.x, PIT + 1.95, z), Vector3(0.48, 5.35 - PIT - 1.95, 0.48))
	colbox(elbow.lerp(mid, 0.5) + Vector3.DOWN * 0.24, Vector3(elbow.distance_to(mid), 0.48, 0.48))
	var stem := Vector3(housing.x, 0.85, z)
	vpipe(stem, stem + Vector3.RIGHT * 0.52, 0.075, &"steel")
	vcyl(stem + Vector3.RIGHT * 0.52, 0.24, 0.055, &"paint_red", 12, axis)

## Enamel shade on a rod from the trusses.
func _lamp(p: Vector3, top: float, glow: StringName, color: Color, range_: float, energy: float) -> void:
	vbar(p + Vector3.UP * 0.35, Vector3(p.x, top, p.z), 0.05, &"trim")
	vcyl(p + Vector3.UP * 0.06, 0.5, 0.3, &"panel_green", 14, Basis.IDENTITY, 0.14)
	vcyl(p, 0.36, 0.07, glow, 12)
	light(p + Vector3.DOWN * 0.3, range_, energy, color)

func _gallery() -> void:
	floor_(5.25, 13.5, -40, -12, DECK, &"steel_light", 0.4)
	for ends in [[-3.0, -12.0], [-49.0, -40.0]]:
		stairs(Vector3(7.7, 0, ends[0]), Vector3(7.7, DECK, ends[1]), 2.8, &"steel")
		var z: float = ends[1] + signf(ends[1] - ends[0]) * 0.12
		DressD.guard(self, Vector3(9.3, DECK, z), Vector3(13.4, DECK, z))
		ChunkDress.hazard_edge(self, 6.3, 9.1, z, DECK)
	for span in [[-12, -15.9], [-18.1, -22], [-30, -40]]:
		DressD.guard(self, Vector3(5.34, DECK, span[0]), Vector3(5.34, DECK, span[1]))
	for z in [-12.5, -22, -30, -39.5]:
		pillar(Vector3(5.68, 0, z), 3.6, 0.5, &"paint_blue")
		DressD.column(self, Vector3(5.68, 0, z), 0.5, 3.6)
		ChunkDress.ceiling_beam(self, 5.25, 13.5, z, 3.6, 0.26)
		vbar(Vector3(5.68, 1.95, z), Vector3(7.25, 3.42, z), 0.15, &"steel")
	for z in [-22.15, -29.85]:
		wall_z(z, 5.25, 13.5, DECK, 8, [7.7], &"panel_blue", 0.3)
	window_x(5.45, -29.7, -22.3, DECK, 8, -26, 5.4, 0.9, 3.1, &"panel_blue", 0.4)
	floor_(5.25, 13.5, -30, -22, 8.25, &"steel", 0.25)
	for z in [-24.0, -25.1, -26.2]:
		_kit(Vector3(12.95, DECK, z), &"electrical_cabinet_wide", Vector3(0.43, 1.12, 0.92), true)
		ChunkDress.conduit(self, Vector3(12.95, 5.12, z), Vector3(12.95, 8, z))
	_kit(Vector3(10.3, DECK, -28), &"tool_cart", Vector3(1.27, 0.97, 0.75))
	DressD.strip_light(self, Vector3(8, 8, -26), &"lamp_cool")
	light(Vector3(8, 7.52, -26), 8.0, 1.75, COOL)
	for z in [-17, -35]:
		DressD.strip_light(self, Vector3(7.65, 3.6, z), &"lamp_warm")
		light(Vector3(7.65, 3.15, z), 9.5, 1.9, WARM)

## The stair opposite the steam outlet leads to the dry switchgear bank.
## Three feed rails enter the existing control room below the clerestory.
func _switchboard() -> void:
	var panel := Vector3(13.415, DECK + 1.65, -35.6)
	vboxc(panel, Vector3(0.17, 2.67, 5.36), &"steel")
	for i in 3:
		var z := panel.z + (i - 1) * 1.71
		var cell := Vector3(panel.x - 0.1, panel.y, z)
		vboxc(cell, Vector3(0.07, 2.43, 1.56), &"panel_blue")
		var dial := cell + Vector3(-0.06, 0.49, 0)
		vboxc(dial, Vector3(0.08, 0.69, 1.19), &"trim")
		vboxc(dial + Vector3.LEFT * 0.054, Vector3(0.03, 0.45, 0.92), &"lamp_cool_dim")
		var pin := dial + Vector3(-0.08, -0.22, 0)
		vbar(pin, pin + Vector3(0, 0.38, (i - 1) * 0.29), 0.026, &"trim", 0.047)
		for j in 4:
			vboxc(cell + Vector3(-0.048, -0.83 + j * 0.095, 0), Vector3(0.055, 0.05, 0.98), &"steel_light", Basis(Vector3.BACK, -0.32))
		for j in i + 1:
			vboxc(cell + Vector3(-0.042, -0.14, 0.36 - 0.15 * j), Vector3(0.034, 0.21, 0.075), &"paint_white")
		var bend := Vector3(13.04, 7.59 - i * 0.25, z)
		var lug := Vector3(bend.x, 6.78, z)
		vpipe(lug, Vector3(13.34, lug.y, z), 0.09, &"pipe_brass")
		vpipe(lug, bend, 0.066, &"pipe_brass")
		vpipe(bend, Vector3(bend.x, bend.y, -30.0), 0.066, &"pipe_brass")
	# Ceramic standoffs at the wall penetration, away from the deck and glass.
	for z: float in [-31.9, -30.48]:
		vboxc(Vector3(13.42, 7.34, z), Vector3(0.16, 0.86, 0.21), &"trim")
		for i in 3:
			var joint := Vector3(13.04, 7.59 - i * 0.25, z)
			vpipe(joint, joint + Vector3.RIGHT * 0.33, 0.07, &"paint_white")
			vcyl(joint + Vector3.FORWARD * 0.045, 0.104, 0.09, &"steel", 8, Basis(Vector3.RIGHT, PI * 0.5))

func _kit(base: Vector3, id: StringName, size: Vector3, sideways := false) -> void:
	cover_col(base, size)
	ChunkDress.kit(self, id, base, size, sideways)

func _footbridge() -> void:
	const Z := -17.0
	floor_(-6.1, 5.3, Z - 1.0, Z + 1.0, DECK, &"steel_light", 0.24)
	stairs(Vector3(-5.1, 0, -7.6), Vector3(-5.1, DECK, Z + 1.0), 1.9, &"steel")
	DressD.guard(self, Vector3(-6.0, DECK, Z - 0.92), Vector3(5.2, DECK, Z - 0.92))
	DressD.guard(self, Vector3(-4.0, DECK, Z + 0.92), Vector3(5.2, DECK, Z + 0.92))
	DressD.guard(self, Vector3(-6.02, DECK, Z - 0.9), Vector3(-6.02, DECK, Z + 0.9))
	for z in [Z - 0.86, Z + 0.86]:
		DressB.beam_z(self, 5.0, Z - 0.9, Z + 0.9, DECK - 0.24, 0.24)
		vboxc(Vector3(-0.4, DECK - 0.4, z), Vector3(11.0, 0.32, 0.14), &"paint_ochre")
		for i in 7:
			vboxc(Vector3(-5.2 + i * 1.6, DECK - 0.4, z + signf(z - Z) * 0.075), Vector3(0.09, 0.3, 0.02), &"trim")
	box(Vector3(-3.3, 0, Z), Vector3(0.36, DECK - 0.56, 0.36), &"trim")
	vbox(Vector3(-3.3, 0, Z), Vector3(0.62, 0.5, 0.62), &"concrete_dark")
	for s in [-1.0, 1.0]:
		vbar(Vector3(-3.3, 2.3, Z), Vector3(-3.3 + s * 1.3, DECK - 0.5, Z), 0.12, &"trim")
	slot(Vector3(0.8, DECK, Z), &"elevated")

## The travelling crane that let the bell down. Its hook hangs free: a swing point over the middle of the hall.
func _crane() -> void:
	const Z := -30.5
	for s: float in [-1.0, 1.0]:
		vboxc(Vector3(s * 12.85, 10.1, -26), Vector3(0.36, 0.5, 38), &"trim")
		for z: float in [-9.0, -21.0, -31.0, -43.0]:
			vboxc(Vector3(s * 13.2, 9.6, z), Vector3(0.7, 0.6, 0.4), &"trim")
	for z: float in [Z - 0.8, Z + 0.8]:
		boxc(Vector3(0, 10.55, z), Vector3(26.0, 0.62, 0.34), &"crane_yellow")
		vboxc(Vector3(0, 10.89, z), Vector3(26.0, 0.07, 0.52), &"trim")
	vboxc(Vector3(-1.0, 11.0, Z), Vector3(1.7, 0.6, 2.1), &"trim")
	vcyl(Vector3(-1.0, 10.1, Z), 0.34, 0.55, &"crane_yellow", 14)
	var hook := Vector3(-1.0, 5.75, Z)
	for x: float in [-0.14, 0.14]:
		vbar(Vector3(-1.0 + x, 10.1, Z), hook + Vector3(x, 0.75, 0), 0.035, &"cable")
	box(hook + Vector3.UP * 0.32, Vector3(0.62, 0.6, 0.4), &"pipe_brass")
	vbox(hook + Vector3.UP * 0.5, Vector3(0.66, 0.1, 0.44), &"trim")
	for k in 7:
		var a := lerpf(-0.9, 3.6, k / 7.0)
		var b := lerpf(-0.9, 3.6, (k + 1) / 7.0)
		vbar(hook + Vector3(cos(a) * 0.24, 0.06 + sin(a) * -0.24, 0), hook + Vector3(cos(b) * 0.24, 0.06 + sin(b) * -0.24, 0), 0.1, &"pipe_brass")
	anchor(hook + Vector3.UP * 0.6)
	_lamp(Vector3(0.15, 7.6, -31.6), 10.3, &"lamp_cool", COOL, 10.0, 2.7)

## A prop with its cover box, quarter turns only.
func _put(id: String, p: Vector3, size: Vector3, yaw := 0.0) -> void:
	cover_col(p, size if absf(sin(yaw)) < 0.5 else Vector3(size.z, size.y, size.x))
	_model(id, p, yaw)

func _model(id: String, p: Vector3, yaw := 0.0) -> void:
	Paint.model(self, id, p, yaw)

func _dive() -> void:
	# The bell: round for bodies and bullets, its port looks at whoever comes in.
	var bell := Vector3(-0.15, 0, -13.1)
	cover_col(bell, Vector3(2.4, 3.9, 3.2))
	_prop_cols[_cols.size()] = true
	_col_only(Transform3D(Basis.IDENTITY, bell + Vector3.UP * 1.95), Vector3(3.3, 3.9, 2.0))
	_prop_cols[_cols.size()] = true
	_col_only(Transform3D(Basis(Vector3.UP, PI * 0.25), bell + Vector3.UP * 1.95), Vector3(2.75, 3.9, 2.75))
	_model("diving_bell", bell)
	for i in 2:
		var x := 1.2 + i * 0.2
		var way := [bell + Vector3(x, 3.5, 0.1 - i * 0.25), Vector3(1.9 + i * 0.2, 3.25, -13.2), Vector3(2.3 + i * 0.2, 3.9, -13.4), Vector3(2.42 + i * 0.2, 5.4, -13.9), Vector3(2.45 + i * 0.2, 11.5, -15.9)]
		for k in way.size() - 1:
			vpipe(way[k], way[k + 1], 0.075, &"rubber", 8)
			vcyl(way[k + 1] - Vector3.UP * 0.08, 0.11, 0.16, &"pipe_brass", 8)
	_lamp(Vector3(-2.4, 5.75, -9.9), 11.5, &"lamp_warm", WARM, 8.5, 3.2)
	_put("rescue_dinghy", Vector3(3.12, 0, -5.86), Vector3(3.0, 1.0, 1.5))
	_put("air_bank", Vector3(2.44, 0, -20.78), Vector3(2.5, 1.26, 1.4))
	_put("return_strainer", Vector3(-2.1, 0, -27.6), Vector3(2.7, 1.16, 1.65))
	_put("vest_press", Vector3(1.05, 0, -34.5), Vector3(2.5, 2.65, 1.0), PI)
	_put("air_bank", Vector3(-1.8, 0, -41.45), Vector3(2.5, 1.26, 1.4), PI)
	_put("return_strainer", Vector3(3.22, 0, -47.6), Vector3(2.7, 1.16, 1.65), PI)
	_put("vest_press", Vector3(12.9, DECK, -19), Vector3(2.5, 2.65, 1.0), -PI * 0.5)
	_put("air_bank", Vector3(10.6, DECK, -34.2), Vector3(2.5, 1.26, 1.4))
	# Where the divers dressed, left of the door: bench, three suits, a brass helmet each.
	var corner := Transform3D(Basis(Vector3.UP, PI * 0.75), Vector3(-9.9, 0, -2.6))
	kit.xf = corner
	kit.b(0, 0.42, 0, 3.4, 0.08, 0.5, &"wood")
	for x: float in [-1.4, 1.4]:
		kit.b(x, 0, 0, 0.12, 0.42, 0.44, &"trim")
	kit.b(0, 2.25, -0.42, 3.8, 0.12, 0.1, &"trim")
	for i in 3:
		var x := -1.2 + i * 1.2
		kit.taper(x, 0.95, -0.3, 0.52, 0.2, 0.42, 0.16, 1.05, &"canvas" if i != 1 else &"crane_yellow", 0.0, true)
		for side: float in [-1, 1]:
			kit.bar(Vector3(x + side * 0.26, 1.95, -0.28), Vector3(x + side * 0.36, 1.2, -0.24), 0.13, &"canvas" if i != 1 else &"crane_yellow")
			kit.bar(Vector3(x + side * 0.13, 0.98, -0.3), Vector3(x + side * 0.14, 0.55, -0.26), 0.17, &"rubber")
		if i != 1:
			_helmet(corner * Vector3(x, 0.5, 0.02), corner.basis)
	_col_xf(corner * Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0)), Vector3(3.4, 0.5, 0.5), false)
	light(corner * Vector3(0, 2.7, 0.8), 6.0, 1.8, WARM)
	vboxc(corner * Vector3(0, 2.85, -0.3), Vector3(1.1, 0.12, 0.3), &"trim", corner.basis)
	vboxc(corner * Vector3(0, 2.77, -0.28), Vector3(0.9, 0.05, 0.2), &"lamp_warm", corner.basis)

func _helmet(p: Vector3, turn: Basis) -> void:
	vcyl(p, 0.23, 0.07, &"pipe_brass", 12)
	vcyl(p + Vector3.UP * 0.07, 0.17, 0.12, &"pipe_brass", 12, Basis.IDENTITY, 0.2)
	vcyl(p + Vector3.UP * 0.19, 0.2, 0.13, &"pipe_brass", 12, Basis.IDENTITY, 0.12)
	vcyl(p + Vector3.UP * 0.2 + turn.z * 0.13, 0.095, 0.1, &"trim", 10, turn * Basis(Vector3.RIGHT, PI * 0.5))
	vcyl(p + Vector3.UP * 0.2 + turn.z * 0.15, 0.07, 0.1, &"glass_dark", 10, turn * Basis(Vector3.RIGHT, PI * 0.5))

func _under_gallery() -> void:
	# Workshop in the shade under the gallery: what was still dry was carried up, the machines stayed.
	kit.put(&"compressor", Vector3(10.7, 0, -14.6), PI)
	kit.put(&"generator", Vector3(10.4, 0, -21.3), PI * 0.5)
	kit.put(&"reel", Vector3(9.8, 0, -36.3), PI)
	kit.put(&"pipes", Vector3(9.4, 0, -30.6), 0.0)
	for piece: Array in [[&"rack", -17.9], [&"bench", -24.9], [&"cabinets", -28.6], [&"bottles", -32.6], [&"lockers", -38.4]]:
		kit.put(piece[0], Vector3(13.4 - HallKit.PIECES[piece[0]][1] * 0.5 - 0.12, 0, piece[1]), -PI * 0.5, false)
	kit.put(&"filter", Vector3(12.4, 0, -42.4), -PI * 0.5, false)
	kit.put(&"filter", Vector3(12.4, 0, -44.6), -PI * 0.5, false)
	kit.put(&"compressor", Vector3(-8.8, 0, -45.4), PI)
	kit.put(&"drums", Vector3(-11.6, 0, -44.2), PI * 0.5)
	for z: float in [-12.5, -22.0, -30.0, -39.5]:
		_ring(Vector3(5.68, 0, z), 0.62)
	_ring(Vector3(-3.3, 0, -17), 0.62)
	_lamp(Vector3(-2, 5.1, -45.0), 11.5, &"lamp_warm", WARM, 8.0, 2.3)

func _walls() -> void:
	# Few things on the walls, all of them above the lip: gauges, alarm, hoses.
	for item: Array in [[&"breaker", -13.4, -19.0, 1], [&"clock", -13.4, -13.6, 1], [&"vent", -13.4, -41.0, 1], [&"vent", 13.4, -42.0, -1], [&"first_aid", 13.4, -21.6, -1], [&"breaker", 13.4, -11.0, -1], [&"clock", 13.4, -8.4, -1]]:
		kit.at(Vector3(item[1], 0, item[2]), PI * 0.5 * item[3])
		kit.draw(item[0])
	for item: Array in [[&"wall_pipes", -13.5, -38.0, 1], [&"wall_cables", 13.5, -34.0, -1], [&"wall_tools", 13.5, -14.6, -1], [&"fire_station", 13.5, -40.6, -1]]:
		kit.hang(item[0], Vector3(item[1], 0, item[2]), PI * 0.5 * item[3])
	kit.put(&"control_desk", Vector3(9.8, DECK, -24.2), PI)
	for item: Array in [[&"floor_drain", 5.0, -9.4, 0.3], [&"floor_hatch", 4.6, -31.0, 0.0], [&"floor_hose", 5.0, -21.6, 1.2], [&"floor_hose", -1.6, -36.4, 0.4], [&"floor_drain", -5.2, -45.0, 0.0]]:
		kit.at(Vector3(item[1], 0.02, item[2]), item[3])
		kit.draw(item[0])
	# Level board beside the pumps: a tall ruler, its float stopped at the lip.
	for z: float in [-23.2, -28.8]:
		vbox(Vector3(-13.36, 0.3, z), Vector3(0.06, 4.2, 0.46), &"paint_white")
		for i in 20:
			vbox(Vector3(-13.32, 0.4 + i * 0.2, z + (0.06 if i % 5 else 0.0)), Vector3(0.03, 0.05, 0.2 if i % 5 else 0.38), &"trim")
		vbox(Vector3(-13.27, TIDE - 0.09, z), Vector3(0.12, 0.18, 0.6), &"paint_red")
	HallKit.garland(self, Vector3(-13.2, 8.0, -14), Vector3(5.6, 7.5, -22.2), 1.0, &"cable", 0.0)
