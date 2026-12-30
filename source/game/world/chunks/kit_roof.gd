extends RefCounted
## What people did with the roofs (chunk_roof.gd): gardeners with beds and hives, a cinema with letters as tall as a man.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const WARM := Color(1.0, 0.8, 0.55)
var k: HallKit
var c: ChunkBase

func _init(room: ChunkBase) -> void:
	c = room
	k = HallKit.new(room)

func _solid(pose: Transform3D, at: Vector3, size: Vector3) -> void:
	c._prop_cols[c._cols.size()] = true
	c._col_xf(pose.translated_local(at), size, false)

## Raised bed 2.6 x 1.1 m with rows of cabbage, tomatoes on sticks or sunflowers.
func bed(p: Vector3, yaw: float, crop: int) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0, 2.6, 0.62, 1.1, &"wood_old")
	k.b(0, 0.62, 0, 2.4, 0.03, 0.9, &"earth_dark")
	for x: float in [-1.3, 1.3]:
		k.b(x, 0, 0, 0.09, 0.7, 1.16, &"wood")
	for i in 7:
		for j in 2:
			var x := -1.02 + i * 0.34
			var z := -0.22 + j * 0.44
			match crop % 3:
				0:
					k.taper(x, 0.64, z, 0.16, 0.16, 0.3, 0.3, 0.14, &"moss", i * 0.7)
					k.taper(x, 0.7, z, 0.2, 0.2, 0.12, 0.12, 0.13, &"moss", i * 1.1)
				1:
					k.b(x, 0.64, z, 0.03, 1.15, 0.03, &"wood")
					k.bush(x, 0.75, z, 0.3)
					for q in 3:
						k.b(x + 0.045 * sin(q * 2.0 + i), 0.95 + q * 0.2, z + 0.045 * cos(q * 2.0 + i), 0.08, 0.08, 0.08, &"paint_red", 0.5, true)
				2:
					if j == 0:
						# Three plants in turn, every one turned and set a little differently.
						k.model([&"sunflower_a", &"sunflower_b", &"sunflower_c", &"sunflower_b"][i % 4], Vector3(x, 0.62, 0.16 * sin(i * 2.3)), 0.5 * sin(i * 1.7))
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 0.35, 0), Vector3(2.6, 0.7, 1.1))
	for s: float in [-1.0, 1.0]:
		c._covers.append(Transform3D(Basis(Vector3.UP, yaw), p) * Vector3(0, 0, s * 1.35))

## Four coloured hives on a stand.
func hives(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0.22, 0, 2.6, 0.08, 0.7, &"wood_old", 0.0, true)
	for x: float in [-1.1, 0.0, 1.1]:
		k.b(x, 0, 0, 0.1, 0.22, 0.6, &"wood_old")
	for i in 4:
		var x := -0.96 + i * 0.64
		var m: StringName = [&"paint_yellow", &"paint_blue", &"paint_white", &"paint_red"][i]
		for j in 3:
			k.b(x, 0.3 + j * 0.27, 0, 0.5, 0.25, 0.52, m, 0.0, true)
		k.b(x, 1.08, 0, 0.56, 0.07, 0.58, &"steel_light", 0.0, true)
		k.b(x, 0.33, 0.27, 0.3, 0.05, 0.03, &"cable", 0.0, true)
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 0.6, 0), Vector3(2.6, 1.2, 0.7))

## Little glasshouse 3 x 4 m, walk-through, seedlings on shelves.
func glasshouse(p: Vector3, yaw: float) -> void:
	var pose := Transform3D(Basis(Vector3.UP, yaw), p)
	k.at(p, yaw)
	for z: float in [-2.0, -0.67, 0.67, 2.0]:
		for x: float in [-1.5, 1.5]:
			k.b(x, 0, z, 0.07, 2.1, 0.07, &"paint_white")
			k.bar(Vector3(x, 2.1, z), Vector3(0, 2.9, z), 0.07, &"paint_white")
	for x: float in [-1.5, 1.5]:
		for y: float in [0.6, 1.35, 2.08]:
			k.b(x, y, 0, 0.05, 0.05, 4.0, &"paint_white", 0.0, true)
		k.b(x, 0, 0, 0.1, 0.6, 4.0, &"brick")
		k.b(x * 0.77, 0.58, 0, 0.62, 0.32, 3.7, &"wood", 0.0, true)
		for i in 7:
			k.taper(x * 0.72, 0.9, -1.6 + i * 0.53, 0.18, 0.18, 0.24, 0.24, 0.16, &"brick")
			k.bush(x * 0.72, 1.05, -1.6 + i * 0.53, 0.2)
		_solid(pose, Vector3(x * 0.86, 0.7, 0), Vector3(0.75, 1.4, 4.0))
	k.bar(Vector3(0, 2.92, -2.0), Vector3(0, 2.92, 2.0), 0.08, &"paint_white")
	c._col_only(pose.translated_local(Vector3(0, 2.55, 0)), Vector3(3.0, 0.7, 4.0))
	k.b(0, 2.5, 0, 0.2, 0.2, 0.2, &"lamp_warm", 0.0, true)
	k.bar(Vector3(0, 2.68, 0), Vector3(0, 2.92, 0), 0.03, &"cable")
	c.light(pose * Vector3(0, 2.1, 0), 5.5, 1.8, WARM)

## Letters of light on a steel frame, `text` in block strokes, faces +Z. Letter height 2.6 m.
const STROKES := {
	"K": [[0, 0, 0, 2], [0, 1, 1, 2], [0, 1, 1, 0]], "I": [[0.5, 0, 0.5, 2]], "N": [[0, 0, 0, 2], [0, 2, 1, 0], [1, 0, 1, 2]],
	"O": [[0, 0, 0, 2], [1, 0, 1, 2], [0, 0, 1, 0], [0, 2, 1, 2]], "R": [[0, 0, 0, 2], [0, 2, 1, 2], [1, 2, 1, 1], [0, 1, 1, 1], [0, 1, 1, 0]],
	"L": [[0, 0, 0, 2], [0, 0, 1, 0]], "A": [[0, 0, 0.5, 2], [0.5, 2, 1, 0], [0.25, 0.9, 0.75, 0.9]], "X": [[0, 0, 1, 2], [0, 2, 1, 0]]}
func letters(p: Vector3, yaw: float, text: String) -> void:
	k.at(p, yaw)
	var step := 1.9
	var w := text.length() * step
	for i in text.length() + 1:
		var x := -w * 0.5 + i * step
		k.b(x, 0, -0.35, 0.12, 5.7, 0.12, &"trim")
		k.bar(Vector3(x, 4.6, -0.35), Vector3(x, 0.05, -2.2), 0.1, &"trim")
	for y: float in [2.4, 3.8, 5.4]:
		k.b(0, y, -0.35, w, 0.1, 0.1, &"trim", 0.0, true)
	for i in text.length():
		var x0 := -w * 0.5 + i * step + 0.35
		var dead := i == 2
		for s: Array in STROKES.get(text[i], []):
			var a := Vector3(x0 + float(s[0]) * 1.2, 2.65 + float(s[1]) * 1.3, 0)
			var b := Vector3(x0 + float(s[2]) * 1.2, 2.65 + float(s[3]) * 1.3, 0)
			k.bar(a, b, 0.34, &"paint_red", 0.22)
			for q: Vector3 in [a, b]:                               # every stroke is bolted to the frame behind it
				k.b(q.x, q.y - 0.04, -0.2, 0.08, 0.08, 0.36, &"trim", 0.0, true)
			var fwd := (b - a).normalized() * 0.1
			k.bar(a + Vector3(0, 0, 0.13) + fwd, b + Vector3(0, 0, 0.13) - fwd, 0.13, &"lamp_warm" if not dead else &"paint_white", 0.05)
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 4.0, -0.15), Vector3(w, 3.2, 0.5))
	for i in text.length() + 1:
		_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(-w * 0.5 + i * step, 1.2, -0.35), Vector3(0.14, 2.4, 0.14))
	c.light(Transform3D(Basis(Vector3.UP, yaw), p) * Vector3(0, 2.4, 2.4), 10.0, 2.6, Color(1.0, 0.68, 0.4))

## Deck chairs in front of a bed-sheet screen, projector on a crate: the free seats of the cinema.
func open_air(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for x: float in [-1.9, 1.9]:
		k.b(x, 0, -2.6, 0.09, 3.0, 0.09, &"wood_old")
	k.b(0, 0.75, -2.6, 3.7, 2.1, 0.03, &"paint_white", 0.0, true)
	for i in 6:
		var x := -1.3 + (i % 3) * 1.3
		var z := 0.1 + (i / 3) * 1.3
		k.bar(Vector3(x, 0.28, z - 0.45), Vector3(x, 0.9, z + 0.5), 0.55, &"paint_red" if i % 2 else &"paint_blue", 0.04)
		for s: float in [-0.29, 0.29]:
			k.bar(Vector3(x + s, 0.02, z + 0.3), Vector3(x + s, 0.32, z - 0.5), 0.04, &"wood")
			k.bar(Vector3(x + s, 0.02, z - 0.35), Vector3(x + s, 0.95, z + 0.52), 0.04, &"wood")
	k.b(0, 0, 3.0, 0.6, 0.7, 0.5, &"wood_old")
	k.b(0, 0.7, 3.0, 0.3, 0.26, 0.5, &"trim")
	k.drum(Vector3(0, 0.85, 2.68), 0.09, 0.16, &"lamp_cool", 1, 10)
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 1.8, -2.6), Vector3(3.8, 2.2, 0.1))
