extends RefCounted
## Seized goods for the auction house (chunk_hall.gd, variant pass). Same frame as hall_kit.gd.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
var k: HallKit
var c: ChunkBase

func _init(room: ChunkBase) -> void:
	c = room
	k = HallKit.new(room)

func _solid(pose: Transform3D, at: Vector3, size: Vector3, cover := false) -> void:
	c._prop_cols[c._cols.size()] = true
	c._col_xf(pose.translated_local(at), size, false)
	if cover:
		for q: Vector3 in [Vector3(0, 0, size.z * 0.5 + 0.8), Vector3(0, 0, -size.z * 0.5 - 0.8)]:
			c._covers.append(pose * (Vector3(at.x, 0, at.z) + q))

## Little biplane hung from the roof, nose down a little. Span 8.6 m, length 6.8 m, nose towards +Z.
func plane(p: Vector3, yaw: float, hang: float, paint: StringName) -> void:
	k.at(p, yaw)
	k.xf = k.xf * Transform3D(Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.BACK, 0.1), Vector3.ZERO)
	k.taper(0, -0.45, 0.6, 0.6, 3.6, 0.86, 3.4, 0.5, paint, 0.0, true)
	k.taper(0, 0.05, 0.6, 0.86, 3.4, 0.5, 3.0, 0.5, paint)
	k.taper(0, -0.25, -2.5, 0.5, 3.0, 0.24, 3.0, 0.55, paint, 0.0, true)
	k.drum(Vector3(0, 0.02, 2.5), 0.52, 0.5, &"trim", 1, 14)
	k.drum(Vector3(0, 0.02, 2.82), 0.18, 0.24, &"paint_red", 1, 10)
	k.bar(Vector3(-1.15, 0.35, 2.92), Vector3(1.15, -0.3, 2.92), 0.05, &"wood", 0.17)
	for y: float in [-0.42, 1.05]:
		k.b(0, y, 1.0, 8.6 if y > 0.0 else 7.6, 0.09, 1.25, paint, 0.0, true)
		for x: float in [-3.4, 3.4]:
			k.b(x, y + 0.005, 1.0, 0.9, 0.1, 1.26, &"paint_white", 0.0, true)
	for x: float in [-2.7, 2.7]:
		for z: float in [0.6, 1.4]:
			k.bar(Vector3(x, -0.36, z), Vector3(x * 1.04, 1.08, z), 0.07, &"wood")
		k.bar(Vector3(x, -0.36, 0.6), Vector3(x * 0.2, 1.05, 0.6), 0.025, &"cable")
	for x: float in [-0.35, 0.35]:
		k.bar(Vector3(x, 0.4, 1.3), Vector3(x * 1.6, 1.08, 1.3), 0.06, &"wood")
	k.b(0, 0.5, 0.0, 0.5, 0.1, 0.8, &"cable", 0.0, true)
	k.b(0, 0.55, 0.45, 0.5, 0.26, 0.04, &"glass_dark", 0.0, true)
	k.b(0, 0.12, -3.7, 2.7, 0.07, 0.8, paint, 0.0, true)
	k.taper(0, 0.12, -3.75, 0.09, 0.95, 0.07, 0.5, 1.05, &"paint_white", 0.0, true, Vector3(0, 0, -0.15))
	for x: float in [-0.7, 0.7]:
		k.bar(Vector3(x * 0.5, -0.4, 1.6), Vector3(x, -1.15, 1.8), 0.07, &"trim")
		k.drum(Vector3(x, -1.15, 1.8), 0.34, 0.12, &"rubber", 0, 14)
	for q: Vector3 in [Vector3(-2.7, 1.1, 1.0), Vector3(2.7, 1.1, 1.0), Vector3(0, 0.3, -3.3)]:
		var top: Vector3 = k.xf * q
		c.vbar(top, Vector3(top.x, hang, top.z), 0.03, &"cable")
	c._col_xf(Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * 0.1), Vector3(1.0, 1.0, 6.4), false)

## Car under a dust sheet: only the shape shows, wheels peep out. 2.1 x 4.6 m.
func covered_car(p: Vector3, yaw: float, sheet: StringName, tall := 0.0) -> void:
	k.at(p, yaw)
	for z: float in [-1.4, 1.4]:
		for x: float in [-0.82, 0.82]:
			k.drum(Vector3(x, 0.33, z), 0.33, 0.24, &"rubber", 0, 14)
	k.taper(0, 0.07, 0, 2.24, 4.8, 1.86, 4.3, 0.85, sheet, 0.0, true)
	k.taper(0, 0.92, -0.2, 1.84, 2.9, 1.4, 1.7, 0.56 + tall, sheet)
	for i in 9:                                                          # folds down to the floor
		for s: float in [-1.0, 1.0]:
			var z := -2.0 + i * 0.5
			k.bar(Vector3(s * 0.93, 0.9, z), Vector3(s * (1.13 + 0.04 * (i % 2)), 0.03, z + 0.06 * sin(i * 2.0)), 0.1, sheet, 0.05)
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(-1.03, 0.62, s * 1.2), Vector3(1.03, 0.62, s * 1.2), 0.03, &"cable", 0.03)
	tag(Vector3(0.4, 1.0, 2.2))
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 0.7, 0), Vector3(2.0, 1.4, 4.5), true)

## Lot number on a string.
func tag(at: Vector3) -> void:
	k.b(at.x, at.y, at.z, 0.26, 0.34, 0.02, &"paint_white", 0.15, true)
	k.b(at.x, at.y + 0.12, at.z + 0.016, 0.14, 0.12, 0.006, &"paint_red", 0.15, true)

## Auctioneer's desk on a stage, flag cloth behind, chairs knocked over in front.
func rostrum(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0, 6.4, 0.5, 3.0, &"wood_old")
	k.b(0, 0.5, 0, 6.5, 0.04, 3.1, &"paint_red")
	k.b(0, 0.0, 1.75, 1.8, 0.25, 0.5, &"wood_old")
	k.taper(1.4, 0.54, 0.5, 1.1, 0.7, 1.3, 0.8, 1.15, &"wood", 0.0, true)
	k.b(1.4, 1.69, 0.5, 1.4, 0.08, 0.9, &"wood_old", 0.0, true)
	k.cyl(1.7, 1.77, 0.5, 0.07, 0.05, &"wood", 8)
	k.bar(Vector3(1.55, 1.86, 0.5), Vector3(1.95, 1.8, 0.55), 0.03, &"wood")
	k.drum(Vector3(1.55, 1.86, 0.5), 0.06, 0.16, &"wood", 1, 8)
	k.b(1.05, 1.77, 0.45, 0.3, 0.05, 0.4, &"paint_white", 0.2)
	for x: float in [-3.0, 3.0]:
		k.b(x, 0.5, -1.35, 0.14, 4.2, 0.14, &"trim")
	k.b(0, 4.55, -1.35, 6.4, 0.12, 0.12, &"trim", 0.0, true)
	for i in 12:
		k.b(-2.75 + i * 0.5, 0.7, -1.32 + 0.05 * (i % 2), 0.5, 3.85, 0.05, &"paint_red", 0.0, true)
	k.drum(Vector3(-0.6, 3.0, -1.22), 0.72, 0.05, &"paint_ochre", 1, 20)
	k.drum(Vector3(-0.6, 3.0, -1.18), 0.5, 0.05, &"paint_red", 1, 20)
	var pose := Transform3D(Basis(Vector3.UP, yaw), p)
	_solid(pose, Vector3(0, 0.27, 0), Vector3(6.4, 0.54, 3.0))
	_solid(pose, Vector3(1.4, 1.1, 0.5), Vector3(1.3, 1.2, 0.8))
	c._col_only(pose.translated_local(Vector3(0, 0.14, 1.9)) * Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3.ZERO), Vector3(1.8, 0.1, 1.1))
	for i in 11:
		var x := -2.5 + (i % 4) * 1.25
		var z := 3.7 + (i / 4) * 1.15
		chair(pose * Vector3(x, 0, z), yaw + PI + 0.25 * sin(i * 2.0), i in [2, 5, 9])

func chair(p: Vector3, yaw: float, fallen: bool) -> void:
	k.at(p, yaw)
	if fallen:
		k.xf = k.xf * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.22, 0))
	for x: float in [-0.18, 0.18]:
		k.b(x, 0, 0.18, 0.04, 0.44, 0.04, &"trim")
		k.b(x, 0, -0.18, 0.04, 0.92, 0.04, &"trim")
	k.b(0, 0.44, 0, 0.42, 0.04, 0.42, &"paint_green", 0.0, true)
	k.b(0, 0.66, -0.18, 0.42, 0.24, 0.03, &"paint_green", 0.0, true)

## Rearing horse in bronze on a plinth, roughly hewn: the biggest lot. 3.6 m tall.
func statue(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0, 1.5, 0.95, 2.3, &"concrete")
	k.b(0, 0.95, 0, 1.7, 0.14, 2.5, &"concrete_dark", 0.0, true)
	const M := &"pipe_brass"
	k.bar(Vector3(-0.2, 1.1, -0.75), Vector3(-0.24, 1.85, -0.5), 0.2, M, 0.24)
	k.bar(Vector3(0.2, 1.1, -0.6), Vector3(0.24, 1.85, -0.45), 0.2, M, 0.24)
	k.bar(Vector3(0, 1.85, -0.6), Vector3(0, 2.85, 0.45), 0.62, M, 0.72)
	k.bar(Vector3(0, 2.75, 0.35), Vector3(0, 3.55, 0.75), 0.34, M, 0.46)
	k.bar(Vector3(0, 3.55, 0.65), Vector3(0, 3.25, 1.3), 0.24, M, 0.28)
	k.bar(Vector3(0, 3.6, 0.5), Vector3(0, 2.8, 0.1), 0.1, M, 0.3)
	for x: float in [-0.2, 0.2]:
		k.bar(Vector3(x, 2.6, 0.6), Vector3(x * 1.2, 2.45, 1.15), 0.16, M)
		k.bar(Vector3(x * 1.2, 2.45, 1.15), Vector3(x * 1.2, 2.0, 1.0), 0.13, M)
	k.bar(Vector3(0, 1.95, -0.9), Vector3(0, 1.35, -1.25), 0.14, M, 0.2)
	tag(Vector3(0.3, 0.45, 1.17))
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 0.55, 0), Vector3(1.6, 1.1, 2.4), true)
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 2.2, 0), Vector3(0.7, 2.2, 1.4))

## Grand piano, long-case clock, gilded frames leaning on a crate.
func piano(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.taper(0, 0.72, 0, 1.5, 1.9, 1.5, 1.9, 0.32, &"cable", 0.0, true)
	k.b(0, 0.72, 1.08, 1.5, 0.18, 0.34, &"cable", 0.0, true)
	k.b(0, 0.9, 1.08, 1.36, 0.03, 0.2, &"paint_white")
	k.b(-0.05, 1.04, -0.05, 1.45, 0.05, 1.8, &"trim", 0.0, true)
	k.bar(Vector3(-0.72, 1.06, 0), Vector3(0.2, 1.95, 0), 0.05, &"cable", 1.7)
	for q: Array in [[-0.6, 0.8], [0.6, 0.8], [0.0, -0.8]]:
		k.b(q[0], 0, q[1], 0.13, 0.72, 0.13, &"cable")
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 0.6, 0.1), Vector3(1.5, 1.2, 2.2), true)

func frames(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for i in 4:
		var w := 1.5 - 0.22 * i
		var h := 1.7 - 0.3 * (i % 2) - 0.1 * i
		var z := 0.1 + i * 0.15
		k.b(0.35 * sin(i * 2.0), 0.02, z, w, h, 0.07, &"paint_ochre", 0.0, true)
		k.b(0.35 * sin(i * 2.0), 0.14, z + 0.03, w - 0.24, h - 0.24, 0.05, [&"paint_green", &"paint_blue", &"trim", &"paint_red"][i], 0.0, true)
	for x: float in [1.35]:
		k.b(x, 0, 0.2, 0.55, 0.4, 0.4, &"wood_old")
		k.b(x, 0.4, 0.2, 0.42, 1.2, 0.3, &"wood_old")
		k.b(x, 1.6, 0.2, 0.56, 0.6, 0.4, &"wood_old")
		k.drum(Vector3(x, 1.9, 0.41), 0.2, 0.03, &"paint_white", 1, 14)
		k.taper(x, 2.2, 0.2, 0.6, 0.42, 0.1, 0.3, 0.22, &"wood_old")
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0.3, 0.9, 0.3), Vector3(2.6, 1.8, 0.7), true)
