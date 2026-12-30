extends RefCounted
## The circus that came on the night train and never unloaded: lion cage, caravan, cannon, podiums, striped canvas.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
var c: ChunkBase
var k: HallKit

func _init(room: ChunkBase) -> void:
	c = room
	k = HallKit.new(room)

func _solid(pose: Transform3D, at: Vector3, size: Vector3) -> void:
	c._prop_cols[c._cols.size()] = true
	c._col_xf(pose.translated_local(at), size, false)

## Cage along z with both doors open: one runs through where the lion lived. Straw on the floor, the bowl is still full.
func cage(p: Vector3, l: float) -> void:
	k.at(p)
	var pose := Transform3D(Basis.IDENTITY, p)
	for s: float in [-1.0, 1.0]:
		var x := s * 1.5
		k.b(x, 0, 0, 0.22, 0.34, l, &"paint_red")
		k.b(x, 2.3, 0, 0.22, 0.3, l, &"paint_red", 0.0, true)
		var n := int(l / 0.3)
		for i in n + 1:
			k.bar(Vector3(x, 0.3, -l * 0.5 + 0.1 + i * (l - 0.2) / n), Vector3(x, 2.35, -l * 0.5 + 0.1 + i * (l - 0.2) / n), 0.045, &"trim")
		_solid(pose, Vector3(x, 1.3, 0), Vector3(0.16, 2.6, l))
		for e: float in [-1.0, 1.0]:
			k.b(x, 0, e * l * 0.5, 0.26, 2.6, 0.26, &"paint_ochre")
			k.drum(Vector3(x, 2.72, e * l * 0.5), 0.125, 0.25, &"paint_red", 1, 10)
		# Open door, folded back along the outside.
		var side := s * 1.5 - s * 0.05
		for i in 5:
			k.bar(Vector3(side - s * 0.05, 0.3, s * (l * 0.5 + 0.12 + i * 0.22)), Vector3(side - s * 0.05, 2.2, s * (l * 0.5 + 0.12 + i * 0.22)), 0.04, &"trim")
		for y: float in [0.3, 2.2]:
			k.bar(Vector3(side - s * 0.05, y, s * (l * 0.5 + 0.1)), Vector3(side - s * 0.05, y, s * (l * 0.5 + 1.05)), 0.06, &"paint_red")
	k.b(0, 2.6, 0, 3.3, 0.1, l + 0.3, &"paint_ochre", 0.0, true)
	k.b(0, 2.7, 0, 2.5, 0.16, l - 0.2, &"paint_red")
	for i in 14:
		var a := i * 2.4
		k.b(cos(a) * (0.2 + 0.07 * i), 0.0, sin(a) * (0.3 + 0.12 * i), 0.7, 0.03 + 0.004 * i, 0.24, &"dry_grass", a)
	k.cyl(0.85, 0, -l * 0.3, 0.2, 0.12, &"steel_light", 10, 0.26)

## Painted caravan with curved roof, steps, lit window, along local z.
func caravan(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for z: float in [-1.5, 1.5]:
		for x: float in [-1.02, 1.02]:
			k.drum(Vector3(x, 0.5, z), 0.5, 0.14, &"paint_ochre", 0, 14)
			k.drum(Vector3(x * 1.06, 0.5, z), 0.16, 0.14, &"paint_red", 0, 8)
	k.b(0, 0.62, 0, 2.0, 0.2, 5.0, &"trim", 0.0, true)
	k.b(0, 0.82, 0, 2.2, 1.0, 4.8, &"paint_green")
	k.b(0, 1.82, 0, 2.26, 0.1, 4.86, &"paint_ochre")
	k.b(0, 1.92, 0, 2.2, 0.98, 4.8, &"paint_red")
	k.b(0, 2.9, 0, 2.5, 0.12, 5.3, &"paint_ochre", 0.0, true)
	k.taper(0, 3.02, 0, 2.4, 5.2, 1.4, 5.0, 0.34, &"canvas")
	for z: float in [-1.4, 0.0, 1.4]:
		for s: float in [-1.0, 1.0]:
			k.b(s * 1.11, 2.0, z, 0.05, 0.66, 0.72, &"pane_warm" if z != 0.0 else &"glass_dark")
			for t: float in [-0.44, 0.44]:
				k.b(s * 1.14, 1.98, z + t, 0.05, 0.72, 0.16, &"paint_white")
	k.b(0, 0.86, 2.42, 0.86, 1.9, 0.06, &"paint_ochre")
	for i in 3:
		k.b(0, 0.0, 2.62 + i * 0.26, 0.9, 0.62 - i * 0.2, 0.26, &"wood_old")
	k.pipe(Vector3(0.6, 3.1, -1.6), Vector3(0.6, 4.0, -1.6), 0.09, &"trim", 8)
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 1.65, 0), Vector3(2.3, 3.3, 5.0))
	k.contact(2.6, 5.4)

## Cannon for the human cannonball, barrel up at an angle along local -z.
func cannon(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for x: float in [-0.95, 0.95]:
		k.drum(Vector3(x, 0.62, 0.3), 0.62, 0.16, &"paint_red", 0, 16)
		k.drum(Vector3(x * 1.05, 0.62, 0.3), 0.2, 0.16, &"paint_ochre", 0, 8)
		k.bar(Vector3(x * 0.72, 0.62, 0.3), Vector3(x * 0.4, 0.16, 2.2), 0.16, &"wood")
	k.b(0, 0.55, 0.3, 1.95, 0.14, 0.14, &"steel", 0.0, true)          # axle
	var a := Vector3(0, 0.75, 0.9)
	var e := Vector3(0, 1.95, -1.9)
	k.pipe(a, e, 0.46, &"paint_blue", 14)
	for t: float in [0.02, 0.4, 0.78, 0.97]:
		var m := a.lerp(e, t)
		k.pipe(m, m + (e - a).normalized() * 0.16, 0.52, &"paint_ochre", 14)
	k.pipe(e, e + (e - a).normalized() * 0.02, 0.38, &"cable", 14)
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 0.8, 0.1), Vector3(2.0, 1.6, 3.4))
	c._covers.append(k.xf * Vector3(0, 0, 2.6))
	c._covers.append(k.xf * Vector3(0, 0, -2.6))
	k.contact(2.4, 3.8)

## Round podium the animals sat on, white triangles round a coloured drum.
func podium(p: Vector3, r: float, h: float, paint: StringName) -> void:
	k.at(p)
	k.cyl(0, 0, 0, r, h, paint, 14, r * 0.8)
	k.cyl(0, h, 0, r * 0.86, 0.08, &"paint_white", 14)
	for i in 7:
		var a := TAU * i / 7.0
		var b0 := Vector3(cos(a), 0, sin(a))
		k.bar(b0 * r * 1.0 + Vector3.UP * 0.05, b0 * r * 0.83 + Vector3.UP * (h - 0.05), 0.12, &"paint_white", 0.03)
	c._prop_cols[c._cols.size()] = true
	c.colbox(p, Vector3(r * 1.6, h + 0.08, r * 1.6))

## Costume trunk with straps, lid ajar for every other one.
func trunk(p: Vector3, yaw: float, i: int) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0, 1.1, 0.56, 0.62, [&"paint_blue", &"paint_green", &"wood_old"][i % 3])
	k.b(0, 0.56, -0.02, 1.14, 0.16, 0.66, [&"paint_blue", &"paint_green", &"wood_old"][i % 3])
	for x: float in [-0.34, 0.34]:
		k.b(x, 0, 0, 0.09, 0.74, 0.68, &"paint_ochre")
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 0.36, 0), Vector3(1.1, 0.72, 0.62))

## Striped canvas hung under the roof from a ridge to both sides, `n` strips of 1.5 m from z0 on.
func canopy(z0: float, n: int, ridge: float, drop: float, reach: float) -> void:
	var tilt := atan2(drop, reach)
	for i in range(0, n + 1, 2):                                       # wires hold the ridge under the roof
		c.vbar(Vector3(0, ridge - 0.02, z0 - i * 1.5), Vector3(0, ridge + 1.2, z0 - i * 1.5), 0.02, &"cable")
		c.drop(Vector3(0, ridge + 1.2, z0 - i * 1.5), 3.0, 0.02)
	for s: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.BACK, -s * tilt)
		for i in n:
			c.vboxc(Vector3(s * reach * 0.5, ridge - drop * 0.5, z0 - 0.75 - i * 1.5), Vector3(reach / cos(tilt), 0.03, 1.5), &"paint_red" if i % 2 == 0 else &"paint_white", turn)
			c.vboxc(Vector3(s * reach, ridge - drop - 0.26, z0 - 0.75 - i * 1.5), Vector3(0.03, 0.56, 1.3), &"paint_white" if i % 2 == 0 else &"paint_red")
