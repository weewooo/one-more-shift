class_name ChunkMats
extends RefCounted
## Materials shared by all chunks: CC0 ambientCG PBR sets (assets/textures/pbr/*, see ASSET_LICENSES.md), triplanar in chunk space,
## anisotropic mipmapped sampling (no moire on long corridors and ceilings), one shared instance per key. Call warm() once on
## the main thread. Texel density: 2048 px per 1/scale metres (scale 0.3 -> 3.3 m tile -> ~615 px/m, 0.5 -> 1024 px/m).

const DIR := "res://assets/textures/pbr/%s/%s"
const SKYLINE := preload("res://assets/materials/skyline.gdshader")
const SKYFOG := preload("res://assets/materials/skyline_fog.gdshader")

static var _m := {}

static func warm() -> void:
	if not _m.is_empty():
		return
	# Large colour planes and shallow relief keep silhouettes readable at speed.
	# Neutral multipliers compensate for the source value of the matte slab and road textures.
	_pbr(&"concrete", "concrete", Color("afbfbc"), 0.79, 0.00, 0.24, 0.48)
	_pbr(&"concrete_dark", "concrete", Color("788f8e"), 0.81, 0.00, 0.24, 0.43)
	_pbr(&"concrete_wet", "concrete", Color("5f7878"), 0.62, 0.00, 0.24, 0.4)
	_pbr(&"lab", "lab", Color("c2d4d2"), 0.72, 0.00, 0.30, 0.28)
	_pbr(&"asphalt", "asphalt", Color("dfedf4"), 0.78, 0.00, 0.28, 0.5)
	_pbr(&"corrugated", "corrugated", Color("788e90"), 0.7, 0.16, 0.40, 0.38)
	_pbr(&"corrugated_rust", "corrugated", Color("806e62"), 0.75, 0.1, 0.40, 0.32)
	_pbr(&"steel", "steel", Color("627879"), 0.64, 0.26, 0.52, 0.17)
	_pbr(&"steel_light", "steel", Color("889d9c"), 0.62, 0.24, 0.46, 0.15)
	_pbr(&"rust", "rust", Color("895949"), 0.76, 0.16, 0.54, 0.24)
	_pbr(&"brick", "brick", Color("956d5d"), 0.79, 0.00, 0.48, 0.56)
	_pbr(&"brick_dark", "brick", Color("694f4a"), 0.81, 0.00, 0.48, 0.5)
	_pbr(&"wood", "wood", Color("957354"), 0.75, 0.00, 0.50, 0.31)
	_pbr(&"hazard", "hazard", Color("d0c0a3"), 0.67, 0.14, 0.50, 0.34)
	_pbr(&"rubber", "rubber", Color("2c3941"), 0.84, 0.00, 0.60, 0.28)
	_pbr(&"panel_green", "corrugated", Color("4f6a5f"), 0.71, 0.00, 0.40, 0.29)
	_pbr(&"panel_blue", "corrugated", Color("3f6875"), 0.71, 0.00, 0.40, 0.29)
	_pbr(&"panel_sand", "corrugated", Color("a18f71"), 0.71, 0.00, 0.40, 0.29)
	_pbr(&"roof_gravel", "gravel", Color("738585"), 0.83, 0.00, 0.48, 0.38)
	# Faceted spruce uses silhouette shading. The ground reuses one existing relief map at three scales.
	_flat(&"pine", Color("3f6052"), 0.87, 0.0)
	_flat(&"pine_dark", Color("294a40"), 0.91, 0.0)
	_pbr(&"rock", "gravel", Color("818780"), 0.81, 0.0, 0.145, 0.38)
	_pbr(&"rock_dark", "gravel", Color("566461"), 0.85, 0.0, 0.145, 0.34)
	_pbr(&"earth", "gravel", Color("79634d"), 0.90, 0.0, 0.32, 0.27)
	_pbr(&"earth_dark", "gravel", Color("4e463d"), 0.87, 0.0, 0.32, 0.31)
	_pbr(&"moss", "gravel", Color("708354"), 0.93, 0.0, 0.68, 0.19)
	_pbr(&"moss_dark", "gravel", Color("475c40"), 0.95, 0.0, 0.68, 0.23)
	_flat(&"freight", Color.WHITE, 0.73, 0.05)
	var freight: StandardMaterial3D = _m[&"freight"]
	freight.vertex_color_use_as_albedo = true
	_flat(&"drum_poly", Color("819c97"), 0.68, 0.0)
	_flat(&"packing_board", Color("a88a65"), 0.84, 0.0)
	_flat(&"car_a", Color("496a79"), 0.65, 0.08)
	_flat(&"car_b", Color("874f46"), 0.65, 0.08)
	_flat(&"car_c", Color("697961"), 0.65, 0.08)
	_flat(&"glass_dark", Color("1d3039"), 0.23, 0.06)
	_flat(&"puddle", Color("314c50"), 0.19, 0.0)
	_flat(&"paint_green", Color("4f6a5f"), 0.72, 0.05)
	_flat(&"paint_blue", Color("3f6875"), 0.72, 0.05)
	_flat(&"paint_red", Color("98433b"), 0.70, 0.05)
	_flat(&"paint_white", Color("cad1c4"), 0.73, 0.05)
	_flat(&"paint_yellow", Color("c59338"), 0.71, 0.04)
	_flat(&"cable", Color("19252e"), 0.72, 0.0)
	_flat(&"trim", Color("243e46"), 0.73, 0.12)
	_flat(&"trim_light", Color("788f91"), 0.65, 0.23)
	_grime(&"contact", 0.54, _contact_mask())
	_grime(&"grime", 0.11)
	_grime(&"grime_heavy", 0.17)
	# Generate the mipmapped masks once on the main thread, before worker builds.
	var dust := _patch_mask(false)
	_grime(&"stain", 0.23, dust)
	_grime(&"stain_heavy", 0.38, dust)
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
	_emit(&"lamp_cool_dim", Color("b8d4f2"), 0.9)
	_emit(&"lamp_green", Color("5cf0a0"), 2.2)
	_emit(&"pane_warm", Color("d7b78d"), 0.38)
	_emit(&"pane_cool", Color("afcde0"), 0.58)
	var glazing := _glazing_texture()
	for key in [&"pane_warm", &"pane_cool"]:
		var glass: StandardMaterial3D = _m[key]
		glass.albedo_texture = glazing
		glass.emission_texture = glazing
	var sk := ShaderMaterial.new()
	sk.shader = SKYLINE
	_m[&"skyline"] = sk
	var gm := ShaderMaterial.new()
	gm.shader = SKYLINE
	gm.set_shader_parameter("ground", true)
	gm.set_shader_parameter("wall_color", Color(0.3, 0.29, 0.28))
	_m[&"skyline_ground"] = gm
	var fm := ShaderMaterial.new()
	fm.shader = SKYFOG
	_m[&"skyline_fog"] = fm

static func get_mat(key: StringName) -> Material:
	return _m.get(key, _m[&"concrete"])

static func keys() -> Array:
	return _m.keys()

static func _tex(set_: String, file: String) -> Texture2D:
	var p := DIR % [set_, file]
	return load(p) as Texture2D if ResourceLoader.exists(p) else null

static func _base(m: StandardMaterial3D, scale: float) -> void:
	m.uv1_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3(scale, scale, scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

static func _pbr(key: StringName, set_: String, tint: Color, rough: float, metal: float, scale: float, normal: float) -> void:
	var m := StandardMaterial3D.new()
	_base(m, scale)
	if set_ == "brick":
		# The 2048 x 1024 brick scan has a 2:1 aspect ratio on vertical walls.
		m.uv1_scale = Vector3(scale, scale * 2.0, scale)
	m.albedo_color = tint
	if set_ in ["hazard", "concrete", "asphalt", "lab"]:
		m.albedo_texture = _tex(set_, "color.jpg")
	m.roughness = rough
	m.metallic = metal
	var nt := _tex(set_, "normal.jpg")
	if nt:
		m.normal_enabled = true
		m.normal_texture = nt
		m.normal_scale = normal
	_m[key] = m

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

## Dust collects near the frame and leaves vertical streaks on the glass.
static func _glazing_texture() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.16
	var image := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var edge := mini(mini(x, 63 - x), mini(y, 63 - y))
			var light := 0.60 + 0.33 * smoothstep(0.0, 9.0, edge)
			light += 0.22 * noise.get_noise_2d(x, y * 0.2) + 0.08 * noise.get_noise_2d(x, y)
			image.set_pixel(x, y, Color(light, light, light))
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
