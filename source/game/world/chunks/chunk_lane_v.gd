extends ChunkLvl
## Straight 12 m lane chunks (6 m wide, zero rise) for split-level forks.
## variant: skybridge (glazed steel-truss bridge on the HIGH lane) | underpass (utility tunnel with trench + walkway on the LOW lane).

const L := 12.0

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
	set_bounds(-3, 3, -1.8, H + 0.5, -L, 0)
	entry(Vector3(0, 0, 0))
	exit_(Vector3(0, 0, -L))
	skyline(-8.0)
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
			var z0 := -0.4 - k * 1.5
			vbar(Vector3(sx, -1.5, z0), Vector3(sx, -0.4, z0 - 0.75), 0.09, &"steel", 0.09)
			vbar(Vector3(sx, -0.4, z0 - 0.75), Vector3(sx, -1.5, z0 - 1.5), 0.09, &"steel", 0.09)
	for z in [-1.0, -3.5, -6.0, -8.5, -11.0]:
		vbar(Vector3(-2.7, -1.45, z), Vector3(2.7, -1.45, z), 0.2, &"steel", 0.12)
	# parapet (collision) + glazing with mullions up to the roof frame
	for sx in [-1.0, 1.0]:
		box(Vector3(sx * 2.7, 0, -L * 0.5), Vector3(0.3, 1.1, L - 0.5), &"concrete")
		vbox(Vector3(sx * 2.7, 1.1, -L * 0.5), Vector3(0.38, 0.08, L - 0.4), &"steel")
		vbox(Vector3(sx * 2.7, H - 0.15, -L * 0.5), Vector3(0.3, 0.3, L - 0.4), &"steel")
		for k in 7:
			var z := -0.9 - k * 1.7
			vbox(Vector3(sx * 2.7, 1.1, z), Vector3(0.12, H - 1.25, 0.12), &"steel")
			if k < 6:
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
	# cover: kiosk + planter, utility pier with a lash target
	_crate_like(Vector3(-1.3, 0, -4.2), Vector3(1.3, 1.1, 0.8), &"tool_chest")
	_crate_like(Vector3(1.4, 0, -8.3), Vector3(1.8, 0.95, 0.8), &"crate_wood_long")
	box(Vector3(-2.35, 0, -7.0), Vector3(0.3, 3.0, 2.2), &"concrete_dark")
	hazard_scene(&"electric", Vector3(-2.0 + 0.225, 0, -7.0), PI * 0.5)
	for z in [-3.0, -6.0, -9.0]:
		vbox(Vector3(0, 0.04, z), Vector3(1.6, 0.01, 0.12), &"paint_yellow")
		light(Vector3(0, H - 0.6, z), 7.0, 1.2, Color(0.8, 0.9, 1.0))
		ChunkDress.cage_light(self, Vector3(0, H - 0.3, z), 0.0, &"lamp_white")
	for a in [-3.5, -8.5]:
		anchor(Vector3(0, H + 0.0, a))
	slot(Vector3(1.0, 0, -3.0), &"ground")
	slot(Vector3(-1.0, 0, -9.5), &"ground")
	slot(Vector3(0.6, 0, -6.0), &"flank")
	reverb(Vector3(0, 2, -6), Vector3(6, 4.4, L), &"small")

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
	vbox(Vector3(1.2, TY + 0.08, -6.0), Vector3(3.4, 0.05, 3.4), &"puddle")
	vbox(Vector3(1.2, TY - 0.02, -6.0), Vector3(0.8, 0.04, 3.4), &"puddle")
	for sx in [0.2, 2.2]:
		vbox(Vector3(sx, TY, -6.0), Vector3(0.12, 0.05, 3.4), &"concrete_dark")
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
