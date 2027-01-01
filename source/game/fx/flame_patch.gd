extends MultiMeshInstance3D
## Short fire on the floor where pellets of the Furnace 8 landed. Lights whoever walks through and the barrel next to it. A guest's fire
## goes to the host as a claimed hit like his bullets do.
const Hits := preload("res://game/combat/kiln_hits.gd")
const Flames := preload("res://game/fx/body_flames.gd")
const GROUP := &"kiln_patches"
const COUNT := 6
var gun: WeaponDef
var by: Variant
var _age := 0.0
var _next := 0.12
var _done := {}

static func light(world: Node3D, at: Vector3, weapon: WeaponDef, who: Variant) -> void:
	var old := world.get_tree().get_nodes_in_group(GROUP)
	for n: Node3D in old:
		if n.global_position.distance_to(at) < 0.8 and not n.is_queued_for_deletion():
			n._age = minf(n._age, 0.2)
			return
	if old.size() >= Hits.tune.patch_slots:
		old[0].queue_free()
	var n: MultiMeshInstance3D = (load("res://game/fx/flame_patch.gd") as GDScript).new()
	n.gun = weapon
	n.by = who
	world.add_child(n)
	n.global_position = at

func _ready() -> void:
	add_to_group(GROUP)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if DisplayServer.get_name() == "headless":
		return
	multimesh = Flames.sheet(COUNT)
	for i in COUNT:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * (0.0 if i == 0 else randf_range(0.18, 0.46))
		var size := 0.62 if i == 0 else randf_range(0.28, 0.46)
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size, size * 1.1, size)), way + Vector3.DOWN * 0.02))
		multimesh.set_instance_custom_data(i, Color(i * 0.41, 0.0, 0.0, 0.0))

func _process(_dt: float) -> void:
	if multimesh == null:
		return
	var grow := smoothstep(0.0, 0.1, _age) * (1.0 - smoothstep(Hits.tune.patch_time * 0.65, Hits.tune.patch_time, _age))
	for i in COUNT:
		multimesh.set_instance_custom_data(i, Color(i * 0.41, grow, 0.0, 0.0))

func _physics_process(dt: float) -> void:
	_age += dt
	_next -= dt
	if _age >= Hits.tune.patch_time:
		queue_free()
		return
	if _next > 0.0:
		return
	_next = 0.2
	var tier := clampi(int(gun.get_meta(&"kiln_tier", 0)), 0, 2)
	var info := Hits.secondary(gun, Hits.FIRE, tier, global_position, Vector3.UP, by if not NetShare.guest() else null)
	Hits.kindle(global_position, get_tree(), info)
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Rifleman
		if e == null or e.is_dead() or e.is_rising() or _done.has(e.get_instance_id()):
			continue
		var gap := e.global_position - global_position
		if absf(gap.y) > 0.8 or gap.slide(Vector3.UP).length() > Hits.tune.patch_reach:
			continue
		_done[e.get_instance_id()] = true
		var hot := info.duplicate()
		hot["tags"] = [String(Hits.FIRE)]
		hot["kiln_lights"] = true
		hot["point"] = e.aim_point()
		e.damageable.take_damage(Hits.tune.burn_damage[tier], hot)
		Hits.after_hit(e, hot)
