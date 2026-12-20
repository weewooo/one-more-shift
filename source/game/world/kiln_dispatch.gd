extends RefCounted
## East annex. The shop owns the shell, window cuts, gates and navigation.
## Keep the south approach and both window landings clear around the islands.
const SUPPLIES := "res://assets/models/oms_breakroom/"

static func build(c: ChunkBase) -> void:
	_structure(c)
	_watch_floor(c)
	_archive(c)
	_map_table(c)
	_reserve(c)

static func _spill(c: ChunkBase, p: Vector3, color: Color, radius: float, power: float) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = color
	light.light_energy = power
	light.omni_range = radius
	light.light_specular = 0.45
	light.distance_fade_enabled = true
	light.distance_fade_begin = 17
	light.distance_fade_length = 7
	c.add_child(light)

static func _nameplate(c: ChunkBase, text: String, p: Vector3, size: float) -> void:
	var words := Label3D.new()
	words.text = text
	words.font = UiStyle.head_font()
	words.font_size = 92
	words.pixel_size = size
	words.outline_size = 0
	words.position = p
	words.rotation.y = PI
	words.modulate = Color("efe2bc")
	c.add_child(words)

static func _structure(c: ChunkBase) -> void:
	# Glazed transoms above the rear portals. Both thresholds stay clear.
	for i in 5:
		var x := 2.45 + i * 1.53
		c.vbox(Vector3(x, 4.65, 23.74), Vector3(1.48, 2.3, 0.12), &"trim")
		c.vbox(Vector3(x, 4.76, 23.66), Vector3(1.29, 2.06, 0.06), &"pane_warm" if i != 3 else &"glass_dark")
		c.vbox(Vector3(x, 5.86, 23.61), Vector3(1.36, 0.085, 0.07), &"steel")
		for slat in 3:
			c.vbox(Vector3(x, 6.46 - 0.18 * slat, 23.55), Vector3(1.41, 0.09, 0.19), &"rust")
	for x: float in [1.32, 15.68]:
		c.vbox(Vector3(x, 3.64, 13.42), Vector3(0.25, 0.52, 12.8), &"paint_red")
		ChunkDress.pipe_collars(c, Vector3(x, 4.5, 7.08), Vector3(x, 4.5, 19.82), 0.086, &"pipe_brass")
		for z: float in [8.2, 13.75, 16.58]:
			c.vbox(Vector3(x, 0, z), Vector3(0.26, 7.95, 0.22), &"steel")
			c.vbox(Vector3(x, 0.44, z), Vector3(0.28, 0.51, 0.26), &"hazard")
	for z: float in [9.5, 15.3, 19.4]:
		ChunkDress.truss_span(c, 1.2, 15.8, z, 7.9, 1.15)
	# Hangers terminate at the light housing; the middle aisle has a clear view of the booth.
	for p: Vector3 in [Vector3(6, 3.65, 15.3), Vector3(11, 3.14, 15.3), Vector3(8, 4.25, 9.5)]:
		for side: float in [-1, 1]:
			var top := p + Vector3.RIGHT * side * 0.93
			c.vbar(top, Vector3(top.x, 6.81, top.z), 0.036, &"cable")
		c.vbox(p, Vector3(2.42, 0.18, 0.39), &"trim")
		c.vbox(p + Vector3.DOWN * 0.049, Vector3(2.19, 0.055, 0.28), &"lamp_warm")
		_spill(c, p + Vector3.DOWN * 0.27, Color("ffc384"), 5.8, 2.1)
	for x: float in [7.6, 9.4]:
		ChunkDress.lane(c, x, 8.3, 20.5, 0.075, 0, &"paint_yellow")
	for i in 3:
		ChunkDress.stain(c, 4.1 + 4.3 * i, 12.2 + i * 3.9, 4.5, 6.4, 0, true)
	_spill(c, Vector3(5.5, 4.7, 22.8), Color("ff9455"), 8.0, 2.4)
	for z: float in [10, 18.5]:
		_spill(c, Vector3(14.98, 3.19, z), Color("ff8050"), 5.6, 1.48)
	_spill(c, Vector3(2.04, 2.62, 12), Color("ecd3a6"), 4.7, 1.28)

static func _watch_floor(c: ChunkBase) -> void:
	# The raised booth is enclosed. Its solid underside leaves 3.8 m clearance.
	c.colbox(Vector3(13.1, 3.8, 21.85), Vector3(5.4, 3.95, 3.9))
	c.vbox(Vector3(13.1, 3.8, 21.85), Vector3(5.4, 1.12, 3.9), &"panel_green")
	c.vbox(Vector3(13.1, 4.92, 21.85), Vector3(5.4, 2.42, 3.9), &"glass_dark")
	c.vbox(Vector3(13.1, 7.34, 21.85), Vector3(5.4, 0.41, 3.9), &"steel")
	for y: float in [3.81, 4.86, 7.25]:
		c.vbox(Vector3(13.04, y, 21.81), Vector3(5.52, 0.14, 3.98), &"trim")
	for i in 3:
		var z := 20.57 + 1.27 * i
		c.vbox(Vector3(10.36, 5.03, z), Vector3(0.085, 2.1, 1.15), &"pane_warm" if i else &"glass_dark")
		for j in 4:
			c.vbox(Vector3(10.28, 6.91 - 0.17 * j, z), Vector3(0.12, 0.087, 1.2), &"steel_light")
		for row in 2:
			_monitor(c, Vector3(11.42 + i * 1.66, 5.58 + row * 1.09, 19.89), i + 3 * row)
	c.vbox(Vector3(13.06, 4.04, 19.81), Vector3(5.15, 0.77, 0.19), &"cable")
	_nameplate(c, "DISPATCH   /   09", Vector3(13.06, 4.42, 19.7), 0.0061)
	for x: float in [11.1, 15.1]:
		c.vbox(Vector3(x, 3.72, 21.82), Vector3(0.18, 0.09, 2.44), &"lamp_dim")
	_spill(c, Vector3(12.9, 4.8, 18.6), Color("bac6dc"), 6.7, 1.76)
	_spill(c, Vector3(13.5, 3.12, 22), Color("efa767"), 5.5, 1.55)

## Static camera silhouettes in the room mesh. No additional render targets.
static func _monitor(c: ChunkBase, p: Vector3, index: int) -> void:
	ChunkDress.bevel_box(c, p, Vector3(1.57, 0.99, 0.21), &"trim", 0.045)
	var screen := p + Vector3.FORWARD * 0.12
	c.vboxc(screen, Vector3(1.4, 0.8, 0.04), &"glass_dark" if index == 2 else &"pane_cool")
	c.vboxc(screen + Vector3(-0.58, -0.445, 0), Vector3(0.103, 0.03, 0.03), &"lamp_red" if index == 2 else &"lamp_green")
	if index == 2:
		return
	for i in 5:
		var rise := 0.12 + ((i + 2) * (index + 2) % 7) * 0.054
		c.vbox(screen + Vector3(-0.56 + i * 0.28, -0.39, -0.032), Vector3(0.254, rise, 0.025), &"trim")
	var bar := screen + Vector3(-0.44 + index * 0.16, -0.39, -0.06)
	c.vbox(bar, Vector3(0.055, 0.72, 0.024), &"cable")
	c.vbox(bar + Vector3.UP * 0.54, Vector3(0.47, 0.054, 0.024), &"cable")
	c.vbox(bar + Vector3.UP * 0.717, Vector3(0.067, 0.045, 0.04), &"lamp_red")

static func _archive(c: ChunkBase) -> void:
	# Back-to-back map drawers interrupt the sightline from the first shutter.
	var p := Vector3(6, 0, 15.25)
	var size := Vector3(2, 1.65, 2.5)
	c.colbox(p, size)
	ChunkDress.contact(c, p, size)
	c.vbox(p, Vector3(1.92, 1.56, 2.38), &"trim")
	ChunkDress.bevel_box(c, p + Vector3.UP * 1.59, Vector3(2, 0.12, 2.5), &"wood", 0.025)
	for s: float in [-1, 1]:
		for i in 2:
			for j in 4:
				var front := p + Vector3(-0.47 + i * 0.94, 0.29 + j * 0.35, 1.198 * s)
				c.vboxc(front, Vector3(0.9, 0.325, 0.056), &"paint_green" if i != j else &"rust")
				c.vboxc(front + Vector3(0, -0.035, s * 0.042), Vector3(0.28, 0.046, 0.052), &"steel_light")
				c.vboxc(front + Vector3(0, 0.083, s * 0.033), Vector3(0.18, 0.075, 0.013), &"packing_board")
		c.vbox(p + Vector3(s * 0.973, 0.33, 0), Vector3(0.028, 0.18, 2.36), &"paint_yellow")
		for i in 6:
			c.vbox(p + Vector3(s * 0.975, 1.03 + i * 0.055, 0), Vector3(0.034, 0.023, 1.23), &"steel")

static func _map_table(c: ChunkBase) -> void:
	var p := Vector3(11, 0, 15)
	var size := Vector3(2, 1.05, 5)
	c.colbox(p, size)
	ChunkDress.contact(c, p, size)
	c.vbox(p, Vector3(1.88, 0.94, 4.86), &"panel_sand")
	ChunkDress.bevel_box(c, p + Vector3.UP * 0.99, Vector3(2, 0.12, 5), &"wood", 0.025)
	for x: float in [10.05, 11.95]:
		for z: float in [12.6, 14.19, 15.81, 17.4]:
			c.vbox(Vector3(x, 0, z), Vector3(0.1, 0.95, 0.12), &"steel")
		c.vbox(Vector3(x, 0.11, 15), Vector3(0.095, 0.096, 4.88), &"rust")
	# Status track schematic under a smoked glass insert. The abandoned
	# coffee service stays on the short end opposite the radio.
	c.vbox(Vector3(11, 1.05, 15), Vector3(1.65, 0.027, 2.65), &"glass_dark")
	for i in 4:
		var a := Vector3(10.43 + i * 0.36, 1.081, 13.82)
		var b := a + Vector3.BACK * (0.4 + i * 0.18)
		c.vbar(a, b, 0.022, &"lamp_dim", 0.006)
		c.vbar(b, b + Vector3(0.23, 0, 0.28), 0.022, &"lamp_dim", 0.006)
		c.vbar(b + Vector3(0.23, 0, 0.28), a + Vector3(0.23, 0, 2.36), 0.022, &"lamp_dim", 0.006)
		c.vcyl(b, 0.041, 0.01, &"lamp_red" if i == 2 else &"lamp_green", 8)
	_supply(c, "coffee_pump", Vector3(11.45, 1.05, 13.11), -2.0)
	_supply(c, "lunchbox", Vector3(10.62, 1.05, 13.24), 0.36)
	_supply(c, "shift_radio", Vector3(11.24, 1.05, 16.91), -1.94)

static func _supply(c: ChunkBase, id: String, p: Vector3, yaw: float) -> void:
	var scene := load(SUPPLIES + id + ".glb") as PackedScene
	if not scene:
		return
	var model := scene.instantiate() as Node3D
	model.transform = Transform3D(Basis(Vector3.UP, yaw), p)
	c.add_child(model)
	var bounds := ChunkBase.model_aabb(model, Transform3D.IDENTITY)
	if bounds.has_volume():
		c.colbox(bounds.get_center() - Vector3.UP * bounds.size.y * 0.5, bounds.size)

static func _reserve(c: ChunkBase) -> void:
	# Keep the approach clear to the ammo pickup ray at (9, 1.35, 23.14).
	var base := Vector3(9, 0, 23.52)
	c.box(base, Vector3(1.34, 1.05, 0.52), &"wood")
	for x: float in [-0.56, 0.56]:
		c.vbox(base + Vector3.RIGHT * x, Vector3(0.096, 1.055, 0.55), &"rust")
	for i in 3:
		var tin := base + Vector3((i - 1) * 0.424, 1.05, 0)
		c.box(tin, Vector3(0.39, 0.37, 0.44), &"paint_green")
		c.vbox(tin + Vector3.UP * 0.32, Vector3(0.41, 0.057, 0.46), &"trim")
		c.vbox(tin + Vector3(0, 0.25, -0.23), Vector3(0.11, 0.087, 0.025), &"steel_light")
		for j in 3:
			c.vbox(tin + Vector3((j - 1) * 0.057, 0.057, -0.226), Vector3(0.029, 0.12, 0.011), &"pipe_brass")
	c.vbox(Vector3(9, 1.92, 23.73), Vector3(1.65, 0.58, 0.14), &"paint_red")
	_nameplate(c, "AMMO", Vector3(9, 2.21, 23.64), 0.0048)
	ChunkDress.cage_light(c, Vector3(9, 2.89, 23.58))
	_spill(c, Vector3(9, 2.68, 23), Color("ffcb8d"), 4.1, 1.63)
