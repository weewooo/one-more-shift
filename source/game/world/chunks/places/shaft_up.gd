extends "res://game/world/chunks/kit_fit.gd"
## Last shift of the pit: the depth dial over the first landing still points at the level where the cage stopped. Up in the relay loft hang the
## brass checks of the men, and their lamps stand charged in the rack by the way out.
const BARE := true
const OAK := &"wood_old"
const COPPER := &"pipe_brass"
const RUST := &"rust"

func build() -> void:
	_dial(Vector3(0, 6.1, -13.36), 1.8)
	_header(Vector3(0, 4.05, -0.52))
	_gong(Vector3(3.5, 13.3, -13.4))
	_checks(Vector3(-4.36, 13.0, -23.2), PI * 0.5)
	_lamps(Vector3(4.0, 12, -23.4), -PI * 0.5)
	# Foot of the pit: what goes down with the next cage.
	put("shoes", -2.4, 0, -5.2, 2.2, 1.1, 1.2, 0, [OAK, RUST])
	put("props", 4.7, 0, -12.6, 2.4, 1.1, 1.0, 0, [&"wood", RUST])
	put("shoes", -0.2, 4, -12.9, 2.0, 1.1, 0.85, 0, [&"wood", &"paint_red"])
	put("governor", -5.4, 8, -4.6, 1.5, 1.2, 1.9, 0, [&"paint_green", COPPER])
	put("shoes", 3.4, 12, -12.9, 1.9, 1.15, 0.85, 0, [&"paint_green", COPPER])
	put("props", -3.3, 12, -24.6, 1.9, 1.05, 0.9, 40, [&"wood", RUST])
	put("shoes", 3.3, 12, -17.3, 1.9, 1.1, 0.9, -25, [OAK, &"paint_red"])
	# Loft: timber cribs over the concrete, caps under the beams, boards where the men walked.
	for s: float in [-1.0, 1.0]:
		for i in 4:
			var z := -16.6 - i * 2.9
			if s > 0.0 and i in [0, 1]:                              # the window stays free
				c.vbox(Vector3(4.36, 12, z), Vector3(0.12, 1.5, 2.5), OAK)
				continue
			if s < 0.0 and i == 2:
				continue
			for j in 5:
				c.vbox(Vector3(s * (4.36 + 0.02 * (j % 2)), 12.02 + j * 0.3, z), Vector3(0.12, 0.27, 2.5), &"wood" if (i + j) % 3 == 0 else OAK)
			c.vbox(Vector3(s * 4.26, 12, z + 1.4), Vector3(0.24, 4.4, 0.256), OAK)
			c.vbar(Vector3(s * 4.2, 15.2, z + 1.4), Vector3(s * 3.1, 16.6, z + 1.4), 0.2, OAK)
	for z: float in [-15.2, -18.1, -21.0, -23.9]:
		c.vbox(Vector3(0, 16.5, z), Vector3(8.6, 0.26, 0.26), OAK)
	for i in 9:
		c.vbox(Vector3(-0.9 + 0.62 * (i % 3) + 0.05 * sin(i * 2.0), 12.004, -17.4 - 3.6 * floori(i / 3.0)), Vector3(0.56, 0.02, 3.4 - 0.3 * (i % 2)), OAK if i % 4 else &"wood")
	Ground.oil(c, Vector3(1.4, 0, -8.2), 0.9, 0.7)
	Ground.wear(c, Vector3(-1.6, 0.006, -2.2), 3.2, 1.0, 0.3)
	c.light(Vector3(0.6, 7.6, -11.6), 7.5, 3.4, Color("ffc98a"))
	c.light(Vector3(2.6, 14.4, -23.2), 6.5, 3.0, Color("ffbe78"))
	c.light(Vector3(-2.8, 14.6, -22.6), 5.5, 1.8, Color("ffd39a"))

## Depth dial: copper rim, ivory face, one long mark per level; the red hand stopped at ten.
func _dial(p: Vector3, r: float) -> void:
	k.at(p)
	k.drum(Vector3(0, 0, 0.04), r + 0.06, 0.1, OAK, 1, 32)
	for i in 32:
		var a := TAU * i / 32.0
		var b := TAU * (i + 1) / 32.0
		k.bar(Vector3(cos(a), sin(a), 0) * r + Vector3(0, 0, 0.14), Vector3(cos(b), sin(b), 0) * r + Vector3(0, 0, 0.14), 0.3, COPPER, 0.18)
	k.drum(Vector3(0, 0, 0.1), r - 0.08, 0.1, &"slab_pale", 1, 32)
	for i in 28:
		var a := TAU * i / 28.0
		var out := Vector3(cos(a), sin(a), 0)
		var big := i % 7 == 0
		k.bar(out * r * (0.6 if big else 0.76) + Vector3(0, 0, 0.17), out * r * 0.88 + Vector3(0, 0, 0.17), 0.03, &"trim", 0.13 if big else 0.06)
	var n := Vector3(cos(2.5), sin(2.5), 0)
	k.bar(-n * r * 0.3 + Vector3(0, 0, 0.23), n * r * 0.6 + Vector3(0, 0, 0.23), 0.05, &"paint_red", 0.12)
	k.bar(n * r * 0.55 + Vector3(0, 0, 0.23), n * r * 0.86 + Vector3(0, 0, 0.23), 0.05, &"paint_red", 0.26)
	k.drum(Vector3(0, 0, 0.22), 0.24, 0.24, COPPER, 1, 18)
	for x: float in [-0.5, 0.5]:                                      # rods of the works go up to the winder
		k.pipe(Vector3(x, r - 0.1, 0.12), Vector3(x, r + 3.2, 0.12), 0.05, COPPER, 8)

## Oak header with braces over the way in: the look back from the first landing.
func _header(p: Vector3) -> void:
	k.at(p, PI)
	k.b(0, 0, 0.1, 9.6, 0.42, 0.34, OAK)
	k.b(0, 2.5, 0.1, 9.6, 0.34, 0.3, OAK)
	for i in 5:
		var x := -4.4 + i * 2.2
		k.b(x, 0.42, 0.1, 0.3, 2.1, 0.26, OAK)
		if i < 4:
			var s := 1.0 if i % 2 else -1.0
			k.bar(Vector3(x + 1.1 - s * 0.9, 0.5, 0.08), Vector3(x + 1.1 + s * 0.9, 2.44, 0.08), 0.2, &"wood")
		k.b(x, 0.3, 0.26, 0.42, 0.12, 0.06, RUST)
	# Crossed hammer and pick, the sign of the trade.
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(-s * 0.8, 0.8, 0.34), Vector3(s * 0.7, 2.2, 0.34), 0.09, &"wood")
		k.bar(Vector3(s * 0.7 - 0.36, 2.2 + s * 0.3, 0.36), Vector3(s * 0.7 + 0.36, 2.2 - s * 0.3, 0.36), 0.14, &"steel_light", 0.24)

func _gong(p: Vector3) -> void:
	k.at(p)
	for i in 4:
		k.drum(Vector3(0, 0.6, 0.12 + 0.05 * i), 0.62 - 0.13 * i, 0.06, COPPER, 1, 24)
	k.b(0, -0.1, 0.05, 0.3, 1.5, 0.1, OAK, 0.0, true)
	k.bar(Vector3(0.95, 1.2, 0.2), Vector3(0.5, 0.55, 0.34), 0.05, &"steel")
	k.drum(Vector3(0.5, 0.55, 0.36), 0.1, 0.14, &"paint_red", 0, 12)

## Board of brass checks: one hook per man, four of them still empty.
func _checks(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0.05, 3.3, 1.9, 0.08, &"wood", 0.0, true)
	for y: float in [-0.04, 1.86]:
		k.b(0, y, 0.09, 3.46, 0.1, 0.16, OAK, 0.0, true)
	for j in 5:
		k.b(0, 0.24 + j * 0.34, 0.1, 3.1, 0.04, 0.04, OAK, 0.0, true)
		for i in 13:
			var x := -1.44 + i * 0.24
			k.b(x, 0.24 + j * 0.34, 0.13, 0.03, 0.03, 0.08, &"steel_light", 0.0, true)
			if (i * 7 + j * 5) % 13 != 3:
				k.drum(Vector3(x + 0.01 * sin(i * 4.0), 0.17 + j * 0.34, 0.14), 0.075, 0.02, COPPER if (i + j) % 6 else &"paint_red", 1, 12)

## Lamp rack on its battery drawers: three steps, on each six lamps with a warm core.
func _lamps(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0, 2.7, 0.14, 0.9, &"trim")
	k.b(0, 0.14, 0, 2.6, 0.9, 0.84, OAK)
	for i in 5:
		k.b(-1.04 + i * 0.52, 0.24, 0.42, 0.46, 0.68, 0.05, &"wood", 0.0, true)
		k.b(-1.04 + i * 0.52, 0.62, 0.45, 0.12, 0.05, 0.05, COPPER, 0.0, true)
	c._prop_cols[c._cols.size()] = true
	c._col_xf(k.xf.translated_local(Vector3(0, 0.55, 0)), Vector3(2.7, 1.1, 0.9), false)
	for s in 3:
		var z := 0.3 - s * 0.26
		var y := 1.06 + s * 0.5
		k.b(0, y - 0.02, z, 2.7, 0.06, 0.28, OAK, 0.0, true)
		k.b(0, y, z - 0.12, 2.7, 0.5, 0.05, &"wood")
		for i in 6:
			var x := -1.12 + i * 0.45
			if s == 1 and i == 4:
				continue                                              # one man has not come back for it
			k.cyl(x, y + 0.04, z, 0.085, 0.1, COPPER, 12)
			k.cyl(x, y + 0.14, z, 0.06, 0.16, &"lamp_warm", 10)
			k.cyl(x, y + 0.3, z, 0.085, 0.08, COPPER, 12, 0.03)
			k.bar(Vector3(x - 0.07, y + 0.14, z), Vector3(x - 0.07, y + 0.3, z), 0.015, &"steel")
			k.bar(Vector3(x + 0.07, y + 0.14, z), Vector3(x + 0.07, y + 0.3, z), 0.015, &"steel")

# ---- cover ----------------------------------------------------------------------------------------------------------
## Chest for brake shoes: plank body, iron straps, two worn shoes on the lid.
func _c_shoes(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.38, 0.38]:
		k.b(x * w, 0, 0, 0.16, 0.12, d, &"trim")
	for j in 4:
		k.b(0, 0.12 + j * (h - 0.22) / 4.0, 0, w - 0.04, (h - 0.22) / 4.0 - 0.02, d - 0.04, a if j % 2 else OAK)
	k.b(0, h - 0.1, 0, w + 0.06, 0.1, d + 0.06, a)
	for x: float in [-0.34, 0.34]:
		k.b(x * w, 0.1, 0, 0.09, h - 0.08, d + 0.08, b)
	for i in 2:
		var o := Vector3(-0.24 + i * 0.5, h + 0.02, 0.0)
		for j in 5:
			var t := lerpf(0.5, PI - 0.5, j / 4.0)
			k.bar(o + Vector3(cos(t) * 0.24, sin(t) * 0.2, -0.16), o + Vector3(cos(t) * 0.24, sin(t) * 0.2, 0.16), 0.13, RUST)

## Pit props: round timbers in a cradle, sawn ends pale.
func _c_props(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.36, 0.36]:
		k.b(x * w, 0, 0, 0.14, 0.14, d, OAK)
		for z: float in [-0.5, 0.5]:
			k.b(x * w, 0.1, z * (d - 0.08), 0.08, h, 0.08, b)
	var r := d * 0.13
	for row in 4:
		for i in 3 + (row + 1) % 2 - 1:
			var o := Vector3(0.07 * sin(i * 3.0 + row), 0.14 + r + row * r * 1.86, (i - (1.0 if row % 2 == 0 else 0.5)) * r * 2.3)
			k.drum(o, r, w - 0.1 - 0.1 * ((i + row) % 2), OAK, 0, 10)
			k.drum(o, r * 0.84, w - 0.07 - 0.1 * ((i + row) % 2), a, 0, 10)

## Governor of the pump: finned body, two brass balls on their arms.
func _c_governor(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.16, d, &"trim")
	k.b(0, 0.16, 0, w - 0.2, h - 0.3, d - 0.2, a)
	for i in int(w / 0.18):
		k.b(-w * 0.5 + 0.14 + i * 0.18, 0.22, 0, 0.07, h - 0.44, d - 0.06, a)
	k.b(0, h - 0.14, 0, w - 0.1, 0.14, d - 0.1, &"steel_light")
	k.cyl(0, h, 0, 0.06, 0.9, &"steel_light", 10)
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(0, h + 0.86, 0), Vector3(s * 0.4, h + 0.46, 0), 0.04, &"steel")
		k.bar(Vector3(0, h + 0.2, 0), Vector3(s * 0.4, h + 0.46, 0), 0.04, &"steel")
		k.cyl(s * 0.4, h + 0.36, 0, 0.12, 0.1, b, 14, 0.13)
		k.cyl(s * 0.4, h + 0.46, 0, 0.13, 0.1, b, 14, 0.06)
