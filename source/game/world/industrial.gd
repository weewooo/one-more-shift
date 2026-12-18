extends Node
## Visual finish shared by the warehouse and practice hall. Detail batches
## contain only render instances, so navmesh baking and collision stay intact.

const SURFACE := preload("res://game/world/industrial.gdshader")
const STEEL := Color("394147")
const EDGE := Color("586166")
const MARK := Color("bf873e")
const SKY := Color("c2d4df")
var _batches := {}
var _materials := {}
var _grain: ImageTexture

func finish(room: Node3D, width: float, depth: float, height: float) -> void:
	room.add_child(self)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.095
	noise.fractal_octaves = 5
	var image := noise.get_seamless_image(256, 256)
	image.generate_mipmaps()
	_grain = ImageTexture.create_from_image(image)
	for body in room.get_children():
		if body is StaticBody3D:
			_finish_body(body)
	_shell(width, depth, height)
	_flush(room)
	for x in [-12, 0, 12]:
		for z in [-10, 10]:
			var lamp := preload("res://game/world/industrial_lamp.gd").new()
			lamp.position = Vector3(x, 13.85, z)
			room.add_child(lamp)
	_batches.clear()
	_light(room)

func _finish_body(body: StaticBody3D) -> void:
	if body is BreakableGlass or body is CraneHook:
		return
	var mi := body.get_child(1) as MeshInstance3D
	if not mi or not mi.mesh is BoxMesh:
		return
	var size: Vector3 = mi.mesh.size
	var center := body.position
	var id := String(body.name)
	var kind := 0
	var tint := Color("797975")
	if id == "Floor":
		kind = 1
		tint = Color("858583")
	elif id == "Shutter":
		kind = 3
		tint = STEEL
	elif id.begins_with("Wall") or id.begins_with("RunWall"):
		kind = 2
		tint = Color("a4a39c")
		if id.begins_with("Run"):
			_box(center + Vector3.UP * (size.y * 0.5 - 0.06), Vector3(size.x + 0.04, 0.12, size.z + 0.04), STEEL)
	elif id.contains("Crate") or id.begins_with("Rack") or id.begins_with("Cover") or id.begins_with("Ledge"):
		kind = 3
		tint = Color("746858") if id.contains("Crate") or id.begins_with("Cover") else Color("556068")
		_frame(center, size)
	elif id.contains("Beam") or id.contains("Rail") or id.contains("Overhang"):
		kind = 3
		tint = Color("816035")
		_box(center + Vector3.UP * (size.y * 0.5 - 0.055), Vector3(size.x + 0.05, 0.11, size.z + 0.05), MARK)
	elif id.contains("Post") or id.contains("Pillar"):
		kind = 3
		tint = STEEL
		for h in [0.09, size.y - 0.09]:
			_box(center + Vector3.UP * (h - size.y * 0.5), Vector3(size.x + 0.12, 0.18, size.z + 0.12), EDGE)
	elif not id.contains("Ramp"):
		_box(center + Vector3.UP * (size.y * 0.5 - 0.09), Vector3(size.x + 0.025, 0.065, size.z + 0.025), MARK)
	var key := str(kind) + tint.to_html()
	if not _materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = SURFACE
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("surface_kind", kind)
		mat.set_shader_parameter("grain", _grain)
		var set_ := "steel" if kind == 3 else "concrete"
		mat.set_shader_parameter("pbr_albedo", load("res://assets/textures/pbr/%s/color.jpg" % set_))
		mat.set_shader_parameter("pbr_rough", load("res://assets/textures/pbr/%s/rough.jpg" % set_))
		mat.set_shader_parameter("pbr_scale", 0.45 if kind == 3 else 0.3)
		mat.set_shader_parameter("pbr_mean", 0.33 if kind == 3 else 0.73)
		_materials[key] = mat
	mi.material_override = _materials[key]
	if kind == 3 or id.contains("Ramp") or id == "Mezzanine":
		body.add_to_group(&"metal_floor")

func _frame(center: Vector3, size: Vector3) -> void:
	for side in [-1, 1]:
		_box(center + Vector3.UP * (side * (size.y * 0.5 - 0.045)), Vector3(size.x + 0.045, 0.09, size.z + 0.045), STEEL)
	var count := ceili(size.x / 2.2)
	for i in count + 1:
		var x := size.x * (float(i) / count - 0.5)
		for side in [-1, 1]:
			_box(center + Vector3(x, 0, side * size.z * 0.5), Vector3(0.085, size.y, 0.085), STEEL)
	for j in range(1, ceili(size.z / 2.2)):
		var z := size.z * (float(j) / ceili(size.z / 2.2) - 0.5)
		_box(center + Vector3(0, 0, z), Vector3(size.x + 0.045, size.y, 0.085), STEEL)
	if size.y > 2.4:
		_box(center, Vector3(size.x + 0.04, 0.095, size.z + 0.04), EDGE)

func _shell(w: float, d: float, h: float) -> void:
	const ROOF := 15.0
	for face in 4:
		var span := w if face % 2 == 0 else d
		var distance := d if face % 2 == 0 else w
		var basis := Basis(Vector3.UP, face * PI * 0.5)
		var wall := Vector3(0, 0, -distance * 0.5)
		_box(basis * (wall + Vector3(0, (ROOF + h) * 0.5, -0.65)), Vector3(span + 2, ROOF - h, 0.22), EDGE, basis)
		_box(basis * (wall + Vector3(0, h - 0.14, 0)), Vector3(span, 0.28, 0.32), STEEL, basis)
		var bays := roundi(span / 5.0)
		var step := span / bays
		for bay in bays:
			var x := step * bay - span * 0.5
			if not (face == 3 and is_zero_approx(x)):
				_box(basis * (wall + Vector3(x, ROOF * 0.5, 0)), Vector3(0.22, ROOF, 0.23), STEEL, basis)
			for pane in 4:
				_box(basis * (wall + Vector3(x + (pane + 0.5) * step / 4.0, 12.35, -0.49)), Vector3(step / 4.0 - 0.065, 2.4, 0.06), SKY, basis)
	for z in range(-20, 21, 5):
		_box(Vector3(0, ROOF, z), Vector3(w + 1, 0.4, 0.32), STEEL)
		_box(Vector3(0, ROOF - 1.12, z), Vector3(w, 0.15, 0.18), STEEL)
		for i in range(-int(w / 2), int(w / 2), 2):
			_box(Vector3(i + 1, ROOF - 0.58, z), Vector3(2.23, 0.09, 0.1), EDGE, Basis(Vector3.BACK, 0.47 if i % 4 == 0 else -0.47))
		if z < 20:
			_box(Vector3(0, ROOF + 0.21, z + 2.5), Vector3(w + 2, 0.25, 3.35), EDGE)
	for x in range(-int(w / 2), int(w / 2) + 1, 5):
		_box(Vector3(x, ROOF - 0.25, 0), Vector3(0.16, 0.22, d), STEEL)

func _box(p: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	if not _batches.has(color):
		_batches[color] = []
	_batches[color].append(Transform3D(basis.scaled_local(size), p))

func _flush(room: Node3D) -> void:
	for color in _batches:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.68
		if color == SKY:
			mat.emission_enabled = true
			mat.emission = SKY
			mat.emission_energy_multiplier = 0.64
		var mesh := BoxMesh.new()
		mesh.material = mat
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = _batches[color].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i, _batches[color][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		room.add_child(node)

func _light(room: Node3D) -> void:
	var world := room.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if not world:
		world = WorldEnvironment.new()
		room.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = SKY
	env.background_energy_multiplier = 0.94
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c3cfda")
	env.ambient_light_energy = 0.49
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.ssao_radius = 1.0
	env.ssao_intensity = 2.5
	env.fog_density = 0.0016
	env.fog_light_color = Color("8c9cab")
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.96
	env.glow_intensity = 0.32
	env.glow_hdr_threshold = 1.25
	world.environment = env
	var settings := room.get_node("/root/GameSettings")
	settings.changed.connect(_update_post.bind(env))
	_update_post(&"post_processing", env)
	var sun := room.get_node_or_null("Sun") as DirectionalLight3D
	if not sun:
		sun = DirectionalLight3D.new()
		room.add_child(sun)
	sun.rotation_degrees = Vector3(-57, 32, 0)
	sun.light_energy = 1.55
	sun.light_color = Color("ffedce")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0

func _update_post(key: StringName, env: Environment) -> void:
	if key != &"post_processing":
		return
	var enabled := bool(get_node("/root/GameSettings").get_value(key))
	env.ssao_enabled = enabled
	env.glow_enabled = enabled
	env.adjustment_enabled = enabled
	env.fog_enabled = enabled
