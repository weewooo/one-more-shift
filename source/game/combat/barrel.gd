class_name ExplosiveBarrel
extends LashableProp
## Red barrel: shot / hard-hit it explodes (radius damage + launch, tag environment:explosion), chaining to other barrels.
## Lashable and kickable like any prop; a kicked barrel keeps the kick tag into the blast. Respawns after `respawn_time` s.

## &"drum" = chemical drum of the works, &"gas" = heating gas bottle for villages, woods and streets. Same body, same blast.
var look: StringName = &"drum"
var damageable: Damageable
var _exploded := false
var _kicked := false

## Kick._hit forwards a damage event before the impulse. Even a damaged barrel must
## survive that event, and its next physical collision owns the explosion.
class BarrelHealth extends Damageable:
	func take_damage(amount: float, info: Dictionary = {}) -> bool:
		if alive and info.get("source") in ["kick", "slide_kick", "lash"]:
			info["lethal"] = false
			damaged.emit(0.0, info)
			var events := get_node_or_null("/root/Events") if is_inside_tree() else null
			if events:
				events.hit.emit(get_parent(), info)
			return false
		return super.take_damage(amount, info)
var _warning: Warn

func _init() -> void:
	respawn_time = 8.0

func _ready() -> void:
	size = Vector3(0.64, 0.93, 0.64)
	color = Color("963726")
	super._ready()
	mass = 25.0
	damageable = BarrelHealth.new()
	damageable.name = "Damageable"
	damageable.max_health = tuning.barrel_health
	add_child(damageable)
	damageable.died.connect(_on_died)
	if NetShare.guest():
		damageable.remote = func(amount: float, info: Dictionary) -> bool:
			if info.get("player_shot", false) or info.get("player_grenade", false):
				NetProp.forward(self, amount, info)
			return false

## Guest: it went off at the host.
func net_blast() -> void:
	if not _exploded:
		damageable.alive = false
		damageable.died.emit({})
		Events.killed.emit(self, {"source": "explosion", "attacker": self})

## Flight indicator on the chevron band (keeps the old material-like API: emission_enabled / emission_energy_multiplier).
## All resting barrels share one material. The first warning gives a barrel its own copy.
class Warn:
	var mat: ShaderMaterial
	var shared: ShaderMaterial
	var meshes: Array[MeshInstance3D] = []
	var glow := &"warn_energy"
	var emission_enabled := false:
		set(v):
			emission_enabled = v
			_push()
	var emission_energy_multiplier := 2.4:
		set(v):
			emission_energy_multiplier = v
			_push()
	func _push() -> void:
		if mat == null:
			if not emission_enabled or shared == null:
				return
			mat = shared.duplicate() as ShaderMaterial
			for mi in meshes:
				mi.material_override = mat
		if mat != null:
			mat.set_shader_parameter(glow, emission_energy_multiplier if emission_enabled else 0.0)

const Props := preload("res://game/world/dress/prop_kit.gd")
const MODEL := "res://assets/models/env/containers/barrel_steel_blue.glb"
const TEX := "res://assets/models/env/_tex/barrel_03_%s.jpg"
static var _drum: ShaderMaterial

## CC0 steel drum (barrel_03) repainted hazard red with a chevron band and flammable diamonds (hazard_barrel.gdshader),
## so it never reads like the blue non-explosive drum. Cylinder collision (rolls), origin = body centre.
func _build_body() -> void:
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.32
	shape.height = 0.93
	cs.shape = shape
	add_child(cs)
	_warning = Warn.new()
	var bottle := Props.mesh(&"gas_bottles") if look == &"gas" else null
	if bottle != null:
		var mi := MeshInstance3D.new()
		mi.name = "Model"
		mi.mesh = bottle
		mi.position.y = -0.465
		_warning.shared = PaintedMats.make(&"painted_steel", Color.WHITE, {"rough": 0.8, "strength": 0.4, "vertex_tint": 1.0, "second": 0.15, "lift_tone": Color(1.0, 0.35, 0.08)})
		_warning.glow = &"lift"
		_warning.meshes.append(mi)
		mi.material_override = _warning.shared
		add_child(mi)
		_warning.emission_enabled = false
		add_to_group(&"explosive")
		target_radius = 0.5
		return
	var ps := load(MODEL) as PackedScene
	if ps != null:
		var model := ps.instantiate() as Node3D
		model.name = "Model"
		for sb in model.find_children("*", "StaticBody3D", true, false):
			sb.get_parent().remove_child(sb)
			sb.free()
		if _drum == null:
			_drum = ShaderMaterial.new()
			_drum.shader = load("res://game/world/props/hazard_barrel.gdshader")
			_drum.set_shader_parameter(&"albedo_tex", load(TEX % "diff_9f32f2d1"))
			PaintedMats.fill(_drum, &"painted_steel", {"strength": 0.6})
		_warning.shared = _drum
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = _drum
			_warning.meshes.append(mi)
		model.position.y = -0.465
		add_child(model)
	_warning.emission_enabled = false
	add_to_group(&"explosive")
	target_radius = 0.5

func launch(vel: Vector3, info: Dictionary = {}) -> void:
	if _exploded:
		return
	super.launch(vel, info)
	_pending.clear()
	_prev_vel = linear_velocity
	if info.get("source") in ["kick", "slide_kick"]:
		_kicked = true
		_warning.emission_enabled = true
		_warning.emission_energy_multiplier = 0.75 if bool(FxQuality.read_setting(&"flash_reduction")) else 1.8

func _physics_process(dt: float) -> void:
	if _exploded:
		return
	super._physics_process(dt)
	if not _launched and _kicked:
		_kicked = false
		_warning.emission_enabled = false

func _on_contact(col: Object, n: Vector3, speed: float, vel: Vector3) -> void:
	if _exploded or not is_instance_valid(col) or (col is Node and col.is_in_group(&"player")):
		return
	# A stationary drum also receives impacts from incoming ragdolls and thrown props.
	var incoming: Node = col.get_meta(&"hazard_target") as Node if col.has_meta(&"hazard_target") else null
	if col is RagPart:
		incoming = col.owner_dummy
	elif col is LashableProp:
		incoming = col
	if is_instance_valid(incoming) and Launch.is_launched(incoming):
		var approach := Launch.lash_velocity(incoming).dot(n)
		if approach >= HIT_SPEED:
			var carried: Array = incoming.tags if incoming is LashableProp else incoming.launch_tags
			_ignite(carried)
			return
	# A contact normal points away from the obstacle. Ignore the floor when lifting
	# off, and ignore sustained contacts while sliding or being pushed.
	if vel.dot(n) >= 0.0:
		return
	var threshold := tuning.barrel_hard_impact
	if _launched and (_kicked or tags.has("lash")):
		threshold = HIT_SPEED
	if speed >= threshold:
		_ignite([])

func _ignite(carried: Array) -> void:
	if _exploded:
		return
	var impact_tags := Launch.merge_tags(tags, carried)
	if _kicked:
		impact_tags = Launch.merge_tags(impact_tags, ["barrel_kick"])
	damageable.take_damage(damageable.max_health * 2.0, {"source": "impact", "tags": impact_tags})

func apply_hit(amount: float, info: Dictionary = {}) -> bool:
	if info.get("source") == "enemy" and amount > 0.0:
		amount = damageable.max_health * 2.0
	return damageable.take_damage(amount, info)

func hard_impact(speed: float) -> void:
	if speed >= tuning.barrel_hard_impact:
		_ignite([])

func on_impact(speed: float, info: Dictionary) -> void:
	if speed >= HIT_SPEED and info.get("source") not in ["player", "kick", "slide_kick", "lash"]:
		_ignite(info.get("tags", []))

func _on_died(info: Dictionary) -> void:
	if _exploded:
		return
	# Remove the source before traversing the blast radius so chains cannot re-enter it.
	_exploded = true
	var carried := Launch.merge_tags(info.get("tags", []), tags)
	if _kicked:
		carried = Launch.merge_tags(carried, ["barrel_kick"])
	_kicked = false
	_warning.emission_enabled = false
	remove_from_group(Launch.PROP_GROUP)
	_explode(carried)

func _explode(carried: Array) -> void:
	if NetShare.online() and has_meta(&"net_hash"):
		NetShare.tell(self, &"net_blast", [])
	Explosion.detonate(self, global_position + Vector3(0, 0.5, 0), carried, tuning)
	visible = false
	freeze = true
	collision_layer = 0
	collision_mask = 0
	_launched = false
	tags = []
	get_tree().create_timer(respawn_time, false, true).timeout.connect(_respawn)

func _respawn() -> void:
	transform = _home
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	local_time.clear_all()
	local_time.scale = 1.0
	set_meta(&"lt_prev", 1.0)
	_pending.clear()
	_prev_vel = Vector3.ZERO
	add_to_group(Launch.PROP_GROUP)
	reset_physics_interpolation()
	damageable.reset()
	_exploded = false
	collision_layer = 1
	collision_mask = 1 | 8 | 16
	freeze = false
	visible = true
