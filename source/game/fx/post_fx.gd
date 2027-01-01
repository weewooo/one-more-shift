class_name PostFx
extends RefCounted
## Applies an FxProfile (look) and FxQuality (cost) to the room's WorldEnvironment, camera attributes, sun, a reflection
## probe and the viewport (TAA / FSR2). Works in place on the existing Environment so world scripts keep their sky/ambient.

const PROBE_NAME := "FxReflectionProbe"
const MAX_PROBE_SIZE := Vector3(120.0, 40.0, 120.0)
## Render layer of every skinned body besides layer 1. Lets the sun shadow figures alone on integrated graphics.
const FIGURE_LAYER := 1 << 12
const FIGURE_SHADOW_DISTANCE := 32.0

static func apply(scene: Node, profile: FxProfile, q: FxQuality, post_enabled := true) -> Dictionary:
	var world := _find_world(scene)
	var bounds := scene_bounds(scene) if scene else AABB()
	var info := {"environment": false, "probe": false, "world": world, "bounds": bounds}
	if world == null:
		return info
	if world.environment == null:
		world.environment = Environment.new()
	var env := world.environment
	apply_environment(env, profile, q, post_enabled)
	world.camera_attributes = camera_attributes(profile, post_enabled, q)
	info["environment"] = true
	_apply_sun(scene, profile, q)
	apply_lights(scene, profile, q)
	info["probe"] = _apply_probe(scene, profile, q, bounds)
	_apply_engine_quality(q)
	return info

## Arena waves reuse one WorldEnvironment. Save the original indoor sky and
## light direction, then restore both when the next hall is enclosed.
## Fog colour and sky gradient belong to the biome or district profile (FxDirector blends them, see tint_sky).
static func daylight(world: WorldEnvironment, outside: bool, q: FxQuality) -> void:
	world.set_meta(&"daylight", outside)
	if not outside and not world.has_meta(&"indoor_air"):
		return
	var env := world.environment
	var sun: DirectionalLight3D
	for node in world.get_parent().get_children():
		if node is DirectionalLight3D:
			sun = node
			break
	if sun == null:
		return
	if not world.has_meta(&"indoor_air"):
		world.set_meta(&"indoor_air", [env.background_mode, env.sky, sun.rotation_degrees, sun.has_meta(&"fx_casts_shadows")])
	var base: Array = world.get_meta(&"indoor_air")
	var hall := preload("res://game/fx/data/profile_hall.tres")
	env.ambient_light_energy = float(env.get_meta(&"fx_ambient_base")) * hall.ambient_scale * (0.90 if outside else 1.0)
	env.fog_sky_affect = 0.12 if outside else 0.35
	sun.rotation_degrees = Vector3(-41, -29, 0) if outside else base[2]
	sun.shadow_enabled = (outside or bool(base[3])) and q.sun_shadows()
	shape_sun_shadow(sun, q)
	sun.shadow_contact_shadows_allow = q.contact_shadows and sun.shadow_enabled
	if not outside:
		env.background_mode = base[0]
		env.sky = base[1]
		return
	env.background_mode = Environment.BG_SKY
	if world.has_meta(&"outdoor_sky"):
		env.sky = world.get_meta(&"outdoor_sky")
		return
	var sky := Sky.new()
	var air := ProceduralSkyMaterial.new()
	air.sky_curve = 0.38
	air.sun_angle_max = 8.0
	sky.sky_material = air
	world.set_meta(&"outdoor_sky", sky)
	env.sky = sky

## Sky gradient and the unshaded skyline share the district hue. Repainting the sky refreshes its reflection map, so
## the caller passes stepped colours and equal ones cost nothing.
static func tint_sky(world: WorldEnvironment, top: Color, horizon: Color, ground: Color, haze: Color) -> void:
	if not world.has_meta(&"outdoor_sky"):
		return
	var air := (world.get_meta(&"outdoor_sky") as Sky).sky_material as ProceduralSkyMaterial
	if air.sky_top_color.is_equal_approx(top) and air.sky_horizon_color.is_equal_approx(horizon):
		return
	var hall := preload("res://game/fx/data/profile_hall.tres")
	air.energy_multiplier = hall.sky_energy
	air.sky_top_color = top
	air.sky_horizon_color = horizon
	air.ground_horizon_color = horizon
	air.ground_bottom_color = ground
	(ChunkMats.get_mat(&"skyline") as ShaderMaterial).set_shader_parameter(&"haze_density", hall.skyline_haze)
	for key: StringName in [&"skyline", &"skyline_ground", &"skyline_fog"]:
		(ChunkMats.get_mat(key) as ShaderMaterial).set_shader_parameter(&"haze_color", horizon if key == &"skyline_fog" else haze)

static func _find_world(scene: Node) -> WorldEnvironment:
	if scene == null:
		return null
	var list := scene.find_children("*", "WorldEnvironment", true, false)
	return list[0] as WorldEnvironment if not list.is_empty() else null

static func apply_environment(env: Environment, p: FxProfile, q: FxQuality, post_enabled := true) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = p.exposure
	env.tonemap_white = p.white
	env.tonemap_agx_contrast = p.agx_contrast
	if not env.has_meta(&"fx_ambient_base"):
		env.set_meta(&"fx_ambient_base", env.ambient_light_energy)
		env.set_meta(&"fx_ambient_color", env.ambient_light_color)
	env.ambient_light_energy = float(env.get_meta(&"fx_ambient_base")) * p.ambient_scale
	env.ambient_light_color = (env.get_meta(&"fx_ambient_color") as Color) * p.ambient_tint
	## depth / height fog: cheap atmospheric perspective on every preset (volumetric fog adds the shafts on top)
	env.fog_enabled = post_enabled and (p.fog_density > 0.0 or p.fog_height_density > 0.0)
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = p.fog_density
	env.fog_light_color = p.fog_color
	env.fog_sun_scatter = p.fog_sun_scatter
	env.fog_aerial_perspective = p.fog_aerial
	env.fog_sky_affect = 0.35
	env.fog_height = p.fog_height
	env.fog_height_density = p.fog_height_density
	# SDFGI swaps the ambient colour for traced bounce light, which left shade black in every interior.
	env.sdfgi_enabled = post_enabled and q.sdfgi and not p.flat_shade and env.background_mode != Environment.BG_CANVAS
	if env.sdfgi_enabled:
		env.sdfgi_use_occlusion = true
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = 0.2
		env.sdfgi_energy = 0.9
		env.sdfgi_read_sky_light = true
		env.ssil_enabled = false        ## SDFGI covers the bounce; SSIL on top double counts and costs
	env.glow_enabled = post_enabled and q.glow
	env.glow_intensity = p.glow_intensity
	env.glow_hdr_threshold = p.glow_threshold
	env.glow_bloom = p.glow_bloom
	env.glow_strength = p.glow_strength
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = post_enabled and q.ssao
	env.ssao_radius = p.ssao_radius
	env.ssao_intensity = p.ssao_intensity
	env.ssao_light_affect = p.ssao_light_affect
	env.ssao_power = p.ssao_power
	env.ssao_detail = p.ssao_detail + (1.0 if q.contact_shadows else 0.0)
	env.ssil_enabled = post_enabled and q.ssil and not env.sdfgi_enabled
	env.ssil_radius = p.ssil_radius
	env.ssil_intensity = p.ssil_intensity
	env.ssr_enabled = post_enabled and q.ssr
	env.ssr_max_steps = q.ssr_steps
	env.ssr_fade_in = p.ssr_fade_in
	env.ssr_fade_out = p.ssr_fade_out
	env.ssr_depth_tolerance = p.ssr_depth_tolerance
	env.volumetric_fog_enabled = post_enabled and q.volfog and not ("volfog" in FxPools.skip)
	env.volumetric_fog_density = p.vol_density
	env.volumetric_fog_albedo = p.vol_albedo
	env.volumetric_fog_emission = p.vol_emission
	env.volumetric_fog_length = p.vol_length
	env.volumetric_fog_anisotropy = p.vol_anisotropy
	env.volumetric_fog_gi_inject = p.vol_gi_inject
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.adjustment_enabled = post_enabled
	env.adjustment_brightness = 1.0 + q.brightness
	env.adjustment_color_correction = LutBuilder.build(p)

static func camera_attributes(p: FxProfile, post_enabled := true, q: FxQuality = null) -> CameraAttributesPractical:
	var ca := CameraAttributesPractical.new()
	if DisplayApplier.compatibility():
		return ca
	if q and q.dof and post_enabled:
		ca.dof_blur_far_enabled = true      ## far haze blur only: never blurs targets at combat range
		ca.dof_blur_far_distance = 45.0
		ca.dof_blur_far_transition = 35.0
		ca.dof_blur_amount = 0.05
	ca.auto_exposure_enabled = p.ae_enabled and post_enabled
	ca.auto_exposure_scale = p.ae_scale
	ca.auto_exposure_speed = p.ae_speed
	ca.auto_exposure_min_sensitivity = p.ae_min_sensitivity
	ca.auto_exposure_max_sensitivity = p.ae_max_sensitivity
	return ca

## The next picture sets the exposure at once instead of gliding there: the engine starts over when it is switched on.
static func adapt_now(attributes: CameraAttributes) -> void:
	if attributes != null and attributes.auto_exposure_enabled:
		attributes.auto_exposure_enabled = false
		attributes.auto_exposure_enabled = true

static func _apply_sun(scene: Node, p: FxProfile, q: FxQuality) -> void:
	for n in scene.find_children("*", "DirectionalLight3D", true, false):
		var sun := n as DirectionalLight3D
		if not sun.has_meta(&"fx_base_energy"):
			sun.set_meta(&"fx_base_energy", sun.light_energy)
			sun.add_to_group(&"fx_sun")
			sun.set_meta(&"fx_base_color", sun.light_color)
			sun.set_meta(&"fx_base_shadow", sun.directional_shadow_max_distance)
		_apply_shadows(sun, q)
		sun.light_energy = float(sun.get_meta(&"fx_base_energy")) * p.sun_energy_scale
		sun.light_color = (sun.get_meta(&"fx_base_color") as Color) * p.sun_tint
		sun.light_volumetric_fog_energy = p.sun_fog_energy if (q.volfog and q.light_shafts) else 0.0
		# Widen the existing filter on higher presets. Contact detail comes from nearby occlusion.
		sun.shadow_blur = 1.25 if q.shadow_filter >= 3 else 1.0
		## shadow distance scales the scene's own choice (arena 70 m, endless 100 m) by the preset (120 m = 1.0)
		sun.directional_shadow_max_distance = float(sun.get_meta(&"fx_base_shadow")) * q.shadow_distance / 120.0
		if sun.has_meta(&"fx_casts_shadows"):
			sun.shadow_enabled = q.sun_shadows()
		shape_sun_shadow(sun, q)

## Full quality: everything casts, in the cascades the scene chose. Figures only: one small map for the bodies nearby.
static func shape_sun_shadow(sun: DirectionalLight3D, q: FxQuality) -> void:
	var few := q.shadow_filter <= 0 and q.figure_shadows
	if not sun.has_meta(&"fx_shadow_mode"):
		if not few:
			return
		sun.set_meta(&"fx_shadow_mode", sun.directional_shadow_mode)
	sun.shadow_caster_mask = FIGURE_LAYER if few else 0xFFFFFFFF
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if few else int(sun.get_meta(&"fx_shadow_mode")) as DirectionalLight3D.ShadowMode
	if few:
		sun.directional_shadow_max_distance = FIGURE_SHADOW_DISTANCE

## Lamps and fixtures: energy grade, haze energy (visible cones), contact shadows. Called on scene load and for lights
## that stream in later (FxDirector watches node_added). Base values live in meta so re-applying never compounds.
static func apply_lights(root: Node, p: FxProfile, q: FxQuality) -> void:
	for n in root.find_children("*", "Light3D", true, false):
		apply_light(n as Light3D, p, q)

static func apply_light(l: Light3D, p: FxProfile, q: FxQuality) -> void:
	if l == null or l is DirectionalLight3D or l.has_meta(&"fx_skip") or p == null or q == null:
		return
	if not l.has_meta(&"fx_base_energy"):
		l.set_meta(&"fx_base_energy", l.light_energy)
		l.set_meta(&"fx_base_fog", l.light_volumetric_fog_energy)
	l.light_energy = float(l.get_meta(&"fx_base_energy")) * p.lamp_energy_scale
	l.light_volumetric_fog_energy = float(l.get_meta(&"fx_base_fog")) * p.lamp_fog_energy if q.light_shafts else 0.0
	_apply_shadows(l, q)

static func _apply_shadows(light: Light3D, q: FxQuality) -> void:
	# Remember only authored shadow casters, including lights added while shadows are off.
	if light.shadow_enabled:
		light.set_meta(&"fx_casts_shadows", true)
	if light.has_meta(&"fx_casts_shadows"):
		light.shadow_enabled = q.shadow_filter > 0
		light.shadow_contact_shadows_allow = q.contact_shadows

static func _apply_probe(scene: Node, p: FxProfile, q: FxQuality, box: AABB) -> bool:
	var old := scene.get_node_or_null(PROBE_NAME)
	if not q.reflection_probe:
		if old:
			old.queue_free()
		return false
	if box.size == Vector3.ZERO:
		return false
	var probe := old as ReflectionProbe
	if probe == null:
		probe = ReflectionProbe.new()
		probe.name = PROBE_NAME
		scene.add_child(probe)
	var size := (box.size + Vector3.ONE * p.probe_padding).min(MAX_PROBE_SIZE)
	probe.size = size
	probe.global_position = box.get_center()
	probe.interior = true
	probe.box_projection = true
	probe.intensity = p.probe_intensity
	# Reflections only. An interior probe would otherwise replace the ambient colour with its own capture.
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED if p.flat_shade else ReflectionProbe.AMBIENT_ENVIRONMENT
	probe.update_mode = ReflectionProbe.UPDATE_ONCE   ## static room: one capture, zero per-frame cost
	probe.max_distance = 0.0
	probe.cull_mask = 1
	return true

## Union of the visible meshes of a scene (rooms are static; computed once on load).
static func scene_bounds(scene: Node) -> AABB:
	var box := AABB()
	var first := true
	for n in scene.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.is_inside_tree() or not gi.visible:
			continue
		var b := gi.global_transform * gi.get_aabb()
		if b.size.length() > 400.0:
			continue
		box = b if first else box.merge(b)
		first = false
	return box

static func _apply_engine_quality(q: FxQuality) -> void:
	var ssao := [RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH]
	var ssil := [RenderingServer.ENV_SSIL_QUALITY_VERY_LOW, RenderingServer.ENV_SSIL_QUALITY_LOW, RenderingServer.ENV_SSIL_QUALITY_MEDIUM, RenderingServer.ENV_SSIL_QUALITY_HIGH]
	var level := clampi(q.ssao_quality, 0, 3)
	RenderingServer.environment_set_ssao_quality(ssao[level], true, 0.5, 2, 50.0, 300.0)      # full size cost 0.3 ms at 1440p, not visible in picture pairs
	RenderingServer.environment_set_ssil_quality(ssil[level], true, 0.5, 4, 50.0, 300.0)   # bounce light has no fine detail: half size on every level
	RenderingServer.environment_set_volumetric_fog_volume_size(q.volfog_size, q.volfog_depth)
	RenderingServer.environment_set_volumetric_fog_filter_active(true)
	var shadow := clampi(q.shadow_filter, 0, 5) as RenderingServer.ShadowQuality
	RenderingServer.directional_soft_shadow_filter_set_quality(shadow)
	RenderingServer.positional_soft_shadow_filter_set_quality(shadow)
	var few := q.shadow_filter <= 0 and q.figure_shadows
	var full := int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 4096))
	RenderingServer.directional_shadow_atlas_set_size(1024 if few else (full / 2 if shadow <= 1 else full), true)

## Pure benchmark presets only. DisplayApplier owns the live viewport, including independent MSAA.
## gfx_aa: 0 off, 1 FXAA, 2 TAA, 3 FSR 2 native AA, 4 SMAA, 5 MSAA 4x. gfx_upscaler: 0 bilinear, 1 FSR 1.0, 2 FSR 2.2.
## FSR 2 is temporal and replaces TAA; at render_scale 1 it acts as a high quality AA ("FSR 2 native AA").
static func apply_viewport(vp: Viewport, q: FxQuality) -> void:
	if DisplayApplier.compatibility():
		q = q.duplicate() as FxQuality
		q.aa_mode = 5 if q.aa_mode == 5 else 0
		q.upscaler = 0
	var fsr2 := q.aa_mode == 3 or q.upscaler == 2
	vp.msaa_3d = Viewport.MSAA_4X if q.aa_mode == 5 else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q.aa_mode == 1 else (Viewport.SCREEN_SPACE_AA_SMAA if q.aa_mode == 4 else Viewport.SCREEN_SPACE_AA_DISABLED)
	vp.use_taa = q.aa_mode == 2 and not fsr2
	var scale := 1.0 if q.aa_mode == 3 and q.upscaler != 2 else q.render_scale
	vp.scaling_3d_scale = scale
	if fsr2:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	elif q.upscaler == 1 and scale < 0.999:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.fsr_sharpness = lerpf(2.0, 0.0, clampf(q.sharpen, 0.0, 1.0))
	vp.anisotropic_filtering_level = clampi(q.anisotropy, 0, 4) as Viewport.AnisotropicFiltering
	vp.mesh_lod_threshold = q.lod_bias
