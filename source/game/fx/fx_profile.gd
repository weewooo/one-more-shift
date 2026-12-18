class_name FxProfile
extends Resource
## profile_hall defines the global look: tonemap, bloom, ambient occlusion, fog, auto exposure and colour grade (baked to a 3D LUT).
## Other biomes supply only ambient_tint, fog_density and vol_density.

@export var biome := &"hall"
@export_group("Tonemap")
@export var exposure := 1.0
@export var white := 6.0
@export var ambient_scale := 1.0            ## multiplies the room ambient (base value remembered in env meta), tames pale interiors
@export var ambient_tint := Color(1, 1, 1)  ## multiplies the room ambient colour: cool fill against a warm key
@export var agx_contrast := 1.25            ## AgX curve contrast (Godot default 1.25); higher = deeper blacks, punchier mids
@export_group("Key light")
@export var sun_energy_scale := 1.0         ## multiplies the scene's sun energy (base remembered in light meta)
@export var sun_tint := Color(1, 1, 1)      ## multiplies the sun colour (warm key)
@export var lamp_energy_scale := 1.0        ## multiplies every omni/spot light (lamps, fixtures)
@export var lamp_fog_energy := 1.0          ## omni/spot volumetric fog energy: lamp cones show in the haze
@export_group("Depth fog")
@export var fog_density := 0.0              ## exponential depth fog (cheap, all presets): atmospheric perspective
@export var fog_color := Color(0.6, 0.65, 0.72)
@export var fog_sun_scatter := 0.15
@export var fog_aerial := 0.3               ## 0..1 blends fog colour toward the sky behind
@export var fog_height := -2.0              ## height fog: denser below this world y
@export var fog_height_density := 0.0
@export_group("Bloom")
@export var glow_intensity := 0.35
@export var glow_threshold := 1.1          ## HDR luminance below which nothing blooms (keeps lit walls clean)
@export var glow_bloom := 0.0
@export var glow_strength := 1.0
@export_group("Occlusion")
@export var ssao_radius := 1.2
@export var ssao_intensity := 2.0
@export var ssao_detail := 0.5
@export var ssao_light_affect := 0.0       ## contact shading beneath directly lit cargo
@export var ssao_power := 1.5
@export var ssil_radius := 4.0
@export var ssil_intensity := 0.8
@export_group("Reflections")
@export var ssr_fade_in := 0.15
@export var ssr_fade_out := 2.0
@export var ssr_depth_tolerance := 0.2
@export var probe_intensity := 0.8
@export var probe_padding := 2.0
@export_group("Volumetric fog")
@export var vol_density := 0.008
@export var vol_albedo := Color(0.78, 0.84, 0.9)
@export var vol_emission := Color(0.02, 0.025, 0.03)
@export var vol_length := 48.0
@export var vol_anisotropy := 0.55          ## forward scattering: light shafts show when looking toward the sun
@export var vol_gi_inject := 0.0
@export var sun_fog_energy := 1.6           ## DirectionalLight3D.light_volumetric_fog_energy
@export_group("Auto exposure")
@export var ae_enabled := true
@export var ae_scale := 0.4
@export var ae_speed := 0.6
@export var ae_min_sensitivity := 60.0
@export var ae_max_sensitivity := 400.0
@export_group("Grade (baked to LUT)")
@export var grade_saturation := 1.08
@export var grade_contrast := 1.06
@export var grade_gamma := 1.0
@export var black_point := 0.0              ## lift: negative crushes shadows (deeper blacks), positive lifts them
@export var contrast_pivot := 0.5           ## contrast pivot; below 0.5 keeps bright mids while darkening shadows
@export var shadow_tint := Color(0.86, 0.95, 1.04)
@export var highlight_tint := Color(1.04, 1.0, 0.94)
@export var tint_strength := 0.5
