extends ChunkLvl
## Old town street, straight, door to door. Out of a gate arch, along the carriageway to the clock gable over the far arch.
## Three ways: the road between stalls and cars, the shaded arcade with the open cafe on the left, the shop terrace at 4 m on
## the right with a footbridge over to the loggia. The low sun comes over the left roofs and cuts the street in half.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const SwVehicle := preload("res://game/world/chunks/sw_vehicle.gd")
const L := 52.0
const ROAD := 7.5           ## half width between the house fronts
const UP := 4.2             ## terrace, bridge and loggia
const BRIDGE := -27.0

var k: HallKit

func meta() -> Dictionary:
	return {"biome": &"street", "weight": 0.0, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	k = HallKit.new(self)
	set_bounds(-16, 16, -0.5, 18, -L, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -L))
	floor_(-16, 16, -L, 0, 0, &"asphalt")
	_gatehouse(0.0, -1.0, false)
	_gatehouse(-L, 1.0, true)
	_west()
	_east()
	_bridge()
	_paving()
	_life()
	_fights()
	skyline(-0.3, 26.0)
	reverb(Vector3(0, 6, -L * 0.5), Vector3(32, 14, L), &"outdoor")
	alt("arcade")
	alt("terrace")

## House across the street with a vaulted way through. `into` points into the street.
func _gatehouse(z: float, into: float, clock: bool) -> void:
	var wall := z + into * 0.25
	wall_z(wall, -16, 16, 0, 4.4, [0.0], &"brick_dark")
	var front := z + into * 5.0
	for s: float in [-1.0, 1.0]:
		box(Vector3(s * 9.0, 0, z + into * 2.75), Vector3(14.0, 4.4, 4.5), &"brick", true)
	var top := 11.5 if clock else 10.2
	box(Vector3(0, 4.4, z + into * 2.5), Vector3(32, top - 4.4, 5.0), &"plaster" if clock else &"brick", true)
	# Vault: three steps of voussoirs towards the crown, and a keystone.
	for d: float in [0.6, 2.4, 4.2]:
		for s: float in [-1.0, 1.0]:
			vboxc(Vector3(s * 1.72, 3.95, z + into * d), Vector3(0.56, 0.9, 0.5), &"concrete", Basis(Vector3.BACK, s * 0.6))
		vboxc(Vector3(0, 4.22, z + into * d), Vector3(2.9, 0.36, 0.5), &"concrete")
	k.at(Vector3(0, 0, front), 0.0 if into > 0.0 else PI)
	for s: float in [-1.0, 1.0]:
		k.b(s * 2.28, 0, 0.09, 0.56, 3.55, 0.2, &"concrete")
		k.b(s * 2.28, 3.55, 0.11, 0.68, 0.22, 0.26, &"concrete_dark", 0.0, true)
	k.b(0, 4.4, 0.08, 5.2, 0.5, 0.2, &"concrete", 0.0, true)
	k.b(0, 4.2, 0.13, 0.5, 0.85, 0.24, &"concrete_dark", 0.0, true)
	k.b(0, 4.62, 0.1, 32, 0.2, 0.22, &"concrete_dark", 0.0, true)
	k.b(0, top - 0.3, 0.12, 32, 0.32, 0.3, &"concrete", 0.0, true)
	for i in 5:
		var x := -5.6 + i * 2.8
		if clock and i == 2:
			continue
		_window(x, 6.0, 1.25, 1.9, i % 3 == 1, i % 2 == 0)
		if not clock:
			_window(x, 8.4, 1.1, 1.2, i % 4 == 2, false)
	if clock:
		# The gable you walk towards from the first step on.
		k.taper(0, top, -1.2, 9.0, 2.6, 5.4, 2.6, 2.6, &"plaster")
		k.taper(0, top + 2.6, -1.2, 5.6, 2.8, 0.4, 2.8, 2.0, &"corrugated_rust")
		for s: float in [-1.0, 1.0]:
			k.bar(Vector3(s * 4.55, top, 0.12), Vector3(s * 2.75, top + 2.6, 0.12), 0.3, &"concrete")
		k.drum(Vector3(0, top + 0.95, 0.12), 1.32, 0.22, &"trim", 1, 24)
		k.drum(Vector3(0, top + 0.95, 0.206), 1.12, 0.14, &"lamp_dim", 1, 24)
		k.bar(Vector3(0, top + 0.95, 0.29), Vector3(0.5, top + 1.5, 0.29), 0.09, &"cable")
		k.bar(Vector3(0, top + 0.95, 0.3), Vector3(-0.2, top + 0.05, 0.3), 0.07, &"cable")
		for i in 12:
			var a := TAU * i / 12.0
			k.b(sin(a) * 0.96, top + 0.95 + cos(a) * 0.96 - 0.05, 0.28, 0.08, 0.1, 0.02, &"cable", 0.0, true)
		HallKit.banner(self, Vector3(-3.4, 8.9, front + into * 0.3), 1.2, 3.6, &"paint_red")
		HallKit.banner(self, Vector3(3.4, 8.9, front + into * 0.3), 1.2, 3.6, &"paint_red")
	else:
		k.at(Vector3(0, 0, z + into * 2.5))
		k.taper(0, top, 0, 32, 5.2, 32, 0.3, 2.4, &"corrugated_rust")
	vbox(Vector3(0, 3.55, z + into * 2.6), Vector3(0.5, 0.5, 0.5), &"trim")
	vbox(Vector3(0, 3.42, z + into * 2.6), Vector3(0.34, 0.14, 0.34), &"lamp_warm")
	light(Vector3(0, 3.0, z + into * 3.0), 8.0, 2.2, Color("ffc98c"))
	anchor(Vector3(0, 5.0, front + into * 0.3))

## Window in the wall behind the kit's frame: reveal, dark glass or a lit curtain, sill, sometimes shutters.
func _window(x: float, y: float, w: float, h: float, lit: bool, shutters: bool) -> void:
	k.b(x, y - 0.1, 0.04, w + 0.24, h + 0.2, 0.08, &"concrete", 0.0, true)
	k.b(x, y, 0.075, w, h, 0.03, &"lamp_dim" if lit else &"glass_dark", 0.0, true)
	k.b(x, y, 0.1, 0.07, h, 0.04, &"trim", 0.0, true)
	k.b(x, y + h * 0.62, 0.1, w, 0.06, 0.04, &"trim", 0.0, true)
	k.b(x, y - 0.18, 0.13, w + 0.4, 0.12, 0.26, &"concrete_dark", 0.0, true)
	if shutters:
		for s: float in [-1.0, 1.0]:
			k.b(x + s * (w * 0.5 + 0.36), y - 0.04, 0.045, 0.44, h + 0.08, 0.11, &"paint_green", 0.0, true)
			for i in 4:
				k.b(x + s * (w * 0.5 + 0.36), y + 0.1 + i * h * 0.24, 0.105, 0.34, 0.06, 0.02, &"trim", 0.0, true)

## Pitched roof, ridge along the street, with chimney and gutter. Kit frame: front of the house at z = 0, y = eaves.
func _roof(w: float, deep: float, rise: float, tile: StringName, eaves: float, chimney := true) -> void:
	k.taper(0, eaves, -deep * 0.5 + 0.2, w - 0.04, deep + 0.5, w - 0.04, 0.3, rise, tile, 0.0, true)
	k.b(0, eaves - 0.12, 0.42, w, 0.16, 0.16, &"trim", 0.0, true)
	if chimney:
		k.b(w * 0.24, eaves - 0.05, -deep * 0.34, 0.9, rise * 1.3 + 0.75, 0.7, &"brick_dark")
		k.b(w * 0.24, eaves + rise * 1.3 + 0.7, -deep * 0.34, 1.06, 0.16, 0.86, &"concrete_dark", 0.0, true)
	# Dormer
	k.b(-w * 0.2, eaves + 0.25, -0.75, 1.3, 1.25, 1.4, &"plaster")
	k.b(-w * 0.2, eaves + 0.5, -0.04, 0.8, 0.8, 0.02, &"lamp_dim" if int(w * 7.0) % 2 else &"glass_dark", 0.0, true)
	k.taper(-w * 0.2, eaves + 1.5, -0.7, 1.6, 1.7, 0.1, 1.7, 0.6, tile, 0.0, true)

func _west() -> void:
	# Arcade 3.4 m deep under the upper floors. The cafe is cut out of the block behind it.
	var back := -11.0
	box(Vector3((-16.0 + back) * 0.5, 0, -17.0), Vector3(16.0 + back, UP, 24.0), &"plaster")
	box(Vector3((-16.0 + back) * 0.5, 0, -42.5), Vector3(16.0 + back, UP, 9.0), &"plaster")
	box(Vector3(-15.75, 0, -33.5), Vector3(0.5, UP, 9.0), &"brick")
	for z: float in [-29.4, -37.6]:
		box(Vector3(back - 0.2, 0, z), Vector3(0.4, UP, 0.8), &"paint_green")
	box(Vector3(back - 0.2, 3.1, -33.5), Vector3(0.4, UP - 3.1, 7.4), &"paint_green")
	# Upper floors, open at the loggia.
	var houses := [[-5.0, -14.5, 11.6, &"brick", 2.7], [-14.5, -23.6, 10.2, &"plaster", 3.0], [-23.6, -30.4, 0.0, &"", 0.0], [-30.4, -39.0, 12.4, &"brick_dark", 2.4], [-39.0, -47.0, 10.6, &"plaster", 2.8]]
	for h: Array in houses:
		var mid: float = (h[0] + h[1]) * 0.5
		var w: float = h[0] - h[1]
		if h[3] == &"":
			# Loggia: a room open to the street, the guard's nest over the bridge.
			box(Vector3(-13.6, UP, mid), Vector3(4.8, 3.4, w), &"plaster")
			box(Vector3(-11.75, 7.6, mid), Vector3(8.5, 3.2, w), &"plaster", true)
			k.at(Vector3(-ROAD, 0, mid), PI * 0.5)
			for i in 3:
				_window(-2.2 + i * 2.2, 8.3, 1.1, 1.6, i == 1, true)
			for s: float in [-1.0, 1.0]:
				box(Vector3(-7.75, UP, mid + s * (w * 0.5 - 0.3)), Vector3(0.5, 3.4, 0.6), &"concrete")
				box(Vector3(-7.7, UP, mid + s * 2.3), Vector3(0.3, 0.95, 1.6), &"concrete")
			_roof(w, 8.5, 2.2, &"corrugated_rust", 10.8)
			light(Vector3(-9.6, 6.9, mid), 7.0, 2.0, Color("ffc27e"))
			vbox(Vector3(-9.6, 7.3, mid), Vector3(0.4, 0.3, 0.4), &"lamp_warm")
			continue
		box(Vector3(-11.75, UP, mid), Vector3(8.5, h[2] - UP, w), h[3], true)
		k.at(Vector3(-ROAD, 0, mid), PI * 0.5)
		k.b(0, h[2] - 0.45, 0.13, w, 0.36, 0.3, &"concrete", 0.0, true)
		var n := int(w / 2.6)
		for i in n:
			var x := (i - (n - 1) * 0.5) * (w - 0.6) / n
			_window(x, 5.2, 1.2, 1.8, (i + int(w)) % 3 == 0, h[3] != &"brick_dark")
			if h[2] > 9.0:
				_window(x, 7.9, 1.05, 1.35, (i * 2 + int(w * 3.0)) % 5 == 1, false)
		_roof(w, 8.5, h[4], &"corrugated_rust" if h[3] != &"plaster" else &"brick_dark", h[2])
	floor_(-11, -ROAD, -47, -5, UP, &"concrete_dark", 0.35)
	# Columns with capitals and flat arches: the light falls between them.
	k.at(Vector3(-ROAD, 0, -26.0), PI * 0.5)
	k.b(0, UP - 0.72, 0.02, 42, 0.62, 0.44, &"concrete", 0.0, true)
	k.b(0, UP - 0.12, 0.12, 42, 0.2, 0.5, &"concrete_dark", 0.0, true)
	for i in 10:
		var z := -6.2 - i * 4.4
		box(Vector3(-7.75, 0, z), Vector3(0.55, UP - 0.7, 0.55), &"concrete")
		k.at(Vector3(-7.75, 0, z))
		k.b(0, 0, 0, 0.78, 0.5, 0.78, &"concrete_dark")
		k.taper(0, UP - 1.15, 0, 0.56, 0.56, 0.86, 0.86, 0.42, &"concrete_dark", 0.0, true)
		if i < 9:
			for s: float in [-1.0, 1.0]:
				k.bar(Vector3(0, UP - 1.3, s * 0.25), Vector3(0, UP - 0.72, s * 1.0), 0.3, &"concrete")
			if i % 3 == 1:
				vbox(Vector3(-9.3, UP - 0.75, z - 2.2), Vector3(0.36, 0.42, 0.36), &"trim")
				vbox(Vector3(-9.3, UP - 0.92, z - 2.2), Vector3(0.24, 0.18, 0.24), &"lamp_warm")
				light(Vector3(-9.3, UP - 1.3, z - 2.2), 7.0, 1.9, Color("ffcf97"))
	_shopfronts(back)
	_cafe(back)

func _shopfronts(back: float) -> void:
	var paints := [&"paint_red", &"paint_blue", &"paint_green", &"paint_red", &"paint_blue"]
	var at := [-9.0, -13.6, -18.4, -23.4, -42.2]
	for i in 5:
		k.at(Vector3(back, 0, at[i]), PI * 0.5)
		k.b(0, 0, 0.07, 4.1, 3.3, 0.14, paints[i])
		k.b(-0.65, 0.62, 0.15, 2.3, 1.85, 0.03, &"lamp_dim" if i % 2 == 0 else &"glass_dark", 0.0, true)
		for x: float in [-1.8, -1.05, -0.28, 0.5]:
			k.b(x, 0.6, 0.18, 0.07, 1.9, 0.05, &"trim", 0.0, true)
		k.b(1.25, 0.1, 0.15, 0.95, 2.35, 0.05, &"trim", 0.0, true)
		k.b(1.25, 1.15, 0.185, 0.66, 1.15, 0.02, &"glass_dark", 0.0, true)
		k.b(1.6, 1.05, 0.2, 0.05, 0.18, 0.05, &"pipe_brass", 0.0, true)
		k.b(0, 2.68, 0.17, 3.9, 0.46, 0.08, &"trim", 0.0, true)
		for c in 6 + i % 3:
			k.b(-1.35 + c * 0.34, 2.79, 0.215, 0.2 - 0.06 * (c % 2), 0.24, 0.015, &"paint_white", 0.0, true)
		# goods in the window
		for g in 6:
			k.b(-1.6 + g * 0.38, 0.66, 0.2, 0.2, 0.18 + 0.12 * ((g * 5 + i) % 3), 0.1, [&"wood", &"paint_yellow", &"paint_red", &"paint_white"][(g + i) % 4])

## Open to the arcade: counter, shelves, tables. A second way past the bridge guard.
func _cafe(back: float) -> void:
	vbox(Vector3(-13.25, 0, -33.5), Vector3(4.6, 0.02, 8.9), &"wood")
	var counter := Vector3(-13.9, 0, -36.2)
	cover_col(counter, Vector3(2.6, 1.1, 0.8))
	k.at(counter)
	k.b(0, 0, 0, 2.5, 1.02, 0.7, &"paint_blue")
	k.b(0, 1.02, 0, 2.66, 0.07, 0.84, &"wood", 0.0, true)
	for i in 8:
		k.b(-1.1 + i * 0.315, 0.08, 0.36, 0.05, 0.86, 0.04, &"wood")
	k.b(-0.6, 1.09, 0, 0.75, 0.45, 0.48, &"steel_light")
	k.b(-0.6, 1.2, 0.25, 0.6, 0.12, 0.04, &"trim")
	for i in 4:
		k.cyl(0.25 + i * 0.16, 1.09, 0.1, 0.05, 0.1, &"paint_white", 8)
	k.at(Vector3(-15.45, 0, -33.6), PI * 0.5)
	for y: float in [1.5, 2.1]:
		k.b(0, y, 0.14, 5.6, 0.05, 0.42, &"wood", 0.0, true)
		for i in 15:
			k.cyl(-2.6 + i * 0.37, y + 0.05, 0.18, 0.075, 0.26 + 0.1 * (i % 3), [&"paint_red", &"paint_green", &"pipe_brass", &"paint_white"][i % 4], 8)
	k.b(0, 0, 0.1, 6.6, 1.2, 0.06, &"paint_green")
	k.put(&"cafe", Vector3(-13.0, 0, -31.2), 0.4, false)
	for z: float in [-31.4, -35.6]:
		vbar(Vector3(-13.2, UP + 0.02, z), Vector3(-13.2, 2.73, z), 0.03, &"cable")
		vcyl(Vector3(-13.2, 2.45, z), 0.34, 0.3, &"paint_green", 10, Basis.IDENTITY, 0.1)
		vcyl(Vector3(-13.2, 2.38, z), 0.2, 0.06, &"lamp_warm", 10)
	light(Vector3(-13.2, 2.3, -33.5), 8.5, 2.6, Color("ffbf78"))
	k.at(Vector3(back + 0.02, 0, -33.5), PI * 0.5)
	k.awning(7.4, 1.4, 3.35, 2.85, 0.02, 1.25, &"paint_green")
	slot(Vector3(-13.4, 0, -33.6), &"flank")

func _east() -> void:
	# Shops below, terrace on top of them, the upper houses set back by 3.4 m.
	box(Vector3(11.75, 0, -26), Vector3(8.5, UP, 42), &"brick_dark", true)
	var houses := [[-5.0, -15.0, 11.2, &"plaster", 2.6], [-15.0, -24.5, 12.6, &"brick", 2.4], [-24.5, -35.0, 10.4, &"plaster", 3.0], [-35.0, -47.0, 11.8, &"brick", 2.6]]
	for h: Array in houses:
		var mid: float = (h[0] + h[1]) * 0.5
		var w: float = h[0] - h[1]
		box(Vector3(13.45, UP, mid), Vector3(5.1, h[2] - UP, w), h[3], true)
		k.at(Vector3(10.9, 0, mid), -PI * 0.5)
		k.b(0, h[2] - 0.45, 0.13, w, 0.36, 0.3, &"concrete", 0.0, true)
		k.b(0, 7.25, 0.07, w, 0.18, 0.16, &"concrete", 0.0, true)
		var n := int(w / 2.7)
		for i in n:
			var x := (i - (n - 1) * 0.5) * (w - 0.8) / n
			if i == 1:
				k.b(x, UP, 0.06, 1.15, 2.4, 0.1, &"trim", 0.0, true)
				k.b(x, UP + 0.12, 0.12, 0.9, 2.2, 0.04, &"paint_blue", 0.0, true)
				k.b(x, UP + 1.2, 0.145, 0.6, 0.9, 0.02, &"lamp_dim", 0.0, true)
			else:
				_window(x, 5.1, 1.15, 1.6, i % 3 == 2, false)
			_window(x, 7.8, 1.15, 1.5, (i + int(w)) % 4 == 0, h[3] == &"plaster")
		_roof(w, 5.1, h[4], &"brick_dark" if h[3] == &"brick" else &"corrugated_rust", h[2])
	k.at(Vector3(ROAD, 0, -26), -PI * 0.5)
	k.b(0, UP - 0.28, 0.1, 42, 0.3, 0.3, &"concrete", 0.0, true)
	k.b(0, 0, 0.05, 42, 0.45, 0.12, &"concrete_dark")
	# Shop fronts under the terrace, each with a cloth awning.
	var shop := 0
	for z: float in [-19.6, -24.2, -30.6, -35.2]:
		k.at(Vector3(ROAD, 0, z), -PI * 0.5)
		k.b(0, 0.45, 0.06, 3.7, 2.5, 0.1, [&"paint_green", &"paint_blue", &"paint_red", &"paint_green"][shop])
		k.b(-0.5, 0.75, 0.12, 2.3, 1.85, 0.03, &"lamp_dim" if shop % 2 else &"glass_dark", 0.0, true)
		for x: float in [-1.62, -0.5, 0.62]:
			k.b(x, 0.72, 0.15, 0.08, 1.92, 0.05, &"trim", 0.0, true)
		k.b(1.3, 0.0, 0.12, 0.85, 2.36, 0.05, &"trim", 0.0, true)
		k.b(1.3, 1.1, 0.15, 0.58, 1.1, 0.02, &"glass_dark", 0.0, true)
		k.awning(3.9, 1.3, 3.35, 2.75, 0.0, 1.35, [&"paint_red", &"paint_green", &"paint_blue", &"paint_red"][shop])
		shop += 1
	# Up at the near end, down at the far end.
	stairs(Vector3(6.35, 0, -8.0), Vector3(6.35, UP, -15.6), 1.9, &"concrete")
	floor_(5.4, ROAD, -17.6, -15.6, UP, &"concrete", 0.4)
	stairs(Vector3(6.35, 0, -45.9), Vector3(6.35, UP, -39.6), 1.9, &"concrete")
	floor_(5.4, ROAD, -39.6, -37.6, UP, &"concrete", 0.4)
	for z: float in [-16.6, -38.6]:
		box(Vector3(5.75, 0, z), Vector3(0.5, UP - 0.4, 0.5), &"concrete")
		railing(Vector3(5.46, UP, z - 0.95), Vector3(5.46, UP, z + 0.95))
	railing(Vector3(5.42, UP, -17.55), Vector3(ROAD, UP, -17.55))
	railing(Vector3(5.42, UP, -37.65), Vector3(ROAD, UP, -37.65))
	for run: Array in [[-8.0, -15.6], [-39.6, -46.8]]:
		railing(Vector3(ROAD + 0.06, UP, run[0]), Vector3(ROAD + 0.06, UP, run[1]))
	for run: Array in [[-17.6, BRIDGE + 1.05], [BRIDGE - 1.05, -37.6]]:
		var mid: float = (run[0] + run[1]) * 0.5
		box(Vector3(ROAD + 0.15, UP, mid), Vector3(0.3, 0.92, run[0] - run[1]), &"plaster")
		vbox(Vector3(ROAD + 0.15, UP + 0.92, mid), Vector3(0.46, 0.1, run[0] - run[1] + 0.1), &"concrete")

func _bridge() -> void:
	floor_(-ROAD, ROAD, BRIDGE - 1.0, BRIDGE + 1.0, UP, &"concrete", 0.36)
	for s: float in [-1.0, 1.0]:
		var z := BRIDGE + s * 0.92
		box(Vector3(0, UP, z), Vector3(15, 0.85, 0.16), &"concrete")
		vbox(Vector3(0, UP + 0.85, z), Vector3(15, 0.1, 0.3), &"concrete_dark")
		# Flat arch below the deck
		for i in 8:
			var a := Vector3(-ROAD + i * 1.875, UP - 0.4 - 1.15 * pow(absf(-1.0 + i * 0.25), 2.4), z)
			var e := Vector3(-ROAD + (i + 1) * 1.875, UP - 0.4 - 1.15 * pow(absf(-1.0 + (i + 1) * 0.25), 2.4), z)
			vbar(a, e, 0.2, &"concrete_dark", 0.34)
	HallKit.banner(self, Vector3(-3.6, UP + 0.7, BRIDGE + 1.08), 1.7, 2.5, &"paint_blue")
	HallKit.banner(self, Vector3(3.6, UP + 0.7, BRIDGE + 1.08), 1.7, 2.5, &"paint_red")
	anchor(Vector3(0, UP - 0.5, BRIDGE + 1.05))
	slot(Vector3(-9.4, UP, BRIDGE + 1.2), &"elevated")

func _paving() -> void:
	for s: float in [-1.0, 1.0]:
		vbox(Vector3(s * 5.75, 0, -26), Vector3(3.5, 0.03, 42), &"concrete")
		vbox(Vector3(s * 4.0, 0, -26), Vector3(0.24, 0.05, 42), &"concrete_dark")
		for i in 20:
			vbox(Vector3(s * 5.8, 0.03, -6.0 - i * 2.1), Vector3(3.3, 0.004, 0.05), &"trim")
		ChunkDress.puddle(self, s * 3.1, -14.0 - 10.0 * absf(s - 0.5), 1.1, 2.4, 0.0, 0.2)
	vbox(Vector3(-9.3, 0, -26), Vector3(3.3, 0.02, 42), &"lab")
	# Worn cobble bands across the carriageway, tram rails that nobody uses any more.
	for i in 14:
		vbox(Vector3(0, 0.0, -6.0 - i * 3.1), Vector3(7.6, 0.008, 0.34), &"concrete_dark")
	for x: float in [-1.5, -0.45]:
		vbox(Vector3(x, 0, -26), Vector3(0.09, 0.016, 42), &"steel_light")
	for i in 7:
		vbox(Vector3(-3.0 + i, 0.009, -41.2), Vector3(0.5, 0.008, 2.2), &"paint_white")
	for p: Vector2 in [Vector2(1.7, -12.5), Vector2(-2.6, -33.0)]:
		vcyl(Vector3(p.x, 0, p.y), 0.42, 0.014, &"trim", 16)

func _life() -> void:
	k.put(&"stall", Vector3(-4.9, 0, -13.2), PI * 0.5)
	k.put(&"stall", Vector3(-4.9, 0, -20.4), PI * 0.5)
	k.put(&"stall", Vector3(4.6, 0, -30.8), -PI * 0.5)
	k.put(&"newsbox", Vector3(6.9, 0, -32.9), -PI * 0.5, false)
	k.put(&"cafe", Vector3(-5.4, 0, -32.4), 0.3, false)
	k.put(&"cafe", Vector3(-5.3, 0, -35.4), -0.5, false)
	k.put(&"bikes", Vector3(5.6, 0, -21.6), -PI * 0.5, false)
	k.put(&"bins", Vector3(-10.4, 0, -11.3), PI * 0.5, false)
	k.put(&"cartons", Vector3(-10.2, 0, -20.9), PI * 0.5, false)
	k.put(&"planter", Vector3(-5.6, 0, -38.9), PI * 0.5)
	k.put(&"seat", Vector3(6.7, 0, -35.2), -PI * 0.5, false)
	k.put(&"planter", Vector3(9.9, UP, -20.4), -PI * 0.5, false)
	k.put(&"cafe", Vector3(9.3, UP, -31.8), 0.2, false)
	k.put(&"planter", Vector3(10.2, UP, -42.5), -PI * 0.5, false)
	for p: Array in [[&"flat_boxes", -6.0, -16.8], [&"papers", 1.8, -16.6], [&"papers", -1.2, -30.6], [&"cans", -10.4, -16.0], [&"loose_pallet", 5.6, -18.6], [&"cones", 2.0, -39.4], [&"rubble", 3.1, -24.6]]:
		k.at(Vector3(p[1], 0.004, p[2]), p[1])
		k.call(p[0])
	_kiosk(Vector3(2.7, 0, -17.6))
	_tree(Vector3(-2.7, 0, -24.0), 6.4)
	_tree(Vector3(3.2, 0, -36.2), 5.6)
	# Vans: one parked, one slewed across the road as a barricade.
	SwVehicle.place(self, Vector3(3.0, 0, -11.6), PI, &"car_b", 2)
	SwVehicle.place(self, Vector3(-1.6, 0, -37.0), 1.15, &"car_c", 1)
	HallKit.garland(self, Vector3(-ROAD, 8.6, -12.0), Vector3(10.9, 8.2, -14.5), 1.3, &"cable", 1.5)
	HallKit.garland(self, Vector3(-ROAD, 8.4, -21.0), Vector3(10.9, 8.8, -19.5), 1.4, &"cable", 1.5)
	HallKit.garland(self, Vector3(-ROAD, 8.8, -33.5), Vector3(10.9, 8.4, -35.0), 1.3, &"cable", 1.5)
	_washing(Vector3(-ROAD, 7.4, -40.6), Vector3(10.9, 7.0, -41.6))
	for z: float in [-10.5, -22.5, -43.5]:
		_lamp(Vector3(-4.35, 0, z))
	# Air conditioners, pipes and creepers break up the fronts.
	for p: Array in [[-ROAD, 6.6, -16.4, PI * 0.5], [-ROAD, 7.2, -36.4, PI * 0.5], [10.9, 6.9, -26.2, -PI * 0.5], [10.9, 7.4, -38.0, -PI * 0.5]]:
		k.at(Vector3(p[0], p[1], p[2]), p[3])
		k.b(0, 0, 0.24, 0.85, 0.58, 0.42, &"steel_light", 0.0, true)
		k.drum(Vector3(-0.12, 0.29, 0.46), 0.22, 0.02, &"trim", 1, 12)
		k.pipe(Vector3(0.36, 0, 0.1), Vector3(0.36, -2.2, 0.1), 0.03, &"steel_light", 6)
	for z: float in [-5.4, -14.5, -30.4, -39.0]:
		k.at(Vector3(-ROAD, 0, z), PI * 0.5)
		k.pipe(Vector3(0, UP, 0.12), Vector3(0, 10.0, 0.12), 0.06, &"steel_light")
	for p: Array in [[-ROAD, -13.4, PI * 0.5, 4.3], [10.9, -16.2, -PI * 0.5, 4.3], [10.9, -34.2, -PI * 0.5, 4.3]]:
		k.at(Vector3(p[0], p[3], p[1]), p[2])
		for j in 26:
			var y := 0.25 + (j % 13) * 0.42
			k.bush(sin(j * 2.3) * (1.0 - y * 0.12), y, 0.01, 0.34)

func _kiosk(p: Vector3) -> void:
	_prop_cols[_cols.size()] = true
	_col_only(Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.4), Vector3(1.9, 2.8, 1.9))
	_covers.append(p + Vector3(0, 0, 1.8))
	_covers.append(p + Vector3(0, 0, -1.8))
	k.at(p)
	k.contact(2.4, 2.4)
	k.b(0, 0, 0, 1.9, 1.0, 1.9, &"paint_green")
	k.b(0, 1.0, 0, 2.1, 0.07, 2.1, &"wood", 0.0, true)
	k.b(0, 1.07, 0, 1.66, 1.35, 1.66, &"glass_dark")
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.9, 0.9]:
			k.b(x, 1.0, z, 0.13, 1.5, 0.13, &"trim")
	k.taper(0, 2.45, 0, 2.7, 2.7, 1.5, 1.5, 0.5, &"paint_red", 0.0, true)
	k.taper(0, 2.95, 0, 1.0, 1.0, 0.7, 0.7, 0.35, &"trim")
	k.cyl(0, 3.3, 0, 0.05, 0.7, &"trim", 6)
	for side in 4:
		k.at(p, side * PI * 0.5)
		for r in 2:
			for i in 5:
				k.b(-0.62 + i * 0.31, 1.15 + r * 0.42, 0.85, 0.25, 0.34, 0.03, [&"paint_white", &"paint_yellow", &"paint_red", &"paint_blue", &"paint_white"][(i + r * 2 + side) % 5], 0.0, true)
		k.b(0, 0.15, 0.96, 1.5, 0.7, 0.03, &"trim")

## Street tree in an iron grating: a leaning trunk and big clumps of leaves.
func _tree(p: Vector3, h: float) -> void:
	_prop_cols[_cols.size()] = true
	_col_only(Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.6), Vector3(0.42, 3.2, 0.42))
	k.at(p, p.z)
	k.b(0, 0, 0, 1.7, 0.03, 1.7, &"trim")
	k.b(0, 0.0, 0, 1.4, 0.04, 1.4, &"earth_dark")
	var bend := Vector3(0.18, h * 0.42, 0.1)
	k.pipe(Vector3.ZERO, bend, 0.17, &"log", 7)
	k.pipe(bend, Vector3(0.05, h * 0.66, -0.1), 0.13, &"log", 7)
	for i in 5:
		var a := i * TAU / 5.0
		var tip := Vector3(cos(a) * h * 0.2, h * (0.68 + 0.07 * (i % 3)), sin(a) * h * 0.2)
		k.pipe(bend + Vector3.UP * h * 0.1, tip, 0.06, &"log", 5)
	for i in 34:
		var a := i * 2.4
		var r := h * 0.27 * sqrt((i % 17 + 1) / 17.0)
		k.bush(cos(a) * r, h * (0.6 + 0.012 * (i % 17)) + 0.3 * sin(i * 1.7), sin(a) * r, 0.95)

func _lamp(p: Vector3) -> void:
	_col_only(Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.9), Vector3(0.16, 3.8, 0.16))
	k.at(p)
	k.cyl(0, 0, 0, 0.17, 0.5, &"trim", 8, 0.11)
	k.cyl(0, 0.5, 0, 0.055, 3.1, &"trim", 8)
	k.b(0, 3.3, 0, 0.7, 0.05, 0.05, &"trim", 0.0, true)
	k.taper(0, 3.6, 0, 0.2, 0.2, 0.36, 0.36, 0.42, &"lamp_warm", 0.0, true)
	k.taper(0, 4.02, 0, 0.46, 0.46, 0.08, 0.08, 0.22, &"trim", 0.0, true)

func _washing(a: Vector3, e: Vector3) -> void:
	HallKit.garland(self, a, e, 0.7)
	for i in 9:
		var t := (i + 1.2) / 11.0
		var p := a.lerp(e, t) - Vector3.UP * 2.8 * t * (1.0 - t)
		var h := 0.7 + 0.45 * ((i * 5) % 3) * 0.5
		var line := Vector3(e.x - a.x, 0, e.z - a.z)
		var pose := Transform3D(Basis(Vector3.UP, atan2(-line.z, line.x)), p - Vector3.UP * 0.03)
		HallKit.Props.pegs(self, pose, 0.3)
		HallKit.Props.sheet(self, pose, 0.75, h,
				ChunkMats.tint_of([&"paint_white", &"paint_blue", &"canvas", &"paint_white", &"paint_red"][i % 5]), 0.05, i)

func _fights() -> void:
	k.put(&"post", Vector3(1.6, 0, -23.4))
	k.put(&"sandbags", Vector3(-4.4, 0, -28.6))
	k.put(&"barricade", Vector3(3.4, 0, -33.6))
	k.put(&"crates", Vector3(10.15, UP, -24.2), PI * 0.5)       # against the houses: the loggia stays a way for everybody
	k.put(&"sandbags", Vector3(9.25, UP, -36.0))
	hazard_scene(&"electric", Vector3(6.9, 0, -27.35), -PI * 0.5)
	# Fills one bay between two columns, the arcade itself stays open.
	hazard_scene(&"shop_window", Vector3(-7.75, 0, -26.0), PI * 0.5)
	_nav_box(Transform3D(Basis.IDENTITY, Vector3(-7.75, 1.3, -26.0)), Vector3(0.4, 2.6, 3.0))     # nobody plans a way through the pane
	barrel(Vector3(2.3, 0, -28.4), &"gas")
	barrel(Vector3(-6.4, 0, -40.8), &"gas")
	for p: Vector3 in [Vector3(-3.2, 0, -17.4), Vector3(1.4, 0, -25.6), Vector3(4.4, 0, -27.0), Vector3(-1.4, 0, -31.8), Vector3(1.5, 0, -38.2)]:
		slot(p)
	slot(Vector3(-9.4, 0, -24.0), &"flank")
	slot(Vector3(-9.3, 0, -39.8), &"flank")
	for z: float in [-18.8, -29.6, -40.4]:
		slot(Vector3(8.9, UP, z), &"elevated")
