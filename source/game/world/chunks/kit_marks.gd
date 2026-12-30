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
func letter(p: Vector3, w: float, h: float) -> void:
	k.at(p)
	k.b(0, 0, 0.1, w, h, 0.24, &"panel_sand", 0.0, true)
	for i in 14:                                                 # airmail edge, red and blue in turn
		var x := (i + 0.5) * w / 14.0 - w * 0.5
		for y: float in [0.0, h - 0.24]:
			k.b(x, y, 0.25, w / 14.0 - 0.06, 0.24, 0.05, &"paint_red" if i % 2 else &"paint_blue", 0.0, true)
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(s * w * 0.46, h - 0.36, 0.28), Vector3(0, h * 0.42, 0.34), 0.07, &"paint_red", 0.3)
		k.bar(Vector3(s * w * 0.46, 0.36, 0.24), Vector3(s * 0.5, h * 0.46, 0.25), 0.05, &"slab_pale", 0.12)
		k.b(s * w * 0.36, -0.5, 0.0, 0.2, 0.7, 0.5, &"steel")
	k.drum(Vector3(0, h * 0.42, 0.36), 0.44, 0.12, &"paint_red", 1, 16)
	k.drum(Vector3(0, h * 0.42, 0.42), 0.26, 0.08, &"pipe_brass", 1, 14)

func postmark(p: Vector3, yaw: float, r: float) -> void:
	k.at(p, yaw)
	k.drum(Vector3(0, 0, 0.06), r, 0.1, &"panel_sand", 1, 30)
	ring(Vector3(0, 0, 0.14), r * 0.92, 0.14, 0.08, &"paint_blue", 28)
	ring(Vector3(0, 0, 0.14), r * 0.62, 0.09, 0.08, &"paint_blue", 24)
	k.b(0, -0.24, 0.12, r * 1.1, 0.48, 0.08, &"paint_red", 0.0, true)
	for s: float in [-1.0, 1.0]:
		for j in 3:
			for i in 5:
				var x := r + 0.2 + i * 0.44
				k.bar(Vector3(s * x, (j - 1) * 0.5 + 0.1 * sin(i * 1.7), 0.08), Vector3(s * (x + 0.44), (j - 1) * 0.5 + 0.1 * sin((i + 1) * 1.7), 0.08), 0.08, &"paint_blue", 0.13)

func croissant(p: Vector3) -> void:
	k.at(p)
	for i in 7:
		var a := lerpf(-0.95, 0.95, i / 6.0)
		var r := 1.05 - absf(i - 3) * 0.17
		var o := Vector3(sin(a) * 3.5, 3.4 - cos(a) * 2.3, 0)
		var turn := Basis(Vector3.BACK, a) * Basis(Vector3.BACK, PI * 0.5)
		c.vcyl(k.xf * o - k.xf.basis * turn * Vector3.UP * 0.55, r, 1.1, &"paint_ochre", 10, turn, r * 0.74)
		c.vcyl(k.xf * o - k.xf.basis * turn * Vector3.UP * 0.62, r + 0.05, 0.16, &"wood", 10, turn)
	for x: float in [-1.5, 1.5]:
		k.bar(Vector3(x, -0.4, 0), Vector3(x, 1.1, 0), 0.16, &"pipe_brass")
	k.b(0, -0.1, 0, 4.4, 0.16, 0.6, &"trim", 0.0, true)

func pot(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.taper(0, 0, 0.6, 2.4, 0.9, 1.6, 0.7, 2.6, &"paint_red", 0.0, true)
	k.taper(0, 2.6, 0.6, 1.7, 0.76, 0.6, 0.4, 0.4, &"paint_red")
	k.cyl(0, 3.0, 0.6, 0.18, 0.26, &"slab_pale", 10)
	k.bar(Vector3(-0.9, 0.7, 0.6), Vector3(-2.0, 2.3, 0.6), 0.34, &"slab_pale", 0.4)
	ring(Vector3(1.1, 1.4, 0.6), 0.8, 0.22, 0.3, &"slab_pale", 12, -PI * 0.5, PI * 0.5)
	for i in 3:
		k.bar(Vector3(-2.1 - 0.2 * (i % 2), 2.7 + i * 0.5, 0.6), Vector3(-2.3 + 0.2 * (i % 2), 3.2 + i * 0.5, 0.6), 0.1, &"slab_pale", 0.16)
	k.b(0, 1.0, 0.1, 0.3, 0.3, 0.9, &"steel")
	k.b(0, -0.16, 0.5, 3.0, 0.16, 1.0, &"trim", 0.0, true)

## Flying carp of cloth on a pole over the house. s < 0 swims the other way.
func koi(p: Vector3, s: float) -> void:
	k.at(p, 0.0 if s > 0.0 else PI)
	var size := absf(s)
	var last := Vector3(4.6, -1.3, 0) * size
	var radii := [0.95, 1.15, 1.2, 1.05, 0.82, 0.55, 0.3]
	for i in 7:
		var q := Vector3(4.6 - (i + 1) * 1.35, -1.3 + (i + 1) * 0.42 + 0.35 * sin(i * 0.9), 0.25 * sin(i * 1.1)) * size
		var up := (q - last).normalized()
		var side := up.cross(Vector3.BACK).normalized()
		var b := Basis(side, up, side.cross(up))
		c.vcyl(k.xf * last, float(radii[i]) * size, last.distance_to(q), &"paint_red" if i % 2 == 0 else &"paint_ochre", 10, k.xf.basis * b, float(radii[mini(i + 1, 6)]) * size)
		if i in [1, 3]:
			k.bar(last + Vector3(0, 0.9, 0) * size, last + Vector3(-1.1, 1.9, 0) * size, 0.08, &"paint_red", 0.7 * size)
		last = q
	for d: float in [-0.7, 0.7]:
		k.bar(last, last + Vector3(-1.7, 0.5 + d, 0) * size, 0.1, &"paint_red", 0.7 * size)
	var mouth := Vector3(4.6, -1.3, 0) * size
	c.vcyl(k.xf * (mouth + Vector3(0.02, -0.02, 0)), 0.98 * size, 0.18, &"slab_pale", 12, k.xf.basis * Basis(Vector3.BACK, -PI * 0.5 + 0.3))
	for z: float in [-0.86, 0.86]:
		k.drum(mouth + Vector3(-0.8, 0.45, z) * size, 0.26 * size, 0.16, &"paint_white", 1, 12)
		k.drum(mouth + Vector3(-0.8, 0.45, z * 1.08) * size, 0.13 * size, 0.16, &"cable", 1, 10)
	k.bar(Vector3(4.7 * size, -3.4, 0), Vector3(4.7 * size, 1.6, 0), 0.14, &"steel")
	k.drum(Vector3(4.7 * size, 1.7, 0), 0.2, 0.3, &"pipe_brass", 0, 12)

func marquee(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for i in 8:
		var x := (i - 3.5) * 0.96
		k.bar(Vector3(x, 0.6, 0.0), Vector3(x, 0.08, 1.1), 0.94, &"paint_red" if i % 2 else &"paint_white", 0.06)
		k.drum(Vector3(x, 0.02, 1.14), 0.42, 0.05, &"paint_red" if i % 2 else &"paint_white", 1, 14)
	k.b(0, 0.56, 0.0, 7.8, 0.12, 0.14, &"trim", 0.0, true)
	for x: float in [-3.7, 0.0, 3.7]:
		k.bar(Vector3(x, 0.0, 0.05), Vector3(x, 0.02, 1.1), 0.07, &"trim")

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

func snag(p: Vector3) -> void:
	k.at(p, 0.4)
	k.taper(0, -0.2, 0, 1.5, 1.4, 0.95, 0.9, 3.0, &"log")
	k.taper(0, 2.8, 0, 0.95, 0.9, 0.6, 0.55, 2.4, &"log", 0.2, false, Vector3(0.3, 0, 0.1))
	k.taper(0.3, 5.1, 0.1, 0.6, 0.55, 0.05, 0.2, 2.2, &"log", 0.2, false, Vector3(0.5, 0, 0.0))
	k.taper(-0.4, 3.6, 0.2, 0.55, 0.5, 0.1, 0.2, 3.0, &"log", -0.3, true, Vector3(-1.2, 0, 0.5))
	k.taper(-0.45, 0.6, 0.0, 0.7, 0.5, 0.2, 0.2, 3.4, &"wood", 0.1, false, Vector3(0.2, 0, 0))
	for i in 6:
		k.cyl(-0.72 + 0.06 * i, 0.9 + i * 0.52, 0.34 - 0.14 * i, 0.42 - 0.04 * i, 0.1, &"paint_ochre" if i % 2 else &"rust", 9, 0.3 - 0.03 * i)
	for a: float in [0.4, 2.2, 3.9, 5.2]:
		k.bar(Vector3(cos(a) * 0.5, 0.4, sin(a) * 0.5), Vector3(cos(a) * 1.7, -0.1, sin(a) * 1.7), 0.34, &"log", 0.3)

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

func canoe(p: Vector3) -> void:
	k.at(p)
	for i in 8:
		var a := (i / 8.0 - 0.5) * 2.0
		var b := ((i + 1) / 8.0 - 0.5) * 2.0
		for y: float in [0.0, 0.36, 0.72]:
			var bow := func(t: float) -> Vector3: return Vector3(t * 4.0, 0.3 + y * (1.0 - t * t * 0.7) + t * t * 0.75, 0.55 * (1.0 - t * t) * (1.0 - absf(y - 0.36) * 0.9))
			k.bar(bow.call(a), bow.call(b), 0.1, &"paint_red" if y > 0.1 else &"paint_white", 0.38)
	for x: float in [-1.9, 1.9]:
		k.b(x, -0.2, 0.2, 0.2, 0.3, 1.1, &"wood_old")
		k.bar(Vector3(x, 0, 0.7), Vector3(x, 1.4, 0.72), 0.12, &"wood_old")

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

func waterwheel(p: Vector3) -> void:
	k.at(p, PI)
	c.cover_col(p + Vector3(0.75, 0, 0), Vector3(4.1, 1.1, 2.6))          # its west end is built into the rock
	k.b(0, 0, 0, 5.8, 1.0, 2.4, &"sandstone")
	k.b(0, 1.0, 0, 6.0, 0.14, 2.6, &"slab_pale")
	var o := Vector3(0, 4.3, 0.2)
	for z: float in [-0.7, 0.7]:
		ring(o + Vector3(0, 0, z), 3.0, 0.3, 0.16, &"wood_old", 26)
		for i in 8:
			var a := TAU * i / 8.0
			k.bar(o + Vector3(0, 0, z), o + Vector3(cos(a), sin(a), 0) * 2.9 + Vector3(0, 0, z), 0.13, &"wood", 0.18)
		k.bar(Vector3(-1.4, 1.1, z * 1.6), Vector3(0, 4.3, z * 1.6), 0.24, &"wood_old", 0.24)
		k.bar(Vector3(1.4, 1.1, z * 1.6), Vector3(0, 4.3, z * 1.6), 0.24, &"wood_old", 0.24)
	for i in 16:
		var a := TAU * i / 16.0
		k.bar(o + Vector3(cos(a), sin(a), 0) * 2.6 + Vector3(0, 0, -0.75), o + Vector3(cos(a), sin(a), 0) * 2.6 + Vector3(0, 0, 0.75), 0.7, &"wood" if i % 4 else &"paint_blue", 0.08)
	k.drum(o, 0.34, 2.9, &"wood_old", 1, 12)

func sail(p: Vector3) -> void:
	k.at(p)
	for x: float in [-1.3, 1.3]:
		k.bar(Vector3(x * 1.1, 0, 0.9), Vector3(x * 0.4, 6.4, 0), 0.18, &"wood_old")
		k.bar(Vector3(x * 1.1, 0, -0.9), Vector3(x * 0.4, 6.4, 0), 0.18, &"wood_old")
	for i in 8:
		var t := i / 7.0
		var w := lerpf(2.5, 0.5, t)
		k.b(0, 2.6 + i * 0.48, 0.34 * sin(PI * t) + 0.5 * (1.0 - t), w, 0.47, 0.06, &"paint_white" if i % 3 else &"paint_blue", 0.0, true)
	k.bar(Vector3(-1.4, 2.56, 0.5), Vector3(1.4, 2.56, 0.5), 0.12, &"wood")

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

## Two scalloped cheeks with a rope drum between them, on brackets over a door.
func great_winch(p: Vector3, yaw: float, mat: StringName) -> void:
	k.at(p, yaw)
	k.b(0, -0.1, 0.5, 9.4, 0.22, 1.3, &"steel", 0.0, true)
	for x: float in [-3.4, 0.0, 3.4]:
		k.bar(Vector3(x, -0.1, 1.0), Vector3(x, -1.0, 0.05), 0.14, &"steel")
	k.drum(Vector3(0, 1.85, 0.6), 0.95, 4.0, &"cable", 0, 18)
	for i in 11:
		k.drum(Vector3(-1.75 + i * 0.35, 1.85, 0.6), 1.02, 0.2, &"wood", 0, 18)
	for s: float in [-1.0, 1.0]:
		k.b(s * 2.25, 0.1, 0.6, 0.3, 1.5, 1.1, &"paint_blue")
		k.drum(Vector3(s * 3.2, 1.8, 0.35), 1.7, 0.2, mat, 1, 24)
		ring(Vector3(s * 3.2, 1.8, 0.5), 1.5, 0.24, 0.2, &"steel_light", 22)
		for i in 6:
			var a := TAU * i / 6.0
			k.drum(Vector3(s * 3.2 + cos(a) * 0.9, 1.8 + sin(a) * 0.9, 0.48), 0.3, 0.06, &"cable", 1, 12)
		k.drum(Vector3(s * 3.2, 1.8, 0.55), 0.34, 0.3, &"pipe_brass", 1, 14)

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
		var mat: StringName = &"pipe_brass" if i % 2 == 0 else &"slab_pale"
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

func shoe_press(p: Vector3) -> void:
	k.at(p)
	k.b(0, 0, 0, 4.2, 0.5, 2.2, &"steel", 0.0, true)
	for s: float in [-1.0, 1.0]:
		k.b(s * 1.9, 0.5, 0, 0.4, 2.3, 2.0, &"crane_worn")
		k.taper(s * 0.95, 0.5, 0, 1.2, 1.4, 0.5, 1.4, 1.2, &"pipe_brass", 0.0, false, Vector3(s * 0.3, 0, 0))
	k.drum(Vector3(0.2, 1.8, 0), 0.92, 1.5, &"paint_red", 1, 22)
	k.drum(Vector3(0.45, 1.95, 0), 0.34, 1.8, &"steel_light", 1, 16)
	k.b(0, 2.8, 0, 4.4, 0.3, 2.2, &"crane_worn", 0.0, true)
	for x: float in [-1.6, 1.6]:
		k.bar(Vector3(x, 3.1, 0), Vector3(x, 4.2, 0), 0.2, &"steel")
	c.light(p + Vector3(0, 0.4, 3.0), 10.0, 2.6, Color("ff9c61"))

func rocker(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for q: Array in [[-3.9, 0.2, 1.6, &"pipe_brass"], [3.9, -0.5, 1.15, &"pipe_brass"]]:
		var o := Vector3(q[0], q[1], 0.4)
		k.drum(o, q[2], 0.26, q[3], 1, 26)
		k.drum(o + Vector3(0, 0, 0.1), q[2] * 0.72, 0.26, &"paint_green", 1, 24)
		k.drum(o + Vector3(0, 0, 0.2), 0.3, 0.4, &"steel_light", 1, 14)
		k.b(q[0], q[1] - q[2] - 0.5, 0.2, 1.4, q[2] + 0.4, 0.5, &"paint_green", 0.0, true)
	k.bar(Vector3(-3.9, 1.1, 0.75), Vector3(3.9, 0.1, 0.75), 0.2, &"paint_white", 0.34)
	for x: float in [-3.9, 3.9]:
		k.drum(Vector3(x, 1.1 if x < 0.0 else 0.1, 0.85), 0.26, 0.3, &"paint_red", 1, 14)

## Take-up reels, blue for the left way out and red for the right one.
func reels(p: Vector3) -> void:
	k.at(p)
	k.b(0, -2.4, 0, 8.0, 2.4, 1.2, &"steel")
	c._prop_cols[c._cols.size()] = true
	c.colbox(p - Vector3.UP * 2.4, Vector3(8.0, 2.4, 1.2))
	k.b(0, -2.0, 0.62, 8.0, 0.1, 0.18, &"trim", 0.0, true)
	for i in 10:
		k.b(-3.6 + i * 0.8, -1.9, 0.6, 0.5, 1.3, 0.08, &"paint_blue" if i < 5 else &"paint_red", 0.0, true)
	for s: float in [-1.0, 1.0]:
		var o := Vector3(s * 2.9, 3.6, 0.2)
		k.b(s * 2.9, 0, -0.2, 1.0, 3.6, 0.7, &"trim")
		k.drum(o, 2.5, 0.5, &"paint_blue" if s < 0.0 else &"paint_red", 1, 30)
		k.drum(o + Vector3(0, 0, 0.12), 1.5, 0.5, &"cable", 1, 26)
		ring(o + Vector3(0, 0, 0.36), 2.42, 0.2, 0.2, &"steel_light", 28)
		for i in 5:
			var a := TAU * i / 5.0 + 0.3
			k.bar(o + Vector3(0, 0, 0.4), o + Vector3(cos(a), sin(a), 0) * 2.4 + Vector3(0, 0, 0.4), 0.12, &"steel_light", 0.24)
		k.drum(o + Vector3(0, 0, 0.45), 0.42, 0.4, &"pipe_brass", 1, 18)
	c.light(p + Vector3(0, 2.6, 4.0), 11.0, 2.6, Color("ffe0b8"))

func scoop(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for i in 6:
		var w := 11.4 - i * 1.3
		k.b(0, i * 0.85, 0.75 - i * 0.05, w, 0.8, 1.5 - i * 0.12, &"paint_blue" if i % 2 == 0 else &"steel_light", 0.0, true)
		k.b(0, i * 0.85 + 0.76, 0.8 - i * 0.05, w + 0.16, 0.1, 1.6 - i * 0.12, &"trim", 0.0, true)
	k.b(0, 0.12, 1.5, 10.6, 0.5, 0.1, &"cable", 0.0, true)
	for i in 13:
		k.b(-5.1 + i * 0.85, 0.1, 1.54, 0.1, 0.56, 0.1, &"slab_pale", 0.0, true)

func bell(p: Vector3) -> void:
	k.at(p)
	for q: Array in [[0.0, 10.0, 3.0, 9.6, 2.9, 0.9, &"slab_pale"], [0.9, 9.6, 2.9, 8.6, 2.6, 1.5, &"paint_ochre"], [2.4, 8.6, 2.6, 6.4, 2.0, 1.5, &"rust"], [3.9, 6.4, 2.0, 3.0, 1.2, 1.1, &"paint_ochre"]]:
		k.taper(0, q[0], 0, q[1], q[2], q[3], q[4], q[5], q[6], 0.0, true)
	k.b(0, -0.1, 1.44, 9.2, 0.16, 0.1, &"lamp_warm", 0.0, true)
	for i in 10:
		k.b(-4.5 + i, 0.88, 1.42, 0.14, 1.38, 0.2, &"steel_light", 0.0, true)
	k.cyl(0, 5.0, 0, 0.6, 1.6, &"steel", 16)
	for s: float in [-1.0, 1.0]:
		k.b(s * 4.3, -4.9, -0.9, 1.5, 4.9, 1.1, &"brick_dark")
		k.b(s * 4.3, -0.3, -0.5, 1.7, 0.3, 1.7, &"pipe_brass")
		c._prop_cols[c._cols.size()] = true
		c.colbox(p + Vector3(s * 4.3, -4.9, -0.9), Vector3(1.5, 4.9, 1.1))
	c.light(p + Vector3(0, -0.8, 1.8), 10.0, 3.0, Color("ff9d52"))

func harp(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0.05, 10.4, 5.2, 0.1, &"slab_pale", 0.0, true)
	for i in 5:
		var x := -4.0 + i * 2.0
		for s: float in [-0.5, 0.5]:
			k.pipe(Vector3(x + s, 0.5 + 0.3 * i, 0.4), Vector3(x + s, 5.4, 0.4), 0.16, &"pipe_brass" if i % 2 == 0 else &"steel_light", 10)
			k.cyl(x + s, 4.6, 0.4, 0.24, 0.16, &"trim", 10)
		k.pipe(Vector3(x - 0.5, 0.5 + 0.3 * i, 0.4), Vector3(x + 0.5, 0.5 + 0.3 * i, 0.4), 0.16, &"pipe_brass" if i % 2 == 0 else &"steel_light", 10)
	for z: float in [0.3, 0.6]:
		k.pipe(Vector3(-5.2, 5.4 + z * 0.5, z), Vector3(5.2, 5.4 + z * 0.5, z), 0.24, &"rust", 12)

func balance(p: Vector3) -> void:
	k.at(p)
	for s: float in [-1.0, 1.0]:
		k.b(s * 5.8, -4.9, -0.1, 0.9, 4.9, 0.8, &"paint_red")
		k.b(s * 5.8, -4.9, -0.1, 1.5, 0.3, 1.0, &"trim")
		k.taper(s * 5.8, 0, -0.1, 1.2, 0.8, 0.2, 0.8, 0.7, &"steel_light")
		c._prop_cols[c._cols.size()] = true
		c.colbox(p + Vector3(s * 5.8, -4.9, -0.1), Vector3(1.0, 4.9, 0.9))
	k.bar(Vector3(-6.9, 1.1, 0), Vector3(6.9, 0.75, 0), 0.5, &"paint_white", 0.6)
	for i in 24:
		k.b(-6.3 + i * 0.55, 0.86, 0.28, 0.05, 0.34 if i % 4 == 0 else 0.18, 0.04, &"trim", 0.0, true)
	k.b(-3.6, 0.2, 0, 1.0, 1.8, 1.0, &"paint_red", 0.0, true)
	k.b(-3.6, 2.0, 0, 0.6, 0.4, 0.7, &"pipe_brass", 0.0, true)
	k.drum(Vector3(3.4, 2.3, 0.1), 1.5, 0.34, &"pipe_brass", 1, 28)
	k.drum(Vector3(3.4, 2.3, 0.18), 1.3, 0.34, &"paint_white", 1, 28)
	for i in 10:
		var a := lerpf(-2.3, 2.3, i / 9.0)
		var out := Vector3(sin(a), cos(a), 0)
		k.bar(Vector3(3.4, 2.3, 0.36) + out * 1.0, Vector3(3.4, 2.3, 0.36) + out * 1.2, 0.03, &"trim", 0.09)
	k.bar(Vector3(3.4, 2.3, 0.44), Vector3(4.1, 3.1, 0.44), 0.04, &"paint_red", 0.12)
	c.light(p + Vector3(0, 1.8, 3.6), 10.0, 2.4, Color("ffe3bd"))

func carpets(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	var mats: Array[StringName] = [&"paint_red", &"slab_pale", &"paint_blue", &"paint_ochre", &"paint_green"]
	for i in 11:
		var d := absf(i - 5)
		if d < 2.0:                                               # the way through stays open below
			k.cyl((i - 5) * 1.02, 4.2, 0.55, 0.42, 3.4 - d * 0.5, mats[i % 5], 14)
			k.cyl((i - 5) * 1.02, 7.6 - d * 0.5, 0.55, 0.13, 0.08, &"cable", 10)
			continue
		k.cyl((i - 5) * 1.02, 0.2, 0.55, 0.42, 7.0 - d * 0.75, mats[i % 5], 14)
		k.cyl((i - 5) * 1.02, 7.2 - d * 0.75, 0.55, 0.13, 0.08, &"cable", 10)
	for y: float in [0.1, 4.1]:
		for s: float in [-1.0, 1.0]:
			k.b(s * 3.85, y, 0.55, 3.8, 0.12, 1.1, &"wood_old", 0.0, true)
	k.b(0, 4.1, 0.55, 3.8, 0.14, 1.1, &"wood_old", 0.0, true)
	for s: float in [-1.0, 1.0]:
		c._prop_cols[c._cols.size()] = true
		c._col_xf(k.xf.translated_local(Vector3(s * 3.85, 2.0, 0.5)), Vector3(3.8, 4.0, 1.0), false)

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

func orrery(p: Vector3) -> void:
	k.at(p)
	k.bar(Vector3(0, 0, 0), Vector3(0, 5.2, 0), 0.07, &"pipe_brass")
	for i in 4:
		k.cyl(0, -0.62 + i * 0.31, 0, [0.4, 0.66, 0.66, 0.4][i], 0.31, &"paint_ochre", 16, [0.66, 0.7, 0.4, 0.12][i])
	for q: Array in [[1.5, 0.28, &"pipe_brass", 0.6, 0.24, &"paint_red"], [2.1, -0.36, &"steel_light", 2.4, 0.34, &"paint_blue"], [2.75, 0.2, &"pipe_brass", 4.6, 0.3, &"slab_pale"]]:
		var tilt := Basis(Vector3.BACK, q[1])
		for i in 26:
			var a := TAU * i / 26.0
			var b := TAU * (i + 1) / 26.0
			k.bar(tilt * Vector3(cos(a), 0, sin(a)) * q[0], tilt * Vector3(cos(b), 0, sin(b)) * q[0], 0.07, q[2])
		var o := tilt * Vector3(cos(q[3]), 0, sin(q[3])) * float(q[0])
		k.cyl(o.x, o.y - q[4], o.z, float(q[4]) * 0.6, q[4], q[5], 12, q[4])
		k.cyl(o.x, o.y, o.z, q[4], q[4], q[5], 12, float(q[4]) * 0.6)
		k.bar(Vector3.ZERO, tilt * Vector3(1, 0, 0) * float(q[0]), 0.05, &"steel")
		k.bar(Vector3.ZERO, tilt * Vector3(-1, 0, 0) * float(q[0]), 0.05, &"steel")
	c.light(p + Vector3(0, 0.9, 0), 9.0, 2.4, Color("ffdf9c"))

## Cut open centrifugal pump on its plate: dark scroll, bent brass vanes, red hub.
func impeller(p: Vector3, yaw: float, r: float) -> void:
	k.at(p, yaw)
	k.b(0, -r * 1.25, 0.05, r * 3.1, r * 2.5, 0.1, &"steel", 0.0, true)
	for x: float in [-1.4, 1.4]:
		for y: float in [-1.1, 0.0, 1.1]:
			k.drum(Vector3(x * r, y * r, 0.12), 0.06, 0.08, &"pipe_brass", 1, 8)
	k.drum(Vector3(0, 0, 0.12), r * 0.98, 0.1, &"cable", 1, 26)
	for i in 17:                                                 # scroll: it widens toward the outlet on the left
		var a := lerpf(-0.6, TAU - 1.1, i / 16.0)
		var b := lerpf(-0.6, TAU - 1.1, (i + 1) / 16.0)
		var wide := lerpf(0.98, 1.24, i / 16.0) * r
		k.bar(Vector3(cos(a), sin(a), 0) * wide + Vector3(0, 0, 0.28), Vector3(cos(b), sin(b), 0) * lerpf(0.98, 1.24, (i + 1) / 16.0) * r + Vector3(0, 0, 0.28), 0.36, &"trim", 0.17)
	for i in 6:
		var a := TAU * i / 6.0
		var last := Vector3(cos(a), sin(a), 0) * r * 0.2
		for j in 4:
			var t := (j + 1) / 4.0
			var next := Vector3(cos(a + t * 0.95), sin(a + t * 0.95), 0) * r * lerpf(0.2, 0.86, t)
			k.bar(last + Vector3(0, 0, 0.32), next + Vector3(0, 0, 0.32), 0.26, &"pipe_brass" if j < 3 else &"paint_ochre", 0.09)
			last = next
	k.drum(Vector3(0, 0, 0.36), r * 0.22, 0.4, &"paint_red", 1, 16)
	k.drum(Vector3(-r * 1.42, r * 0.95, 0.3), r * 0.3, r * 0.7, &"slab_pale", 0, 16)
	k.drum(Vector3(-r * 1.8, r * 0.95, 0.3), r * 0.4, 0.1, &"pipe_brass", 0, 16)

## Rocking beam over two pistons, a flat relief on a wall.
func beam_engine(p: Vector3, yaw: float, w: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0.05, w, 2.5, 0.1, &"tiles_teal", 0.0, true)
	k.bar(Vector3(-w * 0.42, 1.5, 0.18), Vector3(w * 0.42, 2.2, 0.18), 0.14, &"pipe_brass", 0.24)
	k.drum(Vector3(0, 1.85, 0.22), 0.2, 0.22, &"paint_red", 1, 16)
	for s: float in [-1.0, 1.0]:
		var y := 1.85 + s * 0.29
		k.b(s * w * 0.36, 0.1, 0.16, 0.42, 0.75, 0.22, &"slab_pale")
		k.b(s * w * 0.36, 0.85, 0.16, 0.5, 0.08, 0.26, &"pipe_brass")
		k.pipe(Vector3(s * w * 0.36, 0.9, 0.18), Vector3(s * w * 0.36, y, 0.18), 0.05, &"steel_light", 8)

## Hood over a gate in the colour of its reel.
func hood(p: Vector3, w: float, mat: StringName) -> void:
	k.at(p)
	k.taper(0, 0, 0.45, w, 1.3, w - 0.8, 0.5, 2.1, mat, 0.0, true, Vector3(0, 0, -0.35))
	k.b(0, -0.12, 0.48, w + 0.16, 0.2, 1.4, &"slab_pale", 0.0, true)
	for i in 5:
		k.b((i - 2) * (w - 0.8) / 5.0, 2.09, 0.12, (w - 0.8) / 5.0 - 0.16, 1.28, 0.12, &"pane_cool" if mat == &"paint_blue" else &"pane_warm", 0.0, true)
	k.b(0, 3.36, 0.2, w - 0.6, 0.16, 0.5, &"slab_pale", 0.0, true)
