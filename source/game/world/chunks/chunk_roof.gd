extends ChunkBase
const Roofs := preload("res://game/world/chunks/kit_roof.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Wall := preload("res://game/world/chunks/town_wall.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const Vegetation := preload("res://game/world/dress/vegetation.gd")
const HVAC := preload("res://game/world/chunks/sw_hvac.gd")
const DC := preload("res://game/world/chunks/dress_c.gd")
## Rooftop route (connector type rooftop_gap): roof_access = open fire-escape stairs up 10 m onto a roof; rooftop_run_a / _b =
## roof deck with a plank bridge over a 6-8 m gap (the main route), a drop to a lower roof with a ramp back up (branch + rejoin),
## grapple poles, a split-level service workshop and cover; roof_descent = roof deck then open stairs down 10 m to a door.

const R := &"rooftop_gap"

func meta() -> Dictionary:
	var w := 0.5 if variant == "access" else 0.6
	return {"biome": &"rooftop", "weight": w, "tags": PackedStringArray(["combat_room"])}

func fx_biome() -> StringName:
	return &"roof"

func _parapet(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	box(Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5), Vector3(x1 - x0, 1.0, z1 - z0), &"concrete")
	ChunkDress.parapet_cap(self, x0, x1, z0, z1, y)
	if x0 < 0.0:
		DC.parapet_x(self, x1, 1.0, z0, z1, y)
	else:
		DC.parapet_x(self, x0, -1.0, z0, z1, y)

## Deck-edge cornices + flashing at the two gap faces; the plank (x +-1.3) and the ramp landing are left clear.
func _gap_edges(z_gap1: float, ramp_x: float) -> void:
	var ra := ramp_x - 1.2
	var rb := ramp_x + 1.2
	var lo := -9.8
	var hi := 9.8
	var spans: Array = [[lo, -1.3], [1.3, hi]]
	var out: Array = []
	for sp in spans:
		if rb <= sp[0] or ra >= sp[1]:
			out.append(sp)
		else:
			if ra > sp[0]:
				out.append([sp[0], ra])
			if rb < sp[1]:
				out.append([rb, sp[1]])
	for sp in out:
		DC.fascia_z(self, sp[0], sp[1], z_gap1, 1.0, 0.0)
		DC.edge_x(self, maxf(sp[0], -9.5), minf(sp[1], 9.5), z_gap1, -1.0, 0.0)
	DC.fascia_z(self, -4.0, -1.3, -5.0, -1.0, 0.0)
	DC.fascia_z(self, 1.3, 4.0, -5.0, -1.0, 0.0)
	DC.edge_x(self, -3.5, -1.3, -5.0, 1.0, 0.0)
	DC.edge_x(self, 1.3, 3.5, -5.0, 1.0, 0.0)

## Gravel/bitumen membrane drawn 2 cm over a deck top (visual only, the collision top stays at y).
func _membrane(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	vbox(Vector3((x0 + x1) * 0.5, y - 0.004, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.024, z1 - z0), &"roof_gravel")      # its underside clear of what stands on the deck

func _chimney(base: Vector3, size: Vector3) -> void:
	var top := base + Vector3(0, size.y, 0)
	vbox(top, Vector3(size.x + 0.2, 0.14, size.z + 0.2), &"concrete")
	for dz in [-0.25, 0.25]:
		ChunkDress.vent_stack(self, top + Vector3(0, 0.14, dz * size.z), 0.7, 0.16, &"rust")

func _mast(p: Vector3, top_y: float) -> void:
	var top := p + Vector3.UP * top_y
	vcyl(top, 0.055, 0.9, &"steel_light", 6)
	for s in [-1.0, 1.0]:
		vbar(top + Vector3(0, 0.5, 0), top + Vector3(s * 0.24, 0.5, 0), 0.04, &"steel")
		vboxc(top + Vector3(s * 0.24, 0.5, 0), Vector3(0.11, 0.55, 0.16), &"trim_light")
	vcyl(top + Vector3.UP * 0.9, 0.08, 0.1, &"lamp_red", 8)

func _layout() -> void:
	match variant:
		"access": _access()
		"descent": _descent()
		_: _run(variant == "b")

## Concrete shaft with a painted band that climbs with the stair and dark posts. Four brick faces filled the view with orange.
func _shaft_lining(a: Vector3, b: Vector3, y0: float, y1: float) -> void:
	for s: float in [-1.0, 1.0]:
		var x := s * 3.478
		vbar(Vector3(x, a.y + 0.55, a.z), Vector3(x, b.y + 0.55, b.z), 0.044, &"panel_green", 1.5)
		vbar(Vector3(x, a.y + 1.36, a.z), Vector3(x, b.y + 1.36, b.z), 0.09, &"trim_light", 0.08)
		for i in 5:
			var z := lerpf(a.z, b.z, i / 4.0)
			vbox(Vector3(s * 3.44, y0, z), Vector3(0.14, y1 - y0, 0.26), &"trim")

func _access() -> void:
	set_bounds(-4, 4, -0.5, 11.5, -24, 0)
	entry(Vector3(0, 0, 0))
	exit_(Vector3(0, 10, -24), Vector3(0, 0, -1), R)
	floor_(-4, 4, -24, 0, 0, &"concrete_dark")
	# The landing used to be a suspended slab with an open six-metre void below.
	box(Vector3(0, 0, -21), Vector3(8, 9.5, 6), &"brick")
	_stair_canopy(10.0, -8.0, 0.0)
	wall_z(-0.25, -4, 4, 0, 11, [0.0], &"concrete")
	wall_x(-3.75, -24, 0, 0, 11, [], &"concrete")
	wall_x(3.75, -24, 0, 0, 11, [], &"concrete")
	_shaft_lining(Vector3(0, 0, -2), Vector3(0, 10, -18), 0.0, 10.9)
	stairs(Vector3(0, 0, -2.0), Vector3(0, 10, -18.0), 3.0, &"steel_light")
	floor_(-4, 4, -24, -18, 10, &"concrete", 0.5)
	_membrane(-3.8, 3.8, -23.9, -18.1, 10)
	box(Vector3(-3, 10, -21), Vector3(1.2, 0.5, 2.0), &"brick", true)     # chimney stack on the deck side
	_chimney(Vector3(-3, 0, -21), Vector3(1.2, 10.5, 2.0))
	cover_col(Vector3(2.5, 10, -21.5), Vector3(1.6, 1.2, 1.6))
	HVAC.unit(self, Vector3(2.5, 10, -21.5), Vector3(1.6, 1.2, 1.6), &"paint_blue", -PI * 0.5)
	ChunkDress.vent_stack(self, Vector3(3.35, 10, -18.7), 1.5, 0.2)
	ChunkDress.antenna(self, Vector3(-3.4, 10, -23.3), 5.5)
	skyline(bounds.position.y - 38.0, 22.0)
	skyline_roofs(10.0)
	cover_col(Vector3(-2.2, 10, -19.3), Vector3(1.2, 1.0, 1.2))
	DC.crate(self, Vector3(-2.2, 10, -19.3), Vector3(1.2, 1.0, 1.2))
	for sx in [-1.0, 1.0]:
		ChunkDress.parapet_cap(self, 3.5 if sx > 0.0 else -4.0, 4.0 if sx > 0.0 else -3.5, -24, -18, 10)
		DC.parapet_x(self, sx * 3.5, -sx, -24, -18, 10)
	DC.deck_wear(self, -3.5, 3.5, -24, -18, 10, 1.0)
	DC.hatch(self, Vector3(2.6, 10, -23.1), 0.0)
	DC.deck_cable(self, Vector3(1.7, 10.02, -21.5), Vector3(1.7, 10.02, -23.0))
	DC.dish(self, Vector3(-3.0, 10, -19.4), 0.9, 0.4)
	anchor(Vector3(0, 9.5, -10))
	boxc(Vector3(0, 10.3, -10), Vector3(7, 0.4, 0.5), &"steel")
	slot(Vector3(2, 10, -22), &"elevated")
	slot(Vector3(-1, 10, -20), &"elevated")
	slot(Vector3(0, 3, -6), &"ground")
	alt("rooftop")
	_stair_guides(Vector3(0, 0, -2), Vector3(0, 10, -18))
	_vegetate_access()

func _descent() -> void:
	set_bounds(-4, 4, -10.5, 4.0, -24, 0)
	entry(Vector3(0, 0, 0), R)
	exit_(Vector3(0, -10, -24))
	floor_(-4, 4, -6.5, 0, 0, &"concrete", 0.5)
	_membrane(-3.5, 3.5, -6.4, -0.1, 0)
	skyline(bounds.position.y - 38.0, 22.0)
	skyline_roofs(0.0)
	wall_x(-3.75, -24, -6.5, -10.5, 1, [], &"concrete")
	wall_x(3.75, -24, -6.5, -10.5, 1, [], &"concrete")
	_shaft_lining(Vector3(0, 0, -6.5), Vector3(0, -10, -22), -10.0, 0.9)
	_parapet(-4, -3.5, -6.5, 0, 0)
	_parapet(3.5, 4, -6.5, 0, 0)
	floor_(-4, 4, -24, 0, -10, &"concrete_dark")
	box(Vector3(0, -10, -3.25), Vector3(8, 9.5, 6.5), &"brick")
	_stair_canopy(0.0, -24.0, -14.0)
	# Stair house above the canopy, too high to climb: from the low roof one ran over the end wall into nothing.
	box(Vector3(0, 0.92, -18.9), Vector3(7.4, 2.7, 9.8), &"panel_blue")
	vbox(Vector3(0, 3.62, -18.9), Vector3(7.8, 0.16, 10.0), &"trim")
	vbox(Vector3(0, 1.5, -13.96), Vector3(4.2, 1.1, 0.06), &"glass_dark")
	for x: float in [-1.4, 0.0, 1.4]:
		vbox(Vector3(x, 1.6, -13.93), Vector3(1.2, 0.9, 0.06), &"pane_warm")
	box(Vector3(0, -10.5, -23.75), Vector3(8, 0.5, 0.5), &"concrete_dark")
	stairs(Vector3(0, 0, -6.5), Vector3(0, -10, -22.0), 3.0, &"steel_light")
	wall_z(-23.75, -4, 4, -10.0, 2.5, [0.0], &"concrete")
	cover_col(Vector3(-2.6, 0, -3), Vector3(1.6, 1.2, 1.6))
	HVAC.unit(self, Vector3(-2.6, 0, -3), Vector3(1.6, 1.2, 1.6), &"paint_green", PI * 0.5)
	cover_col(Vector3(2.6, 0, -1.5), Vector3(1.4, 1.0, 1.4))
	DC.crate(self, Vector3(2.6, 0, -1.5), Vector3(1.4, 1.0, 1.4), true)
	DC.deck_wear(self, -3.5, 3.5, -6.5, 0, 0, 2.0)
	DC.dish(self, Vector3(-3.0, 0, -5.4), 0.4, 0.42)
	DC.hatch(self, Vector3(2.6, 0, -4.4), 0.3)
	ChunkDress.vent_stack(self, Vector3(3.2, 0, -5.4), 1.3, 0.18)
	# Hoist frame over the stairs, high enough that one looks down the whole flight under it.
	anchor(Vector3(0, 3.0, -10))
	boxc(Vector3(0, 3.3, -10), Vector3(7.5, 0.36, 0.4), &"steel")
	vbox(Vector3(0, 3.02, -10), Vector3(0.5, 0.12, 0.3), &"paint_yellow")
	for s: float in [-1.0, 1.0]:
		box(Vector3(s * 3.75, 1.0, -10), Vector3(0.3, 2.2, 0.3), &"steel")
		vbar(Vector3(s * 3.72, 1.7, -10), Vector3(s * 2.5, 3.16, -10), 0.14, &"trim")
		vbar(Vector3(s * 3.72, 3.3, -10.1), Vector3(s * 3.72, 3.3, -14.0), 0.2, &"steel")
	slot(Vector3(1.5, 0, -4), &"elevated")
	slot(Vector3(-1.5, 0, -2), &"elevated")
	slot(Vector3(0, -10, -20), &"ground")
	alt("rooftop")
	_stair_guides(Vector3(0, 0, -6.5), Vector3(0, -10, -22))
	ChunkDress.door_surround(self, 0, -23.5, 1, -10, DOOR_W, DOOR_H)
	_vegetate_descent()

## Flags follow the actual tread spacing, including the descending flight's negative rise.
func _stair_guides(a: Vector3, b: Vector3) -> void:
	var up := b.y > a.y
	var lamp := &"lamp_warm" if up else &"lamp_cool"
	var finish := &"paint_yellow" if up else &"paint_white"
	var n := int(absf(b.y - a.y) / 0.22)
	for i in n:
		if i >= 4 and i < n - 4 and i % 5 != 0:
			continue
		# The exposed nose is on the far edge when traversing downwards.
		var front := a.lerp(b, float(i if up else i + 1) / n)
		front.y = lerpf(a.y, b.y, (i + 0.5) / n)
		vboxc(front, Vector3(2.84, 0.035, 0.085), finish)
	# Place the approach warning on the level deck as well. A descending
	# first tread is below the sightline until the player reaches the edge.
	for lip: Vector3 in [a + Vector3.BACK * 0.21, b + Vector3.FORWARD * 0.21]:
		vboxc(lip + Vector3.UP * 0.016, Vector3(2.92, 0.038, 0.31), &"trim")
		vboxc(lip + Vector3.UP * 0.041, Vector3(2.13, 0.012, 0.106), finish)
		for x: float in [-1.25, 1.25]:
			vboxc(lip + Vector3(x, 0.041, 0), Vector3(0.20, 0.012, 0.17), &"lamp_dim" if up else &"lamp_cool_dim")
	for s: float in [-1, 1]:
		var offset := Vector3(s * 1.465, 0.95, 0)
		var rise := Vector3.UP * ((b.y - a.y) / (2 * n))
		vbar(a + offset + rise, b + offset - rise, 0.068, finish)
		for i in 5:
			var p := a.lerp(b, (i + 0.5) / 5.0) + Vector3(s * 3.42, 0.65, 0)
			vboxc(p, Vector3(0.16, 0.58, 1.63), &"trim")
			vboxc(p - Vector3.RIGHT * s * 0.092, Vector3(0.04, 0.16, 1.32), lamp)
	# Illuminate the entry, where the roof masks the sun, and the distant landing.
	light(a.lerp(b, 0.09) + Vector3.UP * 1.6, 6.7, 2.15, Color("ffd093") if up else Color("8fd9ff"))
	light(a.lerp(b, 0.79) + Vector3.UP * 1.85, 7.2, 1.6, Color("b8e4ff") if up else Color("ffcb83"))

## A stepped stair head masks the low door and the bare roof of its neighbour.
## The central flight, upper deck and grapple crossbeam remain open.
func _stair_canopy(deck: float, z0: float, z1: float) -> void:
	floor_(-3.5, 3.5, z0, z1, deck + 0.92, &"steel", 0.34)
	_membrane(-3.47, 3.47, z0 + 0.04, z1 - 0.04, deck + 0.92)
	for end: float in [z0 + 0.22, z1 - 0.22]:
		ChunkDress.ceiling_beam(self, -3.5, 3.5, end, deck + 0.58)
	for side: float in [-1, 1]:
		var x := 2.58 * side
		box(Vector3(x, deck + 0.92, (z0 + z1) * 0.5), Vector3(1.15, 0.54, 2.7), &"steel_light")
		for i in 5:
			vbox(Vector3(x, deck + 1.46, (z0 + z1) * 0.5 - 1 + i * 0.5), Vector3(1.08, 0.03, 0.26), &"trim")

## The bridge and both drops stay open. Only the outside walls of the lower
## service court and the shoulders beyond the eight-metre landings are solid.
func _service_edges(gap_z: float, length: float, lower: float) -> void:
	# Thicken the buried slab upward into the solid decks, keeping the chunk bottom and walking surfaces fixed.
	colbox(Vector3(0, bounds.position.y, -length * 0.5), Vector3(20, BACKING, length))
	for side: float in [-1, 1]:
		var x := 9.8 * side
		Wall.house(self, Vector3(9.5 * side, lower, 0), Vector3(9.5 * side, lower, gap_z), Vector3.LEFT * side, 1.0 - lower, {"floors": [2.9], "deep": 0.0, "bay": 3.6, "window": Vector2(1.5, 1.8)})
		# Service cabinets and louvres form a solid end face to either side of each connector.
		for is_exit: bool in [false, true]:
			var z := -length + 0.22 if is_exit else -0.22
			var inside := 1.0 if is_exit else -1.0
			var floor_y := 0.0 if is_exit else lower
			var h := 2.75 if is_exit else 2.15
			box(Vector3(6.8 * side, floor_y, z), Vector3(5.6, h - floor_y, 0.44), &"corrugated")
			vbox(Vector3(6.8 * side, h, z), Vector3(5.65, 0.10, 0.44), &"steel_light")
			for bay: float in [5.47, 8.13]:
				vbox(Vector3(side * bay, h - 1.67, z + inside * 0.24), Vector3(2.35, 1.37, 0.08), &"trim")
				for j in 6:
					vbox(Vector3(side * bay, h - 1.51 + j * 0.19, z + inside * 0.31), Vector3(2.22, 0.085, 0.09), &"steel_light")
			vbox(Vector3(side * 4.12, 0.12, z + inside * 0.24), Vector3(0.2, 1.66, 0.08), &"hazard")

func _run(b: bool) -> void:
	var gap := 8.0 if b else 6.0
	var z_gap1 := -5.0 - gap
	var wing_start := z_gap1 - 13.0
	var L := -wing_start + 12.0
	set_bounds(-10, 10, -8.5, 9.0, -L, 0)
	entry(Vector3(0, 0, 0), R)
	exit_(Vector3(0, 0, -L), Vector3(0, 0, -1), R)
	# near deck, bridge, main deck
	box(Vector3(0, -8, -2.5), Vector3(8, 8, 5), &"concrete_dark")
	_parapet(-4, -3.6, -5, 0, 0)
	_parapet(3.6, 4, -5, 0, 0)
	box(Vector3(0, -8, (z_gap1 - L) * 0.5), Vector3(20, 8, L + z_gap1), &"concrete_dark", true)
	_membrane(-3.5, 3.5, -4.9, -0.1, 0)
	_membrane(-9.5, 9.5, -L + 0.1, z_gap1 - 0.1, 0)
	skyline(bounds.position.y - 38.0, 24.0)
	skyline_roofs(0.0)
	ChunkDress.windows(self, Vector3(-7.5, -2.4, z_gap1), Vector3.RIGHT, 6, 3.0, [0.0], Vector3(0, 0, 1))
	ChunkDress.windows(self, Vector3(-2.0, -2.4, -5.0), Vector3.RIGHT, 2, 4.0, [0.0], Vector3(0, 0, -1))
	ChunkDress.pipe_run(self, Vector3(9.3, 0.35, -L + 0.6), Vector3(9.3, 0.35, z_gap1 - 0.6), 0.09)
	ChunkDress.pipe_run(self, Vector3(-9.3, 0.35, -L + 0.6), Vector3(-9.3, 0.35, z_gap1 - 0.6), 0.06, &"rust")
	_parapet(-10, -9.6, -L, z_gap1, 0)
	_parapet(9.6, 10, -L, z_gap1, 0)
	boxc(Vector3(0, -0.15, (-5 + z_gap1) * 0.5), Vector3(3.0, 0.3, -5 - z_gap1), &"steel_light")   # bridge, 3 m wide (main route)
	for z in [-5.0, z_gap1]:
		boxc(Vector3(0.0, -0.3, z), Vector3(3.6, 0.2, 0.6), &"steel")
	if b:
		pillar(Vector3(0, -8, (-5 + z_gap1) * 0.5), 7.8, 0.5)
	# lower roof (drop) + ramp back to the main deck
	# the lower roof also runs under the sides of the near deck (z -5..0): before, stepping off its +z edge dropped the player
	# into a bottomless void inside the chunk
	if not b:
		box(Vector3(0, -8, (-5 + z_gap1) * 0.5), Vector3(20, 3, -5 - z_gap1), &"corrugated_rust")
		for sx in [-7.0, 7.0]:
			box(Vector3(sx, -8, -2.5), Vector3(6, 3, 5), &"corrugated_rust")
		ramp(Vector3(8, -5, -4.2), Vector3(8, 0, z_gap1), 2.0, &"steel")          # below 40 degrees, so that enemies find out as well
	else:
		# full-width lower roof under the gap and beside the near deck: a miss on the plank drops onto a roof (ramp back up), not into the void
		box(Vector3(0, -8, (-5 + z_gap1) * 0.5), Vector3(20, 3.2, -5 - z_gap1), &"corrugated_rust")
		for sx in [-7.0, 7.0]:
			box(Vector3(sx, -8, -2.5), Vector3(6, 3.2, 5), &"corrugated_rust")
		ramp(Vector3(-7, -4.8, -5.5), Vector3(-7, 0, z_gap1), 2.0, &"steel")
	var rise := Vector3(-7.0 if b else 8.0, -4.8 if b else -5.0, -5.5 if b else -4.2)
	for t: float in [0.55, 0.9]:
		var under := rise.lerp(Vector3(rise.x, 0, z_gap1), t)
		for x: float in [-0.85, 0.85]:
			vbox(Vector3(rise.x + x, rise.y, under.z), Vector3(0.14, under.y - rise.y - 0.25, 0.14), &"trim")
		vbar(Vector3(rise.x - 0.85, rise.y + 0.2, under.z), Vector3(rise.x + 0.85, under.y - 0.4, under.z), 0.08, &"trim")
	_service_edges(z_gap1, L, -4.8 if b else -5.0)
	_return_marking(b, z_gap1)
	# deck furniture
	var zc := (z_gap1 + wing_start) * 0.5
	cover_col(Vector3(-5, 0, zc + 3), Vector3(2.6, 1.4, 2.0))
	HVAC.unit(self, Vector3(-5, 0, zc + 3), Vector3(2.6, 1.4, 2.0), &"paint_blue", 0.0, true)
	DC.deck_cable(self, Vector3(-6.3, 0.02, zc + 3.7), Vector3(-9.3, 0.02, zc + 3.7))
	DC.deck_cable(self, Vector3(-6.3, 0.02, zc + 3.7), Vector3(-6.3, 0.02, zc + 3.0))
	DC.hatch(self, Vector3(-6.4, 0, zc - 5.3), 0.0)
	DC.skylight(self, Vector3(3.2, 0, zc + 5.0), 1.6, 1.2, 0.0)
	DC.dish(self, Vector3(8.9, 0, zc - 5.6), -0.5)
	DC.deck_wear(self, -9.5, 9.5, -L, z_gap1, 0, 3.0 if b else 5.0)
	DC.deck_wear(self, -3.5, 3.5, -5.0, 0.0, 0, 7.0, 0.8)
	DC.deck_wear(self, -9.5, 9.5, z_gap1 + 0.2, -4.7, (-4.8 if b else -5.0) - 0.02, 11.0, 0.7)
	_gap_edges(z_gap1, -7.0 if b else 8.0)
	DC.bridge(self, z_gap1, -7.0 if b else 8.0, -4.8 if b else -5.0, 1.43)
	# Paired edge reflectors two metres apart give a distance cue from either
	# deck. The cold set echoes the signal board, the warm set the plant room.
	for i in int(gap / 2.0):
		for x: float in [-1.43, 1.43]:
			vboxc(Vector3(x, 0.022, -6.0 - i * 2.0), Vector3(0.108, 0.012, 0.28),
					&"lamp_cool_dim" if b else &"lamp_dim")
	DC.window_life(self, Vector3(0, 0, 1), z_gap1, -7.5, 3.0, 6, [-2.4], [0.0])
	DC.window_life(self, Vector3(0, 0, -1), -5.0, -2.0, 4.0, 2, [-2.4], [0.0])
	cover_col(Vector3(5.5, 0, zc - 2), Vector3(2.0, 1.2, 2.4))
	DC.crate(self, Vector3(5.5, 0, zc - 2), Vector3(2.0, 1.2, 2.4), true)
	var condenser := Vector3(-2.8 if b else 2.8, 0, zc)
	cover_col(condenser, Vector3(1.6, 1.0, 1.6))
	HVAC.unit(self, condenser, Vector3(1.6, 1.0, 1.6), &"paint_green", PI * (0.5 if b else -0.5))
	var stack := zc - 3 if not b else wing_start - 9.2      # b: behind the letters, not in front of them
	box(Vector3(-8.5, 0, stack), Vector3(1.4, 4.5, 3.0), &"brick", true)   # chimney, wallrun
	_chimney(Vector3(-8.5, 0, stack), Vector3(1.4, 4.5, 3.0))
	ChunkDress.ladder(self, Vector3(-7.73, 0, stack), 4.5, PI * 0.5)
	ChunkDress.vent_stack(self, Vector3(9.0, 0, zc + 3.0), 1.5, 0.2)
	ChunkDress.antenna(self, Vector3(6.6, 0, wing_start + 3.0), 6.0)
	if b:
		colbox(Vector3(7, 0, zc + 4), Vector3(2.8, 3.0, 2.8), true)   # water tank (collision box, tank drawn below)
		ChunkDress.water_tank(self, Vector3(7, 0, zc + 4), 1.38, 2.0)
		for k in 4:
			vbar(Vector3(7 + (1.0 if k % 2 else -1.0) * 1.34, 0, zc + 4 + (1.0 if k < 2 else -1.0) * 1.34), Vector3(7 + (1.0 if k % 2 else -1.0) * 1.34, 3.0, zc + 4 + (1.0 if k < 2 else -1.0) * 1.34), 0.12, &"steel")
	else:
		ChunkDress.vent_stack(self, Vector3(-9.0, -5, (-5 + z_gap1) * 0.5), 1.1, 0.2, &"rust")
		box(Vector3(4.0, -5, (-5 + z_gap1) * 0.5), Vector3(1.6, 0.3, 1.6), &"steel")
		vbox(Vector3(4.0, -4.7, (-5 + z_gap1) * 0.5), Vector3(1.3, 0.05, 1.3), &"glass_dark")
	for sx in [-1.0, 1.0]:
		pillar(Vector3(sx * 8.8, 0, z_gap1 - 1), 8.0, 0.3)
		DC.pole_base(self, Vector3(sx * 8.8, 0, z_gap1 - 1), 8.0, [-PI * 0.5])
		anchor(Vector3(sx * 8.8, 7.6, z_gap1 - 1))
		_mast(Vector3(sx * 8.8, 0, z_gap1 - 1), 8.0)
	pillar(Vector3(-2.6, 0, -2.5), 8.0, 0.3)
	DC.pole_base(self, Vector3(-2.6, 0, -2.5), 8.0, [])          # no guy wires, they ended in the floor of the way in
	anchor(Vector3(-2.6, 7.6, -2.5))
	_mast(Vector3(-2.6, 0, -2.5), 8.0)
	slot(Vector3(-5, 0, zc - 4), &"ground")
	slot(Vector3(6, 0, zc + 1), &"ground")
	slot(Vector3(0, 0, -L + 2.0), &"ground")
	slot(Vector3(-3.5 if not b else 4.5, -5 if not b else -4.8, (-5 + z_gap1) * 0.5), &"flank")
	slot(Vector3(0, 0, -2), &"entrance")
	alt("rooftop")
	alt("drop")

	_workshop(1.0 if b else -1.0, wing_start)
	_vegetate_run(b, zc, z_gap1, L, condenser)
	# a: the house grows its own food up here. b: the cinema below, letters on the roof, its poorest seats too.
	var life := Roofs.new(self)
	if b:
		# On the left half of the roof, its struts stand clear of the way in the middle.
		life.letters(Vector3(-5.6, 0, wing_start + 1.0), 0.0, "KINO")
		life.open_air(Vector3(-6.0, 0, wing_start - 4.6), 0.0)
	else:
		for i in 2:
			life.bed(Vector3(-4.4, 0, z_gap1 - 6.4 - i * 2.2), 0.0, i)
		life.bed(Vector3(7.6, 0, z_gap1 - 3.4), PI * 0.5, 2)
		life.glasshouse(Vector3(6.6, 0, wing_start - 1.0), 0.0)
		life.hives(Vector3(-7.9, 0, z_gap1 - 5.0), 0.5)
	HallFill.run(self, {"tags": "roof", "pieces": false, "walls": false, "islands": 2, "way": 1.5, "floor": 0.8,
		"island_ids": [&"tarp", &"crates", &"sandbags", &"bricks", &"reel"]})

## The lower terrace can be reached from both sides of the plank. Point back to the
## recovery ramp on the opposite wall, with a matching line on the actual slope.
func _return_marking(b: bool, far_z: float) -> void:
	var foot := Vector3(-7 if b else 8, -4.8 if b else -5, -5.5 if b else -4.2)
	var crest := Vector3(foot.x, 0, far_z)
	var sign_x := signf(foot.x)
	var paint := &"paint_white" if b else &"paint_yellow"
	for side: float in [-1, 1]:
		var shift := Vector3(side * 0.86, 0.024, 0)
		vbar(foot + shift, crest + shift, 0.13, paint, 0.014)
		var board := Vector3(side * 4.93, foot.y + 1.65, far_z + 0.07)
		vboxc(board, Vector3(2.36, 1.04, 0.14), &"trim")
		for k in [-0.39, 0.39]:
			var tip := board + Vector3(k + sign_x * 0.27, 0, 0.1)
			for y in [-0.36, 0.36]:
				vbar(tip, tip + Vector3(-sign_x * 0.49, y, 0), 0.04, &"lamp_cool" if b else &"lamp_warm", 0.13)

## A two-level service room on the far deck. The open centre remains the fastest
## route. The two shorter sides open onto the lower walkway, with a window across it.
func _workshop(s: float, z: float) -> void:
	var cx := s * 4.3
	var panel := &"panel_blue" if s > 0 else &"panel_green"
	var near_z := z - 2.5
	var far_z := z - 10.0
	for dir in [-1.0, 1.0]:
		var face := near_z if dir > 0 else far_z
		wall_z(face - dir * 0.2, cx - 2.1, cx + 2.1, 0, 4, [cx], panel, 0.4, true, 2.6, 3.0)
		ChunkDress.door_surround(self, cx, face, dir, 0, 2.6, 3, false)
		vboxc(Vector3(cx, 4.28, face + dir * 0.04), Vector3(4.36, 0.26, 0.1), &"steel_light")
		vboxc(Vector3(cx, 3.58, face + dir * 0.07), Vector3(1.46, 0.24, 0.14), &"trim")
		vboxc(Vector3(cx, 3.58, face + dir * 0.15), Vector3(1.28, 0.11, 0.035), &"lamp_dim")
	wall_x(s * 6.2, far_z + 0.4, near_z - 0.4, 0, 4, [], panel, 0.4)
	window_x(s * 2.4, far_z + 0.4, near_z - 0.4, 0, 4, z - 6, 3.0, 0.95, 3.0, panel, 0.4)
	# The structural sill and lintel belong to window_x. Flash both faces independently.
	for h in [0.94, 3.03]:
		vboxc(Vector3(s * 2.145, h, z - 6), Vector3(0.13, 0.085, 3.36), &"trim")
		vboxc(Vector3(s * 2.64, h, z - 6), Vector3(0.1, 0.085, 3.36), &"trim")
	for dz in [-4.56, -7.44]:
		vboxc(Vector3(s * 2.38, 1.98, z + dz), Vector3(0.52, 2, 0.13), &"trim")
	ChunkDress.hung_pipe(self, Vector3(s * 5.65, 3.4, near_z - 0.4), Vector3(s * 5.65, 3.4, far_z + 0.4), 0.09, &"steel_light", 4)
	ChunkDress.ceiling_beam(self, cx - 1.7, cx + 1.7, z - 6, 4)
	ChunkDress.cage_light(self, Vector3(cx, 3.6, z - 6))
	light(Vector3(cx, 3.35, z - 6), 5.5, 1.3, Color(1.0, 0.85, 0.72))
	floor_(cx - 2.1, cx + 2.1, far_z, near_z, 4.5, &"concrete")
	_membrane(cx - 2.0, cx + 2.0, far_z + 0.1, near_z - 0.1, 4.5)
	_workshop_beacon(cx, near_z, s)
	stairs(Vector3(s * 7.55, 0, z - 1), Vector3(s * 7.55, 4.5, z - 8), 1.9, &"steel_light")
	var inside := s * 6.4
	var edge := s * 8.65
	floor_(minf(inside, edge), maxf(inside, edge), far_z, z - 8, 4.5, &"steel", 0.3)
	for dz in [-9.9, -8.1]:
		vbar(Vector3(edge, 4.2, z + dz), Vector3(inside, 3, z + dz), 0.11, &"steel")
		vbar(Vector3(edge, 4.5, z + dz), Vector3(edge, 5.45, z + dz), 0.05, &"steel")
	for h in [5, 5.45]:
		vbar(Vector3(edge, h, z - 9.9), Vector3(edge, h, z - 8.1), 0.05, &"steel")
	vboxc(Vector3(s * 7.525, 4.35, far_z - 0.01), Vector3(2.25, 0.22, 0.025), &"hazard")
	anchor(Vector3(s * 2.2, 4.25, near_z))
	# High cover leaves a two-metre landing. Equipment across the lane breaks up the low flank.
	var top := Vector3(cx, 4.5, z - 4.35)
	cover_col(top, Vector3(2.0, 1.3, 1.8))
	HVAC.unit(self, top, Vector3(2.0, 1.3, 1.8), &"paint_blue", -s * PI * 0.5)
	ChunkDress.vent_stack(self, Vector3(s * 5.75, 4.5, z - 4.2), 1.7, 0.21)
	DC.deck_cable(self, Vector3(s * 5.3, 4.52, z - 4.2), Vector3(s * 5.75, 4.52, z - 4.2))
	# The inner edge leaves the landing and elevated slot open on both mirrored decks.
	var fan := Vector3(s * 3.12, 4.5, z - 9.31)
	var lamp := Vector3(s * 2.98, 4.5, z - 6.72)
	_roof_utility(&"roof_fan", fan)
	_roof_utility(&"twin_worklight", lamp)
	var first_utility := _cols.size()
	colbox(fan, Vector3(1.46, 1.43, 0.87))
	colbox(fan + Vector3.UP * 1.43, Vector3(0.94, 0.30, 0.75))
	# Keep shots clear either side of the tripod and below the light heads.
	colbox(lamp, Vector3(0.14, 1.66, 0.14))
	colbox(lamp + Vector3(0, 1.66, 0.03), Vector3(1.11, 0.52, 0.34))
	for i in range(first_utility, _cols.size()):
		_prop_cols[i] = true
	DC.deck_cable(self, lamp + Vector3.UP * 0.02, fan + Vector3.UP * 0.02)
	var low := Vector3(-s * 5.0, 0, z - 6.6)
	cover_col(low, Vector3(2.2, 1.4, 2.8))
	HVAC.unit(self, low, Vector3(2.2, 1.4, 2.8), &"paint_blue" if s < 0 else &"paint_green", s * PI * 0.5, true)
	slot(Vector3(-s * 5, 0, z - 9.5), &"flank")
	slot(Vector3(cx, 4.5, z - 8.5), &"elevated")
	alt("interior")
	alt("catwalk")

## Distant silhouettes distinguish the plant room from the radio room before the jump.
func _workshop_beacon(cx: float, z: float, s: float) -> void:
	var base := Vector3(cx, 4.5, z - 0.38)
	if s < 0:
		for i in 2:
			var p := base + Vector3.RIGHT * (0.82 + 0.74 * i)
			var h := 3.68 - i * 0.75
			colbox(p, Vector3(0.54, h, 0.54))
			vcyl(p, 0.27, h, &"paint_red", 12)
			for j in 3:
				vcyl(p + Vector3.UP * (h - 0.6 - j * 0.68), 0.28, 0.32, &"paint_white", 12)
			vcyl(p + Vector3.UP * (h - 0.14), 0.32, 0.14, &"trim", 12)
			vcyl(p + Vector3.UP * h, 0.12, 0.15, &"lamp_red", 8)
	else:
		for x in [-1.4, 1.4]:
			box(base + Vector3.RIGHT * x, Vector3(0.16, 2.1, 0.22), &"steel")
		box(base + Vector3.UP * 2.1, Vector3(3.83, 1.28, 0.33), &"paint_blue")
		for j in 8:
			var face := base + Vector3(-1.54 + 0.44 * j, 2.26, 0.185)
			vbox(face, Vector3(0.28, 0.96, 0.055), &"lamp_cool_dim" if j % 3 else &"glass_dark")

## Overgrowth (ART-OUT): weeds in membrane cracks, edge tufts at the parapets, planters + rubble. Lanes (plank bridge, landing past
## the gap, stair heads, exit) stay clear; plants are visual only.
func _vegetate_access() -> void:
	var v := Vegetation.new(self)
	v.keep(Rect2(1.55, -22.55, 2.0, 2.1))
	v.keep(Rect2(-1.5, -24.0, 3.0, 6.5))                  # stair head to exit lane
	v.line(Vector3(-3.35, 10, -23.6), Vector3(-3.35, 10, -18.4), 9, 0.15, Vegetation.ROOF)
	v.line(Vector3(3.35, 10, -23.6), Vector3(3.35, 10, -18.4), 9, 0.15, Vegetation.ROOF)
	v.line(Vector3(-3.5, 10, -23.7), Vector3(3.5, 10, -23.7), 8, 0.12, Vegetation.ROOF)
	v.ring(Vector3(2.5, 10, -21.5), 1.5, 6, Vegetation.ROOF)
	v.ring(Vector3(-3, 10, -21), 1.3, 5, Vegetation.ROOF)
	v.finish()

func _vegetate_descent() -> void:
	var v := Vegetation.new(self)
	v.keep(Rect2(-2.95, -4.1, 2.2, 2.2))
	v.keep(Rect2(-1.6, -6.5, 3.2, 6.5))                   # centre lane to the stair head
	v.line(Vector3(-3.3, 0, -6.0), Vector3(-3.3, 0, -0.5), 8, 0.15, Vegetation.ROOF)
	v.line(Vector3(3.3, 0, -6.0), Vector3(3.3, 0, -0.5), 8, 0.15, Vegetation.ROOF)
	v.ring(Vector3(-1.8, 0, -3), 1.5, 6, Vegetation.ROOF)
	v.ring(Vector3(2.0, 0, -1.5), 1.2, 4, Vegetation.ROOF)
	v.finish()

func _vegetate_run(b: bool, zc: float, z_gap1: float, L: float, condenser: Vector3) -> void:
	var v := Vegetation.new(self)
	v.keep(Rect2(-1.4, -L, 2.8, L + z_gap1))   # plank / exit lane (x -1.4..1.4)
	v.keep(Rect2(-3.2, z_gap1 - 3.5, 6.4, 3.5))           # landing past the gap
	v.keep(Rect2(-3.2, -L, 6.4, 3.0))                     # exit approach
	v.keep(Rect2(condenser.x - 1.5, zc - 1.45, 3.0, 2.9)) # fan guard and return line
	v.keep(Rect2(-6.65, zc + 1.05, 3.3, 3.35))          # main chiller and service curb
	v.keep(Rect2(1.8 if b else -8.8, -L, 7.0, 12.4))   # service walkway and stair approaches
	v.keep(Rect2(-7.1 if b else 3.5, -L + 3.6, 3.6, 3.6)) # rear roof penetrations
	var deck_n := 20.0
	v.line(Vector3(-8.9, 0, -L + 0.6), Vector3(-8.9, 0, z_gap1 - 0.6), 14, 0.25, Vegetation.ROOF)
	v.line(Vector3(8.9, 0, -L + 0.6), Vector3(8.9, 0, z_gap1 - 0.6), 14, 0.25, Vegetation.ROOF)
	v.line(Vector3(-9.5, 0, -L + 0.4), Vector3(9.5, 0, -L + 0.4), 12, 0.2, Vegetation.ROOF)
	v.line(Vector3(-9.5, 0, z_gap1 - 0.4), Vector3(9.5, 0, z_gap1 - 0.4), 12, 0.2, Vegetation.ROOF)
	v.patch(Rect2(-9.3, -L + 0.5, 18.6, L + z_gap1 - 1.0), 0.0, deck_n, Vegetation.ROOF)
	v.ring(Vector3(-5, 0, zc + 3), 2.2, 6, Vegetation.ROOF)
	v.ring(Vector3(5.5, 0, zc - 2), 1.8, 6, Vegetation.ROOF)
	v.ring(condenser, 1.55, 3, Vegetation.ROOF)
	v.ring(Vector3(-8.5, 0, zc - 3 if not b else z_gap1 - 22.2), 1.9, 6, Vegetation.ROOF)
	v.ring(Vector3(9.0, 0, zc + 3.0), 0.7, 3, Vegetation.ROOF)
	if not b:
		v.planter(Vector3(-7.4, 0, zc + 5.0), Vector3(1.0, 0.6, 2.2))
	v.planter(Vector3(7.9, 0, zc - 4.6), Vector3(1.0, 0.6, 2.0))
	# lower roof under the gap (drop route): y -5 (a) / -4.8 (b); ramp strip + slot stay clear
	var ly := -5.0 if not b else -4.8
	v.keep(Rect2(6.4 if not b else -8.6, z_gap1, 3.2, -5.0 - z_gap1))
	v.keep(Rect2(-5.0 if not b else 3.0, (-5.0 + z_gap1) * 0.5 - 1.5, 3.0, 3.0))
	v.patch(Rect2(-9.3, z_gap1 + 0.5, 18.6, -5.0 - z_gap1 - 1.0), ly, 10, Vegetation.ROOF)
	v.finish()

func _roof_utility(id: StringName, p: Vector3) -> void:
	var model := ChunkLvl._scene("res://assets/models/oms_utilities/%s.glb" % id).instantiate() as Node3D
	model.position = p
	add_child(model)
	_register_kit(model, id)
