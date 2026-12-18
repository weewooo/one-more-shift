class_name ViewmodelLight
extends Node3D
## Camera-attached key / fill / rim lights that only reach the viewmodel render layer (light cull_mask), plus the
## ambient + minimum fill pushed into every viewmodel material (viewmodel.gdshader renders without scene ambient/sky
## reflection so steel never mirrors a pale sky). Intensity follows a cheap local light estimate (environment ambient,
## nearby lamps, sun at the camera) and how much bright sky / sunlit surface fills the view (auto exposure darkens then),
## so the weapon stays readable when backlit and never glows in a dark room. Child of the weapon view; follows the camera.
const TUNING := "res://game/data/weapons/viewmodel_light.tres"

var tuning: ViewmodelLightTuning
var key := OmniLight3D.new()
var fill := OmniLight3D.new()
var rim := OmniLight3D.new()
var lum := 0.7          ## smoothed local luminance estimate
var bright := 0.0       ## smoothed bright share of the view (0..1)
var tint := Color(1, 1, 1)
var _target_lum := 0.7
var _target_bright := 0.0
var _target_tint := Color(1, 1, 1)
var _timer := 0.0
var _layer_timer := 0.0
var _lights: Array[Light3D] = []

func _init() -> void:
	name = &"ViewmodelLight"
	tuning = load(TUNING) as ViewmodelLightTuning
	if tuning == null:
		tuning = ViewmodelLightTuning.new()
	for l in [key, fill, rim] as Array[OmniLight3D]:
		l.set_meta(&"fx_skip", true)            ## PostFx lamp grading leaves the rig alone
		l.light_cull_mask = tuning.mask()
		l.shadow_enabled = false
		l.light_bake_mode = Light3D.BAKE_DISABLED
		l.light_volumetric_fog_energy = 0.0
		l.omni_range = tuning.light_range
		l.omni_attenuation = tuning.attenuation
		add_child(l)
	fill.light_specular = 0.0
	rim.light_specular = 0.35
	key.light_specular = 0.6

func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 100                      ## after the camera rig moved this frame
	key.position = tuning.key_pos
	fill.position = tuning.fill_pos
	rim.position = tuning.rim_pos
	key.light_color = tuning.key_color
	fill.light_color = tuning.fill_color
	rim.light_color = tuning.rim_color
	get_tree().node_added.connect(_on_node_added)
	for n in get_tree().root.find_children("*", "Light3D", true, false):
		_on_node_added(n)
	_apply_layers()
	_apply(1.0)

func _on_node_added(n: Node) -> void:
	var host := get_parent()
	if n is Light3D and not n.has_meta(&"fx_skip") and not (host != null and host.is_ancestor_of(n)):
		_lights.append(n as Light3D)

## Every GeometryInstance under the weapon view goes on the viewmodel layer (meshes spawned later by other scripts too).
func _apply_layers() -> void:
	var host := get_parent()
	if host == null:
		return
	for n in host.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).layers = tuning.mask()

func _process(dt: float) -> void:
	var host := get_parent() as Node3D
	var on := host == null or host.is_visible_in_tree()
	for l in [key, fill, rim] as Array[OmniLight3D]:
		l.visible = on
	if not on:
		return                                  ## holstered view: its rig is dark and leaves the materials alone
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		global_transform = cam.global_transform
	_layer_timer -= dt
	if _layer_timer <= 0.0:
		_layer_timer = 0.5
		_apply_layers()
	_apply(1.0 - exp(-tuning.smooth * dt))

func _apply(k: float) -> void:
	lum = lerpf(lum, _target_lum, k)
	bright = lerpf(bright, _target_bright, k)
	tint = tint.lerp(_target_tint, k)
	var s := tuning.rig_scale(lum, bright)
	key.light_energy = tuning.key_energy * s
	fill.light_energy = tuning.fill_energy * s
	rim.light_energy = tuning.rim_energy * s
	ViewMaterials.set_lighting(tuning.ambient(lum, tint), tuning.floor_for(bright))

func _physics_process(dt: float) -> void:
	_timer -= dt
	if _timer > 0.0 or not key.visible:
		return
	_timer = tuning.interval
	var cam := get_viewport().get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		return
	_estimate(cam)

## Local luminance + tint at the camera and the bright share of five view rays.
func _estimate(cam: Camera3D) -> void:
	var p := cam.global_position
	var total := Vector3.ZERO
	var env := cam.environment if cam.environment != null else cam.get_world_3d().environment
	if env != null and env.ambient_light_source != Environment.AMBIENT_SOURCE_DISABLED:
		var c := env.ambient_light_color * env.ambient_light_energy
		total += Vector3(c.r, c.g, c.b)
	var space := cam.get_world_3d().direct_space_state
	var to_sun := Vector3.ZERO
	var sun_col := Color.BLACK
	var i := _lights.size() - 1
	while i >= 0:
		var l := _lights[i]
		if not is_instance_valid(l) or not l.is_inside_tree():
			_lights.remove_at(i)
			i -= 1
			continue
		i -= 1
		if not l.is_visible_in_tree() or l.light_energy <= 0.0:
			continue
		var c := l.light_color * l.light_energy
		if l is DirectionalLight3D:
			if sun_col.get_luminance() < c.get_luminance():
				sun_col = c
				to_sun = l.global_basis.z.normalized()
			continue
		var r := (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
		var d := l.global_position.distance_to(p)
		if d >= r:
			continue
		var a := pow(1.0 - d / r, 2.0) * tuning.lamp_weight * (0.5 if l is SpotLight3D else 1.0)
		total += Vector3(c.r, c.g, c.b) * a
	if to_sun != Vector3.ZERO:
		var lit := _clear(space, p, p + to_sun * tuning.ray_length)
		var w := tuning.sun_visible_weight if lit else tuning.sun_bounce_weight
		total += Vector3(sun_col.r, sun_col.g, sun_col.b) * w
	var b := 0.0
	var basis := cam.global_basis
	for o in [Vector2.ZERO, Vector2(0.35, 0.1), Vector2(-0.35, 0.1), Vector2(0.0, 0.3), Vector2(0.0, -0.2)]:
		var dir := (basis * Vector3(o.x, o.y, -1.0)).normalized()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + dir * tuning.ray_length, 1))
		if hit.is_empty():
			b += 1.0                           ## open sky
		elif to_sun != Vector3.ZERO:
			var hp: Vector3 = hit.position + (hit.normal as Vector3) * 0.05
			if _clear(space, hp, hp + to_sun * tuning.ray_length):
				b += 0.8                       ## sunlit surface
	_target_bright = b / 5.0
	var t := Color(total.x, total.y, total.z)
	_target_lum = t.get_luminance()
	if _target_lum > 0.001:
		_target_tint = t

func _clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()
