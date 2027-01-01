extends "res://game/world/chunks/kit_fit.gd"
## Parcels office of the little station: counters, shelves with left luggage, oak panels.
const BARE := true
const House := preload("res://game/world/chunks/kit_house.gd")
const RED := &"paint_red"
const CREAM := &"slab_pale"
const OAK := &"wood"

func build() -> void:
	_courses(Vector3(-2.5, 0, -5.25), PI * 0.5, 9.3, 1.24)
	_courses(Vector3(5.9, 0, -10.0), 0.0, 11.0, 1.24)
	# Counters: parcel scales at the way in, two for lost luggage, ticket desk in the waiting room.
	put("scales", -2.0, 0, -3.7, 0.92, 1.14, 2.1, 0, [OAK, RED, CREAM])
	put("lost", 1.7, 0, -9.5, 2.6, 1.05, 0.92, 0, [OAK, &"pipe_brass", CREAM])
	put("lost", 7.9, 0, -9.5, 2.4, 1.2, 0.94, 0, [OAK, &"pipe_brass", CREAM])
	put("scales", 5.56, 0, -5.5, 1.9, 1.04, 0.95, 0, [&"wood_old", &"paint_green", CREAM])
	hang("cubbies", 4.75, 1.3, -9.84, 2.5, 1.6, 0.3, [OAK, CREAM])
	hang("cases", 7.9, 1.35, -9.8, 2.5, 1.7, 0.36, [&"wood_old", RED])
	hang("cubbies", -2.36, 1.4, -3.7, 0.28, 1.5, 2.1, [OAK, CREAM])
	hang("panel", 10.35, 0, -5.05, 2.2, 3.0, 0.09, [OAK, CREAM, &"wood_old"])
	hang("panel", 4.45, 0, -5.05, 2.1, 0.94, 0.08, [OAK, CREAM, &"wood_old"])
	hang("panel", 7.6, 0, -0.56, 6.0, 1.16, 0.1, [OAK, CREAM, &"wood_old"])
	hang("cases", 10.4, 1.4, -0.7, 1.8, 1.6, 0.34, [&"wood_old", &"paint_green"])
	hang("pegs", 11.4, 1.5, -2.5, 0.14, 1.0, 3.0, [OAK, &"pipe_brass", RED])
	var house := House.new(c)
	house.luggage(Vector3(10.25, 0, -9.15), 0.4, 1)
	for p: Vector3 in [Vector3(8.6, 3.75, -7.0), Vector3(6.8, 3.75, -2.5), Vector3(2.4, 3.75, -8.4), Vector3(-1.5, 3.75, -5.6)]:      # close under the ceiling
		_opal(p)
	c.light(Vector3(2.4, 2.9, -8.4), 5.2, 3.0, Color("ffce83"))
	c.light(Vector3(-1.5, 2.6, -5.6), 4.6, 1.8, Color("ffd49f"))
	c.light(Vector3(8.6, 2.9, -7.6), 5.4, 2.2, Color("ffe0b4"))
	c.light(Vector3(6.8, 2.9, -2.5), 5.0, 2.0, Color("ffd6a0"))

## Pale render to the rail, plaster above it. Never two bays of the same width.
func _courses(p: Vector3, yaw: float, l: float, h: float) -> void:
	k.at(p, yaw)
	var x := -l * 0.5
	var i := 0
	while x < l * 0.5 - 0.3:
		var w := minf([2.3, 1.7, 2.8, 2.0][i % 4], l * 0.5 - x)
		if _backed(k.xf * Vector3(x + w * 0.5, 0.6, 0.05)):
			k.b(x + w * 0.5, 0.02, 0.03, w - 0.16, h, 0.06, CREAM)
			k.b(x + w * 0.5, h + 0.02, 0.05, w, 0.09, 0.1, OAK, 0.0, true)
			k.b(x + w * 0.5, 0.02, 0.05, w, 0.14, 0.1, &"trim")
		x += w
		i += 1

func _backed(p: Vector3) -> bool:
	var out := k.xf.basis.z
	return c._solid_at(p - out * 0.2) and not c._solid_at(p + out * 0.2)

func _opal(p: Vector3) -> void:
	k.at(p)
	k.cyl(0, 0.3, 0, 0.03, 1.0, &"pipe_brass", 8)
	k.cyl(0, 0.2, 0, 0.12, 0.12, &"pipe_brass", 12, 0.05)
	k.cyl(0, 0.0, 0, 0.2, 0.2, &"lamp_warm", 14, 0.13)
	k.cyl(0, -0.1, 0, 0.11, 0.1, &"lamp_warm", 14, 0.2)

# ---- counters -------------------------------------------------------------------------------------------------------
## Oak counter with a parcel scale: brass pillar, round dial, a pan; two parcels tied with string.
func _c_scales(w: float, h: float, d: float, a: StringName, b: StringName, e: StringName) -> void:
	k.b(0, 0, 0, w - 0.14, 0.12, d - 0.14, &"trim")
	k.b(0, 0.12, 0, w - 0.06, h - 0.2, d - 0.06, a)
	k.b(0, h - 0.08, 0, w + 0.04, 0.08, d + 0.04, e)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			k.b((i - 1) * w * 0.31, 0.2, s * (d * 0.5 - 0.02), w * 0.27, h - 0.42, 0.05, b if i == 1 else &"wood_old", 0.0, true)
			k.b((i - 1) * w * 0.31, h * 0.55, s * (d * 0.5 + 0.01), 0.12, 0.05, 0.05, &"pipe_brass", 0.0, true)
	k.b(-w * 0.28, h, 0, 0.4, 0.07, 0.34, &"trim")
	k.cyl(-w * 0.28, h + 0.07, 0.08, 0.04, 0.32, &"pipe_brass", 8)
	k.drum(Vector3(-w * 0.28, h + 0.46, 0.08), 0.17, 0.07, &"pipe_brass", 1, 18)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(-w * 0.28, h + 0.46, 0.08 + s * 0.03), 0.14, 0.04, &"paint_white", 1, 18)
	k.b(-w * 0.28, h + 0.12, -0.1, 0.34, 0.03, 0.26, &"steel_light")
	k.b(w * 0.12, h, 0.04, 0.42, 0.26, 0.32, &"packing_board", 0.2)
	k.b(w * 0.12, h + 0.004, 0.04, 0.05, 0.265, 0.33, b, 0.2)
	k.b(w * 0.34, h, -0.08, 0.3, 0.17, 0.24, &"packing_board", -0.35)

## Lost luggage: slatted front, brass rail, a case that nobody asked for, an umbrella.
func _c_lost(w: float, h: float, d: float, a: StringName, b: StringName, e: StringName) -> void:
	k.b(0, 0, 0, w - 0.14, 0.12, d - 0.14, &"trim")
	k.b(0, 0.12, 0, w - 0.1, h - 0.2, d - 0.1, &"wood_old")
	for s: float in [-1.0, 1.0]:
		for i in int(w / 0.2):
			k.b(-w * 0.5 + 0.14 + i * 0.2, 0.14, s * (d * 0.5 - 0.03), 0.13, h - 0.26, 0.05, a)
		k.bar(Vector3(-w * 0.46, h * 0.24, s * (d * 0.5 + 0.03)), Vector3(w * 0.46, h * 0.24, s * (d * 0.5 + 0.03)), 0.05, b)
	k.b(0, h - 0.08, 0, w + 0.06, 0.08, d + 0.06, e)
	k.b(-w * 0.26, h, 0, 0.62, 0.2, 0.42, RED, 0.12)
	for x: float in [-0.18, 0.18]:
		k.b(-w * 0.26 + x, h + 0.002, 0, 0.05, 0.21, 0.43, &"wood_old", 0.12)
	k.bar(Vector3(w * 0.08, h + 0.05, -0.2), Vector3(w * 0.42, h + 0.05, 0.16), 0.07, &"paint_green")

# ---- fittings -------------------------------------------------------------------------------------------------------
## Pigeonholes with suitcases of all sizes, straps and brass corners.
func _w_cases(l: float, h: float, t: float, mats: Array) -> void:
	k.b(0, 0, 0.03, l, h, 0.05, _m(mats, 0))
	for y: float in [0.0, h * 0.5, h - 0.05]:
		k.b(0, y, t * 0.5, l, 0.06, t, &"wood", 0.0, true)
	for i in 4:
		k.b(-l * 0.5 + 0.03 + i * (l - 0.06) / 3.0, 0, t * 0.5, 0.06, h, t, &"wood")
	var kinds: Array[StringName] = [_m(mats, 1), &"wood_old", &"paint_blue", &"packing_board", &"paint_ochre", &"brick"]
	for i in 6:
		if i == 4:
			continue
		var x := ((i % 3) - 1) * (l - 0.06) / 3.0
		var y := (0.06 if i < 3 else h * 0.5 + 0.06)
		var ch: float = h * [0.3, 0.36, 0.24, 0.34, 0.3, 0.28][i]
		var cw: float = l / 3.0 * [0.74, 0.6, 0.8, 0.66, 0.7, 0.78][i]
		k.b(x, y, t * 0.5, cw, ch, t * 0.8, kinds[i])
		for s: float in [-0.28, 0.28]:
			k.b(x + s * cw, y, t * 0.52, 0.045, ch + 0.01, t * 0.82, &"trim")
		k.b(x, y + ch * 0.6, t * 0.93, 0.13, 0.04, 0.04, &"pipe_brass", 0.0, true)

func _w_cubbies(l: float, h: float, t: float, mats: Array) -> void:
	k.b(0, 0, 0.03, l, h, 0.05, _m(mats, 1))
	for i in 5:
		k.b(-l * 0.5 + 0.03 + i * (l - 0.06) / 4.0, 0, t * 0.5, 0.05, h, t, _m(mats, 0))
	for j in 4:
		k.b(0, j * (h - 0.05) / 3.0, t * 0.5, l, 0.05, t, _m(mats, 0), 0.0, true)
	for i in 12:
		if i % 5 == 2:
			continue
		var x := ((i % 4) + 0.5) * (l - 0.06) / 4.0 - l * 0.5 + 0.03
		k.b(x, floori(i / 4.0) * (h - 0.05) / 3.0 + 0.05, t * 0.45, l * (0.1 + 0.05 * (i % 3)), 0.12 + 0.07 * ((i * 5) % 3), t * 0.7, [&"packing_board", &"slab_pale", &"paint_red", &"packing_board"][i % 4])
	k.b(0, h, t * 0.6, l + 0.12, 0.1, t * 1.2, _m(mats, 0), 0.0, true)
