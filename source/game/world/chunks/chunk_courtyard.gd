extends ChunkLvl
## Inner-city courtyard 40 x 50 m (street entry south, gate passage and open service yard to the north):
##  U-shaped apartment/workshop block around a paved court. Ground arcade, galleries (Laubengang) at +4 and +8 along both wings with
##  straight stair runs at both ends, 18 rooms with two doors each to their gallery, two footbridges across the court (+4, +8),
##  gate-house roof deck linking both +8 galleries, basement hall under the court with a ramp down on one side and up on the other,
##  parked van, trees, planters, benches. Lash targets: hv fence (gate passage), fuse cabinet (basement), roof drop edge (+8 gallery).

const Ground := preload("res://game/world/zmap/zmap_ground.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Town := preload("res://game/world/chunks/kit_town.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const Vehicle := preload("res://game/world/chunks/sw_vehicle.gd")
const Vegetation := preload("res://game/world/dress/vegetation.gd")
const L := 50.0
const GATE_END := 38.0
const WX := 8.0            ## court half width (wing faces at |x| = 8)
const LANE := 14.0         ## gallery lane outer edge (room wall plane |x| = 14.25)
const WALK := 10.2         ## walkway inner edge (strip 8..10.2 holds the stairs)
const BY := -4.2           ## basement floor
const P_CART := "res://assets/models/env/industrial/storage_cart.glb"
const P_TCART := "res://assets/models/env/industrial/tool_cart.glb"
const P_SHELF := "res://assets/models/env/industrial/shelf_steel_frame.glb"
const P_GEN := "res://assets/models/env/industrial/generator_portable.glb"
const P_BARRIER := "res://assets/models/env/street/concrete_barrier.glb"
const P_CAN := "res://assets/models/env/containers/trash_can_metal.glb"
const P_BAG := "res://assets/models/env/containers/trash_bag.glb"
const P_CHEST := "res://assets/models/env/industrial/tool_chest.glb"
const P_CABW := "res://assets/models/env/industrial/electrical_cabinet_wide.glb"
const P_HYDRANT := "res://assets/models/env/street/fire_hydrant.glb"
const P_MANHOLE := "res://assets/models/env/street/manhole_cover.glb"
const P_SEC := "res://assets/models/env/lights/security_light.glb"
const P_ACR := "res://assets/models/env/roof/ac_unit_rusted.glb"
const ROOM_Z := [-3.5, -13.5, -23.5, -33.5]

func meta() -> Dictionary:
	return {"biome": &"street", "weight": 0.8, "tags": PackedStringArray(["combat_room", "vroute", "hub"])}

func fx_biome() -> StringName:
	return &"street"

# ---- mirrored helpers (s = -1 west wing, +1 east wing; x values are positive distances from the centre line) -------------
func _fx(s: float, xa: float, xb: float, z0: float, z1: float, y: float, mat: StringName, thick := 0.4) -> void:
	floor_(minf(s * xa, s * xb), maxf(s * xa, s * xb), z0, z1, y, mat, thick)

func _bx(s: float, xa: float, xb: float, z0: float, z1: float, y0: float, y1: float, mat: StringName, wr := true) -> void:
	box(Vector3(s * (xa + xb) * 0.5, y0, (z0 + z1) * 0.5), Vector3(absf(xb - xa), y1 - y0, z1 - z0), mat, wr)

func _pc(path: String, pos: Vector3, size: Vector3, yaw := 0.0) -> void:
	prop(path, pos, yaw)
	cover_col(pos, size)

func _rail_segs(x: float, y: float, segs: Array) -> void:
	for sg in segs:
		railing(Vector3(x, y, sg[0]), Vector3(x, y, sg[1]))

func _parapet(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	box(Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5), Vector3(x1 - x0, 1.0, z1 - z0), &"concrete")
	ChunkDress.parapet_cap(self, x0, x1, z0, z1, y)

func _planter(veg: Vegetation, c: Vector3, w: float, d: float, h: float) -> void:
	cover_col(c, Vector3(w, h, d))
	for sx in [-1.0, 1.0]:
		ChunkDress.bevel_box(self, c + Vector3(sx * (w * 0.5 - 0.11), h * 0.5, 0), Vector3(0.22, h, d), &"concrete", 0.046)
	for sz in [-1.0, 1.0]:
		ChunkDress.bevel_box(self, c + Vector3(0, h * 0.5, sz * (d * 0.5 - 0.11)), Vector3(w - 0.44, h, 0.22), &"concrete", 0.046)
	vbox(c, Vector3(w - 0.44, h - 0.05, d - 0.44), &"cable")
	var soil := Rect2(c.x - w * 0.5, c.z - d * 0.5, w, d).grow(-0.3)
	veg.patch(soil, c.y + h - 0.05, w * d * 1.6, Vegetation.GROUND)

func _bench(p: Vector3, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	colbox(p, Vector3(1.8 if absf(sin(yaw)) < 0.5 else 0.6, 0.5, 0.6 if absf(sin(yaw)) < 0.5 else 1.8))
	for k in 3:
		vboxc(p + b * Vector3(0, 0.45, -0.18 + k * 0.18), Vector3(1.7, 0.04, 0.14), &"wood", b)
	for k in 2:
		vboxc(p + b * Vector3(0, 0.7 + k * 0.14, -0.27), Vector3(1.7, 0.1, 0.03), &"wood", b)
	for sx in [-0.75, 0.75]:
		vboxc(p + b * Vector3(sx, 0.22, 0.0), Vector3(0.06, 0.44, 0.5), &"steel", b)
		vboxc(p + b * Vector3(sx, 0.55, -0.27), Vector3(0.06, 0.6, 0.05), &"steel", b)

func _column(x: float, z: float, h: float) -> void:
	colbox(Vector3(x, 0, z), Vector3(0.5, h, 0.5))
	vcyl(Vector3(x, 0, z), 0.3, 0.3, &"concrete_dark", 10)
	vcyl(Vector3(x, 0.3, z), 0.21, h - 0.65, &"concrete", 12)
	vcyl(Vector3(x, h - 0.35, z), 0.21, 0.35, &"concrete", 12, Basis.IDENTITY, 0.34)

func _door_frame(x: float, z: float, y0: float, out: float) -> void:
	for sd in [-1.0, 1.0]:
		vbox(Vector3(x + out * 0.04, y0, z + sd * 1.62), Vector3(0.62, DOOR_H + 0.1, 0.22), &"steel")
	vbox(Vector3(x + out * 0.04, y0 + DOOR_H, z), Vector3(0.62, 0.14, 3.46), &"steel")

# ---- layout -------------------------------------------------------------------------------------------------------------------
func _layout() -> void:
	skyline(-0.3, 22.0)
	set_bounds(-20, 20, -4.9, 13.2, -L, 0)
	entry(Vector3(0, 0, 0), ConnectorDef.STREET)
	exit_(Vector3(0, 0, -L), Vector3(0, 0, -1), ConnectorDef.STREET)
	_ground()
	for s in [-1.0, 1.0]:
		_wing(s)
	_gatehouse()
	_service_yard()
	_basement()
	_footbridges()
	_court_dress()
	alt("gallery")
	alt("basement")
	alt("rooftop")
	alt("west arcade")
	alt("east arcade")
	alt("workshops")
	# slots on every level
	for p in [Vector3(0, 0, -3), Vector3(-2, 0, -12), Vector3(2, 0, -23), Vector3(0, 0, -31), Vector3(0, 0, -36)]:
		slot(p, &"ground")
	slot(Vector3(-12, 0, -18), &"flank")
	slot(Vector3(12, 0, -26), &"flank")
	slot(Vector3(-12, 0, -33), &"flank")
	slot(Vector3(0, BY, -16.5), &"flank")
	slot(Vector3(-5, BY, -17), &"flank")
	slot(Vector3(5, BY, -23), &"flank")
	slot(Vector3(-7, 0, -2), &"entrance")
	slot(Vector3(-12, 4, -16), &"elevated")
	slot(Vector3(12, 4, -30), &"elevated")
	slot(Vector3(12, 4, -8), &"elevated")
	slot(Vector3(-12, 8, -26), &"elevated")
	slot(Vector3(12, 8, -14), &"elevated")
	slot(Vector3(-12, 8, -6), &"elevated")
	slot(Vector3(0, 8, -32), &"elevated")
	slot(Vector3(0, 8, -12), &"elevated")
	slot(Vector3(0, 4, -9.5), &"elevated")
	slot(Vector3(-17, 4, -8.5), &"flank")
	slot(Vector3(17, 8, -18.5), &"flank")
	slot(Vector3(-17, 0, -28.5), &"flank")
	barrel(Vector3(7.5, 0, -3.0), &"gas")
	barrel(Vector3(-6.0, BY, -24.0), &"gas")
	HallKit.garland(self, Vector3(-9.0, 7.2, -10), Vector3(9.0, 7.4, -13), 1.0, &"cable", 1.4)
	HallKit.garland(self, Vector3(-9.0, 7.4, -20), Vector3(9.0, 7.2, -23), 1.0, &"cable", 1.4)
	# Tenants' yard on a wedding day: the table is laid, the washing was forgotten on the lines.
	var town := Town.new(self)
	town.feast(Vector3(4.9, 0, -19.4), PI * 0.5, 7.6)
	town.flower_arch(Vector3(-4.8, 0, -15.0), 0.4)
	town.pigeon_loft(Vector3(-5.3, 0, -22.8), 0.7)
	# Through the gate drove the bridal car: confetti, tin cans, lanterns, and the chairs that did not fit in the yard.
	town.lanterns(Vector3(-6.4, 4.2, -29.0), Vector3(6.4, 3.7, -31.0), 0.7, 7)
	town.lanterns(Vector3(-6.4, 3.7, -35.0), Vector3(6.4, 3.7, -37.0), 0.7, 7)
	if not bare:
		Ground.repair(self, Vector3(-1.4, 0, -29.6), 5.2, 2.8, 1.45, &"asphalt_patch")
		Ground.repair(self, Vector3(2.6, 0, -41.0), 6.0, 3.0, 0.2, &"asphalt_patch")
	Ground.tracks(self, Vector3(1.4, 0, -27.0), Vector3(-1.6, 0, -38.0), Vector3(0.6, 0, -49.0), 1.7, 0.26, &"tar")
	Ground.crack(self, Vector3(-3.4, 0, -44.0), 0.5, 5.0)
	for at: Array in [[0.0, -28.4, 3.2], [1.0, -34.4, 2.8], [-1.2, -16.6, 3.0]]:
		for i in 70:
			var a := i * 2.4
			var r: float = at[2] * sqrt(i / 70.0) * (1.0 + 0.12 * sin(i * 5.0))
			vboxc(Vector3(at[0] + cos(a) * r, 0.016 + 0.0006 * (i % 7), at[1] + sin(a) * r), Vector3(0.1, 0.004, 0.07), [&"paint_red", &"paint_white", &"paint_ochre", &"paint_blue"][i % 4], Basis(Vector3.UP, i * 1.3))
	for item: Array in [[-8.8, 6.7, -14.6, 8.8, 6.9, -16.0, 1], [-8.8, 10.4, -18.6, 8.8, 10.2, -19.4, 4], [-8.8, 6.9, -21.8, 8.8, 6.6, -24.4, 2], [-8.8, 10.3, -9.2, 8.8, 10.5, -8.0, 3], [-8.8, 6.6, -6.4, 8.8, 6.8, -5.4, 0]]:
		town.laundry(Vector3(item[0], item[1], item[2]), Vector3(item[3], item[4], item[5]), 0.7, item[6])
	for z: float in [-15.6, -18.4, -21.2]:
		HallKit.garland(self, Vector3(1.0, 3.6, z), Vector3(8.6, 3.7, z - 1.0), 0.4, &"cable", 0.8)
	light(Vector3(4.6, 3.2, -19.4), 9.0, 2.4, Color("ffcf97"))
	HallFill.run(self, {"walls": false, "tags": "street office", "islands": 1, "way": 1.6, "levels": [0.0, 4.0, 8.0], "skip": [&"skip", &"sofa", &"shelf_office"],
		"island_ids": [&"stall", &"sandbags", &"cartons"]})
	reverb(Vector3(0, 6, -L * 0.5), Vector3(40, 14, L), &"outdoor")

## A settled drainage channel slopes up to the bench landing. The two outer edges meet
## continuous stair kerbs, so every path across the entrance runs over flush transitions.
func _approach() -> void:
	var profile := [Vector2(-4, 0), Vector2(-5.45, -0.16), Vector2(-6.43, -0.16),
		Vector2(-8.35, 0.18), Vector2(-9.8, 0.18), Vector2(-12.2, 0), Vector2(-14, 0)]
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var start := Vector3(0, a.y, a.x)
		var finish := Vector3(0, b.y, b.x)
		ramp(start, finish, 8, &"concrete_wet" if i == 1 else &"concrete_dark", 0.4)
		for x in [-3.15, -1.35, 1.35, 3.15]:
			var off := Vector3(x, 0.005, 0)
			vbar(start + off, finish + off, 0.022, &"trim", 0.004)
		vboxc(start + Vector3.UP * 0.006, Vector3(7.7, 0.01, 0.023), &"trim")
	for x in [-3.92, 3.92]:
		box(Vector3(x, -0.27, -9), Vector3(0.18, 0.5, 10), &"concrete_dark")
	if not bare:
		ChunkDress.puddle(self, -1.73, -5.95, 2.8, 0.67, -0.16)
	vbox(Vector3(-2.87, -0.159, -5.93), Vector3(0.84, 0.014, 0.57), &"trim")
	for k in 7:
		vbox(Vector3(-3.2 + k * 0.11, -0.145, -5.93), Vector3(0.045, 0.012, 0.49), &"steel_light")
	vbar(Vector3(-2.55, -0.14, -5.93), Vector3(-1.9, -0.14, -6.13), 0.043, &"trim", 0.012)
	vbar(Vector3(-1.9, -0.14, -6.13), Vector3(-1.6, -0.14, -6.04), 0.028, &"trim", 0.009)

func _ground() -> void:
	# court slab with the two ramp openings, passage road, wing floors
	floor_(-WX, WX, -26, -14, 0, &"concrete_dark", 0.4)
	floor_(-WX, WX, -4, 0, 0, &"concrete_dark", 0.4)
	_approach()
	for xr in [[-WX, -7.0], [7.0, WX]]:
		floor_(xr[0], xr[1], -14, -4, 0, &"concrete_dark", 0.4)
	floor_(-WX, WX, -L, -26, 0, &"asphalt", 0.5)
	# Paving joints stop at the sprung slabs of the approach.
	for x in [-7.0, -5.0, -3.0, -1.0, 1.0, 3.0, 5.0, 7.0]:
		ChunkDress.lane(self, x, -25.5, -14, 0.018, 0.0, &"trim")
		ChunkDress.lane(self, x, -4, -0.5, 0.018, 0.0, &"trim")
	for z in [-2, -14, -16, -18, -20, -22, -24]:
		ChunkDress.lane_x(self, z, -WX, WX, 0.018, 0.0, &"trim")
	for k in 7:
		vbox(Vector3(-4.2 + k * 1.4, 0, -36.0), Vector3(0.5, 0.012, 0.12), &"paint_white")
	for sx in [-4.6, 4.6]:
		vbox(Vector3(sx, 0, -32.0), Vector3(0.12, 0.012, 11.0), &"paint_white")
	prop(P_MANHOLE, Vector3(2.0, 0.012, -13.1))
	prop(P_MANHOLE, Vector3(-1.5, 0.012, -31.0))
	ChunkDress.stain(self, 3.4, -21.0, 2.6, 1.4)

func _wing(s: float) -> void:
	var out := -s            # normal pointing into the court / lane
	_fx(s, WX, 20, -L, 0, 0, &"concrete_dark", 0.5)
	# end masses (stair blocks at the street end and the north end) + outer wall + end walls
	_bx(s, LANE, 20, -3.5, 0, 0, 12, &"brick")
	_bx(s, LANE, 20, -GATE_END, -33.5, 0, 12, &"brick")
	wall_x(s * 19.75, -L, 0, 0, 12, [], &"brick")
	wall_z(-0.25, minf(s * WX, s * 20), maxf(s * WX, s * 20), 0, 12, [], &"brick")
	# Both arcades now continue beyond the gatehouse, returning to the repair yard.
	var bypass := -9.55 if s < 0 else 12.35
	wall_z(-GATE_END + 0.25, minf(s * WX, s * 20), maxf(s * WX, s * 20), 0, 12, [bypass], &"brick", 0.5, false, 2.25, 3.2)
	ChunkDress.door_surround(self, bypass, -GATE_END + 0.5, 1, 0, 2.25, 3.2)
	ChunkDress.door_surround(self, bypass, -GATE_END, -1, 0, 2.25, 3.2)
	vbox(Vector3(bypass, 0, -37.28), Vector3(2.2, 0.012, 0.15), &"paint_white")
	light(Vector3(bypass, 2.9, -36.9), 6.6, 1.65)
	# floors +4 / +8 (rooms + walkway) and the stair pads in the strip; roof
	for y in [4.0, 8.0]:
		_fx(s, WALK, 20, -37.5, -0.5, y, &"concrete_dark")
	_fx(s, WX, WALK, -11, -8, 4.0, &"concrete_dark")
	_fx(s, WX, WALK, -29, -26, 4.0, &"concrete_dark")
	_fx(s, WX, WALK, -21, -18, 8.0, &"concrete_dark")
	_fx(s, WX, WALK, -37.5, -35, 8.0, &"concrete_dark")
	# Vary the overhang independently of the continuous upper walkway.
	var eaves := [8.8, 6.7, 9.6] if s < 0 else [7.6, 9.8, 7.1]
	for i in 3:
		var near_z: float = 0.0 if i == 0 else ROOM_Z[i]
		var far_z: float = -GATE_END if i == 2 else ROOM_Z[i + 1]
		var edge: float = eaves[i]
		_fx(s, edge, 20, far_z, near_z, 12.0, &"concrete_dark")
		vbox(Vector3(s * edge, 11.5, (near_z + far_z) * 0.5), Vector3(0.18, 0.52, near_z - far_z), &"concrete")
	# Open runs leave headroom beneath the upper flights. Both landings connect to the galleries.
	var xc := s * 9.1
	stairs(Vector3(xc, 0, -1.6), Vector3(xc, 4.0, -8.0), 2.0, &"steel")
	stairs(Vector3(xc, 4.0, -11.0), Vector3(xc, 8.0, -18.0), 2.0, &"steel")
	stairs(Vector3(xc, 0, -20.0), Vector3(xc, 4.0, -26.0), 2.0, &"steel")
	stairs(Vector3(xc, 4.0, -29.0), Vector3(xc, 8.0, -35.0), 2.0, &"steel")
	# Highlight the landing edges without adding collisions to the treads.
	for z in [-8.08, -10.92, -26.08, -28.92]:
		vbox(Vector3(xc, 4.0, z), Vector3(1.86, 0.008, 0.08), &"paint_yellow")
	for z in [-18.08, -35.08]:
		vbox(Vector3(xc, 8.0, z), Vector3(1.86, 0.008, 0.08), &"paint_yellow")
	# Light slots in the landing aprons locate the two gallery levels from
	# the court. The shaded stair flights and open balustrades stay clear.
	for pad: Vector2 in [Vector2(4, -9.5), Vector2(4, -27.5), Vector2(8, -19.5), Vector2(8, -36.25)]:
		var apron := Vector3(s * (WX - 0.022), pad.x - 0.22, pad.y)
		vboxc(apron, Vector3(0.052, 0.29, 2.13), &"trim")
		var slots := 1 if pad.x == 4 else 2
		for j in slots:
			var offset := (j - (slots - 1) * 0.5) * 0.87
			vboxc(apron + Vector3(-s * 0.036, 0, offset), Vector3(0.025, 0.085, 0.69),
				&"lamp_dim" if slots == 1 else &"lamp_cool_dim")
	ChunkDress.cage_light(self, Vector3(xc, 7.6, -11.9))
	light(Vector3(xc, 7.32, -11.9), 5.2, 1.5, Color(1.0, 0.82, 0.62))
	# walkway rails along the strip edge (gaps: stair pads, bridges, drop edge)
	_rail_segs(s * WALK, 4.0, [[-0.5, -8.0], [-11.0, -26.0], [-29.0, -37.5]])
	_rail_segs(s * WALK, 8.0, [[-0.5, -10.8], [-13.2, -18.0], [-21.0, -23.6], [-28.4 if s < 0 else -26.0, -35.0]])
	_rail_segs(s * (WX + 0.05), 4.0, [[-26.0, -29.0]])
	if s < 0:
		_rail_segs(s * (WX + 0.05), 8.0, [[-18.0, -21.0]])
	# arcade columns + fascia trims under each walkway
	for zc in [-14.5, -23.0, -31.5]:
		_column(s * 10.5, zc, 3.6)
	for y in [4.0, 8.0]:
		vbox(Vector3(s * (WALK + 0.1), y - 0.62, -19.0), Vector3(0.2, 0.62, 37.0), &"concrete")
		vbox(Vector3(s * (WALK + 0.1), y - 0.04, -19.0), Vector3(0.28, 0.06, 37.0), &"concrete_dark")
	# Recess the room fronts behind the gallery in different bays on each floor.
	var offsets := [0.0, 1.15, 0.45] if s < 0 else [0.85, 0.0, 1.2]
	# rooms: three per level, each with two doors onto the lane
	for lv in 3:
		var y0 := lv * 4.0
		for r in 3:
			var za: float = ROOM_Z[r]
			var zb: float = ROOM_Z[r + 1]
			var zc := (za + zb) * 0.5
			var face: float = LANE + offsets[(lv + r) % 3]
			wall_x(s * (face + 0.25), zb, za, y0, y0 + 3.6, [zc + 2.6, zc - 2.6], &"brick")
			for dz in [zc + 2.6, zc - 2.6]:
				_door_frame(s * (face + 0.25), dz, y0, out)
			ChunkDress.window(self, Vector3(s * face, y0 + 1.9, zc), 1.3, 1.5, Vector3(out, 0, 0), (lv + r) % 2 == 0)
			if r > 0:
				var previous: float = LANE + offsets[(lv + r - 1) % 3]
				var corner := minf(previous, face)
				# Side doors connect all three workshops. A runner can flank without returning to the gallery.
				var cross_x := s * 16.9
				wall_z(za, minf(s * corner, s * 19.5), maxf(s * corner, s * 19.5), y0, y0 + 3.6, [cross_x], &"brick", 0.3, false, 2.34, 2.86)
				for edge in [-1.22, 1.22]:
					vbox(Vector3(cross_x + edge, y0, za), Vector3(0.1, 2.9, 0.38), &"trim")
				vbox(Vector3(cross_x, y0 + 2.86, za), Vector3(2.54, 0.14, 0.38), &"trim_light")
				vbox(Vector3(cross_x, y0 + 2.836, za), Vector3(1.03, 0.028, 0.15), &"lamp_cool_dim")
			vbox(Vector3(s * (face - 0.05), y0, za - 0.18), Vector3(0.16, 3.6, 0.36), &"concrete")
			ChunkDress.pipe_collars(self, Vector3(s * (face - 0.13), y0, za - 0.55), Vector3(s * (face - 0.13), y0 + 3.6, za - 0.55), 0.07, &"steel_light", 1.8)
			_room(s, y0, zc, za, zb, lv * 3 + r, face)

func _room(s: float, y0: float, zc: float, za: float, zb: float, idx: int, face: float) -> void:
	# Each tenant has a service wall. Keep the two staggered gallery doors connected in front of it.
	var station := (idx + (1 if s < 0 else 0)) % 3
	var wall := Vector3(s * 19.42, y0, zc)
	var yaw := -s * PI * 0.5
	var inwards := Vector3.LEFT * s
	var base := wall + inwards * 0.54
	vbox(wall, Vector3(0.16, 1.15, 9.63), &"panel_blue")
	match station:
		0:
			_pc(P_CART, base + inwards * 0.25 + Vector3(0, 0, 1.72), Vector3(1.1, 1.38, 1.6), yaw)
			var shutter := wall + Vector3(0, 0, -1.13) + inwards * 0.15
			vbox(shutter, Vector3(0.11, 2.67, 2.6), &"corrugated")
			vbox(shutter + Vector3.UP * 2.58, Vector3(0.3, 0.28, 2.92), &"trim")
			for dz in [-1.34, 1.34]:
				vbox(shutter + Vector3(0, 0, dz), Vector3(0.22, 2.58, 0.13), &"trim_light")
		1:
			colbox(base, Vector3(0.86, 0.93, 3.38))
			ChunkDress.bevel_box(self, base + Vector3.UP * 0.88, Vector3(0.86, 0.1, 3.38), &"steel_light")
			for dz in [-1.49, 1.49]:
				vbox(base + Vector3(0, 0, dz), Vector3(0.7, 0.83, 0.11), &"trim")
			prop(P_CHEST, base + Vector3(0, 0.93, -0.75), yaw)
			ChunkDress.cable_tray(self, Vector3(s * (face + 0.85), y0 + 3.42, zb + 0.4), Vector3(s * (face + 0.85), y0 + 3.42, za - 0.4), 0.3, Vector3.UP * 0.18)
		_:
			_pc(P_CABW, base + Vector3(0, 0, -0.95), Vector3(0.43, 1.12, 0.92), yaw)
			for dz in [-1.12, -0.82]:
				ChunkDress.conduit(self, base + Vector3(0, 1.12, dz), base + Vector3(0, 3.6, dz), 0.042)
			ChunkDress.window(self, wall + Vector3(0, 1.84, 1.25) + inwards * 0.083, 2.1, 1.23, inwards, idx == 2)
	var lamp := Vector3(s * 17.8, y0 + 3.52, zc)
	vboxc(lamp, Vector3(0.24, 0.15, 2.07), &"trim")
	vboxc(lamp + Vector3.DOWN * 0.09, Vector3(0.18, 0.038, 1.97), &"lamp_warm" if station == 1 else &"lamp_cool_dim")
	if idx == 4:
		light(lamp + Vector3.DOWN * 0.5, 9.0, 1.3)

func _gatehouse() -> void:
	# The west ticket office is a walk-through shortcut to the road. The east wall splays out to the court.
	_bx(-1, 5, WX, -GATE_END, -32.5, 0, 6.2, &"brick")
	_bx(-1, 7.64, WX, -32.5, -26.36, 0, 6.2, &"brick")
	wall_z(-26.18, -WX, -5, 0, 6.2, [-6.5], &"brick", 0.36, false, 2.1, 3.2)
	wall_x(-5.18, -32.5, -26.36, 0, 6.2, [-29.5], &"brick", 0.36, false, 2.1, 3.2)
	ChunkDress.door_surround(self, -6.5, -26.0, 1.0, 0, 2.1, 3.2, false)
	ChunkDress.cage_light(self, Vector3(-6.5, 3.55, -25.90))
	_bx(1, 5, WX, -GATE_END, -29, 0, 6.2, &"brick")
	_bx(1, 7.72, WX, -29, -26.1, 0, 6.2, &"brick")
	var a := Vector3(5.1, 6.2, -29.0)
	var b := Vector3(7.85, 6.2, -26.1)
	ramp(a, b, 0.32, &"brick", 6.2)
	var inset := a.direction_to(b).cross(Vector3.UP) * 0.18
	for height in [0.9, 3.45, 5.85]:
		var sill := Vector3.DOWN * (6.2 - float(height)) + inset
		vbar(a + sill, b + sill, 0.14, &"concrete", 0.15)
	# The upper deck cantilevers into the court and joins the east arcade clear of the stair pad.
	floor_(-WX, WX, -GATE_END, -26, 8, &"concrete_dark", 1.8)
	floor_(5.1, WALK, -26, -23.6, 8, &"concrete", 0.36)
	railing(Vector3(5.1, 8, -26), Vector3(5.1, 8, -23.6))
	railing(Vector3(5.1, 8, -23.6), Vector3(WALK, 8, -23.6))
	railing(Vector3(WX, 8, -26), Vector3(WALK, 8, -26))
	for x in [5.4, 7.7]:
		vbar(Vector3(x, 6.4, -26), Vector3(x, 7.63, -23.85), 0.14, &"steel", 0.2)
	_parapet(-WX, WX, -GATE_END, -GATE_END + 0.3, 8)
	_parapet(-WX, 5.1, -26.3, -26, 8)
	_parapet(-WX, -WX + 0.3, -35, -26.3, 8)
	_parapet(WX - 0.3, WX, -35, -26.3, 8)
	ChunkDress.ac_unit(self, Vector3(-4.0, 8, -30.0), 0.0, Vector3(1.8, 1.0, 1.3))
	cover_col(Vector3(-4.0, 8, -30.0), Vector3(2.0, 1.2, 1.5))
	ChunkDress.ac_unit(self, Vector3(4.5, 8, -33.0), PI * 0.5, Vector3(1.6, 1.0, 1.4))
	cover_col(Vector3(4.5, 8, -33.0), Vector3(1.6, 1.2, 1.8))
	ChunkDress.vent_stack(self, Vector3(0, 8, -29.0), 1.4, 0.2)
	ChunkDress.antenna(self, Vector3(6.0, 8, -36.0), 4.0)
	# passage dressing: wall lamps, trims, hv fence + barrier, arch sign
	for sx in [-1.0, 1.0]:
		var stop := -30.6 if sx < 0 else -29.0
		vbox(Vector3(sx * 4.92, 0, (-GATE_END + stop) * 0.5), Vector3(0.16, 0.7, GATE_END + stop), &"concrete_dark")
		vbox(Vector3(sx * 4.88, 5.9, (-GATE_END + stop) * 0.5), Vector3(0.24, 0.3, GATE_END + stop), &"concrete")
	box(Vector3(0, 6.0, -26.2), Vector3(10.6, 0.35, 0.5), &"concrete")
	vbox(Vector3(0, 6.3, -25.93), Vector3(3.2, 0.7, 0.2), &"paint_blue")
	vbox(Vector3(0, 6.45, -25.81), Vector3(2.4, 0.3, 0.04), &"paint_white")
	hazard_scene(&"live_wire", Vector3(4.7, 0, -31.0), -PI * 0.5)
	_pc(P_BARRIER, Vector3(-2.2, 0, -34.5), Vector3(1.57, 1.11, 0.44), PI)
	prop(P_SEC, Vector3(-5.0, 4.2, -29.0), PI * 0.5)
	prop(P_SEC, Vector3(5.0, 4.2, -35.0), -PI * 0.5)
	light(Vector3(0, 5.0, -31.0), 12.0, 1.6, Color(1.0, 0.8, 0.55))
	ChunkDress.window(self, Vector3(-6.5, 4.8, -26.0), 1.6, 1.3, Vector3.BACK, false)
	hazard_scene(&"void", Vector3(-WALK, 8.0, -26.0), PI * 0.5)

## The gate opens into a repair yard. The road and the cross-aisle to the tool store stay clear.
func _service_yard() -> void:
	wall_z(-L + 0.25, -20, 20, 0, 10.4, [0.0], &"brick", 0.5, true, 10.0, 6.0)
	ChunkDress.door_surround(self, 0, -L + 0.5, 1, 0, 10, 6)
	# Chamfer the west retaining wall around a recessed, planted service island.
	var a := Vector3(-11, 9.5, -GATE_END)
	var b := Vector3(-19.5, 9.5, -46.5)
	ramp(a, b, 0.48, &"brick_dark", 9.5)
	var normal := a.direction_to(b).cross(Vector3.UP)
	for i in 3:
		var window := a.lerp(b, (i + 0.5) / 3.0) + normal * 0.245 + Vector3.DOWN * 3.1
		ChunkDress.bay_window(self, window, 3.1, 2.4, normal, i)
		vbar(window + Vector3.DOWN * 1.4, window + Vector3.DOWN * 6.4, 0.16, &"steel_light", 0.16)
	_bench(Vector3(-6.3, 0, -43.8), PI * 0.5)
	_pc(P_BARRIER, Vector3(-3.8, 0, -41.0), Vector3(1.57, 1.11, 0.44))
	prop(P_HYDRANT, Vector3(-7.3, 0, -47.0))
	# Roof, steel columns and a lit inspection bay open toward the carriageway.
	floor_(5.7, 19.5, -49.5, -GATE_END, 5.45, &"corrugated", 0.34)
	wall_x(15.7, -49.5, -GATE_END, 0, 5.11, [-44.25], &"panel_blue", 0.36, false)
	for z in [-39.0, -48.4]:
		pillar(Vector3(6.6, 0, z), 5.11, 0.42, &"steel")
		vbox(Vector3(6.6, 0, z), Vector3(0.48, 0.75, 0.48), &"hazard")
		vbar(Vector3(6.6, 3.6, z), Vector3(8.5, 5.1, z), 0.14, &"steel", 0.18)
		vbox(Vector3(11.25, 4.8, z), Vector3(9.4, 0.32, 0.22), &"steel_light")
	for z in [-39.65, -42.45]:
		vbox(Vector3(11, 0, z), Vector3(5.5, 0.012, 0.1), &"paint_yellow")
		vbox(Vector3(11, 5.02, z), Vector3(4.5, 0.09, 0.24), &"trim")
		vbox(Vector3(11, 4.99, z), Vector3(4.3, 0.035, 0.14), &"lamp_warm")
	_repair_shop()
	prop_cover(Vector3(18.6, 0, -41.15), &"rack_bay_loaded", Vector3(1.29, 4.5, 2.86), 0.0, true)
	ChunkDress.puddle(self, 5.1, -45.4, 2.3, 1.5, 0, 0.22)
	for side in [-1.0, 1.0]:
		vbox(Vector3(side * 4.6, 0, -43.5), Vector3(0.12, 0.012, 12.0), &"paint_white")
	light(Vector3(10, 4.5, -41), 10.5, 2.2, Color(1.0, 0.8, 0.6))
	anchor(Vector3(6.6, 4.8, -48.4))
	slot(Vector3(8.2, 0, -44.25), &"flank")
	slot(Vector3(-6, 0, -46.5), &"ground")

## Two-post lift, open tool bay and a wall-mounted workbench at the shutter.
func _repair_shop() -> void:
	var car := Vector3(11, 0, -41.05)
	cover_col(car, Vector3(4.4, 0.9, 1.9))
	Vehicle.place(self, car, -PI * 0.5, &"paint_green", 1)
	for side in [-1.0, 1.0]:
		var p := car + Vector3(-0.88, 0, side * 1.52)
		colbox(p, Vector3(0.38, 3.42, 0.32))
		ChunkDress.bevel_box(self, p + Vector3.UP * 1.71, Vector3(0.38, 3.42, 0.32), &"paint_blue", 0.06)
		ChunkDress.bevel_box(self, p + Vector3.UP * 0.065, Vector3(0.6, 0.13, 0.57), &"trim_light")
		vbox(p + Vector3(-0.19, 0.13, 0), Vector3(0.06, 3.14, 0.16), &"trim")
		vbox(p + Vector3(0, 0.48, 0), Vector3(0.42, 0.34, 0.37), &"paint_yellow")
		vpipe(p + Vector3(-0.223, 0.84, 0), p + Vector3(-0.223, 3.23, 0), 0.048, &"steel_light", 8)
		for arm in [-1.0, 1.0]:
			vbar(p + Vector3.UP * 0.22, car + Vector3(arm * 1.04, 0.22, side * 0.82), 0.14, &"trim_light", 0.11)
	ChunkDress.bevel_box(self, car + Vector3(-0.88, 3.42, 0), Vector3(0.42, 0.26, 3.42), &"trim")
	colbox(car + Vector3(-0.88, 3.29, 0), Vector3(0.42, 0.26, 3.42))
	ChunkDress.conduit(self, car + Vector3(-0.88, 3.55, 0), car + Vector3(-0.88, 5.11, 0), 0.05)
	var bench := Vector3(9.58, 0, -48.92)
	colbox(bench, Vector3(3.3, 0.98, 0.86))
	ChunkDress.bevel_box(self, bench + Vector3.UP * 0.93, Vector3(3.3, 0.1, 0.86), &"steel_light")
	for dx in [-1.48, 1.48]:
		vbox(bench + Vector3(dx, 0, 0), Vector3(0.14, 0.88, 0.73), &"trim")
		vbar(bench + Vector3(dx, 0.4, -0.33), bench + Vector3(dx, 0.88, 0.31), 0.06, &"steel")
	ChunkDress.bevel_box(self, bench + Vector3(0, 1.71, -0.52), Vector3(3.28, 1.26, 0.12), &"panel_blue")
	for i in 5:
		var at := bench + Vector3(0.16 + i * 0.23, 1.99, -0.44)
		vbar(at, at + Vector3.DOWN * (0.25 + i * 0.06), 0.048, &"trim_light")
		vpipe(at, at + Vector3.BACK * 0.06, 0.075, &"steel_light", 6)
	ChunkDress.kit_uniform(self, &"tool_chest", bench + Vector3(-0.82, 0.98, 0), 1.0)
	prop_cover(Vector3(12.8, 0, -47.8), &"tool_cart", Vector3(1.27, 0.97, 0.75))
	ChunkDress.cage_light(self, bench + Vector3(0, 2.63, -0.475))
	light(bench + Vector3(0, 2.43, 0.42), 5.5, 1.7)
	# Recess the road exit between the canopy and the planted cut wall.
	for side in [-1.0, 1.0]:
		var jamb := Vector3(side * 5.55, 0, -47.27)
		var inner := Vector3(side * 5.18, 0, -49.5)
		ramp(inner + Vector3.UP * 6.05, jamb + Vector3.UP * 6.05, 0.26, &"panel_blue", 6.05)
		vbar(inner + Vector3.UP * 0.43, jamb + Vector3.UP * 0.43, 0.39, &"concrete_dark", 0.86)
		ChunkDress.bevel_box(self, jamb + Vector3.UP * 3.03, Vector3(0.42, 6.06, 0.48), &"trim", 0.065)
		vbox(jamb + Vector3.BACK * 0.24, Vector3(0.19, 1.44, 0.05), &"hazard")
	floor_(-5.82, 5.82, -49.5, -47.0, 6.43, &"trim", 0.38)
	vbox(Vector3(0, 6.12, -46.94), Vector3(10.98, 0.16, 0.12), &"steel_light")
	vbox(Vector3(0, 5.99, -47.12), Vector3(3.6, 0.07, 0.18), &"lamp_cool_dim")

func _basement() -> void:
	floor_(-WX, WX, -26, -14, BY, &"concrete", 0.5)
	box(Vector3(-WX - 0.25, BY - 0.5, -20.1), Vector3(0.5, -BY + 0.1, 12.2), &"concrete_dark")
	box(Vector3(WX + 0.25, BY - 0.5, -20.1), Vector3(0.5, -BY + 0.1, 12.2), &"concrete_dark")
	box(Vector3(0, BY - 0.5, -26.25), Vector3(16.5, -BY + 0.1, 0.5), &"concrete_dark")
	wall_z(-14.0, -WX, WX, BY, -0.4, [-5.5, 5.5], &"concrete_dark", 0.5, false)
	for sx in [-1.0, 1.0]:
		var xc: float = sx * 5.5
		var foot := Vector3(xc, BY, -14.0)
		var lip := Vector3(xc, 0, -4.0)
		ramp(foot, lip, 3.0, &"concrete", 0.5)
		for tx in [-1.0, 1.0]:
			box(Vector3(xc + tx * 1.62, BY - 0.2, -9.0), Vector3(0.25, -BY + 0.2, 10.0), &"concrete_dark")
			railing(Vector3(xc + tx * 1.5, 0, -4.0), Vector3(xc + tx * 1.5, 0, -14.0))
		vbox(Vector3(xc, 0, -3.8), Vector3(3.0, 0.014, 0.4), &"hazard")
		# Paint follows the slope. A flat stripe over a ramp becomes a floating collision slab in ChunkLvl.
		var slope := Basis(Vector3.RIGHT, atan2(BY, lip.z - foot.z))
		for k in 3:
			var p := lip.lerp(foot, 0.2 + k * 0.25)
			vboxc(p + slope.y * 0.006, Vector3(2.2, 0.01, 0.3), &"paint_yellow", slope)
	# pillars, shelving, cover, lights
	for pz in [-18.0, -22.5]:
		for px in [-3.0, 3.0]:
			colbox(Vector3(px, BY, pz), Vector3(0.6, 3.6, 0.6))
			vcyl(Vector3(px, BY, pz), 0.36, 0.25, &"concrete_dark", 10)
			vcyl(Vector3(px, BY + 0.25, pz), 0.28, 3.1, &"concrete", 12)
			vcyl(Vector3(px, BY + 3.35, pz), 0.28, 0.25, &"concrete_dark", 12, Basis.IDENTITY, 0.5)
	_pc(P_SHELF, Vector3(-2.0, BY, -25.6), Vector3(1.1, 2.14, 0.5))
	_pc(P_SHELF, Vector3(2.0, BY, -25.6), Vector3(1.1, 2.14, 0.5))
	_pc(P_CART, Vector3(-6.0, BY, -22.5), Vector3(1.6, 1.38, 1.1), PI * 0.5)
	_pc(P_GEN, Vector3(0.5, BY, -20.2), Vector3(0.82, 0.58, 0.56))
	_pc(P_TCART, Vector3(6.2, BY, -19.5), Vector3(0.75, 0.97, 1.27), PI * 0.5)
	hazard_scene(&"electric_closed", Vector3(-WX + 0.28, BY, -20.0), PI * 0.5)
	for lx in [-4.0, 0.0, 4.0]:
		for lz in [-17.0, -23.0]:
			vbox(Vector3(lx, -0.45, lz), Vector3(1.6, 0.05, 0.2), &"lamp_white")
	light(Vector3(-3.5, -1.5, -20.0), 9.0, 1.7, Color(0.9, 0.95, 1.0))
	light(Vector3(3.5, -1.5, -20.0), 9.0, 1.7, Color(0.9, 0.95, 1.0))
	ChunkDress.pipe_run(self, Vector3(-7.4, -1.2, -25.6), Vector3(7.4, -1.2, -25.6), 0.09, &"steel_light", 2.6, Vector3.UP * 0.8)
	ChunkDress.pipe_run(self, Vector3(-7.4, -0.95, -14.8), Vector3(-1.5, -0.95, -14.8), 0.06, &"steel_light", 2.6, Vector3.UP * 0.55)
	vbox(Vector3(0, BY, -14.6), Vector3(16.0, 0.01, 0.12), &"paint_yellow")
	for sx in [-1.0, 1.0]:
		vbox(Vector3(sx * 5.5, 3.6 + BY - 0.1, -13.8), Vector3(3.6, 0.12, 0.1), &"hazard")

func _footbridges() -> void:
	# The lower bridge ends at the stair pads. Only the upper deck spans the full gallery width.
	for deck in [[4.0, WX, -11.0, -8.0], [8.0, WALK, -13.2, -10.8]]:
		var y: float = deck[0]
		var span: float = deck[1]
		floor_(-span, span, deck[2], deck[3], y, &"steel" if y == 4.0 else &"steel_light", 0.3)
		for z in [deck[2], deck[3]]:
			if y == 8.0 and z == -13.2:
				railing(Vector3(-span, y, z), Vector3(-6.15, y, z))
				railing(Vector3(-1.45, y, z), Vector3(span, y, z))
			else:
				railing(Vector3(-span, y, z), Vector3(span, y, z))
			vbar(Vector3(-span, y - 0.4, z), Vector3(span, y - 0.4, z), 0.14, &"steel", 0.24)
			# Keep deep bracing inside the court, clear of the stair below the upper deck.
			vbar(Vector3(-WX, y - 0.94, z), Vector3(WX, y - 0.94, z), 0.1, &"steel")
			for end in [-WX, WX]:
				vbar(Vector3(end, y - 0.4, z), Vector3(end, y - 0.94, z), 0.1, &"steel")
			for k in 8:
				var x := -WX + k * 2.0
				vbar(Vector3(x, y - 0.42, z), Vector3(x + 1, y - 0.94, z), 0.06, &"steel")
				vbar(Vector3(x + 1, y - 0.94, z), Vector3(x + 2, y - 0.42, z), 0.06, &"steel")
	# A diagonal spur connects the upper bridge to the east landing. Both original crossings stay open.
	var a := Vector3(-3.8, 8.006, -13.2)
	var b := Vector3(8.05, 8.006, -19.5)
	var dir := a.direction_to(b)
	ramp(a - dir * 2.08, b + dir * 0.60, 2.2, &"steel", 0.30)
	for side in [-1.0, 1.0]:
		var start := a + Vector3.RIGHT * (2.35 * float(side))
		var end := b + Vector3.BACK * (1.25 * float(side))
		railing(start, end)
		vbar(start + Vector3.DOWN * 0.42, end + Vector3.DOWN * 0.42, 0.12, &"steel_light", 0.24)
	for x in [-5.5, 5.5]:
		ChunkDress.cage_light(self, Vector3(x, 3.6, -9.5))
		light(Vector3(x, 3.35, -9.5), 7.0, 1.0, Color(1.0, 0.8, 0.55))

func _court_dress() -> void:
	# parked van (collision matches the visual), trees in planters, benches, hydrant, bins
	var vp := Vector3(-5.6, 0, -21.0)
	cover_col(vp, Vector3(1.9, 0.9, 4.4))
	Vehicle.place(self, vp, 0.0, &"paint_blue", 2)
	# Leave the ramp approaches and view through the gate open. Both trees flank the central cover.
	var veg := Vegetation.new(self)
	if not bare:
		_planter(veg, Vector3(0, 0, -18.0), 3.2, 3.2, 0.7)
	_planter(veg, Vector3(-5.8, 0, -16.3), 2.2, 2.2, 0.8)
	_planter(veg, Vector3(5.8, 0, -23.0), 2.2, 2.2, 0.8)
	veg.tree(Vector3(-5.8, 0.75, -16.3), 4.6)
	veg.tree(Vector3(5.8, 0.75, -23.0), 4.0)
	veg.tree(Vector3(-5.22, 0.75, -15.85), 2.8)
	veg.tree(Vector3(5.14, 0.75, -23.32), 2.5)
	for sx in [-1.0, 1.0]:
		_planter(veg, Vector3(sx * 3.7, 0, -2.2), 1.2, 2.6, 0.8)
		veg.line(Vector3(sx * 3.61, -0.16, -5.55), Vector3(sx * 3.61, -0.16, -6.31), 5, 0.12, Vegetation.GROUND)
		veg.line(Vector3(sx * 3.67, 0, -12.3), Vector3(sx * 3.67, 0, -13.94), 7, 0.13, Vegetation.GROUND)
		veg.line(Vector3(sx * 4.68, 0, -33.2), Vector3(sx * 4.68, 0, -37.82), 9, 0.14, Vegetation.GROUND)
		veg.creeper(Vector3(sx * 5, 0, -36.1), Vector3(-sx, 0, 0), 2.6, 4.46)
	veg.creeper(Vector3(-12.72, 0, -38), Vector3.FORWARD, 1.58, 5.0)
	var outside := Vector3(1, 0, -1).normalized()
	veg.creeper(Vector3(-14.65, 0, -41.65) + outside * 0.24, outside, 4.8, 6.5)
	veg.line(Vector3(-11, 0, -38.55), Vector3(-18.53, 0, -46.08), 16, 0.21, Vegetation.GROUND)
	veg.creeper(Vector3(-7.75, 0, -26), Vector3.BACK, 0.4, 5.5)
	_planter(veg, Vector3(-8.3, 0, -43.0), 2.8, 4.2, 0.85)
	veg.tree(Vector3(-8.3, 0.8, -43.4), 5.2)
	veg.finish()
	_bench(Vector3(-2.25, 0.18, -9.14), 0.0)
	_bench(Vector3(2.45, 0.18, -8.8), 0.0)
	if not bare:
		_bench(Vector3(3.4, 0, -18.0), PI * 0.5)
		_bench(Vector3(-3.4, 0, -18.0), -PI * 0.5)
	prop(P_HYDRANT, Vector3(7.52, 0, -6.0))
	prop(P_CAN, Vector3(-7.45, 0, -24.4))
	prop(P_BAG, Vector3(-7.75, 0, -25.0), 0.8)
	colbox(Vector3(-7.45, 0, -24.4), Vector3(0.8, 0.9, 0.6))
	# street lamps / garland poles with grapple anchors
	for sx in [-1.0, 1.0]:
		var p := Vector3(sx * 7.2, 0, -15.0)
		colbox(p, Vector3(0.3, 7.5, 0.3))
		vcyl(p, 0.2, 0.12, &"steel", 10)
		vcyl(p + Vector3(0, 0.12, 0), 0.13, 7.38, &"steel", 10, Basis.IDENTITY, 0.08)
		anchor(p + Vector3(0, 7.3, 0))
	var pa := Vector3(-7.2, 7.3, -15.0)
	var pb := Vector3(7.2, 7.3, -15.0)
	for k in 12:
		var t0 := float(k) / 12.0
		var t1 := float(k + 1) / 12.0
		var a := pa.lerp(pb, t0) - Vector3(0, 1.2 * sin(PI * t0), 0)
		var b := pa.lerp(pb, t1) - Vector3(0, 1.2 * sin(PI * t1), 0)
		vbar(a, b, 0.03, &"cable")
		if k % 2 == 1:
			vboxc(a - Vector3(0, 0.08, 0), Vector3(0.12, 0.14, 0.12), &"lamp_warm")
	light(Vector3(-3.0, 6.0, -15.0), 12.0, 1.8, Color(1.0, 0.8, 0.55))
	light(Vector3(3.0, 6.0, -15.0), 12.0, 1.8, Color(1.0, 0.8, 0.55))
	anchor(Vector3(0, 8.8, -31.0))
	colbox(Vector3(0, 8, -31.0), Vector3(0.3, 1.0, 0.3))
	vcyl(Vector3(0, 8, -31.0), 0.12, 0.9, &"steel", 8, Basis.IDENTITY, 0.08)
