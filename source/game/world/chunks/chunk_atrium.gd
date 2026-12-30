extends ChunkLvl
## Abandoned office/mall atrium 30 x 48 m, four levels: basement y -4.5 (service corridor + plant room + store room), ground y 0
## (lobby, open hall with planters/kiosks, glass storefront rooms), gallery ring y +5 around a central void (two bridges), roof
## gantry y +9 (stairs both ends, grapple beams). Entry is always the ground door at z = 0.
## variant: pass (exit ground y 0) | rise (exit gallery y +5) | sink (exit basement y -4.5)
## Stairs: S-W + escalator (ground<->gallery, lobby), N-E (ground<->gallery, north), G1 (ground<->basement, lobby east),
## N-W (ground<->basement, north), gantry W/E (gallery<->gantry). Drop holes: void gaps onto planters, broken floor G3 to the basement.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const House := preload("res://game/world/chunks/kit_house.gd")
const Vegetation := preload("res://game/world/dress/vegetation.gd")

const HX := 15.0
const L := 48.0
const YB := -4.5
const YG := 5.0
const YT := 9.0

var _dy := 0.0
var _exit_x := 0.0
var _marked := true         ## yellow guide strips and white threshold marks on the ground floor

func meta() -> Dictionary:
	return {"biome": &"atrium", "weight": 1.0 if variant == "pass" else 0.8,
		"tags": PackedStringArray(["combat_room", "vroute", "hub"])}

func fx_biome() -> StringName:
	return &"hall"

# ---- layout ---------------------------------------------------------------------------------------------------------
func _layout() -> void:
	match variant:
		"rise": _dy = YG
		"sink": _dy = YB
		_: _dy = 0.0
	_exit_x = signf(_dy) * 5.0
	_marked = not bare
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
	HallKit.garland(self, Vector3(-7.9, 5.9, -12.0), Vector3(7.9, 5.9, -15.5), 0.9, &"cable", 1.2)
	HallKit.garland(self, Vector3(-7.9, 5.9, -20.0), Vector3(7.9, 5.9, -25.5), 0.9, &"cable", 1.2)
	_theme()
	HallFill.run(self, {"tags": "office street", "islands": 0, "way": 1.5, "levels": [0.0, YG, YB], "gap": Vector2(0.4, 2.0),
		"skip": [&"bikes", &"skip", &"bricks", &"mixer", &"stall"], "island_ids": [&"sandbags", &"crates", &"cartons"]})

## Three houses on one plan. pass: station concourse, all trains cancelled. rise: town library, open stacks upstairs around
## the way out. sink: public baths, drained, in its own file chunk_baths.gd.
func _theme() -> void:
	var house := House.new(self)
	var entry_floor: Array = {"rise": [&"floor_red", &"floor_sand"]}.get(variant, [&"slab_pale", &"floor_worn"])
	HallKit.inlay(self, -8.0, 4.0, -6.6, -1.0, 0.0, 0.8, entry_floor, variant == "rise")
	match variant:
		"rise":
			HallKit.inlay(self, -8.0, 8.0, -26.4, -10.4, 0.0, 0.8, [&"floor_red", &"floor_sand"], true)
			HallKit.inlay(self, -12.0, 8.8, -46.6, -28.2, 0.0, 0.8, [&"floor_green", &"floor_sand"], true)
			HallKit.inlay(self, 1.6, 12.0, -46.8, -33.2, YG, 0.8, [&"floor_red", &"floor_sand"], true)
			house.globe(Vector3(0, 0, -14.4))
			for x: float in [-13.0, 0.6, 9.4, 12.8]:
				house.bookcase(Vector3(x, YG, -40.4), PI * 0.5, 4.4, 2.9)
			house.bookcase(Vector3(-9.6, 0, -32.7), PI * 0.5, 4.4, 3.4)
			house.bookcase(Vector3(-6.9, 0, -32.7), PI * 0.5, 4.4, 3.4)
			house.reading_table(Vector3(2.9, 0, -24.8), 0.0)
			house.reading_table(Vector3(-2.6, 0, -30.6), PI * 0.5)
			house.reading_table(Vector3(6.4, YG, -35.4), 0.0)
			HallKit.banner(self, Vector3(-4.6, 10.8, -10.2), 1.6, 4.2, &"paint_green")
			HallKit.banner(self, Vector3(4.6, 10.8, -10.2), 1.6, 4.2, &"paint_green")
		_:
			HallKit.inlay(self, -8.0, 8.0, -26.4, -10.4, 0.0, 1.6, [&"slab_pale", &"floor_dark"])
			HallKit.inlay(self, -12.0, 12.0, -46.8, -28.2, 0.0, 1.6, [&"slab_pale", &"floor_worn"])
			house.board(Vector3(0, 5.7, -10.6), 8.4, 2.3, 11.4)
			house.clock_column(Vector3(0, 0, -14.2))

func _shell() -> void:
	wall_x(-HX + 0.25, -L, 0, -5.0, 12.0, [], &"concrete")
	wall_x(HX - 0.25, -L, 0, -5.0, 12.0, [], &"concrete")
	box(Vector3(0, -5.0, -0.25), Vector3(30, 5.0, 0.5), &"concrete_dark")
	wall_z(-0.25, -HX, HX, 0.0, 12.0, [0.0], &"concrete")
	var zn := -L + 0.25
	if _dy + 5.0 > 0.01:
		box(Vector3(0, -5.0, zn), Vector3(30, _dy + 5.0, 0.5), &"concrete_dark")
	wall_z(zn, -HX, HX, _dy, 12.0, [_exit_x], &"concrete")

## Slab x0..x1 / z0..z1 at height y minus rectangular holes [x0, x1, z0, z1] (merged row runs).
func _slab(x0: float, x1: float, z0: float, z1: float, y: float, mat: StringName, holes: Array, thick := 0.5) -> void:
	var xs: Array = [x0, x1]
	var zs: Array = [z0, z1]
	for h in holes:
		xs.append_array([h[0], h[1]])
		zs.append_array([h[2], h[3]])
	xs.sort()
	zs.sort()
	for i in zs.size() - 1:
		var za: float = zs[i]
		var zb: float = zs[i + 1]
		if zb - za < 0.01:
			continue
		var run_start := NAN
		for j in xs.size() - 1:
			var xa: float = xs[j]
			var xb: float = xs[j + 1]
			if xb - xa < 0.01:
				continue
			var cx := (xa + xb) * 0.5
			var cz := (za + zb) * 0.5
			var solid := true
			for h in holes:
				if cx > h[0] and cx < h[1] and cz > h[2] and cz < h[3]:
					solid = false
					break
			if solid and is_nan(run_start):
				run_start = xa
			elif not solid and not is_nan(run_start):
				floor_(run_start, xa, za, zb, y, mat, thick)
				run_start = NAN
		if not is_nan(run_start):
			floor_(run_start, xs[xs.size() - 1], za, zb, y, mat, thick)

const G1 := [4.5, 7.0, -9.9, -2.5]
const G2 := [-14.5, -11.0, -35.5, -27.0]
const G3 := [4.2, 7.6, -16.5, -13.0]
const GUTTER := [-HX, 4.5, -9.75, -6.8]
const H1 := [-8.0, 8.0, -27.0, -9.0]
const H2 := [-15.0, -11.0, -9.5, 0.0]
const H3 := [11.0, 15.0, -9.5, 0.0]
const H4 := [11.0, 15.0, -36.0, -26.6]
const HOIST_VOID := [-10.4, -2.8, -44.75, -37.4]
const LOBBY_VOID := [-3.4, 8.0, -9.0, -4.8]

func _levels() -> void:
	floor_(-HX, HX, -L, 0, YB, &"concrete_dark", 0.5)
	_slab(-HX, HX, -L, 0, 0.0, &"concrete", [G1, G2, G3, GUTTER], 0.5)
	_forecourt()
	_slab(-HX, HX, -L, 0, YG, &"lab", [H1, H2, H3, H4, LOBBY_VOID, HOIST_VOID], 0.4)
	# Four real roof lights over the void: the bars of light climb down from the gallery to the basement hole.
	HallKit.open_roof(self, -HX, HX, -L, 0, 12.0, &"concrete_dark", 0.5,
		[Rect2(-9.0, -11.8, 11.0, 4.4), Rect2(-9.0, -17.2, 11.0, 4.0), Rect2(-9.0, -24.9, 11.0, 6.0), Rect2(-9.0, -37.0, 9.0, 5.0)])
	# dark inlay strips in the ground and gallery floors
	if not _marked:
		return
	for z in [-10.0, -26.5]:
		vbox(Vector3(0, 0.0, z), Vector3(16.0, 0.02, 0.18), &"paint_yellow")
	vbox(Vector3(0, 0.0, -18.0), Vector3(0.18, 0.02, 16.0), &"paint_yellow")

## A cambered threshold and a shallow rain gully before the glass arcade.
## The east edge sits against the stair rail, leaving the full floor width free of lips.
func _forecourt() -> void:
	var x := (4.5 - HX) * 0.5
	var w := HX + 4.5
	var rise := Vector3(x, 0.16, -7.76)
	var crest := Vector3(x, 0.16, -8.13)
	var low := Vector3(x, -0.13, -8.99)
	var sill := Vector3(x, -0.13, -9.26)
	ramp(Vector3(x, 0, -6.8), rise, w, &"concrete", 0.36)
	ramp(rise, crest, w, &"steel_light", 0.36)
	ramp(crest, low, w, &"concrete_dark", 0.36)
	ramp(low, sill, w, &"trim", 0.36)
	ramp(sill, Vector3(x, 0, -9.75), w, &"concrete", 0.36)
	floor_(-HX, 4.5, -9.75, -6.8, -0.36, &"concrete_dark", 0.14)
	for dz in [-9.04, -9.125, -9.21]:
		vbox(Vector3(x, -0.13, dz), Vector3(w - 0.5, 0.012, 0.03), &"steel_light")
	for edge in ([-2.13, 2.13] if _marked else []):
		vbar(Vector3(edge, 0.006, -6.8), Vector3(edge, 0.166, -7.76), 0.1, &"paint_white", 0.006)
		vbar(Vector3(edge, 0.166, -8.13), Vector3(edge, -0.124, -8.99), 0.1, &"paint_white", 0.006)
	vbar(Vector3(-2.2, 0.166, -8.1), Vector3(-3.3, 0.166, -7.85), 0.05, &"trim", 0.006)
	vbar(Vector3(-3.3, 0.166, -7.85), Vector3(-3.6, 0.007, -6.8), 0.035, &"trim", 0.006)
	box(Vector3(4.5, -0.3, -8.28), Vector3(0.13, 0.5, 3.06), &"trim")

# ---- stairs, escalator, wells -----------------------------------------------------------------------------------------
func _stairs_and_wells() -> void:
	# Leave 2 m of clear floor behind the lobby flights. Both crest before the shop wall at z = -10.
	stairs(Vector3(-12.75, 0, -2.5), Vector3(-12.75, YG, -9.5), 3.5, &"lab")
	_srail(Vector3(-12.75, 0, -2.5), Vector3(-12.75, YG, -9.5), 3.5, [1.0])
	railing(Vector3(-11, YG, -0.5), Vector3(-11, YG, -9.5))
	_fascia_z(-11.0, -9.5, 0.0, YG, 1.0)
	var ea := Vector3(12.75, 0, -2.5)
	var eb := Vector3(12.75, YG, -9.5)
	ramp(ea, eb, 3.4, &"steel", 0.5)
	_escalator_dress(ea, eb, 3.4)
	# The motor housing keeps the baked approach in front of the ramp instead of across its raised side.
	box(Vector3(11.11, 0, -2.85), Vector3(0.24, 0.84, 1.6), &"steel")
	vbox(Vector3(11.11, 0.84, -2.85), Vector3(0.25, 0.05, 1.6), &"rubber")
	railing(Vector3(11, YG, -0.5), Vector3(11, YG, -9.5))
	_fascia_z(11.0, -9.5, 0.0, YG, -1.0)
	# The north flights land before the parcel hall. Guard the exposed ends of the old stair openings.
	stairs(Vector3(12.75, 0, -33.3), Vector3(12.75, YG, -26.6), 3.5, &"lab")
	_srail(Vector3(12.75, 0, -33.3), Vector3(12.75, YG, -26.6), 3.5, [1.0])
	railing(Vector3(11, YG, -36), Vector3(11, YG, -26.6))
	railing(Vector3(11, YG, -36), Vector3(14.5, YG, -36))
	stairs(Vector3(-12.75, 0, -27.0), Vector3(-12.75, YB, -33.3), 3.5, &"concrete")
	railing(Vector3(-11, 0, -27.0), Vector3(-11, 0, -35.5))
	railing(Vector3(-11, 0, -35.5), Vector3(-14.5, 0, -35.5))
	# G1 lobby -> basement
	stairs(Vector3(5.75, 0, -2.5), Vector3(5.75, YB, -9.5), 2.4, &"concrete")
	railing(Vector3(4.5, 0, -2.5), Vector3(4.5, 0, -9.9))
	railing(Vector3(7.0, 0, -2.5), Vector3(7.0, 0, -9.9))
	railing(Vector3(4.5, 0, -9.9), Vector3(7.0, 0, -9.9))
	# gantry stairs (open steel) from the gallery strips
	for s in [-1.0, 1.0]:
		stairs(Vector3(s * 12.6, YG, -14.0), Vector3(s * 12.6, YT, -21.0), 2.4, &"steel_light")

## Sloped handrail on one or both sides of a solid stair (visual only).
func _srail(a: Vector3, b: Vector3, width: float, sides: Array) -> void:
	var run := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var side := run.cross(Vector3.UP).normalized()
	for sg in sides:
		var off: Vector3 = side * (float(sg) * (width * 0.5 - 0.05))
		vbar(a + off + Vector3(0, 1.0, 0), b + off + Vector3(0, 1.0, 0), 0.07, &"steel", 0.06)
		vbar(a + off + Vector3(0, 0.5, 0), b + off + Vector3(0, 0.5, 0), 0.04, &"steel", 0.04)
		var n := 6
		for k in n + 1:
			var p := a.lerp(b, float(k) / n) + off
			vbar(p, p + Vector3(0, 1.0, 0), 0.05, &"steel", 0.05)

func _escalator_dress(a: Vector3, b: Vector3, width: float) -> void:
	var d := b - a
	var len_ := d.length()
	var fwd := d / len_
	var side := Vector3.RIGHT
	var up := side.cross(fwd).normalized()
	var n := int(len_ / 0.42)
	for k in n:
		var p := a + fwd * (0.3 + k * 0.42) + up * 0.02
		vbar(p - side * (width * 0.5 - 0.2), p + side * (width * 0.5 - 0.2), 0.05, &"steel_light", 0.03)
	for sg in [-1.0, 1.0]:
		var off: Vector3 = side * (float(sg) * (width * 0.5 - 0.06))
		vbar(a + off + up * 0.5, b + off + up * 0.5, 0.06, &"glass_dark", 0.85)
		vbar(a + off + up * 0.98, b + off + up * 0.98, 0.1, &"rubber", 0.07)
		vbar(a + off + up * 0.08, b + off + up * 0.08, 0.12, &"steel", 0.1)

# ---- gallery ring ---------------------------------------------------------------------------------------------------------
func _fascia_x(x0: float, x1: float, z: float, y: float, out: float) -> void:
	var xm := (x0 + x1) * 0.5
	vboxc(Vector3(xm, y - 0.5, z + out * 0.04), Vector3(x1 - x0, 1.1, 0.1), &"paint_white")
	vboxc(Vector3(xm, y + 0.02, z + out * 0.014), Vector3(x1 - x0, 0.05, 0.2), &"pipe_brass")

func _fascia_z(x: float, z0: float, z1: float, y: float, out: float) -> void:
	var zm := (z0 + z1) * 0.5
	vboxc(Vector3(x + out * 0.04, y - 0.5, zm), Vector3(0.1, 1.1, z1 - z0), &"paint_white")
	vboxc(Vector3(x + out * 0.02, y + 0.02, zm), Vector3(0.22, 0.05, z1 - z0), &"pipe_brass")

func _void_ring() -> void:
	var y := YG
	_fascia_z(-8.0, -27.0, -9.0, y, 1.0)
	_fascia_z(8.0, -27.0, -4.8, y, -1.0)
	_fascia_x(-8.0, 8.0, -27.0, y, 1.0)
	# The west gallery reaches farther into the atrium and overlooks the basement entrance.
	_fascia_x(-8.0, -3.4, -9.0, y, -1.0)
	_fascia_z(-3.4, -9.0, -4.8, y, 1.0)
	_fascia_x(-3.4, 8.0, -4.8, y, -1.0)
	railing(Vector3(-8, y, -9), Vector3(-3.4, y, -9))
	railing(Vector3(-3.4, y, -9), Vector3(-3.4, y, -4.8))
	railing(Vector3(-3.4, y, -4.8), Vector3(8, y, -4.8))
	for seg in [[-27.0, -24.25], [-21.75, -19.5], [-16.5, -15.0], [-12.2, -9.0]]:
		railing(Vector3(-8, y, seg[0]), Vector3(-8, y, seg[1]))
	for seg in [[-27.0, -22.5], [-20.0, -19.5], [-16.5, -10.6], [-7.8, -4.8]]:
		railing(Vector3(8, y, seg[0]), Vector3(8, y, seg[1]))
	railing(Vector3(-8, y, -27), Vector3(-2.4, y, -27))
	railing(Vector3(2.4, y, -27), Vector3(8, y, -27))
	hazard_scene(&"void", Vector3(0, y, -27.0), 0.0)
	_bridge(-13.6, -9.2, 1.4)
	_bridge(-18.0, -18.0, 1.5)
	# The rear crossing links the open rail ends and shortens the route between both stair banks.
	_bridge(-23.0, -21.25, 1.25)
	alt("rear bridge")

## Cut the rails at the gallery faces. Extend the rotated deck under both landings by the corner offset.
func _bridge(west: float, east: float, half_z: float) -> void:
	var a := Vector3(-8, YG, west)
	var b := Vector3(8, YG, east)
	var dir := a.direction_to(b)
	var lap := dir * absf(dir.z) * half_z
	var top := Vector3.UP * 0.006
	ramp(a - lap + top, b + lap + top, 2.0 * half_z * dir.x, &"steel_light", 0.35)
	for sg in [-1.0, 1.0]:
		var edge := Vector3(0, 0, float(sg) * half_z)
		railing(a + edge, b + edge)
		var beam := edge + Vector3.DOWN * 0.56
		vbar(a + beam, b + beam, 0.14, &"steel", 0.44)
		vbar(a + beam + Vector3.DOWN * 0.2, b + beam + Vector3.DOWN * 0.2, 0.2, &"trim", 0.08)
		for t in [0.2, 0.8]:
			var foot := a.lerp(b, t) + edge
			var ceiling := YT - 0.35 if foot.z >= -24 and foot.z <= -21 else 11.5
			vbar(foot, Vector3(foot.x, ceiling, foot.z), 0.06, &"steel")

func _gantry() -> void:
	floor_(-14.5, 14.5, -24.0, -21.0, YT, &"steel_light", 0.35)
	railing(Vector3(-14.5, YT, -24.0), Vector3(14.5, YT, -24.0))
	railing(Vector3(-11.4, YT, -21.0), Vector3(11.4, YT, -21.0))
	railing(Vector3(-14.5, YT, -21.0), Vector3(-13.8, YT, -21.0))
	railing(Vector3(13.8, YT, -21.0), Vector3(14.5, YT, -21.0))
	vbox(Vector3(0, YT - 0.95, -22.5), Vector3(22.0, 0.6, 0.14), &"steel")
	for x in [-11.0, -5.5, 0.0, 5.5, 11.0]:
		vbox(Vector3(x, YT - 0.6, -22.5), Vector3(0.14, 0.3, 2.9), &"steel")
	# roof beams with the grapple anchors
	for z in [-12.5, -18.0, -25.5, -31.0]:
		boxc(Vector3(0, 10.7, z), Vector3(29.0, 0.5, 0.5), &"steel", false, false)
		vboxc(Vector3(0, 10.4, z), Vector3(29.0, 0.1, 1.0), &"steel")
	for p in [Vector3(-6, 10.35, -12.5), Vector3(6, 10.35, -12.5), Vector3(-6, 10.35, -18.0), Vector3(6, 10.35, -18.0), Vector3(0, 10.35, -31.0), Vector3(0, 10.35, -25.5)]:
		anchor(p)
		vcyl(p + Vector3(0, 0.0, 0), 0.12, 0.2, &"steel", 8)

# ---- basement -------------------------------------------------------------------------------------------------------------
func _basement() -> void:
	for s in [-1.0, 1.0]:
		wall_x(s * 3.25, -35.5, -0.5, YB, -0.5, [-9.0, -21.0, -33.0], &"concrete_dark", 0.5, false)
		for dz in [-9.0, -21.0, -33.0]:
			for sg in [-1.0, 1.0]:
				vbox(Vector3(s * 3.25, YB, dz + sg * 1.6), Vector3(0.7, 3.5, 0.2), &"steel")
	for p in [Vector2(-9, -7), Vector2(-9, -19), Vector2(-9, -30), Vector2(9, -7), Vector2(9, -19), Vector2(9, -30)]:
		pillar(Vector3(p.x, YB, p.y), 4.0, 0.8, &"concrete")
		vbox(Vector3(p.x, YB, p.y), Vector3(1.0, 0.3, 1.0), &"concrete_dark")
		vbox(Vector3(p.x, -0.9, p.y), Vector3(1.0, 0.4, 1.0), &"concrete_dark")
	# corridor: ceiling light strips, floor stripe, pipe runs
	for z in [-5.0, -13.0, -21.0, -28.0, -33.5]:
		vbox(Vector3(0, -0.56, z), Vector3(0.35, 0.06, 2.2), &"lamp_white")
	for sx in [-1.0, 1.0]:
		vbox(Vector3(sx * 2.6, YB, -18.0), Vector3(0.12, 0.015, 32.0), &"paint_yellow")
	vpipe(Vector3(2.3, -1.2, -2.0), Vector3(2.3, -1.2, -34.0), 0.13, &"pipe_brass")
	vpipe(Vector3(-2.2, -1.0, -2.0), Vector3(-2.2, -1.0, -34.0), 0.08, &"steel_light")
	for z in [-6.0, -14.0, -22.0, -30.0]:
		vbar(Vector3(-2.6, -0.5, z), Vector3(-2.6, -1.2, z), 0.05, &"steel", 0.05)
		vbar(Vector3(2.6, -0.5, z), Vector3(2.6, -1.2, z), 0.05, &"steel", 0.05)
		vbar(Vector3(-2.62, -1.0, z), Vector3(-2.2, -1.0, z), 0.05, &"steel", 0.05)          # they carry the two pipes
		vbar(Vector3(2.62, -1.2, z), Vector3(2.3, -1.2, z), 0.05, &"steel", 0.05)
	_plant_room()
	anchor(Vector3(0, -0.9, -14.0))
	anchor(Vector3(0, -0.9, -28.0))

## West: generator bank, tank, cabinets, barrels, shallow water. East: shelving and stacks.
func _plant_room() -> void:
	if bare:                                                     # chunks/places/ furnishes the cellar, only its lamps stay
		for x: float in [-9.0, 9.0]:
			for z: float in [-12.0, -24.0, -32.0]:
				vbox(Vector3(x, -0.56, z), Vector3(5.0, 0.06, 0.3), &"lamp_dim")
		return
	var gb := Vector3(-13.2, YB, -14.0)
	cover_col(gb, Vector3(1.5, 1.2, 4.6))
	vbox(gb, Vector3(1.5, 0.2, 4.6), &"concrete")
	for z in [-12.4, -14.0, -15.6]:
		prop("res://assets/models/env/industrial/generator_portable.glb", Vector3(-13.2, YB + 0.2, z), PI * 0.5, 1.8)
	vbox(Vector3(-13.2, YB + 1.2, -14.0), Vector3(1.5, 0.08, 4.6), &"steel")
	_tank(Vector3(-8.0, YB, -26.5), 1.25, 3.4)
	colbox(Vector3(-14.2, YB, -22.0), Vector3(0.6, 1.12, 3.0))
	for z in [-23.0, -21.0]:
		prop("res://assets/models/env/industrial/electrical_cabinet_wide.glb", Vector3(-14.2, YB, z), PI * 0.5, 1.0)
	vbox(Vector3(-14.4, YB + 1.12, -22.0), Vector3(0.1, 1.5, 3.4), &"steel")
	cover_col(Vector3(-5.5, YB, -30.5), Vector3(1.6, 0.95, 1.4))
	for p in [Vector2(-5.9, -30.9), Vector2(-5.1, -30.9), Vector2(-5.5, -30.2)]:
		prop("res://assets/models/env/containers/barrel_steel_blue.glb", Vector3(p.x, YB, p.y), 0.0, 1.0)
	vbox(Vector3(-8.5, YB, -17.5), Vector3(6.0, 0.05, 7.0), &"puddle")
	# store room (east): shelving, stacks
	colbox(Vector3(14.0, YB, -15.5), Vector3(1.0, 1.9, 4.2))
	for z in [-14.4, -16.6]:
		prop("res://assets/models/env/industrial/rack_worn_metal.glb", Vector3(14.0, YB, z), -PI * 0.5, 1.2)
	vbox(Vector3(14.4, YB, -15.5), Vector3(0.1, 2.3, 4.6), &"steel")
	_stack(Vector3(9.8, YB, -12.5), 1.6, 1.3, 1.6)
	_stack(Vector3(11.0, YB, -27.5), 1.6, 1.1, 2.4)
	colbox(Vector3(13.8, YB, -31.5), Vector3(1.0, 2.14, 3.4))
	prop("res://assets/models/env/industrial/shelf_steel_frame.glb", Vector3(13.4, YB, -30.6), -PI * 0.5, 1.4)
	prop("res://assets/models/env/industrial/shelf_steel_frame.glb", Vector3(13.4, YB, -32.2), -PI * 0.5, 1.4)
	for z in [-12.0, -24.0, -32.0]:
		vbox(Vector3(9.0, -0.56, z), Vector3(10.0, 0.06, 0.4), &"lamp_dim")
	vbox(Vector3(-9.0, -0.56, -12.0), Vector3(6.0, 0.06, 0.4), &"lamp_dim")
	vbox(Vector3(-9.0, -0.56, -32.0), Vector3(6.0, 0.06, 0.4), &"lamp_dim")

func _tank(base: Vector3, r: float, h: float) -> void:
	cover_col(base, Vector3(r * 2.0, h, r * 2.0))
	vcyl(base, r, h, &"steel_light", 14)
	for k in [0.35, 1.6, 2.9]:
		vcyl(base + Vector3(0, k, 0), r + 0.05, 0.12, &"steel", 14)
	vpipe(base + Vector3(0, h, 0), base + Vector3(0, -0.5 + 4.0, 0), 0.15, &"pipe_brass")
	# The outlet runs over a valve into the floor instead of ending in the air.
	vpipe(base + Vector3(r, 0.5, 0), base + Vector3(r + 1.2, 0.5, 0), 0.1, &"steel")
	vpipe(base + Vector3(r + 1.2, 0.58, 0), base + Vector3(r + 1.2, 0, 0), 0.1, &"steel")
	vcyl(base + Vector3(r + 1.2, 0, 0), 0.19, 0.05, &"trim", 12)
	ChunkDress.valve(self, base + Vector3(r + 0.6, 0.58, 0), Vector3.UP, 0.13)

func _stack(base: Vector3, w: float, h: float, d: float) -> void:
	cover_col(base, Vector3(w, h, d))
	vbox(base, Vector3(w, 0.15, d), &"wood")
	var nx := 2
	var nz := maxi(2, int(d / 0.8))
	for i in nx:
		for k in nz:
			prop("res://assets/models/env/containers/cardboard_box.glb",
				base + Vector3(-w * 0.25 + i * w * 0.5, 0.15, -d * 0.5 + (k + 0.5) * d / nz), 0.0, 1.8)
	vbox(base + Vector3(0, 0.15, 0), Vector3(w - 0.1, h - 0.15, d - 0.1), &"wood")

# ---- storefront rooms (ground, both sides) ------------------------------------------------------------------------------------
func _rooms() -> void:
	for s in [-1.0, 1.0]:
		var x0: float = minf(s * 9.5, s * 14.5)
		var x1: float = maxf(s * 9.5, s * 14.5)
		wall_z(-17.0, x0, x1, 0.0, 4.6, [s * 12.0], &"lab", 0.4, false)
		# Leave an axial passage through both shop bays, with the original lateral entrances intact.
		var opening_x: float = s * 11.72
		for edge in [-10.0, -24.0]:
			# The lobby flight ends half a metre before the west shop: its door stands beside the flight, not behind it.
			var beside: bool = s < 0.0 and edge > -17.0
			var door_x := -10.4 if beside else opening_x
			var door_w := 1.3 if beside else 2.45
			wall_z(edge, x0, x1, 0, 4.6, [door_x], &"lab", 0.4, false, door_w, 3.2)
			var front := 1.0 if edge > -17 else -1.0
			ChunkDress.door_surround(self, door_x, edge + front * 0.2, front, 0, door_w, 3.2)
		vbox(Vector3(opening_x - s * 0.9, 0.031, -17), Vector3(0.06, 0.006, 13.42), &"paint_white")
		_storefront(s, -17.0, -10.0, -13.5, s < 0.0)
		_storefront(s, -24.0, -17.0, -20.5, s > 0.0)
		# carpet, ceiling strips
		vbox(Vector3(s * 12.0, 0.0, -13.5), Vector3(4.6, 0.03, 6.5), &"rubber")
		vbox(Vector3(s * 12.0, 0.0, -20.5), Vector3(4.6, 0.03, 6.5), &"rubber")
		for z in [-13.5, -20.5]:
			vbox(Vector3(s * 12.0, 4.57, z), Vector3(0.4, 0.03, 4.5), &"lamp_warm")
	_shop_goods()
	alt("shop aisles")

## The parcel counter draws from two high-bay racks behind the splayed shop fronts.
func _shop_goods() -> void:
	if bare:
		return
	for side in [-1.0, 1.0]:
		var yaw := PI if side > 0 else 0.0
		prop_cover(Vector3(side * 13.63, 0, -13.3), &"rack_bay_loaded", Vector3(1.292, 4.5, 2.86), yaw, true)
		prop_cover(Vector3(side * 13.63, 0, -19.9), &"storage_cart", Vector3(1.1, 1.38, 1.6), yaw, true)
		var bench := Vector3(side * 13.73, 0, -22.45)
		colbox(bench, Vector3(0.94, 1.05, 2.43))
		ChunkDress.bevel_box(self, bench + Vector3.UP * 0.48, Vector3(0.88, 0.96, 2.32), &"panel_blue")
		ChunkDress.bevel_box(self, bench + Vector3.UP, Vector3(0.94, 0.1, 2.43), &"trim_light")
		ChunkDress.kit_uniform(self, &"tool_chest" if side > 0 else &"plastic_crate", bench + Vector3.UP * 1.05, 1.0, -side * PI * 0.5)
	prop_cover(Vector3(13.45, 0, -11.15), &"hand_truck", Vector3(0.59, 1.4, 0.69))

func _storefront(s: float, z0: float, z1: float, dc: float, recessed: bool) -> void:
	var xf := s * 9.5
	var hall := -s
	var step := 0.85 if recessed else 0.0
	var jamb := xf + s * step
	# The glass stays on the straight bays. Solid splayed returns frame a clear 3 m entrance.
	# Stop at each partition's inside face. wall_z already fills the outer 20 cm.
	const RETURN := 0.2
	box(Vector3(xf, 3.5, dc), Vector3(0.4, 1.1, z1 - z0 - 2 * RETURN), &"lab")
	if recessed:
		box(Vector3((xf + jamb + s * RETURN) * 0.5, 3.5, dc), Vector3(step - RETURN, 1.1, 3.0), &"lab")
		for side in [-1.0, 1.0]:
			var edge := Vector3(xf, 4.6, dc + side * (1.5 + step))
			var inset := Vector3(jamb, 4.6, dc + side * 1.5)
			ramp(edge, inset, 0.22, &"brick", 4.6)
			vbar(edge + Vector3.DOWN * 4.5, inset + Vector3.DOWN * 4.5, 0.25, &"trim", 0.2)
	for seg in [[z0 + RETURN, dc - 1.5 - step], [dc + 1.5 + step, z1 - RETURN]]:
		var len_: float = seg[1] - seg[0]
		var zc: float = (seg[0] + seg[1]) * 0.5
		box(Vector3(xf, 0, zc), Vector3(0.4, 0.9, len_), &"concrete_dark")
		glass(Vector3(xf, 2.2, zc), Vector3(0.12, 2.6, len_))
		# BreakableGlass builds its own four perimeter members. Only the center post is static.
		vbox(Vector3(xf, 0.9, zc), Vector3(0.16, 2.6, 0.06), &"steel")
	for sg in [-1.0, 1.0]:
		vbox(Vector3(jamb + hall * 0.045, 0, dc + sg * 1.6), Vector3(0.38, 3.5, 0.24), &"steel")
	vbox(Vector3(jamb + hall * 0.04, 3.55, dc), Vector3(0.3, 0.1, 3.4), &"steel")
	var sign_mat: StringName = &"lamp_warm" if s < 0.0 else &"lamp_white"
	vboxc(Vector3(xf + hall * 0.26, 4.05, dc), Vector3(0.12, 0.44, 3.72), &"trim")
	for offset in [-0.88, 0.88]:
		vboxc(Vector3(xf + hall * 0.34, 4.05, dc + offset), Vector3(0.04, 0.21, 1.68), sign_mat)

func _counter(x: float, z: float, w: float, d: float, mat: StringName) -> void:
	cover_col(Vector3(x, 0, z), Vector3(w, 1.05, d))
	ChunkDress.bevel_box(self, Vector3(x, 0.5, z), Vector3(w, 1, d), &"trim", 0.055)
	ChunkDress.bevel_box(self, Vector3(x, 1.02, z), Vector3(w + 0.13, 0.10, d + 0.12), &"steel_light")
	for i in 3:
		var pos := Vector3(x + (i - 1) * (w - 0.21) / 3.0, 0.55, z + d * 0.5)
		ChunkDress.bevel_box(self, pos, Vector3((w - 0.3) / 3.0, 0.68, 0.05), mat, 0.019)
		vboxc(pos + Vector3(0, 0.21, 0.033), Vector3(0.23, 0.03, 0.04), &"trim_light")

# ---- central hall# ---- central hall: planters, kiosks, lobby and north zone ----------------------------------------------------------------
func _planter(plants: Vegetation, x: float, z: float, w: float, d: float, h: float) -> void:
	cover_col(Vector3(x, 0, z), Vector3(w, h, d))
	vbox(Vector3(x, 0, z), Vector3(w - 0.1, 0.09, d - 0.1), &"trim")
	ChunkDress.bevel_box(self, Vector3(x, h * 0.5 - 0.005, z), Vector3(w, h - 0.19, d), &"concrete", 0.07)
	ChunkDress.bevel_box(self, Vector3(x, h - 0.05, z), Vector3(w + 0.1, 0.1, d + 0.1), &"trim", 0.034)
	vbox(Vector3(x, h, z), Vector3(w - 0.3, 0.02, d - 0.3), &"concrete_wet")
	var bed := Rect2(x - w * 0.5 + 0.35, z - d * 0.5 + 0.35, w - 0.7, d - 0.7)
	plants.patch(bed, h + 0.02, w * d, {&"fern": 2.0, &"bush": 1.0})
	if d < 1.5:
		plants.line(Vector3(x - 1, h + 0.02, z), Vector3(x + 1, h + 0.02, z), 2, 0.12, {&"bush": 1.0})

## A staffed window and a dispatch rack share a canopy. Sight lines cross the open counter.
func _parcel_desk() -> void:
	var x := -3.96
	var z := -13.94
	var blue := &"panel_blue"
	_counter(x, z, 4.38, 0.88, blue)
	var shelf := Vector3(-4.83, 0, -16.57)
	cover_col(shelf, Vector3(2.42, 0.87, 0.68))
	ChunkDress.bevel_box(self, shelf + Vector3.UP * 0.435, Vector3(2.42, 0.87, 0.68), &"paint_green")
	for i in 3:
		var plinth := shelf + Vector3.UP * (0.87 + i * 0.505)
		vbox(plinth, Vector3(2.56, 0.04, 0.72), &"trim_light")
		if i == 2:
			continue
		for j in 3:
			if j == i * 2:
				continue
			var parcel := plinth + Vector3((j - 1) * 0.71, 0.04, 0)
			ChunkDress.kit_uniform(self, &"cardboard_box" if j != 1 else &"plastic_crate", parcel, 1.0)
	for dx in [-1.23, 1.23]:
		var upright := shelf + Vector3(dx, 0.87, -0.3)
		vbox(upright, Vector3(0.06, 1.05, 0.08), &"trim")
	# The window jambs support the canopy without closing the aisle to the right.
	for dx in [-2.08, 2.08]:
		for dz in [-0.16, -2.91]:
			var bottom := 1.07 if dz > -1 else 0.0
			var post := Vector3(x + dx, bottom, z + dz)
			box(post, Vector3(0.12, 2.63 - bottom, 0.12), &"trim")
			vbar(Vector3(post.x, 2.26, post.z), Vector3(post.x, 2.63, post.z + (0.38 if dz < -1 else -0.38)), 0.06, &"trim_light")
	var roof := Vector3(x, 2.75, -15.36)
	colbox(roof - Vector3.UP * 0.12, Vector3(4.79, 0.24, 3.78))
	ChunkDress.bevel_box(self, roof, Vector3(4.79, 0.24, 3.78), blue, 0.082)
	ChunkDress.bevel_box(self, roof + Vector3(0, -0.082, 1.84), Vector3(4.82, 0.31, 0.24), &"trim")
	vboxc(roof + Vector3(0, -0.253, 1.84), Vector3(3.75, 0.045, 0.14), &"lamp_warm")
	for dx in [-1.6, -1.35, -1.1]:
		vbar(roof + Vector3(dx, -0.16, 1.972), roof + Vector3(dx + 0.09, 0, 1.972), 0.068, &"paint_white", 0.025)
	var scale_top := Vector3(x + 0.79, 1.07, z)
	vbox(scale_top, Vector3(0.94, 0.07, 0.68), &"trim_light")
	ChunkDress.kit_uniform(self, &"cardboard_box", scale_top + Vector3.UP * 0.07, 1.0)
	var terminal := Vector3(x - 1.36, 1.07, z)
	vbox(terminal, Vector3(0.33, 0.06, 0.23), &"trim")
	vbox(terminal, Vector3(0.07, 0.32, 0.08), &"trim")
	ChunkDress.bevel_box(self, terminal + Vector3.UP * 0.38, Vector3(0.54, 0.36, 0.095), &"trim")
	vboxc(terminal + Vector3(0, 0.38, 0.052), Vector3(0.48, 0.29, 0.012), &"glass_dark")
	light(Vector3(x, 2.24, -13.36), 6.4, 2.4, Color(1.0, 0.67, 0.37))
	prop_cover(Vector3(-5.65, 0, -17.69), &"hand_truck", Vector3(0.59, 1.4, 0.69))
	ChunkDress.stain(self, x, -12.98, 3.1, 0.96)

## The joined parcel lockers form low, stepped cover at the return aisle.
func _lockers() -> void:
	for i in 3:
		var p := Vector3(1.99 + i * 0.79, 0, -24.44)
		var tiers := 2 if i == 0 else 3
		var h := 0.3 + tiers * 0.62
		cover_col(p, Vector3(0.79, h, 0.97))
		ChunkDress.bevel_box(self, p + Vector3.UP * h * 0.5, Vector3(0.79, h, 0.97), &"trim")
		for j in tiers:
			var door := p + Vector3(0, 0.5 + j * 0.62, 0.492)
			var finish := &"paint_green" if (i + j) % 3 != 0 else &"paint_blue"
			ChunkDress.bevel_box(self, door, Vector3(0.735, 0.57, 0.056), finish, 0.022)
			vboxc(door + Vector3(-0.2, 0, 0.033), Vector3(0.18, 0.058, 0.02), &"trim")
			vboxc(door + Vector3(-0.2, 0.03, 0.05), Vector3(0.19, 0.02, 0.04), &"trim_light")
	prop_cover(Vector3(4.94, 0, -24.6), &"storage_cart", Vector3(1.6, 1.38, 1.1))
	prop_cover(Vector3(5.8, 0, -31.4), &"conveyor_3m_loaded", Vector3(1.11, 1.265, 3.0), 0.0, true)
	prop_cover(Vector3(5.8, 0, -33.63), &"pallet_boxes_open", Vector3(1.212, 0.741, 0.815))

func _columns() -> void:
	for sx in [-8.0, 8.0]:
		for z in [-10.0, -16.0, -22.5]:
			pillar(Vector3(sx, 0, z), 4.6, 0.6, &"concrete")
			vbox(Vector3(sx, 0, z), Vector3(0.8, 0.25, 0.8), &"concrete_dark")
			vbox(Vector3(sx, 4.2, z), Vector3(0.8, 0.4, 0.8), &"concrete_dark")

func _hall() -> void:
	_columns()
	if bare:
		_broken_floor()
		return
	# Keep both edges of the marked aisle clear all the way to the exit.
	_parcel_desk()
	_lockers()
	var plants := Vegetation.new(self)
	_planter(plants, -6.2, -23.0, 3.2, 3.0, 1.1)
	_planter(plants, 6.2, -21.25, 3.2, 2.5, 1.1)
	_planter(plants, -6.93, -14.46, 1.14, 3.21, 0.72)
	_planter(plants, -4.5, -6.0, 3.0, 1.2, 1.0)
	_planter(plants, -3.2, -34.0, 1.6, 1.6, 0.9)
	_planter(plants, 3.2, -34.0, 1.6, 1.6, 0.9)
	plants.finish()
	_counter(-6.0, -31.0, 4.0, 1.3, &"panel_green")
	ChunkDress.kit_uniform(self, &"plastic_crate", Vector3(-5.3, 1.07, -31.0), 1.0)
	for p in [Vector3(-9.0, 0, -29.0), Vector3(8.2, 0, -28.5)]:
		prop("res://assets/models/env/containers/trash_can_metal.glb", p, 0.0, 1.0)
		colbox(p, Vector3(0.8, 0.9, 0.6))
	_broken_floor()

## G3: rebar, slab teeth, barriers, rubble.
func _broken_floor() -> void:
	colbox(Vector3(5.9, 0, -17.2), Vector3(1.57, 1.11, 0.44))
	prop("res://assets/models/env/street/concrete_barrier.glb", Vector3(5.9, 0, -17.2), 0.0, 1.0)
	colbox(Vector3(3.3, 0, -14.7), Vector3(0.44, 1.11, 1.57))
	prop("res://assets/models/env/street/concrete_barrier.glb", Vector3(3.3, 0, -14.7), PI * 0.5, 1.0)
	for k in 5:
		var rx := 4.5 + k * 0.7
		vbar(Vector3(rx, -0.3, -12.95), Vector3(rx + 0.15, 0.5, -13.4), 0.025, &"rust", 0.025)
		vbar(Vector3(rx + 0.2, -0.3, -16.55), Vector3(rx + 0.05, 0.4, -16.1), 0.025, &"rust", 0.025)
	boxx(Transform3D(Basis(Vector3(0.3, 0, 1).normalized(), 0.45), Vector3(5.0, -0.25, -13.45)), Vector3(1.2, 0.2, 0.9), &"concrete_dark")
	boxx(Transform3D(Basis(Vector3(1, 0, 0.2).normalized(), -0.4), Vector3(7.0, -0.3, -16.12)), Vector3(1.0, 0.2, 0.8), &"concrete_dark")
	vboxc(Vector3(7.6, 0.08, -13.0), Vector3(0.6, 0.16, 0.5), &"concrete_dark", Basis(Vector3.UP, 0.6))
	vboxc(Vector3(4.0, 0.08, -16.7), Vector3(0.5, 0.16, 0.6), &"concrete_dark", Basis(Vector3.UP, -0.4))
	for sg in [Vector3(4.2, 0.9, -13.0), Vector3(7.6, 0.9, -13.0)]:
		vbar(sg, sg + Vector3(0, 0, -3.5), 0.055, &"paint_yellow")
		for end in [0.0, -3.5]:
			var foot: Vector3 = sg + Vector3(0, -0.9, end)
			vbox(foot, Vector3(0.23, 0.05, 0.23), &"steel")
			vbox(foot, Vector3(0.07, 0.95, 0.07), &"paint_yellow")

## Freight exchange. A hoist passes through the west gallery and a sorting room opens onto the east aisle.
func _dispatch() -> void:
	var well := [Vector3(-10.4, YG, -37.4), Vector3(-2.8, YG, -37.4),
			Vector3(-2.8, YG, -44.75), Vector3(-10.4, YG, -44.75)]
	for i in well.size():
		var a: Vector3 = well[i]
		var b: Vector3 = well[(i + 1) % well.size()]
		railing(a, b)
		vbar(a + Vector3.DOWN * 0.26, b + Vector3.DOWN * 0.26, 0.13, &"hazard", 0.42)
		pillar(a - Vector3.UP * YG, 4.65, 0.38, &"steel")
	if bare:
		for x: float in [-1.0, 1.0]:
			light(Vector3(x * 6.0, 3.6, -41), 11, 1.8)
		slot(Vector3(-11.6, 0, -40.5), &"flank")
		slot(Vector3(11.8, 0, -41.5), &"ground")
		slot(Vector3(4, YG, -42), &"elevated")
		slot(Vector3(-4.8, YB, -43), &"flank")
		wall_x(5.2, -47.5, -38, 0, 4.6, [-45.3, -40.2], &"wood_old", 0.32, false)
		wall_z(-38, 5.2, 14.5, 0, 4.6, [11.8], &"wood_old", 0.32, false)
		return
	# Roof-mounted runway rails, a transverse trolley and a suspended spreader above a pallet.
	for x in [-10.0, -3.2]:
		for z in [-37.0, -41.3, -46.6]:
			vbox(Vector3(x, 10.1, z), Vector3(0.18, 1.4, 0.2), &"steel")
		vbox(Vector3(x, 9.7, -41.8), Vector3(0.24, 0.44, 11.4), &"steel_light")
	vbox(Vector3(-6.6, 9.2, -41.3), Vector3(7.4, 0.5, 0.42), &"paint_red")
	box(Vector3(-6.6, 8.6, -41.3), Vector3(1.7, 0.6, 0.75), &"steel")
	anchor(Vector3(-6.6, 8.56, -41.3))
	for x in [-7.2, -6.0]:
		vpipe(Vector3(x, 8.6, -41.3), Vector3(x, 3.35, -41.3), 0.035, &"cable", 6)
	box(Vector3(-6.6, 3.15, -41.3), Vector3(2.1, 0.2, 0.42), &"hazard")
	prop_cover(Vector3(-6.6, 0, -41.3), &"pallet_boxes", Vector3(1.5, 1.25, 1.02))
	wall_x(5.2, -47.5, -38, 0, 4.6, [-45.3, -40.2], &"panel_blue", 0.32, false)
	wall_z(-38, 5.2, 14.5, 0, 4.6, [11.8], &"brick", 0.32, false)
	ChunkDress.window(self, Vector3(5.04, 2.1, -42.75), 1.6, 1.5, Vector3.LEFT)
	prop_cover(Vector3(8.7, 0, -41.2), &"conveyor_3m_loaded", Vector3(1.11, 1.265, 3), 0.0, true)
	prop_cover(Vector3(8.7, 0, -44.2), &"conveyor_3m", Vector3(1.11, 0.933, 3), 0.0, true)
	prop_cover(Vector3(11.9, 0, -45.6), &"storage_cart", Vector3(1.6, 1.38, 1.1))
	# Continue both service pipes into the basement plant instead of ending at the old wall.
	for x in [-2.2, 2.3]:
		var y := -1.0 if x < 0 else -1.2
		var side := signf(x)
		var mat := &"steel_light" if x < 0 else &"pipe_brass"
		ChunkDress.pipe_collars(self, Vector3(x, y, -34), Vector3(x, y, -42), 0.12, mat)
		ChunkDress.pipe_collars(self, Vector3(x, y, -42), Vector3(side * 8, y, -42), 0.12, mat)
		for at: Vector3 in [Vector3(x, y, -36), Vector3(x, y, -40), Vector3(side * 5.2, y, -42)]:
			vbar(at, Vector3(at.x, -0.48, at.z), 0.04, &"steel")
		_tank(Vector3(side * 8, YB, -42), 1.35, 3.3)
		vpipe(Vector3(side * 8, y, -42), Vector3(side * 8, -0.5, -42), 0.15, mat)
		var elbow := Vector3(_exit_x + side * 1.58, _dy + 0.006, -44.86)
		vbar(Vector3(side * 1.58, _dy + 0.006, -36.25), elbow, 0.1, &"paint_yellow", 0.01)
		vbar(elbow, Vector3(elbow.x, elbow.y, -47.05), 0.1, &"paint_yellow", 0.01)
	for p in [Vector3(0, -0.56, -41), Vector3(0, 4.54, -41), Vector3(10, 4.54, -42), Vector3(0, 11.44, -41)]:
		vbox(p, Vector3(0.42, 0.06, 3.4), &"lamp_cool_dim")
	light(Vector3(-5, 7.8, -41), 14.0, 2.5, Color(1.0, 0.82, 0.64))
	light(Vector3(0, -1.1, -41), 12, 1.9, Color(0.75, 0.86, 1.0))
	light(Vector3(6, 3.9, -42), 12, 1.8)
	slot(Vector3(-12, 0, -40.5), &"flank")
	slot(Vector3(11.8, 0, -41.5), &"ground")
	slot(Vector3(4, YG, -42), &"elevated")
	slot(Vector3(-4.8, YB, -43), &"flank")

## Shallow fittings on the existing end wall. The two painted lanes and door opening stay clear.
func _dispatch_exit() -> void:
	var face := -L + 0.5
	var rising := _dy == YG
	var enamel := &"paint_red" if rising else &"panel_blue"
	ChunkDress.door_surround(self, _exit_x, face, 1.0, _dy, DOOR_W, DOOR_H, false)
	for side: float in [-1, 1]:
		var edge := _exit_x + side * 1.85
		var span := absf(side * 14.5 - edge)
		var foot := Vector3(edge + side * span * 0.5, _dy, face)
		vbox(foot + Vector3.BACK * 0.05, Vector3(span, 1.04, 0.10), enamel)
		vbox(foot + Vector3(0, 1.04, 0.06), Vector3(span, 0.07, 0.13), &"steel_light")
		vbox(foot + Vector3(0, 0, 0.12), Vector3(span, 0.16, 0.055), &"trim")
		# Painted jambs visible across the gallery or through the pipework.
		var strip := Vector3(edge + side * 0.26, _dy, face + 0.08)
		vbox(strip, Vector3(0.52, 3.8, 0.16), enamel)
		vbox(strip + Vector3(0, 0.32, 0.09), Vector3(0.44, 0.86, 0.035), &"hazard")
	_route_badges(face)
	if rising:
		# The crane operator's two observation windows overlook the hoist.
		for x: float in [-5.62, -0.46]:
			ChunkDress.bay_window(self, Vector3(x, YG + 2.24, face), 4.65, 1.86, Vector3.BACK, int(absf(x) * 2))
		vbox(Vector3(-3.04, YG + 3.47, face + 0.32), Vector3(10.72, 0.22, 0.65), &"trim")
		vbox(Vector3(-3.04, YG + 3.52, face + 0.66), Vector3(10.72, 0.12, 0.04), enamel)
		for x: float in [-7.96, -3.04, 1.88]:
			vbar(Vector3(x, YG + 4.21, face), Vector3(x, YG + 3.66, face + 0.6), 0.065, &"steel")
		ChunkDress.truss_span(self, -8.55, 8.55, face + 0.18, 10.96, 1.28)
		# The parcel desk's blue canopy, warm underside and slashes repeat above the exit.
		var hood := Vector3(_exit_x, YG + 4.27, face + 0.51)
		ChunkDress.bevel_box(self, hood, Vector3(5.0, 0.34, 1.02), &"panel_blue", 0.07)
		vboxc(hood + Vector3(0, -0.18, 0.26), Vector3(3.84, 0.036, 0.14), &"lamp_warm")
		for dx: float in [-1.98, 1.98]:
			vbar(hood + Vector3(dx, 0.16, 0.32), hood + Vector3(dx, 1.1, -0.49), 0.07, &"steel")
		for dx: float in [-1.94, -1.6, -1.26]:
			vbar(hood + Vector3(dx, -0.1, 0.525), hood + Vector3(dx + 0.12, 0.1, 0.525), 0.084, &"paint_white", 0.035)
	else:
		# Three isolation valves and the return header in the plant room.
		var main := Vector3(0, YB + 3.18, face + 0.26)
		ChunkDress.pipe_collars(self, main + Vector3.LEFT * 2, main + Vector3.RIGHT * 8.55, 0.18, &"pipe_brass")
		vpipe(main + Vector3.LEFT * 2, main + Vector3(-2, 0, -0.26), 0.18, &"pipe_brass")
		for x: float in [-1.34, 0.48, 2.30]:
			var base := Vector3(x, YB, face + 0.26)
			ChunkDress.pipe_collars(self, base, base + Vector3.UP * 3.18, 0.14, &"steel_light")
			ChunkDress.valve(self, base + Vector3.UP * 1.55, Vector3.BACK, 0.39)
			vcyl(base, 0.27, 0.18, &"trim", 12)
			vcyl(base + Vector3.UP * 2.61, 0.15, 0.18, &"paint_yellow", 12)
			_pressure_dial(base + Vector3.UP * 2.32, x * 0.51)
		for x: float in [4.24, 6.62]:
			var panel := Vector3(x, YB + 1.94, face + 0.08)
			vboxc(panel, Vector3(2.16, 1.4, 0.16), &"trim")
			for j in 7:
				vboxc(panel + Vector3(0, j * 0.17 - 0.51, 0.11), Vector3(1.95, 0.06, 0.13), &"steel_light", Basis(Vector3.RIGHT, 0.36))

## Repeat the same enamel badge at the landings and on the destination wall.
## Local +Z faces the viewer. Keep all symbols in the static material batches.
func _route_badges(face: float) -> void:
	var rising := _dy == YG
	var side := 1.0 if rising else -1.0
	_floor_badge(Vector3(side * 11.59, _dy + 2.32, face), Basis.IDENTITY, 1.16)
	# Opposite side walls above the foot of the north flight and the lobby access.
	var wall_basis := Basis(Vector3.UP, -side * PI * 0.5)
	_floor_badge(Vector3(side * 14.5, 2.42, -32.22 if rising else -27.82), wall_basis, 0.69)
	if rising:
		# Guide the west approach around the hoist rather than toward its open well.
		_floor_badge(Vector3(-5.4, YG + 0.56, -37.38), Basis.IDENTITY, 0.48)
		var arrow := Vector3(-3.76, YG + 0.56, -37.29)
		vboxc(arrow - Vector3.BACK * 0.045, Vector3(1.34, 0.82, 0.1), &"trim")
		for side_y: float in [-1, 1]:
			vbar(arrow + Vector3(0.43, 0, 0.03), arrow + Vector3(0.08, side_y * 0.27, 0.03), 0.06, &"lamp_cool_dim", 0.1)
		vboxc(arrow + Vector3(-0.09, 0, 0.03), Vector3(0.84, 0.105, 0.068), &"lamp_cool_dim")
		_floor_badge(Vector3(14.5, 2.76, -3.72), wall_basis, 0.69)
		_floor_badge(Vector3(-14.5, 2.76, -3.72), Basis(Vector3.UP, PI * 0.5), 0.69)
	else:
		# A double-sided board hangs from the slab just before the east stair.
		# Keep it above head height and behind the apron beam.
		var plaque := Vector3(5.76, 3.34, -1.63)
		for dx: float in [-0.42, 0.72]:
			vbox(plaque + Vector3(dx, 0.39, 0), Vector3(0.048, 0.87, 0.048), &"steel")
		_floor_badge(plaque, Basis.IDENTITY, 0.56)
		_floor_badge(plaque, Basis(Vector3.UP, PI), 0.56)
		# Reassure a player descending here before the west plant comes into view.
		_floor_badge(Vector3(3.5, YB + 2.1, -12.56), Basis(Vector3.UP, PI * 0.5), 0.61)
		# The service corridor has an uninterrupted view of this suspended marker.
		var header := Vector3(0.0, YB + 3.26, -35.6)
		for dx: float in [-0.83, 0.83]:
			vbox(header + Vector3(dx, 0.42, 0.05), Vector3(0.045, 0.32, 0.045), &"steel")
		_floor_badge(header, Basis.IDENTITY, 0.61)

func _floor_badge(at: Vector3, axes: Basis, size: float) -> void:
	var rising := _dy == YG
	var trim := &"paint_red" if rising else &"panel_blue"
	var front := at + axes.z * 0.12
	vboxc(at + axes.z * 0.05, Vector3(3.72 * size, 1.72 * size, 0.1), &"trim", axes)
	vboxc(front, Vector3(1.63 * size, 1.56 * size, 0.05), trim, axes) # backing for the level
	var ink := front + axes.z * 0.047
	var u := axes.x * size
	var v := axes.y * size
	# Signed level, with a foot and flag so the numeral remains legible from the side.
	var one := ink + u * 0.38
	vboxc(one, Vector3(0.14 * size, 1.1 * size, 0.062), &"lamp_cool_dim", axes)
	vbar(one + v * 0.5, one - u * 0.24 + v * 0.29, 0.05, &"lamp_cool_dim", size * 0.135)
	vbar(one - v * 0.53 - u * 0.25, one - v * 0.53 + u * 0.25, 0.05, &"lamp_cool_dim", size * 0.126)
	var sign_center := ink - u * 0.36
	vbar(sign_center - u * 0.275, sign_center + u * 0.275, 0.047, &"lamp_cool_dim", size * 0.125)
	if rising:
		vboxc(sign_center, Vector3(0.125 * size, 0.56 * size, 0.06), &"lamp_cool_dim", axes)
	# A shipping carton or a gauge identifies the function without relying on colour.
	var symbol := at + axes.z * 0.122 - u * 1.31
	if rising:
		vboxc(symbol, Vector3(0.76 * size, 0.64 * size, 0.05), &"paint_white", axes)
		vboxc(symbol + axes.z * 0.034 + v * 0.16, Vector3(0.15 * size, 0.32 * size, 0.026), &"trim", axes)
	else:
		vpipe(symbol - axes.z * 0.03, symbol + axes.z * 0.025, size * 0.39, &"paint_white", 12)
		var pin := symbol + axes.z * 0.04
		vbar(pin - v * 0.12, pin + u * 0.2 + v * 0.2, 0.038, &"trim", size * 0.082)
	for i in 3:
		var chevron := at + axes.z * 0.12 + u * (1.04 + 0.23 * i)
		vbar(chevron - v * 0.2, chevron + u * 0.13 + v * 0.2, 0.044, &"paint_white", size * 0.1)

func _pressure_dial(at: Vector3, angle: float) -> void:
	var face := at + Vector3.BACK * 0.34
	vpipe(at, face, 0.074, &"pipe_brass")
	vpipe(face - Vector3.BACK * 0.1, face, 0.215, &"trim", 16)
	vpipe(face, face + Vector3.BACK * 0.02, 0.18, &"paint_white", 16)
	var hub := face + Vector3.BACK * 0.034
	for i in 5:
		var ray := Vector3.UP.rotated(Vector3.BACK, (i - 2) * 0.81)
		vbar(hub + ray * 0.124, hub + ray * 0.17, 0.018, &"trim")
	vbar(hub, hub + Vector3.UP.rotated(Vector3.BACK, angle) * 0.132, 0.024, &"paint_red")

# ---- dressing: wall trims, windows, skylights, ceiling ----------------------------------------------------------------
func _dress() -> void:
	for s in [-1.0, 1.0]:
		var xf: float = s * (HX - 0.5)
		for z in [-6.0, -12.0, -18.0, -24.0, -30.0, -36.0, -42.0]:
			vbox(Vector3(xf - s * 0.18, YB, z), Vector3(0.36, 16.0, 0.9), &"concrete_dark")
		for y in [YB, 0.0, YG]:
			vbox(Vector3(xf - s * 0.04, y, -L * 0.5), Vector3(0.08, 0.18, L - 1), &"paint_white")
		vbox(Vector3(xf - s * 0.08, 11.1, -L * 0.5), Vector3(0.16, 0.4, L - 1), &"paint_white")
		vbox(Vector3(xf - s * 0.02, 6.3, -L * 0.5), Vector3(0.04, 0.12, L - 1), &"steel")
		for zc in [-3.0, -9.0, -15.0, -21.0, -27.0, -33.0, -39.0, -45.0]:
			vbox(Vector3(xf - s * 0.02, 6.5, zc), Vector3(0.06, 4.2, 4.6), &"glass_dark")
			for k in [-2.2, 0.0, 2.2]:
				vbox(Vector3(xf - s * 0.06, 6.4, zc + k), Vector3(0.1, 4.4, 0.1), &"steel")
			for dz in [-1.1, 1.1]:
				for y in [6.4, 8.5, 10.6]:
					vbox(Vector3(xf - s * 0.06, y, zc + dz), Vector3(0.1, 0.1, 2.1), &"steel")
	# end walls trim
	for z in [-0.5, -L + 0.5]:
		var o := -1.0 if z > -1.0 else 1.0
		for y in [0.0, YG]:
			for side in [-1.0, 1.0]:
				var dx := _exit_x if z < -1 and y == _dy else 0.0
				var edge: float = dx + side * 1.7
				vbox(Vector3((edge + side * 14.5) * 0.5, y, z + o * 0.04), Vector3(absf(side * 14.5 - edge), 0.18, 0.08), &"paint_white")
		vbox(Vector3(0, 11.1, z + o * 0.08), Vector3(29.0, 0.4, 0.16), &"paint_white")
	for z in [-0.5, -L + 0.5]:
		var o := -1.0 if z > -1.0 else 1.0
		for x in [-9.0, 9.0]:
			vbox(Vector3(x, YB, z + o * 0.18), Vector3(0.9, 16.0, 0.36), &"concrete_dark")
	for z in [-5.0, -9.0, -14.0, -19.0, -24.0, -29.0, -33.5]:
		vbox(Vector3(0, 11.38, z), Vector3(29.0, 0.1, 0.12), &"steel_light")
	# ceiling lamp strips under the gallery slab (lobby, north zone, side aisles)
	for z in [-3.0, -30.0, -34.0]:
		vbox(Vector3(0, 4.46, z), Vector3(7.98, 0.14, 0.38), &"trim")
		for bay in [-3.0, -1.0, 1.0, 3.0]:
			vbox(Vector3(bay, 4.43, z), Vector3(1.86, 0.03, 0.18), &"lamp_warm")
	# Pipe pairs run between the entry wall and the gallery beam, mounted on steel saddles.
	for side in [-1.0, 1.0]:
		var x: float = side * 4.85
		var stop := -9.0 if side < 0 else -4.8
		for off in [-0.16, 0.16]:
			var px: float = x + off
			vpipe(Vector3(px, 4.32, -0.5), Vector3(px, 4.32, stop), 0.1, &"steel_light")
			vpipe(Vector3(px, 4.32, stop + 0.14), Vector3(px, 4.32, stop), 0.15, &"trim")
		for z in [-2.0, -4.0, -6.0, -8.0]:
			if z < stop:
				continue
			vbox(Vector3(x, 4.15, z), Vector3(0.82, 0.05, 0.12), &"trim")
			for off in [-0.36, 0.36]:
				vbox(Vector3(x + off, 4.2, z), Vector3(0.05, 0.4, 0.1), &"steel")
				var px: float = x + signf(off) * 0.16
				vpipe(Vector3(px, 4.32, z - 0.06), Vector3(px, 4.32, z + 0.06), 0.122, &"steel")
	# Recessed return grilles and expansion joints in the two gallery headers.
	for z in [-4.78, -26.88]:
		for x in [-6.0, -2.0, 2.0, 6.0]:
			if z > -5.0 and x < -3.4:
				continue
			vbox(Vector3(x, 3.96, z), Vector3(0.035, 0.64, 0.05), &"trim_light")
		for x in [-1.0, 3.25]:
			vbox(Vector3(x, 4.12, z), Vector3(1.75, 0.34, 0.06), &"trim")
			for row in 4:
				vbox(Vector3(x, 4.15 + row * 0.08, z + 0.04), Vector3(1.64, 0.03, 0.06), &"steel")
	for sx in [-8.6, 8.6]:
		for z in [-12.0, -26.0]:
			vbox(Vector3(sx, 4.57, z), Vector3(0.3, 0.03, 3.0), &"lamp_warm")
	# The staggered lintels and their dark reveals frame the apron's cool daylight.
	for side in [-1.0, 1.0]:
		var p := Vector3(side * 2.47, 0, -2.54)
		colbox(p, Vector3(0.42, 4.59, 0.49))
		ChunkDress.bevel_box(self, p + Vector3.UP * 2.29, Vector3(0.42, 4.58, 0.49), &"trim", 0.065)
		ChunkDress.bevel_box(self, p + Vector3.UP * 0.42, Vector3(0.5, 0.84, 0.54), &"paint_blue", 0.05)
		vbar(p + Vector3.UP * 3.26, p + Vector3(-side * 0.83, 4.31, 0), 0.16, &"trim_light", 0.18)
		vboxc(p + Vector3(-side * 0.213, 2.62, 0), Vector3(0.025, 1.4, 0.1), &"lamp_cool_dim")
	ChunkDress.bevel_box(self, Vector3(0, 4.43, -2.54), Vector3(4.75, 0.34, 0.36), &"trim")
	# exit and entry signs
	vbox(Vector3(_exit_x, _dy + 3.58, -L + 0.57), Vector3(3.42, 0.44, 0.14), &"trim")
	vbox(Vector3(_exit_x, _dy + 3.7, -L + 0.66), Vector3(2.6, 0.18, 0.04), &"lamp_cool")
	if _dy != 0.0:
		_dispatch_exit()
		# From the lobby, point to the northeast ascent or northwest descent.
		var dir := signf(_dy)
		var center := Vector3(0, 2.1, -L + 0.66)
		var tip := center + Vector3(0.55, 0.5, 0) * dir
		vboxc(center - Vector3(0, 0, 0.09), Vector3(2.4, 1.7, 0.14), &"trim")
		vbar(center - (tip - center), tip, 0.16, &"lamp_cool_dim", 0.08)
		vbar(tip, tip - Vector3(0.8 * dir, 0, 0), 0.16, &"lamp_cool_dim", 0.08)
		vbar(tip, tip - Vector3(0, 0.8 * dir, 0), 0.16, &"lamp_cool_dim", 0.08)
	vbox(Vector3(0, 3.75, -0.525), Vector3(1.4, 0.22, 0.07), &"lamp_red")
	# hanging lamps in the void
	for z: float in [-15.0, -27.0]:                                    # on a steel cable from wall to wall, the roof is open here
		vbar(Vector3(-HX + 0.4, 11.45, z), Vector3(HX - 0.4, 11.45, z), 0.045, &"steel")
	for p in [Vector3(-3.0, 11.45, -15.0), Vector3(3.0, 11.45, -15.0), Vector3(-3.0, 11.45, -27.0), Vector3(3.0, 11.45, -27.0)]:
		vbar(p, p - Vector3(0, 1.6, 0), 0.03, &"steel", 0.03)
		vcyl(p - Vector3(0, 2.0, 0), 0.55, 0.4, &"steel_light", 10, Basis.IDENTITY, 0.12)
		vcyl(p - Vector3(0, 2.0, 0), 0.5, 0.05, &"lamp_warm", 10)
	# gallery benches and the cabinet
	_bench(-11.5, YG, -26.0, 2.4)
	_bench(11.5, YG, -24.5, 2.4)
	_bench(-4.0, YG, -31.0, 2.6)
	_bench(4.0, YG, -31.0, 2.6)
	_bench(-6.0, YG, -6.7, 2.6)
	_bench(5.5, YG, -2.7, 2.6)
	hazard_scene(&"electric", Vector3(-14.275, YG, -19.5), PI * 0.5)
	colbox(Vector3(-14.275, YG, -19.5), Vector3(0.5, 1.95, 1.0))
	# Concourse and basement lights.
	light(Vector3(0, 10.0, -13.0), 22.0, 2.6, Color(0.72, 0.85, 1.0))
	light(Vector3(0, 10.0, -24.0), 22.0, 2.4, Color(0.72, 0.85, 1.0))
	light(Vector3(-6, 4.0, -5), 12.0, 1.8)
	light(Vector3(6, 4.0, -5), 12.0, 1.8)
	light(Vector3(0, 4.0, -31), 14.0, 1.8)
	light(Vector3(0, -1.5, -14), 13.0, 2.0, Color(0.85, 0.95, 1.0))
	light(Vector3(-9, -1.5, -24), 13.0, 1.8, Color(0.8, 0.95, 1.0))
	light(Vector3(9, -1.5, -24), 13.0, 1.8)
	reverb(Vector3(0, 3.5, -L * 0.5), Vector3(30, 17, L), &"hall")

func _bench(x: float, y: float, z: float, w: float) -> void:
	cover_col(Vector3(x, y, z), Vector3(w, 0.95, 0.9))
	vbox(Vector3(x, y, z), Vector3(w, 0.8, 0.9), &"concrete")
	vbox(Vector3(x, y + 0.8, z), Vector3(w + 0.1, 0.1, 1.0), &"wood")
	vbox(Vector3(x, y + 0.9, z), Vector3(w - 0.4, 0.5, 0.6), &"paint_green")

# ---- AI slots ---------------------------------------------------------------------------------------------------------------
func _gameplay() -> void:
	for p in [Vector3(-5, 0, -9.5), Vector3(0, 0, -19.5), Vector3(6, 0, -28), Vector3(-5, 0, -27.5), Vector3(-12, 0, -13), Vector3(-12, 0, -20.5),
			Vector3(12, 0, -13), Vector3(12, 0, -21)]:
		slot(p, &"ground")
	slot(Vector3(-12, 0, -26), &"flank")
	slot(Vector3(_exit_x, _dy, -L + 2.5), &"entrance")
	for p in [Vector3(-11, YG, -30), Vector3(9.5, YG, -31), Vector3(-5.3, YG, -5.0), Vector3(-9.5, YG, -5), Vector3(-10, YG, -23), Vector3(9.6, YG, -17), Vector3(0, YG, -18)]:
		slot(p, &"elevated")
	slot(Vector3(-9, YT, -22.5), &"flank")
	slot(Vector3(9, YT, -22.5), &"flank")
	slot(Vector3(0, YT, -22.5), &"elevated")
	for p in [Vector3(0, YB, -15), Vector3(0, YB, -28), Vector3(-9, YB, -12), Vector3(-6, YB, -22), Vector3(-9, YB, -33), Vector3(7, YB, -13), Vector3(11, YB, -20), Vector3(8, YB, -31)]:
		slot(p, &"ground")
