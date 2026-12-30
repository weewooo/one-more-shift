extends "res://game/world/chunks/kit_fit.gd"
## Way up to the pirate radio: a tuning dial as tall as two men hangs beside the stair, its needle just short of the station; cables climb with
## the steps, and over the last tread the aerials of the crew stand against the sky.
const GREEN := &"paint_green"
const HONEY := &"paint_ochre"
const CREAM := &"slab_pale"

func build() -> void:
	_dial(Vector3(3.44, 7.6, -8.2), -PI * 0.5, 1.75)
	_windows(Vector3(-3.46, 5.2, -5.0), PI * 0.5, 2.6, 3.2)
	_windows(Vector3(-3.46, 8.2, -11.6), PI * 0.5, 3.0, 2.2)
	_meters(Vector3(3.44, 9.0, -13.6), -PI * 0.5)
	_waves(Vector3(0, 4.5, -0.52), PI)
	_mast(Vector3(-1.95, 10, -22.9))
	_dishes(Vector3(2.9, 10, -19.5))
	# Aerial leads: three cables in clips, up the left wall beside the lamps and over the edge of the roof.
	for i in 3:
		var y := 2.6 + 0.16 * i
		var mat: StringName = [&"cable", HONEY, &"paint_red"][i]
		c.vpipe(Vector3(-3.4, y, -2.0), Vector3(-3.4, y + 9.0, -18.2), 0.035, mat, 6)
	for i in 8:
		var t := (i + 0.5) / 8.0
		c.vbox(Vector3(-3.42, 2.5 + 9.0 * t, -2.0 - 16.2 * t), Vector3(0.12, 0.56, 0.14), &"trim")
	# Relay racks hang on the walls beside the climb, out of the way of the feet.
	for r: Array in [[Vector3(-3.1, 2.3, -4.6), PI * 0.5], [Vector3(3.1, 6.4, -11.8), -PI * 0.5], [Vector3(-3.1, 9.2, -16.4), PI * 0.5]]:
		_relay(r[0], r[1])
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

func _meters(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, -0.6, 0.05, 3.0, 1.2, 0.1, HONEY, 0.0, true)
	for i in 3:
		var x := (i - 1) * 0.96
		k.b(x, -0.4, 0.11, 0.8, 0.76, 0.06, &"trim", 0.0, true)
		k.b(x, -0.34, 0.15, 0.68, 0.64, 0.04, &"pane_warm", 0.0, true)
		var a: float = [2.3, 1.4, 0.8][i]
		k.bar(Vector3(x, -0.26, 0.18), Vector3(x + cos(a) * 0.44, -0.26 + sin(a) * 0.44, 0.18), 0.03, &"paint_red")

## Three arcs of the sender over the door, read from the stair when one looks back.
func _waves(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.drum(Vector3(0, 0, 0.1), 0.3, 0.16, &"paint_red", 1, 20)
	for ring in 3:
		var r := 0.85 + ring * 0.68
		for i in 14:
			var a := lerpf(0.35, PI - 0.35, i / 14.0)
			var b := lerpf(0.35, PI - 0.35, (i + 1) / 14.0)
			k.bar(Vector3(cos(a), sin(a), 0) * r + Vector3(0, 0, 0.08), Vector3(cos(b), sin(b), 0) * r + Vector3(0, 0, 0.08), 0.12, [CREAM, HONEY, GREEN][ring], 0.26)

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

func _dishes(p: Vector3) -> void:
	for i in 2:
		var o := p + Vector3(0.1 * i, 0, -0.95 * i)
		k.at(o, 2.5 - 0.5 * i)
		k.cyl(0, 0, 0, 0.05, 1.3 + 0.5 * i, &"steel", 8)
		var h := 1.4 + 0.5 * i
		for ring in 4:                                              # shallow bowl out of four rings
			var r := 0.12 + ring * 0.13
			k.drum(Vector3(0, h, 0.02 + 0.04 * ring * ring * 0.4), r + 0.06, 0.05, CREAM if ring < 3 else &"steel_light", 1, 20)
		k.bar(Vector3(0, h, 0), Vector3(0, h + 0.05, 0.62), 0.03, &"steel")
		k.b(0, h, 0.6, 0.1, 0.1, 0.12, HONEY)

func _relay(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, -0.1, 1.5, 1.15, 0.42, GREEN)
	k.b(0, 1.15, -0.1, 1.6, 0.06, 0.5, &"steel_light", 0.0, true)
	k.b(0, -0.1, -0.12, 1.3, 0.1, 0.36, &"trim", 0.0, true)
	for x: float in [-0.55, 0.55]:
		k.bar(Vector3(x, -0.06, 0.06), Vector3(x, -0.5, -0.3), 0.07, &"steel")
	for i in 4:
		for j in 2:
			k.drum(Vector3(-0.5 + i * 0.33, 0.36 + j * 0.42, 0.12), 0.11, 0.06, CREAM if (i + j) % 3 else &"lamp_warm", 1, 14)
			k.bar(Vector3(-0.5 + i * 0.33, 0.36 + j * 0.42, 0.17), Vector3(-0.44 + i * 0.33, 0.43 + j * 0.42, 0.17), 0.025, &"trim")
	for i in 3:
		k.pipe(Vector3(-0.4 + i * 0.4, 1.18, -0.1), Vector3(-0.4 + i * 0.4, 1.7 + 0.1 * i, -0.28), 0.03, &"cable", 6)
