extends RefCounted
## Large pieces for the streets: town bus, checkpoint booth with barrier arm, field shelter. Same frame as hall_kit.gd.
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

## Town bus, 2.5 x 9.4 m, nose towards +Z. Both doors stand open: one can run through the front half.
func bus(p: Vector3, yaw: float, paint: StringName) -> void:
	var pose := Transform3D(Basis(Vector3.UP, yaw), p)
	k.at(p, yaw)
	for z: float in [-2.9, 3.0]:
		for x: float in [-1.06, 1.06]:
			k.drum(Vector3(x, 0.48, z), 0.48, 0.34, &"rubber", 0, 16)
			k.drum(Vector3(x * 1.13, 0.48, z), 0.24, 0.12, &"steel_light", 0, 10)
	k.b(0, 0.38, 0, 2.3, 0.12, 9.2, &"trim", 0.0, true)
	# Sides in pieces around the doorway behind the front wheel (z 1.0 to 2.1) on both sides.
	for x: float in [-1.2, 1.2]:
		for run: Array in [[-4.7, 1.0], [2.1, 4.7]]:
			var mid: float = (run[0] + run[1]) * 0.5
			var long: float = run[1] - run[0]
			k.b(x, 0.45, mid, 0.09, 0.85, long, paint, 0.0, true)
			k.b(x * 1.01, 0.98, mid, 0.09, 0.14, long, &"paint_white", 0.0, true)
			k.b(x, 2.35, mid, 0.09, 0.5, long, paint, 0.0, true)
			k.b(x, 1.3, mid, 0.05, 1.05, long, &"glass_dark", 0.0, true)
			var n := maxi(1, roundi(long / 1.15))
			for i in n + 1:
				k.b(x, 1.3, run[0] + long * i / n, 0.1, 1.06, 0.09, paint, 0.0, true)
		k.b(x, 2.35, 1.55, 0.09, 0.5, 1.1, paint, 0.0, true)
		k.b(x + signf(x) * 0.28, 0.5, 0.98, 0.5, 1.85, 0.05, &"trim", 0.0, true)
	for z: float in [-4.66, 4.66]:
		k.b(0, 0.45, z, 2.4, 0.85, 0.1, paint, 0.0, true)
		k.b(0, 1.3, z, 2.3, 1.1, 0.06, &"glass_dark", 0.0, true)
		k.b(0, 2.4, z, 2.4, 0.45, 0.1, paint, 0.0, true)
		for x: float in [-0.95, 0.95]:
			k.b(x, 0.62, z * 1.012, 0.36, 0.24, 0.08, &"lamp_dim" if z > 0.0 else &"lamp_red", 0.0, true)
	k.b(0, 2.46, 4.72, 1.5, 0.3, 0.05, &"lamp_warm", 0.0, true)
	k.taper(0, 2.85, 0, 2.5, 9.4, 2.1, 9.0, 0.16, &"paint_white", 0.0, true)
	k.b(0.3, 3.0, -2.2, 1.2, 0.22, 1.8, &"steel_light")
	k.b(0, 0.5, 0, 2.3, 0.04, 9.1, &"cable")
	for z: float in [-3.6, -2.5, -1.4, -0.3]:
		for x: float in [-0.7, 0.7]:
			k.b(x, 0.54, z, 0.86, 0.42, 0.42, &"paint_green", 0.0, true)
			k.b(x, 0.94, z - 0.2, 0.86, 0.56, 0.08, &"paint_green", 0.0, true)
	for z: float in [0.9, 2.2]:
		k.b(0.0, 0.5, z, 0.05, 2.3, 0.05, &"paint_ochre", 0.0, true)
	k.b(0, 2.77, -0.5, 0.12, 0.09, 6.0, &"lamp_dim", 0.0, true)
	for part: Array in [[Vector3(0, 1.65, -1.9), Vector3(2.5, 2.6, 5.7)], [Vector3(0, 1.65, 3.4), Vector3(2.5, 2.6, 2.6)], [Vector3(0, 2.92, 1.55), Vector3(2.5, 0.26, 1.2)], [Vector3(0, 0.27, 1.55), Vector3(2.5, 0.5, 1.1)]]:
		_solid(pose, part[0], part[1])
	for s: float in [-1.0, 1.0]:                                       # step up into the doorway
		c._col_only(pose * Transform3D(Basis(Vector3.BACK, -s * 0.55), Vector3(s * 1.62, 0.2, 1.55)), Vector3(1.0, 0.1, 1.1))
		k.b(s * 1.45, 0, 1.55, 0.36, 0.24, 1.0, &"trim")
		c._covers.append(pose * Vector3(s * 2.2, 0, -2.0))
	c.light(pose * Vector3(0, 2.4, 0.4), 5.5, 1.5, WARM)

## Guard booth 1.8 x 1.8 m with a barrier arm that reaches `reach` metres to +X, torn half open.
func booth(p: Vector3, yaw: float, reach: float) -> void:
	var pose := Transform3D(Basis(Vector3.UP, yaw), p)
	k.at(p, yaw)
	k.b(0, 0, 0, 2.0, 0.16, 2.0, &"concrete")
	for x: float in [-0.86, 0.86]:
		for z: float in [-0.86, 0.86]:
			k.b(x, 0.16, z, 0.1, 2.4, 0.1, &"trim")
	for s: float in [-1.0, 1.0]:
		k.b(0, 0.16, s * 0.86, 1.7, 0.95, 0.07, &"paint_white")
		k.b(0, 0.72, s * 0.9, 1.7, 0.16, 0.04, &"paint_red", 0.0, true)
		k.b(0, 1.11, s * 0.86, 1.64, 1.35, 0.03, &"glass_dark", 0.0, true)
	k.b(-0.86, 0.16, 0, 0.07, 2.35, 1.7, &"paint_white")
	k.b(0, 2.52, 0, 2.3, 0.14, 2.3, &"paint_red", 0.0, true)
	k.b(0, 2.44, 0, 0.9, 0.06, 0.2, &"lamp_warm", 0.0, true)
	k.b(0, 0.95, 0.56, 1.66, 0.05, 0.54, &"wood", 0.0, true)
	k.b(0.2, 1.0, 0.5, 0.3, 0.16, 0.24, &"cable")
	k.b(1.5, 0, 0, 0.42, 1.05, 0.42, &"paint_ochre")
	k.drum(Vector3(1.5, 1.0, 0.26), 0.14, 0.12, &"trim", 1, 10)
	var up := 0.36
	for i in int(reach / 0.7):
		var a := i * 0.7
		k.bar(Vector3(1.5 + a * cos(up), 1.0 + a * sin(up), 0.3), Vector3(1.5 + (a + 0.7) * cos(up), 1.0 + (a + 0.7) * sin(up), 0.3), 0.12, &"paint_red" if i % 2 else &"paint_white")
	k.bar(Vector3(1.5, 1.0, 0.3), Vector3(0.8, 0.74, 0.3), 0.26, &"trim")
	_solid(pose, Vector3(0, 1.3, 0), Vector3(1.9, 2.6, 1.9))
	_solid(pose, Vector3(1.5, 0.55, 0), Vector3(0.5, 1.1, 0.5))
	c.light(pose * Vector3(0, 2.2, 0), 5.5, 1.8, WARM)

## Field shelter: canvas over five hoops, open at both ends, camp beds inside. w x d m.
func shelter(p: Vector3, yaw: float, w: float, d: float) -> void:
	var pose := Transform3D(Basis(Vector3.UP, yaw), p)
	k.at(p, yaw)
	var n := 8
	var h := 2.7
	var e := c._surf(&"canvas")
	for i in n:
		var a0 := PI * i / n
		var a1 := PI * (i + 1) / n
		var q0 := Vector3(-cos(a0) * w * 0.5, pow(sin(a0), 0.62) * h, 0)
		var q1 := Vector3(-cos(a1) * w * 0.5, pow(sin(a1), 0.62) * h, 0)
		for flip: float in [1.0, -1.0]:
			var nn := (pose.basis * Vector3(-(q1.y - q0.y), q1.x - q0.x, 0)).normalized() * flip
			var base: int = e["v"].size()
			for q: Vector3 in [q0 + Vector3(0, 0, d * 0.5), q1 + Vector3(0, 0, d * 0.5), q1 - Vector3(0, 0, d * 0.5), q0 - Vector3(0, 0, d * 0.5)]:
				e["v"].append(pose * q + nn * 0.01)
				e["n"].append(nn)
			e["i"].append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3] if flip < 0.0 else [base, base + 2, base + 1, base, base + 3, base + 2]))
		for z: float in [-d * 0.5, -d * 0.25, 0.0, d * 0.25, d * 0.5]:
			k.bar(q0 + Vector3(0, 0, z), q1 + Vector3(0, 0, z), 0.06, &"trim")
		c._col_only(pose * Transform3D(Basis(Vector3.BACK, atan2(q1.y - q0.y, q1.x - q0.x)), (q0 + q1) * 0.5), Vector3(q0.distance_to(q1), 0.08, d))
	for s: float in [-1.0, 1.0]:
		for z: float in [-d * 0.28, d * 0.2]:
			k.b(s * (w * 0.5 - 0.75), 0.34, z, 0.7, 0.08, 1.9, &"canvas", 0.0, true)
			k.b(s * (w * 0.5 - 0.75), 0.42, z + 0.7, 0.6, 0.12, 0.36, &"paint_white", 0.0, true)
			for q: Vector2 in [Vector2(-0.3, -0.85), Vector2(0.3, -0.85), Vector2(-0.3, 0.85), Vector2(0.3, 0.85)]:
				k.b(s * (w * 0.5 - 0.75) + q.x, 0, z + q.y, 0.05, 0.36, 0.05, &"trim")
	k.b(0, h - 0.32, 0, 0.3, 0.14, 0.3, &"lamp_warm", 0.0, true)
	k.bar(Vector3(0, h - 0.2, 0), Vector3(0, h + 0.35, 0), 0.04, &"trim")
	c.light(pose * Vector3(0, h - 0.6, 0), 6.5, 2.0, WARM)

## Flood light on a tripod, facing +Z.
func flood(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.cyl(0, 0, 0, 0.06, 3.8, &"trim", 8)
	for a in 3:
		k.bar(Vector3(0, 0.9, 0), Vector3(cos(a * 2.1), 0, sin(a * 2.1)) * 0.8, 0.05, &"trim")
	for x: float in [-0.45, 0.45]:
		k.b(x * 0.8, 3.6, 0, 0.7, 0.48, 0.22, &"trim", 0.0, true)
		k.b(x * 0.84, 3.64, 0.12, 0.56, 0.4, 0.02, &"lamp_white", 0.0, true)
	c._col_only(Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.9), Vector3(0.16, 3.8, 0.16))

# ---- night market ---------------------------------------------------------------------------------------------------
## Cook's cart with a steaming pot, stools and a cloth roof. Counter towards +Z.
func noodle_cart(p: Vector3, yaw: float, cloth: StringName) -> void:
	k.at(p, yaw)
	k.b(0, 0.42, 0, 2.2, 0.6, 0.9, &"wood_old", 0.0, true)
	k.b(0, 1.02, 0.08, 2.4, 0.06, 1.15, &"wood", 0.0, true)
	for x: float in [-0.7, 0.7]:
		k.drum(Vector3(x, 0.3, -0.1), 0.3, 0.09, &"rubber", 1, 12)
	for x: float in [-1.08, 1.08]:
		for z: float in [-0.42, 0.5]:
			k.b(x, 0, z, 0.06, 2.35, 0.06, &"trim")
	k.cyl(-0.55, 1.08, -0.08, 0.27, 0.34, &"steel_light", 14)
	k.cyl(-0.55, 1.42, -0.08, 0.24, 0.02, &"lamp_dim", 14)
	k.cyl(0.05, 1.08, -0.12, 0.2, 0.22, &"steel_light", 12)
	for i in 5:
		k.cyl(0.45 + 0.13 * i, 1.08, -0.2 + 0.05 * (i % 2), 0.055, 0.12 + 0.06 * (i % 3), [&"paint_red", &"paint_white", &"paint_green"][i % 3], 8)
	k.awning(2.6, 1.7, 2.62, 2.28, -0.5, 0.95, cloth)
	for x: float in [-0.75, 0.0, 0.75]:
		lantern(k.xf * Vector3(x, 2.02, 0.86), 0.16, x == 0.0)
	for x: float in [-0.7, 0.0, 0.7]:
		k.cyl(x, 0, 1.05, 0.17, 0.05, &"trim", 8)
		k.cyl(x, 0.05, 1.05, 0.03, 0.45, &"trim", 6)
		k.cyl(x, 0.5, 1.05, 0.17, 0.06, &"paint_red", 10)
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 0.55, 0), Vector3(2.3, 1.1, 1.0))
	c.light(k.xf * Vector3(0, 1.9, 0.7), 5.5, 2.0, Color(1.0, 0.66, 0.38))
	c._covers.append(k.xf * Vector3(0, 0, -1.3))

## Paper lantern: round body in three rings. Keeps the kit frame.
func lantern(p: Vector3, r: float, red := true) -> void:
	var keep := k.xf
	k.at(p)
	var m := &"lamp_red" if red else &"lamp_warm"
	k.cyl(0, -r * 0.9, 0, r * 0.62, r * 0.6, m, 10, r)
	k.cyl(0, -r * 0.3, 0, r, r * 0.6, m, 10, r)
	k.cyl(0, r * 0.3, 0, r, r * 0.6, m, 10, r * 0.62)
	k.cyl(0, r * 0.9, 0, r * 0.4, r * 0.16, &"trim", 8)
	k.cyl(0, -r * 1.06, 0, r * 0.4, r * 0.16, &"trim", 8)
	k.xf = keep

## String of paper lanterns between two points.
func lanterns(a: Vector3, b: Vector3, sag: float, n: int) -> void:
	HallKit.garland(c, a, b, sag)
	for i in n:
		var t := (i + 0.5) / n
		var r := 0.22 + 0.05 * (i % 2)
		lantern(a.lerp(b, t) - Vector3.UP * (sag * 4.0 * t * (1.0 - t) + r * 1.04), r, i % 3 != 1)              # the cap touches the line

## Neon sign: a bowl with chopsticks and steam, arrow below. Reads from both sides. About 2.6 x 2.4 m, faces +Z.
func neon(p: Vector3, yaw: float, hang: float) -> void:
	k.at(p, yaw)
	k.b(0, -0.5, 0, 2.9, 2.7, 0.12, &"cable", 0.0, true)
	for z: float in [-0.1, 0.1]:
		for i in 7:
			var a := PI + PI * i / 7.0
			var b := PI + PI * (i + 1) / 7.0
			k.bar(Vector3(cos(a) * 0.8, 0.95 + sin(a) * 0.7, z), Vector3(cos(b) * 0.8, 0.95 + sin(b) * 0.7, z), 0.06, &"lamp_warm")
		k.bar(Vector3(-0.86, 0.97, z), Vector3(0.86, 0.97, z), 0.06, &"lamp_warm")
		k.bar(Vector3(-0.1, 1.0, z), Vector3(0.75, 1.75, z), 0.05, &"lamp_red")
		k.bar(Vector3(0.08, 1.0, z), Vector3(0.95, 1.65, z), 0.05, &"lamp_red")
		for x: float in [-0.5, -0.2]:
			for i in 4:
				k.bar(Vector3(x + 0.07 * (i % 2), 1.1 + i * 0.2, z), Vector3(x + 0.07 * ((i + 1) % 2), 1.3 + i * 0.2, z), 0.045, &"lamp_cool")
		k.bar(Vector3(-1.0, -0.12, z), Vector3(0.9, -0.12, z), 0.07, &"lamp_green")
		k.bar(Vector3(0.9, -0.12, z), Vector3(0.55, 0.12, z), 0.07, &"lamp_green")
		k.bar(Vector3(0.9, -0.12, z), Vector3(0.55, -0.36, z), 0.07, &"lamp_green")
	for x: float in [-1.1, 1.1]:
		var top: Vector3 = k.xf * Vector3(x, 2.2, 0)
		c.vbar(top, Vector3(top.x, hang, top.z), 0.05, &"trim")
	c.light(k.xf * Vector3(0, 0.6, 1.2), 8.0, 2.4, Color(1.0, 0.55, 0.42))

# ---- courtyard ------------------------------------------------------------------------------------------------------
## Washing line from house to house: shirts, trousers, sheets.
func laundry(a: Vector3, b: Vector3, sag: float, seed_: int) -> void:
	HallKit.garland(c, a, b, sag, &"paint_white")
	var dir := (b - a).normalized()
	var yaw := atan2(-dir.z, dir.x)
	var n := int(a.distance_to(b) / 1.05)
	for i in range(1, n):
		var t := (i + 0.5) / n
		if (i * 7 + seed_) % 5 == 0:
			continue
		k.at(a.lerp(b, t) - Vector3.UP * (sag * 4.0 * t * (1.0 - t)), yaw)
		var m: StringName = [&"paint_white", &"paint_red", &"paint_blue", &"canvas", &"paint_white", &"paint_ochre"][(i * 5 + seed_) % 6]
		var tone := ChunkMats.tint_of(m)
		HallKit.Props.pegs(c, k.xf, [0.38, 0.17, 0.17, 0.27][(i * 3 + seed_) % 4])
		match (i * 3 + seed_) % 4:
			0:
				HallKit.Props.sheet(c, k.xf, 0.92, 1.25, tone, 0.05, i)
			1:
				k.model(&"laundry_shirt", Vector3.ZERO, 0.0, tone)
			2:
				k.model(&"laundry_trousers", Vector3.ZERO, 0.0, tone)
			_:                                                           # two towels
				HallKit.Props.sheet(c, k.xf.translated_local(Vector3(-0.2, 0, 0)), 0.32, 0.45, tone, 0.03, i)
				HallKit.Props.sheet(c, k.xf.translated_local(Vector3(0.2, 0, 0)), 0.34, 0.55, ChunkMats.tint_of(&"paint_white"), 0.03, i + 2)

## Long table laid for a wedding: cloth, plates, bottles, chairs, some of them down. Runs along local x.
func feast(p: Vector3, yaw: float, l: float) -> void:
	k.at(p, yaw)
	k.b(0, 0.7, 0, l, 0.05, 1.0, &"wood", 0.0, true)
	k.b(0, 0.755, 0, l + 0.12, 0.012, 1.1, &"paint_white", 0.0, true)
	for s: float in [-1.0, 1.0]:
		var n := int(l / 0.42)
		for i in n:
			k.b(-l * 0.5 + (i + 0.5) * l / n, 0.4 + 0.05 * sin(i * 2.0), s * 0.555, l / n, 0.36 - 0.05 * sin(i * 2.0), 0.02, &"paint_white", 0.0, true)
	for x: float in [-l * 0.5 + 0.3, 0.0, l * 0.5 - 0.3]:
		k.b(x, 0, 0, 0.1, 0.7, 0.8, &"wood_old")
	var seats := int(l / 0.8)
	for i in seats:
		var x := -l * 0.5 + (i + 0.5) * l / seats
		for s: float in [-1.0, 1.0]:
			k.cyl(x, 0.767, s * 0.32, 0.13, 0.015, &"paint_white", 12)
			k.cyl(x + 0.2, 0.767, s * 0.2, 0.03, 0.15, &"glass_dark", 6)
			if (i * 3 + int(s)) % 5 != 0:
				_seat(k.xf * Vector3(x, 0, s * 0.95), yaw + (PI if s > 0.0 else 0.0) + 0.2 * sin(i * 3.0 + s), (i + int(s)) % 4 == 0, p, yaw)
		if i % 2 == 0:
			k.cyl(x + 0.25, 0.767, 0, 0.05, 0.3, [&"paint_green", &"glass_dark", &"paint_red"][i % 3], 8, 0.03)
			for j in 4:
				k.b(x - 0.1 + 0.07 * j, 0.77, 0.05 * sin(j * 2.0), 0.1, 0.12, 0.1, [&"paint_red", &"paint_white", &"paint_ochre", &"moss"][j], j * 0.6)
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 0.4, 0), Vector3(l, 0.8, 1.1))
	for x: float in [-l * 0.3, l * 0.3]:
		for z: float in [-1.9, 1.9]:
			c._covers.append(Transform3D(Basis(Vector3.UP, yaw), p) * Vector3(x, 0, z))

func _seat(at: Vector3, yaw: float, fallen: bool, back: Vector3, back_yaw: float) -> void:
	k.at(at, yaw)
	if fallen:
		k.xf = k.xf * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.22, 0))
	for x: float in [-0.18, 0.18]:
		k.b(x, 0, 0.18, 0.04, 0.44, 0.04, &"wood_old")
		k.b(x, 0, -0.18, 0.04, 0.95, 0.04, &"wood_old")
	k.b(0, 0.44, 0, 0.42, 0.04, 0.42, &"wood", 0.0, true)
	k.b(0, 0.7, -0.18, 0.4, 0.2, 0.03, &"wood", 0.0, true)
	k.at(back, back_yaw)

## Flower arch, 2.6 m wide. Faces +Z.
func flower_arch(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for x: float in [-1.3, 1.3]:
		k.b(x, 0, 0, 0.1, 2.3, 0.1, &"paint_white")
		c._col_only(Transform3D(Basis(Vector3.UP, yaw), k.xf * Vector3(x, 1.15, 0)), Vector3(0.2, 2.3, 0.2))
	var n := 26
	for i in n:
		var a := PI * i / (n - 1.0)
		var q := Vector3(-cos(a) * 1.3, 2.3 + sin(a) * 0.75, 0)
		k.bar(q, q + Vector3(sin(a), cos(a), 0) * 0.16, 0.16, &"moss_dark")
		k.b(q.x + 0.09 * sin(i * 2.0), q.y - 0.05, 0.1 * cos(i * 2.6), 0.17, 0.15, 0.17, [&"paint_red", &"paint_white", &"paint_ochre", &"paint_white"][i % 4], i * 0.7, true)

## Pigeon loft on stilts: slatted front, landing board, ladder.
func pigeon_loft(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.6, 0.6]:
			k.b(x, 0, z, 0.12, 0.8, 0.12, &"wood_old")
	k.b(0, 0.8, 0, 2.4, 1.5, 1.5, &"paint_green", 0.0, true)
	k.b(0, 1.0, 0.77, 2.0, 1.0, 0.04, &"cable", 0.0, true)
	for i in 9:
		k.b(-0.9 + i * 0.225, 1.0, 0.8, 0.05, 1.0, 0.04, &"paint_white", 0.0, true)
	k.b(0, 0.92, 1.0, 2.2, 0.05, 0.5, &"wood", 0.0, true)
	k.taper(0, 2.3, 0, 2.7, 1.9, 2.7, 0.2, 0.6, &"corrugated_rust", 0.0, true)
	for i in 5:
		var x := -0.8 + i * 0.4
		k.taper(x, 0.97, 1.02 + 0.06 * sin(i * 3.0), 0.12, 0.22, 0.08, 0.12, 0.13, &"trim_light", 0.5 * sin(i * 2.0))
		k.b(x, 1.08, 1.12 + 0.06 * sin(i * 3.0), 0.06, 0.08, 0.07, &"trim_light")
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 1.4, 0), Vector3(2.4, 2.8, 1.5))

# ---- tram yard ------------------------------------------------------------------------------------------------------
## Washing portal over a track: gantry, two pairs of standing brushes, one lying brush, spray pipes. Opening 4 m, along z.
func wash_portal(p: Vector3, yaw: float) -> void:
	var pose := Transform3D(Basis(Vector3.UP, yaw), p)
	k.at(p, yaw)
	for z: float in [-2.6, 2.6]:
		for x: float in [-2.5, 2.5]:
			k.b(x, 0, z, 0.34, 5.0, 0.34, &"paint_white")
			k.b(x, 0, z, 0.5, 0.5, 0.5, &"concrete_dark")
			_solid(pose, Vector3(x, 2.5, z), Vector3(0.4, 5.0, 0.4))
		k.b(0, 4.6, z, 5.6, 0.5, 0.4, &"paint_blue", 0.0, true)
		_solid(pose, Vector3(0, 4.85, z), Vector3(5.6, 0.5, 0.4))          # the hook holds on here
	for x: float in [-2.5, 2.5]:
		k.b(x, 4.64, 0, 0.3, 0.3, 5.2, &"paint_blue", 0.0, true)
	for i in 4:
		var x := -1.95 if i % 2 == 0 else 1.95
		var z := -1.1 if i < 2 else 1.3
		var m := &"paint_red" if i in [0, 3] else &"paint_blue"
		k.cyl(x, 0.0, z, 0.09, 4.66, &"steel_light", 8)
		k.b(x * 1.13, 4.6, z, 0.75, 0.14, 0.14, &"steel_light", 0.0, true)          # arm from the beam
		for j in 13:
			k.cyl(x, 0.55 + j * 0.29, z, 0.42 + 0.06 * (j % 2), 0.13, m, 12, 0.36)
		c._col_only(pose * Transform3D(Basis.IDENTITY, Vector3(x, 2.2, z)), Vector3(0.6, 4.0, 0.6))
	k.drum(Vector3(0, 4.15, 0.1), 0.09, 4.9, &"steel_light", 0, 8)
	for x: float in [-2.42, 2.42]:
		k.b(x, 4.05, 0.1, 0.1, 0.65, 0.16, &"steel_light")
	for j in 12:
		k.drum(Vector3(-1.75 + j * 0.32, 4.15, 0.1), 0.4 + 0.05 * (j % 2), 0.15, &"paint_white" if j % 3 else &"paint_red", 0, 12)
	for x: float in [-2.2, 2.2]:
		k.pipe(Vector3(x, 0.0, 2.2), Vector3(x, 4.7, 2.42), 0.05, &"pipe_brass", 6)
	k.b(0, 5.1, 2.66, 3.6, 0.7, 0.1, &"trim", 0.0, true)
	for i in 5:
		k.b(-1.3 + i * 0.65, 5.28, 2.73, 0.36, 0.34, 0.03, &"lamp_cool" if i % 2 else &"lamp_warm", 0.0, true)
	for q: Array in [[0.2, 0.4, 2.6, 2.0], [-0.6, 3.6, 1.8, 1.3], [0.5, -3.4, 2.0, 1.2]]:
		ChunkDress._mask_quad(c, pose * Vector3(q[0], 0.02, q[1]), pose.basis.x * q[2], pose.basis.z * -q[3], &"wet_film")
	c.light(pose * Vector3(0, 3.6, 0), 8.0, 2.2, Color("cfe4ff"))
	c.anchor(pose * Vector3(0, 4.6, -2.6))

## Museum tram, open platforms at both ends, wooden benches: one runs through from end to end. 2.4 x 9 m along z.
func old_tram(p: Vector3, yaw: float) -> void:
	var pose := Transform3D(Basis(Vector3.UP, yaw), p)
	k.at(p, yaw)
	k.b(0, 0.35, 0, 2.1, 0.25, 8.8, &"trim", 0.0, true)
	k.b(0, 0.6, 0, 2.4, 0.08, 9.0, &"wood_old", 0.0, true)
	for z: float in [-1.5, 1.5]:
		for x: float in [-0.72, 0.72]:
			k.drum(Vector3(x, 0.36, z), 0.36, 0.12, &"trim", 0, 14)
	for x: float in [-1.16, 1.16]:
		k.b(x, 0.68, 0, 0.09, 0.95, 5.8, &"paint_red", 0.0, true)
		k.b(x * 1.01, 1.02, 0, 0.09, 0.1, 5.8, &"paint_ochre", 0.0, true)
		k.b(x, 2.6, 0, 0.09, 0.4, 5.8, &"paint_white", 0.0, true)
		for i in 7:
			k.b(x, 1.63, -2.86 + i * 0.953, 0.1, 1.0, 0.1, &"wood", 0.0, true)
	for z: float in [-2.9, 2.9]:
		for x: float in [-0.85, 0.85]:
			k.b(x, 0.68, z, 0.7, 2.3, 0.08, &"wood", 0.0, true)
		k.b(0, 2.62, z, 1.1, 0.36, 0.08, &"wood", 0.0, true)
	for s: float in [-1.0, 1.0]:
		k.b(0.55, 0.68, s * 4.4, 1.3, 1.0, 0.08, &"paint_red", 0.0, true)
		k.drum(Vector3(0.0, 1.0, s * 4.47), 0.2, 0.1, &"lamp_warm" if s > 0.0 else &"lamp_red", 1, 14)
		for x: float in [-1.1, 1.1]:
			k.b(x, 0.68, s * 4.36, 0.08, 2.3, 0.08, &"pipe_brass")
		k.b(0.55, 1.66, s * 4.25, 0.3, 0.12, 0.3, &"pipe_brass", 0.0, true)
	k.taper(0, 3.0, 0, 2.7, 9.3, 2.2, 8.8, 0.2, &"paint_white", 0.0, true)
	k.taper(0, 3.2, 0, 1.3, 6.4, 1.0, 6.0, 0.3, &"paint_white")
	k.bar(Vector3(0, 3.5, 0.4), Vector3(0, 5.6, -2.0), 0.08, &"trim")
	for i in 5:
		for x: float in [-0.75, 0.75]:
			k.b(x, 0.68, -2.2 + i * 1.1, 0.62, 0.42, 0.4, &"wood", 0.0, true)
			k.b(x, 1.1, -2.38 + i * 1.1, 0.62, 0.5, 0.06, &"wood", 0.0, true)
	k.b(0, 2.92, 0, 0.14, 0.06, 5.0, &"lamp_warm", 0.0, true)
	_solid(pose, Vector3(0, 0.34, 0), Vector3(2.4, 0.68, 9.0))
	for x: float in [-1.16, 1.16]:
		_solid(pose, Vector3(x, 1.15, 0), Vector3(0.12, 1.0, 5.8))
	_solid(pose, Vector3(0, 3.1, 0), Vector3(2.5, 0.25, 9.0))
	for s: float in [-1.0, 1.0]:
		for x: float in [-0.85, 0.85]:
			_solid(pose, Vector3(x, 1.8, s * 2.9), Vector3(0.7, 2.3, 0.1))
		c._col_only(pose * Transform3D(Basis(Vector3.RIGHT, s * 0.5), Vector3(-0.55, 0.32, s * 5.05)), Vector3(1.2, 0.1, 1.45))
		k.b(-0.55, 0, s * 4.75, 1.1, 0.34, 0.5, &"wood_old")
	c.light(pose * Vector3(0, 2.6, 0), 6.5, 2.0, WARM)

## Fire in an oil drum with people's crates around it.
func fire_drum(p: Vector3) -> void:
	k.at(p)
	k.cyl(0, 0, 0, 0.3, 0.88, &"rust", 12)
	for h: float in [0.3, 0.6]:
		k.cyl(0, h, 0, 0.315, 0.04, &"trim", 12)
	for i in 5:
		var a := i * 1.26
		k.taper(cos(a) * 0.12, 0.84, sin(a) * 0.12, 0.2, 0.2, 0.02, 0.02, 0.45 + 0.2 * (i % 2), &"lamp_warm" if i % 2 else &"lamp_red", a)
	for i in 3:
		var a := i * 2.1 + 0.6
		k.b(cos(a) * 1.3, 0, sin(a) * 1.3, 0.55, 0.42, 0.45, &"wood_old", a)
	_solid(Transform3D(Basis.IDENTITY, p), Vector3(0, 0.45, 0), Vector3(0.6, 0.9, 0.6))
	c.light(p + Vector3.UP * 1.5, 7.0, 2.6, Color(1.0, 0.6, 0.3))

## Placard on a stick, leaning or stuck in the ground. No words, only strokes.
func placard(p: Vector3, yaw: float, lean: float, paint: StringName) -> void:
	k.at(p, yaw)
	k.xf = k.xf * Transform3D(Basis(Vector3.RIGHT, lean), Vector3.ZERO)
	k.b(0, 0, 0, 0.05, 1.5, 0.05, &"wood")
	k.b(0, 1.2, 0.04, 0.9, 0.65, 0.03, paint, 0.0, true)
	for i in 3:
		k.b(-0.05 * i, 1.3 + i * 0.16, 0.06, 0.66 - 0.12 * i, 0.07, 0.01, &"cable" if paint == &"paint_white" else &"paint_white", 0.0, true)
