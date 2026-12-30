extends "res://game/world/chunks/kit_fit.gd"
## Mountain rescue on the roof, five minutes before the next flight: stretchers stand ready along the way to the machine, the winged badge of
## the station faces both approaches, and at the way out the tent of the first-aid post waits for whoever comes back.
const BARE := true
const BLUE := &"paint_blue"
const GOLD := &"paint_yellow"
const WHITE := &"paint_white"

func build() -> void:
	_badge(Vector3(-10.0, 4.75, -28.0), 0.0)
	_badge(Vector3(-10.0, 4.75, -34.3), PI)
	_booth(Vector3(5.3, 0, -4.6), 0.35)
	_booth(Vector3(-5.2, 0, -47.8), PI + 0.3)
	_triage(Vector3(10.4, 0, -37.6), -0.35)
	_sky_marker(Vector3(-12.6, 0, -9.2))
	# Way in: what is carried out to the machine, in the order in which it is loaded.
	put("litter", -4.2, 0, -4.4, 2.6, 1.05, 1.1, 12, [GOLD, WHITE])
	put("oxygen", 5.2, 0, -9.8, 2.4, 1.2, 1.2, -8, [BLUE, WHITE])
	put("litter", -5.0, 0, -12.2, 2.6, 1.05, 1.1, -16, [&"paint_red", WHITE])
	put("power", 5.0, 0, -15.6, 2.4, 1.25, 1.2, 0, [GOLD, &"steel_light"])
	put("chest", -10.4, 0, -16.4, 2.2, 1.15, 1.3, 20, [BLUE, WHITE])
	put("oxygen", 12.4, 0, -14.6, 2.4, 1.2, 1.2, 80, [&"paint_red", WHITE])
	put("winch", -13.6, 0, -21.4, 2.4, 1.2, 1.4, 90, [GOLD, &"steel_light"])
	put("chest", 4.9, 2.4, -20.8, 2.2, 1.1, 1.2, 0, [WHITE, &"paint_red"])
	put("litter", -5.4, 2.4, -31.4, 2.3, 1.05, 1.1, 0, [GOLD, WHITE])
	# Behind the deck: what came back with the last machine, still wet.
	put("power", -5.2, 0, -37.4, 2.4, 1.25, 1.2, 10, [BLUE, &"steel_light"])
	put("chest", 13.6, 0, -30.6, 2.4, 1.15, 1.3, 90, [&"paint_red", WHITE])
	put("winch", -13.4, 0, -37.8, 2.4, 1.2, 1.4, 70, [BLUE, &"steel_light"])
	put("litter", -4.6, 0, -43.2, 2.6, 1.05, 1.1, -12, [&"paint_red", WHITE])
	put("oxygen", 4.8, 0, -43.6, 2.4, 1.2, 1.2, 14, [BLUE, WHITE])
	put("chest", 4.6, 0, -48.4, 2.2, 1.15, 1.3, -10, [GOLD, WHITE])
	# Fire hose laid out to the deck, ropes coiled, the wear of many landings.
	k.at(Vector3(-7.4, 0, -18.4), 0.2)
	for i in 5:
		k.cyl(0, 0.02 + 0.055 * i, 0, 0.5 - 0.05 * (i % 2), 0.06, &"paint_red" if i % 2 == 0 else WHITE, 20)
	for p: Array in [[0.2, -7.4, 5.0, 1.4], [0.0, -44.8, 5.0, 1.6], [9.4, -26.6, 4.0, 0.2], [-13.2, -27.8, 4.0, 1.5]]:
		Ground.wear(c, Vector3(p[0], 0.0155, p[1]), p[2], 1.3, p[3])
	c.light(Vector3(5.0, 2.6, -5.6), 5.5, 2.2, Color("bfe4ff"))
	c.light(Vector3(10.2, 2.3, -37.0), 7.0, 3.0, Color("ffc887"))
	c.light(Vector3(-9.4, 5.4, -36.4), 7.0, 2.6, Color("ffcf8a"))

## Round badge with a cross between two wings of three feathers, on a frame above the station roof.
func _badge(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for x: float in [-1.0, 1.0]:
		k.b(x, -0.05, -0.1, 0.12, 1.5, 0.12, &"steel")
		k.bar(Vector3(x, 1.2, -0.1), Vector3(x, 0.0, -0.9 if yaw == 0.0 else -0.7), 0.08, &"steel")
	var o := Vector3(0, 1.5, 0)
	k.drum(o, 1.35, 0.26, GOLD, 1, 28)
	k.drum(o + Vector3(0, 0, 0.06), 1.14, 0.26, WHITE, 1, 28)
	k.b(0, 1.5 - 0.78, 0.2, 0.46, 1.56, 0.14, BLUE, 0.0, true)
	k.b(0, 1.5 - 0.23, 0.2, 1.56, 0.46, 0.14, BLUE, 0.0, true)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var y := 2.05 - i * 0.5
			var reach := 3.5 - i * 0.6
			k.bar(Vector3(s * 1.15, y - 0.12, 0), Vector3(s * reach, y + 0.42 - i * 0.12, 0), 0.4, GOLD if i % 2 == 0 else WHITE, 0.16)

## Call box of the station: curved hood, lit glass, a receiver on its hook.
func _booth(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0, 1.4, 0.14, 1.1, &"concrete")
	k.b(0, 0.14, -0.4, 1.2, 2.2, 0.16, BLUE)
	for s: float in [-1.0, 1.0]:
		k.b(s * 0.6, 0.14, 0, 0.08, 2.2, 0.9, BLUE)
		k.b(s * 0.6, 1.0, 0.04, 0.1, 1.0, 0.62, &"pane_cool")
	for i in 5:
		var a := PI * (i + 0.5) / 5.0
		k.bar(Vector3(cos(a) * 0.68, 2.3 + sin(a) * 0.36, -0.55), Vector3(cos(a) * 0.68, 2.3 + sin(a) * 0.36, 0.62), 0.09, GOLD, 0.5)
	k.b(0, 1.1, -0.26, 0.56, 0.7, 0.16, &"steel_light")
	k.b(-0.12, 1.24, -0.15, 0.1, 0.4, 0.1, &"cable")
	for i in 6:
		k.b(0.1 + 0.1 * (i % 2), 1.3 + 0.12 * floori(i / 2.0), -0.17, 0.07, 0.08, 0.04, WHITE if i else &"lamp_red", 0.0, true)
	k.b(0, 2.36, 0.1, 0.8, 0.05, 0.3, &"lamp_cool", 0.0, true)
	c._col_xf(k.xf.translated_local(Vector3(0, 1.3, 0)), Vector3(1.4, 2.6, 1.1), false)

## Open tent of the first-aid post: bent frame, cloth with a slack edge, a table with what one needs first, a stretcher on trestles.
func _triage(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for x: float in [-1.9, 1.9]:
		for z: float in [-1.5, 1.5]:
			k.pipe(Vector3(x, 0, z), Vector3(x, 2.3, z), 0.05, &"steel_light", 8)
			k.b(x, 0, z, 0.3, 0.05, 0.3, &"steel")
			c._col_only(k.xf.translated_local(Vector3(x, 1.15, z)), Vector3(0.12, 2.3, 0.12))
		k.pipe(Vector3(x, 2.3, -1.5), Vector3(x, 2.9, 0), 0.05, &"steel_light", 8)
		k.pipe(Vector3(x, 2.9, 0), Vector3(x, 2.3, 1.5), 0.05, &"steel_light", 8)
	for i in 6:
		var x := -1.75 + i * 0.7
		var mat: StringName = WHITE if i % 2 else GOLD
		k.bar(Vector3(x, 2.33, -1.66), Vector3(x, 2.95, 0), 0.7, mat, 0.04)
		k.bar(Vector3(x, 2.95, 0), Vector3(x, 2.33, 1.66), 0.7, mat, 0.04)
		k.b(x, 2.1 + 0.05 * (i % 2), 1.66, 0.68, 0.26, 0.04, mat, 0.0, true)
		k.b(x, 2.12 - 0.05 * (i % 2), -1.66, 0.68, 0.24, 0.04, mat, 0.0, true)
	HallKit.Props.sheet(c, k.xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-1.92, 2.3, -0.2)), 2.5, 2.1, ChunkMats.tint_of(WHITE), 0.14, 1.0)
	k.b(0, 0, -1.0, 3.2, 0.95, 0.7, BLUE)
	k.b(0, 0.95, -1.0, 3.3, 0.06, 0.8, WHITE)
	c._prop_cols[c._cols.size()] = true
	c._col_xf(k.xf.translated_local(Vector3(0, 0.5, -1.0)), Vector3(3.3, 1.0, 0.8), false)
	for i in 5:
		k.b(-1.3 + i * 0.6, 1.01, -1.0 + 0.1 * (i % 2), 0.36, 0.2 + 0.1 * (i % 3), 0.3, [&"paint_red", WHITE, GOLD, WHITE, BLUE][i])
	k.b(0, 2.6, 0, 1.2, 0.07, 0.12, &"lamp_warm", 0.0, true)
	for x: float in [-0.7, 0.7]:
		k.bar(Vector3(x, 0, 0.3), Vector3(x + 0.1, 0.6, 0.55), 0.05, &"steel")
		k.bar(Vector3(x, 0, 0.8), Vector3(x + 0.1, 0.6, 0.55), 0.05, &"steel")
	k.b(0, 0.6, 0.55, 2.0, 0.08, 0.6, &"paint_red")

## Tall marker beside the approach: three rescue-gold discs, smaller with height, so that the pilot reads the wind side.
func _sky_marker(p: Vector3) -> void:
	k.at(p, 0.5)
	k.b(0, 0, 0, 1.4, 0.5, 1.4, &"concrete")
	k.cyl(0, 0.5, 0, 0.12, 6.2, WHITE, 10)
	c._col_xf(k.xf.translated_local(Vector3(0, 0.6, 0)), Vector3(1.4, 1.2, 1.4), false)
	for i in 3:
		k.drum(Vector3(0, 2.6 + i * 1.5, 0.16), 0.72 - i * 0.14, 0.12, GOLD if i % 2 == 0 else BLUE, 1, 22)
		k.drum(Vector3(0, 2.6 + i * 1.5, 0.2), 0.46 - i * 0.1, 0.12, WHITE, 1, 20)
	k.b(0, 6.7, 0, 0.2, 0.2, 0.2, &"lamp_red")

# ---- what is carried to the machine ---------------------------------------------------------------------------------
## Stretcher with raised sides on its trolley, a blanket roll, three straps; the lower tray is full.
func _c_litter(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.38, 0.38]:
		for z: float in [-0.36, 0.36]:
			k.drum(Vector3(x * w, 0.13, z * d), 0.13, 0.08, &"rubber", 1, 12)
			k.b(x * w, 0.2, z * d, 0.06, h - 0.44, 0.06, &"steel_light")
	k.b(0, 0.22, 0, w - 0.2, 0.42, d - 0.16, BLUE if a != BLUE else &"steel")
	k.b(0, h - 0.3, 0, w, 0.08, d - 0.06, &"steel_light")
	k.taper(0, h - 0.24, 0, w - 0.1, d - 0.3, w, d - 0.04, 0.234, a, 0.0, true)
	k.b(0.1, h - 0.1, 0, w - 0.5, 0.1, d - 0.36, b)
	k.drum(Vector3(-w * 0.38, h + 0.04, 0), 0.12, d - 0.4, &"paint_ochre", 1, 12)
	for i in 3:
		k.b(-w * 0.12 + i * w * 0.2, h - 0.12, 0, 0.08, 0.14, d - 0.02, &"cable")

## Oxygen bottles lying in a crate with cut-outs, valves to the same side.
func _c_oxygen(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.14, d, &"wood_old")
	for x: float in [-0.44, 0.0, 0.44]:
		k.b(x * w, 0.14, 0, 0.1, h - 0.3, d - 0.04, &"steel_light")
	var r := d * 0.15
	for row in 3:
		for i in 3:
			var p := Vector3(0.04 * ((i + row) % 2), 0.14 + r + row * r * 2.05, (i - 1) * r * 2.1)
			k.drum(p, r - 0.01, w * 0.84, a if (i + row) % 3 else b, 0, 14)
			k.drum(p + Vector3(w * 0.45, 0, 0), r * 0.4, 0.14, &"pipe_brass", 0, 8)
	k.b(0, h - 0.12, 0, w * 0.3, 0.12, d, a)

## Ground power unit: rounded shoulders, a big plug on its cable, louvres on both sides.
func _c_power(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.2, d - 0.1, &"trim")
	k.b(0, 0.2, 0, w, h * 0.56, d, a)
	k.taper(0, 0.2 + h * 0.56, 0, w, d, w - 0.5, d - 0.4, h * 0.44 - 0.2, a)
	for s: float in [-1.0, 1.0]:
		for i in 5:
			k.b(-w * 0.2, 0.32 + i * 0.09, s * (d * 0.5 + 0.005), w * 0.42, 0.045, 0.05, &"cable", 0.0, true)
		k.drum(Vector3(w * 0.28, h * 0.45, s * d * 0.5), 0.2, 0.08, b, 1, 18)
		k.drum(Vector3(w * 0.28, h * 0.45, s * (d * 0.5 + 0.03)), 0.13, 0.06, &"cable", 1, 16)
	k.b(0, h - 0.02, 0, w * 0.4, 0.06, 0.1, b)

func _c_chest(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for i in 2:
		var y := i * h * 0.5
		k.b(0.05 * i, y + 0.006, -0.04 * i, w - 0.12 * i, h * 0.5 - 0.046, d - 0.1 * i, a if i == 0 else b)
		k.b(0.05 * i, y + h * 0.5 - 0.06, -0.04 * i, w - 0.12 * i + 0.05, 0.05, d - 0.1 * i + 0.05, &"steel_light")
		for s: float in [-1.0, 1.0]:
			var z := s * (d * 0.5 - 0.05 * i) - 0.04 * i
			k.b(0.05 * i, y + h * 0.14, z, 0.12, h * 0.24, 0.05, b if i == 0 else a, 0.0, true)
			k.b(0.05 * i, y + h * 0.2, z, 0.36, h * 0.12, 0.05, b if i == 0 else a, 0.0, true)
			for x: float in [-0.32, 0.32]:
				k.b(x * w, y + h * 0.36, z, 0.14, 0.08, 0.07, &"trim", 0.0, true)

## Rescue winch with its cable drum between two cheeks, the hook hangs over the side.
func _c_winch(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.18, d, &"trim")
	for x: float in [-0.36, 0.36]:
		k.taper(x * w, 0.18, 0, 0.14, d - 0.1, 0.14, d * 0.4, h - 0.18, a)
	k.drum(Vector3(0, h * 0.54, 0), h * 0.3, w * 0.66, &"cable", 0, 18)
	for i in 6:
		k.drum(Vector3(-w * 0.27 + i * w * 0.108, h * 0.54, 0), h * 0.31 + 0.015, 0.06, b, 0, 18)
	k.b(0, 0.18, 0, w * 0.6, h * 0.24, d * 0.7, a)
	k.pipe(Vector3(-w * 0.46, h * 0.54, 0), Vector3(w * 0.46, h * 0.54, 0), 0.07, b, 10)
	k.b(w * 0.46, h * 0.3, 0, 0.1, h * 0.4, d * 0.5, GOLD if a != GOLD else BLUE)
