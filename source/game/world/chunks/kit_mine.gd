extends RefCounted
## Large pieces of the old mine (chunk_shaft.gd): cage lift, sheave wheels, the winding engine. Same frame as hall_kit.gd.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
var k: HallKit
var c: ChunkBase

func _init(room: ChunkBase) -> void:
	c = room
	k = HallKit.new(room)

func _solid(at: Vector3, size: Vector3) -> void:
	c._prop_cols[c._cols.size()] = true
	c._col_xf(Transform3D(Basis.IDENTITY, at), size, false)

## Spoked wheel with a grooved rim. Axis along x.
func wheel(at: Vector3, r: float, thick: float, spokes := 8, paint: StringName = &"trim") -> void:
	k.at(at)
	var n := 22
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var p := Vector3(0, sin(a), cos(a)) * r
		var q := Vector3(0, sin(b), cos(b)) * r
		k.bar(p, q, thick, paint, r * 0.12)
		for s: float in [-1.0, 1.0]:
			k.bar(p * 1.05 + Vector3(s * thick * 0.42, 0, 0), q * 1.05 + Vector3(s * thick * 0.42, 0, 0), thick * 0.2, paint, r * 0.1)
	for i in spokes:
		var a := TAU * i / spokes
		k.bar(Vector3.ZERO, Vector3(0, sin(a), cos(a)) * r, thick * 0.34, paint, r * 0.07)
	k.drum(Vector3.ZERO, r * 0.16, thick * 1.5, &"steel_light", 0, 12)

## Two-storey cage on four guide ropes, gate open, lamp on. Floor at p.y, open to +Z and -Z.
func cage(p: Vector3, roof: float) -> void:
	k.at(p)
	for y: float in [0.0, 2.4, 4.6]:
		k.b(0, y, 0, 1.9, 0.12, 2.0, &"rust", 0.0, true)
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.94, 0.94]:
			k.b(x, 0, z, 0.1, 4.7, 0.1, &"rust")
		for y: float in [0.6, 1.2, 3.0, 3.6]:
			k.b(x, y, 0, 0.05, 0.06, 1.9, &"rust", 0.0, true)
		k.bar(Vector3(x, 0.1, -0.9), Vector3(x, 2.4, 0.9), 0.05, &"rust")
		k.bar(Vector3(x, 2.5, 0.9), Vector3(x, 4.6, -0.9), 0.05, &"rust")
	k.bar(Vector3(-0.9, 4.7, 0), Vector3(0, 5.6, 0), 0.12, &"trim")
	k.bar(Vector3(0.9, 4.7, 0), Vector3(0, 5.6, 0), 0.12, &"trim")
	k.b(0, 2.22, 0, 0.3, 0.14, 0.3, &"lamp_warm", 0.0, true)
	k.b(0, 2.3, 0, 1.84, 0.05, 0.08, &"rust", 0.0, true)               # bar that carries the lamp
	c.vbar(p + Vector3(0, 5.6, 0), Vector3(p.x, roof, p.z), 0.07, &"cable")
	for x: float in [-1.0, 1.0]:
		c.vbar(p + Vector3(x, 0, 0), Vector3(p.x + x, roof, p.z), 0.04, &"cable")
	for x: float in [-0.92, 0.92]:
		_solid(p + Vector3(x, 2.3, 0), Vector3(0.1, 4.7, 2.0))
	_solid(p + Vector3(0, 2.46, 0), Vector3(1.9, 0.12, 2.0))
	_solid(p + Vector3(0, 4.66, 0), Vector3(1.9, 0.12, 2.0))
	c.light(p + Vector3(0, 1.9, 0), 6.0, 2.2, Color(1.0, 0.78, 0.5))

## Winding engine: rope drum between two flywheels on a brick bed, cylinder, brake levers, driver's seat. Drum axis along x.
## Footprint about 6.4 x 7 m, 5.8 m tall. ropes: points under the roof that the two ropes run to.
func winder(p: Vector3, ropes: Array) -> void:
	k.at(p)
	for x: float in [-2.4, 2.4]:
		k.b(x, 0, 0, 0.9, 1.5, 6.4, &"brick_dark")
		k.b(x, 1.5, 0, 1.0, 0.12, 6.5, &"concrete", 0.0, true)
		k.taper(x, 1.6, 0, 0.8, 1.6, 0.6, 0.8, 1.2, &"paint_green", 0.0, true)
	var hub := p + Vector3(0, 2.9, 0)
	k.drum(Vector3(0, 2.9, 0), 1.75, 3.3, &"wood_old", 0, 24)
	for i in 13:
		k.drum(Vector3(-1.45 + i * 0.24, 2.9, 0), 1.83, 0.12, &"cable", 0, 22)
	for x: float in [-1.72, 1.72]:
		k.drum(Vector3(x, 2.9, 0), 2.1, 0.12, &"paint_ochre", 0, 26)
	wheel(hub + Vector3(-3.2, 0, 0), 2.7, 0.3, 8, &"paint_red")
	wheel(hub + Vector3(3.2, 0, 0), 2.7, 0.3, 8, &"paint_red")
	k.at(p)
	k.drum(Vector3(0, 2.9, 0), 0.2, 6.9, &"steel_light", 0, 12)
	# Steam cylinder and connecting rod on the outer side.
	k.drum(Vector3(3.75, 2.0, -3.6), 0.62, 1.9, &"paint_green", 1, 16)
	for z: float in [-4.5, -2.7]:
		k.drum(Vector3(3.75, 2.0, z), 0.7, 0.14, &"pipe_brass", 1, 16)
	k.b(3.75, 0, -3.6, 0.9, 1.5, 1.7, &"brick_dark")
	k.bar(Vector3(3.75, 2.0, -2.7), Vector3(3.62, 3.9, 0.9), 0.16, &"steel_light")
	k.drum(Vector3(3.5, 3.9, 0.9), 0.1, 0.5, &"steel_light", 0, 10)          # crank pin in the rim
	k.pipe(Vector3(3.75, 2.6, -4.0), Vector3(3.75, 5.6, -4.0), 0.16, &"pipe_brass", 10)
	# Driver's stand in front of the drum.
	k.b(0, 0, 3.6, 2.4, 0.3, 1.4, &"wood_old")
	for i in 4:
		k.bar(Vector3(-0.75 + i * 0.3, 0.3, 3.2), Vector3(-0.75 + i * 0.3, 1.5, 3.4 + 0.12 * (i % 2)), 0.05, &"steel_light")
		k.b(-0.75 + i * 0.3, 1.46, 3.4 + 0.12 * (i % 2), 0.08, 0.16, 0.08, &"paint_red")
	k.b(0.7, 0.3, 3.8, 0.5, 0.5, 0.5, &"wood")
	k.drum(Vector3(1.35, 1.9, 3.1), 0.5, 0.1, &"trim", 1, 18)
	k.drum(Vector3(1.35, 1.9, 3.16), 0.42, 0.06, &"paint_white", 1, 18)
	k.bar(Vector3(1.35, 1.9, 3.2), Vector3(1.6, 2.15, 3.2), 0.04, &"paint_red")
	k.b(1.35, 0, 3.08, 0.12, 1.5, 0.12, &"trim")
	for i in ropes.size():
		var from := hub + Vector3(-0.8 + 1.6 * i, 1.72 if i == 0 else -1.4, 0.5)
		c.vbar(from, ropes[i], 0.07, &"cable")
	_solid(p + Vector3(0, 0.8, 0), Vector3(6.0, 1.6, 6.4))
	_solid(p + Vector3(0, 3.2, 0), Vector3(6.6, 3.4, 3.6))
	_solid(p + Vector3(3.75, 1.4, -3.6), Vector3(1.4, 2.8, 2.0))
	for q: Vector3 in [Vector3(0, 0, 5.4), Vector3(0, 0, -4.4), Vector3(-4.2, 0, 1.5), Vector3(-4.2, 0, -1.5)]:
		c._covers.append(p + q)

## Timber sets against a side wall: post, cap and lagging, every `step` metres. face = x of the wall, inward = +-1.
func timbering(face: float, inward: float, z0: float, z1: float, y0: float, y1: float, step: float) -> void:
	k.at(Vector3.ZERO)
	var n := maxi(1, roundi((z1 - z0) / step))
	for i in n + 1:
		var z := lerpf(z0 + 0.2, z1 - 0.2, float(i) / n)
		k.b(face + inward * 0.17, y0, z, 0.34, y1 - y0, 0.36, &"wood_old")
		if i < n:
			for j in int((y1 - y0) / 3.4) + 1:
				var y := y0 + 0.5 + j * 3.4
				if y > y1 - 0.6:
					break
				k.b(face + inward * 0.1, y, z + (z1 - z0) / n * 0.5, 0.2, 0.3, (z1 - z0) / n - 0.3, &"wood_old", 0.0, true)
				if (i + j) % 2 == 0:
					k.bar(Vector3(face + inward * 0.14, y + 0.3, z + 0.3), Vector3(face + inward * 0.14, minf(y + 3.2, y1), z + (z1 - z0) / n - 0.3), 0.16, &"wood_old")
