class_name FxPools
extends Node3D
## Pooled GPUParticles3D slots, one ring per effect kind. Nothing is allocated after setup(): a new burst takes the
## oldest slot of its kind (restart), so the cost per preset is fixed by FxQuality slot counts and particle_scale.

const SLOT_AABB := AABB(Vector3(-6, -3, -6), Vector3(12, 12, 12))
var pools: Dictionary = {}          ## kind -> Array[GPUParticles3D]
var cursor: Dictionary = {}
var emitted: Dictionary = {}        ## kind -> bursts (tests / diagnostics)
var quality: FxQuality
var tuning: FxTuning
var floor_slab: GPUParticlesCollisionBox3D
static var skip := PackedStringArray()

func setup(q: FxQuality, t: FxTuning) -> void:
	quality = q
	tuning = t
	for c in get_children():
		c.queue_free()
	pools.clear()
	cursor.clear()
	var ps := q.particle_scale
	var impact := q.impact_slots
	_make("spark", impact, int(t.spark_amount * ps), t.spark_life)
	_make("dust", impact, int(t.dust_amount * ps), t.dust_life)
	_make("splinter", maxi(impact / 2, 2), int(t.splinter_amount * ps), 0.66)
	_make("glass", maxi(impact / 2, 2), int(t.glass_amount * ps), 0.78)
	_make("muzzle_smoke", 4, int(t.muzzle_smoke_amount * ps), t.muzzle_smoke_life)
	_make("landing", 4, int(t.landing_dust_amount * ps), 0.51)
	_make("blood", q.blood_slots, int(t.blood_amount * ps), 0.55)
	_make("fireball", q.explosion_slots, int(t.fireball_amount * ps), t.fireball_life)
	_make("smoke_column", q.explosion_slots, int(t.smoke_amount * ps), t.smoke_life)
	_make("debris", q.explosion_slots, int(t.debris_amount * ps), 1.34)
	_make("blast_spark", q.explosion_slots, int(t.blast_spark_amount * ps), 0.86)
	if q.floor_collision:
		floor_slab = GPUParticlesCollisionBox3D.new()
		floor_slab.size = Vector3(300, 2, 300)
		add_child(floor_slab)
		set_floor(0.0)

func set_floor(y: float) -> void:
	if floor_slab:
		floor_slab.position = Vector3(0, y - 1.0, 0)

func slot_total() -> int:
	var n := 0
	for k in pools:
		n += pools[k].size()
	return n

func particle_total() -> int:
	var n := 0
	for k in pools:
		for p in pools[k]:
			n += (p as GPUParticles3D).amount
	return n

func _make(kind: String, slots: int, amount: int, life: float) -> void:
	var arr: Array = []
	amount = maxi(amount, 2)
	for i in maxi(slots, 1):
		var p := GPUParticles3D.new()
		p.top_level = true
		p.amount = amount
		p.lifetime = life
		p.one_shot = true
		p.explosiveness = 0.97
		p.emitting = false
		p.local_coords = false
		p.visibility_aabb = SLOT_AABB if kind != "fireball" and kind != "smoke_column" else AABB(Vector3(-12, -4, -12), Vector3(24, 20, 24))
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.process_material = _process_material(kind)
		p.draw_pass_1 = _mesh(kind)
		add_child(p)
		arr.append(p)
	pools[kind] = arr
	cursor[kind] = 0
	emitted[kind] = 0

## Fires one burst. `normal` orients the emitter's +Y (spark cone / dust fountain axis). scale multiplies emitter scale (size).
func emit(kind: String, pos: Vector3, normal := Vector3.UP, size := 1.0) -> GPUParticles3D:
	if not pools.has(kind) or tuning == null or kind in skip:
		return null
	var arr: Array = pools[kind]
	var i: int = cursor[kind]
	cursor[kind] = (i + 1) % arr.size()
	var p: GPUParticles3D = arr[i]
	var up := normal.normalized() if normal.length() > 0.01 else Vector3.UP
	var side := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.95 else Vector3.FORWARD
	var x := up.cross(side).normalized()
	var z := x.cross(up).normalized()
	p.transform = Transform3D(Basis(x, up, z).scaled(Vector3.ONE * size), pos)
	if kind == "dust":              # a slot keeps what the last bullet at a close wall set (ImpactFx._dust)
		p.amount_ratio = 1.0
		p.speed_scale = 1.0
		p.process_material.scale_min = tuning.dust_size * 0.18
		p.process_material.scale_max = tuning.dust_size * 0.5
	p.visible = true
	p.restart()
	p.emitting = true
	emitted[kind] += 1
	return p

## World-space particles already in flight survive emitting=false. Keep retired
## slots hidden until restart() replaces the previous simulation.
func retire(kind: String) -> void:
	for slot: GPUParticles3D in pools[kind]:
		slot.emitting = false
		slot.visible = false

# --- recipes -----------------------------------------------------------------------------------------------------

func _ramp(c0: Color, c1: Color, mid: Color = Color(0, 0, 0, -1)) -> GradientTexture1D:
	var g := Gradient.new()
	if mid.a >= 0.0:
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([c0, mid, c1])
	else:
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([c0, c1])
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex

## Graphic particles keep one opaque colour. They leave by shrinking, not by fading.
func _flat(color: Color) -> GradientTexture1D:
	return _ramp(color, color)

func _pop(start: float) -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0.0, start))
	c.add_point(Vector2(0.22, 1.0))
	c.add_point(Vector2(0.55, 0.85))
	c.add_point(Vector2(1.0, 0.0))
	var tex := CurveTexture.new()
	tex.curve = c
	return tex

func _curve(a: float, b: float) -> CurveTexture:
	var c := Curve.new()
	c.max_value = maxf(1.0, maxf(a, b))
	c.add_point(Vector2(0, a))
	c.add_point(Vector2(1, b))
	var tex := CurveTexture.new()
	tex.curve = c
	return tex

func _process_material(kind: String) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.particle_flag_rotate_y = false
	if kind != "blood":
		m.lifetime_randomness = 0.32
	match kind:
		"spark", "blast_spark":
			var big := kind == "blast_spark"
			m.spread = 135.0 if big else 32.0
			m.initial_velocity_min = tuning.spark_speed * (0.5 if big else 0.25)
			m.initial_velocity_max = tuning.spark_speed * (1.8 if big else 1.0)
			m.gravity = Vector3(0, -17 if big else -13, 0)
			m.particle_flag_align_y = true
			m.scale_min = 0.5
			m.scale_max = 1.2
			m.color_ramp = _ramp(Color(1, 1, 0.85), Color(1.0, 0.36, 0.08), Color(1, 0.7, 0.25))
			m.scale_curve = _curve(1.0, 0.04)
			if quality.floor_collision:
				m.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
				m.collision_bounce = 0.35
				m.collision_friction = 0.3
		"dust":
			m.spread = 70.0
			m.initial_velocity_min = 0.3
			m.initial_velocity_max = 1.6
			m.gravity = Vector3(0, -0.5, 0)
			m.damping_min = 1.5
			m.damping_max = 2.5
			m.scale_min = tuning.dust_size * 0.5
			m.scale_max = tuning.dust_size
			m.color_ramp = _flat(Color(0.40, 0.47, 0.48))
			m.scale_curve = _pop(0.35)
			m.angle_min = -40.0
			m.angle_max = 40.0
		"splinter":
			m.spread = 60.0
			m.initial_velocity_min = 1.5
			m.initial_velocity_max = 5.0
			m.gravity = Vector3(0, -14, 0)
			m.scale_curve = _curve(1.0, 0.1)
			m.particle_flag_align_y = true
			m.scale_min = 0.5
			m.scale_max = 1.2
			m.color_ramp = _ramp(Color(0.5, 0.33, 0.18, 1), Color(0.35, 0.22, 0.12, 0))
		"glass":
			m.spread = 80.0
			m.initial_velocity_min = 2.0
			m.initial_velocity_max = 6.0
			m.gravity = Vector3(0, -12, 0)
			m.scale_curve = _curve(1.0, 0.08)
			m.scale_min = 0.4
			m.scale_max = 1.3
			m.color_ramp = _ramp(Color(0.8, 0.95, 1.0, 0.85), Color(0.8, 0.95, 1.0, 0.0))
			m.angular_velocity_min = -400.0
			m.angular_velocity_max = 400.0
		"muzzle_smoke":
			m.spread = 13.0
			m.initial_velocity_min = 0.7
			m.initial_velocity_max = 1.85
			m.gravity = Vector3(0, 0.25, 0)
			m.damping_min = 1.2
			m.damping_max = 2.0
			m.scale_min = 0.07
			m.scale_max = 0.14
			m.color_ramp = _flat(Color(0.36, 0.45, 0.49))
			m.scale_curve = _pop(0.5)
			m.angle_min = -40.0
			m.angle_max = 40.0
		"landing":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			m.emission_ring_axis = Vector3.UP
			m.emission_ring_radius = 0.36
			m.emission_ring_inner_radius = 0.19
			m.emission_ring_height = 0.05
			m.direction = Vector3.UP
			m.spread = 12.0
			m.initial_velocity_min = 0.3
			m.initial_velocity_max = 0.9
			m.radial_velocity_min = 1.8
			m.radial_velocity_max = 2.8
			m.gravity = Vector3(0, -0.88, 0)
			m.damping_min = 2.5
			m.damping_max = 3.5
			m.scale_min = 0.3
			m.scale_max = 0.5
			m.color_ramp = _flat(Color(0.30, 0.38, 0.40))
			m.scale_curve = _pop(0.45)
			m.angle_min = -40.0
			m.angle_max = 40.0
		"blood":
			m.spread = 55.0
			m.initial_velocity_min = 1.0
			m.initial_velocity_max = 4.0
			m.gravity = Vector3(0, -9, 0)
			m.particle_flag_align_y = true
			m.scale_min = 0.012
			m.scale_max = 0.05
			m.color_ramp = _flat(preload("res://game/fx/gore/blood_palette.gd").linear(&"FRESH"))   # lit, the tone of the stains
			m.scale_curve = _curve(1.0, 0.25)
		"fireball":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			m.emission_sphere_radius = 0.5
			m.spread = 180.0
			m.initial_velocity_min = 0.5
			m.initial_velocity_max = 3.5
			m.gravity = Vector3(0, 1.2, 0)
			m.damping_min = 1.0
			m.damping_max = 2.0
			m.scale_min = tuning.fireball_size * 0.5
			m.scale_max = tuning.fireball_size
			m.angle_min = 0.0
			m.angle_max = 360.0
			m.scale_curve = _curve(0.41, 1.0)
			m.color_ramp = _ramp(Color.WHITE, Color(1, 1, 1, 0.0))
		"smoke_column":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			m.emission_sphere_radius = 0.9
			m.spread = 25.0
			m.initial_velocity_min = 2.0
			m.initial_velocity_max = 5.5
			m.gravity = Vector3(0, 0.3, 0)
			m.damping_min = 0.9
			m.damping_max = 1.6
			m.scale_min = tuning.smoke_size * 0.5
			m.scale_max = tuning.smoke_size
			m.angle_min = 0.0
			m.angle_max = 360.0
			m.scale_curve = _curve(0.3, 1.0)
			m.color_ramp = _ramp(Color(0.34, 0.26, 0.19, 0.36), Color(0.13, 0.19, 0.21, 0.0), Color(0.19, 0.23, 0.24, 0.53))
		"debris":
			m.spread = 80.0
			m.initial_velocity_min = tuning.debris_speed * 0.3
			m.initial_velocity_max = tuning.debris_speed
			m.gravity = Vector3(0, -16, 0)
			m.scale_curve = _curve(1.0, 0.12)
			m.scale_min = 0.5
			m.scale_max = 1.6
			m.color_ramp = _ramp(Color(0.3, 0.3, 0.3, 1), Color(0.15, 0.15, 0.15, 0.0))
			if quality.floor_collision:
				m.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
				m.collision_bounce = 0.3
				m.collision_friction = 0.5
	return m

static var _meshes := {}
func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var mesh: Mesh
	match kind:
		"spark", "blast_spark":
			var b := BoxMesh.new()
			b.size = Vector3(0.02, 0.2 if kind == "blast_spark" else 0.15, 0.02)
			b.material = _solid(Color(1.0, 0.72, 0.26), 0.8)
			mesh = b
		"splinter":
			var b2 := BoxMesh.new()
			b2.size = Vector3(0.015, 0.14, 0.015)
			b2.material = _solid(Color(0.45, 0.3, 0.16), 0.0)
			mesh = b2
		"glass":
			var q := QuadMesh.new()
			q.size = Vector2(0.06, 0.06)
			q.material = _solid(Color(0.75, 0.92, 1.0), 0.6, true)
			mesh = q
		"debris":
			var b3 := BoxMesh.new()
			b3.size = Vector3(0.09, 0.07, 0.11)
			b3.material = _solid(Color(0.36, 0.33, 0.30), 0.0)
			mesh = b3
		"blood":
			# Fine spray between the strings of the liquid.
			var bead := SphereMesh.new()
			bead.radius = 0.075
			bead.height = 0.42
			bead.radial_segments = 8
			bead.rings = 4
			var dye := ShaderMaterial.new()
			dye.shader = preload("res://game/fx/gore/blood_drop.gdshader")
			dye.set_shader_parameter(&"spray", true)
			bead.material = dye
			mesh = bead
		"fireball":
			mesh = _quad(_shader_mat("res://game/fx/fx_fire.gdshader", "fire"))
		"smoke_column":
			mesh = _quad(_shader_mat("res://game/fx/fx_smoke.gdshader", "smoke"))
		_:
			var tint := Color(1, 1, 1)
			var sm := StandardMaterial3D.new()
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			sm.billboard_keep_scale = true
			sm.vertex_color_use_as_albedo = true
			sm.albedo_texture = FxTextures.puff()
			sm.albedo_color = tint
			sm.disable_receive_shadows = true
			mesh = _quad(sm)
	_meshes[kind] = mesh
	return mesh

func _quad(mat: Material) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = mat
	return q

func _solid(color: Color, glow: float, two_sided := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if glow > 0.0 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	if two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _shader_mat(path: String, kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	m.set_shader_parameter("flipbook", FxTextures.flipbook("fire" if kind == "fire" else "smoke"))
	return m
