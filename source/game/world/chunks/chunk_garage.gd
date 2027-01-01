extends ChunkLvl
## Split-level parking garage 28 x 54 m. Half-levels sit 3 m apart: a straight middle deck (y 0, concrete causeway), a west half-level
## that goes DOWN (-3) by a car ramp, an east half-level that goes UP (+3) by a car ramp, a pay booth with two doors, two pedestrian
## stair cores in the middle zone, an open lift shaft and a covered bay under the upper deck.
## variant: pass  (every route ends at the exit door y=0)
##          climb (east ramp keeps climbing to a top deck, a grand stair climbs from the middle deck; exit door at y=+6)

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const DressB := preload("res://game/world/chunks/dress_b.gd")
const Vehicle := preload("res://game/world/chunks/sw_vehicle.gd")
const L := 54.0
const CHECK_IN := -42.0    ## end of the ramp landings, start of the inspection bay
const ZA := -6.0     ## hall | ramps
const ZB := -17.5    ## ramps | middle zone
const ZC := -27.5    ## middle zone | exit ramps
const ZD := -39.0    ## exit ramps | exit strip
const YL := -3.0
const YU := 3.0
const YT := 6.0
const WX := 13.5     ## inner face of the outer walls

func fx_biome() -> StringName:
	return &"hall"

func meta() -> Dictionary:
	return {"biome": &"garage", "weight": 1.0, "tags": PackedStringArray(["combat_room", "vroute", "hub"])}

var _climb := false
var _ytop := 7.5


# ---- small helpers -----------------------------------------------------------------------------------------------------
static func _sy(za: float, ya: float, zb: float, yb: float, z: float) -> float:
	return ya + (yb - ya) * (z - za) / (zb - za)

## Car ramp slab with lane paint (slab surface runs from (za, ya) to (zb, yb)).
func _ramp(x0: float, x1: float, za: float, ya: float, zb: float, yb: float, mat: StringName = &"concrete_dark") -> void:
	var xm := (x0 + x1) * 0.5
	ramp(Vector3(xm, ya, za), Vector3(xm, yb, zb), x1 - x0, mat, 0.5)
	var phi := -atan((yb - ya) / (zb - za))
	var tilt := Basis(Vector3.RIGHT, phi)
	var len_ := absf(zb - za)
	for ex in [x0 + 0.25, x1 - 0.25]:
		var zm := (za + zb) * 0.5
		vboxc(Vector3(ex, _sy(za, ya, zb, yb, zm) + 0.008, zm), Vector3(0.14, 0.012, len_ / cos(phi)), &"paint_white", tilt)
	var n := int(len_ / 2.2)
	for k in n:
		var zz := za + (zb - za) * (float(k) + 0.5) / n
		vboxc(Vector3(xm, _sy(za, ya, zb, yb, zz) + 0.008, zz), Vector3(0.14, 0.012, 1.2 / cos(phi)), &"paint_yellow", tilt)
	if _climb and x0 > 0 and yb > ya:
		# The blue wall band climbs with the two east ramps. At each landing
		# the number of short white bars corresponds to the deck reached.
		var low := Vector3(WX - 0.014, ya + 1.22, za)
		var high := Vector3(WX - 0.014, yb + 1.22, zb)
		vbar(low, high, 0.024, &"paint_blue", 0.88)
		for t: float in [0.14, 0.64]:
			var plate := low.lerp(high, t) + Vector3.LEFT * 0.022
			for index in (1 if yb == YU else 2):
				var tip := plate + Vector3(0, 0.08, -0.31 * index)
				for arm: float in [-0.25, 0.25]:
					vbar(tip, tip + Vector3(0, arm - 0.08, 0.26), 0.026, &"lamp_cool_dim", 0.1)

## The sloped coping covers the joints between the short retaining-wall segments.
func _slope_wall(x: float, thick: float, za: float, ya: float, zb: float, yb: float, bottom: float, extra: float, mat: StringName = &"concrete") -> void:
	var n := ceili(absf(zb - za) / 0.5)
	var step := (zb - za) / n
	for k in n:
		var zm := za + step * (k + 0.5)
		var height := _sy(za, ya, zb, yb, zm) + extra - bottom
		colbox(Vector3(x, bottom, zm), Vector3(thick, height, absf(step)))
		vbox(Vector3(x, bottom, zm), Vector3(thick + 0.014, height - 0.16, absf(step)), mat)
	var a := Vector3(x, ya + extra, za)
	var b := Vector3(x, yb + extra, zb)
	vbar(a - Vector3.UP * 0.16, b - Vector3.UP * 0.16, thick + 0.03, &"concrete_dark", 0.38)
	vbar(a, b, thick + 0.07, &"steel_light", 0.08)

## Flat parapet 1.0 m with a cap strip, collision + look.
func _parapet(x: float, z0: float, z1: float, y: float) -> void:
	var zm := (z0 + z1) * 0.5
	box(Vector3(x, y, zm), Vector3(0.36, 1.0, absf(z1 - z0)), &"concrete")
	vbox(Vector3(x, y + 1.0, zm), Vector3(0.5, 0.07, absf(z1 - z0) + 0.04), &"concrete_dark")
	vbox(Vector3(x, y, zm), Vector3(0.42, 0.14, absf(z1 - z0) + 0.02), &"concrete_dark")

## Square concrete column with plinth, capital and a painted level band.
func _column(x: float, z: float, y0: float, y1: float, band := true) -> void:
	colbox(Vector3(x, y0, z), Vector3(0.7, y1 - y0, 0.7))
	vbox(Vector3(x, y0, z), Vector3(0.7, y1 - y0, 0.7), &"concrete")
	vbox(Vector3(x, y0, z), Vector3(0.92, 0.18, 0.92), &"concrete_dark")
	vbox(Vector3(x, y0 + 0.18, z), Vector3(0.8, 0.07, 0.8), &"concrete_dark")
	vbox(Vector3(x, y1 - 0.28, z), Vector3(0.82, 0.06, 0.82), &"concrete_dark")
	vbox(Vector3(x, y1 - 0.22, z), Vector3(0.94, 0.22, 0.94), &"concrete_dark")
	if band:
		vbox(Vector3(x, y0 + 0.95, z), Vector3(0.74, 0.22, 0.74), &"paint_yellow")
		vbox(Vector3(x, y0 + 1.17, z), Vector3(0.74, 0.5, 0.74), &"paint_blue")
		vbox(Vector3(x, y0 + 1.25, z), Vector3(0.76, 0.34, 0.76), &"paint_white")

## Parked car, full collision (body + cabin). The same model and dimensions are used on all decks.
func _car(x: float, y: float, z: float, yaw: float, mat: StringName, equipment := 0) -> void:
	var sw := absf(sin(yaw)) > 0.5
	var bs := Vector3(4.4, 0.9, 1.9) if sw else Vector3(1.9, 0.9, 4.4)
	var p := Vector3(x, y, z)
	if y == YU:
		# The rear of this bay ends at a stair railing. Cover is accessible on either flank.
		_prop_cols[_cols.size()] = true
		colbox(p, bs)
		_covers.append(p + Vector3.RIGHT * 1.72)
		_covers.append(p + Vector3.LEFT * 1.72)
	else:
		cover_col(p, bs)
	Vehicle.place(self, p, yaw, mat, equipment)
	# bay lines + wheel stop (car centre -> bay is 2.7 wide, 5.0 long)
	var ln := Vector3(4.9, 0.012, 0.11) if sw else Vector3(0.11, 0.012, 4.9)
	var off := Vector3(0, 0, 1.4) if sw else Vector3(1.4, 0, 0)
	vbox(Vector3(x, y, z) + off, ln, &"paint_white")
	vbox(Vector3(x, y, z) - off, ln, &"paint_white")
	var wsz := Vector3(0.2, 0.12, 1.5) if sw else Vector3(1.5, 0.12, 0.2)
	var sp := Basis(Vector3.UP, yaw) * Vector3(0, 0, -2.3)
	vbox(Vector3(x, y, z) + sp, wsz, &"paint_yellow")

## Open steel stair-wall fill: every column of a deck gets a pilaster band on the outer walls.
func _pilasters(y0: float, y1: float, zs: Array) -> void:
	for z in zs:
		for s in [-1.0, 1.0]:
			vbox(Vector3(s * (WX - 0.2), y0, z), Vector3(0.4, y1 - y0, 0.9), &"concrete")
			vbox(Vector3(s * (WX - 0.25), y0, z), Vector3(0.5, 0.2, 1.05), &"concrete_dark")
			vbox(Vector3(s * (WX - 0.25), y1 - 0.5, z), Vector3(0.5, 0.2, 1.05), &"concrete_dark")

func _layout() -> void:
	_climb = variant == "climb"
	_ytop = 10.5 if _climb else 7.5
	var ytop := _ytop
	var ex_y := YT if _climb else 0.0
	set_bounds(-14, 14, -3.6, ytop + 0.1, -L, 0)
	entry(Vector3(0, 0, 0))
	exit_(Vector3(0, ex_y, -L))
	alt("split_level")
	alt("ramps")
	alt("stair_core")
	alt("service_bridge")
	alt("inspection_bay")

	# ---- shell ---------------------------------------------------------------------------------------------------------
	if OS.has_environment("GARAGE_OPEN"):
		colbox(Vector3(-13.75, -3.5, -L * 0.5), Vector3(0.5, ytop + 3.5, L))
		colbox(Vector3(13.75, -3.5, -L * 0.5), Vector3(0.5, ytop + 3.5, L))
	else:
		wall_x(-13.75, -L, 0, -3.5, ytop, [], &"concrete", 0.5, true)
		wall_x(13.75, -L, 0, -3.5, ytop, [], &"concrete", 0.5, true)
	wall_z(-0.25, -14, 14, 0, 7.5, [0.0], &"concrete", 0.5, false)
	box(Vector3(0, -3.5, -0.25), Vector3(28, 3.5, 0.5), &"concrete_dark")
	if _climb:
		box(Vector3(-8.25, 7.5, -0.25), Vector3(11.5, ytop - 7.5, 0.5), &"concrete")
	if _climb:
		box(Vector3(8.25, 7.5, -0.25), Vector3(11.5, ytop - 7.5, 0.5), &"concrete")
	if _climb:
		box(Vector3(0, 7.5, -0.25), Vector3(5, ytop - 7.5, 0.5), &"concrete")
		box(Vector3(0, 7.5, ZC), Vector3(28, 3.0, 0.5), &"concrete")             # spandrel step in the ceiling
		wall_z(-L + 0.25, -14, 14, YT, ytop, [0.0], &"concrete", 0.5, false)
		box(Vector3(0, -3.5, -L + 0.25), Vector3(28, YT + 3.5, 0.5), &"concrete_dark")
	else:
		wall_z(-L + 0.25, -14, 14, 0, ytop, [0.0], &"concrete", 0.5, false)
		box(Vector3(0, -3.5, -L + 0.25), Vector3(28, 3.5, 0.5), &"concrete_dark")
	# ceilings
	if OS.has_environment("GARAGE_OPEN"):
		pass
	elif _climb:
		HallKit.open_roof(self, -14, 14, ZC, 0, 8.0, &"concrete", 0.5, [Rect2(-4.6, -26.4, 9.2, 24.9)], 3.2)
		HallKit.open_roof(self, -14, 14, -L, ZC, 11.0, &"concrete", 0.5, [Rect2(-4.6, -51.8, 9.2, 23.2)], 3.2)
	else:
		HallKit.open_roof(self, -14, 14, -L, 0, 8.0, &"concrete", 0.5,
			[Rect2(-8.0, -9.4, 8.0, 5.2), Rect2(-4.0, -20.6, 9.0, 5.2), Rect2(-10.0, -36.5, 9.0, 6.0), Rect2(-6.0, -50.0, 9.0, 6.0)])

	# ---- floors: hall, middle causeway, exit strip -----------------------------------------------------------------------
	floor_(-14, 14, ZA, 0, 0, &"concrete", 0.5)
	if _climb:
		floor_(-4, 4, ZC, ZA, 0, &"concrete", 3.5)
	else:
		floor_(-4, 4, ZD, ZA, 0, &"concrete", 3.5)
		floor_(-14, 14, -L, ZD, 0, &"concrete", 0.5)

	# ---- zone B ramps: west down, east up -----------------------------------------------------------------------------------
	_ramp(-WX, -4.0, ZA, 0.0, ZB, YL)
	_ramp(4.0, WX, ZA, 0.0, ZB, YU)
	_slope_wall(4.2, 0.4, ZA, 0.0, ZB, YU, -0.6, 1.0)
	_parapet(-3.82, ZA - 0.5, -11.0, 0.0)
	_parapet(-3.82, -16.6, ZB, 0.0)
	_service_bridge()
	# ---- zone D exit ramps ---------------------------------------------------------------------------------------------------
	if _climb:
		_ramp(4.0, WX, ZC, YU, ZD, YT)
		_slope_wall(4.2, 0.4, ZC, YU, ZD, YT, -0.6, 1.0)
		# grand stair: the middle deck climbs to the top deck
		stairs(Vector3(0, 0, ZC), Vector3(0, YT, ZD), 8.0, &"concrete")
		_slope_wall(-4.2, 0.4, ZC, 0.0, ZD, YT, -3.5, 1.0)
		# top deck (exit pad) + its side wall
		floor_(-4, WX, -L, ZD, YT, &"concrete", 0.5)
		var rim := Vector3(0.4, YT + 4.5, ZD - CHECK_IN)
		box(Vector3(-4.2, -3.5, (ZD + CHECK_IN) * 0.5), rim, &"concrete")
		vbox(Vector3(-4.2, YT + 1.0, (ZD + CHECK_IN) * 0.5), Vector3(0.4, 0.07, rim.z), &"concrete_dark")
		floor_(-WX, -4, -L, CHECK_IN, YT, &"concrete_dark", YT + 3.5)
		_west_walkway()
	else:
		_ramp(-WX, -4.0, ZC, YL, ZD, 0.0)
		_ramp(4.0, WX, ZC, YU, ZD, 0.0)
		_slope_wall(4.2, 0.4, ZC, YU, ZD, 0.0, -0.6, 1.0)
		_parapet(-3.82, ZC, -31.0, 0.0)
		_parapet(-3.82, -34.0, ZD + 0.5, 0.0)

	# ---- zone C: lower west deck (y -3), upper east deck (y +3) over a covered bay (y 0) ----------------------------------------
	floor_(-WX, -4.4, CHECK_IN if _climb else ZC, ZB, YL, &"concrete_dark", 0.5)
	# upper deck pieces (leave the stair hole x 4..10 z -25.8..-23.2 and the lift shaft hole x 9.5..13 z -21.7..-18.2)
	floor_(4, 9.5, -23.2, ZB, YU, &"concrete", 0.4)
	floor_(9.5, WX, -18.2, ZB, YU, &"concrete", 0.4)
	floor_(9.5, WX, -23.2, -21.7, YU, &"concrete", 0.4)
	floor_(13.0, WX, -21.7, -18.2, YU, &"concrete", 0.4)
	floor_(10, WX, -25.8, -23.2, YU, &"concrete", 0.4)
	floor_(4, WX, ZC, -25.8, YU, &"concrete", 0.4)
	# Keep the opening between the columns clear for both flank routes below the upper deck.
	floor_(4, WX, ZC, ZB, 0, &"concrete", 0.5)
	box(Vector3(8.75, 0, -17.75), Vector3(9.5, 2.6, 0.5), &"concrete")
	box(Vector3(8.75, 0, -27.25), Vector3(9.5, 2.6, 0.5), &"concrete")
	# stair cores: east (middle -> upper) and west (lower -> middle)
	stairs(Vector3(4.0, 0, -24.5), Vector3(10.0, YU, -24.5), 2.6, &"concrete")
	stairs(Vector3(-10.0, YL, -22.0), Vector3(-4.0, 0, -22.0), 2.6, &"concrete")
	# rails: upper deck west edge (with a marked jump-down gap), stair hole, shaft hole
	railing(Vector3(4.0, YU, ZB), Vector3(4.0, YU, -19.3))
	railing(Vector3(4.0, YU, -21.5), Vector3(4.0, YU, -23.2))
	railing(Vector3(4.0, YU, -25.8), Vector3(4.0, YU, ZC))
	railing(Vector3(4.0, YU, -23.2), Vector3(10.0, YU, -23.2))
	railing(Vector3(4.0, YU, -25.8), Vector3(10.0, YU, -25.8))
	railing(Vector3(9.5, YU, -18.2), Vector3(13.0, YU, -18.2))
	railing(Vector3(9.5, YU, -21.7), Vector3(13.0, YU, -21.7))
	railing(Vector3(9.5, YU, -18.2), Vector3(9.5, YU, -21.7))
	railing(Vector3(13.0, YU, -18.2), Vector3(13.0, YU, -21.7))
	# middle deck west edge: rail, stair top, hazard edge
	railing(Vector3(-4.0, 0, ZB), Vector3(-4.0, 0, -20.7))
	# lift shaft frame + cabin in the bay
	_lift_shaft(Vector3(11.25, 0, -19.95))

	# ---- columns ----------------------------------------------------------------------------------------------------------
	_column(-4.5, ZB + 0.6, YL, 7.5)
	if not _climb:
		_column(-4.5, ZC - 0.6, YL, 7.5)
	_column(4.35, -18.6, 0.0, YU - 0.4)
	_column(4.35, -22.0, 0.0, YU - 0.4)
	_column(8.6, -18.6, 0.0, YU - 0.4)
	_column(9.0, -26.5, 0.0, YU - 0.4)
	_column(13.0, -26.2, YU, 7.5)
	_column(7.0, -26.2, YU, 7.5)
	_column(4.5, -17.7 + 0.0, YU, 7.5)
	_column(-12.5, ZB + 0.6, YL, 7.5)
	_column(-12.5, -26.5, YL, 7.5)
	_pilasters(-3.0, 7.5, [-3.0, -10.0, -17.0, -24.0, -31.0, -38.0])

	# ---- cars --------------------------------------------------------------------------------------------------------------
	if _climb:
		# Keep the approach to both the east ramp and the stair clear.
		_car(-4.65, 0, -2.0, PI * 0.5, &"car_b", 2)
		_car(2.65, 0, -14.1, PI, &"car_a", 1)
	else:
		_car(9.5, 0, -3.0, PI * 0.5, &"car_b", 2)
		_car(2.6, 0, -11.0, 0.0, &"car_a", 1)
	_car(-2.5, 0, -18.9, 0.0, &"car_c", 3)
	_car(-8.0, YL, -19.0, PI * 0.5, &"car_b")        # lower deck
	_car(-7.0, YL, -26.0, 0.0, &"paint_green", 2)
	_car(6.4, YU, -20.2, 0.0, &"car_c")                    # upper deck
	if _climb:
		_car(-9.0, YL, -33.0, PI * 0.5, &"car_a", 3)
		_car(-6.5, YL, -38.5, 0.0, &"car_c")
	else:
		_car(-2.6, 0, -29.8, 0.0, &"paint_green", 1)
		_car(2.6, 0, -36.5, PI, &"car_a", 2)

	# ---- pay booth (west of the hall), two doors ------------------------------------------------------------------------------
	_booth()

	# ---- hall dressing: barriers, ticket machine, concrete barrier props ------------------------------------------------------
	if _climb:
		_stair_approach()
	else:
		_ticket_lanes()

	# ---- ceiling dressing: beams, pipes, lights --------------------------------------------------------------------------------
	_ceiling(0.0, ZC, 7.5)
	_ceiling(ZC, -L, ytop)
	_pipes()
	ChunkDress.door_surround(self, 0, -L + 0.5, 1.0, ex_y, DOOR_W, DOOR_H)
	DressB.wall(self, true, -L + 0.5, 1.0, -13.5, 13.5, ex_y, ytop, &"panel_blue", 1.25, 4.0, [Vector2(0, 4)])
	for side in [-1.0, 1.0]:
		for i in 5:
			var center_z := -6.5 - i * 7.0
			var sill := 5.35 if side > 0 else 3.8
			if _climb and i == 4 and side > 0:
				sill += 3.0
			ChunkDress.bay_window_cool(self, Vector3(side * WX, sill, center_z), 4.9, 1.32, Vector3(-side, 0, 0), i)
		ChunkDress.wall_pipe(self, side * WX, -side, 6.3, -41.5, -0.5, 0.09, &"steel_light")
	_inspection_bay(ex_y)
	_exit_markings(ex_y)

	# ---- cover props (visual prop + collision) ---------------------------------------------------------------------------------
	if _climb:
		_barrier(Vector3(-2.2, 0, -13.6), 0.0)
	_barrier(Vector3(-12.2, YL, -22.5), PI * 0.5)
	_electric_cab(Vector3(-13.2, YL, -20.0))

	# ---- hazards ----------------------------------------------------------------------------------------------------------------
	hazard_scene(&"void", Vector3(-3.95, 0.0, -25.5), -PI * 0.5)
	hazard_scene(&"live_wire", Vector3(-13.2, YL, -24.0), PI * 0.5)

	# ---- anchors ----------------------------------------------------------------------------------------------------------------
	anchor(Vector3(0, 6.4, -10.0))
	anchor(Vector3(-8.0, 6.4, -22.0))
	anchor(Vector3(11.25, 6.5, -19.95))
	anchor(Vector3(0, 6.4, -24.0))
	if _climb:
		anchor(Vector3(0, 9.4, -33.0))
		anchor(Vector3(9.0, 9.4, -35.0))
	else:
		anchor(Vector3(0, 6.4, -33.0))
		anchor(Vector3(-8.0, 6.4, -33.0))

	# ---- slots ------------------------------------------------------------------------------------------------------------------
	slot(Vector3(5.5, 0, -3.0), &"ground")
	slot(Vector3(-11.0, 0, -2.5), &"flank")
	slot(Vector3(0, 0, -12.0), &"ground")
	slot(Vector3(-8.5, _sy(ZA, 0.0, ZB, YL, -11.75), -11.75), &"flank")
	slot(Vector3(8.5, _sy(ZA, 0.0, ZB, YU, -11.75), -11.75), &"elevated")
	slot(Vector3(-11.8, YL, -18.8), &"flank")
	slot(Vector3(-11.8, YL, -26.2), &"flank")
	slot(Vector3(-3.0, 0, -23.5), &"ground")
	slot(Vector3(0.0, 0, -26.0), &"ground")
	slot(Vector3(8.2, YU, -19.8), &"elevated")
	slot(Vector3(11.8, YU, -24.5), &"elevated")
	slot(Vector3(7.45, 0, -20.5), &"flank")
	slot(Vector3(12.0, 0, -25.0), &"flank")
	if _climb:
		slot(Vector3(8.5, _sy(ZC, YU, ZD, YT, -33.25), -33.25), &"elevated")
		slot(Vector3(-9.0, YL, -30.0), &"flank")
		slot(Vector3(-8.7, YL, -36.7), &"flank")
		slot(Vector3(2.5, YT, (ZD + CHECK_IN) * 0.5), &"elevated")   # flat landing beside the grand stair
	else:
		slot(Vector3(0, 0, -30.0), &"ground")
		slot(Vector3(-8.5, _sy(ZC, YL, ZD, 0.0, -33.25), -33.25), &"flank")
		slot(Vector3(8.5, _sy(ZC, YU, ZD, 0.0, -33.25), -33.25), &"elevated")
	slot(Vector3(0, ex_y, -L + 1.8), &"entrance")
	HallFill.run(self, {"tags": "street", "only": [&"bins", &"bikes", &"cartons", &"vending", &"crates"],
		"islands": 3, "way": 1.6, "levels": [0.0, YL, YU], "island_ids": [&"sandbags", &"barricade", &"cartons"]})
	reverb(Vector3(0, 2, -L * 0.5), Vector3(28, 12, L), &"hall")

# ---- pieces -------------------------------------------------------------------------------------------------------------------
## The service bridge continues above the repair bays and delivers a third
## route to the inspection deck. Clearance under the crossover starts at 4 m.
func _west_walkway() -> void:
	var a := Vector3(-10.6, 1.3, -21.6)
	var b := Vector3(-10.6, YT, -36.6)
	ramp(a, b, 2.0, &"steel_light", 0.22)
	floor_(-11.6, -9.6, CHECK_IN, b.z, YT, &"steel_light", 0.22)
	railing(Vector3(-WX, YT, CHECK_IN), Vector3(-11.6, YT, CHECK_IN))
	railing(Vector3(-9.6, YT, CHECK_IN), Vector3(-4, YT, CHECK_IN))
	for s: float in [-1, 1]:
		var edge := Vector3.RIGHT * s
		vbar(a + edge, b + edge, 0.13, &"paint_yellow", 0.05)
		railing(a + edge, b + edge)
		railing(b + edge, Vector3(b.x + s, YT, CHECK_IN))
	# Cantilevers from the west wall clear the work vans on the lower floor.
	for t: float in [0.34, 0.67, 1.0]:
		var beam := a.lerp(b, t) + Vector3.DOWN * 0.36
		vbar(Vector3(-WX, beam.y, beam.z), beam + Vector3.RIGHT, 0.24, &"steel", 0.28)
	alt("west_walkway")
	slot(Vector3(-10.6, YT, -38.8), &"elevated")

## The pedestrian route keeps the colour of the risers all the way from
## the foyer. The shorter right-hand lane remains an open vehicle ramp.
func _stair_approach() -> void:
	for s: float in [-1, 1]:
		vbox(Vector3(s * 1.26, 0, -14.25), Vector3(0.18, 0.016, 26.5), &"paint_yellow")
		# Match ChunkBase.stairs' concrete tread heights rather than floating a stripe above them.
		var count := maxi(2, int(YT / 0.22))
		for i in count:
			var t := (i + 0.5) / count
			var nose := Vector3(s * 1.26, t * YT, lerpf(ZC, ZD, t))
			vbox(nose, Vector3(0.18, 0.012, (ZC - ZD) / count), &"paint_yellow")
		vbox(Vector3(s * 1.26, YT, -41.0), Vector3(0.18, 0.016, 4), &"paint_yellow")
	for z: float in [-5.0, -18.0, -24.0]:
		var tip := Vector3(0, 0.019, z)
		for s: float in [-1, 1]:
			vbar(tip, tip + Vector3(s * 0.77, 0, 0.77), 0.23, &"paint_yellow", 0.016)

func _ticket_lanes() -> void:
	for sx in [-1.0, 1.0]:
		var base := Vector3(sx * 2.86, 0, -4.34)
		_prop_cols[_cols.size()] = true
		colbox(base, Vector3(0.58, 1.24, 0.62))
		prop("res://assets/models/oms_transit/parking_gate.glb", base)
		ChunkDress.contact(self, base, Vector3(0.62, 1.24, 0.67))
		var pivot := base + Vector3(0, 1.082, 0.416)
		var boom := Vector3(-sx * 0.21, 1, 0).normalized()
		for j in 9:
			vbar(pivot + boom * (0.095 + j * 0.232), pivot + boom * (0.327 + j * 0.232),
				0.115, &"paint_red" if j % 2 else &"paint_white", 0.077)
		vboxc(pivot, Vector3(0.13, 0.13, 0.065), &"steel")
		vboxc(base + Vector3(0, 0.71, 0.341), Vector3(0.194, 0.042, 0.01), &"lamp_cool_dim")
	vbox(Vector3(0, 0, -0.7), Vector3(0.9, 0.012, 0.5), &"paint_yellow")
	# Channel drains at the threshold and a pair of white arrows through the split.
	for x in [-2.4, 2.4]:
		vbox(Vector3(x, 0, -5.3), Vector3(2.4, 0.012, 0.26), &"trim")
		for i in 20:
			vbox(Vector3(x - 1.14 + i * 0.12, 0.012, -5.3), Vector3(0.055, 0.008, 0.25), &"steel")
		ChunkDress.stain(self, x, -4.6, 2.2, 1.2)
	for az: float in [] if bare else [-7.8, -12.0]:
		var tip := Vector3(0, 0.012, az - 1.0)
		vbox(Vector3(0, 0, az), Vector3(0.20, 0.014, 1.94), &"paint_white")
		for side in [-1.0, 1.0]:
			vbar(tip, tip + Vector3(side * 0.62, 0, 0.65), 0.19, &"paint_white", 0.01)
	var zend := ZD
	var z := -14.8
	while z > zend + 1.0:
		vbox(Vector3(0, 0, z - 0.9), Vector3(0.14, 0.012, 1.8), &"paint_yellow")
		z -= 4.2
	for ex in [-3.7, 3.7]:
		vbox(Vector3(ex, 0, (ZA + zend) * 0.5), Vector3(0.1, 0.012, ZA - zend - 1.0), &"paint_white")

## Both decks feed into a brake inspection lane. Service aisles pass the hoist and the angled test station.
func _inspection_bay(y: float) -> void:
	_car(4.5, y, -44.8, PI, &"car_b", 3)                 # waiting bay at the inspection entrance
	# Charging stands flank the inspection lane without occupying the ramps or roller beds.
	for base: Vector3 in [Vector3(-4.52, y, -44.26), Vector3(6.88, y, -45.2)]:
		_prop_cols[_cols.size()] = true
		colbox(base, Vector3(0.84, 2.05, 0.61))
		prop("res://assets/models/oms_transit/charge_arch.glb", base)
		ChunkDress.contact(self, base, Vector3(1.09, 2.05, 0.8))
		for edge in [-0.338, 0.338]:
			vboxc(base + Vector3(edge, 1.763, 0.328), Vector3(0.066, 0.18, 0.013), &"lamp_cool_dim")
		ChunkDress.lane_x(self, base.z + 0.67, base.x - 0.83, base.x + 0.83, 0.115, y)
	var lift := Vector3(-6.5, y, -47.5)
	cover_col(lift, Vector3(1.9, 1.34, 4.4))
	Vehicle.place(self, lift + Vector3.UP * 0.44, PI, &"paint_green", 1)
	for side in [-1.0, 1.0]:
		var post: Vector3 = lift + Vector3.RIGHT * side * 1.65
		box(post, Vector3(0.36, 3.1, 0.42), &"panel_blue")
		vbox(post, Vector3(0.61, 0.12, 0.64), &"steel")
		vbox(post + Vector3.UP * 0.68, Vector3(0.38, 0.42, 0.44), &"hazard")
		for end in [-1.0, 1.0]:
			vbar(post + Vector3.UP * 0.36, lift + Vector3(side * 0.72, 0.36, end * 1.38), 0.22, &"steel", 0.15)
		vbox(lift + Vector3(side * 0.72, 0, 0), Vector3(0.44, 0.44, 4.36), &"steel_light")
		ChunkDress.lane(self, side * 2.5, -51.3, CHECK_IN, 0.11, y, &"paint_white")
		# Flush roller beds, with painted edges where cars enter the inspection lane.
		var bed := Vector3(side * 0.95, y, -47.5)
		vbox(bed, Vector3(0.86, 0.025, 2.2), &"trim")
		for i in 9:
			vbox(bed + Vector3(0, 0.025, i * 0.23 - 0.92), Vector3(0.76, 0.012, 0.12), &"steel_light")
		vbox(bed + Vector3(0, 0, 1.22), Vector3(0.86, 0.015, 0.12), &"paint_yellow")
	box(lift + Vector3.UP * 3.1, Vector3(3.76, 0.2, 0.5), &"steel")
	DressB.strip(self, lift + Vector3.UP * 3.02, 2.6, true, &"lamp_warm")
	anchor(lift + Vector3.UP * 3.0)
	light(lift + Vector3(1.0, 2.72, 0.35), 10.0, 1.65)
	# Light the waiting van from the inspection lane on either exit elevation.
	light(Vector3(1.8, y + 3.35, -47.3), 10.5, 2.3, Color(0.86, 0.93, 1.0))
	if not bare:
		_test_screen(y)
	ChunkDress.bay_window_cool(self, Vector3(WX, y + 2.12, -48), 5.2, 1.38, Vector3.LEFT, 2)
	ChunkDress.stain(self, lift.x, -44.5, 2.6, 1.5, y, true)
	slot(Vector3(-3.55, y, -48.6), &"flank")
	slot(Vector3(4.5, y, -48.0), &"ground")

## Angled screen of the brake test and the tool cart before it.
func _test_screen(y: float) -> void:
	var panel := Transform3D(Basis(Vector3.UP, PI / 6), Vector3(10.3, y, -47.6))
	boxx(panel.translated_local(Vector3(0, 1.4, 0)), Vector3(0.32, 2.8, 6.4), &"panel_green")
	for z in [-3.1, 0.0, 3.1]:
		vboxc(panel * Vector3(0, 1.42, z), Vector3(0.4, 2.84, 0.12), &"steel", panel.basis)
	for z in [-1.55, 1.55]:
		vboxc(panel * Vector3(-0.2, 1.65, z), Vector3(0.1, 0.86, 1.75), &"trim", panel.basis)
		vboxc(panel * Vector3(-0.26, 1.65, z), Vector3(0.04, 0.67, 1.6), &"glass_dark", panel.basis)
		vboxc(panel * Vector3(-0.22, 2.38, z), Vector3(0.14, 0.07, 2.2), &"lamp_cool_dim", panel.basis)
	prop_cover(Vector3(4.65, y, -49.5), &"tool_cart", Vector3(1.45, 1.1, 0.88))

## Maintenance access crosses above the down ramp. The outer wall and existing pier support the cantilever.
func _service_bridge() -> void:
	var a := Vector3(-3.76, 0, -15.45)
	var b := Vector3(-9.42, 1.3, -16.35)
	ramp(a, b, 2.1, &"steel_light", 0.21)
	var dir := (b - a).slide(Vector3.UP).normalized()
	var normal := dir.cross(Vector3.UP)
	var along := (b - a).normalized()
	var rail := Basis(normal, normal.cross(along), -along)
	# Square off the diagonal end before it meets the straight balcony edge.
	var landing := Transform3D(Basis(normal, Vector3.UP, -dir), b + dir * 0.26 - Vector3.UP * 0.1)
	boxx(landing, Vector3(2.1, 0.2, 0.52), &"steel_light")
	for s in [-1.0, 1.0]:
		var edge: Vector3 = normal * s
		vbar(a + edge, b + edge, 0.1, &"paint_yellow", 0.035)
		railing(a + edge, b + edge, false)
		_col_xf(Transform3D(rail, (a + b) * 0.5 + edge + Vector3.UP * 0.53), Vector3(0.07, 1.05, a.distance_to(b)), false)
		vbar(b + edge + Vector3.UP * 1.05, Vector3(-9.6, 2.35, -17.5 if s > 0 else -15.2), 0.06, &"steel")
	floor_(-WX, -9.6, -21.6, -13.6, b.y, &"steel_light", 0.24)
	railing(Vector3(-9.6, b.y, -13.6), Vector3(-9.6, b.y, -15.2))
	railing(Vector3(-9.6, b.y, -17.5), Vector3(-9.6, b.y, -21.6))
	railing(Vector3(-9.6, b.y, -13.6), Vector3(-WX, b.y, -13.6))
	if not _climb:
		railing(Vector3(-9.6, b.y, -21.6), Vector3(-11.5, b.y, -21.6))
	for z in [-14.0, -17.0, -21.2]:
		ChunkDress.ceiling_beam(self, -WX, -9.6, z, 1.06, 0.28)
		vbar(Vector3(-WX, -0.75, z), Vector3(-11.0, 0.83, z), 0.15, &"steel")
	# The diagonal return protects the switchgear while leaving a view of the central lane.
	var face := Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(-12.5, 2.6, -20.6))
	boxx(face, Vector3(2.82, 2.6, 0.18), &"panel_blue")
	vboxc(face.origin + Vector3.UP * 1.3, Vector3(2.9, 0.12, 0.32), &"steel", face.basis)
	for x in [-0.55, 0.55]:
		var body := Transform3D(face.basis, face * Vector3(x, -0.74, 0.31))
		boxx(body, Vector3(0.92, 1.12, 0.43), &"steel_light")
		vboxc(body * Vector3(0, 0.1, 0.225), Vector3(0.78, 0.74, 0.025), &"paint_green", face.basis)
		vboxc(body * Vector3(-0.2, 0.3, 0.245), Vector3(0.16, 0.07, 0.025), &"lamp_dim", face.basis)
		vboxc(body * Vector3(0.24, 0, 0.26), Vector3(0.05, 0.28, 0.08), &"trim", face.basis)
		vpipe(face * Vector3(x, -0.18, 0.22), face * Vector3(x, 1.25, 0.22), 0.055, &"steel_light")
	vboxc(face * Vector3(0, 1.18, 0.18), Vector3(1.7, 0.1, 0.2), &"lamp_warm", face.basis)
	slot(Vector3(-10.7, b.y, -18.8), &"flank")

func _booth() -> void:
	var yh := 4.2
	wall_x(-8.5, ZA, 0.0, 0, yh, [-3.0], &"concrete", 0.5, false)
	wall_z(ZA + 0.25, -WX, -8.5, 0, yh, [-11.0], &"concrete", 0.5, false)
	floor_(-WX, -8.25, ZA, 0, yh + 0.3, &"concrete_dark", 0.3)
	# door frames for the x wall (wall_x has none)
	for dz in [-4.5, -1.5]:
		box(Vector3(-8.5, 0, dz), Vector3(0.62, 3.5, 0.2), &"steel", false, false)
	box(Vector3(-8.5, 3.5, -3.0), Vector3(0.62, 0.2, 3.4), &"steel")
	# counter along the west wall + register + stool
	cover_col(Vector3(-12.82, 0, -3.0), Vector3(0.88, 1.05, 3.6))
	vbox(Vector3(-12.82, 0, -3.0), Vector3(0.84, 1.05, 3.6), &"wood")
	vbox(Vector3(-12.82, 1.05, -3.0), Vector3(0.88, 0.06, 3.7), &"steel_light")
	vbox(Vector3(-12.7, 1.1, -2.2), Vector3(0.45, 0.32, 0.4), &"cable")
	vboxc(Vector3(-12.7, 1.56, -2.2), Vector3(0.42, 0.3, 0.04), &"glass_dark")
	vbox(Vector3(-11.3, 0, -3.8), Vector3(0.1, 0.5, 0.1), &"steel")
	vbox(Vector3(-11.3, 0.5, -3.8), Vector3(0.44, 0.07, 0.44), &"paint_red")
	# booth wall strip lamp + notice board
	vbox(Vector3(-13.2, 1.5, -1.0), Vector3(0.06, 0.8, 1.2), &"paint_blue")
	vbox(Vector3(-13.2, 3.2, -3.0), Vector3(0.05, 0.1, 2.4), &"lamp_white")
	light(Vector3(-11.0, 3.6, -3.0), 8.0, 1.4)
	prop("res://assets/models/env/industrial/tool_chest.glb", Vector3(-12.85, 1.11, -4.5), 0.0)
	prop("res://assets/models/env/industrial/electrical_cabinet_wide.glb", Vector3(-10.0, 0, -0.75), 0.0)
	colbox(Vector3(-10.0, 0, -0.75), Vector3(0.92, 1.12, 0.43))

func _lift_shaft(c: Vector3) -> void:
	# cabin parked in the bay under the shaft hole (cover), frame posts through the hole to the ceiling
	cover_col(Vector3(c.x, 0, c.z), Vector3(2.4, 2.3, 2.4))
	vbox(Vector3(c.x, 0.15, c.z), Vector3(2.4, 2.15, 2.4), &"steel_light")
	vbox(Vector3(c.x, 0, c.z), Vector3(2.5, 0.2, 2.5), &"steel")
	vbox(Vector3(c.x, 2.25, c.z), Vector3(2.5, 0.12, 2.5), &"steel")
	vboxc(Vector3(c.x, 1.2, c.z + 1.21), Vector3(1.5, 1.7, 0.04), &"glass_dark")
	vboxc(Vector3(c.x, 1.2, c.z - 1.21), Vector3(1.5, 1.7, 0.04), &"glass_dark")
	vbox(Vector3(c.x, 2.37, c.z), Vector3(1.8, 0.06, 1.8), &"lamp_white")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px: float = c.x + sx * 1.62
			var pz: float = c.z + sz * 1.62
			colbox(Vector3(px, 0, pz), Vector3(0.22, 7.5, 0.22))
			vbox(Vector3(px, 0, pz), Vector3(0.22, 7.5, 0.22), &"steel")
			vbox(Vector3(px, 0, pz), Vector3(0.34, 0.12, 0.34), &"steel_light")
	# cross braces up the frame and a motor cap at the top
	for k in 5:
		var yy := 1.2 + k * 1.2
		vbar(Vector3(c.x - 1.62, yy, c.z - 1.62), Vector3(c.x + 1.62, yy, c.z - 1.62), 0.1, &"steel_light")
		vbar(Vector3(c.x - 1.62, yy, c.z + 1.62), Vector3(c.x + 1.62, yy, c.z + 1.62), 0.1, &"steel_light")
		vbar(Vector3(c.x - 1.62, yy, c.z - 1.62), Vector3(c.x - 1.62, yy, c.z + 1.62), 0.1, &"steel_light")
		vbar(Vector3(c.x + 1.62, yy, c.z - 1.62), Vector3(c.x + 1.62, yy, c.z + 1.62), 0.1, &"steel_light")
	vbox(Vector3(c.x, 6.7, c.z), Vector3(1.4, 0.7, 1.4), &"steel")
	vbar(Vector3(c.x - 0.2, 2.4, c.z), Vector3(c.x - 0.2, 6.7, c.z), 0.04, &"cable")
	vbar(Vector3(c.x + 0.2, 2.4, c.z), Vector3(c.x + 0.2, 6.7, c.z), 0.04, &"cable")
	light(Vector3(c.x, 3.6, c.z - 2.4), 9.0, 1.6, Color(0.8, 0.9, 1.0))

func _barrier(p: Vector3, yaw: float) -> void:
	var sw := absf(sin(yaw)) > 0.5
	cover_col(p, Vector3(0.44, 1.11, 1.57) if sw else Vector3(1.57, 1.11, 0.44))
	prop("res://assets/models/env/street/concrete_barrier.glb", p, yaw)

func _electric_cab(p: Vector3) -> void:
	colbox(p, Vector3(0.92, 1.12, 0.43))
	prop("res://assets/models/env/industrial/electrical_cabinet_wide.glb", p, PI * 0.5 if p.x < 0 else -PI * 0.5)

func _ceiling(z0: float, z1: float, yc: float) -> void:
	var zz := z0 - 2.5
	while zz > z1 + 1.0:
		if _climb:
			for side: float in [-1, 1]:
				vbox(Vector3(side * 9.1, yc - 1.0, zz), Vector3(8.8, 1.0, 0.7), &"concrete_dark")
		else:
			vbox(Vector3(0, yc - 1.0, zz), Vector3(27.0, 1.0, 0.7), &"concrete_dark")
			vbox(Vector3(0, yc - 1.05, zz), Vector3(27.0, 0.06, 0.8), &"concrete")
		for x: float in [-8.5, 8.5] if _climb else [-8.5, 0.0, 8.5]:
			DressB.strip(self, Vector3(x, yc - 1.13, zz), 1.9, true, &"lamp_warm" if x == 0 else &"lamp_cool")
		zz -= 5.5
	for gx: float in [-4.9, 4.9] if _climb else [-9.0, 0.0, 9.0]:
		vbox(Vector3(gx, yc - 0.8, (z0 + z1) * 0.5), Vector3(0.6, 0.8, absf(z0 - z1)), &"concrete_dark")

func _pipes() -> void:
	# Return both pipe pairs into the entry wall and the transfer header. Hangers sit below each beam.
	ChunkDress.ceiling_beam(self, -WX, WX, ZC, 7.5, 1.48, 0.3)
	for px in [-7.0, 6.5]:
		ChunkDress.pipe_collars(self, Vector3(px, 6.16, -0.5), Vector3(px, 6.16, ZC), 0.1, &"steel_light", 3.0)
		vpipe(Vector3(px + 0.4, 6.16, -0.5), Vector3(px + 0.4, 6.16, ZC), 0.06, &"pipe_brass")
		for i in 5:
			var zz := -2.5 - i * 5.5
			vbox(Vector3(px + 0.2, 6.0, zz), Vector3(0.82, 0.06, 0.12), &"trim")
			for off in [-0.17, 0.57]:
				vbar(Vector3(px + off, 6.06, zz), Vector3(px + off, 6.5, zz), 0.04, &"steel")
	if not _climb:
		DressB.beam_z(self, -1.5, ZC, -0.5, 7.5, 0.99)
		ChunkDress.cable_tray(self, Vector3(-1.5, 6.21, -0.5), Vector3(-1.5, 6.21, ZC), 0.5)
	light(Vector3(0, 5.8, -3.0), 14.0, 2.4, Color("ffbf8a"))
	light(Vector3(0, 4.65, -13.5), 12.5, 2.4, Color("ffb888"))
	light(Vector3(-10.6, 3.7, -13.5), 16.0, 2.5, Color(0.65, 0.8, 1.0))
	light(Vector3(-8.0, 0.6, -22.0), 13.0, 2.4)
	# Keep the downhill lane legible beneath the upper landing.
	light(Vector3(-9.5, 1.1, -32.0), 11.0, 2.1, Color(0.78, 0.89, 1.0))
	light(Vector3(7.0, 2.0, -20.0), 11.0, 2.2)
	light(Vector3(10.2, 5.4, -11.2), 14.0, 2.3, Color(0.7, 0.86, 1.0))
	light(Vector3(0, 5.8, -24.0), 15.0, 2.6, Color("ffd2a0"))
	light(Vector3(0, _ytop - 1.7, -35.5), 15.0, 2.6, Color(0.8, 0.9, 1.0))

## Repeat a single green wayfinding code from the first split to the actual door.
func _exit_markings(y: float) -> void:
	if bare:                                                       # the place has its own sign over the way out
		return
	for s: float in [-1, 1]:
		vbox(Vector3(1.82*s, y, -53.17), Vector3(0.10, 3.64, 0.095), &"lamp_green")
	vbox(Vector3(0,y+3.65,-53.18),Vector3(3.75,0.12,0.10),&"lamp_green")
	# Board of the EXIT letters half way, on two rods.
	vboxc(Vector3(0, 4.68, -26.05), Vector3(4.1 if _climb else 1.9, 1.05, 0.05), &"trim")
	for dx: float in [-0.7, 0.7]:
		drop(Vector3(dx, 5.19, -26.05), 4.0, 0.03, &"steel")
	light(Vector3(0,y+3.25,-51.8),6.5,1.45,Color("79ffce"))

func _build_extra_dynamic() -> void:
	for z: float in [] if bare else [-26, -53.04]:
		var sign := Label3D.new()
		sign.text = "EXIT   /   UP" if _climb and z > -30 else "EXIT"
		sign.font_size = 82
		sign.pixel_size = 0.0085
		sign.outline_size = 14
		sign.modulate = Color("acffce")
		sign.position = Vector3(0, 4.68 if z > -30 else (YT if _climb else 0.0) + 4.04, z)
		_dyn.add_child(sign)
