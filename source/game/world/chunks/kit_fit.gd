extends RefCounted
## Base of the places in chunks/places/<chunk_id>.gd: one file per room, with its own things and its own story (Astra's room plans, MAP-1).
## Here is only what they share: safe placing of cover, fittings on walls, laid floors, lamps. A piece is left out where it would hang in the
## air, stand in something, or block a post or a door; `left_out` names those pieces for the pictures and tests.
## A place file has build(), and BARE := true when its plan replaces the old goods and painted guide lines of the room.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Ground := preload("res://game/world/zmap/zmap_ground.gd")
const Marks := preload("res://game/world/chunks/kit_marks.gd")
const PLACES := "res://game/world/chunks/places/%s.gd"

## Ribbed sheet reads as a container. Furniture gets the smooth enamel of the same colour.
const SMOOTH := {&"panel_blue": &"paint_blue", &"panel_green": &"paint_green", &"wall_teal": &"tiles_teal", &"corrugated": &"steel_light", &"corrugated_rust": &"crane_worn",
	&"lab": &"slab_pale", &"packing_board": &"wood_old", &"floor_worn": &"wood_old", &"brick": &"wood_old", &"concrete": &"slab_pale"}
const TINT := {&"lamp_warm": "ffc488", &"lamp_cool": "b6e2ff", &"lamp_white": "fff0d5"}

var c: ChunkBase
var k: HallKit
var rng := RandomNumberGenerator.new()
var marks: Marks
var left_out: PackedStringArray = []
var doors: Array[Vector3] = []

func _init(room: ChunkBase) -> void:
	c = room
	k = HallKit.new(room)
	marks = Marks.new(room)
	rng.seed = hash(String(room.chunk_id)) + 11
	for way: ConnectorDef in room._ent + room._ext:
		doors.append(way.pos)

static func script_of(id: StringName) -> GDScript:
	var path := PLACES % id
	return load(path) if ResourceLoader.exists(path) else null

static func is_bare(id: StringName) -> bool:
	var place := script_of(id)
	while place != null:                                          # a place may build on another one
		var own := place.get_script_constant_map()
		if own.has("BARE"):
			return own["BARE"]
		place = place.get_base_script() as GDScript
	return false

## Once per room: hall_fill.gd calls it before it fills the rest, every other room gets it at the end of its layout.
static func furnish(room: ChunkBase) -> bool:
	var place := script_of(room.chunk_id)
	if place == null:
		return false
	if not room.has_meta(&"fitted"):
		room.set_meta(&"fitted", PackedStringArray())
		var fit: RefCounted = place.new(room)
		fit.build()
		room.set_meta(&"fitted", fit.left_out)
	return is_bare(room.chunk_id)

func build() -> void:
	pass

## Cover from a function of this file or of the place: `_c_<style>(w, h, d, a, b, e)` draws it with its long side along x.
func put(style: String, x: float, y: float, z: float, w: float, h: float, d: float, yaw_deg: float, mats: Array) -> void:
	if not cover(style, Vector3(x, y, z), Vector3(w, h, d), deg_to_rad(yaw_deg), mats):
		left_out.append("cover %s %.1f %.1f %.1f" % [style, x, y, z])

## Fitting on a wall: centre at its foot, size in room axes, the thin one points into the wall.
func hang(style: String, x: float, y: float, z: float, w: float, h: float, d: float, mats: Array) -> void:
	if not wall(style, Vector3(x, y, z), Vector3(w, h, d), mats):
		left_out.append("wall %s %.1f %.1f %.1f" % [style, x, y, z])

func _m(mats: Array, i: int) -> StringName:
	var m: StringName = mats[mini(i, mats.size() - 1)]
	return SMOOTH.get(m, m)

# ---- cover ----------------------------------------------------------------------------------------------------------
func _free(p: Vector3, size: Vector3, yaw: float) -> bool:
	var b := Basis(Vector3.UP, yaw)
	for x: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
		for z: float in [-0.5, 0.0, 0.5]:
			var q := p + b * Vector3(x * (size.x - 0.12), 0, z * (size.z - 0.12))
			for y: float in [0.12, 0.55, size.y - 0.05]:
				if c._solid_at(q + Vector3.UP * y):
					return false
			if absf(x) + absf(z) > 0.8 and not c._solid_at(q + Vector3.DOWN * 0.12):
				return false
	for s: Dictionary in c._slots:
		var q: Vector3 = b.inverse() * ((s.pos as Vector3) - p)
		if absf(q.y) < 1.6 and maxf(absf(q.x) - size.x * 0.5, 0.0) + maxf(absf(q.z) - size.z * 0.5, 0.0) < 0.8:
			return false
	for d: Vector3 in doors:
		var q := b.inverse() * (d - p)
		if absf(q.y) < 1.6 and Vector2(maxf(absf(q.x) - size.x * 0.5, 0.0), maxf(absf(q.z) - size.z * 0.5, 0.0)).length() < 2.6:
			return false
	return true

func cover(style: String, p: Vector3, size: Vector3, yaw: float, mats: Array) -> bool:
	if size.z > size.x:                                      # the long side is always x
		yaw += PI * 0.5
		size = Vector3(size.z, size.y, size.x)
	if not _free(p, size, yaw):
		return false
	k.at(p, yaw)
	c._prop_cols[c._cols.size()] = true
	c._col_xf(k.xf.translated_local(Vector3(0, size.y * 0.5, 0)), size, false)
	k.contact(size.x + 0.3, size.z + 0.3)
	for s: float in [-1.0, 1.0]:
		if size.y > 0.85:
			c._covers.append(k.xf * Vector3(0, 0, s * (size.z * 0.5 + 0.8)))
	call("_c_" + style, size.x, size.y, size.z, _m(mats, 0), _m(mats, 1), _m(mats, 2))
	return true

func _body(w: float, h: float, d: float, a: StringName, b: StringName) -> void:
	k.b(0, 0, 0, w - 0.12, 0.12, d - 0.12, &"trim")
	k.b(0, 0.12, 0, w - 0.05, h - 0.2, d - 0.05, a)
	k.b(0, h - 0.08, 0, w, 0.08, d, b)

func _c_cabinet(w: float, h: float, d: float, a: StringName, b: StringName, e: StringName) -> void:
	_body(w, h, d, a, b)
	var n := maxi(1, roundi(w / 0.72))
	var odd := rng.randi() % n
	for s: float in [-1.0, 1.0]:
		for i in n:
			var x := (i + 0.5) * w / n - w * 0.5
			k.b(x, 0.2, s * (d * 0.5 - 0.02), w / n - 0.12, h - 0.4, 0.05, a if i != odd else e, 0.0, true)
			k.b(x + w / n * 0.27, h * 0.48, s * (d * 0.5 + 0.02), 0.05, 0.2, 0.04, &"steel_light", 0.0, true)
			if (i + odd) % 2:
				for j in 4:
					k.b(x - 0.04, h * 0.64 + j * 0.06, s * (d * 0.5 + 0.01), w / n * 0.4, 0.025, 0.03, &"trim", 0.0, true)
	_things(w, h, d, b)

func _c_bench(w: float, h: float, d: float, a: StringName, b: StringName, e: StringName) -> void:
	k.b(0, h - 0.1, 0, w, 0.1, d, &"wood")
	k.b(0, 0.0, 0, w - 0.3, 0.1, d - 0.3, &"trim")
	for s: float in [-1.0, 1.0]:
		k.b(s * (w * 0.5 - 0.34), 0.1, 0, 0.6, h - 0.2, d - 0.1, a)
		for j in 3:
			for f: float in [-1.0, 1.0]:
				k.b(s * (w * 0.5 - 0.34), 0.16 + j * (h - 0.3) / 3.0, f * (d * 0.5 - 0.05), 0.5, (h - 0.3) / 3.0 - 0.05, 0.05, b if j == 1 else a, 0.0, true)
				k.b(s * (w * 0.5 - 0.34), 0.28 + j * (h - 0.3) / 3.0, f * (d * 0.5 - 0.01), 0.18, 0.035, 0.04, &"steel_light", 0.0, true)
	k.b(0, 0.1, 0, w - 1.2, h - 0.2, 0.08, a)
	k.b(0, h * 0.4, 0, w - 1.2, 0.06, d - 0.2, &"wood_old")
	k.b(-w * 0.3, h, 0.08, 0.26, 0.16, 0.3, &"steel")
	k.b(-w * 0.3, h + 0.06, 0.26, 0.2, 0.12, 0.08, &"steel_light")
	_things(w * 0.7, h, d, e)

## Small things that lie on a top: never the same, never higher than a hand.
func _things(w: float, h: float, d: float, mat: StringName) -> void:
	var n := rng.randi_range(1, 3)
	for i in n:
		var x := lerpf(-0.36, 0.36, (i + rng.randf_range(0.2, 0.8)) / n) * w
		var z := rng.randf_range(-0.2, 0.2) * d
		match rng.randi() % 5:
			0: k.b(x, h, z, 0.34, 0.12, 0.24, &"paint_red", rng.randf_range(-0.4, 0.4))
			1:
				k.cyl(x, h, z, 0.07, 0.17, &"steel_light", 10)
				k.cyl(x + 0.2, h, z + 0.05, 0.05, 0.12, &"paint_ochre", 10)
			2: k.b(x, h, z, 0.3, 0.02, 0.22, &"paint_white", rng.randf_range(-0.6, 0.6))
			3: k.drum(Vector3(x, h + 0.07, z), 0.07, 0.42, &"pipe_brass", 0, 10)
			4: k.b(x, h, z, 0.4, 0.08, 0.28, mat, rng.randf_range(-0.2, 0.2))

func _c_crate(w: float, h: float, d: float, a: StringName, _b: StringName, e: StringName) -> void:
	var board: StringName = a if a in [&"wood", &"wood_old"] else &"wood"
	for x: float in [-0.36, 0.0, 0.36]:
		k.b(w * x, 0, 0, 0.16, 0.13, d, &"wood_old")
	k.b(0, 0.13, 0, w - 0.1, h - 0.2, d - 0.1, board, 0.0, true)
	var n := maxi(3, int(w / 0.3))
	for i in n:
		k.b(-w * 0.5 + (i + 0.5) * w / n, h - 0.07, 0.02 * ((i * 7) % 3 - 1), w / n - 0.03, 0.07, d - 0.04 * ((i * 5) % 3), &"wood_old" if i % 4 == 1 else &"wood")
	for s: float in [-1.0, 1.0]:
		var z := s * (d * 0.5 - 0.03)
		for x: float in [-1.0, 1.0]:
			k.b(x * (w * 0.5 - 0.06), 0.13, z, 0.12, h - 0.2, 0.08, &"wood_old")
		for y: float in [0.16, h - 0.22]:
			k.b(0, y, z, w - 0.2, 0.12, 0.08, &"wood_old", 0.0, true)
			k.b(s * (w * 0.5 - 0.03), y, 0, 0.07, 0.12, d - 0.1, &"wood_old", 0.0, true)
		k.bar(Vector3(-w * 0.5 + 0.14, 0.26, z), Vector3(w * 0.5 - 0.14, h - 0.2, z), 0.06, &"wood_old", 0.11)
		k.b(w * 0.2, h * 0.36, z + s * 0.025, minf(0.5, w * 0.24), 0.24, 0.03, e if e not in [&"wood", &"wood_old"] else &"paint_white", 0.0, true)
	for x: float in [-0.3, 0.3]:
		k.b(w * x, 0.1, 0, 0.05, h - 0.06, d + 0.03, &"steel", 0.0, true)

## Goods on pallets side by side, the models of every store in the game: a and b are ids like &"pallet_boxes", &"pallet_drums", &"ibc_tote".
func _c_pallets(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	var n := maxi(1, roundi(w / 1.25))
	for i in n:
		ChunkDress.kit(c, a if i % 2 == 0 else b, k.xf * Vector3((i + 0.5) * w / n - w * 0.5, 0, 0), Vector3(w / n - 0.08, h, d - 0.04), false, k.xf.basis.get_euler().y)

func _c_logs(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	var r := 0.17
	var rows := maxi(2, int((h - 0.1) / (r * 1.8)))
	for j in rows:
		var n := maxi(1, int(d / (r * 2.0)) - j % 2)
		for i in n:
			var l := w - 0.08 - rng.randf() * 0.16
			var o := Vector3(rng.randf_range(-0.04, 0.04), 0.1 + r + j * r * 1.76, (i - (n - 1) * 0.5) * r * 2.0)
			k.drum(o, r, l, &"log", 0, 9)
			k.drum(o, r * 0.8, l + 0.02, a if a != &"log" else b, 0, 9)
	for x: float in [-0.32, 0.32]:
		k.b(w * x, 0, 0, 0.16, 0.1, d, &"wood_old")
		for s: float in [-1.0, 1.0]:
			k.b(w * x, 0, s * (d * 0.5 - 0.02), 0.09, h, 0.07, &"wood_old")

func _c_rock(w: float, h: float, d: float, a: StringName, b: StringName, e: StringName) -> void:
	k.taper(-w * 0.12, -0.05, 0, w * 0.8, d * 1.1, w * 0.5, d * 0.62, h + 0.05, a, 0.06, false, Vector3(0.06, 0, -0.05))
	k.taper(w * 0.24, -0.05, 0.05, w * 0.56, d * 1.05, w * 0.36, d * 0.6, h * 0.82, b, -0.14, false, Vector3(-0.05, 0, 0.04))
	k.taper(-w * 0.1, h - 0.02, 0, w * 0.46, d * 0.56, w * 0.34, d * 0.4, 0.05, e, 0.06)

func _c_machine(w: float, h: float, d: float, a: StringName, b: StringName, e: StringName) -> void:
	k.b(0, 0, 0, w, 0.2, d, &"trim")
	var r := minf((h - 0.24) * 0.5, d * 0.46)
	var y := 0.22 + r
	k.b(0, 0.2, 0, w * 0.72, y - 0.2, d * 0.6, b)
	k.drum(Vector3(-w * 0.08, y, 0), r, w * 0.66, a, 0, 18)
	for i in 4:
		k.drum(Vector3(-w * 0.34 + i * w * 0.17, y, 0), r + 0.03, 0.06, e if i % 2 else &"steel_light", 0, 18)
	k.drum(Vector3(w * 0.32, y, 0), r * 0.62, w * 0.2, &"steel", 0, 14)
	k.b(w * 0.4, 0.2, 0, w * 0.18, h - 0.3, d * 0.7, a)
	k.b(w * 0.4, h - 0.12, 0, w * 0.2, 0.1, d * 0.76, &"steel")
	for s: float in [-1.0, 1.0]:
		k.pipe(Vector3(-w * 0.3, 0.12, s * d * 0.4), Vector3(-w * 0.3, y, s * d * 0.4), 0.06, &"pipe_brass")
		k.drum(Vector3(w * 0.4, h * 0.6, s * d * 0.36), 0.1, 0.05, &"slab_pale", 1, 12)

func _c_planter(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	var low := h * 0.62
	k.taper(0, 0, 0, w - 0.14, d - 0.14, w, d, low - 0.06, a)
	k.b(0, low - 0.08, 0, w + 0.04, 0.1, d + 0.04, b)
	k.b(0, low, 0, w - 0.16, 0.04, d - 0.16, &"dirt_dark")
	for i in maxi(2, int(w / 0.55)):
		k.bush(-w * 0.5 + 0.35 + i * (w - 0.6) / maxf(1.0, int(w / 0.55) - 1.0), low + 0.03, rng.randf_range(-0.12, 0.12) * d, rng.randf_range(0.42, 0.6))

func _c_press(w: float, h: float, d: float, a: StringName, b: StringName, e: StringName) -> void:
	k.b(0, 0, 0, w, 0.16, d, &"trim")
	k.b(0, 0.16, 0, w - 0.1, h * 0.42, d - 0.08, a)
	k.b(0, 0.16 + h * 0.42, 0, w - 0.5, 0.1, d - 0.2, &"steel_light")
	for s: float in [-1.0, 1.0]:
		k.cyl(s * (w * 0.5 - 0.2), 0.16 + h * 0.42, 0, 0.08, h * 0.42, &"steel_light", 10)
	k.b(0, h - 0.24, 0, w - 0.06, 0.24, d - 0.16, b)
	k.b(0, h - 0.42, 0, w - 0.7, 0.18, d - 0.3, e)
	for s: float in [-1.0, 1.0]:
		k.b(0, 0.3, s * (d * 0.5 - 0.03), w * 0.6, h * 0.2, 0.05, e, 0.0, true)

# ---- walls ----------------------------------------------------------------------------------------------------------
## Fitting on a wall. The thin axis of `size` points into the wall; the side with rock behind it is found here.
func wall(style: String, p: Vector3, size: Vector3, mats: Array) -> bool:
	var along_x := size.x >= size.z
	var l := size.x if along_x else size.z
	var t := size.z if along_x else size.x
	var n := Vector3.BACK if along_x else Vector3.RIGHT
	var side := 0.0
	for s: float in [1.0, -1.0]:                              # n points into the room
		var held := 0
		for u: float in [-0.4, 0.0, 0.4]:
			for v: float in [0.15, 0.85]:
				var q := p + (Vector3.RIGHT if along_x else Vector3.BACK) * (u * l) + Vector3.UP * (v * size.y)
				if c._solid_at(q - n * s * (t * 0.5 + 0.12)) and not c._solid_at(q + n * s * (t * 0.5 + 0.12)):
					held += 1
		if held >= 5:
			side = s
			break
	if side == 0.0:
		return false
	for d: Vector3 in doors:                                  # nothing across an opening
		var q := d - p
		if absf(q.dot(n)) < 1.2 and absf(q.x if along_x else q.z) < l * 0.5 + 1.6 and q.y < size.y and q.y > -3.4:
			return false
	var face := p - n * side * (t * 0.5)
	k.at(face, atan2((n * side).x, (n * side).z))
	call("_w_" + style, l, size.y, clampf(t, 0.05, 0.6), mats)
	return true

func _frame(l: float, h: float, t: float, mat: StringName) -> void:
	k.b(0, 0, t * 0.55, l, 0.09, t * 1.1, mat, 0.0, true)
	k.b(0, h - 0.09, t * 0.55, l, 0.09, t * 1.1, mat, 0.0, true)

func _w_panel(l: float, h: float, t: float, mats: Array) -> void:
	var n := maxi(1, roundi(l / 1.7))
	var step := l / n
	var a := _m(mats, 0)
	var b := _m(mats, 1)
	for i in n:
		var x := (i + 0.5) * step - l * 0.5
		var cut := step * (0.58 if (i + rng.randi()) % 2 else 0.42)
		var left := x - step * 0.5 + cut * 0.5
		var right := x - step * 0.5 + cut + (step - cut) * 0.5
		k.b(left, 0.04, t * 0.4, cut - 0.05, h - 0.08, t * 0.8, a)
		k.b(right, 0.04, t * 0.3, step - cut - 0.05, h * 0.62, t * 0.6, b)
		k.b(right, 0.06 + h * 0.62, t * 0.4, step - cut - 0.05, h * 0.38 - 0.1, t * 0.8, a)
		if h > 0.9:
			k.b(left + cut * 0.28, h * 0.42, t * 0.85, 0.05, 0.22, 0.05, &"steel_light", 0.0, true)
			for j in 3:
				k.b(right, h * 0.36 + j * 0.08, t * 0.62, (step - cut) * 0.5, 0.03, 0.04, &"trim", 0.0, true)
	_frame(l, h, t, _m(mats, 2) if mats.size() > 2 else &"trim_light")

func _w_louvre(l: float, h: float, t: float, mats: Array) -> void:
	var n := maxi(1, roundi(l / 1.4))
	for i in n:
		var x := (i + 0.5) * l / n - l * 0.5
		k.b(x, 0, t * 0.2, l / n - 0.06, h, t * 0.4, &"cable")
		for s: float in [-0.5, 0.5]:
			k.b(x + s * (l / n - 0.12), 0, t * 0.5, 0.08, h, t, _m(mats, 0))
		var rows := maxi(3, int(h / 0.16))
		for j in rows:
			k.b(x, (j + 0.25) * h / rows, t * 0.55, l / n - 0.16, h / rows * 0.5, t * 0.6, _m(mats, 1), 0.0, true)
	_frame(l, h, t, _m(mats, 0))

func _w_panes(l: float, h: float, t: float, mats: Array) -> void:
	var glow: StringName = &"pane_cool"
	for m: StringName in mats:
		if String(m).begins_with("pane_"):
			glow = m
	if glow == &"pane_sun":
		glow = &"pane_warm"
	var nx := maxi(2, roundi(l / 0.8))
	var ny := maxi(1, roundi(h / 0.7))
	k.b(0, 0, t * 0.15, l, h, t * 0.3, &"cable")
	for i in nx:
		for j in ny:
			k.b((i + 0.5) * l / nx - l * 0.5, (j + 0.5) * h / ny - (h / ny - 0.09) * 0.5, t * 0.4, l / nx - 0.09, h / ny - 0.09, t * 0.3, glow if (i * 5 + j * 3) % 7 else &"glass_dark", 0.0, true)
	k.b(0, -0.1, t * 0.7, l + 0.2, 0.1, t * 1.6, &"slab_pale", 0.0, true)
	_frame(l, h, t, _m(mats, 0) if not String(mats[0]).begins_with("pane_") else &"trim")

func _w_pipes(l: float, h: float, t: float, mats: Array) -> void:
	var r := clampf(minf(t * 0.34, 0.16), 0.04, 0.16)
	if l >= h:
		var n := clampi(int(h / (r * 3.2)), 1, 3)
		for i in n:
			var y := (i + 0.5) * h / n
			k.pipe(Vector3(-l * 0.5, y, t * 0.5), Vector3(l * 0.5, y, t * 0.5), r, _m(mats, i), 10)
		for i in maxi(2, int(l / 1.6)) + 1:
			var x := lerpf(-l * 0.5 + 0.1, l * 0.5 - 0.1, float(i) / maxi(2, int(l / 1.6)))
			k.b(x, 0, t * 0.3, 0.07, h, t * 0.6, &"trim", 0.0, true)
			for j in n:
				k.drum(Vector3(x, (j + 0.5) * h / n, t * 0.5), r * 1.25, 0.09, &"steel", 0, 10)
	else:
		var n := clampi(int(l / (r * 3.2)), 1, 5)
		for i in n:
			var x := (i + 0.5) * l / n - l * 0.5
			k.pipe(Vector3(x, 0, t * 0.5), Vector3(x, h, t * 0.5), r, _m(mats, i), 10)
			for y: float in [0.06, h * 0.5, h - 0.14]:
				k.cyl(x, y, t * 0.5, r * 1.3, 0.09, &"steel", 10)
		k.b(0, h * 0.3, t * 0.3, l, 0.07, t * 0.6, &"trim", 0.0, true)

func _w_pegs(l: float, h: float, t: float, mats: Array) -> void:
	k.b(0, 0, t * 0.2, l, h, t * 0.4, &"wood")
	_frame(l, h, t * 0.7, &"wood_old")
	var n := maxi(3, int(l / 0.38))
	for i in n:
		var x := (i + 0.5) * l / n - l * 0.5
		var s := rng.randf_range(0.35, 0.62) * h
		var y := h * 0.82 - s
		k.b(x, y, t * 0.6, 0.06, s, 0.05, &"steel_light" if i % 3 else _m(mats, 1), 0.0, true)
		k.b(x, y - 0.02 if i % 2 else y + s - 0.1, t * 0.62, 0.17, 0.12, 0.06, _m(mats, 2) if i % 2 else &"steel", 0.0, true)
		k.b(x, h * 0.84, t * 0.6, 0.05, 0.05, 0.12, &"trim", 0.0, true)

func _w_shelf(l: float, h: float, t: float, mats: Array) -> void:
	var d := maxf(t, 0.26)
	var rows := maxi(2, int(h / 0.55))
	for s: float in [-0.5, 0.5]:
		k.b(s * (l - 0.07), 0, d * 0.5, 0.07, h, d, _m(mats, 0))
	k.b(0, 0, 0.03, l, h, 0.05, _m(mats, 1))
	for j in rows:
		k.b(0, j * h / rows, d * 0.5, l, 0.05, d, &"wood", 0.0, true)
		var x := -l * 0.5 + 0.2
		while x < l * 0.5 - 0.25:
			var w := rng.randf_range(0.16, 0.42)
			if rng.randf() < 0.8:
				k.b(x + w * 0.5, j * h / rows + 0.05, d * 0.5, w - 0.03, rng.randf_range(0.4, 0.8) * (h / rows - 0.1), d * 0.7, [_m(mats, 0), _m(mats, 2), &"slab_pale", &"wood_old", &"paint_red"][rng.randi() % 5])
			x += w
	k.b(0, h - 0.05, d * 0.5, l, 0.05, d, &"wood", 0.0, true)

func _w_sign(l: float, h: float, t: float, mats: Array) -> void:
	k.b(0, 0, t * 0.4, l, h, t * 0.8, _m(mats, 0), 0.0, true)
	_frame(l, h, t, &"trim_light")
	for s: float in [-0.5, 0.5]:
		k.b(s * (l - 0.09), 0, t * 0.55, 0.09, h, t * 1.1, &"trim_light", 0.0, true)
	var r := minf(l, h) * 0.3
	k.drum(Vector3(0, h * 0.5, t * 0.85), r, 0.05, _m(mats, 1), 1, 20)
	k.drum(Vector3(0, h * 0.5, t * 0.88), r * 0.62, 0.05, _m(mats, 0), 1, 20)
	k.b(0, h * 0.5 - r * 1.25, t * 0.92, r * 0.3, r * 2.5, 0.05, &"slab_pale", 0.0, true)

# ---- floors and lamps -----------------------------------------------------------------------------------------------
## Lamp housing with its light. It only gets a housing where something carries it: a ceiling, a wall or a floor within reach.
func lamp(p: Vector3, size: Vector3, mats: Array) -> void:
	var glow: StringName = &"lamp_warm"
	for m: StringName in mats:
		if TINT.has(m):
			glow = m
	c.light(p - Vector3.UP * 0.2, 8.0, 2.3, Color(TINT[glow]))
	var s := Vector3(clampf(size.x, 0.24, 1.8), 0.12, clampf(size.z, 0.24, 1.8))
	for up: float in [0.1, 0.3, 0.6, 1.0, 1.6, 2.4]:
		if c._solid_at(p + Vector3.UP * up):
			c.vbox(p, s, &"trim")
			c.vbox(p - Vector3.UP * 0.04, Vector3(s.x - 0.1, 0.05, s.z - 0.1), glow)
			if up > 0.2:
				for x: float in [-0.3, 0.3]:
					c.vbar(p + Vector3(x * s.x, 0.1, 0), p + Vector3(x * s.x, up, 0), 0.03, &"trim")
			return
