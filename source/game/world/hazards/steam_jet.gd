class_name SteamJet
extends StaticBody3D
## A shot opens the pressure valve. Only the resulting collision can hurt a
## target. The outlet points along local +Z and is mounted flush at z = 0.
const REACH := 8.0
const OUTLET := 0.39
const RECHARGE := 4.5
const PULSE := 0.42
const NET_CALLS: Array[StringName] = [&"net_hit", &"net_steam"]
var remaining := 0.0
var _pending := false
var _tags: Array = []
var _who: Variant              ## whose shot opened the valve
var _wheel: Node3D
var _lamp: StandardMaterial3D

static func mount(parent: Node3D, at: Vector3, yaw: float) -> void:
	var valve := SteamJet.new()
	valve.name = "SteamJet"
	valve.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	parent.add_child(valve)

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = 0.4
	shape.height = 0.36
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.rotation.x = PI * 0.5
	collider.position.z = 0.18
	add_child(collider)
	var dark := ChunkMats.get_mat(&"trim")
	var brass := ChunkMats.get_mat(&"pipe_brass")
	var paint := ChunkMats.get_mat(&"paint_yellow")
	_pipe(self, 0.37, 0.09, 0.045, dark)
	_pipe(self, 0.21, 0.19, 0.17, brass)
	_pipe(self, 0.16, 0.13, 0.31, dark)
	_pipe(self, 0.13, 0.02, 0.37, brass)
	_pipe(self, 0.10, 0.012, 0.38, dark)
	_wheel = Node3D.new()
	_wheel.position.z = 0.28
	add_child(_wheel)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.33
	rim.outer_radius = 0.396
	rim.rings = 24
	rim.ring_segments = 8
	_mesh(_wheel, rim, paint).rotation.x = PI * 0.5
	var spoke := BoxMesh.new()
	spoke.size = Vector3(0.048, 0.23, 0.05)
	for i in 5:
		var arm := _mesh(_wheel, spoke, paint)
		arm.rotation.z = TAU * i / 5.0
		arm.position = arm.basis.y * 0.244
	_lamp = StandardMaterial3D.new()
	_lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lamp := _mesh(_wheel, spoke, _lamp)
	lamp.position = Vector3(0, 0.25, 0.029)
	lamp.scale = Vector3(0.6, 0.69, 0.25)
	# The hub is the target: glowing orange-red means "shoot here", the same as on the hanging loads. Green belongs to the way out.
	_pipe(self, 0.085, 0.014, 0.392, _lamp)
	var sign := Label3D.new()
	sign.text = "STEAM"
	sign.font = UiStyle.hud_font()
	sign.font_size = 56
	sign.outline_size = 10
	sign.pixel_size = 0.003
	sign.position = Vector3(0, 0.53, 0.04)
	add_child(sign)
	NetProp.bind(self, [])
	_show_pressure()
	set_physics_process(_pending or remaining > 0)

func _mesh(parent: Node3D, mesh: Mesh, surface: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = surface
	parent.add_child(piece)
	return piece

func _pipe(parent: Node3D, radius: float, length: float, z: float, surface: Material) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = length
	tube.radial_segments = 20
	var piece := _mesh(parent, tube, surface)
	piece.rotation.x = PI * 0.5
	piece.position.z = z

func _show_pressure() -> void:
	_wheel.rotation.z = -TAU * remaining / RECHARGE
	_lamp.albedo_color = Color("ff5a3c") if remaining == 0.0 else Color("3a4448")

func apply_hit(amount: float, info: Dictionary = {}) -> bool:
	if remaining > 0.0 or amount <= 0.0 or not info.get("player_shot", false):
		return false
	if NetShare.guest():
		return NetProp.forward(self, amount, info)
	_who = info.get("attacker")
	_tags = Launch.merge_tags(info.get("tags", []), ["valve_shot", "steam_jet"])
	net_steam()
	if has_meta(&"net_hash"):
		NetShare.tell(self, &"net_steam", [])
	return true

func net_hit(amount: float, packed: Dictionary, who: Node) -> void:
	apply_hit(amount, NetProp.unpack(packed, who))

func net_steam() -> void:
	remaining = RECHARGE
	_pending = true
	set_physics_process(true)

func _physics_process(dt: float) -> void:
	if _pending:
		_pending = false
		_blast()
		_tags.clear()
	remaining = maxf(0.0, remaining - dt)
	_show_pressure()
	if remaining == 0.0:
		set_physics_process(false)

## Short cone with a hard range limit. Sideways offsets persist so alignment
## with an electrical cabinet or a gap in the railing matters.
static func impulse(offset: Vector3, axis: Vector3) -> Vector3:
	var d := axis.dot(offset)
	if d < 0.0 or d > REACH or (offset - axis * d).length() > 0.56 + d * 0.125:
		return Vector3.ZERO
	var t := d / REACH
	return axis * lerpf(19.0, 12.0, t) + Vector3.UP * lerpf(4.5, 3.2, t)

func _blast() -> void:
	var axis := global_basis.z.normalized()
	var origin := global_position + axis * OUTLET
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + axis * REACH, 1, [get_rid()])
	var hit := space.intersect_ray(ray)
	var length := REACH if hit.is_empty() else origin.distance_to(hit.position)
	for target in Launch.targets(get_tree()) if not NetShare.guest() else []:      # the host throws the enemies
		if not target.is_in_group(&"enemy") or not target.has_method("launch"):
			continue
		var point := Launch.point_of(target)
		var offset := point - origin
		var push := impulse(offset, axis)
		if push.is_zero_approx() or offset.dot(axis) > length:
			continue
		ray.to = point
		if space.intersect_ray(ray).is_empty():
			NetProp.credit(target, _who)
			Launch.launch(target, push, {"tags": _tags.duplicate(), "point": point, "dir": axis})
	HazardKit.sfx(self, origin, "hazard_press_hiss", -1.0)
	HazardKit.noise(get_tree(), origin, 1.0)
	if length > 0.35 and DisplayServer.get_name() != "headless":
		_steam(length)

func _steam(length: float) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.local_coords = true
	p.amount = 32
	p.lifetime = PULSE
	p.explosiveness = 0.52
	p.direction = Vector3.BACK
	p.spread = 7.0
	p.gravity = Vector3.UP * 1.2
	p.initial_velocity_max = (length - 0.3) / PULSE
	p.initial_velocity_min = p.initial_velocity_max * 0.58
	p.scale_amount_min = 0.45
	p.scale_amount_max = 0.96
	p.mesh = EnemyFx._billboard(false)
	p.color_ramp = Gradient.new()
	p.color_ramp.colors = PackedColorArray([Color(0.86, 0.95, 1.0, 0.75), Color(0.78, 0.86, 0.93, 0.0)])
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position.z = OUTLET
	add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
