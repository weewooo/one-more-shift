extends "res://game/world/chunks/kit_fit.gd"
## The circus is stuck at the freight station: over the ramp hangs its lion with a mane of red blades, behind it the show organ faces those who
## come back. Drum cases, saddles and the pedestal of the elephant stand along the track, because nobody signed for them.
const BARE := true
const RED := &"paint_red"
const HONEY := &"paint_ochre"
const BLUE := &"paint_blue"
const IVORY := &"slab_pale"
const BRASS := &"pipe_brass"

func build() -> void:
	_lion(Vector3(2.4, 5.9, -11.8), 1.45)
	_organ(Vector3(0.2, 4.0, -34.4), PI)
	put("ticket", -3.2, 0, -5.2, 2.2, 1.12, 1.05, 8, [RED, IVORY])
	put("drums", -3.0, 0, -11.2, 2.4, 1.15, 1.15, -8, [BLUE, HONEY])
	put("saddles", -3.4, 0, -17.6, 2.4, 1.15, 1.0, 86, [&"wood", RED])
	put("pedestal", -2.9, 0, -23.8, 2.0, 1.1, 1.6, 0, [RED, IVORY])
	put("drums", -3.4, 0, -30.6, 2.4, 1.15, 1.15, 80, [RED, HONEY])
	put("ticket", -2.9, 0, -37.0, 2.2, 1.12, 1.05, -6, [BLUE, IVORY])
	put("pedestal", -3.2, 0, -43.4, 2.0, 1.1, 1.6, 0, [BLUE, HONEY])
	put("saddles", -2.9, 0, -49.6, 2.4, 1.15, 1.0, 10, [&"wood", BLUE])
	# One piece on each loading deck: without it there is nothing up there to hide behind, and the ramp leads up for nothing.
	put("drums", -9.0, 1.4, -8.4, 2.4, 1.15, 1.15, 4, [HONEY, BLUE])
	put("saddles", -9.2, 1.4, -40.6, 2.4, 1.15, 1.0, -6, [&"wood", RED])
	put("drums", 9.1, 1.4, -47.7, 2.4, 1.15, 1.15, -4, [BLUE, RED])
	put("pedestal", 9.2, 0, -33.4, 2.0, 1.1, 1.6, 0, [HONEY, RED])
	put("drums", -9.6, 0, -21.0, 2.4, 1.15, 1.15, 90, [BLUE, RED])
	put("saddles", 8.4, 0, -51.6, 2.4, 1.15, 1.0, 0, [&"wood", HONEY])
	# Show banners between the posts of the east wall, one animal each.
	for i in 3:
		_banner(Vector3(11.3, 1.5, -5.4 - i * 3.6), -PI * 0.5, i)
	for p: Array in [[-0.6, -4.2, 4.8, 1.5], [-0.8, -14.6, 5.0, 1.5], [-0.6, -27.0, 5.0, 1.6], [-0.8, -46.4, 5.0, 1.5]]:
		Ground.wear(c, Vector3(p[0], 0.006, p[1]), p[2], 1.3, p[3])
	for i in 40:                                                  # sawdust ring where they rehearsed
		var a := TAU * i / 40.0
		c.vbox(Vector3(-6.4 + cos(a) * 2.6, 0.006 + 0.0004 * (i % 5), -28.8 + sin(a) * 2.6), Vector3(0.5, 0.004, 0.34), HONEY if i % 3 else &"wood", -a)
	c.light(Vector3(2.0, 5.2, -8.6), 9.0, 3.6, Color("ffc484"))
	c.light(Vector3(0.2, 5.4, -37.4), 9.0, 3.0, Color("ffd199"))
	c.light(Vector3(-6.0, 3.6, -24.6), 8.0, 2.4, Color("ffbd83"))

## The lion: two rings of blades, a round honey face, brows, muzzle, ears. Both sides are painted.
func _lion(p: Vector3, r: float) -> void:
	k.at(p)
	for x: float in [-1.1, 1.1]:
		k.b(x, r * 0.8, 0, 0.06, 3.6, 0.06, &"steel")
	for ring in 2:
		var n := 18 - ring * 4
		for i in n:
			var a := TAU * (i + 0.5 * ring) / n
			var out := Vector3(cos(a), sin(a), 0)
			var long: float = r * ([1.62, 1.28][ring] + 0.1 * (i % 2))
			k.bar(out * r * 0.7, out * long * 0.86, 0.12 + 0.1 * ring, [RED, HONEY][ring] if i % 5 else &"brick", r * 0.3)
			k.bar(out * long * 0.84, out * long, 0.1 + 0.1 * ring, [RED, HONEY][ring] if i % 5 else &"brick", r * 0.15)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(0, 0, s * 0.1), r * 0.8, 0.22, HONEY, 1, 26)
		for e: float in [-1.0, 1.0]:
			k.drum(Vector3(e * r * 0.62, r * 0.66, s * 0.06), r * 0.24, 0.24, HONEY, 1, 16)
			k.drum(Vector3(e * r * 0.62, r * 0.66, s * 0.106), r * 0.13, 0.22, RED, 1, 14)
			k.bar(Vector3(e * r * 0.16, r * 0.26, s * 0.24), Vector3(e * r * 0.5, r * 0.42, s * 0.24), 0.05, &"trim", r * 0.09)
			k.drum(Vector3(e * r * 0.32, r * 0.18, s * 0.2), r * 0.1, 0.08, IVORY, 1, 14)
			k.drum(Vector3(e * r * 0.32, r * 0.18, s * 0.23), r * 0.05, 0.08, &"cable", 1, 12)
			k.drum(Vector3(e * r * 0.17, -r * 0.28, s * 0.22), r * 0.24, 0.12, IVORY, 1, 18)
			for w in 3:
				k.bar(Vector3(e * r * 0.34, -r * (0.2 + 0.08 * w), s * 0.29), Vector3(e * r * 0.72, -r * (0.12 + 0.14 * w), s * 0.29), 0.02, &"trim", 0.03)
		k.taper(0, -r * 0.2, s * 0.26, r * 0.12, 0.08, r * 0.34, 0.08, r * 0.17, &"trim", 0.0, true)
		k.b(0, -r * 0.62, s * 0.2, r * 0.34, r * 0.16, 0.08, RED, 0.0, true)

## Show organ: pipes in three steps, a red valance with gold teeth, two small bells.
func _organ(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for x: float in [-2.5, 2.5]:
		k.b(x, 1.4, 0, 0.08, 4.6, 0.08, &"steel")
	k.b(0, -0.5, 0, 5.6, 0.8, 0.6, BLUE)
	k.b(0, 0.3, 0.04, 5.8, 0.14, 0.72, HONEY)
	for i in 15:
		var x := (i - 7) * 0.36
		var h := 1.5 + 1.7 * (1.0 - absf(i - 7) / 7.0) + 0.16 * (i % 2)
		k.pipe(Vector3(x, 0.44, 0.1 * (i % 2)), Vector3(x, 0.44 + h, 0.1 * (i % 2)), 0.15, BRASS if i % 3 else IVORY, 12)
		k.b(x, 0.8, 0.1 * (i % 2) + 0.13, 0.15, 0.14, 0.08, &"cable", 0.0, true)
		k.taper(x, 0.44 + h, 0.1 * (i % 2), 0.3, 0.3, 0.12, 0.12, 0.13, RED if i % 3 else HONEY)
	for i in 12:
		k.drum(Vector3((i - 5.5) * 0.47, -0.5, 0.33), 0.23, 0.06, RED if i % 2 else HONEY, 1, 14)
	for i in 5:
		k.b((i - 2) * 1.08, -0.36, 0.32, 0.8, 0.5, 0.05, IVORY if i % 2 else RED, 0.0, true)
	k.b(0, 0.46, 0.44, 4.8, 0.08, 0.1, &"lamp_warm", 0.0, true)

func _banner(p: Vector3, yaw: float, kind: int) -> void:
	k.at(p, yaw)
	var ground: StringName = [BLUE, RED, &"paint_green"][kind]
	k.b(0, 0, 0.05, 2.6, 3.9, 0.06, ground, 0.0, true)
	for y: float in [-0.05, 3.85]:
		k.b(0, y, 0.09, 2.8, 0.12, 0.16, BRASS, 0.0, true)
	for i in 7:
		k.b((i - 3) * 0.37, 0.12, 0.09, 0.2, 0.2, 0.04, HONEY, PI * 0.25, true)
	match kind:
		0:                                                          # elephant on its ball
			k.drum(Vector3(0, 0.95, 0.1), 0.42, 0.05, RED, 1, 20)
			k.b(0, 1.4, 0.1, 1.1, 0.75, 0.06, IVORY, 0.0, true)
			k.drum(Vector3(0.62, 2.1, 0.11), 0.42, 0.06, IVORY, 1, 18)
			k.drum(Vector3(0.36, 2.1, 0.14), 0.3, 0.06, HONEY, 1, 16)
			k.bar(Vector3(0.9, 2.1, 0.12), Vector3(1.05, 2.7, 0.12), 0.05, IVORY, 0.18)
			k.bar(Vector3(1.05, 2.7, 0.12), Vector3(0.82, 3.05, 0.12), 0.05, IVORY, 0.15)
		1:                                                          # tent
			for s: float in [-1.0, 1.0]:
				for i in 3:
					k.bar(Vector3(s * (0.16 + i * 0.32), 1.5, 0.11), Vector3(s * (0.05 + i * 0.08), 2.7, 0.11), 0.05, IVORY if i % 2 == 0 else HONEY, 0.26)
			k.b(0, 0.8, 0.1, 1.9, 0.75, 0.05, IVORY, 0.0, true)
			k.b(0, 0.8, 0.13, 0.5, 0.6, 0.05, &"cable", 0.0, true)
			k.b(0.14, 2.75, 0.11, 0.3, 0.2, 0.05, BLUE, 0.0, true)
		2:                                                          # rings of the acrobat
			for i in 3:
				var o := Vector3((i - 1) * 0.62, 1.7 + 0.5 * (i % 2), 0.12)
				for j in 16:
					var a := TAU * j / 16.0
					var b := TAU * (j + 1) / 16.0
					k.bar(o + Vector3(cos(a), sin(a), 0) * 0.42, o + Vector3(cos(b), sin(b), 0) * 0.42, 0.05, [RED, IVORY, HONEY][i], 0.1)

# ---- cover ----------------------------------------------------------------------------------------------------------
func _c_ticket(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.14, d - 0.1, &"trim")
	var n := 9
	for i in n:
		k.b(-w * 0.5 + (i + 0.5) * w / n, 0.14, 0, w / n - 0.004, h - 0.24, d - 0.06 - 0.12 * absf(i - 4) / 4.0, a if i % 2 else b)
	k.b(0, h - 0.1, 0, w + 0.08, 0.1, d + 0.06, &"wood")
	for i in n:
		for s: float in [-1.0, 1.0]:
			k.drum(Vector3(-w * 0.5 + (i + 0.5) * w / n, h - 0.12, s * (d * 0.5)), w / n * 0.48, 0.05, b if i % 2 else a, 1, 12)
	k.drum(Vector3(-w * 0.26, h + 0.14, 0), 0.14, 0.12, RED, 0, 16)
	k.drum(Vector3(-w * 0.26 + 0.16, h + 0.14, 0), 0.14, 0.12, HONEY, 0, 16)
	k.b(w * 0.24, h, 0, 0.4, 0.2, 0.36, BRASS)

func _c_drums(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for i in 2:
		var x := (i - 0.5) * w * 0.5
		var r := minf(d, w * 0.48) * 0.5
		k.cyl(x, 0, 0, r, h - 0.1 * i, a if i == 0 else IVORY, 22)
		for y: float in [0.0, h - 0.128 - 0.1 * i]:                  # the lid stands a little out of its ring
			k.cyl(x, y, 0, r + 0.03, 0.12, b, 22)
		for j in 10:
			var t := TAU * j / 10.0
			var u := TAU * (j + 0.5) / 10.0
			k.bar(Vector3(x + cos(t) * (r + 0.01), 0.12, sin(t) * (r + 0.01)), Vector3(x + cos(u) * (r + 0.01), h - 0.14, sin(u) * (r + 0.01)), 0.03, b)
	k.bar(Vector3(-w * 0.42, h + 0.04, -0.2), Vector3(-w * 0.08, h + 0.05, 0.22), 0.04, &"wood")
	k.bar(Vector3(-w * 0.42, h + 0.04, 0.2), Vector3(-w * 0.08, h + 0.05, -0.22), 0.04, &"wood")

## Saddles on a beam, red cloths under them, over a closed chest.
func _c_saddles(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.52, d, BLUE if b != BLUE else &"paint_green")
	k.b(0, 0.52, 0, w + 0.05, 0.07, d + 0.05, a)
	for x: float in [-0.47, 0.47]:
		k.b(x * w, 0.56, 0, 0.1, h - 0.76, 0.2, a)
	k.pipe(Vector3(-w * 0.5, h - 0.26, 0), Vector3(w * 0.5, h - 0.26, 0), 0.09, a, 10)
	for i in 3:
		var x := (i - 1) * w * 0.3
		for s: float in [-1.0, 1.0]:
			k.bar(Vector3(x, h - 0.14, 0), Vector3(x, 0.66, s * d * 0.42), w * 0.24, [b, HONEY, b][i], 0.05)
			k.bar(Vector3(x, h - 0.1, 0), Vector3(x, h - 0.4, s * d * 0.3), w * 0.18, &"wood_old", 0.08)
		k.taper(x, h - 0.16, 0, w * 0.2, 0.26, w * 0.12, 0.14, 0.14, &"wood_old")
		k.b(x + w * 0.09, h - 0.06, 0, 0.05, 0.14, 0.12, BRASS)

## Drum of the elephant: diamond skirt, star on top.
func _c_pedestal(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	var r := minf(w, d) * 0.5
	for i in 2:
		var x := (i - 0.5) * (w - r * 2.0)
		k.cyl(x, 0, 0, r, h - 0.1, a, 22, r * 0.86)
	k.b(0, h - 0.1, 0, w - 0.1, 0.1, d * 0.88, b)
	for s: float in [-1.0, 1.0]:                                   # rail that carries the tiles between the two feet
		k.b(0, h * 0.3 + 0.14, s * d * 0.445, w * 0.86, 0.1, 0.05, a, 0.0, true)
	for i in 9:
		for s: float in [-1.0, 1.0]:
			k.b(-w * 0.4 + i * w * 0.1, h * 0.3 + 0.1 * (i % 2), s * (d * 0.47), 0.15, 0.3, 0.06, b if i % 2 else HONEY, 0.0, true)
	k.cyl(0, h, 0, r * 0.6, 0.02, a, 20)
	k.cyl(0, h + 0.02, 0, r * 0.36, 0.02, b, 18)
