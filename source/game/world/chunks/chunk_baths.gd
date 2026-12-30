extends "res://game/world/chunks/chunk_atrium.gd"
## Public baths, drained: the towels lay ready for a school swim that never started (design Astra, MAP-1). Shell, stairs and bridges are those
## of the atrium. A red enamel swallow dives from the first bridge over the giant duck; below, the same red marks the lanes and cabins.

const Ground := preload("res://game/world/zmap/zmap_ground.gd")
const POOL := Vector3(7.5, YB, -39.2)           ## ends in front of the stairs door, not across it
const POOL_HALF := Vector2(3.35, 4.5)
const RIM := 0.45

func _layout() -> void:
	_dy = YB
	_marked = false
	_exit_x = -5.0
	set_bounds(-HX, HX, -5.5, 12.5, -L, 0)
	entry(Vector3(0, 0, 0))
	exit_(Vector3(_exit_x, _dy, -L))
	_shell()
	_levels()
	_stairs_and_wells()
	_void_ring()
	_gantry()
	_basement()
	_rooms()
	_hall()
	_dispatch()
	_dress()
	_gameplay()
	alt("gallery")
	alt("basement")
	alt("rooms")
	_floors()
	_glaze()
	_swallow(1.45)
	HallFill.run(self, {"tags": "office", "islands": 0, "way": 1.5, "levels": [0.0, YG, YB], "gap": Vector2(0.4, 2.0), "floor": 0.0,
		"skip": [&"cartons", &"desk", &"shelf_office", &"sofa"]})

## The house has been closed for a while: only the pool, the desk and the way out are lit, the galleries above stay in blue shade.
func light(pos: Vector3, range_: float, energy: float, color := Color(1.0, 0.88, 0.7)) -> void:
	if range_ > 11.5 and energy < 2.8:
		energy *= 0.5
	super.light(pos, range_, energy, color)

# ---- surfaces -------------------------------------------------------------------------------------------------------
## Tiled field with a border and small turned tiles in the joints. Holes and stairs stay open.
func _tiles(x0: float, x1: float, z0: float, z1: float, y: float, field: StringName, border: StringName, dot: StringName, every := 1.6) -> void:
	HallKit.inlay(self, x0, x1, z0, z1, y, 0.8, [field, border], true)
	var k := HallKit.new(self)
	var nx := int((x1 - x0 - 1.6) / every)
	var nz := int((z1 - z0 - 1.6) / every)
	for iz in nz + 1:
		for ix in nx + 1:
			var p := Vector3(x0 + 0.8 + ix * every, y, z0 + 0.8 + iz * every)
			if _solid_at(p + Vector3.DOWN * 0.1) and not _solid_at(p + Vector3.UP * 0.15):
				k.b(p.x, y + 0.004, p.z, 0.26, 0.008, 0.26, dot, PI * 0.25)

func _floors() -> void:
	_tiles(-9.6, 4.0, -6.8, -0.8, 0.0, &"slab_pale", &"tiles_teal", &"floor_sand")
	_tiles(-8.0, 8.0, -26.8, -10.0, 0.0, &"slab_pale", &"tiles_teal", &"floor_sand")
	_tiles(-14.4, 14.4, -47.2, -28.0, 0.0, &"slab_pale", &"tiles_teal", &"floor_blue")
	_tiles(-14.4, -8.8, -28.8, -12.8, YG, &"floor_sand", &"tiles_teal", &"slab_pale")
	_tiles(8.8, 14.4, -25.6, -11.2, YG, &"floor_sand", &"tiles_teal", &"slab_pale")
	_tiles(-14.4, 14.4, -47.2, -28.8, YG, &"slab_pale", &"tiles_teal", &"floor_sand")
	_tiles(-14.4, -3.6, -26.4, -1.6, YB, &"slab_pale", &"tiles_teal", &"floor_blue")
	_tiles(3.6, 14.0, -31.2, -1.6, YB, &"slab_pale", &"tiles_teal", &"floor_blue")
	_tiles(-2.8, 2.8, -34.8, -1.2, YB, &"slab_pale", &"tiles_teal", &"floor_blue")
	_tiles(-13.6, 3.2, -47.2, -35.2, YB, &"slab_pale", &"tiles_teal", &"floor_blue")
	# The swimmer in the threshold: red cap, one arm far ahead, the body half under the waves.
	var o := Vector3(-0.4, 0.013, -4.0)
	for w: Array in [[-3.4, 1.15, 6.6, 0.0], [-2.6, 1.75, 5.4, 1.2], [-3.2, -1.35, 6.0, 2.1]]:
		var wave := []
		for i in 13:
			var t := i / 12.0
			wave.append([w[0] + w[2] * t, w[1] + 0.2 * sin(t * TAU * 2.0 + w[3]), 0.13 * sin(PI * clampf(t, 0.03, 0.97))])
		_ribbon(o, wave, &"paint_blue")
	_ribbon(o + Vector3.UP * 0.002, [[-3.3, 0.75, 0.05], [-2.7, 0.5, 0.13], [-1.9, 0.3, 0.2], [-1.0, 0.12, 0.34], [-0.2, 0.0, 0.42], [0.35, -0.08, 0.3], [0.7, -0.2, 0.16]], &"paint_white")
	_ribbon(o + Vector3.UP * 0.002, [[-3.4, 0.2, 0.05], [-2.6, 0.24, 0.12], [-1.8, 0.24, 0.16]], &"paint_white")
	_ribbon(o + Vector3.UP * 0.004, [[-0.2, -0.2, 0.2], [0.4, -0.62, 0.18], [1.1, -0.86, 0.15], [1.8, -0.7, 0.13], [2.5, -0.42, 0.12], [2.9, -0.3, 0.05]], &"paint_white")
	vcyl(o + Vector3(1.0, 0.004, 0.0), 0.44, 0.008, &"paint_red", 20)
	_ribbon(o + Vector3(0, 0.014, 0), [[0.98, 0.18, 0.02], [1.22, 0.24, 0.12], [1.42, 0.2, 0.02]], &"paint_white")

## Flat band along [x, z, half width], drawn on the floor.
func _ribbon(o: Vector3, line: Array, mat: StringName) -> void:
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in line.size():
		var a := Vector2(line[maxi(i - 1, 0)][0], line[maxi(i - 1, 0)][1])
		var b := Vector2(line[mini(i + 1, line.size() - 1)][0], line[mini(i + 1, line.size() - 1)][1])
		var n := (b - a).normalized().orthogonal() * float(line[i][2])
		left.append(o + Vector3(line[i][0] + n.x, 0, line[i][1] + n.y))
		right.append(o + Vector3(line[i][0] - n.x, 0, line[i][1] - n.y))
	for i in line.size() - 1:
		Ground._fan(self, mat, (left[i] + right[i + 1]) * 0.5, PackedVector3Array([left[i], left[i + 1], right[i + 1], right[i]]))

## Glazed walls: green below, a pale course and a red bead above it, scallops where the plaster begins.
func _glaze() -> void:
	var k := HallKit.new(self)
	for s: float in [-1.0, 1.0]:
		for bay in 8:
			var z := -3.0 - bay * 6.0
			var w := 5.1 if bay > 0 and bay < 7 else 4.4
			k.at(Vector3(s * 14.5, 0, z), -s * PI * 0.5)
			k.b(0, YB + 0.18, 0.03, w, 1.9, 0.06, &"tiles_teal")
			k.b(0, YB + 2.08, 0.03, w, 1.5, 0.05, &"slab_pale", 0.0, true)
			k.b(0, YB + 2.06, 0.05, w, 0.08, 0.06, &"paint_red", 0.0, true)
			k.b(0, 0.18, 0.03, w, 2.0, 0.06, &"tiles_teal")
			k.b(0, 2.18, 0.05, w, 0.1, 0.08, &"paint_white", 0.0, true)
			for i in 6:
				k.drum(Vector3((i - 2.5) * w / 6.0, 2.28, 0.04), w / 12.0 - 0.02, 0.06, &"slab_pale" if (i + bay) % 3 else &"paint_ochre", 1, 14)
			k.b(0, YG + 0.2, 0.03, w, 0.95, 0.06, &"tiles_teal")
	# The same bird three times as a flat inlay above the tide line.
	for z: float in [-15.0, -27.0, -39.0]:
		k.at(Vector3(14.43, YB + 2.2, z), -PI * 0.5)
		_bird(k, 0.62, 0.05, &"tiles_teal", &"tiles_teal", &"paint_blue", &"tiles_teal")
	# Exit wall: pale field with a stepped green arch round the door.
	k.at(Vector3(_exit_x, YB, -47.5))
	for i in 3:
		for s: float in [-1.0, 1.0]:
			k.b(s * (1.98 + i * 0.36), 0.0, 0.05 + i * 0.012, 0.34, 3.7 - i * 0.55, 0.1, &"tiles_teal" if i % 2 == 0 else &"slab_pale")
	# Coping of the gallery: green face under the pale edge, seen from below.
	for f: Array in [[Vector3(0, 4.42, -4.69), Vector3(11.0, 0.3, 0.1)], [Vector3(0, 4.42, -26.88), Vector3(15.6, 0.3, 0.1)], [Vector3(-7.88, 4.42, -18.0), Vector3(0.1, 0.3, 17.6)], [Vector3(7.88, 4.42, -16.0), Vector3(0.1, 0.3, 21.6)]]:
		vboxc(f[0] + (Vector3(2.3, 0, 0) if f[1].x > 10.0 and f[1].x < 12.0 else Vector3.ZERO), f[1], &"tiles_teal")
	# Pale limewash fields and green saddles under the basement ceiling.
	for row in 8:
		for x: float in [-11.4, -6.4, 6.4, 11.4]:
			var at := Vector3(x + (0.8 if row % 2 else -0.5), -0.53, -4.4 - row * 4.2)
			if _solid_at(at + Vector3.UP * 0.2) and absf(at.x - 5.75) > 2.6:
				vboxc(at, Vector3(2.7, 0.05, 2.5), &"slab_pale")
				vboxc(at + Vector3(0, -0.04, 1.32), Vector3(2.8, 0.1, 0.12), &"tiles_teal")

# ---- the swallow ----------------------------------------------------------------------------------------------------
## Flat hexahedron over four corners, counter-clockwise from the front.
func _plate(k: HallKit, q: Array, thick: float, mat: StringName) -> void:
	var a: Vector3 = q[0]
	var n: Vector3 = ((q[1] - a) as Vector3).cross(q[2] - a).normalized() * thick
	var p := PackedVector3Array()
	for v: Vector3 in q:
		p.append(v - n)
	for v: Vector3 in q:
		p.append(v)
	k._faces(_surf(mat), k.xf, p, true)

## Swallow seen from above, diving to the lower right: two long scythe wings, deep fork in the tail. Span 3.4 m at size 1.
func _bird(k: HallKit, size: float, thick: float, wing: StringName, far: StringName, body: StringName, tail: StringName) -> void:
	var lift := 0.0 if thick < 0.1 else 0.32
	var turn := Basis(Vector3.BACK, deg_to_rad(-36.0))
	var v := func(x: float, y: float, z := 0.0) -> Vector3: return turn * Vector3(x, y, z) * size
	for s: float in [1.0, -1.0]:
		var mat := wing if s > 0.0 else far
		# Root, elbow and tip of the wing, front edge first.
		var arm := [v.call(0.62, s * 0.1), v.call(0.62, s * 0.62, lift * 0.45), v.call(0.02, s * 0.56, lift * 0.35), v.call(0.02, s * 0.1)]
		var hand := [v.call(0.62, s * 0.62, lift * 0.45), v.call(0.2, s * 1.22, lift * 0.8), v.call(-0.16, s * 1.1, lift * 0.7), v.call(0.02, s * 0.56, lift * 0.35)]
		var tip := [v.call(0.2, s * 1.22, lift * 0.8), v.call(-0.78, s * 1.72, lift), v.call(-0.8, s * 1.68, lift), v.call(-0.16, s * 1.1, lift * 0.7)]
		var feather := [v.call(-0.5, s * 0.02), v.call(-0.5, s * 0.15), v.call(-1.62, s * 0.5), v.call(-1.6, s * 0.44)]
		for q: Array in [arm, hand, tip]:
			if s < 0.0:
				q.reverse()
			q.reverse()
			_plate(k, q, thick, mat)
		if s > 0.0:
			feather.reverse()
		_plate(k, feather, thick, tail)
	var up := Vector3(0, 0, thick * 0.6)
	for part: Array in [[[-0.62, 0.05], [0.1, 0.19], [0.1, -0.19], [-0.62, -0.05]], [[0.1, 0.19], [0.78, 0.17], [0.78, -0.17], [0.1, -0.19]], [[0.78, 0.17], [1.06, 0.08], [1.06, -0.08], [0.78, -0.17]]]:
		var q := []
		for c_: Array in part:
			q.append((v.call(c_[0], c_[1]) as Vector3) + up)
		q.reverse()
		_plate(k, q, thick, body)
	if thick < 0.1:
		return
	_plate(k, [v.call(1.04, -0.05, 0.05), v.call(1.32, 0.0, 0.05), v.call(1.31, 0.01, 0.05), v.call(1.04, 0.05, 0.05)], thick, &"pipe_brass")
	_plate(k, [v.call(0.2, -0.1, 0.12), v.call(0.8, -0.08, 0.12), v.call(0.8, 0.08, 0.12), v.call(0.2, 0.1, 0.12)], 0.06, &"paint_white")

## Hangs in front of the first bridge, over the duck, turned like the bridge.
func _swallow(size: float) -> void:
	var at := Vector3(0.9, 4.35, -9.45)
	var k := HallKit.new(self)
	k.at(at, -0.268)
	_bird(k, size, 0.12, &"paint_red", &"paint_red", &"panel_blue", &"paint_red")
	for x: float in [-0.8, 0.35]:                                 # arms to the bridge behind it, wires up to its rail
		k.bar(Vector3(x, 0.1, -0.06), Vector3(x, 0.36, -0.75), 0.12, &"steel")
	for q: Vector2 in [Vector2(-1.5, 0.95), Vector2(0.95, 0.1), Vector2(0.35, 1.9)]:
		k.bar(Vector3(q.x, q.y, 0.05), Vector3(q.x * 0.8, 3.6 if q.y > 1.0 else 2.0, -0.35), 0.035, &"steel_light")
	light(at + Vector3(-0.4, 0.9, 3.0), 7.0, 2.6, Color("fff0cd"))

# ---- furniture ------------------------------------------------------------------------------------------------------
## Tiled block that is cover and furniture at once: green body, ivory slab, brass rail on both long sides.
func _block(p: Vector3, size: Vector3, yaw := 0.0, body: StringName = &"tiles_teal", top: StringName = &"slab_pale") -> HallKit:
	var k := HallKit.new(self)
	k.at(p, yaw)
	_prop_cols[_cols.size()] = true
	_col_xf(k.xf.translated_local(Vector3(0, size.y * 0.5, 0)), size, false)
	k.contact(size.x + 0.3, size.z + 0.3)
	k.b(0, 0, 0, size.x - 0.1, 0.12, size.z - 0.1, &"trim")
	k.b(0, 0.12, 0, size.x - 0.06, size.y - 0.22, size.z - 0.06, body)
	k.b(0, size.y - 0.1, 0, size.x, 0.1, size.z, top)
	var n := maxi(2, roundi(size.x / 0.75))
	for s: float in [-1.0, 1.0]:
		k.b(0, size.y * 0.74, s * (size.z * 0.5 - 0.006), size.x - 0.3, 0.05, 0.05, &"pipe_brass", 0.0, true)
		for i in n:                                               # panels between raised ribs, one of them pale
			var x := (i + 0.5) * (size.x - 0.1) / n - (size.x - 0.1) * 0.5
			k.b(x, 0.2, s * (size.z * 0.5 - 0.02), (size.x - 0.1) / n - 0.12, size.y * 0.44, 0.05, top if i == floori(n / 2.0) else &"panel_blue", 0.0, true)
			k.b(x, 0.26 + size.y * 0.22, s * (size.z * 0.5 + 0.02), 0.2, 0.04, 0.04, &"pipe_brass", 0.0, true)
		_covers.append(k.xf * Vector3(0, 0, s * (size.z * 0.5 + 0.8)))
	return k

func _towels(k: HallKit, x: float, y: float, n: int, rows := 2) -> void:
	for i in n:
		for r in rows:
			k.drum(Vector3(x + i * 0.2, y + 0.1, (r - (rows - 1) * 0.5) * 0.36), 0.1, 0.34, &"paint_white" if (i + r) % 4 else &"paint_red", 1, 10)

## Rack on wheels full of towels, kick boards in its lower half.
func _rack(p: Vector3, yaw: float) -> void:
	var k := HallKit.new(self)
	k.at(p, yaw)
	_prop_cols[_cols.size()] = true
	_col_xf(k.xf.translated_local(Vector3(0, 0.8, 0)), Vector3(2.2, 1.6, 0.8), false)
	for s: float in [-1.0, 1.0]:
		_covers.append(k.xf * Vector3(0, 0, s * 1.2))
	k.contact(2.5, 1.1)
	for x: float in [-1.05, 1.05]:
		for z: float in [-0.34, 0.34]:
			k.b(x, 0.12, z, 0.06, 1.5, 0.06, &"steel_light")
			k.drum(Vector3(x, 0.08, z), 0.08, 0.05, &"rubber", 1, 10)
	for y: float in [0.2, 0.75, 1.15, 1.56]:
		k.b(0, y, 0, 2.16, 0.05, 0.74, &"steel_light", 0.0, true)
	for i in 12:
		k.b(-0.96 + i * 0.17, 0.25, 0, 0.1, 0.44 - 0.03 * (i % 3), 0.6, [&"paint_red", &"paint_ochre", &"paint_blue"][floori(i / 2.0) % 3], 0.0, true)
	_towels(k, -0.94, 0.8, 9)
	_towels(k, -0.94, 1.2, 6)

## Slatted bench with a row of hooks behind it, against a wall or free.
func _hook_bench(p: Vector3, yaw: float, w := 2.4) -> void:
	var k := HallKit.new(self)
	k.at(p, yaw)
	_prop_cols[_cols.size()] = true
	_col_xf(k.xf.translated_local(Vector3(0, 0.95, 0)), Vector3(w, 1.9, 0.6), false)
	k.contact(w + 0.2, 0.9)
	for x: float in [-0.5, 0.5]:
		k.b(x * (w - 0.12), 0, 0, 0.1, 1.9, 0.12, &"trim")
		k.b(x * (w - 0.12), 0, 0, 0.1, 0.42, 0.6, &"trim")
	for z: float in [-0.21, -0.07, 0.07, 0.21]:
		k.b(0, 0.42, z, w, 0.05, 0.11, &"wood", 0.0, true)
	for y: float in [1.5, 1.8]:
		k.b(0, y, 0, w, 0.12, 0.05, &"tiles_teal", 0.0, true)
	for i in 6:
		k.b((i - 2.5) * w / 6.4, 1.54, 0.06, 0.05, 0.05, 0.12, &"pipe_brass", 0.0, true)
	k.b(-0.5, 0.86, 0.09, 0.42, 0.72, 0.05, &"paint_red", 0.0, true)
	k.b(0.42, 1.0, 0.09, 0.36, 0.56, 0.05, &"paint_white", 0.0, true)

func _hall() -> void:
	_columns()
	for sx: float in [-8.0, 8.0]:                              # green socks and ivory collars on the hall columns
		for z: float in [-10.0, -16.0, -22.5]:
			vbox(Vector3(sx, 0.25, z), Vector3(0.68, 1.65, 0.68), &"tiles_teal")
			vbox(Vector3(sx, 1.9, z), Vector3(0.74, 0.12, 0.74), &"slab_pale")
	_broken_floor()
	House.new(self).duck(Vector3(0.0, 0, -14.4), 0.4)
	# Way in: shoe bench with its keys, lockers, towels under the swallow.
	var shoe := _block(Vector3(-4.6, 0, -6.4), Vector3(2.8, 1.15, 1.1))
	for i in 6:
		shoe.b(-1.15 + i * 0.46, 0.2, 0.53, 0.38, 0.34, 0.06, &"cable", 0.0, true)
		shoe.b(-1.15 + i * 0.46, 0.84, 0.56, 0.12, 0.14, 0.05, &"paint_red", 0.0, true)
	shoe.b(0, 0.62, 0.62, 2.6, 0.06, 0.34, &"wood", 0.0, true)
	var chest := _block(Vector3(-4.6, 0, -13.4), Vector3(3.0, 1.2, 1.2), 0.0, &"tiles_teal", &"wood")
	_towels(chest, -1.3, 1.2, 6)
	for i in 3:
		chest.b(-0.95 + i * 0.95, 0.3, 0.6, 0.8, 0.56, 0.05, &"slab_pale", 0.0, true)
	for k_: Array in [[-6.2, -22.8, 2.8, 0.0], [6.2, -21.4, 2.8, 0.0], [-7.4, -28.6, 2.6, 0.0], [-3.4, -33.6, 2.4, 0.0], [3.2, -33.8, 2.4, 0.0], [2.9, -24.6, 2.6, 0.0], [8.0, -31.0, 2.4, PI * 0.5]]:
		var k := _block(Vector3(k_[0], 0, k_[1]), Vector3(k_[2], 1.15, 1.0), k_[3], &"tiles_teal" if int(k_[0]) % 2 else &"slab_pale", &"slab_pale" if int(k_[0]) % 2 else &"wood")
		_towels(k, -k_[2] * 0.36, 1.15, 4 if int(k_[1]) % 2 else 3)
	_till()
	var lock := HallKit.new(self)
	lock.put(&"lockers", Vector3(-9.64, 0, -0.9), PI)
	lock.put(&"lockers", Vector3(-7.3, 0, -0.9), PI)
	lock.put(&"seat", Vector3(-8.4, 0, -3.4), 0.0)
	_bowl(Vector3(-1.6, 4.36, -5.6), 7.0, 2.4, Color("ffe1b4"))
	_paddling(Vector3(-6.6, 0, -41.2))

## Cash desk with two turnstiles across the hall, three metres open beside it. In front of it the shoes of a whole class.
func _till() -> void:
	var desk := _block(Vector3(3.0, 0, -5.9), Vector3(1.5, 1.15, 1.1), 0.0, &"tiles_teal", &"wood")
	desk.b(0.3, 1.15, -0.1, 0.4, 0.26, 0.34, &"paint_red")
	desk.b(0.3, 1.41, -0.2, 0.36, 0.2, 0.06, &"cable")
	desk.b(-0.4, 1.15, 0.2, 0.3, 0.03, 0.22, &"paint_white")
	for x: float in [-0.7, 0.7]:
		desk.b(x, 1.15, -0.5, 0.07, 1.25, 0.07, &"trim")
	desk.b(0, 2.4, -0.1, 1.8, 0.14, 1.2, &"paint_red", 0.0, true)
	desk.b(0, 2.36, -0.1, 1.2, 0.05, 0.16, &"lamp_warm", 0.0, true)
	light(Vector3(3.0, 2.1, -5.2), 4.5, 1.8, Color("ffd9a4"))
	for x: float in [1.75, -2.2]:
		box(Vector3(x, 0, -5.9), Vector3(0.3, 1.02, 1.0), &"tiles_teal")
		vbox(Vector3(x, 1.02, -5.9), Vector3(0.36, 0.06, 1.06), &"slab_pale")
		var hub := Vector3(x - 0.2, 0.9, -5.9)
		vpipe(hub + Vector3(0.1, 0, 0), hub - Vector3(0.06, 0, 0), 0.1, &"pipe_brass", 12)
		for i in 3:
			var a := i * TAU / 3.0 + 0.5
			vbar(hub, hub + Vector3(-0.3, sin(a) * 0.4, cos(a) * 0.4), 0.05, &"steel_light")
	var k := HallKit.new(self)                                    # sandals in pairs, two of them kicked away
	for i in 9:
		var z := -4.9 + 0.06 * ((i * 5) % 3)
		k.at(Vector3(-5.8 + i * 0.36, 0.012, z), 0.5 * ((i * 7) % 5 - 2) * (0.25 if i < 7 else 1.0))
		for x: float in [-0.075, 0.075]:
			k.b(x, 0, 0, 0.1, 0.035, 0.26, &"paint_red" if i % 3 == 0 else (&"paint_blue" if i % 3 == 1 else &"paint_ochre"))
			k.b(x, 0.035, -0.04, 0.1, 0.035, 0.05, &"paint_white")

## Opal bowl on a short stem.
func _bowl(p: Vector3, reach: float, energy: float, color: Color) -> void:
	vcyl(p, 0.05, 0.1, &"pipe_brass", 8)
	vcyl(p - Vector3.UP * 0.24, 0.2, 0.26, &"lamp_warm", 14, Basis.IDENTITY, 0.34)
	light(p - Vector3.UP * 0.6, reach, energy, color)

## Children's pool in the light of the gallery well: round, two steps high, with a red slide.
func _paddling(p: Vector3) -> void:
	var n := 16
	var r := 2.6
	for i in n:
		var a := (i + 0.5) * TAU / n
		var turn := Basis(Vector3.UP, -a)
		boxx(Transform3D(turn, p + Vector3(cos(a) * r, 0.2, sin(a) * r)), Vector3(0.34, 0.4, TAU * r / n + 0.1), &"tiles_teal")
		vboxc(p + Vector3(cos(a) * r, 0.43, sin(a) * r), Vector3(0.46, 0.08, TAU * r / n + 0.16), &"slab_pale" if i % 4 else &"paint_red", turn)
	vcyl(p, r - 0.1, 0.02, &"floor_blue", 24)
	for i in 5:
		var a := i * TAU / 5.0
		vcyl(p + Vector3(cos(a) * 1.3, 0.02, sin(a) * 1.3), 0.26, 0.012, &"paint_white", 12)
	var k := HallKit.new(self)
	k.at(p + Vector3(3.5, 0, 0.4), PI * 0.5)
	for s: float in [-0.36, 0.36]:
		k.bar(Vector3(s, 1.75, 0.2), Vector3(s, 0.36, -2.6), 0.08, &"paint_white", 0.22)
		k.bar(Vector3(s, 0, 1.0), Vector3(s, 2.4, 0.3), 0.08, &"paint_red", 0.08)
		k.bar(Vector3(s, 0, -0.5), Vector3(s, 1.4, -0.5), 0.08, &"paint_red", 0.08)
	k.bar(Vector3(0, 1.68, 0.24), Vector3(0, 0.3, -2.6), 0.66, &"paint_red", 0.05)
	for i in 5:
		k.b(0, 0.3 + i * 0.32, 0.9 - i * 0.095, 0.7, 0.05, 0.16, &"wood", 0.0, true)
	_prop_cols[_cols.size()] = true
	_col_xf(k.xf.translated_local(Vector3(0, 0.95, 0.35)), Vector3(0.9, 1.9, 1.5), false)

func _shop_goods() -> void:
	# Left the attendant's linen room, right the hairdryers; both seen through the old glass.
	for side: float in [-1.0, 1.0]:
		for z: float in [-12.4, -14.9]:
			var shelf := HallKit.new(self)
			shelf.at(Vector3(side * 14.0, 0, z), -side * PI * 0.5)
			_prop_cols[_cols.size()] = true
			_col_xf(shelf.xf.translated_local(Vector3(0, 1.1, 0)), Vector3(2.2, 2.2, 0.6), false)
			for x: float in [-1.06, 1.06]:
				shelf.b(x, 0, 0, 0.08, 2.2, 0.6, &"tiles_teal")
			for y: float in [0.15, 0.75, 1.35, 1.95]:
				shelf.b(0, y, 0, 2.1, 0.06, 0.58, &"wood", 0.0, true)
				if y < 1.9:
					_towels(shelf, -0.9, y + 0.06, 9 if int(y * 10.0) % 2 else 6, 1)
		_hook_bench(Vector3(side * 13.9, 0, -19.4), -side * PI * 0.5)
		_hook_bench(Vector3(side * 13.9, 0, -22.2), -side * PI * 0.5)

# ---- basement -------------------------------------------------------------------------------------------------------
func _plant_room() -> void:
	for p: Vector2 in [Vector2(-9, -7), Vector2(-9, -19), Vector2(-9, -30), Vector2(9, -7), Vector2(9, -19), Vector2(9, -30)]:
		vbox(Vector3(p.x, YB + 0.3, p.y), Vector3(0.88, 1.5, 0.88), &"tiles_teal")
		vbox(Vector3(p.x, YB + 1.8, p.y), Vector3(0.96, 0.14, 0.96), &"slab_pale")
	for s: float in [-1.0, 1.0]:                               # corridor: the same glaze on both of its sides
		for span: Array in [[-7.2, -1.0], [-19.2, -10.8], [-31.2, -22.8]]:
			for face: float in [-0.28, 0.28]:
				vboxc(Vector3(s * 3.25 + face, YB + 1.0, (span[0] + span[1]) * 0.5), Vector3(0.06, 1.9, span[1] - span[0]), &"tiles_teal")
				vboxc(Vector3(s * 3.25 + face, YB + 2.0, (span[0] + span[1]) * 0.5), Vector3(0.1, 0.1, span[1] - span[0]), &"paint_red")
	# West: dressing room. Lockers along the wall, benches with hooks as islands, foot baths at the doors.
	var k := HallKit.new(self)
	for z: float in [-6.0, -8.3, -14.0, -16.3, -22.0, -24.3]:
		k.put(&"lockers", Vector3(-14.1, YB, z), PI * 0.5)
	for p: Vector2 in [Vector2(-11.0, -9.6), Vector2(-6.4, -12.6), Vector2(-11.0, -15.6), Vector2(-10.6, -24.6)]:
		_hook_bench(Vector3(p.x, YB, p.y), 0.0, 2.6)
	var foot := _block(Vector3(-5.4, YB, -18.6), Vector3(2.8, 1.15, 1.1))
	for i in 3:
		foot.b(-0.9 + i * 0.9, 1.05, 0, 0.7, 0.02, 0.6, &"paint_blue", 0.0, true)
		foot.pipe(Vector3(-0.9 + i * 0.9, 1.15, -0.4), Vector3(-0.9 + i * 0.9, 1.45, -0.4), 0.04, &"pipe_brass")
		foot.pipe(Vector3(-0.9 + i * 0.9, 1.45, -0.4), Vector3(-0.9 + i * 0.9, 1.45, -0.1), 0.04, &"pipe_brass")
	_hook_bench(Vector3(-5.8, YB, -26.6), 0.0, 2.6)
	_hook_bench(Vector3(-6.2, YB, -23.6), PI * 0.5, 2.4)
	# East: a row of open showers on the outer wall, drying benches before it.
	for i in 8:
		var z := -11.4 - i * 1.7
		box(Vector3(13.7, YB, z), Vector3(1.5, 2.1, 0.12), &"slab_pale")
		vbox(Vector3(13.7, YB + 2.1, z), Vector3(1.54, 0.08, 0.2), &"tiles_teal")
		if i < 7:
			vpipe(Vector3(14.36, YB + 0.9, z - 0.85), Vector3(14.36, YB + 2.5, z - 0.85), 0.035, &"pipe_brass")
			vpipe(Vector3(14.36, YB + 2.5, z - 0.85), Vector3(13.9, YB + 2.5, z - 0.85), 0.035, &"pipe_brass")
			vcyl(Vector3(13.9, YB + 2.38, z - 0.85), 0.16, 0.1, &"pipe_brass", 12, Basis.IDENTITY, 0.05)
			vcyl(Vector3(14.36, YB + 1.1, z - 0.85), 0.07, 0.16, &"paint_red" if i % 2 else &"paint_blue", 8)
			vbox(Vector3(13.6, YB + 0.007, z - 0.85), Vector3(1.2, 0.012, 1.3), &"floor_blue")
	for p: Vector2 in [Vector2(6.6, -16.6), Vector2(9.6, -23.4)]:
		_hook_bench(Vector3(p.x, YB, p.y), 0.0, 2.6)
	_rack(Vector3(5.8, YB, -26.6), 0.0)
	_hook_bench(Vector3(10.6, YB, -8.2), 0.0, 2.6)
	for p: Vector2 in [Vector2(-9.0, -11.0), Vector2(-9.0, -25.5), Vector2(9.0, -11.8), Vector2(9.0, -26.0)]:
		vbox(Vector3(p.x, -0.6, p.y), Vector3(2.6, 0.1, 0.26), &"trim")
		vbox(Vector3(p.x, -0.63, p.y), Vector3(2.3, 0.04, 0.16), &"lamp_cool")

## Pool, tank and cabins at the way out. The gallery above keeps the well over the children's pool.
func _dispatch() -> void:
	var well := [Vector3(-10.4, YG, -37.4), Vector3(-2.8, YG, -37.4), Vector3(-2.8, YG, -44.75), Vector3(-10.4, YG, -44.75)]
	for i in well.size():
		var a: Vector3 = well[i]
		railing(a, well[(i + 1) % well.size()])
		pillar(a - Vector3.UP * YG, 4.65, 0.38, &"steel")
		vbox(a - Vector3.UP * YG, Vector3(0.5, 1.7, 0.5), &"tiles_teal")
	# Sauna: timber room in the corner of the ground floor.
	wall_x(5.2, -47.5, -38, 0, 4.6, [-45.3, -40.2], &"wood", 0.32, false)
	wall_z(-38, 5.2, 14.5, 0, 4.6, [11.8], &"wood", 0.32, false)
	for i in 3:
		box(Vector3(10.6, 0, -45.2 - i * 0.85), Vector3(6.0, (i + 1) * 0.42, 0.86), &"wood_old")
	var stove := _block(Vector3(12.6, 0, -40.4), Vector3(1.2, 1.1, 1.2), 0.0, &"trim", &"steel")
	for i in 9:
		stove.b(-0.34 + (i % 3) * 0.34, 1.1, -0.34 + floori(i / 3.0) * 0.34, 0.3, 0.16 + 0.05 * (i % 2), 0.28, &"concrete_dark", i * 0.7)
	_pool()
	_boiler(Vector3(-8.4, YB, -39.8), 1.9, 3.7)
	var house := House.new(self)
	house.cabins(Vector3(-13.6, YB, -41.0), PI * 0.5, 5)
	house.cabins(Vector3(9.4, YB, -46.7), 0.0, 5)
	house.duck(Vector3(12.9, YB, -34.6), -0.9)
	_rack(Vector3(-3.0, YB, -37.0), 0.0)
	_hook_bench(Vector3(0.6, YB, -41.2), PI * 0.5, 2.6)
	for p: Array in [[7.5, -34.6, &"lamp_cool", 9.0, 3.0, "d9fffa"], [7.5, -41.0, &"lamp_cool", 9.0, 2.6, "d9fffa"], [-4.6, -40.6, &"lamp_warm", 8.0, 2.4, "ffdba9"], [-10.8, -44.4, &"lamp_warm", 7.0, 2.6, "ffe4bb"]]:
		vbox(Vector3(p[0], -0.62, p[1]), Vector3(2.4, 0.12, 0.3), &"trim")
		vbox(Vector3(p[0], -0.66, p[1]), Vector3(2.1, 0.05, 0.2), p[2])
		light(Vector3(p[0], -1.2, p[1]), p[3], p[4], Color(p[5]))
	light(Vector3(-6.6, 4.0, -41.2), 9.0, 2.2, Color("ffe6c0"))
	light(Vector3(9.4, 3.4, -42.6), 8.0, 2.2, Color("ffb878"))
	slot(Vector3(-12, 0, -40.5), &"flank")
	slot(Vector3(9.4, 0, -41.5), &"ground")
	slot(Vector3(4, YG, -42), &"elevated")
	slot(Vector3(-4.8, YB, -43), &"flank")

## The drained pool stands on the slab: tiled rim 0.45 m high, steps over it on both long sides, lanes and floats lie dry.
func _pool() -> void:
	var c := POOL
	var h := POOL_HALF
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:                             # the long sides leave the steps open
			var l := h.y - 1.6
			box(c + Vector3(s * (h.x + 0.15), 0, z * (1.6 + l * 0.5)), Vector3(0.3, RIM, l), &"tiles_teal")
			vbox(c + Vector3(s * (h.x + 0.15), RIM, z * (1.6 + l * 0.5)), Vector3(0.44, 0.06, l), &"slab_pale")
			vbox(c + Vector3(s * (h.x - 0.02), 0.2, z * (1.6 + l * 0.5)), Vector3(0.02, 0.07, l - 0.3), &"paint_white")
		box(c + Vector3(s * (h.x + 0.15), 0, 0), Vector3(0.3, RIM, 3.2), &"slab_pale")
		stairs(c + Vector3(s * (h.x + 1.2), 0, 0), c + Vector3(s * (h.x + 0.3), RIM, 0), 3.0, &"tiles_teal")
		stairs(c + Vector3(s * (h.x - 0.9), 0, 0), c + Vector3(s * h.x, RIM, 0), 3.0, &"slab_pale")
		box(c + Vector3(0, 0, s * (h.y + 0.15)), Vector3(h.x * 2.0 + 0.6, RIM, 0.3), &"tiles_teal")
		vbox(c + Vector3(0, RIM, s * (h.y + 0.15)), Vector3(h.x * 2.0 + 0.74, 0.06, 0.44), &"slab_pale")
		vbox(c + Vector3(0, 0.2, s * (h.y - 0.02)), Vector3(h.x * 2.0 - 0.3, 0.07, 0.02), &"paint_white")
	var k := HallKit.new(self)
	k.at(c)
	k.b(0, 0.008, 0, h.x * 2.0, 0.012, h.y * 2.0, &"floor_blue")
	for i in 3:
		var x := (i - 1) * 2.1
		k.b(x, 0.02, 0, 0.26, 0.008, h.y * 2.0 - 2.2, &"cable")
		for z: float in [-1.0, 1.0]:
			k.b(x, 0.02, z * (h.y - 1.0), 0.9, 0.008, 0.24, &"cable")
		k.taper(x, 0, h.y + 0.75, 0.75, 0.8, 0.62, 0.62, 0.95, &"slab_pale")
		k.b(x, 0.95, h.y + 0.75, 0.66, 0.05, 0.66, &"paint_red")
		_prop_cols[_cols.size()] = true
		colbox(c + Vector3(x, 0, h.y + 0.75), Vector3(0.75, 1.0, 0.8))
	for i in 2:
		var x := (i - 0.5) * 2.1
		for j in int(h.y * 2.0 / 0.42):
			var z := -h.y + 0.3 + j * 0.42
			var sag := 0.22 * sin(j * 0.5 + i * 2.0)
			k.drum(Vector3(x + sag, 0.11, z), 0.09, 0.28, &"paint_red" if j % 2 else &"paint_white", 1, 8)
	k.cyl(0, 0.02, 2.6, 0.24, 0.03, &"steel", 14)
	for i in 7:
		k.b(-0.15 + i * 0.05, 0.05, 2.6, 0.02, 0.008, 0.34, &"cable")

	# Bent ladders over the rim, the depth in dark figures beside them, blue tiles that get darker toward the deep end.
	for q: Array in [[-1.0, -3.4], [1.0, 3.2], [-1.0, 3.0]]:
		for dz: float in [-0.3, 0.3]:
			var x: float = q[0] * h.x
			var last := Vector3(x + q[0] * 0.75, 0.0, q[1] + dz)
			for v: Vector2 in [Vector2(0.75, 1.0), Vector2(0.45, 1.3), Vector2(-0.05, 1.3), Vector2(-0.25, 1.0), Vector2(-0.25, 0.05)]:
				var next := Vector3(x + q[0] * v.x, v.y, q[1] + dz)
				k.pipe(last, next, 0.035, &"steel_light", 8)
				last = next
		for y: float in [0.16, 0.42]:
			k.b(q[0] * (h.x - 0.25), y, q[1], 0.09, 0.05, 0.62, &"steel_light", 0.0, true)
	for i in 5:
		k.b(0, 0.014, -h.y + (i + 0.5) * h.y * 0.4, h.x * 2.0, 0.004, h.y * 0.4 - 0.02, [&"floor_blue", &"tiles_teal", &"tiles_teal", &"paint_blue", &"paint_blue"][4 - i], 0.0, true)
	light(c + Vector3(0, 1.4, -2.0), 6.5, 1.8, Color("8fe6ff"))

## Enamel boiler of the warm water, sealed flange where a pipe once went in, feeds up into the ceiling.
func _boiler(p: Vector3, r: float, h: float) -> void:
	cover_col(p, Vector3(r * 1.8, h, r * 1.8))
	vcyl(p, r + 0.12, 0.2, &"trim", 22)
	vcyl(p + Vector3.UP * 0.2, r, 1.5, &"tiles_teal", 22)
	vcyl(p + Vector3.UP * 1.7, r, h - 2.0, &"slab_pale", 22)
	vcyl(p + Vector3.UP * (h - 0.3), r, 0.3, &"tiles_teal", 22, Basis.IDENTITY, r * 0.7)
	for y: float in [0.24, 1.66, h - 0.42]:
		vcyl(p + Vector3.UP * y, r + 0.05, 0.1, &"pipe_brass", 22)
	for a: float in [0.6, -0.7]:
		var out := Vector3(cos(a), 0, sin(a))
		vpipe(p + out * (r - 0.05) + Vector3.UP * 1.1, p + out * (r + 0.12) + Vector3.UP * 1.1, 0.24, &"steel_light", 14)
		vpipe(p + out * (r + 0.1) + Vector3.UP * 1.1, p + out * (r + 0.18) + Vector3.UP * 1.1, 0.12, &"pipe_brass", 8)
	for x: float in [-0.7, 0.7]:
		vpipe(p + Vector3(x, h - 0.2, 0), p + Vector3(x, 4.0, 0), 0.14, &"pipe_brass", 10)
	var k := HallKit.new(self)
	k.at(p + Vector3(0, 2.3, r))
	k.drum(Vector3(0, 0, 0.03), 0.36, 0.12, &"pipe_brass", 1, 20)
	k.drum(Vector3(0, 0, 0.06), 0.3, 0.12, &"paint_white", 1, 20)
	k.bar(Vector3(-0.05, -0.05, 0.13), Vector3(0.16, 0.18, 0.13), 0.02, &"paint_red", 0.05)
