class_name ExplosionFx
extends Node3D
## Explosion presentation: faceted pressure front, smoke column, debris, sparks (all pooled), a decaying light, scorch decal,
## screen shock ring, and lamp / light flicker in range. Driven by FxDirector when a blast is announced.

const BlastVolume := preload("res://game/fx/blast_volume.gd")
var _volumes: Dictionary[GPUParticles3D, BlastVolume] = {}
var pools: FxPools
var decals: DecalPool
var screen: ScreenFx
var tuning: FxTuning
var flash_scale := 1.0
var blasts := 0
const STORM_WINDOW := 0.5          ## blasts inside this window beyond STORM_FULL get only fireball + sparks (no smoke, debris, light, scorch)
const STORM_FULL := 2
var _recent: Array[float] = []
var storm_skips := 0
var _lights: Array[OmniLight3D] = []
var _light_age: Array[float] = []
var _light_power: Array[float] = []
var _light_time: Array[float] = []
var _next := 0
var _flicker: Array[Dictionary] = []     ## {node, material, base, t, amp}
var _flicker_targets: Array[Dictionary] = []

func setup(p: FxPools, d: DecalPool, s: ScreenFx, t: FxTuning, q: FxQuality) -> void:
	pools = p
	decals = d
	screen = s
	tuning = t
	for c in get_children():
		c.queue_free()
	_lights.clear()
	_light_age.clear()
	_light_power.clear()
	_light_time.clear()
	_next = 0
	_recent.clear()
	_setup_volumes(q)
	_shape_blast()
	# Angular fragments instead of square blocks. All slots reuse a single, lit wedge.
	var debris := PrismMesh.new()
	debris.size = Vector3(0.11, 0.058, 0.076)
	debris.left_to_right = 0.23
	for slot: GPUParticles3D in pools.pools["debris"]:
		if not debris.material:
			debris.material = slot.draw_pass_1.surface_get_material(0)
		slot.draw_pass_1 = debris
		var m := slot.process_material as ParticleProcessMaterial
		m.spread = 78.0
		m.angular_velocity_min = -520.0
		m.angular_velocity_max = 520.0
		m.gravity = Vector3.DOWN * 17.0
		m.initial_velocity_max = t.debris_speed * 0.72
	for i in maxi(q.explosion_slots - 1, 1):
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.58, 0.24)
		l.light_energy = 0.0
		l.shadow_enabled = false             ## shadowed blast lights are the biggest fill-rate risk: off by design
		l.visible = false
		l.top_level = true
		add_child(l)
		_lights.append(l)
		_light_age.append(1e9)
		_light_power.append(1.0)
		_light_time.append(t.light_time)
	set_process(false)

func _setup_volumes(q: FxQuality) -> void:
	for volume: BlastVolume in _volumes.values():
		if is_instance_valid(volume):
			volume.queue_free()
	_volumes.clear()
	var shared := BlastVolume.build(q)
	# Sparks stretch along their trajectories. The slower cooling fragments tumble.
	var ember := PrismMesh.new()
	ember.size = Vector3(0.44, 1.0, 0.26)
	ember.left_to_right = 0.23
	var coal := StandardMaterial3D.new()
	coal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	coal.vertex_color_use_as_albedo = true
	ember.material = coal
	for slot: GPUParticles3D in pools.pools["fireball"]:
		var volume := BlastVolume.new()
		volume.prepare(shared)
		slot.add_child(volume)
		_volumes[slot] = volume
		slot.draw_pass_1 = ember
	var spark := PrismMesh.new()
	spark.size = Vector3(0.017, 0.23, 0.017)
	for slot: GPUParticles3D in pools.pools["blast_spark"]:
		if not spark.material:
			spark.material = slot.draw_pass_1.surface_get_material(0)
		slot.draw_pass_1 = spark

# Curves use normalized particle age. Share them across every slot and every burst.
func _profile(points: Array[Vector2]) -> CurveTexture:
	var curve := Curve.new()
	for point in points:
		curve.add_point(point)
	var tex := CurveTexture.new()
	tex.curve = curve
	return tex

func _shape_blast() -> void:
	var expansion := _profile([Vector2(0, 0.32), Vector2(0.28, 0.91), Vector2(0.62, 1), Vector2(1, 0.01)])
	var pressure := _profile([Vector2(0, 1), Vector2(0.11, 0.38), Vector2(0.24, 0), Vector2(1, 0)])
	var billow := _profile([Vector2(0, 0.18), Vector2(0.16, 0.64), Vector2(1, 1)])
	var cooling := GradientTexture1D.new()
	cooling.gradient = Gradient.new()
	cooling.gradient.offsets = PackedFloat32Array([0, 0.08, 0.22, 0.54, 1])
	cooling.gradient.colors = PackedColorArray([
		Color(1, 0.62, 0.26, 0), Color(0.87, 0.39, 0.14, 0.42),
		Color(0.22, 0.18, 0.16, 0.68), Color(0.16, 0.19, 0.22, 0.46),
		Color(0.42, 0.46, 0.5, 0)])
	var embers := GradientTexture1D.new()
	embers.gradient = Gradient.new()
	embers.gradient.offsets = PackedFloat32Array([0, 0.29, 0.62, 1])
	embers.gradient.colors = PackedColorArray([
		Color(1, 0.85, 0.38), Color(1, 0.49, 0.075), Color(0.81, 0.085, 0.015), Color(0.07, 0.05, 0.045)])
	for slot: GPUParticles3D in pools.pools["fireball"]:
		var fire := slot.process_material as ParticleProcessMaterial
		fire.scale_curve = expansion
		fire.color_ramp = embers
		fire.spread = 77.0
		fire.emission_sphere_radius = 0.18
		fire.initial_velocity_max = 9.0
		fire.initial_velocity_min = 5.0
		fire.angular_velocity_min = -570.0
		fire.angular_velocity_max = 570.0
		fire.gravity = Vector3.DOWN * 12.0
	for slot: GPUParticles3D in pools.pools["smoke_column"]:
		var smoke := slot.process_material as ParticleProcessMaterial
		# The pressure front rolls out at ground level, then loses speed as smoke rises.
		smoke.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		smoke.emission_ring_axis = Vector3.UP
		smoke.emission_ring_height = 0.0
		smoke.radial_velocity_curve = pressure
		smoke.scale_curve = billow
		smoke.color_ramp = cooling
		smoke.angular_velocity_min = -42.0
		smoke.angular_velocity_max = 42.0
		smoke.gravity = Vector3.UP * tuning.smoke_size / pow(tuning.smoke_life, 2)
		smoke.initial_velocity_min = 1.2
		smoke.initial_velocity_max = 3.2
	for slot: GPUParticles3D in pools.pools["blast_spark"]:
		var sparks := slot.process_material as ParticleProcessMaterial
		sparks.spread = 78.0
		sparks.damping_min = tuning.spark_speed * 0.5
		sparks.damping_max = tuning.spark_speed

## Cache of lights / emissive lamp strips that can react (rebuilt per scene).
func scan_scene(scene: Node) -> void:
	_flicker_targets.clear()
	if scene == null:
		return
	for n in scene.find_children("*", "Light3D", true, false):
		if n is DirectionalLight3D or n.get_parent() == self or n.get_parent() is MuzzleFx:
			continue
		_flicker_targets.append({"node": n, "base": (n as Light3D).light_energy})
	for n in scene.get_tree().get_nodes_in_group(&"hanging_fixtures"):
		for c in n.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is PrimitiveMesh and ((c as MeshInstance3D).mesh as PrimitiveMesh).material is StandardMaterial3D:
				var m := ((c as MeshInstance3D).mesh as PrimitiveMesh).material as StandardMaterial3D
				if m.emission_enabled:
					_flicker_targets.append({"node": c, "material": m, "base": m.emission_energy_multiplier})

func flicker_target_count() -> int:
	return _flicker_targets.size()

func detonate(pos: Vector3, radius: float, space: PhysicsDirectSpaceState3D, camera: Camera3D) -> void:
	blasts += 1
	var size := clampf(radius / maxf(tuning.blast_radius, 0.1), 0.6, 1.8)
	var now := Time.get_ticks_msec() / 1000.0
	_recent = _recent.filter(func(t: float) -> bool: return now - t < STORM_WINDOW)
	var storm := _recent.size() >= STORM_FULL
	_recent.append(now)
	var distance := camera.global_position.distance_to(pos) if camera else tuning.blast_radius
	var visibility := clampf(distance / 7.0, 0.22, 1.0)
	var reduced := flash_scale < 1.0
	# Slot parenting shares the same retirement and floating-origin correction.
	var fire := pools.emit("fireball", pos, Vector3.UP)
	if fire:
		var flame := fire.process_material as ParticleProcessMaterial
		var strength := (0.32 if reduced else 1.0) * (0.62 if storm else 1.0)
		var footprint := minf(size, visibility * 1.18) * (0.66 if storm else 1.0)
		_volumes[fire].ignite(tuning.fireball_size / 4.2 * footprint, strength, storm, blasts * 2.4)
		flame.color = Color(strength, strength, strength)
		flame.scale_min = 0.052 * footprint
		flame.scale_max = 0.18 * footprint
	var sparks := pools.emit("blast_spark", pos + Vector3.UP * 0.3, Vector3.UP, size)
	if sparks:
		sparks.amount_ratio = (0.32 if reduced else 1.0) * (0.5 if storm else 1.0)
	if storm:
		storm_skips += 1
		return
	var smoke := pools.emit("smoke_column", pos + Vector3.UP * 0.6, Vector3.UP)
	if smoke:
		var plume := smoke.process_material as ParticleProcessMaterial
		plume.emission_ring_radius = tuning.dust_size * size * 0.68
		plume.emission_ring_inner_radius = plume.emission_ring_radius * 0.5
		plume.radial_velocity_min = tuning.spark_speed * size * 0.24
		plume.radial_velocity_max = tuning.spark_speed * size * 0.71
		plume.color = Color(1.0, 0.93, 0.86, 0.18 + visibility * 0.32)
		plume.scale_min = tuning.smoke_size * 0.16 * size
		plume.scale_max = tuning.smoke_size * 0.47 * size
	pools.emit("debris", pos + Vector3.UP * 0.3, Vector3.UP, size)
	if not reduced:
		_light(pos, radius, visibility)
		_start_flicker(pos)
	if space != null and decals != null:
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 3.0, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			decals.add("scorch", hit["position"], hit["normal"], tuning.scorch_size * size)
	if not reduced and camera != null and screen != null:
		var to := pos - camera.global_position
		var dist := to.length()
		if dist < tuning.shock_range and not camera.is_position_behind(pos):
			var vp := camera.get_viewport().get_visible_rect().size
			var uv := camera.unproject_position(pos) / vp
			screen.shock(uv, 1.0 - dist / tuning.shock_range)
	if not reduced:
		set_process(true)

func _light(pos: Vector3, radius: float, visibility: float) -> void:
	if "lights" in FxPools.skip:
		return
	var l := _lights[_next]
	_light_age[_next] = 0.0
	_light_time[_next] = minf(tuning.light_time, 0.3)
	_light_power[_next] = tuning.light_energy * 0.72 * visibility
	l.light_color = Color(1.0, 0.8, 0.52)
	l.light_energy = _light_power[_next]
	_next = (_next + 1) % _lights.size()
	l.global_position = pos + Vector3.UP * 1.0
	l.omni_range = radius * tuning.light_range_scale * 0.72
	l.visible = true

func _start_flicker(pos: Vector3) -> void:
	for t in _flicker_targets:
		var node: Variant = t["node"]
		if not is_instance_valid(node):
			continue
		var d := (node as Node3D).global_position.distance_to(pos)
		if d > tuning.flicker_range:
			continue
		var amp := 1.0 - d / tuning.flicker_range
		for f in _flicker:
			if f["t"] == t:
				f["age"] = 0.0
				f["amp"] = maxf(f["amp"], amp)
				amp = -1.0
				break
		if amp > 0.0:
			_flicker.append({"t": t, "age": 0.0, "amp": amp})

func active_flickers() -> int:
	return _flicker.size()

func _process(dt: float) -> void:
	var busy := false
	for i in _lights.size():
		_light_age[i] += dt
		var l := _lights[i]
		if l.visible:
			var k := 1.0 - _light_age[i] / _light_time[i]
			if k <= 0.0 or flash_scale < 1.0:
				l.visible = false
				l.light_energy = 0.0
			else:
				l.light_color = Color(1.0, 0.26, 0.06).lerp(Color(1.0, 0.8, 0.52), k * k)
				l.light_energy = _light_power[i] * pow(k, tuning.light_decay_power)
				busy = true
	for i in range(_flicker.size() - 1, -1, -1):
		var f := _flicker[i]
		var t: Dictionary = f["t"]
		var node: Variant = t["node"]
		f["age"] += dt
		var k: float = 1.0 - f["age"] / tuning.flicker_time
		if not is_instance_valid(node) or k <= 0.0 or flash_scale < 1.0:
			if is_instance_valid(node):
				_set_energy(t, t["base"])
			_flicker.remove_at(i)
			continue
		# A brief dip replaces rapid full-brightness strobing.
		_set_energy(t, t["base"] * (1.0 - 0.32 * f["amp"] * k * k))
		busy = true
	if not busy:
		set_process(false)

func _set_energy(t: Dictionary, e: float) -> void:
	if t.has("material"):
		(t["material"] as StandardMaterial3D).emission_energy_multiplier = e
	else:
		((t["node"]) as Light3D).light_energy = e
