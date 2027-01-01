extends "res://game/world/chunks/kit_place.gd"
## Crane hall: the lorry waits beside the container that the crane has just set down. Goods in groups along both ways that part here.
const BARE := true
const BLUE := &"paint_blue"
const OCHRE := &"paint_ochre"
const IVORY := &"slab_pale"
const WALL := &"paint_blue"

func build() -> void:
	marks.cab(Vector3(-6.4, 5.76, -12.35), 0.0)
	_clock(Vector3(-9.0, 5.8, -39.3), 1.5)
	# The lorry stands left of the low way (door to door, 3 m), the baling press behind the container, the strapped goods by the wall of the
	# far door. Nothing stands on the line, nothing between the door and the stair.
	truck(-7.1, -13.6, 7.0, BLUE, &"panel_sand")
	put("press", 0.4, 0, -18.4, 2.4, 1.25, 1.3, 0, [BLUE, OCHRE])
	put("straps", 0.4, 0, -21.0, 2.5, 1.15, 1.1, 0, [&"wood", OCHRE])
	put("straps", -13.4, 0, -31.6, 2.4, 1.15, 1.1, 90, [&"wood", BLUE])
	put("pallets", -13.3, 0, -34.8, 2.6, 1.2, 1.3, 90, [&"pallet_boxes", &"pallet_boxes_open"])
	_walls()
	_floor()
	c.light(Vector3(1.2, 5.3, -8.6), 9.5, 3.4, Color("ffb368"))           # on the container
	c.light(Vector3(5.0, 4.6, -6.6), 7.5, 2.6, Color("ffc277"))           # on the first steps
	c.light(Vector3(-4.6, 4.9, -32.0), 9.0, 2.6, Color("ffbe75"))
	c.light(Vector3(-9.0, 4.9, -21.0), 9.0, 2.0, Color("b6dcff"))

## Both long walls: enamel doors, tool boards and a lit transom, each in the middle of a bay (posts every 5.5 m from z -3), none across a post.
func _walls() -> void:
	for z: float in [-5.75, -27.75]:
		hang("panel", -14.4, 0, z, 0.12, 2.8, 4.8, [WALL, IVORY, &"trim"])
	for z: float in [-22.25, -33.25]:
		hang("pegs", -14.35, 1.3, z, 0.16, 1.7, 1.2, [&"wood", &"steel_light", OCHRE])
	for z: float in [-5.75, -16.75, -33.25]:
		hang("panel", 14.4, 0, z, 0.12, 2.8, 4.8, [WALL, OCHRE, &"trim"])
	hang("panes", 14.38, 3.6, -11.25, 0.16, 1.6, 4.6, [&"trim", &"pane_warm"])
	hang("panes", -14.38, 3.8, -5.75, 0.16, 1.6, 4.6, [&"trim", &"pane_warm"])
	hang("shelf", 14.2, 0, -22.6, 0.5, 2.8, 4.0, [&"steel", &"steel_light", OCHRE])
	hang("panel", 4.6, 0, -39.4, 5.0, 3.0, 0.12, [WALL, IVORY, &"trim"])

func _floor() -> void:
	for p: Array in [[-1.6, -14.6, 1.1, 0.4], [3.2, -28.6, 0.9, 1.7]]:
		Ground.oil(c, Vector3(p[0], 0, p[1]), p[2], p[3])


func _clock(p: Vector3, r: float) -> void:
	k.at(p)
	k.drum(Vector3(0, 0, 0.12), r, 0.24, BLUE, 1, 32)
	k.drum(Vector3(0, 0, 0.2), r * 0.88, 0.2, IVORY, 1, 32)
	for i in 12:
		var a := TAU * i / 12.0
		var out := Vector3(cos(a), sin(a), 0)
		k.bar(out * r * 0.66 + Vector3(0, 0, 0.32), out * r * 0.82 + Vector3(0, 0, 0.32), 0.03, BLUE, 0.12 if i % 3 == 0 else 0.06)
	k.bar(Vector3(0, 0, 0.35), Vector3(r * 0.5, r * 0.42, 0.35), 0.03, BLUE, 0.1)
	k.bar(Vector3(0, 0, 0.36), Vector3(-r * 0.12, r * 0.42, 0.36), 0.03, OCHRE, 0.13)
	k.drum(Vector3(0, 0, 0.36), 0.12, 0.1, OCHRE, 1, 14)

# ---- cover ----------------------------------------------------------------------------------------------------------
## Baling press: screw between two cheeks over a closed bed.
func _c_press(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.18, d, &"trim")
	k.b(0, 0.18, 0, w - 0.1, h * 0.44, d - 0.08, a)
	for x: float in [-0.42, 0.42]:
		k.taper(x * w, 0.18, 0, 0.2, d - 0.1, 0.2, d * 0.5, h - 0.186, a)
	k.b(0, h - 0.16, 0, w * 0.86, 0.16, d * 0.44, b)
	k.b(0, h * 0.62, 0, w * 0.7, 0.12, d * 0.8, &"steel_light")
	k.b(0, h * 0.5, 0, w * 0.66, h * 0.13, d * 0.72, &"canvas")
	for x: float in [-0.2, 0.2]:
		k.cyl(x * w, h * 0.7, 0, 0.06, h * 0.24, &"steel_light", 10)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(0, h - 0.08, s * d * 0.26), 0.19, 0.07, &"paint_red", 1, 16)
		k.b(0, 0.3, s * (d * 0.5 - 0.02), w * 0.5, h * 0.2, 0.05, b, 0.0, true)

## Strap table: wooden top on a chest, rolls of webbing on a pin, a tensioner.
func _c_straps(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.2, 0.12, d - 0.2, &"trim")
	k.b(0, 0.12, 0, w - 0.14, h - 0.24, d - 0.14, BLUE if b != BLUE else &"paint_green")
	k.b(0, h - 0.12, 0, w + 0.05, 0.12, d + 0.05, a)
	for s: float in [-1.0, 1.0]:
		k.b(0, 0.24, s * (d * 0.5 - 0.06), w * 0.84, 0.05, 0.05, &"steel_light", 0.0, true)
		for i in 6:
			k.drum(Vector3(-w * 0.35 + i * w * 0.14, h * 0.5, s * (d * 0.5 - 0.05)), 0.15, 0.09, b if i % 2 else IVORY, 1, 16)
			k.drum(Vector3(-w * 0.35 + i * w * 0.14, h * 0.5, s * (d * 0.5 - 0.02)), 0.05, 0.09, &"cable", 1, 10)
	k.b(-w * 0.1, h, 0, w * 0.7, 0.012, 0.1, b, 0.1)
	k.b(w * 0.3, h, 0, 0.3, 0.16, 0.2, &"steel")
	k.bar(Vector3(w * 0.3, h + 0.14, 0), Vector3(w * 0.3 + 0.32, h + 0.34, 0), 0.04, &"paint_red")
