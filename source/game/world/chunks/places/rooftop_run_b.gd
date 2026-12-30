extends "res://game/world/chunks/kit_fit.gd"
## Second screening on the roof: the red letters call from the street side, and whoever turns round after them sees the show itself - a moon
## over a cut-out city on the back of the sign, two rows of seats before it, the projector with its reels behind them.
const BARE := true
const RED := &"paint_red"
const NIGHT := &"paint_blue"
const MOON := &"paint_white"

func build() -> void:
	_moon_city(Vector3(0.4, 0, -24.5))
	_projector(Vector3(-2.6, 0, -34.6))
	put("tickets", 2.6, 0, -2.9, 1.9, 1.15, 0.95, 0, [RED, MOON])
	put("speaker", -2.9, 0, -23.2, 1.7, 1.25, 1.1, 0, [NIGHT, RED])
	put("speaker", 3.8, 0, -23.2, 1.7, 1.25, 1.1, 0, [NIGHT, RED])
	put("stalls", -2.95, 0, -30.2, 3.2, 1.1, 1.0, 0, [RED, NIGHT])
	put("cans", 1.6, 0, -34.8, 2.2, 1.15, 1.0, 90, [&"steel_light", RED])
	put("cans", 7.4, 0, -21.2, 2.2, 1.15, 1.0, 80, [RED, &"steel_light"])
	put("tickets", -7.0, 0, -22.2, 2.0, 1.15, 1.0, 90, [NIGHT, MOON])
	for p: Array in [[0.2, -15.4, 4.0, 0.1], [0.8, -21.4, 4.0, 1.5], [0.6, -28.0, 4.4, 1.4], [0.4, -35.6, 3.6, 1.6]]:
		Ground.wear(c, Vector3(p[0], 0.03, p[1]), p[2], 1.2, p[3])
	# Tickets of last night, torn once.
	for i in 14:
		c.vbox(Vector3(-1.4 + 2.8 * fmod(i * 0.618, 1.0), 0.025, -26.4 - 6.0 * fmod(i * 0.37, 1.0)), Vector3(0.16, 0.006, 0.08), RED if i % 3 else MOON, i * 1.3)
	c.light(Vector3(0.4, 3.0, -27.6), 9.0, 3.0, Color("bcd0ff"))
	c.light(Vector3(-2.6, 2.0, -33.6), 5.0, 2.4, Color("ffcf8c"))
	c.light(Vector3(2.4, 2.2, -3.4), 4.5, 1.8, Color("ffb489"))

## Back of the sign, seen from the way out: night board, moon with its crescent shade, a skyline of eleven houses with lit windows, stars.
func _moon_city(p: Vector3) -> void:
	k.at(p, PI)
	k.b(0, 2.46, 0, 7.9, 3.1, 0.08, NIGHT, 0.0, true)
	for y: float in [2.4, 5.5]:
		k.b(0, y, 0.05, 8.1, 0.14, 0.2, &"steel_light", 0.0, true)
	for x: float in [-3.98, 3.98]:
		k.b(x, 2.4, 0.05, 0.14, 3.2, 0.2, &"steel_light", 0.0, true)
	var o := Vector3(1.7, 4.35, 0.08)
	k.drum(o, 0.95, 0.06, &"pane_warm", 1, 30)
	k.drum(o + Vector3(0.42, 0.18, 0.03), 0.78, 0.06, NIGHT, 1, 28)
	var x := -3.8
	for i in 11:
		var w: float = [0.8, 0.55, 0.9, 0.6, 0.7, 0.85, 0.5, 0.75, 0.6, 0.8, 0.5][i]
		var h: float = [0.9, 1.4, 0.7, 1.7, 1.1, 0.8, 1.9, 1.2, 0.7, 1.5, 1.0][i]
		k.b(x + w * 0.5, 2.54, 0.09, w - 0.02, h, 0.07, &"cable" if i % 2 else &"trim", 0.0, true)
		if i % 3 == 0:
			k.b(x + w * 0.5, 2.54 + h, 0.09, w * 0.4, 0.2, 0.07, &"cable" if i % 2 else &"trim", 0.0, true)
		for wx in int(w / 0.22):
			for wy in int(h / 0.3):
				if (wx * 3 + wy * 5 + i) % 4 == 0:
					k.b(x + 0.14 + wx * 0.2, 2.68 + wy * 0.28, 0.14, 0.09, 0.13, 0.03, &"pane_sun", 0.0, true)
		x += w
	for s: Array in [[-3.0, 5.0, 0.16], [-1.6, 4.7, 0.11], [-0.6, 5.2, 0.14], [0.4, 4.9, 0.09], [3.2, 5.1, 0.13], [-2.3, 4.4, 0.08]]:
		k.bar(Vector3(s[0] - s[2], s[1], 0.075), Vector3(s[0] + s[2], s[1], 0.075), 0.05, MOON)
		k.bar(Vector3(s[0], s[1] - s[2] * 1.3, 0.072), Vector3(s[0], s[1] + s[2] * 1.3, 0.072), 0.05, MOON)

## Projector on its cart: lamp house, brass lens toward the screen, two reels taller than the case.
func _projector(p: Vector3) -> void:
	k.at(p, 0.12 + PI)
	k.b(0, 0, 0, 0.9, 0.1, 1.6, &"trim")
	k.b(0, 0.1, 0, 0.8, 0.8, 1.4, &"wood_old")
	k.b(0, 0.9, 0, 0.7, 0.66, 1.3, &"steel")
	c._prop_cols[c._cols.size()] = true
	c._col_xf(k.xf.translated_local(Vector3(0, 0.8, 0)), Vector3(0.9, 1.6, 1.6), false)
	k.cyl(0.1, 1.56, -0.4, 0.12, 0.34, &"steel_light", 10)
	k.drum(Vector3(0, 1.24, 0.8), 0.13, 0.4, &"pipe_brass", 1, 16)
	k.drum(Vector3(0, 1.24, 1.02), 0.1, 0.04, &"lamp_warm", 1, 16)
	for reel: Array in [[0.36, 1.98, 0.46], [-0.42, 1.94, 0.4]]:
		var o := Vector3(0.44, reel[1], reel[0])
		k.drum(o, reel[2], 0.1, &"cable", 0, 24)
		for s: float in [-1.0, 1.0]:
			k.drum(o + Vector3(s * 0.06, 0, 0), reel[2] + 0.03, 0.02, RED, 0, 24)
			for i in 5:
				var a := TAU * i / 5.0
				k.drum(o + Vector3(s * 0.075, sin(a) * reel[2] * 0.58, cos(a) * reel[2] * 0.58), reel[2] * 0.2, 0.02, &"cable", 0, 12)
		k.b(0.3, reel[1] - 0.45, reel[0], 0.08, 0.5, 0.08, &"steel_light")
	for i in 3:
		k.b(0.36, 1.0 + i * 0.14, -0.2, 0.04, 0.05, 0.5, &"cable", 0.0, true)

# ---- things of the cinema -------------------------------------------------------------------------------------------
## Ticket counter: striped front, a till with its crank, a roll of tickets.
func _c_tickets(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.1, h - 0.2, d - 0.1, b)
	var n := int(w / 0.2)
	for s: float in [-1.0, 1.0]:
		for i in n:
			if i % 2 == 0:
				k.b(-w * 0.5 + (i + 0.5) * w / n, 0.12, s * (d * 0.5 - 0.03), w / n, h - 0.2, 0.05, a, 0.0, true)
	k.b(0, h - 0.08, 0, w + 0.08, 0.08, d + 0.08, a)
	k.b(-w * 0.22, h, 0, 0.44, 0.22, 0.4, &"steel_light")
	k.taper(-w * 0.22, h + 0.22, -0.06, 0.44, 0.28, 0.38, 0.12, 0.18, a)
	k.bar(Vector3(-w * 0.22 + 0.24, h + 0.16, 0), Vector3(-w * 0.22 + 0.36, h + 0.3, 0), 0.04, &"pipe_brass")
	k.drum(Vector3(w * 0.22, h + 0.13, 0), 0.13, 0.1, RED if a != RED else MOON, 1, 16)

## Loudspeaker chest: two cones behind a frame, a horn on top.
func _c_speaker(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, h - 0.05, d, a)
	k.b(0, h - 0.07, 0, w + 0.06, 0.07, d + 0.06, b)
	for s: float in [-1.0, 1.0]:
		for x: float in [-0.24, 0.24]:
			k.drum(Vector3(x * w, h * 0.42, s * d * 0.5), h * 0.29, 0.07, &"steel_light", 1, 22)
			k.drum(Vector3(x * w, h * 0.42, s * (d * 0.5 + 0.02)), h * 0.25, 0.07, &"cable", 1, 22)
			k.drum(Vector3(x * w, h * 0.42, s * (d * 0.5 + 0.04)), h * 0.09, 0.07, b, 1, 14)
		k.b(0, h * 0.8, s * d * 0.5, w * 0.7, h * 0.1, 0.05, &"cable", 0.0, true)

## Row of folding seats on a solid step, one seat still down.
func _c_stalls(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.34, d, b)
	k.b(0, 0.34, -d * 0.1, w - 0.04, h * 0.36, 0.3, b)
	var n := int(w / 0.62)
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * w / n
		k.taper(x, 0.42, -d * 0.12, w / n - 0.12, 0.2, w / n - 0.18, 0.12, h - 0.42, a, 0.0, true, Vector3(0, 0, -0.1))
		if i == 1:
			k.b(x, 0.62, d * 0.18, w / n - 0.14, 0.1, 0.42, a, 0.0, true)
		else:
			k.b(x, 0.6, d * 0.06, w / n - 0.14, 0.4, 0.12, a, 0.0, true)
	for i in n + 1:
		k.b(-w * 0.5 + i * w / n, 0.34, 0, 0.08, h * 0.5, d * 0.6, &"steel_light")

## Film cans, stacked by the dozen, no pile straight.
func _c_cans(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.14, d, &"wood_old")
	k.b(0, 0.14, 0, w - 0.06, 0.3, d - 0.06, NIGHT if a != NIGHT else RED)
	var n := int(w / 0.5)
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * w / n
		for j in 2:
			var z := (j - 0.5) * d * 0.46
			var high := 6 - ((i * 2 + j) % 3)
			for y in high:
				k.cyl(x + 0.02 * sin(i * 3.0 + y), 0.45 + y * (h - 0.45) / 6.0, z + 0.02 * cos(j + y * 2.0), 0.21, (h - 0.45) / 6.0 - 0.012, a if (y + i) % 4 else b, 16)
