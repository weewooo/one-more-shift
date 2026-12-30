class_name HealthDrop
extends Node3D
## Health pickup dropped by dead enemies in the arena run (scarce: chance = BASE_CHANCE * RunModifiers.health_drop_mult).
## Same pattern as AmmoDrop: auto-collected when the player walks over it (only while hurt), despawns after `lifetime`.

const BASE_CHANCE := 0.12
const HEAL := 25.0
const RUN_MODS := preload("res://game/modes/run_modifiers.gd")

@export var radius := 1.7
@export var lifetime := 25.0
var age := 0.0
var collected := false
var _mesh_root: Node3D

## Pure: drop chance 0..1 for a modifier multiplier.
static func chance(mult: float) -> float:
	return clampf(BASE_CHANCE * mult, 0.0, 1.0)

## Pure: roll against `roll` (0..1).
static func should_drop(roll: float, mult: float) -> bool:
	return roll < chance(mult)

## Heal amount scaled by the modifier (never below 1).
static func heal_amount(mult: float) -> float:
	return maxf(1.0, HEAL * clampf(mult, 0.5, 2.0))

## Events.killed hook (arena only): enemies roll for a drop at their position.
static func on_killed(tree: SceneTree, target: Node, _info: Dictionary = {}) -> HealthDrop:
	var t := target as Node3D
	if t == null or not t.is_in_group(&"enemy") or tree.current_scene == null:
		return null
	var mult: float = RUN_MODS.of(tree).health_drop_mult
	if not should_drop(randf(), mult):
		return null
	var d := HealthDrop.new()
	d.name = "HealthDrop"
	tree.current_scene.add_child(d)
	d.global_position = t.global_position + Vector3(0.0, 0.05, 0.0)
	return d

func _ready() -> void:
	add_to_group(&"health_drop")
	_mesh_root = Node3D.new()
	_mesh_root.position.y = 0.4
	add_child(_mesh_root)
	var col := Color(0.9, 0.12, 0.14)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.2
	for sz in [Vector3(0.34, 0.1, 0.1), Vector3(0.1, 0.1, 0.34)]:   # a flat plus sign
		var b := BoxMesh.new()
		b.size = sz
		var mi := MeshInstance3D.new()
		mi.mesh = b
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mesh_root.add_child(mi)

func _process(dt: float) -> void:
	_mesh_root.rotation.y += dt * 2.0
	_mesh_root.position.y = 0.4 + sin(age * 3.0) * 0.05
	_mesh_root.visible = lifetime - age > 4.0 or int(age * 8.0) % 2 == 0

func _physics_process(dt: float) -> void:
	age += dt
	if age >= lifetime:
		queue_free()
		return
	if collected:
		return
	for p in get_tree().get_nodes_in_group(&"player"):
		var pl := p as Node3D
		if pl == null:
			continue
		var flat := Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z)
		if flat.length() >= radius or absf(pl.global_position.y - global_position.y) >= 2.2:
			continue
		var h = pl.get("health")
		if h == null or h.damageable == null or h.damageable.health >= h.damageable.max_health or not h.damageable.alive:
			continue
		h.restore(heal_amount(RUN_MODS.of(get_tree()).health_drop_mult / 0.4))
		collected = true
		preload("res://game/fx/juice.gd").took_health()
		queue_free()
		return
