class_name ChunkMats
extends RefCounted
## Materials shared by all chunks, one shared instance per key. Call warm() once on the main thread.
## Surfaces come from the painted kit (game/fx/painted, docs/PAINTED_TEXTURES.md): the colour here is the palette tone, the texture
## only adds brush strokes around it. Lamps, panes, cables, foliage and the distant skyline stay flat.

const SKYLINE := preload("res://assets/materials/skyline.gdshader")
const SOFT := preload("res://game/fx/painted/painted_soft.gdshader")
const SKYFOG := preload("res://assets/materials/skyline_fog.gdshader")

static var _m := {}

static func warm() -> void:
	if not _m.is_empty():
		return
	# key, kind, palette colour, roughness, strength of the strokes. Floors are calmer than what stands on them.
	# The concrete, lab and road tones include the darkening of the photos they had before, so the rooms keep their brightness.
	_painted(&"concrete", &"concrete", Color("7f8a88"), 0.79, 0.65)
	_painted(&"concrete_dark", &"concrete", Color("576867"), 0.81, 0.65)
	_painted(&"concrete_wet", &"concrete", Color("455757"), 0.68, 0.65)
	_painted(&"lab", &"tiles", Color("9cab99"), 0.72, 0.5, {"second": 0.55})
	_painted(&"asphalt", &"asphalt", Color("393c3a"), 0.85, 0.6)
	_painted(&"asphalt_patch", &"asphalt", Color("2f3233"), 0.86, 0.6)      # repairs and stains of a street: close to it, never paler
	# Yards and lots. The shapes laid on the tarmac (zmap_ground.gd) are its darker and paler neighbours.
	for row in [[&"tarmac", "6e7172", 0.88], [&"tarmac_new", "4f5458", 0.9], [&"tarmac_old", "87877f", 0.9], [&"tarmac_track", "5a5e62", 0.86],
			[&"tar", "22272b", 0.8]]:
		_painted(row[0], &"tarmac", Color(row[1]), row[2], 0.8, {"macro": 0.6})
	# Coloured grounds of the zombie map: loose stuff, and coats of floor paint with their worn-through tone.
	for row in [[&"dirt", &"soil", "8a6a4c", "5e4a3c"], [&"dirt_dark", &"soil", "57463f", "3c3438"], [&"ballast", &"gravel", "86624d", "5c463e"],
			[&"cinder", &"gravel", "45434b", "33323a"], [&"ash", &"soil", "646169", "4a4850"], [&"slab_pale", &"concrete_floor", "a7aca4", "7b827e"],
			[&"floor_red", &"concrete_plain", "75574f", "6b625e"], [&"floor_green", &"concrete_plain", "5b7d72", "7b8782"],
			[&"floor_blue", &"concrete_plain", "6f97a6", "93a8ae"], [&"floor_sand", &"concrete_plain", "a48a5c", "7b7466"],
			[&"floor_dark", &"concrete_plain", "3f4a50", "5b6467"], [&"floor_worn", &"concrete_plain", "878f8c", "747b78"],
			[&"meat", &"plaster", "c08a78", "a5594c"], [&"meat_fat", &"plaster", "d9c2a8", "c08a78"],
			[&"track_soft", &"concrete_plain", "666d6f", "585f62"],
			[&"rime", &"plaster", "d3e8ee", "a9cbd8"]]:
		_painted(row[0], row[1], Color(row[2]), 0.88, 0.7, {"tint2": Color(row[3])})
	# One wall colour per zone of the zombie map, dark roofs over all of them, burnt sheet metal.
	for row in [[&"wall_sand", "a8936c"], [&"wall_blue", "5a80a6"], [&"wall_green", "4c7462"], [&"wall_ice", "a9c9d2"], [&"wall_teal", "35828a"], [&"roof_dark", "33434c"], [&"burnt", "2d2a2e"]]:
		_painted(row[0], &"corrugated", Color(row[1]), 0.78, 0.75)
	_painted(&"wall_rose", &"plaster", Color("b07a68"), 0.88, 0.7)
	_painted(&"ceiling_dark", &"concrete_plain", Color("3d484c"), 0.9, 0.5)
	_painted(&"wall_dark", &"concrete_wall", Color("4c4650"), 0.86, 0.65)
	_painted(&"wall_plum", &"concrete_wall", Color("776a76"), 0.86, 0.65)
	_painted(&"tiles_red", &"tiles", Color("7a5a50"), 0.74, 0.5, {"second": 0.55})
	# Glazed wall tiles, drawn tile by tile (room_paint.gd).
	for row in [[&"glaze_teal", "3f8288"], [&"glaze_mid", "57989a"], [&"glaze_deep", "2b5f6b"], [&"glaze_pale", "9fc4c0"], [&"glaze_ivory", "d8d6c2"], [&"glaze_navy", "1c3145"]]:
		_painted(row[0], &"painted_steel", Color(row[1]), 0.6, 0.35)
	_painted(&"ring_canvas", &"canvas", Color("c9c2ab"), 0.9, 0.7)
	_painted(&"street_wet", &"tarmac", Color("4d6a78"), 0.4, 0.6, {"macro": 0.6})   # sky on a wet road
	_painted(&"flood", &"plaster", Color("20484a"), 0.34, 0.5)                    # standing water: flat and dark, no mirror
	_painted(&"wall_drowned", &"concrete_wall", Color("2f4a48"), 0.8, 0.7)         # wall that stood under water
	_painted(&"paint_coral", &"painted_steel", Color("d8796a"), 0.76, 0.45)
	_painted(&"bronze", &"painted_steel", Color("a8763c"), 0.62, 0.5, {"metal": 0.12})
	_painted(&"bronze_dark", &"painted_steel", Color("6f4d33"), 0.7, 0.5, {"metal": 0.1})
	_painted(&"tiles_teal", &"tiles", Color("2f7d80"), 0.7, 0.5, {"second": 0.55})
	_flat(&"ice", Color("8fd0e4"), 0.3, 0.0)
	_flat(&"spill", Color("7c3f22"), 0.4, 0.0)
	_painted(&"corrugated", &"corrugated", Color("788e90"), 0.72, 0.75, {"metal": 0.06})
	_painted(&"corrugated_rust", &"corrugated", Color("806e62"), 0.76, 0.75, {"metal": 0.04})
	_painted(&"panel_green", &"corrugated", Color("4f6a5f"), 0.72, 0.75)
	_painted(&"panel_blue", &"corrugated", Color("3f6875"), 0.72, 0.75)
	_painted(&"panel_sand", &"corrugated", Color("a18f71"), 0.72, 0.75)
	_painted(&"steel", &"painted_steel", Color("627879"), 0.68, 0.5, {"metal": 0.1})
	_painted(&"steel_light", &"painted_steel", Color("889d9c"), 0.68, 0.5, {"metal": 0.1})
	# What one walks on (chunk_base.gd floor_): plates of 1 x 2 m with seams and rivets, brush strokes of 1.6 m looked blown up on a deck.
	_painted(&"deck", &"sheet_metal", Color("627879"), 0.72, 0.35, {"metal": 0.08, "wall": &"painted_steel"})
	_painted(&"deck_light", &"sheet_metal", Color("81958f"), 0.74, 0.35, {"metal": 0.08, "wall": &"painted_steel"})
	_painted(&"rust", &"painted_steel", Color("895949"), 0.78, 0.7)
	_painted(&"brick", &"brick", Color("956d5d"), 0.82, 0.8)
	_painted(&"brick_dark", &"brick", Color("694f4a"), 0.84, 0.8, {"tint2": Color("6f6c66")})
	_painted(&"wood", &"wood_planks", Color("95704e"), 0.78, 0.85)
	# Weathered, but brown: the blue light in the shade (ambient tint of the profiles, up to 0.76 / 1 / 1.28 in the wood) takes a third of the red.
	# A grey-brown board is teal there, so wood, boards and bark carry more red than they should show.
	_painted(&"wood_old", &"wood_planks", Color("705842"), 0.86, 0.9)
	_painted(&"hazard", &"marking", Color("9a855a"), 0.75, 0.9)
	_painted(&"rubber", &"leather", Color("2c3941"), 0.84, 0.8)
	_painted(&"roof_gravel", &"gravel", Color("738585"), 0.86, 0.8)
	_painted(&"rock", &"rock", Color("818780"), 0.86, 0.9)
	_painted(&"rock_dark", &"rock", Color("566461"), 0.88, 0.9)
	_painted(&"earth", &"soil", Color("79634d"), 0.92, 0.9)
	# Steep faces of dark earth are trunks, posts and logs.
	_painted(&"earth_dark", &"forest_floor", Color("53463a"), 0.92, 0.9, {"wall": &"bark", "tint2": Color("475c40")})
	_painted(&"log", &"bark", Color("5f4632"), 0.92, 0.9, {"turn_wall": true, "turn_floor": true})   # lying trunks along x
	_painted(&"moss", &"grass", Color("708354"), 0.94, 0.8)
	_painted(&"moss_dark", &"grass", Color("475c40"), 0.95, 0.8)
	_flat(&"pine", Color("3f6052"), 0.87, 0.0)
	_flat(&"pine_dark", Color("294a40"), 0.91, 0.0)
	_painted(&"freight", &"painted_steel", Color.WHITE, 0.75, 0.5, {"vertex_tint": 1.0})
	_painted(&"drum_poly", &"painted_steel", Color("819c97"), 0.7, 0.4)
	_painted(&"packing_board", &"cardboard", Color("a88a65"), 0.86, 0.6)
	_painted(&"car_a", &"painted_steel", Color("496a79"), 0.68, 0.28)
	_painted(&"car_b", &"painted_steel", Color("874f46"), 0.68, 0.28)
	_painted(&"car_c", &"painted_steel", Color("697961"), 0.68, 0.28)
	_painted(&"paint_green", &"painted_steel", Color("4f6a5f"), 0.72, 0.45)
	_painted(&"paint_blue", &"painted_steel", Color("3f6875"), 0.72, 0.45)
	_painted(&"paint_red", &"painted_steel", Color("98433b"), 0.72, 0.42)
	_painted(&"paint_white", &"painted_steel", Color("cad1c4"), 0.74, 0.4)
	_painted(&"paint_yellow", &"painted_steel", Color("c59338"), 0.72, 0.4)
	_painted(&"sandstone", &"rock", Color("b08762"), 0.88, 0.9)                   # the dry canyon: lit warm, shaded violet
	_painted(&"sandstone_dark", &"rock", Color("8a604c"), 0.9, 0.9)
	_painted(&"sandstone_light", &"rock", Color("ccab82"), 0.88, 0.8)
	_painted(&"sand", &"soil", Color("b39267"), 0.93, 0.7)
	_painted(&"dry_grass", &"grass", Color("a08a52"), 0.94, 0.7)
	_painted(&"dry_dark", &"grass", Color("6f6a42"), 0.95, 0.7)
	_painted(&"plaster", &"plaster", Color("a89476"), 0.85, 0.75)
	_painted(&"plaster_house", &"plaster", Color("d2c598"), 0.86, 0.6, {"second": 0.2, "hue": 0.5, "tint2": Color("a89a78")})       # tenement courtyard, old ochre lime
	_painted(&"plaster_signal", &"plaster", Color("dbd0a6"), 0.86, 0.5, {"second": 0.15, "hue": 0.5})
	_painted(&"sheet_depot", &"corrugated", Color("b9b5a4"), 0.74, 0.7, {"tint2": Color("8d8776")})        # freight depot, pale enamelled sheet
	# Long folds at full strength read as wood grain on anything smaller than a tent, so cloth stays quiet and folds are modelled.
	_painted(&"canvas", &"canvas", Color("5d6a55"), 0.9, 0.5, {"second": 0.4})
	_painted(&"sack", &"cloth", Color("a5906a"), 0.9, 0.45, {"tile_m": 1.1, "second": 0.3, "tint2": Color("7f7058")})
	# Modelled props and hanging cloth (dress/prop_kit.gd), coloured by their vertices.
	_painted(&"prop_hard", &"painted_steel", Color.WHITE, 0.8, 0.4, {"vertex_tint": 1.0, "second": 0.15})
	# hue: the warm strokes of the texture turned grey sacking and car sheets red-brown in the shade.
	_painted(&"prop_cloth", &"cloth", Color.WHITE, 0.9, 0.35, {"vertex_tint": 1.0, "second": 0.12, "tile_m": 1.4, "hue": 0.2, "macro": 0.6})
	_painted(&"crane_yellow", &"painted_steel", Color("bd8236"), 0.8, 0.5)       # old machine enamel, with a rubbed tone beside it
	_painted(&"crane_worn", &"painted_steel", Color("8f6c42"), 0.88, 0.6)
	_painted(&"paint_ochre", &"painted_steel", Color("a08750"), 0.88, 0.45)        # worn hand-painted markings
	_painted(&"trim", &"painted_steel", Color("243e46"), 0.74, 0.5, {"metal": 0.05})
	_painted(&"trim_light", &"painted_steel", Color("788f91"), 0.7, 0.45, {"metal": 0.08})
	_flat(&"glass_dark", Color("1d3039"), 0.23, 0.06)
	_flat(&"puddle", Color("314c50"), 0.19, 0.0)
	_flat(&"cable", Color("19252e"), 0.72, 0.0)
	_grime(&"contact", 0.54, _contact_mask())
	_grime(&"grime", 0.11)
	_grime(&"grime_heavy", 0.17)
	# Generate the mipmapped masks once on the main thread, before worker builds.
	var dust := _patch_mask(false)
	_grime(&"stain", 0.23, dust)
	_grime(&"stain_heavy", 0.38, dust)
	# Trodden soil and moss, borders broken up by the strokes.
	for soft in [[&"soil_soft", &"soil", Color("79634d"), 0.92], [&"moss_soft", &"grass", Color("55694a"), 0.85], [&"sand_soft", &"soil", Color("cbb088"), 0.9]]:
		var ground := ShaderMaterial.new()
		ground.shader = SOFT
		ground.set_shader_parameter("tint", soft[2])
		ground.set_shader_parameter("mask", dust)
		ground.set_shader_parameter("cover", soft[3])
		PaintedMats.fill(ground, soft[1], {"strength": 0.85})
		ground.render_priority = {&"sand_soft": -3, &"soil_soft": -2, &"moss_soft": -1}[soft[0]]     # ground lies on ground, always in this order
		_m[soft[0]] = ground
	_flat(&"wet_film", Color(0.20, 0.22, 0.23, 0.68), 0.13, 0.0)
	var wet: StandardMaterial3D = _m[&"wet_film"]
	wet.albedo_texture = _patch_mask(true)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flat(&"pipe_brass", Color("7e6638"), 0.45, 0.8)
	_emit(&"lamp_warm", Color("ffd7a0"), 3.0)
	_emit(&"lamp_white", Color("dfeaff"), 2.6)
	_emit(&"lamp_red", Color("ff5a3c"), 2.4)
	_emit(&"lamp_dim", Color("f2cf98"), 0.4)
	_emit(&"lamp_cool", Color("bcdcff"), 2.8)
	_emit(&"pane_sun", Color("ffdfae"), 1.9)
	_emit(&"lamp_cool_dim", Color("b8d4f2"), 0.9)
	_emit(&"water_lit", Color("74cfc6"), 0.42)      # fish baths, lit from below
	_emit(&"lamp_rose", Color("ff9d92"), 1.6)
	_emit(&"melt", Color("ff7a2e"), 2.6)            # metal in the furnace throat
	_emit(&"lamp_green", Color("5cf0a0"), 2.2)
	_emit(&"pane_warm", Color("d7b78d"), 0.38)
	_emit(&"pane_cool", Color("afcde0"), 0.58)
	for key in [&"pane_warm", &"pane_cool"]:
		var glazing := _glazing_texture(key == &"pane_warm")
		var glass: StandardMaterial3D = _m[key]
		glass.albedo_texture = glazing
		glass.emission_texture = glazing
	preload("res://game/world/dress/prop_kit.gd").warm()
	var look := preload("res://game/fx/data/profile_hall.tres")
	if look.hard_wanted():
		harden(look.hard_edge)
	var sk := ShaderMaterial.new()
	sk.shader = SKYLINE
	_m[&"skyline"] = sk
	var gm := ShaderMaterial.new()
	gm.shader = SKYLINE
	gm.set_shader_parameter("ground", true)
	gm.set_shader_parameter("wall_color", Color(0.3, 0.29, 0.28))
	_m[&"skyline_ground"] = gm
	var hm := ShaderMaterial.new()
	hm.shader = SKYLINE
	hm.set_shader_parameter("hill", true)
	hm.set_shader_parameter("wall_color", Color(0.31, 0.37, 0.30))
	_m[&"skyline_hill"] = hm
	for far in [[&"skyline_meadow", Color(0.25, 0.27, 0.19)], [&"skyline_tree", Color(0.12, 0.23, 0.18)]]:
		var fm2 := hm.duplicate() as ShaderMaterial
		fm2.set_shader_parameter("wall_color", far[1])
		_m[far[0]] = fm2
	# Table mountains fade into warm dust, not into the blue haze of the city.
	var mesa := hm.duplicate() as ShaderMaterial
	mesa.set_shader_parameter("wall_color", Color(0.60, 0.37, 0.26))
	mesa.set_shader_parameter("haze_color", Color(0.76, 0.66, 0.64))
	mesa.set_shader_parameter("haze_density", 0.0075)
	_m[&"skyline_mesa"] = mesa
	var fm := ShaderMaterial.new()
	fm.shader = SKYFOG
	_m[&"skyline_fog"] = fm
	# Open world (game/world/open): the relay mast beam. The ground has its own shader (ow_ground.gdshader).
	var beam := StandardMaterial3D.new()
	beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.albedo_color = Color(0.55, 0.95, 1.0, 0.5)
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.disable_fog = true
	beam.disable_receive_shadows = true
	_m[&"ow_beam"] = beam
	PaintedSet.build(_m.values())

static func get_mat(key: StringName) -> Material:
	return _m.get(key, _m[&"concrete"])

static func keys() -> Array:
	return _m.keys()

## Palette colour of a key, whatever kind of material it has.
static func tint_of(key: StringName) -> Color:
	var m := get_mat(key)
	return (m as BaseMaterial3D).albedo_color if m is BaseMaterial3D else m.get_shader_parameter("tint")

static func _painted(key: StringName, kind: StringName, tint: Color, rough: float, strength: float, options := {}) -> void:
	var all := {"rough": rough, "strength": strength}
	all.merge(options, true)
	_m[key] = PaintedMats.make(kind, tint, all)

static func _flat(key: StringName, tint: Color, rough: float, metal: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = metal
	_m[key] = m

static func _emit(key: StringName, tint: Color, energy: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.emission_enabled = true
	m.emission = tint
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	_m[key] = m

## A broad, soft contact under a baseplate. No texture borders remain at the outer edge.
static func _contact_mask() -> Texture2D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p := (Vector2(x, y) - Vector2.ONE * 31.5).abs() / 31.5
			var edge := (p - Vector2.ONE * 0.52).max(Vector2.ZERO).length()
			image.set_pixel(x, y, Color(1, 1, 1, 1.0 - smoothstep(0.0, 0.47, edge)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

## One pane of painted glass, top of the picture = top of the pane. Cool: pale sky above, deep blue below, two slanting reflections with a crisp
## edge. Warm: a lit room behind it, brightest under its lamp, a dark sill of furniture. A flat pale board does not read as a window.
static func _glazing_texture(warm: bool) -> Texture2D:
	const N := 128
	var noise := FastNoiseLite.new()
	noise.frequency = 0.05
	var image := Image.create(N, N, false, Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			var u := (x + 0.5) / N
			var v := (y + 0.5) / N
			var stroke := 0.05 * noise.get_noise_2d(x * 0.4, y * 2.0)
			var c: Color
			if warm:
				var glow := clampf(1.0 - Vector2((u - 0.5) * 1.3, v - 0.28).length() * 1.25 + stroke, 0.0, 1.0)
				c = Color(0.34, 0.22, 0.18).lerp(Color(1.0, 0.96, 0.86), glow)
				if v > 0.8 - 0.1 * float(u > 0.56) - 0.05 * float(u < 0.2):
					c = c.lerp(Color(0.2, 0.15, 0.15), 0.75)
			else:
				c = Color(0.96, 1.0, 1.0).lerp(Color(0.24, 0.34, 0.42), smoothstep(0.05, 0.95, v + stroke))
				var slant := u + v * 0.55
				if (slant > 0.52 and slant < 0.74) or (slant > 0.8 and slant < 0.86):
					c = c.lerp(Color(0.95, 1.0, 1.0), 0.34)
			image.set_pixel(x, y, c)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

## Noise breaks up the waterline. The outer texels fade to zero even at peak noise.
static func _patch_mask(wet: bool) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.075
	noise.fractal_octaves = 3
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var n := noise.get_noise_2d(x, y)
			var a := 1.0 - smoothstep(0.06, 0.92, r + n * 0.17)
			if wet:
				a = 1.0 - smoothstep(0.51, 0.78, r + n * 0.32)
			image.set_pixel(x, y, Color(1, 1, 1, a * (1.0 - smoothstep(0.85, 1.0, r))))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func _grime(key: StringName, alpha: float, mask: Texture2D = null) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.045, 0.04, alpha)
	m.albedo_texture = mask
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_m[key] = m

## A/B look variant: one lit tone and one shade tone per plane. In toon diffuse the roughness is the width of the edge,
## so every mirror term goes too (a low roughness would otherwise reflect the room).
static func harden(edge: float) -> void:
	for key: StringName in _m:
		if _m[key] is ShaderMaterial and _m[key].shader == PaintedMats.SURFACE:
			PaintedMats.harden(_m[key], edge)
			continue
		var m := _m[key] as StandardMaterial3D
		if m == null or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or m.emission_enabled:
			continue
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		m.metallic = 0.0
		m.metallic_specular = 0.0
		m.roughness = edge
