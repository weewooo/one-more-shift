extends Control
## Independent inspection stage. It never instantiates the viewmodel controller, arms or weapon state.
## The parent draws its callouts in Control pixels and supplies the attachments being compared.

signal hotspots_changed

const Catalog := preload("res://game/weapons/attachment_catalog.gd")
const Fittings := preload("res://game/weapons/attachment_visuals.gd")
const HOME := Vector2(98.0, 8.0)
const LIMIT := Vector2(54.0, 20.0)

var _stage: SubViewport
var _camera: Camera3D
var _pivot: Node3D
var _model: Node3D
var _muzzle: Node3D
var _weapon: StringName
var _optic: StringName
var _ids: Array[String] = []
var _parts: Array[AABB] = []
var _home_box := AABB()
var _turn := Vector2.ZERO
var _dragging := false
var _stick := Vector2.ZERO

func _init() -> void:
	name = "BenchPreview"
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = CURSOR_DRAG
	mouse_filter = MOUSE_FILTER_PASS
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	set_process(false)
	_stage = SubViewport.new()
	_stage.name = "Studio"
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.gui_disable_input = true
	_stage.msaa_3d = Viewport.MSAA_4X
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_stage)
	_pivot = Node3D.new()
	_stage.add_child(_pivot)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.near = 0.02
	_camera.far = 4.0
	_camera.current = true
	var studio := Environment.new()
	studio.background_mode = Environment.BG_COLOR
	studio.background_color = Color.BLACK
	studio.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color = UiStyle.PREVIEW_KEY
	studio.ambient_light_energy = 0.62
	_camera.environment = studio
	_stage.add_child(_camera)
	_light(Vector3(-35, -29, 0), Color("fff7ec"), 3.9, true)
	_light(Vector3(12, 46, 0), UiStyle.PREVIEW_KEY, 1.35)
	_light(Vector3(-32, 148, 0), Color("ffe6c8"), 4.8)
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.texture = _stage.get_texture()
	add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_resize_stage)
	visibility_changed.connect(_on_visibility)
	_on_visibility()
	if _weapon != &"":
		_mount(true)

func _light(angles: Vector3, color: Color, energy: float, key := false) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = angles
	lamp.light_color = color
	lamp.light_energy = energy
	if key:
		lamp.shadow_enabled = true
		lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		lamp.directional_shadow_max_distance = 3.5
		lamp.shadow_normal_bias = 0.45
		lamp.shadow_bias = 0.018
	_stage.add_child(lamp)

func show_weapon(weapon_id: StringName, ids: Array) -> void:
	if not RevolverView.MODELS.has(weapon_id):
		return
	var clean := Catalog.sanitize(weapon_id, ids)
	var optic := Loadout.optic_of(weapon_id)
	var changed := weapon_id != _weapon
	if not changed and _ids == clean and _optic == optic:
		return
	_weapon = weapon_id
	_ids = clean
	_optic = optic
	if is_node_ready():
		_mount(changed)

func _mount(changed: bool) -> void:
	if changed:
		_reset_turn()
		if _model != null:
			_model.free()
		_model = RevolverView.weapon_model(_weapon)
		_pivot.add_child(_model)
		_muzzle = _model.find_child("Muzzle", true, false) as Node3D
		var reticle := _model.find_child("RedDotReticle", true, false) as Node3D
		if reticle != null:
			reticle.hide()
	RevolverView.apply_sights(_model, _weapon, _optic)
	var fittings := Fittings.fit(_model, _weapon, _ids)
	if changed:
		_finish(_model)
	elif fittings != null:
		_finish(fittings)
	# Measure only visible geometry, in pivot space, including the actual mounted optic and fittings.
	_parts.clear()
	var local := _pivot.global_transform.affine_inverse()
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh != null and mesh.is_visible_in_tree():
			_parts.append((local * mesh.global_transform) * mesh.get_aabb())
	if not _parts.is_empty():
		_home_box = _bounds(_rotation(HOME))
		_pose()

func _finish(root: Node3D) -> void:
	# The dummy renderer has no instance shader data. Geometry and sockets remain live.
	if DisplayServer.get_name() == "headless":
		return
	var materials: Array[ShaderMaterial] = []
	ViewMaterials.convert_tree(root, materials, RevolverView.MODELS[_weapon]["tints"], _weapon == &"revolver", false)
	for material in materials:
		material.set_shader_parameter(&"preview", true)
		if material.shader == ViewMaterials.SHADER:
			material.set_shader_parameter(&"vm_ambient", Vector3(0.40, 0.44, 0.49))
			material.set_shader_parameter(&"vm_fill", 0.07)
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not mesh.has_meta(&"reflex_surface"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _resize_stage() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	var pixels := (size * get_global_transform_with_canvas().get_scale().abs()).max(Vector2(2, 2))
	var scale_limit := minf(1.0, minf(2304.0 / pixels.x, 1440.0 / pixels.y))
	_stage.size = Vector2i((pixels * scale_limit).round()).max(Vector2i(2, 2))
	_pose()

static func _rotation(angles: Vector2) -> Basis:
	var tilt := Basis(Vector3.BACK, deg_to_rad(-1.5)) * Basis(Vector3.RIGHT, deg_to_rad(angles.y))
	return tilt * Basis(Vector3.UP, deg_to_rad(angles.x))

func _bounds(rotation_basis: Basis) -> AABB:
	var pose := Transform3D(rotation_basis, Vector3.ZERO)
	var box := pose * _parts[0]
	for i in range(1, _parts.size()):
		box = box.merge(pose * _parts[i])
	return box

func _pose() -> void:
	if _parts.is_empty() or not is_visible_in_tree() or size.x < 2.0 or size.y < 2.0:
		return
	_pivot.basis = _rotation(HOME + _turn)
	var bounds := _home_box if _turn == Vector2.ZERO else _bounds(_pivot.basis)
	_camera.position = bounds.get_center() + Vector3.BACK * 2.0
	var aspect := float(_stage.size.x) / _stage.size.y
	# Keep a stable inspection scale through a turn, pulling back only at the frame edges.
	var home_size := maxf(_home_box.size.x / (aspect * 0.82), _home_box.size.y / 0.78)
	_camera.size = maxf(home_size, maxf(bounds.size.x / (aspect * 0.90), bounds.size.y / 0.88))
	_stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	hotspots_changed.emit()

func hotspot(slot_id: StringName) -> Vector2:
	if _model == null or not is_inside_tree() or String(slot_id) not in Catalog.SLOTS:
		return size * 0.5
	var mount := _model.to_global(Fittings.anchor(_weapon, slot_id))
	if slot_id == &"muzzle" and _muzzle != null:
		mount = _muzzle.global_position
	return _camera.unproject_position(mount) * size / Vector2(_stage.size)

func _on_visibility() -> void:
	set_process_input(is_visible_in_tree())
	if is_visible_in_tree():
		_resize_stage()
	else:
		_reset_turn()
		_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _reset_turn() -> void:
	_stick = Vector2.ZERO
	_dragging = false
	_turn = Vector2.ZERO
	set_process(false)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_stick = Vector2.ZERO
		_dragging = event.pressed
		set_process(not _dragging and _turn != Vector2.ZERO)
		accept_event()
	elif _dragging and event is InputEventMouseMotion:
		_turn = (_turn + event.relative * 0.24).clamp(-LIMIT, LIMIT)
		_pose()
		accept_event()

func _input(event: InputEvent) -> void:
	if _dragging or not event is InputEventJoypadMotion:
		return
	if event.axis != JOY_AXIS_RIGHT_X and event.axis != JOY_AXIS_RIGHT_Y:
		return
	var value := signf(event.axis_value) * maxf(0.0, absf(event.axis_value) - 0.18) / 0.82
	if event.axis == JOY_AXIS_RIGHT_X:
		_stick.x = value
	else:
		_stick.y = value
	set_process(_turn != _stick * LIMIT)

func _process(delta: float) -> void:
	var target := _stick * LIMIT
	_turn = _turn.lerp(target, 1.0 - exp(-12.0 * delta))
	if _turn.distance_squared_to(target) < 0.01:
		_turn = target
		set_process(false)
	_pose()
