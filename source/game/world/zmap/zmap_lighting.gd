extends Node
## Dusk over Calder Freight, row "Zombie map, dusk" in docs/STYLE.md. PostFx and FxDirector keep tonemap, LUT, glow and
## sun. This sets the colour of the shade, the fog and the sky, after the shared outdoor setup has been applied.

const BIOME := &"street"
## Ambient. Shade is a flat blue-violet plane, never black. Hue of the guide (8f9fd0), paler: at full strength the whole
## frame turned blue.
const SHADE := Color("a3abc2")
const SHADE_ENERGY := 1.6
const HAZE := Color("6b7793")
const HAZE_DENSITY := 0.004
const ROSE := Color("a8757c")
const SKY := """
shader_type sky;
uniform vec3 haze : source_color;
uniform vec3 rose : source_color;
void sky() {
	float h = EYEDIR.y;
	vec3 col = mix(haze * 4.2, haze * 2.2, smoothstep(0.05, 0.8, h));
	COLOR = mix(col, rose * 2.0, smoothstep(0.0, 0.05, h) * (1.0 - smoothstep(0.09, 0.24, h)) * 0.8);
}
"""
var _map: Node3D
var _sky := Sky.new()

static func install(map: Node3D) -> void:
	var rig := new()
	rig.name = "Dusk"
	rig._map = map
	map._parts.add_child(rig)

func _ready() -> void:
	var fx := get_node_or_null("/root/FxDirector")
	if DisplayServer.get_name() == "headless" or fx == null or not fx.get("visuals"):
		set_process(false)
		return
	process_priority = 110       # after FxDirector has graded the scene at 100
	var shader := Shader.new()
	shader.code = SKY
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"haze", HAZE)
	material.set_shader_parameter(&"rose", ROSE)
	_sky.radiance_size = Sky.RADIANCE_SIZE_64
	_sky.sky_material = material
	_tint_skyline()

## FxDirector grades again after setting changes, so compare instead of applying once.
func _process(_dt: float) -> void:
	for child in _map.get_parent().get_children():
		if child is WorldEnvironment and child.environment and child.environment.has_meta(&"fx_ambient_base"):
			if child.environment.sky != _sky or not child.environment.ambient_light_color.is_equal_approx(SHADE) or not is_equal_approx(child.environment.ambient_light_energy, SHADE_ENERGY):
				_apply(child)

func _apply(world: WorldEnvironment) -> void:
	var fx := get_node("/root/FxDirector")
	PostFx.daylight(world, true, fx.quality)
	fx.set_biome(BIOME, false)
	var env := world.environment
	env.sky = _sky
	env.ambient_light_color = SHADE
	env.ambient_light_energy = SHADE_ENERGY
	env.fog_light_color = HAZE
	env.fog_light_energy = 1.2
	env.fog_density = HAZE_DENSITY
	for child in world.get_parent().get_children():
		if child is DirectionalLight3D:
			child.light_angular_distance = 0.0
			child.light_specular = 0.3

## The distant blocks are unshaded and carry their own daylight haze. Own copies, the other modes keep theirs.
func _tint_skyline() -> void:
	var blocks: MeshInstance3D = _map._sky_mi
	for i in blocks.mesh.get_surface_count():
		var mat := blocks.mesh.surface_get_material(i).duplicate() as ShaderMaterial
		mat.set_shader_parameter(&"wall_color", Color("7f89a0"))
		mat.set_shader_parameter(&"haze_color", HAZE.lightened(0.42))
		mat.set_shader_parameter(&"haze_density", 0.0075)
		mat.set_shader_parameter(&"fog_color", HAZE)
		blocks.set_surface_override_material(i, mat)
