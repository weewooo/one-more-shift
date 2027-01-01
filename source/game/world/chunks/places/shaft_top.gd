extends "res://game/world/chunks/kit_fit.gd"
## Winding house: the engine with its drum stands on the hall floor, its two ropes run to the wheels under the roof. Under the landing the
## shutter gate through which the engine once came in.
const BARE := true
const RED := &"paint_red"
const INK := &"paint_blue"
const OAK := &"wood_old"

func build() -> void:
	_gate(Vector3(0, -12, -0.5))
	put("crate", 2.35, 0, -4.4, 1.9, 1.1, 1.1, 0, [OAK, OAK, INK])
	put("splice", -5.6, -6, -23.0, 2.2, 1.15, 0.9, 0, [INK, &"pipe_brass"])
	put("splice", 0.6, -6, -23.0, 1.9, 1.15, 0.9, 0, [OAK, RED])
	put("coil", -8.0, -12, -17.6, 2.4, 1.25, 1.9, 0, [&"steel", RED])
	put("tender", -3.0, -12, -21.4, 2.0, 1.25, 1.5, 90, [INK, &"paint_ochre"])
	put("tender", -3.0, -12, -28.4, 2.2, 1.25, 1.5, 90, [RED, OAK])
	put("coil", 6.4, -12, -36.4, 2.4, 1.25, 1.7, 10, [&"steel", INK])
	put("buffer", -5.4, -12, -39.6, 2.6, 1.15, 1.2, 0, [&"rust", OAK])
	put("splice", -9.6, -12, -5.4, 2.4, 1.15, 1.0, 90, [OAK, INK])
	put("coil", 9.2, -12, -21.9, 2.4, 1.25, 1.9, 90, [&"steel", RED])
	c.light(Vector3(3.6, 3.4, -7.6), 9.0, 3.2, Color("ffbf82"))
	c.light(Vector3(0, -8.6, -3.4), 10.0, 3.0, Color("ffbb71"))

## Closed shutter gate, 5.2 x 4.4 m: slats between two rails, the box of the roll above it, one lamp over it.
func _gate(p: Vector3) -> void:
	k.at(p, PI)
	k.b(0, 0, 0.1, 5.2, 4.4, 0.12, &"steel", 0.0, true)
	for i in 14:
		k.b(0, 0.14 + i * 0.31, 0.17, 5.2, 0.05, 0.05, &"trim", 0.0, true)
	k.b(0, 0, 0.18, 5.2, 0.16, 0.1, &"trim", 0.0, true)
	for s: float in [-1.0, 1.0]:
		k.b(s * 2.72, 0, 0.16, 0.26, 4.5, 0.32, &"trim")
	k.b(0, 4.4, 0.3, 5.8, 0.62, 0.6, &"steel", 0.0, true)
	k.b(3.2, 1.2, 0.1, 0.3, 0.44, 0.18, &"steel_light", 0.0, true)          # switch box of the gate
	k.pipe(Vector3(3.2, 1.64, 0.08), Vector3(3.2, 4.6, 0.08), 0.03, &"steel_light", 6)

# ---- cover ----------------------------------------------------------------------------------------------------------
## Splicer's bench: vice, an open rope end with its strands, a mallet.
func _c_splice(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.12, 0.12, d - 0.12, &"trim")
	k.b(0, 0.12, 0, w - 0.06, h - 0.24, d - 0.06, a)
	k.b(0, h - 0.12, 0, w + 0.06, 0.12, d + 0.06, &"wood")
	for s: float in [-1.0, 1.0]:
		for i in 3:
			k.b((i - 1) * w * 0.31, 0.22, s * (d * 0.5 - 0.02), w * 0.27, h - 0.5, 0.05, b if i == 1 else a, 0.0, true)
			k.drum(Vector3((i - 1) * w * 0.31, h * 0.56, s * (d * 0.5 + 0.02)), 0.05, 0.05, &"pipe_brass", 1, 10)
	k.b(-w * 0.34, h, 0, 0.22, 0.26, 0.4, &"steel")
	k.pipe(Vector3(-w * 0.5, h + 0.2, 0), Vector3(w * 0.12, h + 0.12, 0.05), 0.06, &"cable", 8)
	for i in 5:
		k.pipe(Vector3(w * 0.1, h + 0.12, 0.05), Vector3(w * 0.34, h + 0.04 + 0.04 * i, -0.2 + 0.11 * i), 0.018, &"steel_light", 5)

## Rope lying in a coil on its pallet, higher than it looks, bound three times.
func _c_coil(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.16, d, OAK)
	var r := minf(w, d) * 0.47
	for side: float in [-1.0, 1.0] if w > d * 1.2 else [0.0]:
		for i in 7:
			var y := 0.16 + i * (h - 0.16) / 7.0
			k.cyl(side * (w * 0.5 - r), y, 0, r - 0.03 * (i % 2), (h - 0.16) / 7.0 - 0.015, a if i % 3 else &"cable", 20)
		k.cyl(side * (w * 0.5 - r), h - 0.02, 0, r * 0.46, 0.04, &"trim", 16)
		for t in 3:
			var ang := TAU * t / 3.0 + 0.4
			k.b(side * (w * 0.5 - r) + cos(ang) * r, 0.16, sin(ang) * r, 0.12, h - 0.12, 0.12, b, -ang)

## Rail tender with closed sides, tools under the lid.
func _c_tender(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.32, 0.32]:
		for s: float in [-1.0, 1.0]:
			k.drum(Vector3(x * w, 0.2, s * d * 0.4), 0.2, 0.1, &"steel", 1, 16)
	k.b(0, 0.22, 0, w, 0.16, d - 0.14, &"trim")
	k.b(0, 0.38, 0, w - 0.1, h - 0.5, d - 0.1, a)
	for i in 3:
		for s: float in [-1.0, 1.0]:
			k.b((i - 1) * w * 0.32, 0.36, s * (d * 0.5 - 0.03), 0.1, h - 0.46, 0.08, &"steel_light", 0.0, true)
	k.b(0, h - 0.12, 0, w, 0.12, d, b)
	k.bar(Vector3(-w * 0.5, h + 0.05, -0.2), Vector3(w * 0.3, h + 0.05, 0.24), 0.06, &"wood")
	k.b(w * 0.3, h, 0.24, 0.12, 0.14, 0.34, &"steel_light", 0.4)

func _c_buffer(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.taper(0, -0.04, 0, w, d, w - 0.4, d * 0.6, h * 0.5, &"concrete")
	k.b(0, h * 0.44, 0, w, h * 0.5, d * 0.36, b)
	for s: float in [-1.0, 1.0]:
		for x: float in [-0.3, 0.3]:
			k.drum(Vector3(x * w, h * 0.68, s * d * 0.3), 0.16, 0.36, a, 1, 14)
			k.drum(Vector3(x * w, h * 0.68, s * d * 0.47), 0.24, 0.07, &"steel_light", 1, 18)
	k.b(0, h - 0.08, 0, w + 0.04, 0.08, d * 0.42, a)
