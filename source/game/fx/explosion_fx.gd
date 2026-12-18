class_name ExplosionFx
extends Node3D
## Explosion presentation: fireball flipbook, smoke column, debris, sparks (all pooled), a decaying light, scorch decal,
## screen shock ring, and lamp / light flicker in range. Driven by FxDirector when a blast is announced.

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
			if c is MeshInstance3D and (c as MeshInstance3D).mesh and (c as MeshInstance3D).mesh.material is StandardMaterial3D:
				var m := (c as MeshInstance3D).mesh.material as StandardMaterial3D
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
	# Additive fire layers can overlap at close range. Limit their opacity and footprint before bloom.
	var fire := pools.emit("fireball", pos + Vector3.UP * 0.4, Vector3.UP)
	if fire:
		var flame := fire.process_material as ParticleProcessMaterial
		var opacity := (0.18 if reduced else 0.58) * visibility * (0.45 if storm else 1.0)
		flame.color = Color(1.0, 1.0, 1.0, opacity)
		flame.scale_min = tuning.fireball_size * 0.2 * size
		flame.scale_max = tuning.fireball_size * size * (0.42 + 0.4 * visibility)
	var sparks := pools.emit("blast_spark", pos + Vector3.UP * 0.3, Vector3.UP, size)
	if sparks:
		sparks.amount_ratio = (0.32 if reduced else 1.0) * (0.5 if storm else 1.0)
	if storm:
		storm_skips += 1
		return
	var smoke := pools.emit("smoke_column", pos + Vector3.UP * 0.6, Vector3.UP)
	if smoke:
		var plume := smoke.process_material as ParticleProcessMaterial
		ImpactFx.soften_onset(plume, 0.05)
		plume.color = Color(1.0, 0.93, 0.86, 0.32 + visibility * 0.38)
		plume.scale_min = tuning.smoke_size * 0.25 * size
		plume.scale_max = tuning.smoke_size * 0.78 * size
		plume.initial_velocity_min = 1.2
		plume.initial_velocity_max = 3.2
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
