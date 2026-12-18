extends SubViewportContainer
## Large side view of the same model and mounted sights used during a run (drag to rotate). The background is transparent so
## the panel can draw a quiet dark ground behind it. Static helpers also bake small per-weapon thumbnails from the same rig.

const ROT := Vector3(2, 74, 0)
const Progress := preload("res://game/progress/attachment_progress.gd")
const Fittings := preload("res://game/weapons/attachment_visuals.gd")

var _pivot := Node3D.new()
var _camera := Camera3D.new()
var _stage := SubViewport.new()
var _id: StringName
var _model: Node3D
var _bounds := AABB()

func _init() -> void:
	stretch = true
	custom_minimum_size = Vector2(420, 220)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = CURSOR_DRAG
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_4X
	_stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_stage)
	build_rig(_stage, _pivot, _camera)
	resized.connect(_refit)

## Camera, ambient and two lights inside `vp` (shared by the big preview and the thumbnails).
static func build_rig(vp: SubViewport, pivot: Node3D, camera: Camera3D) -> void:
	vp.add_child(pivot)
	vp.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z = 3
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = UiStyle.PREVIEW_KEY
	env.ambient_light_energy = 0.78
	camera.environment = env
	for rim in [false, true]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-32 if rim else -54, 138 if rim else -46, 0)
		light.light_color = UiStyle.PREVIEW_RIM if rim else UiStyle.PREVIEW_KEY
		light.light_energy = 4.8 if rim else 3.2
		vp.add_child(light)

## Builds the weapon model into `pivot`, centred. Returns its bounds (model space).
static func load_model(pivot: Node3D, id: StringName) -> Dictionary:
	var view := load("res://game/weapons/revolver_view.gd") as GDScript
	var model: Node3D = view.weapon_model(id)
	var parts := Progress.equipped(id)
	Fittings.fit(model, id, parts)
	model.set_meta(&"preview_parts", parts)
	var materials: Array[ShaderMaterial] = []
	ViewMaterials.convert_tree(model, materials, view.MODELS[id]["tints"], id == &"revolver", false)
	for material in materials:
		material.set_shader_parameter(&"preview", true)
	pivot.add_child(model)
	pivot.rotation = Vector3.ZERO
	var bounds := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := mesh.global_transform * mesh.get_aabb()
		bounds = bounds.merge(part) if bounds.has_volume() else part
	model.position -= bounds.get_center()
	pivot.rotation_degrees = ROT
	return {"model": model, "bounds": bounds, "view": view}

## Orthographic size that keeps the whole gun in frame for a viewport aspect (width / height).
static func fit_size(bounds: AABB, aspect: float) -> float:
	var width := bounds.size.z * 0.97 + bounds.size.x * 0.28
	return maxf(bounds.size.y * 1.08, width / maxf(aspect, 0.2)) * 1.10

func inspect(id: StringName) -> void:
	if _id != id or not is_instance_valid(_model) or _model.get_meta(&"preview_parts", []) != Progress.equipped(id):
		if _model:
			_model.hide()
			_model.queue_free()
		_id = id
		var r := load_model(_pivot, id)
		_model = r["model"]
		_bounds = r["bounds"]
		_refit()
	(load("res://game/weapons/revolver_view.gd") as GDScript).apply_sights(_model, id, Loadout.optic_of(id))

func _refit() -> void:
	if _model == null:
		return
	var s := size
	var rotated := Transform3D(_pivot.basis, Vector3.ZERO) * _bounds
	_camera.size = maxf(fit_size(_bounds, s.x / maxf(s.y, 1.0)), rotated.size.y * 1.06)

## Small baked picture of `id` with its current optic. The viewport renders once; refresh with bake_thumb again after an
## optic change. `owner_node` keeps the viewport alive (must not be a SubViewportContainer, which would resize it).
static func bake_thumb(owner_node: Node, id: StringName, px := Vector2i(280, 120), existing: SubViewport = null) -> SubViewport:
	var vp := existing
	var pivot: Node3D
	if vp != null and (vp.get_meta(&"model") as Node).get_meta(&"preview_parts", []) != Progress.equipped(id):
		vp.queue_free()
		vp = null
	if vp == null:
		vp = SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.size = px
		vp.msaa_3d = Viewport.MSAA_4X
		pivot = Node3D.new()
		var cam := Camera3D.new()
		owner_node.add_child(vp)
		build_rig(vp, pivot, cam)
		var r := load_model(pivot, id)
		cam.size = fit_size(r["bounds"], float(px.x) / float(px.y))
		vp.set_meta(&"model", r["model"])
	(load("res://game/weapons/revolver_view.gd") as GDScript).apply_sights(vp.get_meta(&"model"), id, Loadout.optic_of(id))
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	return vp

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
		_pivot.rotation_degrees = ROT
		_refit()
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_pivot.rotation.y += event.relative.x * 0.012
		_pivot.rotation.x = clampf(_pivot.rotation.x + event.relative.y * 0.006, -0.22, 0.22)
		_refit()
