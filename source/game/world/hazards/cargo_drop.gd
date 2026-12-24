extends StaticBody3D
## Single-use suspended stamping dies. Only the striped release pin receives shots.
## The load is never a moving collider. It cannot pin a player or strand an enemy.
const HEIGHT := 4.65
const NET_CALLS: Array[StringName] = [&"net_hit"]
const RADIUS := 1.56
const WARN := 0.46
const FALL := 0.67
const END := WARN + FALL
var triggered := false
var _who: Variant              ## whose shot took the pin out
var spent := false
var age := 0.0
var _load: Node3D
var _support: Node3D
var _steel: StaticBody3D
var _ring: MeshInstance3D
var _pin: Node3D
var _airborne := {}
var _ceiling := 9.0

static func mount(parent: Node3D, floor_point: Vector3, ceiling: float) -> void:
	var drop := new()
	drop.name = "CargoDrop"
	drop.position = floor_point
	drop._ceiling = ceiling
	parent.add_child(drop)

func _ready() -> void:
	NetProp.bind(self, [&"triggered"], func() -> void:
		if triggered and age == 0.0:
			_release())
	set_physics_process(false)
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"no_grapple")
	_support = Node3D.new()
	add_child(_support)
	_load = Node3D.new()
	_load.position.y = HEIGHT
	add_child(_load)
	_steel = StaticBody3D.new()
	_steel.collision_layer = 1
	_steel.collision_mask = 0
	_steel.add_to_group(&"no_grapple")
	add_child(_steel)
	_collider(_steel, HEIGHT, RADIUS, 0.92)
	_pin = Node3D.new()
	_pin.position.y = HEIGHT - 0.52
	add_child(_pin)
	_collider(self, HEIGHT - 0.52, 0.47, 0.52)
	_disc(_pin, 0, 0.46, 0.12, &"lamp_red")
	_disc(_pin, 0.12, 0.47, 0.30, &"hazard")
	_disc(_pin, 0.42, 0.46, 0.10, &"lamp_red")
	_disc(_pin, -0.02, 0.26, 0.03, &"paint_white")
	_disc(_pin, -0.035, 0.14, 0.018, &"lamp_red")
	for i in 3:
		_disc(_load, i * 0.31, RADIUS, 0.26, &"steel_light" if i == 1 else &"steel")
		_disc(_load, i * 0.31 + 0.26, RADIUS * 0.96, 0.05, &"trim")
	for side: float in [-1, 1]:
		var z := side * 0.68
		_box(_load, Vector3(0, 1.01, z), Vector3(2.94, 0.16, 0.24), &"paint_yellow")
		_box(_support, Vector3(0, _ceiling - 0.12, z), Vector3(2.9, 0.24, 0.38), &"trim")
		for x: float in [-1.22, 1.22]:
			var span := _ceiling - HEIGHT - 1.1
			_box(_support, Vector3(x, _ceiling - span * 0.5, z), Vector3(0.06, span, 0.06), &"cable")
			_box(_load, Vector3(x, 0.54, z), Vector3(0.24, 1.09, 0.25), &"paint_yellow")
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = RADIUS - 0.085
	torus.outer_radius = RADIUS + 0.085
	torus.rings = 36
	torus.ring_segments = 6
	_ring.mesh = torus
	_ring.material_override = ChunkMats.get_mat(&"paint_yellow")
	_ring.position.y = 0.025
	_ring.scale.y = 0.16
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

func _collider(body: StaticBody3D, y: float, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = y + height * 0.5
	body.add_child(collision)

func _box(parent: Node3D, center: Vector3, size: Vector3, material: StringName) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_mesh(parent, center, mesh, material)

func _disc(parent: Node3D, y: float, radius: float, height: float, material: StringName) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	mesh.rings = 1
	_mesh(parent, Vector3.UP * (y + height * 0.5), mesh, material)

func _mesh(parent: Node3D, center: Vector3, mesh: Mesh, material: StringName) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = center
	part.material_override = ChunkMats.get_mat(material)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)

func apply_hit(amount: float, info: Dictionary = {}) -> bool:
	if amount <= 0 or triggered or not info.get("player_shot", false):
		return false
	if NetShare.guest():
		return NetProp.forward(self, amount, info)
	triggered = true
	_who = info.get("attacker")
	_release()
	return true

func net_hit(amount: float, packed: Dictionary, who: Node) -> void:
	apply_hit(amount, NetProp.unpack(packed, who))

## Host and solo by the shot, on the PC of the guest when the host says so.
func _release() -> void:
	collision_layer = 0
	if is_inside_tree():
		for target in get_tree().get_nodes_in_group(&"launchable"):
			if Launch.is_launched(target):
				_airborne[target.get_instance_id()] = true
		_pin.hide()
		_ring.material_override = ChunkMats.get_mat(&"lamp_red")
		HazardKit.sfx(self, _pin.global_position, "hazard_press_alarm", -4)
		HazardKit.fx(get_tree(), "spark", _pin.global_position, Vector3.DOWN, 0.68)
		set_physics_process(true)

static func bottom(t: float) -> float:
	var f := clampf((t - WARN) / FALL, 0.0, 1.0)
	return HEIGHT * (1.0 - f * f)

## A swept underside catches a launched victim even on a long physics tick.
static func crossed(local: Vector3, previous: float, now: float) -> bool:
	return now > WARN and previous < END and local.y >= bottom(now) and local.y <= bottom(previous) and Vector2(local.x, local.z).length_squared() <= RADIUS * RADIUS

func crush(target: Node, local_point: Vector3, previous: float) -> bool:
	if not triggered or spent or not is_instance_valid(target) or target.is_in_group(&"player") or NetShare.guest():
		return false
	if not crossed(local_point, previous, age):
		return false
	var tags := ["cargo_drop", "plate_shot"]
	if Launch.is_launched(target) and not _airborne.has(target.get_instance_id()):
		tags.append("plate_first")
	NetProp.credit(target, _who)
	var point := to_global(local_point) if is_inside_tree() else local_point
	return HazardKit.kill(target, "press", point, Vector3.DOWN, tags, get_instance_id())

func _physics_process(dt: float) -> void:
	var previous := age
	age += dt
	if age <= WARN:
		return
	if previous <= WARN:
		_steel.collision_layer = 0
		_support.hide()
		HazardKit.sfx(self, _load.global_position, "hazard_press_hiss", -6)
	_load.position.y = bottom(age)
	for target in get_tree().get_nodes_in_group(&"launchable"):
		if not target is Node3D or not target.has_method("aim_point") or target.is_in_group(&"player"):
			continue
		crush(target, to_local(target.aim_point()), previous)
	if age >= END:
		spent = true
		set_physics_process(false)
		_load.hide()
		_ring.hide()
		var hit := global_position + Vector3.UP * 0.09
		HazardKit.sfx(self, hit, "hazard_press_slam", 0.0, 0.03)
		HazardKit.noise(get_tree(), hit, 22)
		HazardKit.fx(get_tree(), "dust", hit, Vector3.UP, 1.7)
		HazardKit.fx(get_tree(), "debris", hit, Vector3.UP, 1.2)
		queue_free()
