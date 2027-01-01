extends ChunkLvl
## A freight stop splits at right angles. The street and the woodland cut
## turn independently, run alongside one another, then meet at a shared mill.
const Forest := preload("res://game/world/chunks/forest_mesh.gd")
const Fixtures := preload("res://game/world/chunks/dress_b.gd")
const Street := preload("res://game/world/chunks/dress_c.gd")
const Head := preload("res://game/world/chunks/tunnel_head.gd")
## The yard centres must be at least 28 + 23.5 m apart. The bends supply 42 m
## plus the gateways. Offset the return doors equally to keep the merge sockets.
const GATEWAY := {&"shop_street": 6.0, &"pine_trail": 4.0}
const EXIT_TOWN := 12.0 + GATEWAY[&"shop_street"]
const EXIT_WOODS := -12.0 - GATEWAY[&"pine_trail"]
var _cover_n := 0
var _is_woods := false

func meta() -> Dictionary:
	var tags := PackedStringArray(["combat_room"])
	if chunk_id == &"railway_fork":
		tags.append("fork")
	else:
		tags.append("district_lane")
	return {"biome": &"industrial", "weight": 0.62, "tags": tags}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	# Use the streamer's 8 m exterior gap. Only the mill and rear handoff
	# connect to enclosed industrial rooms.
	entry(Vector3(0, 0, GATEWAY.get(chunk_id, 0.0)), ConnectorDef.DOOR if chunk_id == &"railway_fork" else ConnectorDef.ROOFTOP)
	match chunk_id:
		&"railway_fork": _station()
		&"shop_street": _bend(false)
		&"pine_trail": _bend(true)
		&"walkup_block": _grounds(false)
		&"ranger_outpost": _grounds(true)

func _portal(p: Vector3, direction: Vector3, tint: StringName) -> void:
	var side := Vector3.UP.cross(direction)
	var base := p - direction * 0.62
	vbar(base + Vector3.UP * 3.8 - side * 1.65, base + Vector3.UP * 3.8 + side * 1.65, 0.16, tint)
	for s: float in [-1, 1]:
		var post := base + side * s * 1.7
		vbox(post, Vector3(0.20, 3.65, 0.20), &"steel")
		vbox(post + Vector3.UP * 0.36, Vector3(0.24, 0.58, 0.24), &"paint_yellow")
	for i in 3:
		var tip := base + Vector3.UP * 0.022 - direction * (1.1 + 1.22 * i)
		for s: float in [-1, 1]:
			if not bare:
				vbar(tip, tip - direction * 0.56 + side * s * 0.73, 0.15, &"paint_yellow", 0.018)
	anchor(base + Vector3.UP * 4.65)

func _barricade(x: float, z: float, tint: StringName) -> void:
	if bare:
		return
	var p := Vector3(x, 0, z)
	var size := Vector3(2.42, 1.03, 1.03)
	_cover_n += 1
	# One envelope, several looks: the same crate at every stop read as copy and paste.
	if chunk_id != &"railway_fork":
		if _is_woods and _cover_n % 3 != 0:
			cover_col(p, size)
			_log_stack(p, size)
			return
		if not _is_woods and _cover_n % 3 == 1:
			cover_col(p, size)
			for step: Vector3 in [Vector3(1.0, 0.0, 0.24), Vector3(0.62, 0.24, 0.4), Vector3(0.36, 0.64, 0.39)]:
				vbox(p + Vector3.UP * step.y, Vector3(size.x, step.z, step.x), &"concrete")
			vbox(p + Vector3.UP * 0.74, Vector3(1.7, 0.15, 0.385), tint)
			for s: float in [-0.7, 0.7]:
				vbox(p + Vector3(s, 0, 0), Vector3(0.34, 0.1, 1.03), &"trim")
			return
		if not _is_woods and _cover_n % 3 == 2:
			cover_col(p, size)
			ChunkDress.dumpster(self, p, size)
			return
	cover(p, size, &"concrete")
	vbox(p + Vector3.UP * 0.72, Vector3(2.46, 0.19, 1.07), tint)
	for s: float in [-1, 1]:
		vbox(p + Vector3.RIGHT * s * 0.91, Vector3(0.125, 1.05, 1.10), &"trim")

## Felled trunks between four stakes, at the same height as the concrete barriers.
func _log_stack(p: Vector3, size: Vector3) -> void:
	for row in 3:
		var n := 3 - row
		for i in n:
			var mid := p + Vector3(0.05 * sin(p.z + row * 2.0 + i), 0.178 + row * 0.295, (i - (n - 1) * 0.5) * 0.345)
			var reach := Vector3.RIGHT * (size.x * 0.5 - 0.03 * ((i + row) % 2))
			vpipe(mid - reach, mid + reach, 0.176, &"log", 9)
			vpipe(mid - reach * 1.012, mid + reach * 1.012, 0.139, &"wood", 9)
	for sx: float in [-0.78, 0.78]:
		for sz: float in [-1, 1]:
			vbox(p + Vector3(sx, 0, sz * 0.53), Vector3(0.09, 0.62, 0.07), &"wood")

func _station() -> void:
	set_bounds(-9, 9, -0.5, 15, -24, 0)
	floor_(-9, 9, -24, 0, 0, &"concrete_wet")
	wall_z(-0.25, -9, 9, 0, 6.5, [0.0], &"brick_dark")
	for s: float in [-1, 1]:
		var p := Vector3(s * 9, 0, -12)
		exit_(p, Vector3.RIGHT * s, ConnectorDef.ROOFTOP)
		# Open sky over the plaza and both thresholds. Short wing walls meet
		# the adjacent street and trail without exposing their loading seams.
		if s < 0:
			wall_x(-8.75, -8.0, -0.5, 0, 4.12, [], &"brick")
		else:
			colbox(Vector3(8.75, 0, -4.25), Vector3(0.5, 9.0, 7.5), true)
		# Two diverging stripes, each terminating at a physical branch.
		var tint := &"paint_white" if s < 0 else &"paint_yellow"
		var knee := Vector3(s * 4.3, 0.036, -12)
		vbar(Vector3(s * 0.4, 0.036, -3.2), knee, 0.2, tint, 0.012)
		vbar(knee, Vector3(s * 5.3, 0.036, -12), 0.2, tint, 0.012)
		for edge: float in [-1, 1]:
			vbar(Vector3(s * 5.6, 0.036, -12), Vector3(s * 4.8, 0.036, -12 + edge * 0.75), 0.2, tint, 0.012)
		slot(Vector3(5.5*s, 0, -8.7))
		slot(Vector3(5.6*s, 0, -17.9))
		light(Vector3(6*s, 5.6, -12), 10, 2.2, Color("aedaff") if s < 0 else Color("ffc085"))
	# Shop awnings and a roofline on the left. The right edge is a pine bank.
	for i in 2:
		var z := -2.37 - i*3.74
		var h := 12.4 - i*3.1
		box(Vector3(-8.34, 0, z), Vector3(1.22, h, 3.71), &"brick_dark" if i else &"brick", true)
		for y: float in [1.85, 5.05, 7.88]:
			ChunkDress.bay_window_cool(self, Vector3(-7.71, y, z), 3.09, 2.03, Vector3.RIGHT, i)
		vbox(Vector3(-7.61, 3.84, z), Vector3(0.35, 0.21, 3.63), &"panel_blue")
		vbox(Vector3(-7.69, h-0.36, z), Vector3(0.45,0.36,3.71), &"trim_light")
		anchor(Vector3(-7.53, h-0.44, z))
	var land := Forest.new(self)
	land.cliff(Vector3(9, 0, 0), Vector3(9, 0, -8), Vector3.LEFT, 3, 0.5, 0.62, 2)
	# The gate wall was one dark sheet: piers, a cornice and upper windows as on the town side.
	Street.facade(self, Vector3.FORWARD, -0.5, -7.7, 7.6, 6.5, -6.4, 2.6, 6, [Vector2(0, 2.0)], 0.0, [3.95])
	ChunkDress.windows(self, Vector3(-6.4, 0, -0.5), Vector3.RIGHT, 6, 2.6, [5.1], Vector3.FORWARD, 1.3, 1.2)
	ChunkDress.door_surround(self, 0, -0.5, -1.0, 0, DOOR_W, DOOR_H)
	for i in 4:
		var root := Vector3(7.25 - (i%2)*0.84, 0, -1.42-i*1.93)
		land.pine(root, 9.0 + ((i*7)%5), 1.86)
		land.ferns(root + Vector3.LEFT, 1.2)
		if i % 2 == 0:
			land.boulder(root + Vector3.LEFT*0.88, Vector3(1,1.3,1.1))
	# Broken asphalt gives way to a worn footpath between the two verges.
	for i in 9:
		_soft(land, Vector3(4.9 + i * 0.6, 0.011 + i * 0.0014, -11.9 + 0.2 * sin(i * 1.35)), 1.5, 1.5 + minf(i, 5) * 0.2, &"soil_soft")
	for i in 3:
		_verge(land, Vector3(6.6 + i * 0.9, 0, -9.0 + 0.15 * i), i, 0.6)
	land.finish()
	# The edge of the crossing lines up with the west carriageway.
	for i in 8:
		vbox(Vector3(-7.12,0.006,-9.41-i*0.71),Vector3(1.95,0.009,0.34),&"paint_white")
	for s: float in [-1,1]:
		ChunkDress.lane_x(self,-12+s*2.88,-8.99,-3.42,0.12)
	for i in 7:
		var z := -1.14-i*1.05
		vbox(Vector3(-6.19,0,z),Vector3(0.24,0.084,1.01),&"concrete")
		vbox(Vector3(-6.94,0,z),Vector3(1.22,0.06,1.01),&"concrete_dark")
	for z: float in [-2.37,-6.11]:
		_awning(-7.7,z,1)
		vbox(Vector3(-7.5,0.56,z),Vector3(0.41,0.12,3.3),&"trim_light")
		for side: float in [-1,1]:
			vbox(Vector3(-7.57,0,z+side*1.69),Vector3(0.21,6.52,0.14),&"trim")
	_street_light(-6.45,-7.51,1)
	anchor(Vector3(7.65, 6.8, -4.1))
	_warehouse()
	# Town on the west side, wooded ridges on the east side, as the two exits promise.
	skyline(-10, 26, &"split")

func _warehouse() -> void:
	# The signal box pushes out into the square, dividing the approach.
	# Side bays still give access to the rear stair and overwatch gallery.
	wall_z(-15, -8, 8, 0, 3.95, [-5.8, 5.8], &"panel_blue", 0.5, true, 3.5, 3.54)
	box(Vector3(0, 0, -12.6), Vector3(5.2, 3.73, 4.3), &"brick_dark", true)
	floor_(-2.95, 2.95, -14.75, -10.0, 3.95, &"steel_light", 0.22)
	vbox(Vector3(0, 0.34, -10.42), Vector3(5.24, 0.32, 0.12), &"concrete")
	for s: float in [-1, 1]:
		ChunkDress.bay_window_cool(self, Vector3(s * 2.6, 1.65, -12.6), 2.8, 1.6, Vector3.RIGHT * s, 0)
		vbox(Vector3(s * 2.53, 0, -10.4), Vector3(0.18, 3.73, 0.2), &"steel")
	anchor(Vector3(0, 3.96, -10.08))
	# Low enough to shoot down over it into the whole yard, high enough to duck behind.
	wall_z(-15, -3.55, 3.55, 3.95, 7.35, [0.0], &"panel_blue", 0.5, true, 3.6, 3.05)
	for side: float in [-1, 1]:
		box(Vector3(side * 5.775, 3.95, -15), Vector3(4.45, 0.75, 0.5), &"panel_blue", true)
		railing(Vector3(side * 2.85, 3.95, -14.6), Vector3(side * 2.85, 3.95, -10.1))
	railing(Vector3(-2.85, 3.95, -10.1), Vector3(2.85, 3.95, -10.1))
	box(Vector3(0, 7.35, -15), Vector3(16, 1.15, 0.5), &"panel_blue", true)
	for s: float in [-1, 1]:
		box(Vector3(7.8 * s, 4.7, -15), Vector3(0.4, 2.65, 0.5), &"panel_blue", true)
		for y: float in [4.7, 7.27]:
			vbox(Vector3(5.575 * s, y, -15), Vector3(4.05, 0.08, 0.62), &"trim")
		for x: float in [3.59, 7.56]:
			vbox(Vector3(x * s, 4.78, -15), Vector3(0.08, 2.49, 0.62), &"trim")
	wall_z(-23.75, -9, 9, 0, 8.5, [], &"brick_dark")
	floor_(-9, 9, -24, -14.2, 8.85, &"corrugated", 0.35)
	for s: float in [-1, 1]:
		wall_x(s*8.75,-23.5,-16.0,0,8.5,[],&"brick")
		box(Vector3(8.03*s,0,-15.63),Vector3(0.56,8.5,1.26),&"brick",true)
		box(Vector3(8.39*s,0,-16.18),Vector3(0.35,8.5,0.34),&"brick")
		var x := 3.0 * s
		vbox(Vector3(x,0,-14.53),Vector3(0.32,8.47,0.39),&"steel")
		vbox(Vector3(x,0.35,-14.53),Vector3(0.37,0.78,0.42),&"hazard")
		Fixtures.strip(self, Vector3(5.8*s,3.98,-14.6), 3.42,true,&"lamp_dim")
		anchor(Vector3(x,7.36,-14.25))
		var ledge := 7.8*s
		floor_(minf(ledge,4*s),maxf(ledge,4*s),-22.9,-18.14,3.95,&"steel_light",0.31)
	floor_(-7.8,7.8,-18.14,-15.25,3.95,&"steel_light",0.31)
	stairs(Vector3(-4,0,-20.56),Vector3(4,3.95,-20.56),2.72,&"steel")
	railing(Vector3(-3.87,3.95,-18.06),Vector3(3.87,3.95,-18.06))
	_barricade(2.94, -17.72, &"paint_yellow")
	hazard_scene(&"roller",Vector3(-6.47,0,-21.58))
	slot(Vector3(-6.13,0,-19.05))
	slot(Vector3(0,0,-17.25))
	slot(Vector3(0, 3.95, -12.9), &"elevated")
	ChunkDress.truss_span(self,-8.47,8.47,-20,8.12,0.65)
	Fixtures.strip(self, Vector3(0,7.33,-20),4.4,true,&"lamp_warm")
	light(Vector3(0,3.21,-17.44),9,2.3,Color("ffcc88"))
	light(Vector3(0,7.07,-20),10,2.52,Color("ffd4ad"))
	anchor(Vector3(0,7.12,-20.35))

func _build_extra_dynamic() -> void:
	if chunk_id != &"railway_fork":
		return
	for s: float in [-1.0, 1.0]:                      # signal box faces the approach
		var panel := Label3D.new()
		panel.text = "TOWN" if s < 0 else "WOODS"
		panel.font_size = 96
		panel.pixel_size = 0.0039
		panel.outline_size = 0
		panel.position = Vector3(s * 0.76, 2.45, -10.23)
		panel.modulate = Color("e6ebe0") if s < 0 else Color("e0ac4c")
		_dyn.add_child(panel)

func _bend(woods: bool) -> void:
	_is_woods = woods
	var side := -1.0 if woods else 1.0
	var run: float = GATEWAY[chunk_id]
	set_bounds(-12, 12, -0.5, 16, -34, run)
	var goal := Vector3(side*12, 0, -12)
	exit_(goal, Vector3.RIGHT * side, ConnectorDef.ROOFTOP)
	_perimeter(12, 34, woods, side, 0)
	_gateway(run, woods)
	if woods:
		_plant(12, 34)
		# A broken trestle. Cut under the deck or run up to the tree line.
		floor_(-7.3, 5.3, -29, -23, 3.3, &"wood")
		stairs(Vector3(3.5, 0, -15.5), Vector3(3.5, 3.3, -23), 2.6, &"wood")
		for x: float in [-6.9, 0, 4.9]:
			for z: float in [-28.55, -23.45]:
				pillar(Vector3(x, 0, z), 3, 0.46, &"wood")
			vbar(Vector3(x, 3, -28), Vector3(x, 1.3, -23.42), 0.27, &"wood")
		railing(Vector3(-7.2, 3.3, -28.9), Vector3(5.2, 3.3, -28.9))
		# Down again on the side of the way out: over the trestle one gets past the fight on the ground.
		stairs(Vector3(-5.9, 0, -15.5), Vector3(-5.9, 3.3, -23), 2.2, &"wood")
		for y: float in [0.0, 0.31, 0.62]:
			vcyl(Vector3(-3.0, 3.46 + y, -23.3), 0.15, 4.4, &"log", 8, Basis(Vector3.BACK, -PI * 0.5))
		_prop_cols[_cols.size()] = true
		colbox(Vector3(-0.8, 3.3, -23.3), Vector3(4.4, 0.93, 0.3))
		slot(Vector3(-3.2, 3.3, -26), &"elevated")
		# The spike frame hangs on a cast retaining block, clear of the broken rock behind it.
		box(Vector3(-4, 0, -33.0), Vector3(5.4, 3.6, 1.0), &"concrete_dark", true)
		vbox(Vector3(-4, 3.6, -33.0), Vector3(5.6, 0.16, 1.14), &"trim_light")
		hazard_scene(&"spikes", Vector3(-4, 1, -31.9))
	else:
		_storefront(12, 34)
		_bus_square()
		return
	_barricade(side*3.4, -8.3, &"paint_yellow")
	_barricade(7.0, -16.7, &"paint_white")
	_barricade(side*3, -20.4, &"paint_white")
	for p in [Vector3(-side*6,0,-6), Vector3(side*4,0,-14), Vector3(0,0,-19),
			Vector3(-side*6,0,-21), Vector3(side*5,0,-25)]:
		slot(p)
	barrel(Vector3(-side*5, 0, -18.25))
	alt("trestle")

## A high waiting platform faces the bus across the square. Its stairs leave
## the bend clear, and the back of the stop is open for a ground-level flank.
func _bus_square() -> void:
	floor_(2.4, 8.3, -29.8, -20.6, 3.6, &"panel_blue", 0.32)
	stairs(Vector3(-5.4, 0, -27.8), Vector3(2.4, 3.6, -27.8), 2.6, &"steel_light")
	for x: float in [2.7, 8.0]:
		for z: float in [-29.5, -20.9]:
			pillar(Vector3(x, 0, z), 3.28, 0.44, &"trim")
	railing(Vector3(2.5, 3.6, -29.7), Vector3(8.2, 3.6, -29.7))
	railing(Vector3(8.2, 3.6, -29.7), Vector3(8.2, 3.6, -20.7))
	Fixtures.strip(self, Vector3(5.3, 3.24, -23.2), 4, true, &"lamp_dim")
	anchor(Vector3(5.2, 3.64, -20.56))
	hazard_scene(&"electric", Vector3(-3.6, 0, -32.95))
	slot(Vector3(5.1, 3.6, -23), &"elevated")
	for p: Vector3 in [Vector3(-4.3, 0, -9.5), Vector3(6, 0, -16.3), Vector3(-3.4, 0, -20),
			Vector3(0, 0, -24), Vector3(5, 0, -27)]:
		slot(p)
	barrel(Vector3(-3.9, 0, -15.5))
	alt("stop")
	# The white lines continue the gateway paint through a quarter turn.
	for radius: float in [7.6, 10.4]:
		var last := Vector3(9.0 - radius, 0.022, -0.4)
		vbar(last, Vector3(last.x, 0.022, -3), 0.12, &"paint_white", 0.01)
		last.z = -3
		for i in range(1, 9):
			var angle := PI * i / 16.0
			var point := Vector3(9 - radius * cos(angle), 0.022, -3 - radius * sin(angle))
			vbar(last, point, 0.12, &"paint_white", 0.01)
			last = point

## Way in between two building ends or two rock shoulders, as wide as the opening itself.
func _gateway(run: float, woods: bool) -> void:
	floor_(-12, 12, 0, run, 0, &"earth_dark" if woods else &"asphalt")
	if woods:
		var land := Forest.new(self)
		for s: float in [-1, 1]:
			box(Vector3(8 * s, 0, run * 0.5), Vector3(8, 5.6, run), &"rock", true)
			vbox(Vector3(8 * s, 5.6, run * 0.5), Vector3(8, 0.14, run), &"moss_dark")
			land.cliff(Vector3(4 * s, 0, run), Vector3(4 * s, 0, 0), Vector3.LEFT * s, 2, 0.32, 0.4, 3)
			land.pine(Vector3(6.6 * s, 5.6, run * 0.5), 8.2 + s, 1.7)
			land.ferns(Vector3(5.2 * s, 5.7, run * 0.35), 1.0)
			_verge(land, Vector3(3.1 * s, 0, run * 0.5), 4 + int(s), 0.6)
		_paths(land, [Vector3(0, 0, run - 1.4), Vector3(0, 0, 0)], 1.5)
		land.finish()
		return
	for s: float in [-1, 1]:
		box(Vector3(8 * s, 0, run * 0.5), Vector3(8, 10, run), &"brick_dark", true)
		Street.facade(self, Vector3.LEFT * s, 4 * s, 0, run, 10, -1.0, 3.0, 2, [], 0.0, [3.95, 6.9])
		ChunkDress.windows(self, Vector3(4 * s, 0, run * 0.5), Vector3.BACK, 1, 1.0, [2.3, 5.45, 8.3], Vector3.LEFT * s, 1.35, 1.6)
		vbox(Vector3(3.4 * s, 0, run * 0.5), Vector3(1.2, 0.054, run), &"concrete_dark")
		ChunkDress.lane(self, s * 1.4, -0.4, run - 0.4, 0.085, 0, &"paint_white")
	ChunkDress.stain(self, -1.1, run * 0.5, 2.2, 2.6)

func _grounds(woods: bool) -> void:
	_is_woods = woods
	var x := EXIT_WOODS if woods else EXIT_TOWN
	set_bounds(-23.5 if woods else -28, 21 if woods else 28, -0.5, 16, -42, 0)
	exit_(Vector3(x, 0, -42))
	_perimeter(21, 42, woods, 0, x)
	if not woods:
		_portal(Vector3(x,0,-42), Vector3.FORWARD, &"lamp_green")
	if woods:
		_plant(21, 42)
		hazard_scene(&"roller", Vector3(9, 0, -39.6))
	else:
		_storefront(21, 42)
		hazard_scene(&"live_wire", Vector3(-10, 0, -40.5))
	_house(woods)
	_facade(woods)
	if woods:
		_barricade(-8.1, -9, &"paint_white")
		_barricade(7.1, -11.8, &"paint_yellow")
		_barricade(11.9, -24, &"paint_white")
		_barricade(-11.5, -27, &"paint_yellow")
		_barricade(2, -33, &"paint_yellow")
		for p in [Vector3(-11,0,-8),Vector3(10,0,-14),Vector3(13.9,0,-21),Vector3(-12.4,0,-23),
				Vector3(0,0,-20),Vector3(-3.4,0,-34),Vector3(4,4,-21)]:
			slot(p, &"elevated" if p.y > 0 else &"ground")
		barrel(Vector3(-9, 0, -31))
		barrel(Vector3(14, 0, -16))
	else:
		_arcade()
	alt("loft")
	alt("side_window")

## The raised arcade runs out from the balcony. The marked passage cuts
## through the lobby and under the arcade to the eastern return street.
func _arcade() -> void:
	floor_(6, 12, -22.9, -12.2, 4, &"steel_light", 0.26)
	stairs(Vector3(10.5, 0, -4.2), Vector3(10.5, 4, -12.2), 2.6, &"steel_light")
	for z: float in [-12.55, -22.55]:
		pillar(Vector3(11.65, 0, z), 3.74, 0.46, &"trim")
		vbox(Vector3(9, 3.48, z), Vector3(6, 0.28, 0.45), &"trim")
	railing(Vector3(11.9, 4, -12.3), Vector3(11.9, 4, -22.8))
	railing(Vector3(6.2, 4, -22.8), Vector3(11.9, 4, -22.8))
	anchor(Vector3(11.8, 4.0, -12.21))
	Fixtures.strip(self, Vector3(9, 3.7, -19.2), 3.4, true, &"lamp_warm")
	for p: Vector3 in [Vector3(-8, 0, -8), Vector3(14, 0, -14), Vector3(9, 0, -24),
			Vector3(-9, 0, -22), Vector3(0, 0, -24), Vector3(-4, 0, -34)]:
		slot(p)
	slot(Vector3(9, 4, -17), &"elevated")
	barrel(Vector3(-8, 0, -33))
	barrel(Vector3(7.8, 0, -26))
	alt("arcade")

func _perimeter(w: float, depth: float, woods: bool, side: float, goal_x: float) -> void:
	var mat := &"brick_dark"
	var h := 10.0
	floor_(-w, w, -depth, 0, 0, &"earth_dark" if woods else &"asphalt")
	if woods:
		_rock_rim(w, depth, side, goal_x)
		skyline(-10, w + 5, &"hills")
		_sky["grove"] = true
		light(Vector3(1, 5.9, -7.5), 14, 2.1, Color("c2dfe5"))
		light(Vector3(goal_x, 5, -depth+7), 12, 2.5, Color("ffcc99"))
		return
	wall_z(-0.25, -w, -4, 0, h, [], mat)
	wall_z(-0.25, 4, w, 0, h, [], mat)
	# Most of the far side is open: the street runs on. Houses only stand where a doorway or a trap needs a wall.
	var gap := Vector2(4.5, 12.0) if side else Vector2(-3.2, 23.6)
	wall_z(-depth+0.25, -w, gap.x - gap.y * 0.5, 0, h, [], mat)
	wall_z(-depth+0.25, gap.x + gap.y * 0.5, w, 0, h, [] if side else [goal_x], mat)
	_roadworks(gap, -depth + 0.25)
	_vistas.append(Vector3(gap.x, gap.y, -1.0))
	for s: float in [-1, 1]:
		if w > 15:
			_shops(s, w, depth, h)
		elif s == side:
			wall_x(s*(w-0.25), -depth+0.5, -16, 0, h, [], mat)
			wall_x(s*(w-0.25), -8, -0.5, 0, h, [], mat)
		else:
			wall_x(s*(w-0.25), -depth+0.5, -0.5, 0, h, [], mat)
		for z: float in [-7, -21, -depth+3.1]:
			anchor(Vector3(s*(w-0.61), h-0.53, z))
	light(Vector3(1, 5.9, -7.5), 14, 2.1, Color("c2dfe5"))
	light(Vector3(goal_x, 5, -depth+7), 12, 2.5, Color("ffcc99"))
	# Town blocks stand right behind the wall line, on all four sides.
	skyline(-10, w + 12)
	_town_walls(w, depth, h, side, goal_x)

## Rock faces instead of flat boards. The backing boxes keep the old collision line, the rock keeps players off it.
func _rock_rim(w: float, depth: float, side: float, goal_x: float) -> void:
	# Rock frames the gates and stands in broken outcrops along the clearing. Between them only a knee-high bank, and the
	# forest carries on behind it.
	const TOP := 6.4
	const BANK := 1.15
	var land := Forest.new(self)
	for s: float in [-1, 1]:
		colbox(Vector3(s * (w + 4) * 0.5, 0, -0.25), Vector3(w - 4, TOP, 0.5), true)
		land.cliff(Vector3(s * 4, 0, 0), Vector3(s * w, 0, 0), Vector3.FORWARD, 3 if w < 15 else 6, 0.7, 0.42, 1)
		var x := s * (w - 0.25)
		if s == side:
			colbox(Vector3(x, 0, -4.25), Vector3(0.5, TOP, 7.5), true)
			_broken_rim(land, Vector3(s * w, 0, -16), Vector3(s * w, 0, -depth), Vector3.LEFT * s, 0)
			land.cliff(Vector3(s * w, 0, 0), Vector3(s * w, 0, -8), Vector3.LEFT * s, 3, 0.7, 0.45, 2)
		else:
			_broken_rim(land, Vector3(s * w, 0, 0), Vector3(s * w, 0, -depth), Vector3.LEFT * s, 0 if s < 0 else 1)
		# Swing points sit on real trunks.
		for i: int in [2, 6]:
			if w > 15 or s > 0 or i != 2:
				anchor(Vector3(s * (w - 2.9 - 0.6 * (i % 3)), 6.2, -2.0 - i * 3.5))
	var rear := -depth + 0.25
	if side:
		colbox(Vector3(0, 0, rear), Vector3(2 * w, BANK, 0.5))
		land.cliff(Vector3(-w, 0, -depth), Vector3(w, 0, -depth), Vector3.BACK, 8, 0.55, 0.085)
	else:
		# The way out leads into the same tunnel head as every other gate in the woods.
		var l := goal_x - 3.4
		var r := goal_x + 3.4
		colbox(Vector3((l - w) * 0.5, 0, rear), Vector3(w + l, TOP, 0.5), true)
		colbox(Vector3((r + w) * 0.5, 0, rear), Vector3(w - r, BANK, 0.5))
		Head.build(self, land, goal_x, -depth, 1.0, 0.0, Vector3(6.8, 8.4, 6.4), Head.GREY)
		land.cliff(Vector3(-w, 0, -depth), Vector3(l, 0, -depth), Vector3.BACK, 3, 0.5, 0.45, 2)
		land.cliff(Vector3(r, 0, -depth), Vector3(w, 0, -depth), Vector3.BACK, 11, 0.5, 0.085, 1)
	land.finish()

## Outcrops and gaps in turn. The boxes behind follow the visible height, so a gap is open for shots as well.
func _broken_rim(land: Forest, a: Vector3, b: Vector3, inward: Vector3, phase: int) -> void:
	var along := (b - a).normalized()
	var length := a.distance_to(b)
	var parts := maxi(2, roundi(length / 8.5))
	for i in parts:
		var from := a + along * (length * i / parts)
		var to := a + along * (length * (i + 1) / parts)
		var tall := (i + phase) % 2 == 0
		var mid := (from + to) * 0.5 + inward * 0.25
		colbox(mid, inward.abs() * 0.5 + along.abs() * from.distance_to(to) + Vector3.UP * (5.6 if tall else 1.15), tall)
		land.cliff(from, to, inward, 3, 1.0 if tall else 0.85, 0.40 if tall else 0.085, 3 if tall else 0)
		if tall:                                       # a block at each end: seen from the side the rock was a thin upright slab
			for end: Vector3 in [from + along * 1.3, to - along * 1.3]:
				land.boulder(end + inward * 0.3, Vector3(2.0, 6.1 + 0.3 * (i % 3), 1.9))

## Windows, piers and cornices on the bare end walls, with a stepped roofline above them.
func _town_walls(w: float, depth: float, h: float, side: float, goal_x: float) -> void:
	for s: float in [-1, 1]:
		_town_face(Vector3.FORWARD, -0.5, minf(4 * s, w * s), maxf(4 * s, w * s), h, [])
	var gap := Vector2(4.5, 12.0) if side else Vector2(-3.2, 23.6)
	_town_face(Vector3.BACK, -depth + 0.5, -w, gap.x - gap.y * 0.5, h, [])
	_town_face(Vector3.BACK, -depth + 0.5, gap.x + gap.y * 0.5, w, h, [] if side else [Vector2(goal_x, 2.1)])

## Loose line of barriers and cones where the road continues. Low enough to see, shoot and climb over.
func _roadworks(gap: Vector2, z: float) -> void:
	var n := int(gap.y / 3.4)
	for i in n:
		var p := Vector3(gap.x - gap.y * 0.5 + (i + 0.5) * gap.y / n, 0, z + 0.25 + 0.5 * (i % 2))
		var size := Vector3(2.3, 0.86, 0.62)
		colbox(p, size)
		for step: Vector3 in [Vector3(0.62, 0.0, 0.2), Vector3(0.4, 0.2, 0.34), Vector3(0.24, 0.54, 0.32)]:
			vbox(p + Vector3.UP * step.y, Vector3(size.x, step.z, step.x), &"concrete")
		if i % 2:
			vbox(p + Vector3.UP * 0.62, Vector3(0.9, 0.12, 0.255), &"paint_yellow")
		var cone := p + Vector3(1.5, 0, 0.9)
		vbox(cone, Vector3(0.33, 0.045, 0.33), &"trim")
		vcyl(cone + Vector3.UP * 0.04, 0.13, 0.5, &"paint_red", 8, Basis.IDENTITY, 0.03)

func _town_face(n: Vector3, face: float, lo: float, hi: float, h: float, gaps: Array) -> void:
	lo += 0.5 if lo < -10 else 0.0
	hi -= 0.5 if hi > 10 else 0.0
	var count := maxi(2, roundi((hi - lo) / 2.7))
	var pitch := (hi - lo) / count
	var skip := []
	for i in count:
		for g: Vector2 in gaps:
			if absf(lo + pitch * (i + 0.5) - g.x) < g.y + 0.5:
				skip.append(i)
	var along := Vector3.RIGHT
	Street.facade(self, n, face, lo, hi, h, lo + pitch * 0.5, pitch, count, gaps, 0.0, [3.95, 6.9])
	ChunkDress.windows(self, Vector3(lo + pitch * 0.5, 0, face), along, count, pitch, [5.45, 8.3], n, 1.35, 1.6)
	ChunkDress.windows(self, Vector3(lo + pitch * 0.5, 0, face), along, count, pitch, [2.3], n, 1.55, 1.9, skip)
	var tiers := maxi(1, int((hi - lo) / 9.0))
	for i in tiers:
		var width := (hi - lo) / tiers
		var rise := 1.5 + 1.3 * ((i * 2 + int(absf(lo))) % 3)
		var x := lo + width * (i + 0.5)
		box(Vector3(x, h, face - n.z * 0.25), Vector3(width * 0.72, rise, 0.5), &"brick" if i % 2 else &"brick_dark")
		vbox(Vector3(x, h + rise, face - n.z * 0.25), Vector3(width * 0.76, 0.16, 0.72), &"concrete")

## Worn paths carry the route across the clearing. The floor around them is darker soil.
func _paths(land: Forest, points: Array, width: float) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var n := maxi(2, ceili(a.distance_to(b) / (width * 0.62)))
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n) + Vector3.UP * (0.012 + 0.0006 * (k % 5))
			_soft(land, p, width * land.rng.randf_range(1.5, 2.0), width * land.rng.randf_range(1.25, 1.7), &"soil_soft")

## Ground cover that fades out instead of ending in a cut edge.
func _soft(land: Forest, p: Vector3, rx: float, rz: float, mat: StringName) -> void:
	var turn := Basis(Vector3.UP, land.rng.randf() * TAU)
	ChunkDress._mask_quad(self, p, turn.x * rx, turn.z * rz, mat)

func _plant(w: float, depth: float) -> void:
	var land := Forest.new(self)
	for s: float in [-1, 1]:
		var count := int(depth/3.5)
		for i in count:
			var z := -2.0 - i*3.5
			if w < 15 and s < 0 and absf(z+12) < 5.2:
				continue
			if w > 15 and s < 0 and z < -36:
				continue
			var root := Vector3(s*(w-2.5-0.6*(i%3)), 0, z)
			land.pine(root, 9.4 + (i*7%5), 1.8+i%3*0.2)
			land.ferns(root - Vector3.RIGHT*s*0.86, 1.3)
			# Not beside the barrier on the right: the boulder would stand on the cover spot behind it.
			if i % 2 == 0 and not (w < 15 and s > 0 and i == 4):
				land.boulder(root - Vector3.RIGHT*s*0.9, Vector3(1.23,1.48,1.6))
		for i in 5:
			var p := Vector3(s*(w-4-i%3), 0.014+i*0.002, -3.4-i*6.4)
			_soft(land, p + Vector3.UP * 0.008, 3.0, 4.0, &"moss_soft")
			land.ferns(p, 0.86)
	# Serrated skyline, with the doorway and its approach kept clear.
	for i in 7:
		var x := -w+2+i*(w-2)/3
		if depth > 40 and absf(x-EXIT_WOODS) < 3.3:
			continue
		if depth < 40 and x > -7.5 and x < -0.5:
			continue
		land.pine(Vector3(x, 0, -depth+2.1), 10.4+i%4, 2.1)
	# Offset understory, gravel and scattered young firs break up the bare plane.
	for s: float in [-1,1]:
		for i in 11:
			var z := -1.52 - i*(depth-3.1)/11
			if w < 15 and s < 0 and absf(z+12) < 4.25:
				continue
			var x := s*(w-2.85 - 1.74*sin(i*1.9+s))
			_verge(land,Vector3(x,0,z),i,0.78)
		for j in 3:
			var z := -1.6 - j*3.6
			var x := (3.3+0.5*sin(j*0.88))*s
			_verge(land,Vector3(x,0,z),j,0.42)
	if w < 15:
		_paths(land, [Vector3(0, 0, -0.4), Vector3(-0.6, 0, -6.5), Vector3(-4.5, 0, -11), Vector3(-11.8, 0, -12)], 1.5)
		_paths(land, [Vector3(-1.2, 0, -8), Vector3(0.4, 0, -14), Vector3(-1.6, 0, -21.5), Vector3(-1, 0, -30.4)], 1.0)
	else:
		_paths(land, [Vector3(0, 0, -0.4), Vector3(0.3, 0, -7), Vector3(0, 0, -14.4)], 1.5)
		_paths(land, [Vector3(0, 0, -28.4), Vector3(-1.5, 0, -33), Vector3(-10.5, 0, -37.5), Vector3(EXIT_WOODS, 0, -41.4)], 1.4)
		_paths(land, [Vector3(1, 0, -7.4), Vector3(9.5, 0, -14), Vector3(10.4, 0, -27), Vector3(-0.6, 0, -32.6)], 1.0)
		_paths(land, [Vector3(-1, 0, -7.6), Vector3(-9.8, 0, -15), Vector3(-10.2, 0, -28), Vector3(-8.4, 0, -37)], 0.9)
	land.finish()

func _storefront(w: float, depth: float) -> void:
	for s: float in [-1, 1]:
		var face := s*(w-0.5)
		for i in int(depth/6):
			var z := -3.6-6*i
			if w < 15 and s > 0 and absf(z+12) < 4:
				continue
			# The last pavement on the right feeds the return door. Keep its
			# approach level and the overhead clearance free for a jump.
			var approach := w > 15 and s > 0 and z < -depth + 4
			if not approach:
				_awning(face,z,-s)
			vbox(Vector3(face-s*1.48,0,z),Vector3(2.84,0.054,5.92),&"concrete_dark")
			for edge: float in [-1,1]:
				vbox(Vector3(face-s*2.92,0,z+1.47*edge),Vector3(0.27,0.054 if approach else 0.096,2.91),&"concrete")
			if i % 3 == 0:
				_street_light(face-s*0.58,z+2.17,-s)
			for j in (0 if w > 15 else 4):
				vbox(Vector3(face-s*0.1,0.18+j*0.23,z),Vector3(0.22,0.16,4.76),&"trim")
			var height := 10.4 + (i*3+int(s)+1)%5
			box(Vector3(face, 10, z), Vector3(0.78, height-10, 5.82), &"brick")
			for y: float in ([6.4, height-1.6] if w > 15 else [2.4, 6.4, height-1.6]):
				ChunkDress.bay_window_cool(self, Vector3(face-s*(0.385 if y > 10 else -0.005), y, z), 4.4, 1.86, Vector3.LEFT*s, i)
			vbox(Vector3(face-s*0.72, 3.8, z), Vector3(1.55, 0.28, 4.96), &"panel_green" if i%2 else &"paint_red")
			vbox(Vector3(face-s*0.36, 0, z+2.55), Vector3(0.65, 6.35, 0.22), &"trim")
	_road_wear(w, depth)

## The ground floors behind the awnings are real rooms: a door and a breakable window per bay, connected inside, so each row
## is a second way along the street.
func _shops(s: float, w: float, depth: float, h: float) -> void:
	var front := s * (w - 0.25)
	var back := s * (w + 6.75)
	var lo := minf(s * w, s * (w + 7.0))
	var hi := maxf(s * w, s * (w + 7.0))
	floor_(lo, hi, -depth, 0, 0, &"concrete")
	floor_(lo, hi, -depth, 0, 4.0, &"concrete_dark", 0.3)
	floor_(lo, hi, -depth, 0, h, &"roof_gravel", 0.3)
	wall_x(back, -depth + 0.5, -0.5, 0, h - 0.3, [], &"brick_dark")
	for z: float in [-0.25, -depth + 0.25]:
		wall_z(z, lo, hi, 0, h - 0.3, [], &"brick_dark")
	box(Vector3(front, 3.7, -depth * 0.5), Vector3(0.5, h - 3.7, depth - 1.0), &"brick_dark", true)
	for i in int(depth / 6):
		var z := -3.6 - 6 * i
		var near := minf(z + 3.0, -0.5)
		var far := maxf(z - 3.0, -depth + 0.5)
		for span: Vector2 in [Vector2(z + 2.2, near), Vector2(z - 0.4, z), Vector2(far, z - 2.6)]:
			if span.y - span.x > 0.05:
				box(Vector3(front, 0, (span.x + span.y) * 0.5), Vector3(0.5, 3.7, span.y - span.x), &"brick_dark")
		box(Vector3(front, 2.9, z - 1.5), Vector3(0.5, 0.8, 2.2), &"brick_dark")
		box(Vector3(front, 0, z + 1.1), Vector3(0.5, 0.8, 2.2), &"brick_dark")
		box(Vector3(front, 2.9, z + 1.1), Vector3(0.5, 0.8, 2.2), &"brick_dark")
		glass(Vector3(front, 1.85, z + 1.1), Vector3(0.1, 2.1, 2.2))
		for edge: float in [-2.6, -0.4]:
			vbox(Vector3(front - s * 0.02, 0, z + edge), Vector3(0.56, 2.9, 0.12), &"trim")
		if i % 2 == 0:
			cover_col(Vector3(s * (w + 5.35), 0, z + 0.9), Vector3(0.8, 1.05, 2.6))
			ChunkDress.bevel_box(self, Vector3(s * (w + 5.35), 0.48, z + 0.9), Vector3(0.74, 0.96, 2.5), &"panel_green" if s < 0 else &"panel_blue", 0.03)
			ChunkDress.bevel_box(self, Vector3(s * (w + 5.35), 1.0, z + 0.9), Vector3(0.84, 0.1, 2.64), &"wood", 0.02)
			Fixtures.strip(self, Vector3(s * (w + 3.4), 3.66, z), 2.4, false, &"lamp_warm" if i % 4 == 0 else &"lamp_cool")
			light(Vector3(s * (w + 3.4), 3.2, z), 8.0, 2.0, Color("ffd8a1") if i % 4 == 0 else Color("b9d5ff"))
		else:
			prop_cover(Vector3(s * (w + 5.7), 0, z + 0.6), &"pallet_boxes", Vector3(1.3, 1.1, 1.3))
			wall_z(z - 3.0 if i < 5 else z - 2.4, lo + 0.5, hi - 0.5, 0, 3.7, [s * (w + 3.4)], &"panel_sand", 0.2, false, 2.2, 2.7)
	for run: Vector2 in [Vector2(-depth + 0.5, -0.5)]:
		Fixtures.wall(self, false, back - s * 0.25, -s, run.x, run.y, 0, 3.7, &"panel_green" if s < 0 else &"panel_blue", 1.2, 6.0, [], &"trim", false)
	slot(Vector3(s * (w + 1.8), 0, -20.4), &"flank")
	slot(Vector3(s * (w + 2.0), 0, -33.0), &"flank")
	alt("shops")

## Drains, repairs, puddles and bay lines: the carriageway was one empty plane.
func _road_wear(w: float, depth: float) -> void:
	for s: float in [-1, 1]:
		for i in int(depth / 9.0):
			var z := -5.0 - i * 9.0 - s * 1.7
			if w < 15 and s > 0 and absf(z + 12) < 4.6:
				continue
			ChunkDress.trench_drain(self, Vector3(s * (w - 3.75), 0.03, z), 1.5, 0.3, PI * 0.5)
			ChunkDress.stain(self, s * (w * 0.32 + (i % 2)), z - 2.4, 2.6, 3.4, 0.0, i % 2 == 0)
	for i in 3:
		var p := Vector3(1.6 - i * 1.9 if w < 15 else 8.6 + i * 0.7, 0, -5.5 - i * (depth - 12.0) / 3.0)
		vcyl(p, 0.43, 0.012, &"steel", 18)
		vcyl(p, 0.36, 0.018, &"trim", 18)
		ChunkDress.stain(self, p.x, p.z, 2.0, 2.0)
	if w > 15:
		# One continuous route through the lobby. Paint clears its raised tile.
		_centre_line([Vector3(0, 0, -1.6), Vector3(0, 0, -16), Vector3(2, 0, -19.2),
				Vector3(12.5, 0, -19.2), Vector3(15, 0, -22), Vector3(15, 0, -32), Vector3(EXIT_TOWN, 0, -37)])
	# Zebra at the junction. It points at the way out.
	if w < 15:
		for i in 6:
			vbox(Vector3(9.4 - i * 0.02, 0.005, -14.6 + i * 1.04), Vector3(2.6, 0.01, 0.5), &"paint_white")
	else:
		for i in 6:
			vbox(Vector3(EXIT_TOWN - 1.3 + i * 0.52, 0.005, -depth + 3.6), Vector3(0.27, 0.01, 2.4), &"paint_white")

## Dashes down the middle of the carriageway, bending with it: the street itself shows where it goes.
func _centre_line(points: Array) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var n := maxi(1, roundi(a.distance_to(b) / 2.4))
		for j in n:
			vbar(a.lerp(b, (j + 0.2) / n) + Vector3.UP * 0.034, a.lerp(b, (j + 0.75) / n) + Vector3.UP * 0.034, 0.22, &"paint_yellow", 0.008)

func _house(woods: bool) -> void:
	var panel := &"wood" if woods else &"brick"
	var roof := &"panel_green" if woods else &"panel_blue"
	# Both doors line up with open parkland. Stairs rise through a real cutout.
	for z: float in [-15, -28]:
		wall_z(z, -6, 6, 0, 4, [0.0], panel)
		wall_z(z, -6, 6, 4, 7.5, [-3.3, 3.3], panel, 0.5, true, 3.4, 2.8)
	for s: float in [-1, 1]:
		# On the stair side the ground window sits clear of the flight, so you can come in and out through it.
		if not woods and s > 0:
			wall_x(5.75, -27.75, -15.25, 0, 4, [-19.2], panel, 0.5, true, 5.0, 3.55)
		else:
			window_x(s*5.75,-27.75,-15.25,0,4,-21.5 if s > 0 else -17.1,4.2 if s > 0 else 2.7,0.65,3.55,panel)
		window_x(s*5.75,-27.75,-15.25,4,7.5,-21.5,5.3,0.55,3.2,panel)
		vbox(Vector3(s*5.78,3.68,-21.5), Vector3(0.68,0.28,12.6), &"trim")
	# Neutral ceiling, floor and a painted dado: inside, walls, ceiling and light were all one orange.
	var deck := &"concrete_dark" if woods else &"concrete"
	floor_(-5.5,-1.7,-18.3,-15.25,4,deck,0.3)
	floor_(-5.5,-1.7,-27.75,-26.3,4,deck,0.3)
	floor_(-1.7,5.5,-27.75,-15.25,4,deck,0.3)
	vbox(Vector3(0,0,-21.5),Vector3(11,0.024,12.5),deck)
	var dado := &"panel_green" if woods else &"panel_blue"
	for story: float in [0.0, 4.0]:
		for z: float in [-15.25,-27.75]:
			var into := -1.0 if z > -20 else 1.0
			if story == 0.0:
				Fixtures.wall(self,true,z,into,-5.5,5.5,0,3.7,dado,1.3,5.5,[Vector2(0,3.1)],&"trim",false)
			else:
				Fixtures.wall(self,true,z,into,-1.5,1.5,4,7.5,dado,1.0,3.0,[],&"trim",false)
		for s: float in [-1,1]:
			for span: Vector2 in [Vector2(-27.75,-24.4),Vector2(-18.6,-15.25)]:
				if not woods and s > 0 and story == 0.0 and span.x > -20:
					continue
				Fixtures.wall(self,false,s*5.5,-s,span.x,span.y,story,story+(3.7 if story == 0.0 else 3.5),dado,1.3 if story == 0.0 else 1.0,3.3,[],&"trim",false)
	stairs(Vector3(-3.6,0,-26.3),Vector3(-3.6,4,-18.3),2.65,&"steel_light")
	railing(Vector3(-1.68,4,-25.9),Vector3(-1.68,4,-18.65))
	floor_(-6.55,6.55,-28.8,-14.2,7.92,roof,0.42)
	if woods:
		for s: float in [-1, 1]:
			ramp(Vector3(s*6.45,7.96,-21.5), Vector3(0,10.6,-21.5), 14.45, roof, 0.28)
		box(Vector3(3.7,7.9,-25.65), Vector3(1.2,3.15,1.1), &"brick")
	else:
		floor_(-6,6,-14.75,-12.2,4,&"steel_light",0.26)
		railing(Vector3(-5.9,4,-12.25),Vector3(2.4,4,-12.25))
		anchor(Vector3(4.25,4,-12.26))
	# Way down behind the house: upstairs is a way through, not only a room.
	# Clear of the beam and the corner post of the facade (z -28.5), which stood in the edge of the flight.
	floor_(1.6, 5.1, -30.35, -28.25, 4, deck, 0.24)
	stairs(Vector3(12.1, 0, -29.45), Vector3(5.1, 4, -29.45), 1.8, &"wood" if woods else &"steel_light")
	railing(Vector3(1.65, 4, -30.3), Vector3(4.8, 4, -30.3))
	railing(Vector3(1.65, 4, -28.3), Vector3(1.65, 4, -30.3))
	for x: float in [1.8, 4.9]:
		box(Vector3(x, 0, -30.15), Vector3(0.2, 3.76, 0.2), &"wood" if woods else &"steel")
	# The other opening leads out on a balcony of the same depth, its rail is no longer in the doorway.
	floor_(-5.1, -1.5, -30.35, -28.25, 4, deck, 0.24)
	for x: float in [-5.05, -1.55]:
		railing(Vector3(x, 4, -28.6), Vector3(x, 4, -30.3))
		box(Vector3(x + (0.15 if x < -3.0 else -0.15), 0, -30.15), Vector3(0.2, 3.76, 0.2), &"wood" if woods else &"steel")
	railing(Vector3(-5.05, 4, -30.3), Vector3(-1.55, 4, -30.3))
	_barricade(3.1,-24.3,&"paint_white")
	for y: float in [3.63, 7.43]:
		Fixtures.strip(self,Vector3(0,y,-20),2.4,true,&"lamp_warm")
		light(Vector3(0,y-0.34,-20),8,2,Color("ffce93"))
	anchor(Vector3(0,7.48,-14.38))
	anchor(Vector3(0,7.48,-28.62))

# Scenery uses the room's batched surfaces. None of the strips, pebbles or
# foliage carve the navmesh or move the walkable contact planes.
func _verge(land: Forest, p: Vector3, index: int, scale_: float) -> void:
	var r := scale_ * (0.57+0.32*cos(index*3.71))
	_soft(land,p+Vector3.UP*(0.024+index*0.0007),r*2.9,r*2.4,&"moss_soft")
	land.ferns(p, r)
	for j in 3:
		var a := p + Vector3(cos(index+j*2.8),0,sin(index+j*2.8))*r
		var width := 0.06+0.09*absf(sin(index*2.41+j))
		vcyl(a,width,width*0.71,&"rock" if j else &"earth_dark",5,Basis.IDENTITY,width*0.5)

func _awning(x: float, z: float, d: float) -> void:
	for i in 9:
		var a := Vector3(x-d*0.02,3.67,z+0.38*(i-4))
		var b := Vector3(x+d*1.71,2.97,a.z)
		var fabric := &"panel_green" if i%2 else &"panel_sand"
		vbar(a,b,0.378,fabric,0.075)
		vbox(b-Vector3.UP*0.17,Vector3(0.062,0.2,0.377),fabric)
	for s: float in [-1,1]:
		var a := Vector3(x-d*0.02,2.18,z+s*1.67)
		vbar(a,Vector3(x+d*1.64,3.02,a.z),0.07,&"trim")

func _street_light(x: float, z: float, d: float) -> void:
	var foot := Vector3(x,0,z)
	vcyl(foot,0.19,0.58,&"steel",8)
	vcyl(foot,0.083,4.56,&"trim",8)
	vbar(foot+Vector3.UP*4.15,foot+Vector3(d*1.51,4.69,0),0.098,&"steel")
	vbox(foot+Vector3(d*1.8,4.6,0),Vector3(0.82,0.17,0.42),&"trim")
	vbox(foot+Vector3(d*1.8,4.54,0),Vector3(0.69,0.064,0.35),&"lamp_warm")

func _facade(woods: bool) -> void:
	var beam := &"earth_dark" if woods else &"trim"
	for s: float in [-1,1]:
		for z: float in [-14.68,-28.32]:
			for x: float in [1.6,5.74]:
				vbox(Vector3(x*s,0,z),Vector3(0.31,7.53,0.32),beam)
			vbox(Vector3(3.43*s,3.67,z),Vector3(6.32,0.29,0.35),beam)
		for i in 9:
			vbox(Vector3(s*3.71,0.2+i*0.365,-14.725),Vector3(3.97,0.045,0.06),beam)
		# Slatted shutters and sloping braces framing the loading porch.
		var x := s*3.78
		vbox(Vector3(x,0.92,-14.63),Vector3(2.27,1.94,0.27),beam)
		for j in 7:
			vbox(Vector3(x,0.99+j*0.248,-14.45),Vector3(2.1,0.202,0.12),&"panel_green" if woods else &"panel_blue")
		vbox(Vector3(x,0.79,-14.36),Vector3(2.55,0.16,0.62),&"concrete")
		vbar(Vector3(s*1.55,2.46,-14.72),Vector3(s*1.55,3.66,-12.27),0.17,beam)
		if woods:
			vbar(Vector3(s*6.49,7.98,-14.23),Vector3(0,10.68,-14.23),0.28,beam)
			for i in 4:
				var ux := i*1.32
				vbox(Vector3(s*(ux+0.62),7.92,-14.42),Vector3(1.2,2.13-ux*0.39,0.13),&"wood")
			vbar(Vector3(s*5.56,6.98,-14.44),Vector3(s*2.07,8.96,-14.44),0.21,beam)
			vbox(Vector3(s*1.54,0,-12.68),Vector3(0.24,3.56,0.24),beam)
	if woods:
		vbox(Vector3(0,3.54,-13.53),Vector3(4.41,0.25,2.72),&"panel_green")
	Fixtures.strip(self,Vector3(0,3.465,-14.14),1.71,true,&"lamp_dim")
