extends ChunkLvl
## Straight 12 m lane chunks (6 m wide, zero rise) for split-level forks.
## variant: skybridge (glazed steel-truss bridge on the HIGH lane) | underpass (utility tunnel with trench + walkway on the LOW lane).

const L := 12.0
const DressB := preload("res://game/world/chunks/dress_b.gd")
const HVAC := preload("res://game/world/chunks/sw_hvac.gd")
const Street := preload("res://game/world/chunks/dress_c.gd")

func meta() -> Dictionary:
	var tags := PackedStringArray(["lane", "transit", "combat_room", "vroute"])
	tags.append("lane_high" if variant == "skybridge" else "lane_low")
	return {"biome": &"corridor", "weight": 0.9, "tags": tags}

func fx_biome() -> StringName:
	return &"hall" if variant == "skybridge" else &"tunnel"

func _layout() -> void:
	if variant == "skybridge":
		_bridge()
	else:
		_underpass()

## Real-prop cover (design system: no bare cubes): collision = the prop envelope.
func _crate_like(base: Vector3, size: Vector3, id: StringName) -> void:
	prop_cover(base, id, size)

# ---- skybridge ------------------------------------------------------------------------------------------------------
func _bridge() -> void:
	const H := 4.2
	set_bounds(-12, 12, YARD - 0.6, H + 0.5, -L, 0)
	entry(Vector3(0, 0, 0))
	exit_(Vector3(0, 0, -L))
	skyline(YARD - 34.0, 22.0)
	_roofs()
	# Solid portals at both ends. The door is narrower than the bridge and left a strip of open air beside it.
	for z: float in [-0.16, -L + 0.16]:
		wall_z(z, -3, 3, 0, H, [0.0], &"panel_blue", 0.3, false)
	# deck: grating slab on a deep truss
	floor_(-3, 3, -L, 0, 0, &"steel_light", 0.4)
	# Guide the baked exit edge through the next room's doorway. The full deck edge
	# cannot reliably connect to the narrower corridor mesh across the seam.
	for x in [-2.25, 2.25]:
		_nav_box(Transform3D(Basis.IDENTITY, Vector3(x, DOOR_H * 0.5, -L + 0.25)), Vector3(1.5, DOOR_H, 0.5))
	for sx in [-2.7, 2.7]:
		# truss: top/bottom chords + diagonals + posts (visual, the deck is the collision)
		vbar(Vector3(sx, -1.5, -0.2), Vector3(sx, -1.5, -L + 0.2), 0.16, &"steel", 0.16)
		vbar(Vector3(sx, -0.4, -0.2), Vector3(sx, -0.4, -L + 0.2), 0.14, &"steel", 0.2)
		for k in 8:
			# Terminate both diagonals on the chords, inside the connector planes.
			var pitch := (L - 0.4) / 8.0
			var z0 := -0.2 - k * pitch
			var joint := Vector3(sx, -0.4, z0 - pitch * 0.5)
			vbar(Vector3(sx, -1.5, z0), joint, 0.09, &"steel", 0.09)
			vbar(joint, Vector3(sx, -1.5, z0 - pitch), 0.09, &"steel", 0.09)
	for z in [-1.0, -3.5, -6.0, -8.5, -11.0]:
		vbar(Vector3(-2.7, -1.45, z), Vector3(2.7, -1.45, z), 0.2, &"steel", 0.12)
	# parapet (collision) + glazing with mullions up to the roof frame
	for sx in [-1.0, 1.0]:
		# One bay per side is a doorway onto the outside stair: west at the near end, east at the far end.
		var gate := 0 if sx < 0.0 else 5
		var spans := [[-0.25, -0.9 - gate * 1.7], [-2.6 - gate * 1.7, -L + 0.25]]
		for span in spans:
			var len_: float = span[0] - span[1]
			var mid: float = (span[0] + span[1]) * 0.5
			box(Vector3(sx * 2.7, 0, mid), Vector3(0.3, 1.1, len_), &"concrete")
			vbox(Vector3(sx * 2.7, 1.1, mid), Vector3(0.38, 0.08, len_), &"steel")
		vbox(Vector3(sx * 2.7, H - 0.15, -L * 0.5), Vector3(0.3, 0.3, L - 0.4), &"steel")
		for k in 7:
			var z := -0.9 - k * 1.7
			var beside := k == gate or k == gate + 1
			vbox(Vector3(sx * 2.7, 0.0 if beside else 1.1, z), Vector3(0.12, H - (0.15 if beside else 1.25), 0.12), &"steel")
			if sx < 0.0 and k == 3:
				# The switch pier stands here: solid wall instead of a window that leads nowhere.
				box(Vector3(-2.7, 1.1, z - 0.85), Vector3(0.24, H - 1.25, 1.6), &"panel_blue")
			elif k < 6 and k != gate:
				glass(Vector3(sx * 2.7, 2.55, z - 0.85), Vector3(0.1, 2.5, 1.5))
	# end portals (the lane starts/ends in the room's doorway)
	for z in [-0.15, -L + 0.15]:
		vbox(Vector3(-2.75, 0, z), Vector3(0.3, H, 0.3), &"steel")
		vbox(Vector3(2.75, 0, z), Vector3(0.3, H, 0.3), &"steel")
		vbox(Vector3(0, H - 0.5, z), Vector3(5.8, 0.5, 0.3), &"steel")
		vbox(Vector3(0, 3.5, z), Vector3(3.4, 0.1, 0.22), &"lamp_dim")
	# roof: portal ribs + a few smoked glass panes, sky between them
	for k in 6:
		var z := -1.0 - k * 2.0
		vbar(Vector3(-2.7, H - 0.2, z), Vector3(0, H + 0.25, z), 0.12, &"steel", 0.1)
		vbar(Vector3(0, H + 0.25, z), Vector3(2.7, H - 0.2, z), 0.12, &"steel", 0.1)
		if k % 2 == 0:
			vbar(Vector3(0, H + 0.25, z), Vector3(0, H + 0.25, z - 2.0), 0.12, &"steel", 0.12)
	vbox(Vector3(0, H - 0.1, -L * 0.5), Vector3(0.16, 0.12, L - 0.5), &"steel")
	for z in [-3.0, -9.0]:
		vbox(Vector3(0, H + 0.2, z), Vector3(4.0, 0.04, 1.7), &"glass_dark")
	# Cable inspection hatch opposite the live junction. The sill stays below the glazing.
	for z: float in [-5.0, -6.68]:
		var panel := Vector3(2.518, 0.56, z)
		vboxc(panel, Vector3(0.068, 0.83, 1.54), &"trim")
		vboxc(panel + Vector3.LEFT * 0.045, Vector3(0.04, 0.74, 1.44), &"panel_blue")
		for i in 5:
			vboxc(panel + Vector3(-0.078, -0.18 + i * 0.085, 0.21), Vector3(0.044, 0.046, 0.69), &"steel_light", Basis(Vector3.BACK, -0.28))
		vboxc(panel + Vector3(-0.08, 0.05, -0.43), Vector3(0.055, 0.18, 0.08), &"paint_yellow")
	# Upper lane power route follows the sill, leaving the glass breakable.
	for side: float in [-1, 1]:
		vboxc(Vector3(side * 2.53, 0.99, -6 + side * 0.95), Vector3(0.07, 0.08, 6.6), &"trim")
		for z: float in [-4.0, -6.0, -8.0]:
			vboxc(Vector3(side * 2.49, 0.99, z), Vector3(0.022, 0.048, 1.14), &"lamp_cool_dim")
	# Tool chest and long crate flank the utility pier.
	_crate_like(Vector3(-1.3, 0, -4.2), Vector3(1.3, 1.1, 0.8), &"tool_chest")
	_crate_like(Vector3(1.4, 0, -8.3), Vector3(1.8, 0.95, 0.8), &"crate_wood_long")
	box(Vector3(-2.35, 0, -7.0), Vector3(0.3, 3.0, 2.2), &"concrete_dark")
	hazard_scene(&"electric", Vector3(-2.0 + 0.225, 0, -7.0), PI * 0.5)
	for z in [-3.0, -6.0, -9.0]:
		vbox(Vector3(0, 0.002, z), Vector3(1.6, 0.01, 0.12), &"paint_yellow")
		light(Vector3(0, H - 0.6, z), 7.0, 1.2, Color(0.8, 0.9, 1.0))
		ChunkDress.cage_light(self, Vector3(0, H - 0.3, z), 0.0, &"lamp_white")
	for a in [-3.5, -8.5]:
		anchor(Vector3(0, H + 0.0, a))
	slot(Vector3(1.0, 0, -3.0), &"ground")
	slot(Vector3(-1.0, 0, -9.5), &"ground")
	slot(Vector3(0.6, 0, -6.0), &"flank")
	reverb(Vector3(0, 2, -6), Vector3(6, 4.4, L), &"small")

## Open roofs below and beside the bridge, with the city all around. Every window can be broken and jumped through; both
## roofs connect under the deck, and two outside stairs lead back up, one to each end.
const YARD := -4.0

func _roofs() -> void:
	floor_(-12, 12, -L, 0, YARD, &"concrete", 0.6)
	vbox(Vector3(0, YARD, -L * 0.5), Vector3(23, 0.02, L - 0.4), &"roof_gravel")
	for z: float in [-0.25, -L + 0.25]:
		# Lift core under each door. Beside it only a parapet, so the view stays open.
		box(Vector3(0, YARD, z), Vector3(6, -YARD - 0.4, 0.5), &"concrete_dark")
		for s: float in [-1, 1]:
			box(Vector3(7.5 * s, YARD, z), Vector3(9, 0.9, 0.4), &"concrete")
			vbox(Vector3(7.5 * s, YARD + 0.9, z), Vector3(9, 0.09, 0.52), &"trim_light")
	for s: float in [-1, 1]:
		box(Vector3(11.75 * s, YARD, -L * 0.5), Vector3(0.5, 0.9, L), &"concrete")
		vbox(Vector3(11.75 * s, YARD + 0.9, -L * 0.5), Vector3(0.62, 0.09, L), &"trim_light")
		Street.parapet_x(self, 11.5 * s, -s, -L + 0.5, -0.5, YARD)
		# Landing beside the open bay, stair down to the roof.
		var near := -2.75 if s < 0 else -L + 2.75
		var end := 0.0 if s < 0 else -L
		floor_(minf(2.9 * s, 6.1 * s), maxf(2.9 * s, 6.1 * s), minf(near, end), maxf(near, end), 0, &"steel_light", 0.3)
		var low := near + (-7.4 if s < 0 else 7.4)
		stairs(Vector3(4.6 * s, YARD, low), Vector3(4.6 * s, 0, near), 1.9, &"steel_light")
		var rim := end + signf(near - end) * 0.08
		railing(Vector3(6.05 * s, 0, near), Vector3(6.05 * s, 0, rim))
		railing(Vector3(2.95 * s, 0, rim), Vector3(6.05 * s, 0, rim))
		railing(Vector3(2.95 * s, 0, near), Vector3(3.6 * s, 0, near))
		railing(Vector3(5.6 * s, 0, near), Vector3(6.05 * s, 0, near))
		vbox(Vector3(2.86 * s, 0.004, (near + end) * 0.5 - s * 0.24), Vector3(0.3, 0.01, 1.5), &"paint_yellow")
		for px: float in [3.4, 5.8]:
			pillar(Vector3(px * s, YARD, lerpf(end, near, 0.2)), -YARD - 0.3, 0.2, &"steel")
		light(Vector3(5.0 * s, -1.3, -L * 0.5), 9.0, 1.5, Color("ffd8a1") if s < 0 else Color("b9d5ff"))
	for z: float in [-3.5, -8.5]:
		DressB.strip(self, Vector3(0, -0.46, z), 2.6, true, &"lamp_warm" if z > -6.0 else &"lamp_cool")
	# Roof plant as cover, different on each side.
	cover_col(Vector3(-9.2, YARD, -3.2), Vector3(2.4, 1.3, 1.6))
	HVAC.unit(self, Vector3(-9.2, YARD, -3.2), Vector3(2.4, 1.3, 1.6), &"paint_blue", 0.0)
	cover_col(Vector3(9.3, YARD, -8.9), Vector3(1.6, 1.25, 2.2))
	HVAC.unit(self, Vector3(9.3, YARD, -8.9), Vector3(1.6, 1.25, 2.2), &"paint_green", PI * 0.5)
	cover_col(Vector3(9.6, YARD, -3.0), Vector3(2.6, 2.2, 2.6))
	ChunkDress.water_tank(self, Vector3(9.6, YARD, -3.0), 1.25, 2.0, &"wood")
	prop_cover(Vector3(-1.4, YARD, -7.6), &"pallet_drums", Vector3(1.3, 1.1, 1.15))
	cover_col(Vector3(1.6, YARD, -4.2), Vector3(1.4, 1.0, 1.2))
	Street.crate(self, Vector3(1.6, YARD, -4.2), Vector3(1.4, 1.0, 1.2), true)
	Street.skylight(self, Vector3(-9.4, YARD, -8.6), 2.2, 1.5)
	colbox(Vector3(-9.4, YARD, -8.6), Vector3(2.2, 0.3, 1.5))
	ChunkDress.vent_stack(self, Vector3(-7.4, YARD, -11.0), 1.5, 0.2)
	ChunkDress.vent_stack(self, Vector3(-6.8, YARD, -11.1), 1.1, 0.17)
	ChunkDress.antenna(self, Vector3(11.0, YARD, -11.2), 5.0)
	Street.dish(self, Vector3(-10.8, YARD, -6.0), 0.7, 0.45)
	Street.deck_wear(self, -11.2, -3.2, -11.2, -0.8, YARD, 3.0, 0.7)
	Street.deck_wear(self, 3.2, 11.2, -11.2, -0.8, YARD, 7.0, 0.7)
	slot(Vector3(-6.6, YARD, -8.4), &"flank")
	slot(Vector3(6.9, YARD, -5.4), &"flank")
	anchor(Vector3(0, -0.6, -6.0))
	alt("roofs below")
	alt("windows")

# ---- underpass ------------------------------------------------------------------------------------------------------
func _underpass() -> void:
	const H := 4.0
	const TY := -1.2
	set_bounds(-3, 3, -2.0, H + 0.5, -L, 0)
	entry(Vector3(0, 0, 0))
	exit_(Vector3(0, 0, -L))
	floor_(-3, 3, -L, 0, H + 0.5, &"concrete_dark")
	wall_z(-0.25, -3, 3, 0, H, [0.0], &"concrete")
	wall_z(-L + 0.25, -3, 3, 0, H, [0.0], &"concrete")
	wall_x(-2.75, -L, 0, 0, H, [], &"concrete_wet")
	wall_x(2.75, -L, 0, 0, H, [], &"concrete_wet")
	# Close the exposed side below street level. The two flights end at
	# x = 2.4, leaving a 10 cm slot to the old wall. Stay outside both runs.
	box(Vector3(2.75, TY, -6.0), Vector3(0.5, -TY, 8.0), &"concrete_dark")
	for z: float in [-3.2, -8.8]:
		box(Vector3(2.45, TY, z), Vector3(0.1, -TY, 2.4), &"steel")
	for z: float in [-3.15, -8.85]:
		box(Vector3(-0.55, TY, z), Vector3(0.3, -TY - 0.5, 2.3), &"concrete_dark")
	# entry / exit plateaus at y 0, walkway (west) at y 0, trench (east) at y -1.2 with step-down / step-up flights
	floor_(-3, 3, -2.0, 0, 0, &"concrete")
	floor_(-3, 3, -L, -10.0, 0, &"concrete")
	floor_(-3, -0.4, -10.0, -2.0, 0, &"concrete")
	floor_(-0.4, 3, -7.6, -4.4, TY, &"concrete_wet", 0.5)
	stairs(Vector3(1.0, 0, -2.0), Vector3(1.0, TY, -4.4), 2.8, &"concrete")
	stairs(Vector3(1.0, TY, -7.6), Vector3(1.0, 0, -10.0), 2.8, &"concrete")
	# trench wall facing the walkway: curb, low rail with a step-down gap, shallow water + a deeper channel
	box(Vector3(-0.55, TY - 0.3, -6.0), Vector3(0.3, -TY + 0.3, 3.4), &"concrete")
	vbox(Vector3(-0.55, 0, -6.0), Vector3(0.38, 0.08, 3.4), &"steel")
	railing(Vector3(-0.4, 0, -4.4), Vector3(-0.4, 0, -5.2))
	railing(Vector3(-0.4, 0, -6.9), Vector3(-0.4, 0, -7.6))
	for z in [-5.55, -6.45]:
		vbox(Vector3(-0.4, 0.0, z), Vector3(0.14, 0.7, 0.14), &"paint_yellow")
	_sump(TY)
	alt("dry walkway")
	alt("drainage channel")
	ChunkDress.puddle(self, -1.7, -3.2, 1.6, 1.4, 0.0, 0.3)
	ChunkDress.puddle(self, -1.6, -9.0, 1.4, 1.2, 0.0, 0.6)
	# ribbed ceiling, pipes, trays, lights
	for z in [-1.0, -3.5, -6.0, -8.5, -11.0]:
		vbox(Vector3(0, H - 0.35, z), Vector3(5.5, 0.35, 0.35), &"concrete_dark")
		vbox(Vector3(-2.35, 0, z), Vector3(0.3, H - 0.3, 0.35), &"concrete_dark")
		vbox(Vector3(2.35, 0, z), Vector3(0.3, H - 0.3, 0.35), &"concrete_dark")
	ChunkDress.pipe_collars(self, Vector3(-1.9, H - 0.7, -0.4), Vector3(-1.9, H - 0.7, -L + 0.4), 0.14, &"steel_light", 2.4)
	ChunkDress.pipe_collars(self, Vector3(-1.5, H - 0.55, -0.4), Vector3(-1.5, H - 0.55, -L + 0.4), 0.07, &"pipe_brass", 2.4)
	ChunkDress.cable_tray(self, Vector3(1.9, H - 0.9, -0.4), Vector3(1.9, H - 0.9, -L + 0.4), 0.5)
	for z in [-3.0, -6.0, -9.0]:
		ChunkDress.cage_light(self, Vector3(0.3, H - 0.1, z), 0.0, &"lamp_white")
		light(Vector3(0.3, H - 0.6, z), 7.0, 1.3, Color(0.85, 0.95, 1.0))
	ChunkDress.valve(self, Vector3(-2.35, 2.2, -4.0))
	ChunkDress.valve(self, Vector3(-2.35, 2.2, -9.5))
	# Leave the west walkway unobstructed. Recess the chest against the east wall clear of both landings.
	prop_cover(Vector3(2.1, TY, -6.0), &"tool_chest", Vector3(0.7, 1.05, 1.2), 0.0, true)
	hazard_scene(&"electric", Vector3(-2.5 + 0.225, 0, -8.0), PI * 0.5)
	anchor(Vector3(0, H - 0.5, -3.5))
	anchor(Vector3(0, H - 0.5, -8.5))
	slot(Vector3(-1.5, 0, -2.6), &"ground")
	slot(Vector3(1.4, TY, -4.9), &"ground")
	slot(Vector3(-1.5, 0, -10.6), &"flank")
	slot(Vector3(0.9, 0, -10.8), &"ground")
	reverb(Vector3(0, 2, -6), Vector3(6, 4.4, L), &"tunnel")

## Keep the trench floor readable from the upper route. The drain, wet
## patches and tread inserts sit flush with the existing collision surfaces.
func _sump(bottom: float) -> void:
	var count := maxi(2, int(absf(bottom) / 0.22)) # same subdivision as ChunkBase.stairs
	for side: float in [-1, 1]:
		var lip := -6.0 + side * 4.0
		ChunkDress.hazard_edge(self, -0.36, 2.35, lip + side * 0.14, 0)
		for i in count:
			var y := bottom * (i + 0.5) / count
			var z := lip - side * (i * 2.4 / count + 0.075)
			vboxc(Vector3(1.0, y + 0.005, z), Vector3(2.66, 0.01, 0.082), &"paint_yellow")
			vboxc(Vector3(2.08, y + 0.008, z), Vector3(0.29, 0.015, 0.09), &"lamp_cool_dim")
		var at := Vector3(2.47, bottom, -6 + 1.1 * side)
		vbox(at, Vector3(0.06, -bottom, 0.32), &"trim")
		for j in 6:
			vbox(at + Vector3(-0.038, j * 0.2 + 0.04, 0), Vector3(0.022, 0.12, 0.245 if j % 2 == 0 else 0.12), &"paint_white")
	# Stained floor and a narrow removable screen replace a floating blue slab.
	ChunkDress.puddle(self, 0.13, -5.3, 0.62, 1.11, bottom)
	ChunkDress.puddle(self, 1.41, -6.89, 0.48, 0.74, bottom)
	var drain := Vector3(0.82, bottom, -6.0)
	vbox(drain, Vector3(0.67, 0.008, 3.14), &"trim")
	for dx: float in [-0.31, 0.31]:
		vbox(drain + Vector3.RIGHT * dx, Vector3(0.044, 0.026, 3.16), &"steel_light")
	for i in 21:
		vbox(drain + Vector3.BACK * (i - 10) * 0.15, Vector3(0.59, 0.022, 0.059), &"steel")
	# Keep the west bypass legible even when the lower stair is out of frame.
	vbox(Vector3(-0.86, 0.001, -6.0), Vector3(0.09, 0.01, 8.32), &"paint_white")
