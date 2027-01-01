extends "res://game/world/chunks/chunk_atrium.gd"
## Public baths, drained. A lane between the ticket and shoe counters leads straight into the lower corridor.

const Place := preload("res://game/world/chunks/kit_place.gd")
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
	_roof_beams()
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
	_way_down()
	_rest_deck()

## The house has been closed for a while: only the pool, the desk and the way out are lit, the galleries above stay in blue shade.
func light(pos: Vector3, range_: float, energy: float, color := Color(1.0, 0.88, 0.7)) -> void:
	if range_ > 11.5 and energy < 2.8:
		energy *= 0.5
	super.light(pos, range_, energy, color)

# ---- surfaces -------------------------------------------------------------------------------------------------------
## Tiled field with a border. Holes and stairs stay open.
func _tiles(x0: float, x1: float, z0: float, z1: float, y: float, field: StringName, border: StringName) -> void:
	HallKit.inlay(self, x0, x1, z0, z1, y, 0.8, [field, border], true)

func _floors() -> void:
	_tiles(-8.0, 8.0, -10.0, -1.2, 0.0, &"slab_pale", &"tiles_teal")
	_tiles(-8.0, 8.0, -26.8, -10.0, 0.0, &"slab_pale", &"tiles_teal")
	_tiles(-14.4, 14.4, -47.2, -28.0, 0.0, &"slab_pale", &"tiles_teal")
	_tiles(-14.4, -8.8, -28.8, -12.8, YG, &"slab_pale", &"tiles_teal")
	_tiles(8.8, 14.4, -25.6, -11.2, YG, &"slab_pale", &"tiles_teal")
	_tiles(-14.4, 14.4, -47.2, -28.8, YG, &"slab_pale", &"tiles_teal")
	_tiles(-14.4, -3.6, -26.4, -1.6, YB, &"slab_pale", &"tiles_teal")
	_tiles(3.6, 14.0, -31.2, -1.6, YB, &"slab_pale", &"tiles_teal")
	_tiles(-2.8, 2.8, -34.8, -1.2, YB, &"slab_pale", &"tiles_teal")
	_tiles(-13.6, 3.2, -47.2, -35.2, YB, &"slab_pale", &"tiles_teal")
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
			k.b(0, YG + 0.2, 0.03, w, 0.95, 0.06, &"tiles_teal")
	for end: float in [-1.0, 1.0]:                              # the rest deck: the same dado on both end walls
		k.at(Vector3(0, YG, -24.0 + end * 23.5), 0.0 if end < 0.0 else PI)
		for bay: Vector2 in [Vector2(-11.8, 4.6), Vector2(0, 17.0), Vector2(11.8, 4.6)]:
			k.b(bay.x, 0.2, 0.03, bay.y, 0.95, 0.06, &"tiles_teal")
			k.b(bay.x, 1.15, 0.05, bay.y, 0.1, 0.08, &"paint_white", 0.0, true)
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
			if _solid_at(at + Vector3.UP * 0.2):
				vboxc(at, Vector3(2.7, 0.05, 2.5), &"slab_pale")
				vboxc(at + Vector3(0, -0.04, 1.32), Vector3(2.8, 0.1, 0.12), &"tiles_teal")

## A swimmer's lane runs to the descent and continues below. Both stripe ends sit on solid floor.
func _way_down() -> void:
	var fit := Place.new(self)
	for run: Dictionary in stair_runs:
		var lip: Vector3 = run.a
		if lip.y != 0.0 or run.b.y != YB:
			continue
		var board := lip + Vector3(0, 2.55, 0.15)
		fit.way_board(board, 0.0, 2.3, 0.9, [[2.0, &"lamp_cool_dim"]])
		for side: float in [-1.0, 1.0]:
			if lip.x == 0.0:
				# Open skylight here: stand the sign on two tiled piers instead of hanging it in mid-air.
				var post := lip + Vector3(side * 1.98, 0, 0.15)
				box(post, Vector3(0.32, 3.46, 0.38), &"tiles_teal")
				vbox(post + Vector3(0, 2.4, 0), Vector3(0.34, 0.12, 0.4), &"slab_pale")
				vbox(board + Vector3(side * 1.48, 0.36, 0), Vector3(0.7, 0.18, 0.1), &"pipe_brass")
				var landing: Vector3 = run.b
				vbox(Vector3(side * 1.3, 0.008, (lip.z - 1.2) * 0.5), Vector3(0.14, 0.006, -lip.z - 1.2), &"panel_blue")
				vbox(Vector3(side * 1.3, YB + 0.008, (landing.z - 34.8) * 0.5), Vector3(0.14, 0.006, 34.8 + landing.z), &"panel_blue")
			else:
				drop(board + Vector3(side * 1.07, 0.9, 0), 2.0, 0.05, &"steel")
		vbox(lip + Vector3(0, 0.008, 0.085), Vector3(run.width - 0.12, 0.014, 0.17), &"paint_yellow")
	light(Vector3(0, 2.1, -12.1), 6.5, 2.6, Color("c6f4ff"))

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
	# Way in: shoe bench with its keys, lockers.
	var shoe := _block(Vector3(-4.6, 0, -6.4), Vector3(2.8, 1.15, 1.1))
	for i in 6:
		shoe.b(-1.15 + i * 0.46, 0.2, 0.53, 0.38, 0.34, 0.06, &"cable", 0.0, true)
		shoe.b(-1.15 + i * 0.46, 0.84, 0.56, 0.12, 0.14, 0.05, &"paint_red", 0.0, true)
	shoe.b(0, 0.62, 0.62, 2.6, 0.06, 0.34, &"wood", 0.0, true)
	# Changing islands run lengthwise to leave both flanks open.
	for s: float in [-1.0, 1.0]:
		var counter := _block(Vector3(s * 5.8, 0, -16.0), Vector3(3.6, 1.15, 1.0), PI * 0.5)
		_towels(counter, -1.0, 1.15, 3)
	_block(Vector3(-4.4, 0, -32.6), Vector3(2.6, 1.15, 1.0))
	_block(Vector3(4.4, 0, -25.6), Vector3(2.6, 1.15, 1.0))
	_till()
	var lock := HallKit.new(self)
	lock.put(&"lockers", Vector3(-9.64, 0, -0.9), PI)
	lock.put(&"lockers", Vector3(-7.3, 0, -0.9), PI)
	lock.put(&"seat", Vector3(-8.4, 0, -3.4), 0.0)
	_bowl(Vector3(-5.6, 4.5, -5.6), 7.0, 2.4, Color("ffe1b4"))
	# Under the gallery well: benches with hooks, back to back, and the trolley with the towels.
	for z: float in [-39.6, -43.2]:
		_hook_bench(Vector3(-7.6, 0, z), 0.0, 3.0)
	_rack(Vector3(-4.6, 0, -41.4), PI * 0.5)

## Tickets and shoe check share the side bays, leaving the full centre lane open.
func _till() -> void:
	var desk := _block(Vector3(4.6, 0, -6.4), Vector3(2.8, 1.15, 1.1), 0.0, &"tiles_teal", &"wood")
	desk.b(0.3, 1.15, -0.1, 0.4, 0.26, 0.34, &"paint_red")
	desk.b(0.3, 1.41, -0.2, 0.36, 0.2, 0.06, &"cable")
	desk.b(-0.4, 1.15, 0.2, 0.3, 0.03, 0.22, &"paint_white")
	light(Vector3(4.6, 2.1, -5.6), 4.5, 1.8, Color("ffd9a4"))

## Opal bowl on a short stem.
func _bowl(p: Vector3, reach: float, energy: float, color: Color) -> void:
	vcyl(p, 0.05, 0.1, &"pipe_brass", 8)
	vcyl(p - Vector3.UP * 0.24, 0.2, 0.26, &"lamp_warm", 14, Basis.IDENTITY, 0.34)
	light(p - Vector3.UP * 0.6, reach, energy, color)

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

# ---- upper floor ----------------------------------------------------------------------------------------------------
## The rest deck: loungers with their heads to the windows, warm tiled benches in the middle, a tea bar by the well. Lanes of 2.5 m and more all round.
func _rest_deck() -> void:
	wing_lamps(1.5, Color("ffd9a4"))
	for s: float in [-1.0, 1.0]:
		var yaw := 0.0 if s < 0.0 else PI
		for z: float in [-13.75, -16.1, -22.4 if s < 0.0 else -21.4]:
			_loungers(Vector3(s * 13.0, YG, z), yaw)
		for z: float in [-12.3, -25.0]:
			_plants(Vector3(s * 8.7, YG, z), PI * 0.5, 2.8)
	for x: float in [2.4, 4.9, 7.4, 11.2]:
		_loungers(Vector3(x, YG, -46.1), -PI * 0.5)
	_screen(Vector3(9.3, YG, -45.7), PI * 0.5)
	for x: float in [-6.4, 5.4]:
		_warm_bench(Vector3(x, YG, -33.0), 4.0)
	_plants(Vector3(-0.5, YG, -33.0), PI * 0.5, 2.4)
	_rack(Vector3(-13.7, YG, -33.0), PI * 0.5)
	# Tea bar, its back to the well, and three tables.
	var bar := _block(Vector3(0.4, YG, -41.0), Vector3(3.4, 1.15, 0.9), PI * 0.5, &"tiles_teal", &"wood")
	bar.cyl(-1.2, 1.15, 0, 0.19, 0.06, &"trim", 14)
	bar.cyl(-1.2, 1.21, 0, 0.17, 0.4, &"pipe_brass", 14)
	bar.cyl(-1.2, 1.61, 0, 0.17, 0.1, &"pipe_brass", 14, 0.05)
	for i in 8:
		bar.cyl(-0.7 + (i % 4) * 0.15, 1.15, -0.1 + floori(i / 4.0) * 0.18, 0.05, 0.09, &"paint_white" if i % 3 else &"tiles_teal", 8)
	_towels(bar, 0.7, 1.15, 4, 1)
	for p: Vector2 in [Vector2(4.6, -39.6), Vector2(7.6, -39.0), Vector2(10.6, -39.6)]:
		bar.put(&"cafe", Vector3(p.x, YG, p.y), 0.4 * sin(p.x), false)
	light(Vector3(2.6, YG + 2.6, -40.6), 8.5, 2.4, Color("ffdba9"))
	light(Vector3(6.0, YG + 2.8, -45.4), 8.0, 1.6, Color("ffe4bb"))
	light(Vector3(-6.4, YG + 2.8, -32.4), 8.0, 1.8, Color("ffdba9"))
	# Over the entry: benches with hooks along the wall.
	for x: float in [-7.4, -3.6]:
		_hook_bench(Vector3(x, YG, -0.95), PI, 3.0)
	_plants(Vector3(1.0, YG, -1.2), 0.0, 2.8)
	light(Vector3(-4.6, YG + 2.7, -3.2), 8.0, 1.5, Color("ffd9a4"))

## Two loungers with a stool between them, heads at -x. 2.0 x 1.8 m.
func _loungers(p: Vector3, yaw: float) -> void:
	var k := HallKit.new(self)
	k.at(p, yaw)
	_prop_cols[_cols.size()] = true
	_col_xf(k.xf.translated_local(Vector3(0, 0.3, 0)), Vector3(2.0, 0.6, 1.8), false)
	k.contact(2.3, 2.1)
	for s: float in [-1.0, 1.0]:
		var z := s * 0.56
		for q: float in [-0.29, 0.29]:
			k.b(0.1, 0.26, z + q, 1.8, 0.08, 0.06, &"wood_old", 0.0, true)
			for x: float in [-0.7, 0.85]:
				k.b(x, 0, z + q, 0.07, 0.3, 0.07, &"wood_old")
		for i in 9:
			k.b(-0.28 + i * 0.145, 0.33, z, 0.11, 0.035, 0.64, &"wood", 0.0, true)
		k.bar(Vector3(-0.3, 0.34, z), Vector3(-0.96, 0.86, z), 0.6, &"wood", 0.05)       # back rest
		k.bar(Vector3(-0.86, 0.3, z), Vector3(-0.8, 0.72, z), 0.5, &"wood_old", 0.05)
		k.b(0.35, 0.365, z, 1.25, 0.05, 0.58, &"paint_white" if s < 0.0 else &"tiles_teal", 0.0, true)
		k.bar(Vector3(-0.28, 0.39, z), Vector3(-0.92, 0.9, z), 0.56, &"paint_white" if s < 0.0 else &"tiles_teal", 0.05)
	k.drum(Vector3(0.82, 0.48, -0.56), 0.1, 0.5, &"paint_red", 1, 10)
	k.cyl(-0.5, 0, 0, 0.13, 0.4, &"slab_pale", 10, 0.16)
	k.cyl(-0.5, 0.4, 0, 0.05, 0.1, &"paint_white", 8)

## Tiled trough with ferns, hip high.
func _plants(p: Vector3, yaw: float, w: float) -> void:
	var k := _block(p, Vector3(w, 1.0, 0.85), yaw)
	k.b(0, 0.98, 0, w - 0.16, 0.05, 0.69, &"dirt_dark")
	for i in int(w / 0.5):
		k.bush(-w * 0.5 + 0.35 + i * (w - 0.7) / (int(w / 0.5) - 1.0), 0.92, 0.06 * sin(i * 3.0), 0.5 + 0.12 * absf(sin(i * 2.3 + p.x)))

## Heated bench: a tiled heart with a seat on both long sides and a warm glow under them.
func _warm_bench(p: Vector3, w: float) -> void:
	var k := HallKit.new(self)
	k.at(p)
	_prop_cols[_cols.size()] = true
	colbox(p, Vector3(w, 1.15, 1.7))
	k.contact(w + 0.3, 2.0)
	k.b(0, 0, 0, w, 1.05, 0.5, &"tiles_teal")
	k.b(0, 1.05, 0, w + 0.08, 0.1, 0.6, &"slab_pale", 0.0, true)
	for s: float in [-1.0, 1.0]:
		_covers.append(p + Vector3(0, 0, s * 1.65))
		k.b(0, 0, s * 0.5, w - 0.1, 0.42, 0.52, &"slab_pale")
		k.b(0, 0.42, s * 0.54, w, 0.08, 0.66, &"tiles_teal", 0.0, true)
		k.b(0, 0.34, s * 0.775, w - 0.5, 0.05, 0.03, &"lamp_dim", 0.0, true)
		k.b(0, 0.8, s * 0.27, w - 0.2, 0.06, 0.05, &"pipe_brass", 0.0, true)
	_towels(k, -w * 0.5 + 0.3, 1.15, 3, 1)

## Folding screen of four cloth panels in wooden frames.
func _screen(p: Vector3, yaw: float) -> void:
	var k := HallKit.new(self)
	k.at(p, yaw)
	_prop_cols[_cols.size()] = true
	_col_xf(k.xf.translated_local(Vector3(0, 0.88, 0)), Vector3(2.4, 1.76, 0.3), false)
	k.contact(2.6, 0.6)
	for i in 4:
		var x := (i - 1.5) * 0.6
		var turn := 0.35 if i % 2 else -0.35
		k.b(x, 0.12, 0, 0.56, 1.6, 0.03, &"paint_white", turn, true)
		k.b(x, 0.5, 0, 0.57, 0.16, 0.04, &"tiles_teal", turn, true)
		for y: float in [0.08, 1.7]:
			k.b(x, y, 0, 0.62, 0.06, 0.05, &"wood", turn, true)
	for i in 5:
		k.b((i - 2) * 0.6, 0, (0.1 if i % 2 else -0.1), 0.06, 1.78, 0.06, &"wood")

# ---- basement -------------------------------------------------------------------------------------------------------
func _plant_room() -> void:
	for p: Vector2 in [Vector2(-9, -7), Vector2(-9, -19), Vector2(-9, -30), Vector2(9, -7), Vector2(9, -19), Vector2(9, -30)]:
		vbox(Vector3(p.x, YB + 0.3, p.y), Vector3(0.88, 1.5, 0.88), &"tiles_teal")
		vbox(Vector3(p.x, YB + 1.8, p.y), Vector3(0.96, 0.14, 0.96), &"slab_pale")
	for s: float in [-1.0, 1.0]:                               # corridor: the same glaze on both of its sides
		for span: Array in [[-7.2 if s < 0.0 else -9.8, -1.0], [-19.2, -10.8 if s < 0.0 else -13.4], [-31.2, -22.8]]:
			for face: float in [-0.28, 0.28]:
				vboxc(Vector3(s * 3.25 + face, YB + 1.0, (span[0] + span[1]) * 0.5), Vector3(0.06, 1.9, span[1] - span[0]), &"tiles_teal")
				vboxc(Vector3(s * 3.25 + face, YB + 2.0, (span[0] + span[1]) * 0.5), Vector3(0.1, 0.1, span[1] - span[0]), &"paint_red")
	# West: dressing room. Lockers along the wall, benches with hooks as islands, foot baths at the doors.
	var k := HallKit.new(self)
	for z: float in [-6.0, -8.3, -14.0, -16.3, -22.0, -24.3]:
		k.put(&"lockers", Vector3(-14.1, YB, z), PI * 0.5)
	for p: Vector2 in [Vector2(-11.0, -11.0), Vector2(-11.0, -19.2)]:
		_hook_bench(Vector3(p.x, YB, p.y), 0.0, 2.6)
	var foot := _block(Vector3(-5.4, YB, -18.6), Vector3(2.8, 1.15, 1.1))
	for i in 3:
		foot.b(-0.9 + i * 0.9, 1.05, 0, 0.7, 0.02, 0.6, &"paint_blue", 0.0, true)
		foot.pipe(Vector3(-0.9 + i * 0.9, 1.15, -0.4), Vector3(-0.9 + i * 0.9, 1.45, -0.4), 0.04, &"pipe_brass")
		foot.pipe(Vector3(-0.9 + i * 0.9, 1.45, -0.4), Vector3(-0.9 + i * 0.9, 1.45, -0.1), 0.04, &"pipe_brass")
	_hook_bench(Vector3(-5.8, YB, -26.6), 0.0, 2.6)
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
	_hook_bench(Vector3(8.2, YB, -16.6), 0.0, 2.6)
	_rack(Vector3(10.8, YB, -25.4), 0.0)
	for p: Vector2 in [Vector2(-9.0, -11.0), Vector2(-9.0, -25.5), Vector2(9.0, -11.8), Vector2(9.0, -26.0)]:
		vbox(Vector3(p.x, -0.6, p.y), Vector3(2.6, 0.1, 0.26), &"trim")
		vbox(Vector3(p.x, -0.63, p.y), Vector3(2.3, 0.04, 0.16), &"lamp_cool")

## Pool, tank and cabins at the way out. The gallery above keeps its well.
func _dispatch() -> void:
	var well := [Vector3(-10.4, YG, -37.4), Vector3(-2.8, YG, -37.4), Vector3(-2.8, YG, -44.75), Vector3(-10.4, YG, -44.75)]
	for i in well.size():
		var a: Vector3 = well[i]
		railing(a, well[(i + 1) % well.size()])
		pillar(a - Vector3.UP * YG, 4.65, 0.38, &"steel")
		vbox(a - Vector3.UP * YG, Vector3(0.5, 1.7, 0.5), &"tiles_teal")
	_pool()
	_boiler(Vector3(-9.6, YB, -38.8), 1.9, 3.7)
	var house := House.new(self)
	house.cabins(Vector3(-13.6, YB, -41.0), PI * 0.5, 5)
	house.cabins(Vector3(9.4, YB, -46.7), 0.0, 5)
	# A block beside the way from the corridor to the door, three metres stay free on their left.
	_block(Vector3(1.7, YB, -42.4), Vector3(2.4, 1.15, 1.0), PI * 0.5)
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
