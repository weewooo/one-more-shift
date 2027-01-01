extends Node
## Dusk over Calder Freight. PostFx and FxDirector keep tonemap, LUT and glow. This owns the hour of the day (sun, sky, fog) and gives
## every zone its own mood: one strongly coloured shade, one warm counter-light. The mood follows the camera and blends in under a second.

const Plan := preload("res://game/world/zmap/zmap_data.gd")
const BIOME := &"street"
const SUN_ANGLE := Vector3(-46, 32, 0)       ## low sun from the south-east: walls throw 7 to 9 m of shadow
const SUN := Color("ffdfba")
const SUN_ENERGY := 2.9                      ## on top of the graded value
const SUN_REACH := 60.0
const EDGE := 0.35                           ## shadow edge, a drawn line instead of a gradient
const NIGHT := 0.4                            ## share of the air light left in a zone without lamps
const BLEND := 0.8                           ## seconds from one mood to the next
## zone: [shade, energy, haze, haze density]
const AIR := {
	&"court": [Color("7f94d0"), 2.38, Color("9d92b0"), 0.0018],
	&"street": [Color("7497cc"), 2.38, Color("969ac0"), 0.0020],
	&"dock": [Color("7ba4ba"), 2.38, Color("969db8"), 0.0020],
	&"rail": [Color("918ccc"), 2.38, Color("ad92a6"), 0.0022],
	&"canteen": [Color("6c9c98"), 0.43, Color("7f9c98"), 0.0010],
	&"hall": [Color("6288b8"), 0.43, Color("8099b0"), 0.0011],
	&"cold": [Color("8abfd8"), 0.52, Color("a4c8d6"), 0.0020],
	&"shed": [Color("4f948a"), 0.42, Color("6f8f88"), 0.0012],
	&"power": [Color("6a78c8"), 0.43, Color("868ab0"), 0.0011],
	&"boiler": [Color("8a66a8"), 0.46, Color("7d5f77"), 0.0020],
}
## zone: [strength of the small lamps, warm lamp, cool lamp, key light, key energy]
const LAMPS := {
	&"court": [0.56, Color("ffc98a"), Color("b9cdf5"), Color("ffd8a1"), 1.0],
	&"street": [0.56, Color("ffc27a"), Color("b9cdf5"), Color("ffd8a1"), 1.0],
	&"dock": [0.49, Color("ffc98a"), Color("b5e0f0"), Color("ffe2b8"), 1.0],
	&"rail": [0.49, Color("ffbe85"), Color("c4c3f7"), Color("ffd8b0"), 1.0],
	&"canteen": [0.29, Color("ffd08c"), Color("c6efe0"), Color("ffe0a8"), 16.2],
	&"hall": [0.29, Color("ffcf90"), Color("bcd8ff"), Color("ffe3b4"), 25.2],
	&"cold": [0.35, Color("dff4ff"), Color("a9e4ff"), Color("e6f8ff"), 19.8],
	&"shed": [0.29, Color("ffb866"), Color("ffd9a0"), Color("ffcf86"), 25.2],
	&"power": [0.29, Color("ffc27a"), Color("a8d4ff"), Color("ffdca8"), 25.2],
	&"boiler": [0.35, Color("ff9a55"), Color("ffc98a"), Color("ffc58a"), 18.0],
}
const SKY := preload("res://game/world/zmap/dusk_sky.gdshader")
var _map: Node3D
var _sky := Sky.new()
var _now: Array = []                 ## air on screen
var _wrote: Array = []                 ## air last written, to notice a new grade by FxDirector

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
	var material := ShaderMaterial.new()
	material.shader = SKY
	for tone: Array in [[&"low", "eab59c"], [&"mid", "a58fb6"], [&"top", "5a74b2"], [&"cloud", "7f7fae"]]:
		material.set_shader_parameter(tone[0], Color(tone[1]))
	_sky.radiance_size = Sky.RADIANCE_SIZE_64
	_sky.sky_material = material
	_tint_skyline()

## Zone under the camera, the last one while it is in none.
func _goal() -> Array:
	var eye := get_viewport().get_camera_3d()
	if eye != null:
		var p: Vector3 = _map.global_transform.affine_inverse() * eye.global_position
		_map.show_from(p)
		var id: StringName = _map.zone_at(Vector2(p.x, p.z))
		if id != &"":
			if not _map.zone_dark(id):
				return AIR[id]
			var night: Array = AIR[id].duplicate()
			night[1] *= NIGHT
			night[2] = (night[2] as Color).darkened(1.0 - NIGHT)
			return night
	return _now if not _now.is_empty() else AIR[Plan.START]

## Failing tubes and emergency lamps, only while their zone is live and near.
func _beat() -> void:
	var t := Time.get_ticks_msec() * 0.001
	for l: Light3D in get_tree().get_nodes_in_group(&"zmap_beat"):
		if not l.is_visible_in_tree():
			continue
		if not l.has_meta(&"beat_top") or absf(l.light_energy - float(l.get_meta(&"beat_last"))) > 0.0001:
			l.set_meta(&"beat_top", l.light_energy)      # first time, or graded anew
		var k := 1.0
		if l.get_meta(&"beat") == &"pulse":
			k = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 3.4 + l.position.x))
		else:
			var step := floorf(t * 14.0) + l.position.z
			var calm := fposmod(sin(floorf(t * 0.6) * 12.99 + l.position.x) * 437.5, 1.0) < 0.55
			k = 1.0 if calm or fposmod(sin(step * 78.2) * 4375.5, 1.0) < 0.5 else 0.08
		l.light_energy = float(l.get_meta(&"beat_top")) * k
		l.set_meta(&"beat_last", l.light_energy)

func _process(dt: float) -> void:
	_beat()
	for child in _map.get_parent().get_children():
		if child is WorldEnvironment and child.environment and child.environment.has_meta(&"fx_ambient_base"):
			_air(child, dt)
			return

func _air(world: WorldEnvironment, dt: float) -> void:
	var env := world.environment
	var fresh := _wrote.is_empty() or env.sky != _sky or not env.ambient_light_color.is_equal_approx(_wrote[0]) or not is_equal_approx(env.ambient_light_energy, _wrote[1])
	if fresh:
		_hour(world)
	var goal := _goal()
	if _now.is_empty():
		_now = goal.duplicate()
	elif not fresh and _now == goal:
		return
	var k := minf(1.0, dt / BLEND * 3.0)
	for i in 4:
		_now[i] = lerp(_now[i], goal[i], k)
	if (_now[0] as Color).is_equal_approx(goal[0]) and absf(_now[1] - goal[1]) < 0.002:
		_now = goal.duplicate()
	_wrote = _now.duplicate()
	env.ambient_light_color = _now[0]
	env.ambient_light_energy = _now[1]
	env.fog_light_color = _now[2]
	env.fog_density = _now[3]

## Sun and sky, again after every new grade of the scene.
func _hour(world: WorldEnvironment) -> void:
	var fx := get_node("/root/FxDirector")
	PostFx.daylight(world, true, fx.quality)
	fx.set_biome(BIOME, false)
	var env := world.environment
	env.sky = _sky
	env.fog_light_energy = 1.3
	for child in world.get_parent().get_children():
		if child is DirectionalLight3D:
			child.rotation_degrees = SUN_ANGLE
			child.light_color = SUN
			child.light_energy = float(child.get_meta(&"fx_base_energy", child.light_energy)) * SUN_ENERGY
			child.light_angular_distance = 0.0
			child.light_specular = 0.3
			child.shadow_blur = EDGE
			child.directional_shadow_max_distance = minf(child.directional_shadow_max_distance, SUN_REACH)
			if child.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS:
				child.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS   # one yard is small, two maps are sharp enough

## The distant blocks are unshaded and carry their own daylight haze. Own copies, the other modes keep theirs.
func _tint_skyline() -> void:
	for blocks: MeshInstance3D in [_map._sky_mi, _map._sky_towers]:
		for i in blocks.mesh.get_surface_count():
			var mat := blocks.mesh.surface_get_material(i).duplicate() as ShaderMaterial
			mat.set_shader_parameter(&"wall_color", Color("6f79ab"))
			mat.set_shader_parameter(&"haze_color", Color("c3a0ae"))
			mat.set_shader_parameter(&"haze_density", 0.0085)
			mat.set_shader_parameter(&"fog_color", Color("a58fb6"))
			blocks.set_surface_override_material(i, mat)

static var _panes: Texture2D

## Light through a high window: bright panes, dark bars, nothing between. Same pattern as the window that shaft() draws.
static func panes() -> Texture2D:
	if _panes == null:
		var img := Image.create(512, 512, false, Image.FORMAT_L8)
		for w in 3:
			for x in 3:
				for row in 2:
					if (w * 5 + x * 3 + row) % 11 != 4:       # one pane is boarded up
						img.fill_rect(Rect2i(26 + w * 160 + x * 46, 150 + row * 100, 40, 92), Color.WHITE)
		img.generate_mipmaps()
		_panes = ImageTexture.create_from_image(img)
	return _panes
