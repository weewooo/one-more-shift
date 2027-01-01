extends RefCounted
## Things that fill the Push halls: work places, goods, guard posts, street life, wall and floor detail. Everything is
## drawn into the room's shared mesh (no node, no script, no draw call of its own); a piece has at most one collision box.
## Local frame: the wall is behind the piece (-Z), it faces +Z, x runs along the wall. put() adds the collision box.

## id -> [width, depth, height of the collision box, tags]. Tags: works, goods, office, street, home, camp.
const PIECES := {
	&"bench": [2.6, 0.85, 1.0, "works water freight"], &"rack": [2.7, 0.95, 2.6, "works freight water"],
	&"lockers": [2.1, 0.55, 1.95, "works water freight office"], &"sacks": [1.35, 1.15, 0.95, "freight works water"],
	&"cartons": [1.3, 1.3, 1.55, "freight office street"], &"drums": [1.5, 1.4, 0.95, "works water freight"],
	&"reel": [1.7, 0.95, 1.62, "works water freight street"], &"pipes": [3.4, 1.15, 0.95, "works water"],
	&"timber": [3.0, 1.15, 0.9, "works freight camp"], &"bottles": [1.5, 0.55, 1.6, "works water"],
	&"compressor": [1.6, 0.85, 1.15, "works water street"], &"desk": [1.8, 0.95, 0.95, "office freight works water"],
	&"crates": [2.3, 1.3, 1.3, "freight camp street"], &"skip": [2.8, 1.6, 1.25, "works street freight"],
	&"lathe": [2.7, 1.05, 1.5, "works"], &"drill": [1.0, 0.9, 1.95, "works"],
	&"vending": [2.0, 0.8, 1.95, "office street"], &"tarp": [2.3, 1.5, 1.2, "freight works water street camp"],
	&"generator": [2.6, 1.25, 1.55, "works street camp water"], &"cabinets": [2.4, 0.55, 2.05, "water works"],
	&"filter": [1.5, 1.5, 2.3, "water"], &"sofa": [2.2, 0.95, 0.85, "office"], &"shelf_office": [2.0, 0.42, 2.0, "office"],
	&"stall": [2.6, 1.3, 1.0, "street"], &"cafe": [1.9, 1.6, 0.76, "street"], &"planter": [2.2, 0.8, 0.62, "street office"],
	&"seat": [2.0, 0.65, 0.5, "street office"], &"newsbox": [1.7, 0.55, 1.15, "street"], &"bins": [1.9, 0.8, 1.15, "street"],
	&"bikes": [2.2, 1.3, 0.9, "street"], &"bricks": [1.3, 1.15, 0.95, "street works"], &"mixer": [1.5, 1.1, 1.35, "street works"],
	&"sandbags": [2.6, 0.75, 1.05, "post"], &"barricade": [2.5, 0.6, 1.2, "post"], &"post": [2.8, 1.5, 1.1, "post"],
	&"logs": [3.0, 1.2, 1.1, "camp"], &"tent": [2.6, 2.2, 1.6, "camp"],
	&"control_desk": [2.4, 0.95, 1.3, "water works"], &"cleaning_cart": [1.25, 0.6, 1.1, "office water"],
	&"harvest_crates": [2.3, 1.2, 1.1, "street"], &"luggage": [1.6, 0.8, 1.0, "office"], &"clay_pots": [1.4, 1.0, 0.9, "canyon"],
	&"fuel_cart": [2.6, 1.2, 1.45, "helipad"], &"baggage_trolley": [1.9, 0.95, 1.1, "helipad office"], &"road_works": [2.5, 1.0, 1.05, "roadworks"],
	# Placed by hand only (tag "hand"): they belong to one story in one place.
	&"tool_trolley": [0.9, 0.5, 1.0, "hand"], &"work_lamp": [0.8, 0.8, 1.9, "hand"], &"folding_chairs": [0.7, 0.6, 1.2, "hand"],
	&"station_bench": [2.2, 1.2, 1.05, "hand"], &"lending_desk": [2.8, 1.1, 1.1, "hand"], &"motor_skid": [2.2, 1.2, 1.2, "hand"], &"cable_drum": [1.3, 0.9, 1.3, "hand"],
	&"changing_bench": [2.4, 0.8, 1.3, "hand"], &"bakery_display": [2.4, 1.0, 1.3, "hand"], &"mail_cart": [1.4, 0.8, 1.1, "hand"],
	&"map_table": [1.8, 1.0, 1.1, "hand"], &"bee_hives": [2.0, 0.8, 1.1, "hand"],
}
const BAG := &"sack"
const Props := preload("res://game/world/dress/prop_kit.gd")
var c: ChunkBase
var xf := Transform3D.IDENTITY
var rng := RandomNumberGenerator.new()

func _init(room: ChunkBase) -> void:
	c = room
	rng.seed = hash(String(room.chunk_id)) + 5

func at(p: Vector3, yaw := 0.0) -> RefCounted:
	xf = Transform3D(Basis(Vector3.UP, yaw), p)
	return self

## Draw a piece and give it its one collision box, with cover markers in front, behind and beside it.
func put(id: StringName, p: Vector3, yaw := 0.0, cover := true) -> void:
	at(p, yaw)
	draw(id)
	xf = Transform3D(Basis(Vector3.UP, yaw), p)
	var s: Array = PIECES[id]
	c._prop_cols[c._cols.size()] = true
	c._col_xf(xf.translated_local(Vector3(0, s[2] * 0.5, 0)), Vector3(s[0], s[2], s[1]), false)
	contact(s[0] + 0.3, s[1] + 0.3)
	if cover:
		for q: Vector3 in [Vector3(0, 0, s[1] * 0.5 + 0.8), Vector3(0, 0, -s[1] * 0.5 - 0.8)]:
			c._covers.append(xf * q)

## A piece by its name: built here by a function, or a model of dress/prop_kit.gd with the same name.
func draw(id: StringName) -> void:
	if has_method(id):
		call(id)
	else:
		model(id)

## Modelled prop of dress/prop_kit.gd at (x, y, z) of the current frame.
func model(id: StringName, at_ := Vector3.ZERO, yaw := 0.0, dye := Color.WHITE) -> void:
	Props.add(c, id, xf.translated_local(at_).rotated_local(Vector3.UP, yaw), dye)

## The way through a hall: a pale floor laid from door to door, no lines and no arrows, so that way, cover and exit stand apart in a room
## of one colour. `line` = [x, z] corners. A second piece that joins or leaves the first one takes the next `layer`.
static func way(room: ChunkBase, line: Array, width := 3.0, layer := 0, mat: StringName = &"slab_pale") -> void:
	var pts: Array[Vector2] = []
	for p: Array in line:
		pts.append(Vector2(p[0], -float(p[1])))
	var side: Array[Vector2] = []          # to the right of the way, stretched at the corners
	for i in pts.size():
		var a := (pts[i] - pts[maxi(0, i - 1)]).normalized()
		var b := (pts[mini(pts.size() - 1, i + 1)] - pts[i]).normalized()
		var ahead := (a + b).normalized()
		var out := Vector2(ahead.y, -ahead.x)
		var straight := b if a == Vector2.ZERO else a
		side.append(out / maxf(0.5, out.dot(Vector2(straight.y, -straight.x))))
	var paint := load("res://game/world/chunks/room_paint.gd") as GDScript
	for i in pts.size() - 1:
		paint.poly(room, Vector3.ZERO, Vector3.RIGHT, Vector3.FORWARD, PackedVector2Array([pts[i] - side[i] * width * 0.5, pts[i] + side[i] * width * 0.5,
			pts[i + 1] + side[i + 1] * width * 0.5, pts[i + 1] - side[i + 1] * width * 0.5]), mat, 0.005 + 0.005 * layer)

# ---- strokes --------------------------------------------------------------------------------------------------------
const _Q := [0, 2, 1, 0, 3, 2]

func _faces(e: Dictionary, t: Transform3D, p: PackedVector3Array, under: bool) -> void:
	# p: four corners at the bottom, four at the top, both counter-clockwise from (-x, +z).
	var v: PackedVector3Array = e["v"]
	var n: PackedVector3Array = e["n"]
	var ii: PackedInt32Array = e["i"]
	for k in 8:
		p[k] = t * p[k]
	for f: Array in ([[4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [3, 2, 1, 0]] if under else [[4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]):
		var a := p[f[0]]
		var b0 := p[f[1]]
		var d := p[f[2]]
		var g := p[f[3]]
		var nn := (b0 - a).cross(d - a) + (d - a).cross(g - a)
		if nn.length_squared() < 1e-12:
			continue
		nn = nn.normalized()
		var base := v.size()
		v.append(a); v.append(b0); v.append(d); v.append(g)
		n.append(nn); n.append(nn); n.append(nn); n.append(nn)
		for q: int in _Q:
			ii.append(base + q)
		if e.has("uv"):                # window panes share this surface and carry coordinates
			e["uv"].append_array(PackedVector2Array([Vector2.DOWN, Vector2.ONE, Vector2.RIGHT, Vector2.ZERO]))
	e["v"] = v
	e["n"] = n
	e["i"] = ii

## Box standing on (x, y, z). `under` also draws its underside; whatever starts above the floor of the piece always has one, a player can look
## up under it and it closes the joint to the foot below.
func b(x: float, y: float, z: float, w: float, h: float, d: float, mat: StringName, yaw := 0.0, under := false) -> void:
	var t := xf.translated_local(Vector3(x, y + h * 0.5, z))
	if yaw != 0.0:
		t = t.rotated_local(Vector3.UP, yaw)
	var size := Vector3(w, h, d)
	if t.basis.y.y > 0.99999:
		# Quarter turns become plain boxes, so that they take part in the room's plane layers: nothing in one plane flickers.
		if absf(t.basis.x.x) > 0.99999:
			t.basis = Basis.IDENTITY
		elif absf(t.basis.x.z) > 0.99999:
			size = Vector3(d, h, w)
			t.basis = Basis.IDENTITY
	ChunkBase.append_box(_layered(c, mat), t, size, not under and y < 0.02)

static func _layered(room: ChunkBase, mat: StringName) -> Dictionary:
	var e := room._surf(mat)
	if not e.has("layers") and mat not in ChunkBase.NO_LIFT:
		e["layers"] = room._layers
	return e

## Four-sided prism: w0 x d0 at the bottom, w1 x d1 at the top.
func taper(x: float, y: float, z: float, w0: float, d0: float, w1: float, d1: float, h: float, mat: StringName, yaw := 0.0, under := false, shift := Vector3.ZERO) -> void:
	var t := xf.translated_local(Vector3(x, y, z))
	if yaw != 0.0:
		t = t.rotated_local(Vector3.UP, yaw)
	w0 *= 0.5; d0 *= 0.5; w1 *= 0.5; d1 *= 0.5
	_faces(c._surf(mat), t, PackedVector3Array([
		Vector3(-w0, 0, d0), Vector3(w0, 0, d0), Vector3(w0, 0, -d0), Vector3(-w0, 0, -d0),
		Vector3(-w1, h, d1) + shift, Vector3(w1, h, d1) + shift, Vector3(w1, h, -d1) + shift, Vector3(-w1, h, -d1) + shift]), under or y >= 0.02)

func bar(a: Vector3, e: Vector3, t: float, mat: StringName, t2 := -1.0) -> void:
	c.vbar(xf * a, xf * e, t, mat, t2)

func pipe(a: Vector3, e: Vector3, r: float, mat: StringName, seg := 8) -> void:
	c.vpipe(xf * a, xf * e, r, mat, seg)

func cyl(x: float, y: float, z: float, r: float, h: float, mat: StringName, seg := 10, r_top := -1.0) -> void:
	ChunkBase.append_cyl(c._surf(mat), xf.translated_local(Vector3(x, y + h * 0.5, z)), r, r if r_top < 0.0 else r_top, h, seg)

## Closed drum with its axis along local x (dir 0) or z (dir 1).
func drum(p: Vector3, r: float, l: float, mat: StringName, dir := 0, seg := 12) -> void:
	var turn := Basis(Vector3.BACK, PI * 0.5) if dir == 0 else Basis(Vector3.RIGHT, PI * 0.5)
	ChunkBase.append_cyl(c._surf(mat), xf * Transform3D(turn, p), r, r, l, seg)

## Soft dark contact under a piece.
func contact(w: float, d: float) -> void:
	var o := xf * Vector3(0, 0.012, 0)
	ChunkDress._mask_quad(c, o, xf.basis.x * w * 0.62, xf.basis.z * d * 0.62, &"contact")

func pallet(w: float, d: float, y := 0.0) -> float:
	for z: float in [-d * 0.42, 0.0, d * 0.42]:
		b(0, y, z, w, 0.1, 0.11, &"wood")
	for i in 5:
		b(-w * 0.5 + w * (i + 0.5) / 5.0, y + 0.1, 0, w / 5.0 - 0.05, 0.03, d, &"wood", 0.0, true)
	return y + 0.13

# ---- workshop and store ---------------------------------------------------------------------------------------------
func bench() -> void:
	model(&"workbench")

func rack() -> void:
	for x: float in [-1.3, 0.0, 1.3]:
		for z: float in [-0.42, 0.42]:
			b(x, 0, z, 0.08, 2.62, 0.08, &"paint_blue")
	for level in 3:
		var y := 0.12 + level * 0.86
		for z: float in [-0.42, 0.42]:
			b(0, y, z, 2.6, 0.1, 0.05, &"paint_yellow", 0.0, true)
		b(0, y + 0.06, 0, 2.55, 0.035, 0.8, &"steel", 0.0, true)
		var x := -1.2
		while x < 1.0:
			var w := rng.randf_range(0.36, 0.66)
			var h := rng.randf_range(0.28, 0.62)
			if x + w > 1.24:
				break
			var kind := rng.randi() % 5
			if kind == 0:
				cyl(x + w * 0.5, y + 0.1, rng.randf_range(-0.1, 0.1), 0.2, 0.42, &"drum_poly", 10)
			elif kind < 4:
				var m: StringName = [&"packing_board", &"packing_board", &"paint_green", &"wood"][kind]
				b(x + w * 0.5, y + 0.1, rng.randf_range(-0.08, 0.1), w, h, 0.6, m, rng.randf_range(-0.05, 0.05))
				b(x + w * 0.5, y + 0.1 + h, 0, w * 0.18, 0.006, 0.56, &"panel_sand")
			x += w + rng.randf_range(0.03, 0.22)

func lockers() -> void:
	model(&"lockers_open")

func sacks() -> void:
	model(&"sack_pallet")

func cartons() -> void:
	var y := pallet(1.25, 1.2)
	for layer in 3:
		var h := 0.44
		for i in 2:
			for j in 2:
				if layer == 2 and i == 1 and j == 1:
					continue
				var x := -0.3 + i * 0.6
				var z := -0.29 + j * 0.58
				var turn := 0.06 * sin(i * 5.0 + j * 3.0 + layer * 2.0)
				b(x, y + layer * h, z, 0.575, h - 0.012, 0.555, &"packing_board", turn)
				b(x, y + layer * h + h - 0.012, z, 0.09, 0.004, 0.55, &"panel_sand", turn)
	for x: float in [-0.35, 0.35]:                                       # straps
		b(x, y, 0.585, 0.04, 0.88, 0.012, &"paint_blue")

func drums() -> void:
	var y := pallet(1.45, 1.35)
	for p: Array in [[-0.36, -0.33, &"paint_blue"], [0.34, -0.32, &"paint_blue"], [-0.34, 0.35, &"paint_red"], [0.37, 0.34, &"drum_poly"]]:
		cyl(p[0], y, p[1], 0.29, 0.86, p[2], 14)
		for h: float in [0.02, 0.28, 0.56, 0.83]:
			cyl(p[0], y + h, p[1], 0.305, 0.035, p[2] if h < 0.8 else &"trim", 14)
		cyl(p[0] + 0.14, y + 0.86, p[1] + 0.08, 0.04, 0.03, &"steel_light", 6)

func reel() -> void:
	for z: float in [-0.4, 0.4]:
		drum(Vector3(0, 0.8, z), 0.8, 0.07, &"wood", 1, 20)
		drum(Vector3(0, 0.8, z * 1.1), 0.2, 0.045, &"trim", 1, 10)
		for k in 4:
			var a := k * PI / 4.0
			var d := Vector3(cos(a), sin(a), 0) * 0.72
			bar(Vector3(0, 0.8, z * 1.1) - d, Vector3(0, 0.8, z * 1.1) + d, 0.05, &"wood", 0.03)
	drum(Vector3(0, 0.8, 0), 0.56, 0.72, &"cable", 1, 18)
	for i in 5:
		drum(Vector3(0, 0.8, -0.28 + i * 0.14), 0.585, 0.09, &"rubber", 1, 18)
	pipe(Vector3(0.5, 0.52, 0.2), Vector3(0.95, 0.03, 0.55), 0.035, &"cable", 6)
	pipe(Vector3(0.95, 0.03, 0.55), Vector3(1.5, 0.03, 0.4), 0.035, &"cable", 6)
	for s: float in [-0.62, 0.62]:
		taper(s, 0, 0, 0.3, 1.0, 0.08, 1.0, 0.16, &"wood")

func pipes() -> void:
	for x: float in [-1.15, 1.15]:
		b(x, 0, 0, 0.12, 0.1, 1.15, &"wood")
		for z: float in [-0.54, 0.54]:
			b(x, 0, z, 0.08, 0.95, 0.06, &"trim")
	for row in 3:
		var n := 4 - row
		for i in n:
			var z := (i - (n - 1) * 0.5) * 0.265
			var y := 0.23 + row * 0.23
			var off := 0.09 * sin(i * 4.0 + row * 2.0)
			var m := &"steel_light" if (i + row) % 3 else &"paint_green"
			drum(Vector3(off, y, z), 0.13, 3.25, m, 0, 10)
			for e: float in [-1.0, 1.0]:
				drum(Vector3(off + e * 1.628, y, z), 0.1, 0.008, &"cable", 0, 10)

func timber() -> void:
	for x: float in [-1.0, 1.0]:
		b(x, 0, 0, 0.12, 0.1, 1.1, &"trim")
	for layer in 5:
		for i in 5:
			if layer == 4 and i > 2:
				continue
			b(0.05 * sin(i * 3.7 + layer * 1.9), 0.1 + layer * 0.145 + (0.02 if layer else 0.0), -0.44 + i * 0.22, 2.9 - 0.2 * absf(sin(i + layer * 2.0)), 0.13, 0.2, &"wood", 0.0, true)
	for x: float in [-0.8, 0.9]:
		b(x, 0.1, 0, 0.05, 0.6, 1.12, &"trim")

func bottles() -> void:
	b(0, 0, 0, 1.5, 0.06, 0.52, &"trim")
	for y: float in [0.55, 1.15]:
		b(0, y, -0.22, 1.5, 0.07, 0.05, &"steel", 0.0, true)
		b(0, y, 0.2, 1.5, 0.03, 0.03, &"steel_light", 0.0, true)
		for x: float in [-0.735, 0.735]:                          # frame: posts behind, side rails to the bar in front
			b(x, y, -0.01, 0.03, 0.03, 0.44, &"steel_light", 0.0, true)
	for x: float in [-0.735, 0.735]:
		b(x, 0.05, -0.22, 0.04, 1.2, 0.05, &"steel")
	for i in 5:
		var x := -0.58 + i * 0.29
		var m: StringName = [&"paint_red", &"paint_white", &"paint_blue", &"paint_red", &"paint_green"][i]
		cyl(x, 0.06, 0, 0.125, 1.22, m, 10)
		cyl(x, 1.28, 0, 0.125, 0.13, m, 10, 0.05)
		cyl(x, 1.4, 0, 0.045, 0.14, &"pipe_brass", 6)

func compressor() -> void:
	drum(Vector3(0, 0.52, 0), 0.3, 1.4, &"paint_red", 0, 14)
	for x: float in [-0.72, 0.72]:
		drum(Vector3(x, 0.52, 0), 0.22, 0.12, &"paint_red", 0, 14)
	for x: float in [-0.5, 0.5]:
		drum(Vector3(x, 0.2, 0.34), 0.2, 0.09, &"rubber", 1, 12)
		drum(Vector3(x, 0.2, -0.34), 0.2, 0.09, &"rubber", 1, 12)
		b(x, 0.1, 0, 0.08, 0.2, 0.68, &"trim", 0.0, true)
	b(0, 0.8, 0, 0.95, 0.05, 0.5, &"trim", 0.0, true)
	b(-0.24, 0.85, 0, 0.4, 0.28, 0.36, &"steel")
	drum(Vector3(0.28, 1.02, 0), 0.19, 0.24, &"trim", 1, 12)
	b(0.28, 0.85, 0, 0.26, 0.2, 0.2, &"steel_light")
	bar(Vector3(0.7, 0.58, -0.17), Vector3(0.98, 1.05, -0.25), 0.035, &"trim")
	bar(Vector3(0.7, 0.58, 0.17), Vector3(0.98, 1.05, 0.25), 0.035, &"trim")
	bar(Vector3(0.98, 1.05, -0.27), Vector3(0.98, 1.05, 0.27), 0.04, &"rubber")
	pipe(Vector3(-0.7, 0.3, 0.3), Vector3(-1.05, 0.03, 0.75), 0.025, &"paint_yellow", 6)
	pipe(Vector3(-1.05, 0.03, 0.75), Vector3(-0.2, 0.03, 1.0), 0.025, &"paint_yellow", 6)

func desk() -> void:
	b(0, 0.74, 0, 1.8, 0.05, 0.85, &"wood", 0.0, true)
	b(-0.62, 0, 0, 0.46, 0.74, 0.76, &"steel")
	for y: float in [0.1, 0.32, 0.54]:
		b(-0.62, y, 0.385, 0.4, 0.17, 0.02, &"steel_light")
	b(0.84, 0, 0, 0.06, 0.74, 0.76, &"steel")
	b(0.15, 0.79, -0.2, 0.62, 0.42, 0.08, &"trim", 0.08)
	b(0.153, 0.83, -0.157, 0.54, 0.33, 0.008, &"pane_cool", 0.08)
	b(0.15, 0.79, 0.12, 0.5, 0.025, 0.17, &"trim", 0.08)
	b(-0.55, 0.79, 0.05, 0.32, 0.05, 0.42, &"paint_white", 0.2)
	b(-0.5, 0.84, 0.06, 0.3, 0.03, 0.4, &"panel_sand", -0.1)
	cyl(0.68, 0.79, 0.18, 0.045, 0.1, &"paint_red", 8)
	b(0.2, 0.42, 0.72, 0.46, 0.07, 0.44, &"trim", 0.4, true)              # chair, pushed back
	b(0.29, 0.44, 0.94, 0.44, 0.58, 0.06, &"trim", 0.4, true)
	cyl(0.2, 0.04, 0.72, 0.035, 0.38, &"steel_light", 6)
	cyl(0.2, 0, 0.72, 0.26, 0.05, &"steel", 5)

func crates() -> void:
	_crate(-0.6, 0, 0, 1.05, 0.78, 1.1, 0.04)
	_crate(0.58, 0, 0.03, 1.08, 0.7, 1.05, -0.05)
	_crate(-0.5, 0.78, -0.05, 0.86, 0.52, 0.8, 0.16)
	b(0.5, 0.675, 0.05, 0.62, 0.325, 0.5, &"paint_green", -0.3)
	b(0.5, 0.85, 0.05, 0.64, 0.03, 0.52, &"trim", -0.3)
	b(0.78, 0, 0.78, 0.5, 0.05, 0.7, &"wood", 0.7)                         # lid on the floor

func _crate(x: float, y: float, z: float, w: float, h: float, d: float, turn: float) -> void:
	b(x, y, z, w - 0.05, h - 0.02, d - 0.05, &"wood", turn)
	var o := Basis(Vector3.UP, turn)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var q := o * Vector3(sx * (w * 0.5 - 0.05), 0, sz * (d * 0.5 - 0.05))
			b(x + q.x, y, z + q.z, 0.11, h, 0.11, &"packing_board", turn)
	for sz: float in [-1.0, 1.0]:
		var q := o * Vector3(0, 0, sz * (d * 0.5 - 0.015))
		for yy: float in [0.03, h - 0.13]:
			b(x + q.x, y + yy, z + q.z, w - 0.12, 0.1, 0.03, &"packing_board", turn, true)

func skip() -> void:
	taper(0, 0.12, 0, 2.0, 1.4, 2.75, 1.6, 1.05, &"paint_ochre", 0.0, true)
	b(0, 1.12, 0.79, 2.8, 0.1, 0.07, &"trim", 0.0, true)
	b(0, 1.12, -0.79, 2.8, 0.1, 0.07, &"trim", 0.0, true)
	for x: float in [-1.38, 1.38]:
		b(x, 1.12, 0, 0.07, 0.1, 1.6, &"trim", 0.0, true)
	for x: float in [-0.8, 0.0, 0.8]:
		bar(Vector3(x, 0.16, 0.72), Vector3(x * 1.2, 1.12, 0.82), 0.09, &"paint_ochre")
	for x: float in [-0.7, 0.7]:
		b(x, 0, 0, 0.14, 0.13, 1.35, &"trim")
	taper(0, 1.0, 0, 2.55, 1.4, 1.2, 0.5, 0.36, &"rock_dark", 0.0, false, Vector3(-0.25, 0, 0.1))
	bar(Vector3(-0.6, 0.95, 0.2), Vector3(0.7, 1.72, -0.35), 0.13, &"wood", 0.04)
	bar(Vector3(0.2, 0.95, -0.4), Vector3(1.25, 1.55, 0.3), 0.06, &"steel")
	b(-0.75, 1.12, 0.2, 0.55, 0.3, 0.5, &"packing_board", 0.6)

func lathe() -> void:
	b(-0.95, 0, 0, 0.62, 0.62, 0.72, &"paint_green")
	b(0.95, 0, 0, 0.62, 0.62, 0.72, &"paint_green")
	b(0, 0.62, 0, 2.6, 0.16, 0.6, &"paint_green", 0.0, true)
	for z: float in [-0.16, 0.16]:
		b(0.25, 0.78, z, 1.9, 0.05, 0.09, &"steel_light")
	b(-0.95, 0.78, 0, 0.66, 0.62, 0.66, &"paint_green")
	b(-0.95, 0.85, 0.335, 0.5, 0.42, 0.02, &"trim")
	for x: float in [-1.08, -0.82]:
		drum(Vector3(x, 1.1, 0.36), 0.07, 0.05, &"paint_red" if x < -1.0 else &"steel_light", 1, 10)
	drum(Vector3(-0.5, 1.12, 0), 0.24, 0.24, &"steel_light", 0, 14)
	drum(Vector3(0.1, 1.12, 0), 0.08, 1.0, &"steel_light", 0, 10)
	b(0.2, 0.83, 0.02, 0.36, 0.22, 0.6, &"trim")
	drum(Vector3(0.2, 0.92, 0.38), 0.13, 0.04, &"steel_light", 1, 12)
	b(1.0, 0.83, 0, 0.36, 0.38, 0.34, &"paint_green")
	drum(Vector3(1.25, 1.1, 0), 0.11, 0.05, &"steel_light", 0, 12)
	b(0.1, 0.16, 0.1, 1.3, 0.05, 0.8, &"steel", 0.0, true)                # chip tray with swarf
	taper(0.0, 0.21, 0.1, 0.9, 0.5, 0.3, 0.2, 0.12, &"steel_light")
	bar(Vector3(-0.6, 1.4, -0.28), Vector3(-0.3, 1.85, 0.05), 0.035, &"trim")
	taper(-0.28, 1.76, 0.08, 0.22, 0.2, 0.1, 0.1, 0.12, &"trim", 0.0, true)
	b(-0.28, 1.75, 0.08, 0.15, 0.012, 0.14, &"lamp_warm", 0.0, true)

func drill() -> void:
	b(0, 0, 0, 0.85, 0.12, 0.8, &"trim")
	cyl(0, 0.12, -0.18, 0.1, 1.5, &"steel_light", 10)
	b(0, 0.85, 0.08, 0.56, 0.07, 0.5, &"steel_light", 0.0, true)
	b(0, 1.36, 0.02, 0.36, 0.5, 0.74, &"paint_green", 0.0, true)
	b(0, 1.83, 0.02, 0.4, 0.1, 0.8, &"trim")
	cyl(0, 1.08, 0.24, 0.05, 0.3, &"steel_light", 8, 0.09)
	for k in 3:
		var a := k * TAU / 3.0 + 0.4
		bar(Vector3(0.2, 1.5, 0.12), Vector3(0.24, 1.5 + cos(a) * 0.24, 0.12 + sin(a) * 0.24), 0.028, &"steel_light")
	b(0.02, 0.92, 0.1, 0.22, 0.09, 0.2, &"paint_red", 0.3)

func vending() -> void:
	for i in 2:
		var x := -0.5 + i
		var m := &"paint_red" if i == 0 else &"paint_blue"
		b(x, 0.06, 0, 0.94, 1.88, 0.76, m)
		b(x, 0, 0, 0.86, 0.06, 0.68, &"trim")
		b(x - 0.1, 0.62, 0.382, 0.62, 1.12, 0.012, &"trim")
		for r in 4:
			b(x - 0.1, 0.7 + r * 0.26, 0.392, 0.56, 0.02, 0.012, &"steel_light")
			for k in 4:
				b(x - 0.31 + k * 0.14, 0.72 + r * 0.26, 0.39, 0.08, 0.14, 0.012, [&"lamp_dim", &"paint_white", &"paint_yellow", &"paint_green"][(k + r + i) % 4])
		b(x + 0.33, 1.05, 0.384, 0.16, 0.34, 0.02, &"steel_light")
		b(x - 0.08, 0.2, 0.384, 0.56, 0.24, 0.02, &"cable")
		b(x, 1.78, 0.384, 0.8, 0.12, 0.016, &"lamp_dim")

## Something bulky under a tied-down cover.
func tarp() -> void:
	model(&"cover_machine" if rng.randf() < 0.5 else &"cover_crates")

func generator() -> void:
	b(0, 0.4, 0, 2.3, 0.1, 1.1, &"trim", 0.0, true)
	for z: float in [-0.56, 0.56]:
		drum(Vector3(-0.1, 0.32, z), 0.32, 0.16, &"rubber", 1, 14)
		drum(Vector3(-0.1, 0.32, z * 1.16), 0.17, 0.02, &"steel_light", 1, 10)
	taper(0, 0.5, 0, 2.2, 1.0, 2.1, 0.86, 0.86, &"paint_ochre")
	b(0, 1.36, 0, 2.14, 0.05, 0.92, &"trim")
	for x: float in [-0.75, -0.25]:
		for k in 5:
			b(x, 0.72 + k * 0.1, 0.475 - k * 0.008, 0.4, 0.045, 0.03, &"trim", 0.0, true)
	b(0.6, 0.72, 0.47, 0.7, 0.5, 0.03, &"trim")
	b(0.45, 0.98, 0.492, 0.22, 0.14, 0.02, &"lamp_green")
	for k in 3:
		drum(Vector3(0.7 + k * 0.1, 0.86, 0.495), 0.035, 0.03, &"paint_red", 1, 6)
	cyl(-0.8, 1.41, -0.1, 0.06, 0.35, &"cable", 8)
	bar(Vector3(1.1, 0.45, 0), Vector3(1.75, 0.36, 0), 0.09, &"trim")
	cyl(1.6, 0, 0, 0.04, 0.4, &"steel_light", 6)
	pipe(Vector3(0.9, 0.7, 0.5), Vector3(1.0, 0.03, 0.95), 0.03, &"cable", 6)
	pipe(Vector3(1.0, 0.03, 0.95), Vector3(0.1, 0.03, 1.25), 0.03, &"cable", 6)

## Switch cabinets, one door open on its fuses.
func cabinets() -> void:
	b(0, 0, 0, 2.4, 0.1, 0.5, &"concrete_dark")
	for i in 3:
		var x := -0.8 + i * 0.8
		b(x, 0.1, -0.02, 0.78, 1.9, 0.48, &"steel_light")
		if i == 1:
			b(x, 0.2, 0.222, 0.68, 1.68, 0.01, &"cable")
			for r in 3:
				for k in 4:
					b(x - 0.24 + k * 0.16, 0.55 + r * 0.4, 0.235, 0.1, 0.2, 0.05, &"paint_white" if (k + r) % 3 else &"paint_red", 0.0, true)
			for k in 3:
				bar(Vector3(x - 0.2 + k * 0.2, 0.75, 0.25), Vector3(x - 0.24 + k * 0.17, 1.75, 0.25), 0.018, &"paint_yellow")
			b(x - 0.38, 0.2, 0.54, 0.02, 1.68, 0.64, &"steel_light")
			continue
		b(x, 0.2, 0.225, 0.68, 1.68, 0.02, &"steel")
		b(x + 0.24, 1.0, 0.245, 0.04, 0.16, 0.03, &"trim")
		drum(Vector3(x - 0.14, 1.55, 0.245), 0.085, 0.03, &"paint_white", 1, 12)
		drum(Vector3(x + 0.12, 1.55, 0.245), 0.085, 0.03, &"paint_white", 1, 12)
		b(x, 1.28, 0.238, 0.06, 0.06, 0.02, &"lamp_green" if i == 0 else &"lamp_red")
	b(0, 2.0, 0, 2.44, 0.05, 0.54, &"trim")

func filter() -> void:
	for k in 4:
		var a := k * PI * 0.5 + PI * 0.25
		b(cos(a) * 0.5, 0, sin(a) * 0.5, 0.1, 0.45, 0.1, &"trim")
	cyl(0, 0.3, 0, 0.35, 0.25, &"paint_blue", 14, 0.68)
	cyl(0, 0.55, 0, 0.68, 1.35, &"paint_blue", 16)
	cyl(0, 1.9, 0, 0.68, 0.3, &"paint_blue", 16, 0.3)
	for y: float in [0.6, 1.82]:
		cyl(0, y, 0, 0.72, 0.07, &"trim_light", 16)
	drum(Vector3(0, 1.25, 0.68), 0.24, 0.1, &"trim_light", 1, 12)
	drum(Vector3(0, 1.25, 0.74), 0.17, 0.04, &"steel", 1, 12)
	pipe(Vector3(0, 2.15, 0), Vector3(0, 2.75, 0), 0.11, &"steel_light")
	pipe(Vector3(0, 2.75, 0), Vector3(0, 2.75, -0.9), 0.11, &"steel_light")
	pipe(Vector3(0.62, 0.9, 0.2), Vector3(0.95, 0.9, 0.2), 0.05, &"steel_light")
	drum(Vector3(0.95, 0.9, 0.2), 0.16, 0.04, &"paint_red", 0, 10)

# ---- rooms people use -----------------------------------------------------------------------------------------------
func sofa() -> void:
	b(0, 0.1, 0.03, 2.1, 0.3, 0.82, &"panel_green")
	b(0, 0.1, -0.36, 2.1, 0.74, 0.2, &"panel_green")
	for x: float in [-0.95, 0.95]:
		for z: float in [-0.38, 0.36]:
			b(x, 0, z, 0.08, 0.11, 0.08, &"trim")
	for x: float in [-0.98, 0.98]:
		b(x, 0.1, 0.02, 0.2, 0.52, 0.86, &"panel_green")
	for x: float in [-0.44, 0.44]:
		taper(x, 0.4, 0.08, 0.84, 0.66, 0.78, 0.6, 0.12, &"canvas")
	b(0.1, 0, 0.98, 0.9, 0.05, 0.5, &"trim", 0.12)
	b(0.1, 0.3, 0.98, 1.0, 0.04, 0.55, &"wood", 0.12, true)
	b(0.1, 0.05, 0.98, 0.08, 0.25, 0.4, &"trim", 0.12)
	cyl(0.3, 0.34, 0.95, 0.04, 0.09, &"paint_white", 8)
	b(-0.1, 0.34, 1.0, 0.28, 0.02, 0.2, &"paint_red", 0.5)

func shelf_office() -> void:
	b(0, 0, 0, 2.0, 2.0, 0.03, &"wood")
	for x: float in [-0.98, 0.0, 0.98]:
		b(x, 0, 0.2, 0.05, 2.0, 0.38, &"wood")
	for r in 5:
		var y := 0.06 + r * 0.42
		b(0, y, 0.2, 1.94, 0.035, 0.37, &"wood", 0.0, true)
		if r == 4:
			break
		var x := -0.92
		while x < 0.88:
			var w := rng.randf_range(0.05, 0.1)
			if rng.randf() < 0.8 and absf(x + w * 0.5) > 0.07:
				b(x + w * 0.5, y + 0.035, 0.2, w - 0.008, rng.randf_range(0.24, 0.33), 0.25, [&"paint_red", &"paint_blue", &"paint_green", &"paint_white", &"trim"][rng.randi() % 5])
			x += w

func planter() -> void:
	taper(0, 0, 0, 2.1, 0.7, 2.2, 0.8, 0.55, &"concrete")
	b(0, 0.55, 0.36, 2.24, 0.08, 0.1, &"concrete_dark", 0.0, true)
	b(0, 0.55, -0.36, 2.24, 0.08, 0.1, &"concrete_dark", 0.0, true)
	b(0, 0.5, 0, 2.05, 0.06, 0.64, &"earth_dark")
	for i in 4:
		bush(-0.8 + i * 0.54, 0.56, 0.04 * sin(i * 3.0), 0.42 + 0.12 * absf(sin(i * 2.3)))

## Clump of crossed leaves: silhouette first, two greens.
func bush(x: float, y: float, z: float, s: float) -> void:
	for k in 9:
		var a := k * 2.4 + x * 3.0
		var lean := 0.35 + 0.45 * absf(sin(k * 1.7))
		var dir := Vector3(cos(a), 0, sin(a))
		var tip := Vector3(x, y, z) + dir * s * lean + Vector3.UP * s * (1.35 - lean * 0.8)
		var side := Vector3(-dir.z, 0, dir.x) * s * 0.17
		var root := Vector3(x, y - 0.04, z) + dir * s * 0.1
		var mid := root.lerp(tip, 0.55) + Vector3.UP * s * 0.12
		_leaf(root, mid - side, tip, mid + side, &"pine" if k % 3 else &"moss")

func _leaf(a: Vector3, l: Vector3, t: Vector3, r: Vector3, mat: StringName) -> void:
	var e := c._surf(mat)
	var v: PackedVector3Array = e["v"]
	var n: PackedVector3Array = e["n"]
	var ii: PackedInt32Array = e["i"]
	var nn := (xf.basis * (r - l).cross(t - a)).normalized()
	if nn.y < 0.0:
		nn = -nn
	var base := v.size()
	for p: Vector3 in [a, l, t, r]:
		v.append(xf * p)
		n.append(nn)
	for q: int in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
		ii.append(base + q)
	e["v"] = v
	e["n"] = n
	e["i"] = ii

func seat() -> void:
	for x: float in [-0.8, 0.8]:
		b(x, 0, 0, 0.1, 0.42, 0.5, &"trim")
		b(x, 0.42, -0.24, 0.08, 0.42, 0.06, &"trim")
	for i in 3:
		b(0, 0.42, -0.14 + i * 0.17, 2.0, 0.05, 0.14, &"wood", 0.0, true)
	for i in 2:
		b(0, 0.58 + i * 0.17, -0.22, 2.0, 0.13, 0.05, &"wood", 0.0, true)
	b(0.62, 0.47, 0.05, 0.3, 0.012, 0.22, &"paint_white", 0.4)

# ---- street ---------------------------------------------------------------------------------------------------------
func stall() -> void:
	b(0, 0, 0.1, 2.5, 0.82, 0.9, &"wood")
	b(0, 0.82, 0.12, 2.6, 0.05, 1.05, &"trim")
	for i in 5:
		var x := -1.02 + i * 0.51
		taper(x, 0.87, 0.18, 0.46, 0.72, 0.48, 0.76, 0.13, &"packing_board")
		var m: StringName = [&"paint_red", &"paint_yellow", &"paint_green", &"paint_red", &"panel_sand"][i]
		for k in 9:
			b(x - 0.14 + (k % 3) * 0.14, 0.97, -0.03 + (k / 3) * 0.2, 0.11, 0.08 + 0.03 * ((k * 7 + i) % 3), 0.12, m, k * 0.5)
	for x: float in [-1.25, 1.25]:
		b(x, 0, -0.55, 0.07, 2.45, 0.07, &"trim")
		b(x, 0, 0.75, 0.07, 2.1, 0.07, &"trim")
	awning(2.75, 1.75, 2.45, 2.08, -0.62, 1.0)
	b(-0.2, 0, 0.72, 0.5, 0.3, 0.36, &"packing_board", 0.2)
	b(0.96, 1.35, -0.525, 0.6, 0.4, 0.05, &"trim", 0.0, true)
	b(0.96, 1.39, -0.496, 0.52, 0.32, 0.01, &"paint_white")

## Striped cloth roof falling from (y0, z0) to (y1, z1), with a hem.
func awning(w: float, _depth: float, y0: float, y1: float, z0: float, z1: float, first: StringName = &"paint_red") -> void:
	var n := maxi(3, roundi(w / 0.4))
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * w / n
		var m := first if i % 2 == 0 else &"paint_white"
		bar(Vector3(x, y0, z0), Vector3(x, y1, z1), w / n, m, 0.035)
		b(x, y1 - 0.2, z1, w / n, 0.2, 0.025, m, 0.0, true)

func cafe() -> void:
	cyl(0, 0, 0, 0.24, 0.04, &"trim", 10)
	cyl(0, 0.04, 0, 0.035, 0.68, &"trim", 6)
	cyl(0, 0.72, 0, 0.42, 0.04, &"wood", 14)
	cyl(0.12, 0.76, 0.1, 0.04, 0.09, &"paint_white", 8)
	b(-0.15, 0.76, -0.05, 0.2, 0.012, 0.14, &"paint_red", 0.4)
	for s: Array in [[-0.72, 0.1, 1.5], [0.7, -0.15, -1.4]]:
		var o := Basis(Vector3.UP, s[2])
		b(s[0], 0.42, s[1], 0.4, 0.04, 0.4, &"paint_green", s[2], true)
		var back := o * Vector3(0, 0, -0.18)
		b(s[0] + back.x, 0.44, s[1] + back.z, 0.4, 0.46, 0.04, &"paint_green", s[2], true)
		for q: Vector3 in [Vector3(-0.17, 0, -0.17), Vector3(0.17, 0, -0.17), Vector3(-0.17, 0, 0.17), Vector3(0.17, 0, 0.17)]:
			var w := o * q
			b(s[0] + w.x, 0, s[1] + w.z, 0.035, 0.42, 0.035, &"trim")

func newsbox() -> void:
	for i in 3:
		var x := -0.56 + i * 0.56
		var m: StringName = [&"paint_red", &"paint_yellow", &"paint_blue"][i]
		b(x, 0, 0, 0.1, 0.4, 0.1, &"trim")
		b(x, 0.4, 0, 0.48, 0.66, 0.44, m, 0.0, true)
		taper(x, 1.06, 0, 0.48, 0.44, 0.48, 0.2, 0.12, m, 0.0, false, Vector3(0, 0, -0.1))
		b(x, 0.62, 0.225, 0.36, 0.34, 0.012, &"glass_dark")
		b(x, 0.64, 0.233, 0.24, 0.2, 0.008, &"paint_white")
	b(0, 0, 0, 1.6, 0.05, 0.3, &"concrete_dark")

func bins() -> void:
	for i in 3:
		var x := -0.62 + i * 0.62
		var m: StringName = [&"paint_green", &"trim", &"paint_blue"][i]
		taper(x, 0.08, 0, 0.44, 0.52, 0.55, 0.68, 0.92, m)
		b(x, 1.0, 0.0, 0.58, 0.07, 0.74, m)
		b(x, 0.98, 0.37, 0.4, 0.05, 0.06, &"trim")
		b(x, 0, 0.2, 0.3, 0.09, 0.07, &"trim")                     # front foot, the wheels are at the back
		for s: float in [-0.2, 0.2]:
			drum(Vector3(x + s, 0.1, -0.27), 0.1, 0.05, &"rubber", 0, 8)
	bags(-0.3, 0.72)
	b(0.85, 0, 0.6, 0.6, 0.38, 0.06, &"packing_board", 0.2)

func bags(x: float, z: float) -> void:
	for p: Array in [[0.0, 0.0, 0.32], [0.45, 0.08, 0.26], [0.2, 0.36, 0.24]]:
		cyl(x + p[0], 0, z + p[1], p[2], p[2] * 0.9, &"trim", 7, p[2] * 0.8)
		cyl(x + p[0], p[2] * 0.9, z + p[1], p[2] * 0.8, p[2] * 0.5, &"trim", 7, 0.05)

func bikes() -> void:
	for x: float in [-0.7, 0.0, 0.7]:
		bar(Vector3(x, 0, -0.45), Vector3(x, 0.72, -0.45), 0.045, &"steel_light")
	bar(Vector3(-0.72, 0.72, -0.45), Vector3(0.72, 0.72, -0.45), 0.045, &"steel_light")
	for i in 2:
		var x := -0.42 + i * 0.75
		var m := &"paint_red" if i == 0 else &"paint_blue"
		for z: float in [-0.5, 0.52]:
			for k in 10:
				var a := k * TAU / 10.0
				var e := (k + 1) * TAU / 10.0
				bar(Vector3(x, 0.33 + sin(a) * 0.31, z + cos(a) * 0.31), Vector3(x, 0.33 + sin(e) * 0.31, z + cos(e) * 0.31), 0.035, &"rubber")
		bar(Vector3(x, 0.33, 0.52), Vector3(x, 0.93, 0.275), 0.035, m)
		bar(Vector3(x, 0.72, 0.32), Vector3(x, 0.3, -0.02), 0.04, m)
		bar(Vector3(x, 0.72, 0.32), Vector3(x, 0.74, -0.16), 0.035, m)
		bar(Vector3(x, 0.3, -0.02), Vector3(x, 0.86, -0.2), 0.035, m)
		bar(Vector3(x, 0.33, -0.5), Vector3(x, 0.74, -0.16), 0.028, m)
		bar(Vector3(x, 0.33, -0.5), Vector3(x, 0.3, -0.02), 0.028, m)
		b(x, 0.86, -0.22, 0.13, 0.05, 0.26, &"trim", 0.0, true)
		bar(Vector3(x - 0.24, 0.92, 0.28), Vector3(x + 0.24, 0.92, 0.28), 0.03, &"trim")

func bricks() -> void:
	var y := pallet(1.25, 1.1)
	for layer in 6:
		for i in 4:
			if layer == 5 and i > 1:
				continue
			b(-0.44 + i * 0.29, y + layer * 0.13, 0, 0.275, 0.12, 1.0 if layer < 5 else 0.55, &"brick" if (i + layer) % 3 else &"brick_dark")
	for k in 4:
		b(0.6 + 0.16 * (k % 2), 0, 0.62 + k * 0.1, 0.22, 0.09, 0.11, &"brick", k * 1.1)

func mixer() -> void:
	for z: float in [-0.4, 0.4]:
		bar(Vector3(-0.5, 0.02, z), Vector3(0.05, 0.85, z), 0.06, &"paint_ochre")
		bar(Vector3(0.6, 0.02, z), Vector3(0.05, 0.85, z), 0.06, &"paint_ochre")
	drum(Vector3(0.6, 0.2, 0), 0.2, 0.9, &"rubber", 1, 10)
	var turn := Basis(Vector3.BACK, 0.65)
	ChunkBase.append_cyl(c._surf(&"paint_ochre"), xf * Transform3D(turn, Vector3(0.02, 0.85, 0)), 0.28, 0.46, 0.4, 14)
	ChunkBase.append_cyl(c._surf(&"paint_ochre"), xf * Transform3D(turn, Vector3(0.02, 0.85, 0) + turn * Vector3(0, 0.36, 0)), 0.46, 0.26, 0.34, 14)
	b(0.45, 0.55, 0, 0.36, 0.34, 0.4, &"trim", 0.0, true)
	taper(-0.85, 0, 0.35, 0.8, 0.6, 0.15, 0.1, 0.22, &"earth")
	bar(Vector3(-0.8, 0.1, 0.35), Vector3(-0.55, 1.15, -0.25), 0.035, &"wood")

# ---- guard posts ----------------------------------------------------------------------------------------------------
func sandbags() -> void:
	model(&"sandbags_long", Vector3.ZERO, PI if rng.randf() < 0.5 else 0.0)

func barricade() -> void:
	for x: float in [-0.95, 0.0, 0.95]:
		bar(Vector3(x, 0.02, 0.28), Vector3(x + 0.03, 1.2, -0.05), 0.09, &"wood")
		bar(Vector3(x, 0.02, -0.3), Vector3(x, 0.85, -0.02), 0.08, &"wood")
	for i in 4:
		var y := 0.18 + i * 0.27
		var z := 0.29 - i * 0.075
		bar(Vector3(-1.22 - 0.06 * sin(i * 3.0), y + 0.05 * sin(i * 5.0), z), Vector3(1.2 + 0.08 * cos(i * 4.0), y - 0.06 * sin(i * 5.0), z), 0.035, &"wood" if i != 2 else &"packing_board", 0.2)
	b(0.35, 0.25, 0.3, 0.75, 0.6, 0.03, &"corrugated_rust", 0.0, true)
	b(-0.75, 0.42, 0.262, 0.6, 0.12, 0.05, &"paint_red", 0.0, true)

## Sandbag corner with an ammunition crate, a lamp and a radio on it.
func post() -> void:
	var home := xf
	xf = home.translated_local(Vector3(0, 0, 0.35))
	sandbags()
	xf = home
	model(&"sandbags_short", Vector3(-1.02, 0, -0.3), PI * 0.5)
	xf = home
	b(0.55, 0, -0.4, 0.95, 0.45, 0.5, &"paint_green", 0.08)
	b(0.55, 0.45, -0.4, 0.98, 0.04, 0.53, &"trim", 0.08)
	b(0.4, 0.49, -0.42, 0.34, 0.2, 0.14, &"trim", 0.2)
	bar(Vector3(0.52, 0.69, -0.45), Vector3(0.55, 1.15, -0.48), 0.015, &"steel_light")
	cyl(0.85, 0.49, -0.36, 0.07, 0.2, &"lamp_warm", 8)
	cyl(0.85, 0.69, -0.36, 0.09, 0.03, &"trim", 8)
	for k in 5:
		drum(Vector3(-0.35 + 0.13 * k, 0.025, -0.5 - 0.09 * sin(k * 2.0)), 0.018, 0.07, &"pipe_brass", k % 2, 6)

## Transport helicopter on its skids, nose to +Z, about 11 m with the tail. The caller adds the collision.
func helicopter(paint: StringName) -> void:
	taper(0, 0.75, 0.2, 1.7, 4.2, 2.3, 4.6, 0.75, paint, 0.0, true)
	taper(0, 1.5, 0.0, 2.3, 4.2, 1.7, 3.6, 1.15, paint)
	taper(0, 0.9, 2.75, 1.7, 1.0, 2.1, 0.5, 0.65, paint, 0.0, true, Vector3(0, 0, -0.1))
	taper(0, 1.55, 2.55, 2.12, 1.0, 1.5, 0.1, 1.0, &"glass_dark", 0.0, false, Vector3(0, 0, -0.75))
	bar(Vector3(0, 1.55, 3.06), Vector3(0, 2.55, 1.86), 0.09, paint)
	taper(0, 2.65, -0.5, 1.3, 2.9, 0.8, 2.0, 0.62, &"trim")
	for s: float in [-1.0, 1.0]:
		drum(Vector3(s * 0.62, 2.95, -1.75), 0.22, 0.7, &"steel", 1, 10)
		b(s * 1.09, 1.1, 0.3, 0.06, 1.35, 1.7, &"cable", 0.0, true)                 # open cargo door
		b(s * 1.12, 1.05, -1.3, 0.07, 1.4, 1.5, paint, 0.0, true)
		b(s * 1.17, 1.6, -1.3, 0.03, 0.5, 0.8, &"glass_dark", 0.0, true)
		pipe(Vector3(s * 1.05, 0.08, 2.5), Vector3(s * 1.05, 0.08, -2.1), 0.075, &"trim", 8)
		pipe(Vector3(s * 1.05, 0.08, 2.5), Vector3(s * 1.05, 0.38, 3.0), 0.075, &"trim", 8)
		for z: float in [1.5, -1.2]:
			pipe(Vector3(s * 1.05, 0.08, z), Vector3(s * 0.6, 0.85, z), 0.06, &"trim", 6)
	taper(0, 1.72, -5.0, 0.34, 6.4, 0.3, 6.4, 0.42, paint, 0.0, true)
	taper(0, 1.55, -2.5, 1.5, 1.6, 0.5, 1.6, 1.0, paint, 0.0, true)
	taper(0, 1.9, -7.9, 0.16, 1.1, 0.12, 0.6, 1.9, &"paint_red", 0.0, true, Vector3(0, 0, -0.65))
	b(0, 1.95, -7.0, 2.3, 0.07, 0.6, paint, 0.0, true)
	for k in 4:
		var a := k * PI * 0.25
		bar(Vector3(0.16, 3.2 - cos(a) * 0.8, -8.4 - sin(a) * 0.8), Vector3(0.16, 3.2 + cos(a) * 0.8, -8.4 + sin(a) * 0.8), 0.05, &"trim", 0.13)
	cyl(0, 3.25, -0.4, 0.13, 0.55, &"steel", 8)
	cyl(0, 3.72, -0.4, 0.34, 0.14, &"trim", 10)
	for k in 4:
		var a := k * PI * 0.5 + 0.42
		var tip := Vector3(cos(a) * 5.4, 3.55, -0.4 + sin(a) * 5.4)
		bar(Vector3(cos(a) * 0.3, 3.79, -0.4 + sin(a) * 0.3), tip, 0.32, &"trim", 0.05)
	b(0, 1.25, 3.35, 0.5, 0.18, 0.1, &"lamp_dim", 0.0, true)

# ---- woods ----------------------------------------------------------------------------------------------------------
func logs() -> void:
	for row in 3:
		var n := 3 - row
		for i in n:
			var z := (i - (n - 1) * 0.5) * 0.4
			drum(Vector3(0.06 * sin(row + i * 2.0), 0.2 + row * 0.34, z), 0.2, 2.9, &"log", 0, 9)
			for e: float in [-1.0, 1.0]:
				drum(Vector3(0.06 * sin(row + i * 2.0) + e * 1.455, 0.2 + row * 0.34, z), 0.165, 0.01, &"wood", 0, 9)
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.62, 0.62]:
			bar(Vector3(x, 0, z), Vector3(x, 0.85, z * 1.08), 0.07, &"wood")

func tent() -> void:
	bar(Vector3(0, 1.62, -1.06), Vector3(0, 1.62, 1.06), 0.05, &"wood")
	var e := c._surf(&"canvas")
	for s: float in [-1.0, 1.0]:
		var p := PackedVector3Array([Vector3(s * 1.28, 0.0, 1.05), Vector3(s * 1.28, 0.0, -1.05), Vector3(s * 1.2, 0.02, -1.05), Vector3(s * 1.2, 0.02, 1.05),
			Vector3(s * 0.03, 1.64, 1.05), Vector3(s * 0.03, 1.64, -1.05), Vector3(0, 1.58, -1.05), Vector3(0, 1.58, 1.05)])
		if s < 0.0:
			p = PackedVector3Array([p[1], p[0], p[3], p[2], p[5], p[4], p[7], p[6]])
		_faces(e, xf, p, true)
		bar(Vector3(s * 0.55, 0, 1.06), Vector3(0, 1.75, 1.0), 0.05, &"wood")
		bar(Vector3(s * 0.55, 0, -1.06), Vector3(0, 1.75, -1.0), 0.05, &"wood")
		bar(Vector3(s * 1.25, 0.05, 1.0), Vector3(s * 1.75, 0.0, 1.5), 0.02, &"panel_sand")
	b(-0.5, 0, 0, 0.7, 0.14, 1.9, &"canvas")
	taper(-0.5, 0.14, -0.7, 0.6, 0.35, 0.45, 0.22, 0.1, BAG)
	b(0.55, 0, -0.5, 0.5, 0.35, 0.4, &"paint_green", 0.1)

func campfire() -> void:
	for k in 9:
		var a := k * TAU / 9.0
		cyl(cos(a) * 0.55, 0, sin(a) * 0.55, 0.17, 0.18, &"rock", 6, 0.1)
	for k in 5:
		var a := k * TAU / 5.0
		bar(Vector3(cos(a) * 0.42, 0.05, sin(a) * 0.42), Vector3(-cos(a) * 0.05, 0.42, -sin(a) * 0.05), 0.09, &"earth_dark")
	cyl(0, 0.02, 0, 0.36, 0.08, &"cable", 8)
	for k in 5:
		var a := k * 1.26
		taper(cos(a) * 0.13, 0.1, sin(a) * 0.13, 0.17, 0.17, 0.01, 0.01, 0.35 + 0.18 * (k % 3), &"lamp_warm" if k % 2 else &"lamp_red", a)

# ---- walls ----------------------------------------------------------------------------------------------------------
## No collision, flat against the wall, sits at its own height above the floor point.
const WALLS := {&"board": 1.5, &"hose": 0.9, &"breaker": 0.9, &"clock": 0.6, &"warnings": 1.2, &"coil": 0.8, &"pipework": 1.4, &"vent": 1.1, &"poster": 1.0, &"first_aid": 0.8, &"shelf_wall": 1.7,
	&"fire_station": 1.3, &"wall_pipes": 3.2, &"wall_cables": 3.6, &"wall_vent": 1.9, &"wall_tools": 2.4,
	&"cleaning_corner": 0.9, &"shelf_glasses": 1.4, &"kite_rack": 1.8, &"lamp_rack": 1.6}
## Where a wall piece belongs. Pieces without an entry hang anywhere indoors.
const WALL_TAGS := {&"kite_rack": "hand", &"lamp_rack": "hand", &"cleaning_corner": "works water office", &"shelf_glasses": "water", &"wall_tools": "works camp quarry", &"wall_pipes": "works water freight", &"wall_cables": "works water freight",
	&"wall_vent": "works water freight", &"pipework": "works water freight", &"coil": "works water freight", &"breaker": "works water freight",
	&"shelf_wall": "works freight office", &"warnings": "works water freight"}
## On walls of 7 m and more, above everything else: [width, height of its middle above the floor, how far it is lifted].
const HIGH := {&"wall_duct": [4.4, 5.2, 0.0], &"wall_vent": [1.9, 5.2, 2.25]}

## What a wall piece hangs on: [lowest, highest point of the piece, [rails]]. A rail is [x, from, to, width, how far it reaches into the
## piece]; it leads back into the wall, so nothing floats in front of it where dado or cap rail keep the piece off the bare wall.
## Every part of a piece that touches the wall by itself needs its own rail (a bottle on its saddle, a pipe end, a hook).
const MOUNT := {&"board": [1.32, 2.12, [[-0.6, 1.32, 2.12], [0.6, 1.32, 2.12]]], &"hose": [0.95, 1.55, [[-0.28, 0.95, 1.55], [0.28, 0.95, 1.55]]],
	&"breaker": [1.15, 1.9, [[-0.2, 1.15, 1.9], [0.2, 1.15, 1.9]]], &"clock": [2.52, 2.68, [[-0.1, 2.52, 2.68], [0.1, 2.52, 2.68]]],
	&"warnings": [1.5, 1.9, [[-0.34, 1.5, 1.9], [0.34, 1.5, 1.9]]], &"coil": [1.68, 1.8, [[0.0, 1.68, 1.8]]], &"vent": [2.12, 2.68, [[-0.4, 2.12, 2.68], [0.4, 2.12, 2.68]]],
	&"poster": [1.28, 2.28, [[-0.3, 1.28, 2.28], [0.3, 1.28, 2.28]]], &"first_aid": [1.3, 1.72, [[-0.16, 1.3, 1.72], [0.16, 1.3, 1.72]]],
	&"shelf_wall": [1.3, 1.56, [[-0.6, 1.3, 1.56], [0.6, 1.3, 1.56]]],
	&"pipework": [0.45, 3.2, [[-0.45, 0.48, 3.18], [0.0, 0.48, 3.18], [0.45, 0.48, 3.18]]],
	&"fire_station": [0.5, 2.0, [[-0.55, 1.12, 1.82], [0.0, 1.12, 1.82], [-0.364, 1.87, 1.98], [-0.048, 1.87, 1.98], [0.253, 0.5, 0.6], [0.474, 0.54, 0.64],
		[0.425, 1.33, 1.46], [0.425, 1.65, 2.0]]],
	&"wall_pipes": [0.6, 3.58, [[-0.945, 0.59, 0.7, 0.8], [-0.945, 2.17, 2.28, 0.8], [-1.5, 1.86, 2.01, 0.14], [1.19, 1.86, 2.01, 0.14], [0.395, 2.56, 2.9],
		[-1.235, 3.32, 3.55, 0.22], [1.435, 2.61, 2.85, 0.22]]],
	&"wall_cables": [1.92, 3.48, [[-1.5, 2.98, 3.48], [0.29, 2.98, 3.48], [1.5, 2.98, 3.48], [-1.74, 3.02, 3.27], [1.74, 3.02, 3.48], [-1.2, 1.95, 2.6], [-0.78, 1.95, 2.6], [-0.13, 2.15, 2.47]]],
	&"wall_vent": [2.31, 3.49, [[-0.55, 2.325, 3.475], [0.2, 2.325, 3.475], [0.795, 2.61, 2.87, 0.18], [-0.185, 3.655, 3.695, 1.4]]],
	&"wall_tools": [1.15, 1.86, [[-1.09, 1.74, 1.83, 0.11], [-0.074, 1.74, 1.83, 0.11], [0.937, 1.74, 1.83, 0.11], [1.023, 1.17, 1.52, 0.045]]],
	&"wall_duct": [4.92, 6.0, [[-1.6, 5.89, 5.99, 0.12], [-0.51, 5.89, 5.99, 0.12], [1.61, 5.89, 5.99, 0.12], [-1.963, 4.97, 5.74, 0.38], [1.875, 5.1, 5.49, 0.4]]],
	&"shelf_glasses": [1.22, 1.82, [[-0.449, 1.22, 1.82, 0.05], [0.449, 1.22, 1.82, 0.05]]],
	&"lamp_rack": [0.65, 2.15, [[-0.699, 0.65, 2.15, 0.1], [0.699, 0.65, 2.15, 0.1]]], &"cleaning_corner": [0.0, 1.3, [[-0.169, 1.23, 1.31, 0.05]]], &"kite_rack": [0.0, 1.8, []]}

func mount(id: StringName) -> void:
	for r: Array in MOUNT[id][2]:
		var into: float = r[4] if r.size() > 4 else 0.012
		b(r[0], r[1], (into - 0.2) * 0.5, r[3] if r.size() > 3 else 0.07, r[2] - r[1], 0.2 + into, &"trim", 0.0, true)

## A wall piece placed by hand: `p` = floor point on the bare wall face, `gap` = how far dado or rail stand out of it.
func hang(id: StringName, p: Vector3, yaw: float, gap := 0.125) -> void:
	at(p + Vector3(sin(yaw), 0, cos(yaw)) * gap, yaw)
	mount(id)
	draw(id)

func board() -> void:
	b(0, 1.25, 0.03, 1.5, 0.95, 0.05, &"wood", 0.0, true)
	b(0, 1.3, 0.055, 1.4, 0.85, 0.01, &"panel_sand")
	for k in 8:
		b(-0.52 + (k % 4) * 0.35, 1.38 + (k / 4) * 0.4 + 0.03 * sin(k * 5.0), 0.066, 0.22, 0.3 - 0.06 * (k % 3), 0.006, [&"paint_white", &"paint_white", &"paint_yellow", &"paint_blue"][k % 4], 0.0, true)

func hose() -> void:
	b(0, 0.85, 0.1, 0.78, 0.78, 0.18, &"paint_red", 0.0, true)
	drum(Vector3(0, 1.24, 0.2), 0.32, 0.05, &"trim", 1, 16)
	drum(Vector3(0, 1.24, 0.23), 0.25, 0.05, &"paint_white", 1, 16)
	drum(Vector3(0, 1.24, 0.26), 0.09, 0.04, &"paint_red", 1, 10)

func breaker() -> void:
	b(0, 1.1, 0.09, 0.62, 0.85, 0.18, &"steel_light", 0.0, true)
	b(-0.02, 1.16, 0.185, 0.52, 0.72, 0.012, &"steel")
	b(0.2, 1.45, 0.2, 0.04, 0.14, 0.03, &"trim")
	taper(-0.05, 1.42, 0.193, 0.22, 0.004, 0.02, 0.004, 0.2, &"paint_yellow")
	for x: float in [-0.18, 0.0, 0.18]:
		pipe(Vector3(x, 1.95, 0.07), Vector3(x, 3.1, 0.07), 0.028, &"steel_light", 6)

func clock() -> void:
	drum(Vector3(0, 2.6, 0.05), 0.32, 0.08, &"trim", 1, 18)
	drum(Vector3(0, 2.6, 0.08), 0.27, 0.05, &"paint_white", 1, 18)
	bar(Vector3(0, 2.6, 0.11), Vector3(0.12, 2.7, 0.11), 0.025, &"trim")
	bar(Vector3(0, 2.6, 0.112), Vector3(-0.05, 2.8, 0.112), 0.02, &"trim")

func warnings() -> void:
	b(-0.32, 1.45, 0.02, 0.5, 0.5, 0.025, &"paint_yellow", 0.0, true)
	taper(-0.32, 1.53, 0.036, 0.34, 0.004, 0.02, 0.004, 0.3, &"trim")
	b(0.3, 1.45, 0.02, 0.5, 0.5, 0.025, &"paint_blue", 0.0, true)
	drum(Vector3(0.3, 1.72, 0.036), 0.15, 0.008, &"paint_white", 1, 14)

func coil() -> void:
	bar(Vector3(0, 1.75, 0), Vector3(0, 1.75, 0.2), 0.05, &"steel")
	for r: float in [0.24, 0.29, 0.34]:
		for k in 12:
			var a := k * TAU / 12.0
			var e := (k + 1) * TAU / 12.0
			bar(Vector3(sin(a) * r * 0.85, 1.42 + cos(a) * r, 0.09), Vector3(sin(e) * r * 0.85, 1.42 + cos(e) * r, 0.09), 0.045, &"paint_yellow" if r > 0.3 else &"cable")

func pipework() -> void:
	for i in 3:
		var x := -0.45 + i * 0.45
		pipe(Vector3(x, 0.0, 0.14), Vector3(x, 3.6, 0.14), 0.075 - 0.015 * i, &"steel_light" if i != 1 else &"paint_red", 10)
		for y: float in [0.5, 1.9, 3.1]:
			b(x, y, 0.1, 0.22, 0.06, 0.2, &"trim", 0.0, true)
	drum(Vector3(0, 1.25, 0.28), 0.17, 0.035, &"paint_yellow", 1, 12)
	pipe(Vector3(0, 1.25, 0.14), Vector3(0, 1.25, 0.27), 0.025, &"steel", 6)

func vent() -> void:
	b(0, 2.05, 0.05, 1.05, 0.7, 0.09, &"trim", 0.0, true)
	for k in 6:
		b(0, 2.1 + k * 0.1, 0.105, 0.92, 0.05, 0.03, &"steel_light", 0.0, true)

func poster() -> void:
	b(0, 1.2, 0.012, 0.84, 1.15, 0.012, &"paint_white", 0.0, true)
	b(0, 1.52, 0.02, 0.74, 0.72, 0.008, &"paint_blue" if rng.randf() < 0.5 else &"paint_red", 0.0, true)
	taper(0, 1.56, 0.026, 0.5, 0.006, 0.06, 0.006, 0.45, &"paint_yellow")
	b(0, 1.28, 0.02, 0.6, 0.06, 0.008, &"trim", 0.0, true)
	b(-0.08, 1.38, 0.02, 0.44, 0.05, 0.008, &"trim", 0.0, true)

func first_aid() -> void:
	b(0, 1.25, 0.08, 0.52, 0.52, 0.16, &"paint_white", 0.0, true)
	b(0, 1.36, 0.165, 0.3, 0.09, 0.012, &"paint_red", 0.0, true)
	b(0, 1.26, 0.163, 0.09, 0.3, 0.012, &"paint_red", 0.0, true)

func shelf_wall() -> void:
	b(0, 1.55, 0.16, 1.6, 0.05, 0.32, &"wood", 0.0, true)
	for x: float in [-0.6, 0.6]:
		bar(Vector3(x, 1.3, 0.02), Vector3(x, 1.54, 0.28), 0.035, &"trim")
	for k in 7:
		var x := -0.68 + k * 0.22
		if k % 3 == 2:
			cyl(x, 1.6, 0.16, 0.075, 0.2, &"paint_red" if k < 4 else &"paint_green", 8)
		else:
			b(x, 1.6, 0.16, 0.17, 0.14 + 0.08 * (k % 2), 0.22, &"packing_board" if k % 2 else &"paint_blue", 0.1 * sin(k * 3.0))

# ---- floors ---------------------------------------------------------------------------------------------------------
## No collision, ankle-high at most.
const FLOORS := {&"cable_run": 2.6, &"rubble": 1.4, &"flat_boxes": 1.4, &"papers": 1.6,
	&"floor_drain": 2.0, &"floor_hatch": 1.3, &"floor_hose": 1.5, &"floor_mop": 1.1, &"floor_straps": 1.3, &"floor_leaves": 1.6, &"floor_firewood": 1.4}
## Let into the ground: only on the lowest level, never on a gallery or a grating.
const IN_GROUND := [&"floor_drain", &"floor_hatch"]
## What may lie on the floor of which place. The filler once dealt every piece to every room: tyres and cones in 33 of 35 rooms.
## Cones, planks, pallets and paint tins are placed by hand only, next to the work they belong to.
const FLOOR_TAGS := {&"cable_run": "works water freight", &"rubble": "quarry", &"flat_boxes": "freight", &"papers": "office street",
	&"floor_drain": "works water street", &"floor_hatch": "works water freight roof", &"floor_hose": "works water roof", &"floor_mop": "office water",
	&"floor_straps": "freight", &"floor_leaves": "street roof camp", &"floor_firewood": "camp"}

func cable_run() -> void:
	var p := Vector3(-1.3, 0.03, -0.3)
	for k in 7:
		var q := Vector3(-1.3 + (k + 1) * 0.38, 0.03, 0.32 * sin(k * 1.4))
		pipe(p, q, 0.03, &"cable", 6)
		p = q

func planks() -> void:
	for k in 4:
		b(0.1 * sin(k * 4.0), 0.0 if k < 3 else 0.05, -0.36 + k * 0.24 if k < 3 else 0.0, 1.9 - 0.3 * (k % 2), 0.045, 0.17, &"wood", 0.12 * sin(k * 2.6) if k < 3 else 0.9)

func rubble() -> void:
	for k in 9:
		var r := 0.62 * sqrt((k + 0.5) / 9.0)
		var a := k * 2.4
		var s := 0.26 - 0.018 * k
		taper(cos(a) * r, 0, sin(a) * r, s, s * 0.8, s * 0.55, s * 0.5, s * 0.6, &"concrete" if k % 3 else &"brick_dark", a)

func flat_boxes() -> void:
	b(-0.1, 0, 0, 1.0, 0.02, 0.7, &"packing_board", 0.3)
	b(0.25, 0.02, 0.15, 0.85, 0.018, 0.6, &"packing_board", -0.35)
	b(-0.35, 0.02, -0.35, 0.34, 0.2, 0.3, &"packing_board", 0.7)

func cones() -> void:
	for p: Array in [[-0.45, 0.1], [0.5, -0.1]]:
		b(p[0], 0, p[1], 0.36, 0.035, 0.36, &"trim")
		cyl(p[0], 0.035, p[1], 0.13, 0.52, &"paint_red", 9, 0.03)
		cyl(p[0], 0.24, p[1], 0.092, 0.1, &"paint_white", 9, 0.072)

func cans() -> void:
	for p: Array in [[0.0, 0.0, &"paint_white"], [0.27, 0.12, &"paint_blue"], [-0.1, 0.27, &"paint_ochre"]]:
		cyl(p[0], 0, p[1], 0.11, 0.21, &"steel_light", 10)
		cyl(p[0], 0.21, p[1], 0.095, 0.006, p[2], 10)
	b(0.3, 0, -0.2, 0.4, 0.012, 0.3, &"paint_white", 0.5)

func loose_pallet() -> void:
	pallet(1.2, 1.0)

func papers() -> void:
	for k in 7:
		var a := k * 2.4
		b(cos(a) * 0.12 * k, 0.002 * k, sin(a) * 0.11 * k, 0.22, 0.004, 0.3, &"paint_white" if k % 4 else &"packing_board", a)

# ---- light and air --------------------------------------------------------------------------------------------------
## Roof with real openings: the sun falls through and draws the bars and trusses on the floor. Collision stays closed.
## holes: Rect2(x, z, width, depth) in plan. `y` is the top of the slab, like ChunkBase.floor_.
static func open_roof(room: ChunkBase, x0: float, x1: float, z0: float, z1: float, y: float, mat: StringName, thick: float, holes: Array, bars := 1.1) -> void:
	room._col_only(Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, y - thick * 0.5, (z0 + z1) * 0.5)), Vector3(x1 - x0, thick, z1 - z0))
	var zs := [z0, z1]
	for h: Rect2 in holes:
		zs.append(h.position.y)
		zs.append(h.end.y)
	zs.sort()
	for i in zs.size() - 1:
		if zs[i + 1] - zs[i] < 0.01:
			continue
		var mid: float = (zs[i] + zs[i + 1]) * 0.5
		var cuts := []
		for h: Rect2 in holes:
			if mid > h.position.y and mid < h.end.y:
				cuts.append(h)
		cuts.sort_custom(func(a: Rect2, b0: Rect2) -> bool: return a.position.x < b0.position.x)
		var x := x0
		for h: Rect2 in cuts:
			_slab(room, x, h.position.x, zs[i], zs[i + 1], y, mat, thick)
			x = h.end.x
		_slab(room, x, x1, zs[i], zs[i + 1], y, mat, thick)
	for h: Rect2 in holes:
		var m := h.get_center()
		for s: float in [-1.0, 1.0]:
			_beam(room, Vector3(m.x + s * (h.size.x * 0.5 + 0.06), y - thick * 0.5 + 0.1, m.y), Vector3(0.18, thick + 0.36, h.size.y + 0.36), &"trim")
			_beam(room, Vector3(m.x, y - thick * 0.5 + 0.1, m.y + s * (h.size.y * 0.5 + 0.06)), Vector3(h.size.x, thick + 0.34, 0.18), &"trim")
		var nx := maxi(1, roundi(h.size.x / bars))
		for k in range(1, nx):
			_beam(room, Vector3(h.position.x + h.size.x * k / nx, y, m.y), Vector3(0.07, 0.12, h.size.y), &"trim")
		var nz := maxi(1, roundi(h.size.y / (bars * 1.8)))
		for k in range(1, nz):
			_beam(room, Vector3(m.x, y + 0.02, h.position.y + h.size.y * k / nz), Vector3(h.size.x, 0.1, 0.09), &"trim")

static func _slab(room: ChunkBase, x0: float, x1: float, z0: float, z1: float, y: float, mat: StringName, thick: float) -> void:
	if x1 - x0 > 0.01:
		_beam(room, Vector3((x0 + x1) * 0.5, y - thick * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, thick, z1 - z0), mat)

## Box in the shared mesh without support slabs or nodes.
static func _beam(room: ChunkBase, centre: Vector3, size: Vector3, mat: StringName) -> void:
	ChunkBase.append_box(_layered(room, mat), Transform3D(Basis.IDENTITY, centre), size)

## Lamp chain, cable or washing line sagging from a to b.
static func garland(room: ChunkBase, a: Vector3, e: Vector3, sag: float, mat: StringName = &"cable", every := 0.0, bulb: StringName = &"lamp_warm") -> void:
	var n := 8
	a = room.tie(a, (a - e).normalized(), 0.03, mat, 2.0)
	e = room.tie(e, (e - a).normalized(), 0.03, mat, 2.0)
	var p := a
	for i in range(1, n + 1):
		var t := float(i) / n
		var q := a.lerp(e, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
		room.vbar(p, q, 0.03, mat)
		p = q
	if every > 0.0:
		var count := int(a.distance_to(e) / every)
		for i in count:
			var t := (i + 0.5) / count
			var q := a.lerp(e, t) - Vector3.UP * (sag * 4.0 * t * (1.0 - t) + 0.075)
			_beam(room, q, Vector3(0.09, 0.13, 0.09), bulb)

## Cloth banner hanging from a rail: two tones, a frayed lower edge.
## Laid floor: tiles of `step` metres wherever the floor at height y carries them, so holes, wells and stairs stay open.
## checker: two mats in turn. carpet: mats[0] with a border of mats[1]. Neighbours of one colour become one strip.
static func inlay(room: ChunkBase, x0: float, x1: float, z0: float, z1: float, y: float, step: float, mats: Array, carpet := false) -> void:
	var floors: Array[AABB] = []
	for i in room._cols.size():
		if absf((room._cols[i][0] as Transform3D).basis.y.y) < 0.999:
			continue                                                # the slope of a stair is no floor: its top edge once carried a plate across the opening
		var b := room._col_aabb(i)
		if absf(b.end.y - y) < 0.03 and b.end.x > x0 and b.position.x < x1 and b.end.z > z0 and b.position.z < z1:
			floors.append(b)
	var nx := int((x1 - x0) / step)
	var nz := int((z1 - z0) / step)
	for iz in nz:
		var from := 0
		var last := -1
		for ix in nx + 1:
			var kind := -1
			if ix < nx:
				var p := Vector2(x0 + ix * step, z0 + iz * step)
				kind = 0
				for q: Vector2 in [Vector2(0.03, 0.03), Vector2(step - 0.03, 0.03), Vector2(0.03, step - 0.03), Vector2(step - 0.03, step - 0.03)]:
					var at := p + q
					if not floors.any(func(b: AABB) -> bool: return at.x > b.position.x and at.x < b.end.x and at.y > b.position.z and at.y < b.end.z):
						kind = -1
						break
				if kind == 0:
					kind = int(ix == 0 or iz == 0 or ix == nx - 1 or iz == nz - 1) if carpet else (ix + iz) % 2
			if kind != last:
				if last >= 0:
					room.vbox(Vector3(x0 + (from + ix) * 0.5 * step, y, z0 + (iz + 0.5) * step), Vector3((ix - from) * step, 0.007, step), mats[last])
				from = ix
				last = kind

static func banner(room: ChunkBase, top: Vector3, w: float, h: float, mat: StringName, along_x := true) -> void:
	Props.sheet(room, Transform3D(Basis.IDENTITY if along_x else Basis(Vector3.UP, PI * 0.5), top), w, h, ChunkMats.tint_of(mat), 0.09, top.x + top.z)
	var side := (Vector3.RIGHT if along_x else Vector3.BACK) * (w * 0.5 + 0.1)
	room.vbar(top - side, top + side, 0.06, &"trim")
	# Two brackets to the wall behind it, otherwise two rods from the roof.
	var back := Vector3.BACK if along_x else Vector3.RIGHT
	for end: float in [-0.8, 0.8]:
		var at := top + side * end
		var held := false
		for d in range(1, 11):
			for s: float in [-0.05, 0.05]:
				if not held and room._solid_at(at + back * s * d):
					room.vbar(at, at + back * (s * d + s * 0.4), 0.04, &"trim")
					held = true
		if not held:
			room.drop(at, 5.0, 0.03)

## Mouth of an old mine around a standard doorway: timber frame over the steel one, plank gate standing open. Drawn over the
## finished wall, `into` +1/-1 along z. The opening itself stays 3 x 3.5 m.
static func mine_gate(room: ChunkBase, x: float, zface: float, into: float, y: float) -> void:
	var k := new(room)
	room.set_meta(&"mine_gates", room.get_meta(&"mine_gates", []) + [Vector3(x, y, zface)])      # exit_sign.gd hangs its lamps on it
	k.at(Vector3(x, y, zface), 0.0 if into > 0.0 else PI)
	for s: float in [-1.0, 1.0]:
		k.b(s * 1.745, 0, 0.06, 0.52, 3.62, 0.5, &"wood_old")
		k.b(s * 1.8, 0, 0.1, 0.66, 0.34, 0.62, &"rock_dark")
		for h: float in [0.72, 2.5]:
			k.b(s * 1.76, h, 0.065, 0.55, 0.12, 0.53, &"rust", 0.0, true)
		# Leaf folded back along the way in: five planks, two straps, one brace.
		for i in 5:
			# Every second board lies a little deeper and reaches under its neighbours: no light between them.
			k.b(s * 1.97, 0.016 * absf(sin(i * 2.3)), 0.5 + i * 0.28, 0.075 if i % 2 == 0 else 0.055, 3.1 - 0.14 * absf(sin(i * 1.7 + s)), 0.265 if i % 2 == 0 else 0.31, &"wood_old", 0.0, true)
		for h: float in [0.5, 2.45]:
			k.b(s * 1.925, h, 1.03, 0.03, 0.13, 1.36, &"rust", 0.0, true)
		k.bar(Vector3(s * 1.92, 0.65, 0.45), Vector3(s * 1.92, 2.42, 1.62), 0.05, &"wood_old", 0.15)
		room._col_only(Transform3D(Basis.IDENTITY, k.xf * Vector3(s * 1.97, 1.55, 1.06)), Vector3(0.1, 3.1, 1.4))
	k.b(0, 3.52, 0.08, 4.5, 0.46, 0.58, &"wood_old", 0.0, true)
	k.b(0.12, 3.98, 0.02, 4.0, 0.2, 0.44, &"wood_old", 0.0, true)
	for q: float in [-1.76, 1.76]:
		k.bar(Vector3(q, 2.95, 0.34), Vector3(q * 0.72, 3.62, 0.34), 0.2, &"wood_old")
	k.bar(Vector3(-0.9, 3.5, 0.36), Vector3(-0.72, 3.2, 0.36), 0.03, &"cable")

## Thin bars that are seen but throw no shadow: one extra draw call for all of them.
static func quiet_bars(room: ChunkBase, bars: Array, mat: StringName) -> void:
	var e := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	for item: Array in bars:
		ChunkBase.append_box(e, Transform3D(Basis.IDENTITY, item[0]), item[1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = e["v"]
	arr[Mesh.ARRAY_NORMAL] = e["n"]
	arr[Mesh.ARRAY_INDEX] = e["i"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, ChunkMats.get_mat(mat))
	var node := MeshInstance3D.new()
	node.name = "QuietBars"
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(node)

## Small logging engine, long dead: moss on the boiler, one side rod down. 2.6 x 7.6 m, funnel towards +Z.
func engine() -> void:
	b(0, 0.75, -0.2, 1.7, 0.3, 7.0, &"trim", 0.0, true)
	drum(Vector3(0, 1.85, 1.0), 0.86, 4.0, &"rust", 1, 16)
	for z: float in [-0.7, 0.6, 1.9]:
		drum(Vector3(0, 1.85, z), 0.9, 0.09, &"trim", 1, 16)
	drum(Vector3(0, 1.85, 3.05), 0.8, 0.16, &"trim", 1, 16)
	drum(Vector3(0, 1.85, 3.16), 0.5, 0.1, &"rust", 1, 12)
	cyl(0, 2.6, 2.5, 0.2, 1.1, &"trim", 10, 0.2)
	cyl(0, 3.6, 2.5, 0.22, 0.5, &"trim", 10, 0.44)
	cyl(0, 2.6, 1.2, 0.34, 0.5, &"pipe_brass", 12, 0.24)
	cyl(0, 2.6, 0.0, 0.28, 0.42, &"rust", 12, 0.2)
	for z: float in [-1.6, -3.0]:
		for x: float in [-1.0, 1.0]:
			b(x, 1.0, z, 0.1, 2.3, 0.1, &"trim")
	for x: float in [-1.02, 1.02]:
		b(x, 1.0, -2.3, 0.08, 1.1, 1.5, &"paint_green")
	b(0, 1.0, -1.55, 2.1, 1.5, 0.08, &"paint_green")
	b(0, 3.3, -2.3, 2.5, 0.12, 2.3, &"rust", 0.0, true)
	b(0, 0.95, -3.25, 2.0, 0.9, 0.5, &"rust")
	taper(0, 1.6, -3.25, 1.8, 0.5, 1.2, 0.3, 0.3, &"moss_dark")
	for z: float in [-1.5, 0.0, 1.5]:
		for x: float in [-0.92, 0.92]:
			drum(Vector3(x, 0.56, z), 0.56, 0.14, &"trim", 0, 14)
			drum(Vector3(x * 1.09, 0.56, z), 0.3, 0.06, &"rust", 0, 10)
	bar(Vector3(1.06, 0.5, -1.5), Vector3(1.06, 0.5, 1.5), 0.1, &"steel")
	bar(Vector3(-1.06, 0.5, -1.5), Vector3(-1.3, 0.08, 1.2), 0.1, &"steel")
	taper(0, 0.12, 3.5, 2.1, 0.5, 1.7, 0.2, 0.7, &"rust")
	for q: Array in [[-0.3, 2.68, 0.7, 0.9], [0.35, 2.62, 1.8, 0.7], [0.2, 3.42, -2.4, 1.3]]:
		taper(q[0], q[1], q[2], q[3], q[3] * 1.2, q[3] * 0.5, q[3] * 0.6, 0.13, &"moss_dark", q[0] * 3.0)

# ---- ore ------------------------------------------------------------------------------------------------------------
## Narrow-gauge tub, heaped with rock: low, open, on wheels. Length along z, 2.4 x 1.6 x 1.5 m, standing on the rail head.
func ore_tub(load_: StringName = &"sandstone_dark") -> void:
	b(0, 0.3, 0, 0.9, 0.14, 2.3, &"trim", 0.0, true)
	for z: float in [-0.68, 0.68]:
		b(0, 0.24, z, 1.3, 0.08, 0.08, &"steel", 0.0, true)       # axle
		for x: float in [-0.62, 0.62]:
			drum(Vector3(x, 0.24, z), 0.24, 0.1, &"trim", 0, 12)
			drum(Vector3(x * 1.1, 0.24, z), 0.09, 0.06, &"steel_light", 0, 8)
	taper(0, 0.44, 0, 0.95, 1.7, 1.6, 2.15, 0.72, &"steel", 0.0, true)
	for z: float in [-1.09, 1.09]:
		b(0, 1.12, z, 1.72, 0.1, 0.08, &"rust", 0.0, true)
		b(0, 0.34, z * 1.12, 0.3, 0.18, 0.16, &"trim", 0.0, true)
	for x: float in [-0.82, 0.82]:
		b(x, 1.12, 0, 0.08, 0.1, 2.1, &"rust", 0.0, true)
	taper(0, 1.08, 0, 1.44, 1.98, 0.5, 0.9, 0.34, load_)
	for q: Array in [[-0.36, 1.2, 0.5, 0.42, 0.3], [0.3, 1.24, -0.3, 0.5, 1.1], [0.1, 1.3, 0.35, 0.4, 2.0], [-0.3, 1.2, -0.62, 0.36, 0.7]]:
		taper(q[0], q[1], q[2], q[3], q[3] * 0.9, q[3] * 0.5, q[3] * 0.4, q[3] * 0.66, &"sandstone" if load_ == &"sandstone_dark" else load_, q[4])

## Off-road dump truck, flat tyres, bed half raised. 3.4 x 7.4 m, faces +Z.
func haul_truck(paint: StringName) -> void:
	b(0, 0.85, 0, 1.3, 0.4, 6.6, &"trim", 0.0, true)
	for z: float in [2.3, -0.9, -2.5]:
		for x: float in [-1.3, 1.3]:
			drum(Vector3(x, 0.74, z), 0.76, 0.56, &"rubber", 0, 14)
			drum(Vector3(x * 1.2, 0.74, z), 0.36, 0.12, &"crane_yellow", 0, 10)
	# Nose, grille, cab on the left half.
	taper(0, 1.2, 2.75, 2.7, 1.5, 2.4, 1.2, 1.05, paint)
	b(0, 1.3, 3.5, 1.7, 0.75, 0.08, &"trim")
	for i in 5:
		b(0, 1.36 + i * 0.13, 3.55, 1.56, 0.05, 0.04, &"steel_light")
	b(0, 0.95, 3.55, 3.0, 0.3, 0.24, paint, 0.0, true)
	for x: float in [-1.12, 1.12]:
		b(x, 1.45, 3.48, 0.36, 0.3, 0.1, &"lamp_dim")
	taper(-0.55, 2.2, 2.2, 1.5, 1.5, 1.3, 1.2, 1.1, paint)
	b(-0.55, 2.42, 2.9, 1.2, 0.62, 0.05, &"glass_dark", 0.0, true)
	b(-1.25, 2.42, 2.2, 0.06, 0.62, 0.95, &"glass_dark", 0.0, true)
	b(-0.55, 3.28, 2.2, 1.6, 0.09, 1.6, &"trim", 0.0, true)
	for i in 4:
		b(-1.5, 0.75 + i * 0.4, 2.95, 0.34, 0.05, 0.3, &"steel", 0.0, true)
	pipe(Vector3(0.85, 2.1, 2.2), Vector3(0.85, 3.4, 2.2), 0.09, &"rust", 8)
	# Bed with ribs, protective lip over the cab.
	taper(0, 1.3, -1.3, 2.5, 4.2, 3.3, 5.0, 1.45, paint, 0.0, true, Vector3(0, 0, -0.1))
	for z: float in [-3.1, -2.0, -0.9, 0.2]:
		for x: float in [-1.0, 1.0]:
			bar(Vector3(x * 1.27, 1.36, z), Vector3(x * 1.67, 2.72, z * 1.12 - 0.05), 0.12, &"crane_yellow", 0.16)
	b(0, 2.72, 1.05, 3.4, 0.12, 0.16, &"trim", 0.0, true)
	b(0, 2.72, -3.88, 3.4, 0.12, 0.16, &"trim", 0.0, true)
	for x: float in [-1.66, 1.66]:
		b(x, 2.72, -1.4, 0.14, 0.12, 5.0, &"trim", 0.0, true)
	taper(0, 2.7, -1.4, 3.1, 4.7, 1.2, 2.2, 0.75, &"sandstone_dark")
	for q: Array in [[-0.6, 3.0, -0.5, 0.7], [0.5, 3.1, -1.6, 0.85], [-0.4, 3.0, -2.6, 0.6]]:
		taper(q[0], q[1], q[2], q[3], q[3], q[3] * 0.5, q[3] * 0.45, q[3] * 0.6, &"sandstone", q[0])
