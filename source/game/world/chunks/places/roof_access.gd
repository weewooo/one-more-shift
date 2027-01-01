extends "res://game/world/chunks/kit_fit.gd"
## Way up to the roof: one stair into the light, windows on the left. The mast stands beside the way out.
const GREEN := &"paint_green"
const HONEY := &"paint_ochre"
const CREAM := &"slab_pale"

func build() -> void:
	_windows(Vector3(-3.46, 5.2, -5.0), PI * 0.5, 2.6, 3.2)
	_windows(Vector3(-3.46, 8.2, -11.6), PI * 0.5, 3.0, 2.2)
	_mast(Vector3(-3.0, 10, -20.4))
	c.light(Vector3(1.6, 7.4, -8.0), 6.5, 3.4, Color("ffd08a"))
	c.light(Vector3(0.0, 3.2, -1.6), 5.0, 1.6, Color("ffe0b0"))

## Tuning dial: brass ring, milk glass that glows, long and short marks, a red needle and a hub.
func _dial(p: Vector3, yaw: float, r: float) -> void:
	k.at(p, yaw)
	k.b(0, -r - 0.24, 0.02, r * 2.0 + 0.5, r * 2.0 + 0.48, 0.08, GREEN, 0.0, true)
	for i in 30:
		var a := TAU * i / 30.0
		var b := TAU * (i + 1) / 30.0
		k.bar(Vector3(cos(a), sin(a), 0) * r + Vector3(0, 0, 0.16), Vector3(cos(b), sin(b), 0) * r + Vector3(0, 0, 0.16), 0.3, &"pipe_brass", 0.14)
	k.drum(Vector3(0, 0, 0.09), r - 0.05, 0.08, &"pane_warm", 1, 30)
	for i in 25:
		var a := lerpf(-0.6, PI + 0.6, i / 24.0)
		var out := Vector3(cos(a), sin(a), 0)
		var long := i % 4 == 0
		k.bar(out * (r * (0.66 if long else 0.78)) + Vector3(0, 0, 0.15), out * r * 0.9 + Vector3(0, 0, 0.15), 0.03, &"trim" if i < 19 else &"paint_red", 0.1 if long else 0.05)
	var n := Vector3(cos(0.95), sin(0.95), 0)
	k.bar(-n * r * 0.24 + Vector3(0, 0, 0.2), n * r * 0.84 + Vector3(0, 0, 0.2), 0.04, &"paint_red", 0.09)
	k.drum(Vector3(0, 0, 0.2), r * 0.15, 0.16, &"pipe_brass", 1, 18)
	for x: float in [-0.55, 0.0, 0.55]:
		k.b(x * r, -r * 0.62, 0.15, 0.22, 0.3, 0.05, &"glass_dark", 0.0, true)

func _windows(p: Vector3, yaw: float, w: float, h: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0.03, w, h, 0.05, &"pane_cool", 0.0, true)
	for i in 4:
		k.b(-w * 0.5 + i * w / 3.0, 0, 0.08, 0.09, h, 0.12, &"trim", 0.0, true)
	for i in 3:
		k.b(0, i * h / 2.0 - (0.09 if i == 2 else 0.0), 0.08, w + 0.09, 0.09, 0.12, &"trim", 0.0, true)
	k.b(0, -0.14, 0.12, w + 0.3, 0.12, 0.26, CREAM, 0.0, true)
	k.b(w * 0.17, h * 0.5 + 0.06, 0.24, w / 3.0 - 0.1, 0.05, 0.36, &"trim", 0.0, true)          # one pane stands open

## Grid mast with four beams and a wire net between them: the thing one climbs toward.
func _mast(p: Vector3) -> void:
	k.at(p, 0.3)
	k.b(0, 0, 0, 0.7, 0.4, 0.7, &"concrete")
	c._col_xf(k.xf.translated_local(Vector3(0, 0.6, 0)), Vector3(0.6, 1.2, 0.6), false)
	for i in 3:
		var a := TAU * i / 3.0
		k.pipe(Vector3(cos(a) * 0.24, 0.3, sin(a) * 0.24), Vector3(cos(a) * 0.1, 7.6, sin(a) * 0.1), 0.035, &"paint_red", 6)
	for i in 9:
		var t := i / 9.0
		var r := lerpf(0.24, 0.1, t)
		var a := TAU * (i % 3) / 3.0
		k.bar(Vector3(cos(a) * r, 0.5 + t * 7.0, sin(a) * r), Vector3(cos(a + 2.1) * r, 1.2 + t * 7.0, sin(a + 2.1) * r), 0.03, CREAM)
	for beam: Array in [[7.2, 0.2, 7], [6.0, 1.3, 6], [4.9, -0.8, 5]]:
		var d := Vector3(cos(beam[1]), 0, sin(beam[1]))
		var n := Vector3(-d.z, 0, d.x)
		k.bar(Vector3(0, beam[0], 0) - d * 0.5, Vector3(0, beam[0], 0) + d * 2.0, 0.05, &"steel_light")
		for i in int(beam[2]):
			var o: Vector3 = Vector3(0, beam[0], 0) + d * (-0.4 + i * 2.3 / beam[2])
			var l := 0.62 - i * 0.05
			k.bar(o - n * l, o + n * l, 0.035, &"steel_light" if i else HONEY)
	k.b(0, 7.6, 0, 0.14, 0.2, 0.14, &"lamp_red", 0.0, true)
