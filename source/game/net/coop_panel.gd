extends StaticBody3D
## Collision is cleared only by a reliable host state. No local sprint,
## blast, damage receiver or autonomous prop simulation on either peer.
const SIZE := Vector3(1.6, 2.2, 0.08)
const RACK_SIZE := Vector3(1.44, 1.6, 0.44)
var insulator := false
var broken := false
var _pane: MeshInstance3D

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"surface_metal" if insulator else &"surface_glass")
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = RACK_SIZE if insulator else SIZE
	collider.shape = box
	add_child(collider)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("304047")
	steel.metallic = 0.65
	steel.roughness = 0.45
	var stripe := StandardMaterial3D.new()
	stripe.albedo_color = Color("e6ad55")
	if insulator:
		_build_rack(steel, stripe)
		return
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.35, 0.73, 0.78, 0.29)
	glass.roughness = 0.12
	_pane = _piece(self, Vector3.ZERO, SIZE, glass)
	for side in [-1, 1]:
		var rail := Vector3(side * 0.8, 0, 0)
		_piece(self, rail, Vector3(0.055, 2.2, 0.13), steel)
		_piece(self, rail + Vector3.DOWN * 1.04, Vector3(0.15, 0.12, 0.5), steel)
		_piece(self, rail + Vector3.UP * 0.88, Vector3(0.06, 0.14, 0.14), stripe)
		_piece(_pane, Vector3(0, 0.31, side * 0.043), Vector3(1.55, 0.038, 0.005), stripe)
		_piece(_pane, Vector3(0, 0.23, side * 0.043), Vector3(1.55, 0.012, 0.005), stripe)

func _build_rack(steel: Material, stripe: Material) -> void:
	var ceramic := StandardMaterial3D.new()
	ceramic.albedo_color = Color("e0e1cd")
	ceramic.roughness = 0.24
	_piece(self, Vector3.DOWN * 0.73, Vector3(1.44, 0.14, 0.44), steel)
	_pane = _piece(self, Vector3.ZERO, Vector3(1.35, 1.4, 0.1), steel)
	for sign_x in [-1, 1]:
		_piece(_pane, Vector3(sign_x * 0.66, 0, 0), Vector3(0.09, 1.52, 0.39), steel)
	for sign_y in [-1, 1]:
		_piece(_pane, Vector3(0, sign_y * 0.61, 0), Vector3(1.29, 0.12, 0.36), stripe)
	# Use one shared molded rib mesh across both faces of all three columns.
	var rib := CylinderMesh.new()
	rib.top_radius = 0.075
	rib.bottom_radius = 0.11
	rib.height = 0.1
	rib.radial_segments = 10
	rib.rings = 0
	rib.material = ceramic
	var caps := MultiMesh.new()
	caps.transform_format = MultiMesh.TRANSFORM_3D
	caps.mesh = rib
	caps.instance_count = 30
	var at := 0
	for column in [-1, 0, 1]:
		_piece(_pane, Vector3(column * 0.38, 0, 0), Vector3(0.09, 1.1, 0.29), stripe)
		for side in [-1, 1]:
			for row in 5:
				var pos := Vector3(column * 0.38, (row - 2) * 0.19, side * 0.11)
				caps.set_instance_transform(at, Transform3D(Basis.IDENTITY, pos))
				at += 1
	var display := MultiMeshInstance3D.new()
	display.multimesh = caps
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pane.add_child(display)

func _piece(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func sync_break(effects: bool) -> void:
	if broken:
		return
	broken = true
	collision_layer = 0
	if insulator:
		# The frame folds over its base. Only presentation animates; collision
		# disappears in the same authoritative step on both machines.
		if effects:
			Sfx.play_at(self, global_position, &"hazards/hazard_zap", &"", 0.07, -4.0)
			var fall := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			fall.tween_method(_fold, 0.0, PI * 0.5, 0.36)
			fall.tween_callback(func() -> void: Sfx.play_at(self, global_position, &"panel_rattle", &"", 0.06, -6.0))
		else:
			_fold(PI * 0.5)
		return
	_pane.hide()
	if effects:
		var pool := GlassShards.get_pool(get_tree())
		if pool:
			pool.burst(global_position, Vector3.RIGHT * SIZE.x * 0.5, Vector3.UP * SIZE.y * 0.5, Vector3.FORWARD, 18)
		Sfx.play_at(self, global_position, &"glass_break", &"", 0.04)

func _fold(angle: float) -> void:
	_pane.rotation.x = angle
	_pane.position = Vector3(0, 0.6 * (cos(angle) - 1.0), 0.6 * sin(angle))
