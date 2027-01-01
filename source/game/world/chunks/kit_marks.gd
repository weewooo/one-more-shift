extends RefCounted
## The one thing per room that you see from the way in (or when you look back), built from plain shapes after Astra's room plans (MAP-1).
## The files in chunks/places/ call them. Everything hangs from something: a wall, a beam or its own feet.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")

var c: ChunkBase
var k: HallKit

func _init(room: ChunkBase) -> void:
	c = room
	k = HallKit.new(room)

func ring(o: Vector3, r: float, thick: float, depth: float, mat: StringName, n := 22, from := 0.0, to := TAU) -> void:
	for i in n:
		var a := lerpf(from, to, float(i) / n)
		var b := lerpf(from, to, float(i + 1) / n)
		k.bar(o + Vector3(cos(a), sin(a), 0) * r, o + Vector3(cos(b), sin(b), 0) * r, depth, mat, thick)

## Row of roofs behind a street front: houses with depth instead of a slice of brick. `side` points away from the street.
func roofs(p: Vector3, side: float, l: float) -> void:
	k.at(p)
	var n := maxi(2, roundi(l / 5.2))
	for i in n:
		var z := (i + 0.5) * l / n - l * 0.5
		var h: float = [2.6, 3.6, 1.9, 3.1][i % 4]
		var mat: StringName = [&"brick", &"brick_dark", &"brick", &"wall_green"][i % 4]
		k.b(side * 1.7, 0, z, 3.4, h, l / n - 0.1, mat)
		k.b(side * 1.7, h, z, 3.7, 0.16, l / n + 0.1, &"slab_pale", 0.0, true)
		k.taper(side * 1.8, h + 0.16, z, 3.4, l / n - 0.2, 1.4, l / n - 0.2, 1.1, &"roof_dark")
		k.b(side * 2.4, h + 0.6, z + 1.1, 0.6, 1.6, 0.6, &"brick_dark")
		k.b(-side * 0.02, h * 0.3, z, 0.06, h * 0.42, 1.2, &"pane_warm" if i % 3 == 0 else &"glass_dark", 0.0, true)
		k.b(-side * 0.05, h * 0.3 - 0.1, z, 0.2, 0.1, 1.5, &"slab_pale", 0.0, true)

# ---- town -----------------------------------------------------------------------------------------------------------
# ---- wood and canyon ------------------------------------------------------------------------------------------------
## Trestle with the idle wheel of a cable way.
func headframe(p: Vector3, h: float, r: float) -> void:
	k.at(p)
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(s * 3.2, 0, 0), Vector3(s * 0.9, h + r, 0), 0.3, &"wood_old", 0.3)
		k.bar(Vector3(s * 3.2, 0, 0), Vector3(-s * 1.5, h * 0.7, 0), 0.2, &"wood", 0.2)
		k.bar(Vector3(s * 0.5, h + r, 0.3), Vector3(s * 3.3, 0.3, 0.3), 0.05, &"cable")
	k.b(0, h * 0.68, 0, 5.4, 0.3, 0.34, &"wood", 0.0, true)
	k.b(0, h + r - 0.14, 0, 2.6, 0.28, 0.4, &"wood", 0.0, true)
	var o := Vector3(0, h + r, 0.45)
	ring(o, r, 0.24, 0.26, &"paint_ochre", 24)
	ring(o, r * 0.86, 0.08, 0.3, &"trim", 24)
	for i in 8:
		var a := TAU * i / 8.0
		k.bar(o, o + Vector3(cos(a), sin(a), 0) * r * 0.9, 0.1, &"wood", 0.14)
	k.drum(o, 0.28, 0.5, &"steel_light", 1, 14)

func mast(p: Vector3) -> void:
	k.at(p)
	for a: float in [0.0, TAU / 3.0, TAU * 2.0 / 3.0]:
		k.bar(Vector3(cos(a) * 0.9, 0, sin(a) * 0.9), Vector3(0, 1.8, 0), 0.12, &"wood_old")
	k.cyl(0, 0.4, 0, 0.09, 3.2, &"trim", 8)
	for i in 4:
		var a := TAU * i / 4.0 + 0.3
		var out := Vector3(cos(a), 0, sin(a))
		k.bar(Vector3(0, 3.4, 0), Vector3(0, 3.4, 0) + out * 1.7, 0.07, &"pipe_brass")
		c.vcyl(k.xf * (Vector3(0, 3.4, 0) + out * 1.7), 0.42, 0.42, &"paint_ochre" if i % 2 else &"paint_red", 10, Basis(out, PI * 0.5), 0.1)
	k.bar(Vector3(0, 2.6, 0), Vector3(1.6, 2.6, 0.4), 0.06, &"steel_light", 0.4)

func pumpjack(p: Vector3) -> void:
	k.at(p, -PI * 0.5)
	c.cover_col(p, Vector3(2.6, 1.0, 6.0))
	k.b(0, 0, 0, 6.0, 0.5, 2.4, &"concrete")
	k.b(-0.2, 0.5, 0, 5.4, 0.3, 1.5, &"steel")
	for z: float in [-0.7, 0.7]:
		k.bar(Vector3(-0.8, 0.8, z), Vector3(0.2, 5.2, z * 0.3), 0.24, &"paint_blue")
		k.bar(Vector3(1.4, 0.8, z), Vector3(0.4, 5.2, z * 0.3), 0.24, &"paint_blue")
	k.bar(Vector3(-3.0, 6.3, 0), Vector3(3.2, 5.0, 0), 0.34, &"paint_red", 0.5)
	for i in 6:                                                  # horse head: an arc that carries the cable
		var a := lerpf(2.2, 3.9, i / 5.0)
		k.bar(Vector3(-1.6 + cos(a) * 2.2, 6.2 + sin(a) * 1.6, 0), Vector3(-1.6 + cos(a + 0.34) * 2.2, 6.2 + sin(a + 0.34) * 1.6, 0), 0.44, &"paint_red", 0.7)
	k.bar(Vector3(-3.9, 5.4, 0), Vector3(-3.9, 0.9, 0), 0.05, &"cable")
	k.cyl(-3.9, 0, 0, 0.3, 1.1, &"steel_light", 12)
	for z: float in [-0.9, 0.9]:
		k.drum(Vector3(2.6, 1.9, z), 1.15, 0.24, &"paint_blue", 1, 16)
		k.b(2.6, 0.7, z * 1.2, 1.5, 0.7, 0.24, &"paint_red", 0.0, true)
		k.bar(Vector3(2.6, 1.9, z), Vector3(3.1, 5.0, z * 0.4), 0.14, &"steel_light")
	k.b(1.0, 0.8, 0, 1.5, 0.9, 1.0, &"paint_ochre")

# ---- halls ----------------------------------------------------------------------------------------------------------
func great_wheel(p: Vector3, yaw: float, r: float, mat: StringName) -> void:
	k.at(p, yaw)
	k.drum(Vector3(0, 0, 0.1), r * 1.06, 0.2, &"cable", 1, 28)
	ring(Vector3(0, 0, 0.3), r, 0.34, 0.4, mat, 26)
	for i in 12:
		var a := TAU * i / 12.0
		k.bar(Vector3(cos(a), sin(a), 0) * r * 0.24 + Vector3(0, 0, 0.3), Vector3(cos(a + 0.22), sin(a + 0.22), 0) * r * 0.88 + Vector3(0, 0, 0.42), 0.12, &"pipe_brass", r * 0.22)
	k.drum(Vector3(0, 0, 0.45), r * 0.26, 0.5, &"paint_white", 1, 18)
	k.drum(Vector3(0, 0, 0.7), r * 0.12, 0.2, &"paint_red", 1, 14)

## Glazed box on a wall or on its own feet: crane cab, signal box, dispatch office.
func signal_box(p: Vector3, yaw: float, w: float, mat: StringName, on_floor := false) -> void:
	k.at(p, yaw)
	var y := 0.0
	if on_floor:
		y = 3.0
		c._prop_cols[c._cols.size()] = true
		c._col_xf(k.xf.translated_local(Vector3(0, 1.5, 0.9)), Vector3(w, 3.0, 2.0), false)
		k.b(0, 0, 0.9, w, 3.0, 2.0, &"paint_green")
		k.b(0, 0, 0.9, w + 0.1, 0.2, 2.1, &"trim")
		for i in 7:
			k.b(-w * 0.5 + (i + 0.5) * w / 7.0, 0.3, 1.9, w / 7.0 - 0.14, 1.1, 0.06, &"wood" if i != 3 else &"wood_old", 0.0, true)
		for i in 5:
			k.b(-w * 0.5 + (i + 0.5) * w / 5.0, 1.6, 1.9, w / 5.0 - 0.3, 1.0, 0.06, &"glass_dark" if i != 2 else &"pane_warm", 0.0, true)
	k.b(0, y, 0.95, w + 0.4, 0.5, 2.0, mat, 0.0, true)
	k.b(0, y + 0.5, 0.85, w, 1.6, 1.7, &"cable", 0.0, true)
	var n := roundi(w / 0.95)
	for i in n:
		for j in 2:
			k.b(-w * 0.5 + (i + 0.5) * w / n, y + 0.58 + j * 0.78, 1.74, w / n - 0.12, 0.68, 0.06, &"pane_warm" if (i * 3 + j) % 5 else &"slab_pale", 0.0, true)
	for i in n + 1:
		k.b(-w * 0.5 + i * w / n, y + 0.5, 1.78, 0.1, 1.6, 0.1, &"trim", 0.0, true)
	k.b(0, y + 2.1, 1.0, w + 0.7, 0.3, 2.4, mat, 0.0, true)
	k.b(0, y + 2.4, 0.9, w * 0.5, 0.2, 1.6, &"steel", 0.0, true)
	c.light(k.xf * Vector3(0, y + 1.0, 3.6), 9.0, 2.6, Color("ffc37a"))

func cab(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0, 3.4, 0.5, 2.4, &"paint_white", 0.0, true)
	k.b(0, 0.5, 0, 3.2, 1.6, 2.2, &"cable", 0.0, true)
	for i in 4:
		for z: float in [-1.12, 1.12]:
			k.b(-1.2 + i * 0.8, 0.58, z, 0.7, 1.42, 0.06, &"pane_warm" if i != 1 else &"glass_dark", 0.0, true)
	for s: float in [-1.0, 1.0]:
		k.b(s * 1.62, 0.58, 0, 0.06, 1.42, 1.8, &"pane_warm", 0.0, true)
	k.b(0, 2.1, 0, 3.7, 0.5, 2.6, &"paint_blue", 0.0, true)
	for x: float in [-1.2, 1.2]:
		k.bar(Vector3(x, 2.6, 0), Vector3(x, 4.1, 0), 0.2, &"crane_worn")
	c.light(k.xf * Vector3(0, -0.4, 1.0), 10.0, 2.6, Color("ffab62"))

## Bright U-bends that climb out of a vessel and turn over at different heights.
func crown(p: Vector3, n: int) -> void:
	k.at(p)
	for i in n:
		var r := 1.2 + i * 0.75
		var mat := &"steel_light"
		var z := (i - (n - 1) * 0.5) * 0.6
		for s: float in [-1.0, 1.0]:
			k.pipe(Vector3(s * r, -0.6, z), Vector3(s * r, 1.0, z), 0.17, mat, 10)
			k.cyl(s * r, 0.5, z, 0.25, 0.16, &"steel_light", 12)
		var last := Vector3(r, 1.0, z)
		for j in 10:
			var a := PI * (j + 1) / 10.0
			var q := Vector3(cos(a) * r, 1.0 + sin(a) * r * 0.62, z)
			k.pipe(last, q, 0.17, mat, 10)
			last = q
	k.b(0, -0.75, 0, 1.2 * n + 2.0, 0.3, 1.8, &"steel", 0.0, true)
	c.light(p + Vector3(-1.6, 0.6, 3.0), 9.0, 2.6, Color("ffac65"))

func bell(p: Vector3) -> void:
	k.at(p)
	for q: Array in [[0.0, 10.0, 3.0, 9.6, 2.9, 0.9, &"trim"], [0.9, 9.6, 2.9, 8.6, 2.6, 1.5, &"steel"], [2.4, 8.6, 2.6, 6.4, 2.0, 1.5, &"steel_light"], [3.9, 6.4, 2.0, 3.0, 1.2, 1.1, &"steel"]]:
		k.taper(0, q[0], 0, q[1], q[2], q[3], q[4], q[5], q[6], 0.0, true)
	k.b(0, -0.1, 1.44, 9.2, 0.16, 0.1, &"lamp_warm", 0.0, true)
	for i in 10:
		k.b(-4.5 + i, 0.88, 1.42, 0.14, 1.38, 0.2, &"steel_light", 0.0, true)
	k.cyl(0, 5.0, 0, 0.6, 1.6, &"steel", 16)
	for s: float in [-1.0, 1.0]:
		k.b(s * 4.3, -4.9, -0.9, 1.5, 4.9, 1.1, &"concrete_dark")
		k.b(s * 4.3, -0.3, -0.5, 1.7, 0.3, 1.7, &"pipe_brass")
		c._prop_cols[c._cols.size()] = true
		c.colbox(p + Vector3(s * 4.3, -4.9, -0.9), Vector3(1.5, 4.9, 1.1))
	c.light(p + Vector3(0, -0.8, 1.8), 10.0, 3.0, Color("ff9d52"))

## Electric railcar at its platform. Its long sides are cover, its lit windows light the back hall.
func train(p: Vector3, l: float) -> void:
	k.at(p)
	c._prop_cols[c._cols.size()] = true
	c.colbox(p, Vector3(2.9, 3.6, l))
	for s: float in [-1.0, 1.0]:
		k.b(s * 0.72, 0, 0, 0.1, 0.14, l + 3.0, &"steel_light")
		for z: float in [-0.36, -0.28, 0.28, 0.36]:
			k.drum(Vector3(s * 0.8, 0.44, z * l), 0.42, 0.14, &"steel", 0, 16)
	k.b(0, 0.3, 0, 2.3, 0.4, l - 0.6, &"trim")
	k.b(0, 0.7, 0, 2.86, 1.05, l, &"tiles_teal")
	k.b(0, 1.75, 0, 2.7, 1.1, l - 0.1, &"cable", 0.0, true)
	k.b(0, 2.85, 0, 2.86, 0.3, l, &"slab_pale", 0.0, true)
	k.taper(0, 3.15, 0, 2.86, l, 1.9, l - 0.5, 0.42, &"steel_light")
	k.b(0, 1.68, 0, 2.94, 0.12, l + 0.04, &"slab_pale", 0.0, true)
	var n := int(l / 1.24)
	for s: float in [-1.0, 1.0]:
		for i in n:
			var z := (i + 0.5) * l / n - l * 0.5
			if i in [2, n - 3]:
				k.b(s * 1.44, 0.72, z, 0.06, 2.1, 1.0, &"paint_ochre", 0.0, true)
				k.b(s * 1.47, 1.7, z - 0.24, 0.05, 0.9, 0.36, &"pane_warm", 0.0, true)
				k.b(s * 1.47, 1.7, z + 0.24, 0.05, 0.9, 0.36, &"pane_warm", 0.0, true)
				continue
			k.b(s * 1.38, 1.86, z, 0.06, 0.9, l / n - 0.24, &"pane_warm" if i % 4 else &"glass_dark", 0.0, true)
			k.b(s * 1.4, 1.75, z + l / n * 0.5, 0.08, 1.1, 0.14, &"slab_pale", 0.0, true)
	for e: float in [-1.0, 1.0]:                                  # cab ends
		k.taper(0, 0.7, e * (l * 0.5 + 0.2), 2.8, 0.5, 2.5, 0.2, 2.3, &"tiles_teal", 0.0, false, Vector3(0, 0, -e * 0.15))
		for x: float in [-0.62, 0.62]:
			k.b(x, 1.9, e * (l * 0.5 + 0.36), 0.96, 0.86, 0.06, &"glass_dark", 0.0, true)
			k.drum(Vector3(x * 1.4, 1.2, e * (l * 0.5 + 0.44)), 0.17, 0.1, &"lamp_warm" if e > 0.0 else &"lamp_red", 1, 14)
		k.b(0, 2.86, e * (l * 0.5 + 0.2), 1.3, 0.34, 0.1, &"lamp_white", 0.0, true)
		k.b(0, 0.5, e * (l * 0.5 + 0.4), 2.2, 0.2, 0.16, &"steel", 0.0, true)
	c.light(p + Vector3(2.8, 1.9, l * 0.2), 8.0, 2.4, Color("ffd9a0"))
	c.light(p + Vector3(2.8, 1.9, -l * 0.3), 8.0, 2.2, Color("ffd9a0"))
