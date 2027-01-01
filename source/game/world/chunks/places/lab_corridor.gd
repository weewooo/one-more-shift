extends "res://game/world/chunks/kit_fit.gd"
## The coolant equipment stays inside the glazed bay. A pressure dial
## faces the entry, the level gauge faces the return.
const BARE := true
const SEA := &"tiles_teal"
const CHALK := &"slab_pale"
const ORANGE := &"paint_ochre"

func build() -> void:
	_dial(Vector3(-2, 2.3, -3.96), 0.0, 0.44)
	_tubes(Vector3(-2, 1.4, -8.04), PI)
	_wet_bench(Vector3(-2.06, 0.76, -6.83), PI * 0.5)
	# End the coolant feeds inside the hood, above the two panes.
	c.vbox(Vector3(-1.95, 3.46, -6), Vector3(1.09, 0.44, 3.76), SEA)
	c.vbox(Vector3(-1.96, 3.89, -6), Vector3(1.06, 0.13, 3.76), &"trim")
	c.light(Vector3(-2.0, 2.0, -6.4), 3.4, 2.4, Color("ffcf98"))

func _dial(p: Vector3, yaw: float, r: float) -> void:
	k.at(p, yaw)
	k.drum(Vector3(0, 0, 0.05), r, 0.12, &"steel_light", 1, 28)
	k.drum(Vector3(0, 0, 0.08), r * 0.88, 0.1, &"paint_white", 1, 28)
	for i in 15:
		var a := lerpf(-0.7, PI + 0.7, i / 14.0)
		var out := Vector3(cos(a), sin(a), 0)
		k.bar(out * r * (0.62 if i % 2 == 0 else 0.7) + Vector3(0, 0, 0.14), out * r * 0.8 + Vector3(0, 0, 0.14), 0.02, &"trim" if i > 3 else &"paint_red", 0.05 if i % 2 == 0 else 0.03)
	var n := Vector3(cos(1.0), sin(1.0), 0)
	k.bar(-n * r * 0.2 + Vector3(0, 0, 0.16), n * r * 0.74 + Vector3(0, 0, 0.16), 0.02, &"paint_yellow", 0.07)
	k.drum(Vector3(0, 0, 0.16), 0.07, 0.07, &"pipe_brass", 1, 14)
	for x: float in [-0.16, 0.16]:
		k.pipe(Vector3(x, r - 0.04, 0.06), Vector3(x, r + 0.9, 0.06), 0.035, &"pipe_brass", 8)

func _tubes(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, -0.1, 0.04, 0.84, 1.8, 0.06, CHALK, 0.0, true)
	for i in 3:
		var x := (i - 1) * 0.26
		var high: float = [0.9, 1.25, 0.6][i]
		k.pipe(Vector3(x, 0, 0.13), Vector3(x, high, 0.13), 0.06, [ORANGE, SEA, &"paint_red"][i], 12)
		k.pipe(Vector3(x, high, 0.13), Vector3(x, 1.6, 0.13), 0.06, &"pane_cool", 12)
		for y: float in [-0.04, 0.78, 1.58]:
			k.pipe(Vector3(x, y, 0.13), Vector3(x, y + 0.07, 0.13), 0.085, &"steel_light", 12)

func _wet_bench(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0.36, 0, 0, 0.6, 0.34, 0.5, CHALK)
	k.taper(0.36, 0.34, 0, 0.6, 0.5, 0.5, 0.3, 0.12, SEA)
	k.drum(Vector3(0.36, 0.2, 0.26), 0.14, 0.04, &"glass_dark", 1, 18)
	for i in 6:
		k.cyl(-0.5 + (i % 3) * 0.16, 0.02, -0.08 + 0.16 * floori(i / 3.0), 0.05, 0.2, [&"pane_cool", ORANGE, &"pane_cool", SEA, &"pane_warm", &"pane_cool"][i], 10)
	k.b(-0.34, 0, 0, 0.56, 0.05, 0.4, &"steel_light")
