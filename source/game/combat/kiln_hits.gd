extends Node
## One effect per primary impact. Only direct shots and resolved pellet batches
## call after_hit. Damageable remains the sole owner of damage and kill events.
const Electric := preload("res://game/fx/electric_execution.gd")
const BURN := &"KilnBurn"
const ARCS := &"kiln_arcs"
static var tune := preload("res://game/data/kiln_tuning.gd").new()

var _gun: WeaponDef
var _tier := 0
var _remaining := 0
var _elapsed := 0.0
var _dir := Vector3.ZERO

static func secondary(gun: WeaponDef, effect: StringName, tier: int, point: Vector3, dir: Vector3) -> Dictionary:
	# Do not replay a headshot, point-blank bonus, last round, airborne target
	# or pellet count from the original shot on another target or a later tick.
	return {"weapon": gun, "player_shot": true, "source": String(effect),
		"kiln_secondary": true, "kiln_effect": effect, "kiln_tier": clampi(tier, 0, 2),
		"point": point, "dir": dir, "normal": -dir, "impulse": 0.0, "tags": [String(effect)]}

static func after_hit(target: Node, info: Dictionary) -> void:
	if not is_instance_valid(target) or not target is Rifleman or not target.is_inside_tree() or target.is_queued_for_deletion():
		return
	if not info.get("player_shot", false) or info.get("kiln_secondary", false) or not info.has("health_before"):
		return
	var actor := target as Rifleman
	if actor.hunt == null or not actor.get_tree().get_meta(&"oms_survival", false):
		return
	var gun := info.get("weapon") as WeaponDef
	if not gun:
		return
	var tier := clampi(int(info.get("kiln_tier", 0)), 0, 2)
	var effect := StringName(info.get("kiln_effect", &""))
	if gun.id == &"kiln_arc" and effect == &"chain_spark":
		# A lethal primary impact is still conductive. Never select its corpse.
		var start: Vector3 = info.get("point", actor.aim_point())
		var victim := _nearest(actor, start, tune.arc_range[tier])
		if victim:
			var end := victim.aim_point()
			var arc := secondary(gun, effect, tier, end, start.direction_to(end))
			_draw_arc(actor, start, end)
			victim.damageable.take_damage(tune.arc_damage[tier], arc)
	elif gun.id == &"kiln_scatter" and effect == &"hot_pellets" and not actor.is_dead():
		if actor.has_node(NodePath(String(BURN))):
			return
		var burn := new()
		burn.name = BURN
		burn._gun = gun
		burn._tier = tier
		burn._remaining = tune.burn_ticks
		burn._dir = info.get("dir", Vector3.FORWARD)
		actor.add_child(burn)
		_ember(actor, info.get("point", actor.aim_point()))

static func _nearest(actor: Rifleman, origin: Vector3, radius: float) -> Rifleman:
	var candidates: Array[Rifleman] = []
	var distances := {}
	for node in actor.get_tree().get_nodes_in_group(&"enemy"):
		var other := node as Rifleman
		if not other or other == actor or other.hunt == null or other.is_queued_for_deletion() or other.is_dead():
			continue
		if other.is_rising() and other.hunt.depth > 1.2:
			continue
		var d := origin.distance_squared_to(other.aim_point())
		if d > radius * radius:
			continue
		candidates.append(other)
		distances[other] = d
	candidates.sort_custom(func(a: Rifleman, b: Rifleman) -> bool: return distances[a] < distances[b])
	var space := actor.get_world_3d().direct_space_state
	for i in mini(candidates.size(), tune.max_los_queries):
		var other := candidates[i]
		var query := PhysicsRayQueryParameters3D.create(origin, other.aim_point(), 1)
		query.hit_from_inside = true
		if space.intersect_ray(query).is_empty():
			return other
	return null

func _physics_process(dt: float) -> void:
	var actor := get_parent() as Rifleman
	if not actor or actor.is_dead() or actor.is_queued_for_deletion() or not get_tree().get_meta(&"oms_survival", false):
		queue_free()
		return
	_elapsed += dt * actor.local_time.scale
	if _elapsed < tune.burn_interval:
		return
	_elapsed -= tune.burn_interval
	_remaining -= 1
	var point := actor.aim_point()
	_ember(actor, point)
	var info := secondary(_gun, &"hot_pellets", _tier, point, _dir)
	var killed := actor.damageable.take_damage(tune.burn_damage[_tier], info)
	if killed or _remaining <= 0:
		set_physics_process(false)
		queue_free()

static func _ember(actor: Rifleman, point: Vector3) -> void:
	var fx := actor.get_node_or_null("/root/FxDirector")
	if fx and fx.visuals and fx.pools != null and not bool(FxQuality.read_setting(&"flash_reduction")):
		fx.pools.emit("spark", point, Vector3.UP, 0.30)

## One static ribbon with a single fade. No strobe, camera shake or point light.
static func _draw_arc(actor: Rifleman, start: Vector3, end: Vector3) -> void:
	var fx := actor.get_node_or_null("/root/FxDirector")
	if not fx or not fx.visuals or actor.get_tree().get_node_count_in_group(ARCS) >= tune.arc_slots:
		return
	var camera := actor.get_viewport().get_camera_3d()
	if not camera or start.is_equal_approx(end):
		return
	var reduced := bool(FxQuality.read_setting(&"flash_reduction"))
	var side := (end - start).cross(camera.global_basis.z).normalized()
	if side.is_zero_approx():
		side = camera.global_basis.x
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(0.22, 0.80, 1.0, 0.38 if reduced else 0.91)
	var strip := ImmediateMesh.new()
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, material)
	for p in Electric.path(Vector3.ZERO, end - start, side, 0.0, 1, 5 if reduced else 10):
		strip.surface_add_vertex(p - side * 0.014)
		strip.surface_add_vertex(p + side * 0.014)
	strip.surface_end()
	var arc := MeshInstance3D.new()
	arc.mesh = strip
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arc.top_level = true
	actor.add_child(arc)
	arc.global_position = start
	arc.add_to_group(ARCS)
	var fade := arc.create_tween()
	fade.tween_property(material, "albedo_color:a", 0.0, tune.arc_duration)
	fade.tween_callback(arc.queue_free)
