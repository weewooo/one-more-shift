extends ChunkLvl
## Parcel centre: belt, chute and roller bed in the sorting half, letter shelves and the shift office in the control half. One brick building.
## Two halves of a parcel exchange. Distance u runs from the outer door to the
## shared fire wall. Both halves meet at four independently sealed apertures.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Way := preload("res://game/world/chunks/hall_way.gd")
const Place := preload("res://game/world/chunks/kit_place.gd")
const Post := preload("res://game/world/chunks/kit_post.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const L := 32.0
const DECK := 4.0
const PIT := -4.0
const PORTS := {
	&"dispatch_floor": Vector2(0, 0),
	&"dispatch_drain": Vector2(-9.5, PIT),
	&"dispatch_gallery": Vector2(7.5, DECK),
	&"dispatch_window": Vector2(13, DECK)
}
const DressB := preload("res://game/world/chunks/dress_b.gd")
var outbound := false

func meta() -> Dictionary:
	return {"biome": &"warehouse", "weight": 0.9,
		"tags": PackedStringArray(["combat_room", "hub", "vroute", "exchange"])}

func fx_biome() -> StringName:
	return &"hall"

func _p(x: float, y: float, u: float) -> Vector3:
	return Vector3(x, y, u - L if outbound else -u)

func _deck(a: float, b: float, u: float, v: float, y: float, mat: StringName, thick := 0.5) -> void:
	floor_(a, b, u - L if outbound else -v, v - L if outbound else -u, y, mat, thick)

func _layout() -> void:
	outbound = chunk_id == &"dispatch_control"
	set_bounds(-16, 16, -4.5, 11.5, -L, 0)
	if outbound:
		exit_(Vector3(0, 0, -L))
	else:
		entry(Vector3.ZERO)
	for kind: StringName in PORTS:
		var at: Vector2 = PORTS[kind]
		if outbound:
			entry(_p(at.x, at.y, L), kind)
		else:
			exit_(_p(at.x, at.y, L), Vector3.FORWARD, kind)
	_shell()
	_channel()
	_gallery()
	_transfer_marks()
	_wall_finish()
	if outbound:
		_console()
	else:
		_sorter()
	_roof()
	if outbound:
		_control_bays()
	slot(_p(0, 0, 4), &"entrance")
	slot(_p(3, 0, 12), &"ground")
	slot(_p(-2.2, 0, 28.4), &"flank")
	slot(_p(-9.5, PIT, 22), &"flank")
	slot(_p(7.5, DECK, 24), &"elevated")
	slot(_p(13, DECK, 21), &"elevated")
	HallFill.run(self, {"tags": "freight office works" if outbound else "freight", "islands": 0, "way": 1.7, "levels": [0.0, DECK], "floor": 0.5,
		"island_ids": [&"cartons"], "gap": Vector2(0.8, 3.4), "only": [&"cartons", &"sacks", &"desk", &"lockers", &"bench", &"shelf_office", &"vending"]})
	reverb(_p(0, 4, 16), Vector3(32, 14, L), &"hall")

func _shell() -> void:
	_deck(-16, 16, 0, 10, 0, &"concrete", 1.2)
	_deck(-16, -12, 10, L, 0, &"concrete", 1.2)
	_deck(-7, 16, 10, L, 0, &"concrete", 1.2)
	HallKit.open_roof(self, -16, 16, -L, 0, 11.5, &"panel_blue", 0.5,
		[Rect2(-11.0, -14.0, 9.0, 7.5), Rect2(0.5, -26.0, 8.0, 7.0)] if outbound else [Rect2(-13.0, -13.5, 9.0, 7.0), Rect2(-6.0, -25.5, 9.0, 7.0)])
	for x in [-15.75, 15.75]:
		wall_x(x, -L, 0, 0, 11, [], &"brick")
	wall_z(_p(0, 0, 0.25).z, -16, 16, 0, 11, [0.0], &"brick")
	var seam := _p(0, 0, L - 0.25).z
	var seam_mat := &"brick"
	wall_z(seam, -16, -6.5, PIT, 11, [-9.5], seam_mat)
	wall_z(seam, -6.5, 5, 0, 11, [0.0], seam_mat)
	box(Vector3(10.5, 0, seam), Vector3(11, DECK, 0.5), &"concrete_dark")
	wall_z(seam, 5, 16, DECK, 11, [7.5, 13.0], seam_mat)
	# The shared navmesh never steers guards into an intact pane. They use
	# the adjacent gallery, even when the player opens this shortcut.
	_nav_box(Transform3D(Basis.IDENTITY, _p(13, DECK + 1.75, L - 0.4)), Vector3(3.0, 3.5, 0.8))
	if not outbound:
		# Only the sorter owns the glass. The open gallery beside it remains available.
		glass(_p(13, DECK + 1.75, L - 0.14), Vector3(2.98, 3.48, 0.09))
	for kind: StringName in PORTS:
		var at: Vector2 = PORTS[kind]
		var trim := &"lamp_warm" if kind == &"dispatch_window" else &"lamp_cool_dim"
		vbox(_p(at.x, at.y + 3.34, L - 0.53), Vector3(2.94, 0.12, 0.14), trim)
		vbox(_p(at.x, at.y + 0.004, L - 0.92), Vector3(3.0, 0.008, 0.28), &"paint_ochre")
		light(_p(at.x, at.y + 2.9, L - 2.6), 7.5, 1.7)
	Way.lines(self, [[0, -1.2], [0, -L + 1.2]], 3.4)
	for side: float in [-1, 1]:
		for u in [4.0, 16.0, 26.0]:
			var x := 15.31 * side
			box(_p(x, 0, u), Vector3(0.35, 10.96, 0.55), &"steel")
			ChunkDress.bay_window_cool(self, _p(15.5 * side, 7.7, u + 2.8), 4.1, 2.4, Vector3(-side, 0, 0), int(u))

## Wall base, dado, crown and bay posts. The four big faces were bare sheet metal.
func _wall_finish() -> void:
	var outer := _p(0, 0, 0.5).z
	var into := 1.0 if outbound else -1.0
	DressB.wall(self, true, outer, into, -15.5, 15.5, 0, 11, &"concrete_dark", 1.35, 5.2, [Vector2(0, 3.1)], &"trim", false)
	ChunkDress.door_surround(self, 0, outer, into, 0, DOOR_W, DOOR_H)
	for x: float in [-10.4, -5.2, 5.2, 10.4]:
		ChunkDress.bay_window_cool(self, Vector3(x, 7.7, outer), 3.9, 2.1, Vector3.BACK * into, int(absf(x)))
	for side: float in [-1, 1]:
		DressB.wall(self, false, 15.5 * side, -side, -L + 0.5, -0.5, 0, 11, &"concrete_dark", 1.35, 16.0, [], &"trim", false)
	var seam := _p(0, 0, L - 0.5).z
	ChunkDress.door_surround(self, 0, seam, -into, 0, DOOR_W, DOOR_H)
	for x: float in [7.5, 13.0]:
		ChunkDress.door_surround(self, x, seam, -into, DECK, DOOR_W, DOOR_H, x < 10.0)
	vbox(Vector3(-0.75, 5.9, seam - into * 0.05), Vector3(11.4, 0.22, 0.1), &"trim_light")

## Above the drain and below the gallery the fire wall is solid. Mark the
## lateral escape to the level crossing, including on the mirrored return trip.
func _transfer_marks() -> void:
	for x: float in [-9.5, 10.5]:
		var toward := Vector3.RIGHT if x < 0 else Vector3.LEFT
		var plate := _p(x, 1.85, L - 0.55)
		vboxc(plate, Vector3(3.2, 1.12, 0.10), &"trim")
		vboxc(_p(x, 2.32, L - 0.615), Vector3(2.98, 0.055, 0.04), &"lamp_cool_dim")
		for i in 3:
			var tip := _p(x, 1.78, L - 0.634) + toward * (i * 0.82 - 0.58)
			for s: float in [-1, 1]:
				vbar(tip, tip - toward * 0.48 + Vector3.UP * s * 0.31, 0.044, &"paint_white", 0.13)
	# The descending sluice is hidden from the approach by its top landing.
	# Pair each optional stair with its own landing marks at the far end.
	vbox(_p(-9.5, 0.006, 9.7), Vector3(5, 0.01, 0.3), &"paint_ochre")
	for kind: StringName in [&"dispatch_drain", &"dispatch_gallery", &"dispatch_window"]:
		var port: Vector2 = PORTS[kind]
		var paint := &"paint_yellow" if kind == &"dispatch_window" else &"paint_white"
		if kind == &"dispatch_drain":
			paint = &"paint_blue"
		var start := 9.2 if port.y < 0 else 8.2
		for i in 3:
			var u := start - i * 0.55
			vbox(_p(port.x, 0.005, u), Vector3(1.7 - 0.35 * i, 0.009, 0.16), paint)
			vbox(_p(port.x, port.y + 0.005, L - 1.5 - i * 0.55), Vector3(1.7 - 0.35 * i, 0.009, 0.16), paint)

func _channel() -> void:
	# Concrete sluice under the loading apron, open through the stair landing.
	_deck(-12, -7, 10, L, PIT, &"concrete_wet")
	box(_p(-9.5, PIT, 9.75), Vector3(5, 4, 0.5), &"concrete_dark")
	for x in [-12.25, -6.75]:
		box(_p(x, PIT, 21), Vector3(0.5, 4, 22), &"concrete_dark", true)
		railing(_p(x, 0, 10), _p(x, 0, 20))
		var pipe_x: float = x + (0.32 if x < -9.5 else -0.32)
		ChunkDress.pipe_collars(self, _p(pipe_x, -1.2, 19.5), _p(pipe_x, -1.2, 31.4), 0.16, &"steel_light", 3.0)
	stairs(_p(-9.5, PIT, 18), _p(-9.5, 0, 10), 5, &"concrete")
	_deck(-12, -7, 20, L, 0, &"steel_light", 0.35)
	railing(_p(-12.2, 0, 20), _p(-7, 0, 20))
	for u in [21.0, 25.0, 29.0]:
		vbox(_p(-9.5, -0.47, u), Vector3(2.4, 0.13, 0.3), &"lamp_warm")
		light(_p(-9.5, -0.75, u), 6, 1.6)
	ChunkDress.puddle(self, -10.3, _p(0, 0, 24).z, 1.4, 2.9, PIT, 0.32)
	prop_cover(_p(-11.25, PIT, 25), &"tool_chest", Vector3(0.85, 1.0, 1.2))
	alt("sluice tunnel")

func _gallery() -> void:
	_deck(5, 16, 18, L, DECK, &"steel_light")
	for x in [7.5, 13.0]:
		stairs(_p(x, 0, 9), _p(x, DECK, 18), 3.5, &"steel_light")
		vbox(_p(x, 0.006, 8.7), Vector3(3.5, 0.01, 0.3), &"paint_ochre")
		vbox(_p(x, DECK + 0.006, 18.3), Vector3(3.5, 0.01, 0.3), &"paint_ochre")
	railing(_p(9.25, DECK, 18), _p(11.25, DECK, 18))
	for span in [[18, 22], [25, 31.5]]:
		railing(_p(5, DECK, span[0]), _p(5, DECK, span[1]))
	for u in [18.5, 27.5]:
		box(_p(5.32, 0, u), Vector3(0.48, 3.5, 0.48), &"steel")
		vbar(_p(5.32, 2.05, u), _p(7.5, 3.5, u), 0.2, &"steel")
		vbox(_p(5.32, 0.8, u), Vector3(0.5, 0.18, 0.5), &"paint_yellow")
		vbox(_p(10, 3.36, u), Vector3(4, 0.15, 0.28), &"lamp_dim")
		light(_p(10, 3.15, u), 9, 2.1)
	prop_cover(_p(10.25, DECK, 26), &"electrical_cabinet_wide", Vector3(1.8, 1.35, 0.7))
	alt("dispatch gallery")
	alt("breakable observation window")

## One crossbeam spans the full transfer aisle. Each sign lines up
## with a flight, with the same paint on both sides of the elevation change.
func _transfer_aisle() -> void:
	Way.lines(self, [[-1.8, -5], [-8, -5], [-9.5, -6.5], [-9.5, -9.5]], 2.2, &"paint_blue", 0.16, 1)
	Way.lines(self, [[1.8, -5], [6.2, -5], [7.5, -6.3], [7.5, -8.45]], 2.2, &"paint_white", 0.16, 1)
	Way.lines(self, [[1.8, -3.1], [11.4, -3.1], [13, -4.7], [13, -8.45]], 1.4, &"paint_yellow", 0.16, 2)
	vbox(_p(0, 6.05, 9.0), Vector3(31, 0.3, 0.32), &"steel")
	var signs := Place.new(self)
	for x: float in [-9.5, 7.5, 13.0]:
		var lamp := &"lamp_warm" if x == 13 else &"lamp_cool_dim"
		var paint := &"paint_blue" if x < 0 else (&"paint_white" if x < 10 else &"paint_yellow")
		var level := PIT if x < 0 else DECK
		signs.way_board(_p(x, 4.25, 9), 0.0, 3.2, 1.45, [[2.0 if x < 0 else 0.0, lamp]])
		for side: float in [-1, 1]:
			vbar(_p(x + side, 5.7, 9), _p(x + side, 6.05, 9), 0.075, &"steel")
			vbox(_p(x + side * 1.1, level, 23.8), Vector3(0.16, 0.01, 10.1), paint)
		vbox(_p(x, 4.24, 8.94), Vector3(3.2, 0.16, 0.16), paint)
		light(_p(x, 3.6, 8), 6.5, 1.9, Color("ffe0aa") if x == 13 else Color("cfe6ff"))

func _control_bays() -> void:
	# White bay lines, cages and pallets stand inside. The lane through the middle stays free.
	var post := Post.new(self)
	for f: Array in [[-7.4, -2.6, 5.0, 13.4], [2.6, 8.0, 3.4, 11.0], [2.6, 8.0, 12.4, 26.6], [-7.4, -2.6, 22.0, 29.6]]:
		var a := _p(f[0], 0, f[2])
		var b := _p(f[1], 0, f[3])
		var mid := (a + b) * 0.5
		var size := (a - b).abs()
		for s: float in [-1.0, 1.0]:
			vbox(mid + Vector3(s * (size.x * 0.5 - 0.05), 0, 0), Vector3(0.1, 0.008, size.z), &"paint_white")
			vbox(mid + Vector3(0, 0, s * (size.z * 0.5 - 0.05)), Vector3(size.x - 0.2, 0.008, 0.1), &"paint_white")
	for i in 3:
		post.cage(_p(3.7 + 0.1 * i, 0, 6.2 + i * 1.5), 0.2 * i + 0.1, i + 7)
	post.heap(_p(-5.4, 0, 10.6), 0.4, 2.4, 1.5, 1.2, 12)

func _sorter() -> void:
	# Parcels on the roller bed mark the fast lane. The whole housing stops shots.
	_transfer_aisle()
	var base := _p(-4.4, 0, 18.25)
	cover_col(base, Vector3(2, 1.05, 6.5))
	for x in [-5.32, -3.48]:
		vbox(_p(x, 0.7, 18.25), Vector3(0.16, 0.39, 6.5), &"paint_blue")
		for u in [15.2, 18.25, 21.3]:
			vbox(_p(x, 0, u), Vector3(0.16, 0.75, 0.16), &"steel")
	for i in 18:
		var u := 15.18 + i * 0.36
		vpipe(_p(-5.3, 0.9, u), _p(-3.5, 0.9, u), 0.15, &"steel_light", 8)
	# The spiral chute feeds the roller bed from the belt under the roof, and nobody is there to empty it.
	var post := Post.new(self)
	# Two whole turns: it ends where it began, over the middle of the bed, and a straight slide leads down onto the first roller.
	post.spiral(_p(-5.35, 0, 24.0), 8.0, 1.7, 2.0)
	post.slide(_p(-4.4, 1.86, 24.0), _p(-4.4, 1.16, 21.4), 1.3)
	post.belt(_p(15.2, 8.5, 24.0), _p(-4.6, 8.5, 24.0), 1.25)
	for x: float in [2.0, 10.5]:
		# The belt hangs from two short beams that lie on the roof beam behind it.
		for s: float in [-0.7, 0.7]:
			vbar(_p(x, 8.4, 24.0 + s), _p(x, 9.62, 24.0 + s), 0.07, &"trim")
		vbar(_p(x, 9.62, 23.1), _p(x, 9.62, 25.1), 0.1, &"trim")
	for i in 4:
		var u := 15.8 + i * 1.55
		post.k.at(_p(-4.4, 1.05, u), 0.2 * sin(i * 2.0))
		post.parcel(0.1 * sin(i * 3.0), 0, 0, Vector3(0.9 + 0.3 * absf(sin(i * 1.4)), 0.45 + 0.35 * absf(sin(i * 2.2)), 0.8), 0.2 * sin(i * 1.0), i)
	# The staging bay is under the gallery, clear of the stair approaches.
	post.heap(_p(3.95, 0, 15), 0.0, 2.3, 1.5, 1.1, 8)
	post.heap(_p(10.6, 0, 28.6), PI, 4.6, 2.2, 1.7, 5)
	for i in 3:
		post.cage(_p(13.9, 0, 21 + i * 1.7), -PI * 0.5, i + 3)
		post.cage(_p(-14.35, 0, 16.8 + i * 1.7), PI * 0.5, i)
	light(_p(-4.4, 5.6, 21.4), 10.0, 2.4, Color("ffc98c"))

func _console() -> void:
	var post := Post.new(self)
	# Letters for the whole town: pigeonholes up to the windows, the ladder still leans there.
	post.pigeonholes(_p(-15.08, 0, 21.0), PI * 0.5, 11.0, 5.4)
	post.heap(_p(-4.6, 0, 17.6), 0.0, 2.6, 1.3, 1.3, 4)
	# Glass booth of the shift leader with the board of all chutes.
	for z: float in [24.0, 28.6]:
		box(_p(-10.4, 0, z), Vector3(3.8, 1.05, 0.2), &"panel_green")
	box(_p(-12.2, 0, 26.3), Vector3(0.2, 3.0, 4.4), &"panel_green")
	box(_p(-10.4, 3.0, 26.3), Vector3(4.2, 0.2, 5.0), &"trim")
	for z: float in [24.0, 28.6]:
		vbox(_p(-8.5, 0, z), Vector3(0.2, 3.0, 0.2), &"trim")
		glass(_p(-10.3, 2.0, z), Vector3(3.4, 1.9, 0.07))
	post.k.at(_p(-12.05, 1.25, 26.3), PI * 0.5)
	for i in 8:
		for j in 3:
			post.k.b(-1.6 + i * 0.46, j * 0.42, 0.0, 0.38, 0.34, 0.14, [&"lamp_green", &"pane_cool", &"lamp_red", &"pane_cool", &"lamp_dim"][(i * 3 + j) % 5], 0.0, true)
	post.k.put(&"desk", _p(-10.9, 0, 26.3), PI * 0.5)
	light(_p(-10.2, 2.4, 26.3), 6.0, 2.0, Color("cfe6ff"))
	post.heap(_p(3.9, 0, 14.4), -0.3, 2.8, 1.8, 1.4, 2)
	post.heap(_p(-4.2, 0, 27.4), 0.1, 2.6, 1.5, 1.1, 6)
	for i in 6:
		post.cage(_p(14.4, 0, 20.4 + i * 1.6), -PI * 0.5 + 0.1 * sin(i * 3.0), i)
	for i in 3:
		post.cage(_p(3.6, 0, 22.4 + i * 1.5), 0.2 * i, i + 2)

func _roof() -> void:
	for u in [5, 15, 25]:
		box(_p(0, 9.5, u), Vector3(31, 0.45, 0.45), &"steel")
		ChunkDress.truss_span(self, -15.5, 15.5, _p(0, 0, u).z, 11.0, 1.5)      # with its top chord: the bare zigzag stood white in the roof light
		for x in [-7, 8]:
			vbox(_p(x, 9.28, u), Vector3(3.4, 0.2, 0.45), &"lamp_warm")
			if (x < 0) == (u == 15):
				light(_p(x, 8.9, u), 15, 2.6, Color("f2eee2"))
		anchor(_p(4, 9.4, u))
