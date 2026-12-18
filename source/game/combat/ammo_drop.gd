class_name AmmoDrop
extends Node3D
## One-time ammo pickup dropped by a dead target: auto-collected when the player comes within `radius`, despawns after `lifetime` s.
## The case uses the project's licensed military crate with a painted ammunition stencil.

const MAGS_PER_DROP := 1.0   ## each weapon's reserve rises by this many magazines

@export var radius := 1.7
@export var lifetime := 20.0
var age := 0.0
var collected := false
const CRATE := preload("res://assets/models/env/containers/military_crate.glb")
static var _case_mesh: Mesh
static var _finish: ShaderMaterial
var _case: MeshInstance3D

## Pure: adds `mags` magazines to each weapon's reserve (capped). True if anything changed.
static func give(states: Array[WeaponState], mags: float) -> bool:
	var changed := false
	for s in states:
		var before := s.reserve
		s.add_reserve(maxi(1, roundi(s.mag_cap() * mags)))
		changed = changed or s.reserve != before
	return changed

func _ready() -> void:
	add_to_group(&"ammo_drop")
	if _case_mesh == null:
		# Reuse only the visible surface. The prop's convex hull would stop the player and bullets.
		var crate := CRATE.instantiate()
		_case_mesh = (crate.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		var source := _case_mesh.surface_get_material(0) as StandardMaterial3D
		_finish = ShaderMaterial.new()
		_finish.shader = preload("res://game/combat/ammo_case.gdshader")
		_finish.set_shader_parameter(&"diffuse_map", source.albedo_texture)
		_finish.set_shader_parameter(&"normal_map", source.normal_texture)
		_finish.set_shader_parameter(&"orm_map", source.metallic_texture if source.metallic_texture != null else source.roughness_texture)
		crate.free()
	_case = MeshInstance3D.new()
	_case.mesh = _case_mesh
	_case.material_override = _finish
	_case.scale = Vector3.ONE * 0.69
	add_child(_case)

func _ground_case() -> void:
	# The caller assigns the spawn position after add_child. Sample the floor once on the first tick.
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.2, global_position + Vector3.DOWN * 24.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.normal.y > 0.55:
		global_position = hit.position
		global_basis = Basis(Quaternion(Vector3.UP, hit.normal))
	_case.rotation.y = PI / 2.0 + 0.32 * sin(global_position.x + global_position.z)
	reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	if age == 0.0:
		_ground_case()
	age += dt
	if lifetime - age < 1.0:
		_case.transparency = clampf(1.0 - (lifetime - age), 0.0, 1.0)
	if age >= lifetime:
		queue_free()
		return
	for p in get_tree().get_nodes_in_group(&"player"):
		var pl := p as Node3D   # duck-typed (no Player reference: keeps this script headless-loadable)
		if pl == null or collected:
			continue
		var flat := Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z)
		if flat.length() < radius and absf(pl.global_position.y - global_position.y) < 2.2 and pl.get("weapon_holder").add_ammo(MAGS_PER_DROP):
			collected = true
			Sfx.play(&"revolver_cock", 0.03)
			queue_free()
