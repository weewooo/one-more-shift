extends MeshInstance3D
## One reusable volume per fireball slot. The mesh contains multiple independent
## jets, billows, pressure crescents and ballistic trails in a single draw.
const SURFACE := preload("res://game/fx/blast_volume.gdshader")
const LIFETIME := 0.78
var _age := 0.0
var _surface := ShaderMaterial.new()

func prepare(shared: ArrayMesh) -> void:
	mesh = shared
	_surface.shader = SURFACE
	material_override = _surface
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	custom_aabb = AABB(Vector3(-5, -2, -5), Vector3(10, 8, 10))
	visible = false
	set_process(false)

func ignite(extent: float, intensity: float, storm: bool, yaw: float) -> void:
	_age = 0.0
	transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * extent), Vector3.ZERO)
	reset_physics_interpolation()
	_surface.set_shader_parameter(&"age", 0.0)
	_surface.set_shader_parameter(&"intensity", intensity)
	_surface.set_shader_parameter(&"storm", storm)
	visible = true
	set_process(true)

func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME or not is_visible_in_tree():
		visible = false
		set_process(false)
	else:
		_surface.set_shader_parameter(&"age", _age)

# NORMAL holds the launch vector, UV the distance along a shape and its type,
# UV2 the reach and timing variation. No per-frame geometry uploads or RNG.
static func build(quality: FxQuality) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 27011
	var detail := clampi(quality.explosion_slots, 2, 4)
	# Broad, overlapping hearts under a broken crown of narrow outward jets.
	_lobe(st, rng, Vector3.UP, 2.25, 0.94, false)
	for i in range(4 + detail * 3):
		var azimuth := 2.4 * i + rng.randf_range(-0.25, 0.25)
		var elevation := rng.randf_range(0.13, 0.57) if i % 2 == 0 else rng.randf_range(0.62, 1.36)
		var axis := Vector3(cos(azimuth) * cos(elevation), sin(elevation), sin(azimuth) * cos(elevation))
		var reach := rng.randf_range(1.62, 2.78)
		_lobe(st, rng, axis, reach, rng.randf_range(0.25, 0.63), false)
	for i in range(3 + detail * 2):
		var axis := Vector3(cos(2.4 * i), rng.randf_range(0.22, 1.9), sin(2.4 * i)).normalized()
		_lobe(st, rng, axis, rng.randf_range(1.45, 2.23), rng.randf_range(0.36, 0.68), true)
	for i in 7:
		_ribbon(st, rng, i * TAU / 7.0, false)
	for i in range(detail * 3):
		_ribbon(st, rng, i * 2.4, true)
	return st.commit()

static func _lobe(st: SurfaceTool, rng: RandomNumberGenerator, axis: Vector3, reach: float, width: float, smoke: bool) -> void:
	var side := axis.cross(Vector3.FORWARD).normalized()
	var up := axis.cross(side)
	var phase := rng.randf()
	var radii := [0.0, 0.79, 1.0, 0.75, 0.0] if smoke else [0.0, 1.0, 0.75, 0.39, 0.0]
	var last := PackedVector3Array()
	const SIDES := 6
	st.set_normal(axis)
	st.set_uv2(Vector2(reach, phase))
	for j in 5:
		var ring := PackedVector3Array()
		var skew := side * (0.32 if j % 2 else -0.15) + up * (phase - 0.5) * j * 0.37
		for k in SIDES:
			var a := TAU * k / SIDES + phase + 0.36 * j
			var spoke := side * cos(a) + up * sin(a)
			ring.append(width * (skew + spoke * float(radii[j]) * rng.randf_range(0.66, 1.31)))
		if j > 0:
			for k in SIDES:
				var n := (k + 1) % SIDES
				var tint := rng.randf_range(0.15, 0.93)
				st.set_color(Color(tint, tint, tint))
				var a := Vector2((j - 1) * 0.25, 1.0 if smoke else 0.0)
				var b := Vector2(j * 0.25, 1.0 if smoke else 0.0)
				if j > 1:
					st.set_uv(a)
					st.add_vertex(last[k])
					st.add_vertex(last[n])
					st.set_uv(b)
					st.add_vertex(ring[k])
				if j < 4:
					st.set_uv(b)
					st.add_vertex(ring[k])
					st.add_vertex(ring[n])
					st.set_uv(a)
					st.add_vertex(last[n])
		last = ring

static func _ribbon(st: SurfaceTool, rng: RandomNumberGenerator, azimuth: float, trail: bool) -> void:
	var reach := rng.randf_range(2.65, 4.1)
	var phase := rng.randf()
	var lift := rng.randf_range(0.2, 1.15) if trail else 0.0
	st.set_uv2(Vector2(reach, phase))
	st.set_color(Color.WHITE)
	for j in 8:
		for index: int in [0, 1, 2, 2, 1, 3]:
			var u := (j + (index >> 1)) / 8.0
			var angle := azimuth + (0.0 if trail else u * (0.47 + phase * 0.33))
			var axis := Vector3(cos(angle), lift, sin(angle)).normalized()
			st.set_normal(axis)
			st.set_uv(Vector2(u, 3.0 if trail else 2.0))
			var across := axis.cross(Vector3.UP).normalized() if trail else axis + Vector3.UP * 0.54
			var width := 0.022 if trail else 0.084
			st.add_vertex(across * width * sin(u * PI) * (1 if index % 2 else -1))
