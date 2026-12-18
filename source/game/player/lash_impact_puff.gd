class_name LashImpactPuff
extends CPUParticles3D
## One-shot dust + spark burst where the hook lands. Frees itself; CPU particles so Low preset works anywhere.

static func spawn(parent: Node, pos: Vector3, normal: Vector3, particle_scale: float) -> LashImpactPuff:
	var n := LashMotion.puff_amount(14, particle_scale)
	if n == 0 or parent == null:
		return null
	var p := LashImpactPuff.new()
	p.amount = n
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.32
	p.direction = normal
	p.spread = 55.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 3.6
	p.gravity = Vector3(0, -6, 0)
	p.damping_min = 3.0
	p.damping_max = 6.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var m := QuadMesh.new()
	m.size = Vector2(0.05, 0.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = FxTextures.soft_dot()
	mat.albedo_color = Color(0.85, 0.78, 0.68, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mat
	p.mesh = m
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 0.55, 0.9))
	g.set_color(1, Color(0.6, 0.55, 0.5, 0.0))
	p.color_ramp = g
	p.top_level = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.position = pos   ## top_level: local == global
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p
