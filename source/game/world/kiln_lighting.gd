extends Node3D
## Only the live compound grades its parent arena. Definition and navigation
## builds never enter the tree, so they allocate no lights or sky resources.

const DUSK := """
shader_type sky;
void sky() {
	vec3 d = EYEDIR;
	float h = max(0.0, d.y);
	float west = max(0.0, dot(d, normalize(vec3(-0.25, 0.21, -1.0))));
	float bank = smoothstep(0.08, 0.63, h + 0.038 * d.x);
	vec3 ash = mix(vec3(0.115, 0.103, 0.099), vec3(0.020, 0.032, 0.055), bank);
	vec3 ember = vec3(0.49, 0.108, 0.060) * (0.32 + 0.68 * west * west);
	vec3 sky = ash + ember * (1.0 - bank);
	COLOR = mix(sky, vec3(0.036, 0.028, 0.033), smoothstep(0.0, 0.25, -d.y));
}
"""

var _lamps: Array[SpotLight3D] = []
var _sky: Sky

static func install(room: ChunkLvl) -> void:
	# Keep the existing strip under the gantry, but neutralise its blue wash.
	for spec: Dictionary in room._dyn_specs:
		if spec.kind == &"light" and spec.pos == Vector3(0, 3.1, -19):
			spec.color = Color("c2c7d2")
			spec.energy = 1.48
			spec.range = 6.7
	var rig := new()
	rig.name = "KilnLighting"
	room.add_child(rig)

func _ready() -> void:
	var fx := get_node_or_null("/root/FxDirector")
	if DisplayServer.get_name() == "headless" or (fx != null and not fx.get("visuals")):
		set_process(false)
		return
	process_priority = 110 # After FxDirector's initial scene grade at 100.
	var shader := Shader.new()
	shader.code = DUSK
	var material := ShaderMaterial.new()
	material.shader = shader
	_sky = Sky.new()
	_sky.radiance_size = Sky.RADIANCE_SIZE_64
	_sky.sky_material = material
	# The centre pendants survive on both wires. Leave the broken eastern
	# fittings dark so that lit patches alternate with open floor.
	_pendant(-10.0, Color("ffc483"), Vector3(1.4, 0, -11.8))
	_pendant(-28.0, Color("ffab6d"), Vector3(-2.2, 0, -27.1))
	var settings := get_node_or_null("/root/GameSettings")
	if settings:
		settings.connect(&"changed", _on_setting)

func _pendant(z: float, tint: Color, target: Vector3) -> void:
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(0, 4.77, z)
	lamp.basis = Basis.looking_at(target - lamp.position, Vector3.UP)
	lamp.light_color = tint
	lamp.light_energy = 4.6
	lamp.spot_range = 9.5
	lamp.spot_attenuation = 0.79
	lamp.spot_angle = 51.0
	lamp.spot_angle_attenuation = 1.75
	lamp.light_specular = 0.42
	lamp.light_volumetric_fog_energy = 1.25
	add_child(lamp)
	_lamps.append(lamp)

func _on_setting(key: StringName) -> void:
	if String(key).begins_with("gfx_") or key == &"post_processing":
		set_process(true)

func _process(_delta: float) -> void:
	set_process(false)
	var arena := get_parent().get_parent()
	if arena == null:
		return
	var q := FxQuality.resolve()
	var low := FxQuality.preset_key() == "low"
	for child in arena.get_children():
		if child is WorldEnvironment and child.environment:
			_grade(child.environment)
		elif child is DirectionalLight3D:
			# Grazing backlight from the furnaces beyond the north windows.
			var sun := child as DirectionalLight3D
			sun.rotation_degrees = Vector3(-43, -157, 0)
			sun.light_color = Color("ffb690")
			sun.light_energy = 0.63 if q.shadow_filter > 0 else 0.34
			sun.light_specular = 0.38
			sun.shadow_enabled = q.shadow_filter > 0
			sun.shadow_contact_shadows_allow = q.contact_shadows
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if low else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = minf(q.shadow_distance, 48.0)
			sun.shadow_normal_bias = 0.65
			sun.shadow_bias = 0.035
	for lamp in _lamps:
		lamp.shadow_enabled = not low and q.shadow_filter > 0
		lamp.shadow_contact_shadows_allow = q.contact_shadows

func _grade(env: Environment) -> void:
	env.background_mode = Environment.BG_SKY
	env.sky = _sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9caecc")
	env.ambient_light_energy = 0.245
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# Keep the shared tone mapper, brightness controls and graphics toggles.
	# Dust adds separation to the far windows without obscuring close enemies.
	env.fog_light_color = Color("c78c79")
	env.fog_density = 0.0058
	env.fog_light_energy = 0.55
	env.fog_aerial_perspective = 0.13
	env.fog_sky_affect = 0.06
	env.fog_sun_scatter = 0.065
	env.volumetric_fog_density = 0.0026
	env.volumetric_fog_albedo = Color("d4a897")
	env.volumetric_fog_length = 49.0
	env.volumetric_fog_sky_affect = 0.10
