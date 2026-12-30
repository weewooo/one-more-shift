extends Node
## Small pictures of guns for the loadout screen, made from the same models, sights, parts and skins as in a run.
## Every picture is one hidden viewport that draws once. New ones are built one per frame, so opening never stalls.

const ROT := Vector3(2, 98, 0)
const KEEP := 72                      ## pictures kept for quick returns
const Fittings := preload("res://game/weapons/attachment_visuals.gd")
const OPTIC_NODES := {&"red_dot": ["RedDotLens", "RedDotSight", "RedDot"], &"holo": ["Holo"], &"scope": ["Scope"], &"iron": ["IronRear", "RearSight", "SightPoint_Iron", "SightPoint"]}

var _shots := {}                      ## key -> SubViewport, oldest use first
var _queue: Array[Array] = []

## `focus` = "sight", "muzzle", "fore" or "grip" moves in on that spot, empty shows the whole gun.
func picture(id: StringName, optic: StringName, parts: Array, skin: WeaponSkin, px: Vector2i, focus := &"") -> Texture2D:
	var key := "%s %s %s %s %s %s" % [id, optic, ",".join(PackedStringArray(parts)), skin.id if skin != null else &"", px, focus]
	var vp: SubViewport = _shots.get(key)
	if vp == null:
		vp = SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.gui_disable_input = true
		vp.size = px
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE     # clears it while it waits: fresh video memory is coloured noise
		add_child(vp)
		_queue.append([vp, id, optic, parts.duplicate(), skin, focus])
		set_process(true)
	_shots.erase(key)
	_shots[key] = vp
	return vp.get_texture()

## Call after a screen has asked for everything it shows.
func trim() -> void:
	while _shots.size() > KEEP:
		var oldest: String = _shots.keys()[0]
		release(_shots[oldest])
		_shots[oldest].queue_free()
		_shots.erase(oldest)

func _exit_tree() -> void:
	for vp: SubViewport in _shots.values():
		release(vp)

func busy() -> bool:
	return not _queue.is_empty()

func _process(_dt: float) -> void:
	while not _queue.is_empty():
		var job: Array = _queue.pop_front()
		if is_instance_valid(job[0]) and not job[0].is_queued_for_deletion():
			_draw(job[0], job[1], job[2], job[3], job[4], job[5])
			return
	set_process(false)

func _draw(vp: SubViewport, id: StringName, optic: StringName, parts: Array, skin: WeaponSkin, focus: StringName) -> void:
	var pivot := Node3D.new()
	var camera := Camera3D.new()
	vp.add_child(pivot)
	vp.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = UiStyle.PREVIEW_KEY
	env.ambient_light_energy = 1.1
	camera.environment = env
	# Key, fill and rim of the big stage, stronger: a nearly black gun has to read at 100 pixels.
	for lamp: Array in [[Vector3(-35, -29, 0), Color("fff7ec"), 3.0 if skin != null else 7.5], [Vector3(12, 46, 0), UiStyle.PREVIEW_KEY, 1.6 if skin != null else 4.0], [Vector3(-32, 148, 0), UiStyle.PREVIEW_RIM, 7.0]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = lamp[0]
		light.light_color = lamp[1]
		light.light_energy = lamp[2]
		vp.add_child(light)
	var model := RevolverView.weapon_model(id)
	pivot.add_child(model)
	Fittings.fit(model, id, parts)
	if RevolverView.MODELS.has(id):
		RevolverView.apply_sights(model, id, optic)
	for material in paint(model, id, skin):
		if material.shader == ViewMaterials.SHADER:
			material.set_shader_parameter(&"vm_ambient", Vector3(0.95, 1.0, 1.08) * (0.4 if skin != null else 1.0))
	pivot.rotation_degrees = ROT
	var box := bounds(model)
	var aspect := float(vp.size.x) / vp.size.y
	var at := box.get_center()
	camera.size = maxf(box.size.y, box.size.x / aspect) * 1.12
	if focus != &"":
		at = spot(model, id, focus, optic)
		camera.size = minf(camera.size, 0.21 if focus == &"grip" else 0.17)
		if focus == &"muzzle":
			at.x += camera.size * aspect * 0.3     # the barrel fills the picture, not the air in front of it
	camera.position = Vector3(at.x, at.y, box.end.z + 1.0)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE

## Stock finish or skin on a model outside a run.
static func paint(model: Node3D, id: StringName, skin: WeaponSkin) -> Array[ShaderMaterial]:
	var materials: Array[ShaderMaterial] = []
	if DisplayServer.get_name() == "headless":
		return materials      # the dummy renderer has no shader data
	ViewMaterials.convert_tree(model, materials, RevolverView.MODELS.get(id, {}).get("tints", {}), id == &"revolver", false, skin)
	for material in materials:
		material.set_shader_parameter(&"preview", true)
		if material.shader == ViewMaterials.SHADER:
			material.set_shader_parameter(&"vm_ambient", Vector3(0.40, 0.44, 0.49))
			material.set_shader_parameter(&"vm_fill", 0.07)
	return materials

## Call before a painted model goes. The renderer still asks for the materials of a mesh while it is deleted.
static func release(root: Node) -> void:
	var alive: Array[Material] = []
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			alive.append(mesh.get_surface_override_material(i))
			mesh.set_surface_override_material(i, null)

## Visible geometry in world space.
static func bounds(root: Node3D) -> AABB:
	var box := AABB()
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh != null and mesh.is_visible_in_tree():
			var part := mesh.global_transform * mesh.get_aabb()
			box = part if not box.has_volume() else box.merge(part)
	return box

## World position of one of the places that can be changed.
static func spot(model: Node3D, id: StringName, place: StringName, optic: StringName) -> Vector3:
	if place == &"sight":
		for node_name: String in OPTIC_NODES.get(optic, OPTIC_NODES[&"iron"]):
			var node := model.find_child(node_name, true, false) as Node3D
			if node != null:
				var box := bounds(node)
				if node is MeshInstance3D:
					box = node.global_transform * node.get_aabb()
				return box.get_center() if box.has_volume() else node.global_position
	if place == &"muzzle":
		var tip := model.find_child("Muzzle", true, false) as Node3D
		if tip != null:
			return tip.global_position
	return model.to_global(Fittings.anchor(id, place))
