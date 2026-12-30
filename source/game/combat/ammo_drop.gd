class_name AmmoDrop
extends Node3D
## One-time ammo pickup dropped by a dead target: auto-collected when the player comes within `radius`, despawns after `lifetime` s.
## The case uses the project's licensed military crate with a painted ammunition stencil.

const MAGS_PER_DROP := 1.0   ## each weapon's reserve rises by this many magazines
const HISTORY := &"recent_ammo_cases"
const HISTORY_SECONDS := 16.0
const HISTORY_LIMIT := 3
const PRESSURE_RANGE := 28.0
const ROLE_BONUS := {&"heavy": 0.15, &"grenadier": 0.08, &"sentinel": 0.05}

@export var radius := 1.7
@export var lifetime := 20.0
var age := 0.0
var collected := false
const CRATE := preload("res://assets/models/env/containers/military_crate.glb")
static var _case_mesh: Mesh
static var _finish: ShaderMaterial
var _case: MeshInstance3D
var _at := Vector3.INF             ## set by make(), the world is there only after entering the tree

## Equal fractions of a useful supply count equally across magazine sizes.
## Automatic and burst weapons spend rounds faster than single-shot weapons.
static func weapon_need(state: WeaponState) -> float:
	var capacity := state.mag_cap()
	var target := 4.0 if state.def.auto else (3.5 if state.def.burst_size > 1 else 3.0)
	var useful := minf(capacity * target, capacity + state.def.reserve_max)
	return 1.0 - smoothstep(0.0, useful, float(state.mag + state.reserve))

## Training dummies and fixed caches bypass this roll. WeaponHolder applies
## difficulty and arena/perk scaling to the grant, so don't scale it twice.
static func drop_chance(states: Array[WeaponState], role: StringName, nearby: bool,
		pressure := 0.0, recent := 0.0) -> float:
	if states.is_empty():
		return 0.0
	var mags := 0.0
	var sum := 0.0
	var highest := 0.0
	for state in states:
		mags += float(state.mag + state.reserve) / state.mag_cap()
		var deficit := weapon_need(state)
		sum += deficit
		highest = maxf(highest, deficit)
	if mags <= 1.0:
		return 1.0
	# A stocked secondary must not hide an empty primary, or vice versa.
	var need := lerpf(sum / states.size(), highest, 0.4)
	var chance := 0.12 + need * (0.62 + 0.16 * clampf(pressure, 0.0, 1.0))
	chance += float(ROLE_BONUS.get(role, 0.0))
	chance *= 1.0 - 0.45 * clampf(recent, 0.0, 1.0)
	return minf(0.95, chance * (0.5 if nearby else 1.0))

## Store only successful collections on this run's holder. Game-time timers
## stop during pause. No per-frame polling, global counters or save data.
static func _remember(holder: Node) -> void:
	var history: Array = holder.get_meta(HISTORY, [])
	while history.size() >= HISTORY_LIMIT:
		history.pop_front()
	history.append(holder.get_tree().create_timer(HISTORY_SECONDS, false, true))
	holder.set_meta(HISTORY, history)

static func recent_weight(holder: Node) -> float:
	var total := 0.0
	for timer: SceneTreeTimer in holder.get_meta(HISTORY, []):
		total += clampf(timer.time_left / HISTORY_SECONDS, 0.0, 1.0)
	return total / HISTORY_LIMIT

## Count nearby, living enemies already engaged with the player. A kill in a
## crowded room should not also count distant patrols in streamed rooms.
static func _pressure(player: Node3D) -> float:
	var count := 0
	for enemy in player.get_tree().get_nodes_in_group(&"enemy"):
		if not enemy is Node3D or enemy.is_queued_for_deletion() or not enemy.has_method("is_dead") or enemy.is_dead():
			continue
		if player.global_position.distance_squared_to(enemy.global_position) > PRESSURE_RANGE * PRESSURE_RANGE:
			continue
		var brain: Object = enemy.get("brain")
		if brain != null and brain.has_method("is_hostile") and brain.is_hostile():
			count += 1
			if count == 4:
				break
	return count / 4.0

static func _solo_director(tree: SceneTree) -> bool:
	return not tree.has_meta(&"oms_survival")

static func begin_survival(holder: Node) -> void:
	for state: WeaponState in holder.states:
		state.reserve = mini(state.reserve, state.mag_cap())
	holder._publish_ammo()

## Zombie sells ammo at walls and drops Full Load. Zombies only leave a case when the player is practically dry.
static func survival_chance(states: Array[WeaponState], nearby: bool) -> float:
	var remaining := 0.0
	for state in states:
		remaining += float(state.mag + state.reserve) / state.mag_cap()
	return 0.0 if remaining > 0.5 or nearby else 0.3

static func should_spawn(player: Node, role: StringName, point: Vector3, roll: float) -> bool:
	var holder: Variant = player.get("weapon_holder") if player != null else null
	if holder == null:
		return true
	var nearby := false
	for item in player.get_tree().get_nodes_in_group(&"ammo_drop"):
		if item is AmmoDrop and not item.collected and not item.is_queued_for_deletion() and item.global_position.distance_squared_to(point) < 36.0:
			nearby = true
			break
	var tree := player.get_tree()
	if preload("res://game/combat/scarce_ammo.gd").active(tree):
		return false                      # Push and Roaming: the dropped guns are the ammunition
	if tree.has_meta(&"oms_survival"):
		return roll < survival_chance(holder.states, nearby)
	if not _solo_director(tree):
		return false
	var pressure := _pressure(player) if player is Node3D else 0.0
	var chance := drop_chance(holder.states, role, nearby, pressure, recent_weight(holder))
	return chance >= 1.0 or roll < chance

## Lays a case down. For two there is one, seen by both: the host decides who gets it.
static func lay(at: Vector3, parent: Node) -> void:
	if NetShare.online():
		NetShare.spawn(&"ammo_case", {"at": at + NetShare.hub.origin()}, parent.get_tree().current_scene)
		return
	var drop := AmmoDrop.new()
	drop.name = "AmmoDrop"
	parent.add_child(drop)
	drop.global_position = at

## Maker for NetShare, runs on both PCs.
static func make(data: Dictionary) -> Node:
	if not data.get("at") is Vector3 or not (data["at"] as Vector3).is_finite():
		return null
	var drop := AmmoDrop.new()
	drop.name = "AmmoDrop"
	drop._at = (data["at"] as Vector3) - NetShare.hub.origin()
	return drop

## Guest: the host took it away. Beside it means: this player got it.
func net_end() -> void:
	var me := NetShare.player(NetShare.seat()) as Node3D
	if age < lifetime - 0.5 and me != null and me.global_position.distance_to(global_position) < radius + 1.2:
		preload("res://game/fx/juice.gd").took_ammo()
	queue_free()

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
	if _at.is_finite():
		global_position = _at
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
	if NetShare.guest():
		return
	for p in NetShare.players(get_tree()):
		var pl := p as Node3D   # duck-typed (no Player reference: keeps this script headless-loadable)
		if pl == null or collected or NetShare.down(pl):
			continue
		var flat := Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z)
		if flat.length() < radius and absf(pl.global_position.y - global_position.y) < 2.2 and pl.get("weapon_holder").add_ammo(MAGS_PER_DROP):
			collected = true
			if _solo_director(get_tree()):
				_remember(pl.get("weapon_holder"))
			if NetShare.seat_of(pl) == NetShare.seat():
				preload("res://game/fx/juice.gd").took_ammo()
			queue_free()
