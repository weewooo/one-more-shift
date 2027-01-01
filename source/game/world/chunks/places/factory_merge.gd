extends "res://game/world/chunks/places/factory_fork.gd"
## Annealing hall: a bell furnace over the end of the lane, coils in two rows, the nearer to it the hotter.
const HOT := &"lamp_warm"

func build() -> void:
	marks.bell(Vector3(0, 4.95, -43.8))
	# Two rows of coils close in on the door; grey at the ways in, glowing at the bell.
	var row := 0
	for q: Array in [[3.7, -4.6], [4.9, -21.6], [4.9, -26.2]]:
		for s: float in [-1.0, 1.0]:
			put("coil", s * float(q[0]), 0, q[1], 1.7, 1.75, 1.9, 90 if row == 0 else 0, [&"steel_light" if row < 1 else (&"steel" if row == 1 else &"steel_light"), &"paint_ochre", HOT if row > 0 else &"cable"])
		row += 1
	put("coil", 0, 0, -10.6, 1.7, 1.75, 1.9, 0, [&"steel", &"paint_ochre", HOT])
	put("slab", 0, 0, -7.6, 3.0, 1.1, 1.5, 0, [&"steel_light", &"paint_ochre"])
	put("slab", 0, 0, -5.0, 3.0, 1.1, 1.5, 0, [&"steel_light", &"paint_ochre"])
	put("dies", 11.0, 0, -36.8, 2.3, 1.22, 1.2, 90, [&"crane_worn", &"steel_light"])
	put("rollers", -10.6, 0, -40.2, 3.4, 1.05, 1.4, 90, [&"steel", &"steel_light"])
	put("tongs", 11.0, 0, -40.2, 2.6, 1.25, 1.4, 90, [&"crane_worn", &"steel"])
	hang("shelf", -15.3, 0, -28.4, 0.6, 3.2, 5.0, [&"steel", &"steel_light", &"crane_worn"])
	hang("panel", 15.4, 0, -26.0, 0.2, 2.6, 5.0, [&"steel", &"steel_light", &"pipe_brass"])
	hang("louvre", 15.4, 0.2, -18.2, 0.24, 2.4, 4.0, [&"steel", &"pipe_brass"])
	# Scale and heat on the floor below the bell.
	Ground.oil(c, Vector3(2.0, 0, -19.6), 1.1, 0.3)
	for s: float in [-1.0, 1.0]:
		c.light(Vector3(s * 4.2, 1.9, -35.0), 7.5, 2.8, Color("ffa866"))

## Coil on its cradle. The third material fills the eye: dark when cold, a lamp when it has just left the bell.
func _c_coil(w: float, h: float, d: float, a: StringName, b: StringName, e: StringName) -> void:
	k.b(0, 0, 0, w, 0.24, d, &"trim")
	for s: float in [-1.0, 1.0]:
		k.taper(s * w * 0.42, 0.24, 0, 0.36, d - 0.1, 0.14, d - 0.1, 0.42, b, 0.0, false, Vector3(s * 0.06, 0, 0))
	var r := (h - 0.3) * 0.5
	k.drum(Vector3(0, 0.272 + r, 0), r, d - 0.3, a, 1, 26)
	for z: float in [-0.28, 0.28]:
		k.drum(Vector3(0, 0.272 + r, z * d), r + 0.02, 0.08, &"steel", 1, 26)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(0, 0.272 + r, s * (d * 0.5 - 0.14)), r * 0.74, 0.03, &"steel", 1, 24)
		k.drum(Vector3(0, 0.272 + r, s * (d * 0.5 - 0.13)), r * 0.6, 0.03, a, 1, 24)
		k.drum(Vector3(0, 0.272 + r, s * (d * 0.5 - 0.12)), r * 0.36, 0.03, e, 1, 20)

## Lifting tongs set down on their stand: two curved arms over a block.
func _c_tongs(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.24, d, &"trim")
	k.taper(0, 0.24, 0, w * 0.6, d * 0.8, w * 0.44, d * 0.6, h * 0.5, b)
	for s: float in [-1.0, 1.0]:
		var last := Vector3(s * w * 0.16, h - 0.1, 0)
		for v: Vector2 in [Vector2(0.36, 0.86), Vector2(0.47, 0.5), Vector2(0.36, 0.18)]:
			var next := Vector3(s * w * v.x, h * v.y, 0)
			for z: float in [-0.26, 0.26]:
				k.bar(last + Vector3(0, 0, z * d), next + Vector3(0, 0, z * d), 0.16, a, 0.2)
			last = next
	k.b(0, h - 0.24, 0, w * 0.44, 0.22, d * 0.7, a)
	k.drum(Vector3(0, h - 0.12, 0), 0.16, d * 0.8, &"pipe_brass", 1, 14)
