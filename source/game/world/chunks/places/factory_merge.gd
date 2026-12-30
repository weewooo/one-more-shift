extends "res://game/world/chunks/places/factory_fork.gd"
## Annealing hall: both lines meet under one great bell that still glows. Coils wait in two rows, the nearer to the bell the hotter. Looking
## back, copper cooling pipes hang between the two ways in like a harp.
const HOT := &"lamp_warm"

func build() -> void:
	marks.bell(Vector3(0, 4.95, -43.8))
	marks.harp(Vector3(0, 4.9, -0.5), PI)
	# Two rows of coils close in on the door; grey at the ways in, glowing at the bell.
	var row := 0
	for q: Array in [[6.6, -5.0], [5.6, -14.6], [4.6, -30.0], [4.2, -36.2]]:
		for s: float in [-1.0, 1.0]:
			put("coil", s * float(q[0]), 0, q[1], 1.7, 1.75, 1.9, 90 if row < 2 else 0, [&"steel_light" if row < 2 else (&"rust" if row == 2 else &"crane_worn"), &"paint_ochre", HOT if row > 1 else &"cable"])
		row += 1
	put("slab", 0, 0, -9.0, 3.0, 1.1, 1.5, 0, [&"steel_light", &"paint_ochre"])
	put("tongs", 0, 0, -16.0, 2.8, 1.25, 1.4, 0, [&"crane_worn", &"steel"])
	put("rollers", 0, 0, -23.4, 4.2, 1.05, 1.4, 0, [&"steel", &"steel_light"])
	put("tongs", 0, 0, -31.0, 2.6, 1.25, 1.4, 0, [&"crane_worn", &"steel"])
	put("slab", -10.8, 0, -5.2, 3.0, 1.1, 1.5, 0, [&"steel_light", &"paint_ochre"])
	put("slab", 10.8, 0, -5.2, 3.0, 1.1, 1.5, 0, [&"steel_light", &"paint_ochre"])
	put("oil", -11.4, 0, -29.4, 2.5, 1.15, 1.25, 90, [&"steel", &"paint_ochre"])
	put("dies", 11.0, 0, -36.8, 2.3, 1.22, 1.2, 90, [&"crane_worn", &"steel_light"])
	put("rollers", -10.6, 0, -40.2, 3.4, 1.05, 1.4, 90, [&"steel", &"steel_light"])
	hang("shelf", -15.3, 0, -22.0, 0.6, 3.2, 6.6, [&"steel", &"steel_light", &"crane_worn"])
	hang("panel", 15.4, 0, -26.0, 0.2, 2.6, 5.4, [&"brick_dark", &"steel_light", &"pipe_brass"])
	hang("louvre", 15.4, 0.2, -18.2, 0.24, 2.4, 4.0, [&"steel", &"pipe_brass"])
	hang("pipes", -15.35, 3.7, -24.0, 0.3, 0.9, 12.0, [&"pipe_brass", &"rust"])
	hang("pipes", 15.35, 3.4, -36.8, 0.3, 0.9, 11.0, [&"pipe_brass", &"rust"])
	# Scale and heat on the floor below the bell.
	HallKit.inlay(c, -4.8, 4.8, -45.0, -40.8, 0.0, 0.6, [&"brick_dark", &"steel"], true)
	Ground.wear(c, Vector3(0.2, 0.008, -36.4), 5.0, 1.4, 1.5)
	Ground.oil(c, Vector3(2.0, 0, -19.6), 1.1, 0.3)
	for s: float in [-1.0, 1.0]:
		Ground.tracks(c, Vector3(s * 9.0, 0.004, -2.0), Vector3(s * 8.4, 0.004, -20.0), Vector3(s * 1.2, 0.004, -38.6), 1.4, 0.24)
		c.light(Vector3(s * 4.2, 1.9, -35.0), 6.0, 2.4, Color("ff8a3c"))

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
