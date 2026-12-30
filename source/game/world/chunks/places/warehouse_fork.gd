extends "res://game/world/chunks/kit_fit.gd"
## An orchestra on tour: its instruments wait here in their travelling cases, the crane sorts them for two lorries. Ochre cases leave on the
## left, blue ones on the right; between both gates glows the office of the dispatcher under three saw teeth of a roof.
const BARE := true
const OCHRE := &"paint_ochre"
const BLUE := &"paint_blue"

func build() -> void:
	marks.signal_box(Vector3(0, 0, -41.45), 0.0, 7.6, &"paint_green", true)
	k.at(Vector3(0, 5.6, -40.4))
	for i in 3:                                                   # saw teeth of the office roof, their steep side glows
		k.taper((i - 1) * 2.6, 0, 0, 2.5, 2.4, 0.2, 2.4, 1.3, &"paint_green", 0.0, true, Vector3(1.1, 0, 0))
		k.bar(Vector3((i - 1) * 2.6 - 1.2, 0.1, 1.22), Vector3((i - 1) * 2.6 + 1.0, 1.2, 1.22), 0.05, &"pane_warm", 0.34)
	for s: float in [-1.0, 1.0]:
		var mat := OCHRE if s < 0.0 else BLUE
		k.at(Vector3(s * 9.0, 4.4, -41.4))
		for i in 5:
			k.bar(Vector3((i - 2) * 1.04, 1.1, -0.12), Vector3((i - 2) * 1.04, 0.36, 1.5), 1.0, mat if i % 2 == 0 else &"slab_pale", 0.06)
			k.b((i - 2) * 1.04, 0.1, 1.5, 1.0, 0.3, 0.05, mat if i % 2 == 0 else &"slab_pale", 0.0, true)
		c.light(Vector3(s * 9.0, 3.6, -39.0), 8.0, 2.4, Color("ffcf8a") if s < 0.0 else Color("a8d4ff"))
		# Each side keeps its colour from the way in to its gate.
		put("case", s * 3.6, 0, -11.4, 2.3, 1.2, 1.2, 0, [mat, &"steel_light"])
		put("timpani", s * 2.8, 0, -17.0, 2.6, 1.1, 1.3, 0, [&"pipe_brass", mat])
		put("case", s * 3.2, 0, -29.4, 2.4, 1.25, 1.2, 90, [mat, &"steel_light"])
		put("bass", s * 4.4, 0, -35.0, 2.5, 1.15, 1.2, 0, [mat, &"steel_light"])
	put("piano", 0, 0, -23.8, 2.9, 1.3, 1.7, 12, [&"cable", &"slab_pale"])
	put("harps", -11.6, 0, -30.8, 1.6, 1.6, 2.6, 90, [&"wood", OCHRE])
	put("harps", 9.0, 0, -28.6, 1.6, 1.6, 2.4, 0, [&"wood", BLUE])
	put("bass", -8.2, 0, -26.4, 2.5, 1.15, 1.2, 90, [OCHRE, &"steel_light"])
	put("case", 6.6, 0, -4.6, 2.4, 1.2, 1.2, 0, [BLUE, &"steel_light"])
	put("timpani", 11.8, 4.0, -17.4, 2.6, 1.1, 1.3, 90, [&"pipe_brass", BLUE])
	put("case", -13.0, 4.0, -21.2, 1.9, 1.15, 1.0, 0, [OCHRE, &"steel_light"])
	# On the hook: a double bass in its case, on its way to the left.
	k.at(Vector3(-5.1, 2.6, -7.0), 0.4)
	_bass_body(OCHRE, &"steel_light", 0.0)
	c.light(Vector3(-4.0, 4.6, -5.6), 7.0, 2.2, Color("ffe0b0"))
	for s: float in [-1.0, 1.0]:
		Ground.tracks(c, Vector3(s * 1.0, 0.004, -26.0), Vector3(s * 5.6, 0.004, -31.0), Vector3(s * 9.0, 0.004, -40.6), 1.4, 0.22)
	Ground.wear(c, Vector3(0.2, 0.008, -4.6), 4.0, 1.3, 1.5)
	Ground.wear(c, Vector3(0.2, 0.008, -20.4), 3.4, 1.2, 0.2)

## Flight case: black frame, coloured skin, silver corners and butterfly catches, castors under it.
func _c_case(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.4, 0.4]:
		for z: float in [-0.34, 0.34]:
			k.drum(Vector3(x * w, 0.07, z * d), 0.07, 0.06, &"rubber", 1, 10)
	k.b(0, 0.14, 0, w - 0.06, h - 0.14, d - 0.06, a, 0.0, true)
	for y: float in [0.14, h * 0.62, h - 0.07]:
		k.b(0, y, 0, w, 0.07, d, b, 0.0, true)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			k.b(x * (w * 0.5 - 0.04), 0.14, z * (d * 0.5 - 0.04), 0.08, h - 0.14, 0.08, b)
			k.b(x * (w * 0.5 - 0.07), h - 0.16, z * (d * 0.5 - 0.07), 0.17, 0.17, 0.17, &"steel")
	for s: float in [-1.0, 1.0]:
		for x: float in [-0.28, 0.28]:
			k.b(x * w, h * 0.54, s * d * 0.5, 0.18, 0.2, 0.05, &"steel", 0.0, true)
		k.b(0, h * 0.28, s * (d * 0.5 - 0.01), w * 0.3, 0.26, 0.04, &"slab_pale", 0.0, true)

func _c_timpani(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for s: float in [-1.0, 1.0]:
		var x := s * w * 0.25
		k.cyl(x, 0.24, 0, 0.24, h * 0.36, a, 18, d * 0.44)
		k.cyl(x, 0.24 + h * 0.36, 0, d * 0.44, h - 0.38 - h * 0.36, a, 18, d * 0.47)
		k.cyl(x, h - 0.14, 0, d * 0.5, 0.08, &"steel", 18)
		k.cyl(x, h - 0.06, 0, d * 0.46, 0.05, &"slab_pale", 18)
		for i in 6:
			var g := TAU * i / 6.0
			k.bar(Vector3(x + cos(g) * d * 0.48, h - 0.1, sin(g) * d * 0.48), Vector3(x + cos(g) * d * 0.3, 0.12, sin(g) * d * 0.3), 0.05, &"steel_light")
		k.cyl(x, 0.0, 0, d * 0.34, 0.14, b, 14)

## Double bass in its hard case, lying: two round bouts, a waist, the long neck.
func _bass_body(a: StringName, b: StringName, y: float) -> void:
	k.drum(Vector3(-0.62, y + 0.42, 0), 0.5, 0.52, a, 1, 18)
	k.drum(Vector3(0.12, y + 0.42, 0), 0.38, 0.5, a, 1, 18)
	k.b(-0.26, y + 0.14, 0, 0.6, 0.56, 0.5, a, 0.0, true)
	k.b(0.78, y + 0.3, 0, 1.0, 0.26, 0.4, a, 0.0, true)
	for z: float in [-0.27, 0.27]:
		k.drum(Vector3(-0.62, y + 0.42, z), 0.42, 0.03, b, 1, 18)
		k.drum(Vector3(-0.62, y + 0.42, z * 1.02), 0.36, 0.03, a, 1, 18)
		k.b(0.8, y + 0.4, z * 0.8, 0.9, 0.06, 0.03, b, 0.0, true)
	k.b(-0.2, y + 0.8, 0, 0.3, 0.06, 0.08, &"cable", 0.0, true)

func _c_bass(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d, &"wood_old")
	for x: float in [-0.3, 0.3]:
		k.taper(x * w, 0.12, 0, 0.16, d - 0.1, 0.16, d - 0.4, 0.3, &"wood")
	var t := k.xf
	for s: float in [-1.0, 1.0]:
		k.xf = t.translated_local(Vector3(0, 0.12, s * d * 0.25))
		_bass_body(a if s > 0.0 else &"cable", b, 0.06)
	k.xf = t

## Grand piano on its side, wrapped in a pale blanket, on a sledge.
func _c_piano(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.16, d, &"wood_old")
	k.b(0, 0.16, 0.1, w - 0.2, h - 0.2, 0.44, a)
	k.taper(-0.3, 0.16, -0.36, w - 0.9, 0.5, w - 1.4, 0.44, h - 0.36, b)
	k.b(0, h - 0.1, 0.1, w - 0.16, 0.08, 0.5, b)
	for x: float in [-0.32, 0.0, 0.32]:
		k.b(x * w, 0.1, 0, 0.07, h - 0.06, d - 0.2, &"paint_red", 0.0, true)
	for i in 12:
		k.b(-w * 0.36 + i * 0.16, h * 0.55, 0.34, 0.13, 0.36, 0.04, &"paint_white" if i % 3 else &"cable", 0.0, true)
	for x: float in [-0.4, 0.4]:
		k.bar(Vector3(x * w, 0.16, d * 0.44), Vector3(x * w, h * 0.7, 0.3), 0.1, &"wood")

## Harps in open crates: the curved neck and the strings show between the boards.
func _c_harps(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.14, d, &"wood_old")
	for x: float in [-0.5, 0.0, 0.5]:
		for z: float in [-0.46, 0.46]:
			k.b(x * (w - 0.1), 0.1, z * d, 0.1, h - 0.1, 0.1, a)
	for z: float in [-0.46, 0.46]:
		for y: float in [0.5, h - 0.1]:
			k.b(0, y, z * d, w, 0.1, 0.06, a, 0.0, true)
	k.b(0, 0.14, 0, w - 0.3, 0.7, d - 0.3, b)
	for s: float in [-1.0, 1.0]:
		var o := Vector3(s * w * 0.24, 0.84, 0)
		k.bar(o + Vector3(-0.3, 0, 0), o + Vector3(-0.22, h - 0.98, 0), 0.12, &"pipe_brass")
		k.bar(o + Vector3(0.34, 0, 0), o + Vector3(-0.22, h - 0.98, 0), 0.16, &"wood_old", 0.1)
		for i in 6:
			k.bar(o + Vector3(-0.2 + i * 0.08, 0.02, 0), o + Vector3(-0.2 + i * 0.03, h - 1.02 - i * 0.05, 0), 0.015, &"slab_pale")
