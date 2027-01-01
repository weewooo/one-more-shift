extends "res://game/world/chunks/kit_fit.gd"
## Pressure test under the street: the fitters have gone for a smoke, the brass gauge on the wall still holds its pressure. Their bench
## stands under the mains. Nothing hangs over the way and nothing lies on it.
const BARE := true
const GREEN := &"paint_green"
const RED := &"paint_red"
const BRASS := &"pipe_brass"
const IVORY := &"slab_pale"

func build() -> void:
	_gauge(Vector3(2.42, 2.3, -8.5), -PI * 0.5, 0.36)
	put("kits", -1.98, 0, -9.0, 0.8, 1.15, 1.8, 0, [GREEN, IVORY])
	for y: float in [2.42, 2.86]:                                  # brass collars at the brackets of the mains
		for z: float in [-2.2, -5.4, -9.4]:
			c.vpipe(Vector3(-2.18, y, z - 0.06), Vector3(-2.18, y, z + 0.06), 0.21, BRASS, 14)
	c.light(Vector3(1.3, 3.0, -7.6), 4.4, 3.0, Color("ffba75"))
	c.light(Vector3(-1.0, 2.6, -3.0), 4.4, 2.2, Color("ffd390"))
	c.light(Vector3(-0.8, 3.0, -9.8), 4.6, 2.2, Color("ffc48c"))

func _gauge(p: Vector3, yaw: float, r: float) -> void:
	k.at(p, yaw)
	k.b(0, -r - 0.1, 0.03, r * 2.0 + 0.2, r * 2.0 + 0.2, 0.05, GREEN, 0.0, true)
	for i in 26:
		var a := TAU * i / 26.0
		var b := TAU * (i + 1) / 26.0
		k.bar(Vector3(cos(a), sin(a), 0) * r + Vector3(0, 0, 0.1), Vector3(cos(b), sin(b), 0) * r + Vector3(0, 0, 0.1), 0.09, BRASS, 0.1)
	k.drum(Vector3(0, 0, 0.06), r - 0.03, 0.06, &"pane_warm", 1, 28)
	for i in 19:
		var a := lerpf(-0.7, PI + 0.7, i / 18.0)
		var out := Vector3(cos(a), sin(a), 0)
		k.bar(out * r * (0.62 if i % 3 == 0 else 0.72) + Vector3(0, 0, 0.11), out * r * 0.86 + Vector3(0, 0, 0.11), 0.02, &"trim" if i > 4 else RED, 0.06 if i % 3 == 0 else 0.03)
	var n := Vector3(cos(0.8), sin(0.8), 0)
	k.bar(-n * r * 0.2 + Vector3(0, 0, 0.14), n * r * 0.78 + Vector3(0, 0, 0.14), 0.025, RED, 0.07)
	k.drum(Vector3(0, 0, 0.14), 0.1, 0.08, BRASS, 1, 14)
	for x: float in [-0.12, 0.12]:
		k.pipe(Vector3(x, -r - 0.05, 0.09), Vector3(x, -r - 0.36, 0.09), 0.05, BRASS, 8)

func _c_kits(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.06, 0.12, d - 0.06, &"trim")
	for i in 3:
		var x := (i - 1) * w * 0.325
		k.b(x, 0.12, 0, w * 0.31, h - 0.2, d - 0.05, a)
		for s: float in [-1.0, 1.0]:
			for j in 4:
				k.b(x, h * 0.58 + j * 0.07, s * (d * 0.5 - 0.01), w * 0.2, 0.03, 0.05, &"cable", 0.0, true)
			k.b(x, h * 0.36, s * (d * 0.5), w * 0.16, 0.12, 0.04, b, 0.0, true)
			k.b(x + w * 0.11, h * 0.46, s * (d * 0.5 + 0.02), 0.04, 0.12, 0.05, BRASS, 0.0, true)
	k.b(0, h - 0.08, 0, w + 0.03, 0.08, d + 0.02, &"wood")
	k.drum(Vector3(-w * 0.26, h + 0.09, 0), 0.09, d * 0.6, &"canvas", 1, 12)
	k.b(w * 0.2, h, 0, 0.44, 0.16, d * 0.5, RED if b != RED else GREEN)
