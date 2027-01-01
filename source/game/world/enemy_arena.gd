class_name EnemyArena
extends Node3D
## Enemy test arena (50 x 40 m warehouse blockout, two levels, ramp). Built in code; navmesh baked at start.
## Run: `.\tools\run.ps1 res://game/world/enemy_arena.tscn`  (or `-- --arena` with the main scene is NOT needed).
## Markers (groups): cover_point, enemy_spawn, spike_wall_spot, barrel_spot, player_start. Riflemen respawn out of the player's view.

const RIFLEMAN := preload("res://game/enemies/rifleman.tscn")
const RouteSeal := preload("res://game/world/chunks/route_seal.gd")
const W := 50.0
const D := 40.0
const MIN_SPAWN_DIST := 18.0
const RESPAWN_TIME := 3.5
const TARGET_ALIVE := 5

@export var spawn_on_start := true
@export var build_hazards := true
var nav_region: NavigationRegion3D
var _respawn: Array[float] = []
var room_number := 1
var _spawn_count := 0
var goal
var rogue: ArenaRun            ## set in roguelike mode (tree meta ArenaRun.META): chunk rooms + waves + upgrades instead of the fixed hall
var main_exit := {}                ## RoomTransitions.build_main result: point, zone, kind
var exit_zone := AABB()            ## always-open main route trigger
var bonus_zone := AABB(Vector3(25.0, -0.5, -2.0), Vector3(2.5, 4.4, 4.0))   ## roller-door tunnel trigger (only when opened)

## Pure: a spawn marker is allowed when far from the player and not in the player's view (cone or clear line of sight).
static func spawn_allowed(player_pos: Vector3, player_fwd: Vector3, spot: Vector3, los_clear: bool, min_dist := MIN_SPAWN_DIST) -> bool:
	var to := spot - player_pos
	if to.length() < min_dist:
		return false
	var f := Vector3(player_fwd.x, 0, player_fwd.z)
	var t := Vector3(to.x, 0, to.z)
	var in_view := f.length() > 0.01 and t.length() > 0.01 and rad_to_deg(f.angle_to(t)) < 70.0
	return not (in_view and los_clear)

func _ready() -> void:
	var run: Dictionary = get_tree().get_meta(&"next_arena", {})
	if not run.is_empty():
		room_number = run.room
		get_tree().remove_meta(&"next_arena")
	# A Zombie launch must never fall back to the firearm training roster.
	if spawn_on_start and get_tree().get_meta(&"oms_survival", false) and not ArenaRun.active(get_tree()):
		ArenaRun.begin(get_tree(), randi())
	if spawn_on_start and ArenaRun.active(get_tree()):
		_ready_rogue()
		return
	_build()
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavigationRegion3D"
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 40.0
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nav_region.navigation_mesh = nm
	add_child(nav_region)
	for c in get_children():
		if c is StaticBody3D:
			c.reparent(nav_region, false)
	nav_region.bake_navigation_mesh(false)
	# Subscribe before the player's initial health and loadout events.
	# Resolve UI and player at runtime so headless -s tests don't require autoloads.
	var ui := Node.new()
	ui.name = "UI"
	ui.set_script(load("res://game/ui/ui_root.gd"))
	add_child(ui)
	var pl := (load("res://game/player/player.tscn") as PackedScene).instantiate() as Node3D
	pl.name = "Player"
	pl.position = Vector3(-21, 0.1, 15)
	add_child(pl)
	pl.get_node("CameraRig").yaw = -PI * 0.25
	# safety net: invisible player-only containment over the outer walls + respawn on falling out
	FallGuard.add_clip_box(self, AABB(Vector3(-W * 0.5, -1.0, -D * 0.5), Vector3(W * 0.5 + 37.0, 16.0, D)))
	FallGuard.attach(self, pl as CharacterBody3D)
	var net := get_node_or_null("/root/Net")   # by path: autoload identifiers do not exist in `-s` test runs
	if net != null and net.active:
		net.world_ready.call_deferred(self, pl, "arena")
	if spawn_on_start:
		pl.skillshots.total = run.get("points", 0)
		ui.feed.total = pl.skillshots.total
		goal = load("res://game/ui/room_goal.gd").new()
		goal.name = "RoomGoal"
		add_child(goal)
		_initial_spawn.call_deferred()

## Roguelike arena: no fixed hall; ArenaRun builds a seeded chunk room per wave and spawns the enemies itself.
func _ready_rogue() -> void:
	var ui := Node.new()
	ui.name = "UI"
	ui.set_script(load("res://game/ui/ui_root.gd"))
	add_child(ui)
	var pl := (load("res://game/player/player.tscn") as PackedScene).instantiate() as Node3D
	pl.name = "Player"
	add_child(pl)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.11, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.64, 0.6)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 0.9
	add_child(sun)
	FallGuard.attach(self, pl as CharacterBody3D)
	var net := get_node_or_null("/root/Net")   # by path: autoload identifiers do not exist in `-s` test runs
	if net != null and net.active:
		net.world_ready.call_deferred(self, pl, "arena")
	if not get_tree().get_meta(&"oms_survival", false):
		child_entered_tree.connect(_close_ports)
	rogue = ArenaRun.new()
	rogue.name = "ArenaRun"
	rogue.arena = self
	add_child(rogue)
	rogue.start.call_deferred(pl)

## A wave room stands alone. Without gates its doors open onto the empty background.
func _close_ports(node: Node) -> void:
	if node is ChunkBase:
		RouteSeal.close_room.call_deferred(node)

func _initial_spawn() -> void:
	for _frame in 2:
		if not is_inside_tree():
			return
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	var n := 0
	for attempt in 6:   # hall 1 must show at least 4 enemies early; retry while spawn spots are in the player's view
		var spots := get_tree().get_nodes_in_group(&"enemy_spawn")
		spots.shuffle()
		for s in spots:
			if n >= TARGET_ALIVE:
				break
			if _spot_ok(s as Node3D):
				spawn_at(s as Node3D, n % 3 == 2)
				n += 1
		if n >= 4 or not is_inside_tree():
			break
		await get_tree().create_timer(0.5).timeout

## Enemy mix per hall: hall 1 rifle + shotgun, hall 2 adds flankers, hall 3 rushers, later heavy and grenadier (masked specialist).
static func mix_for(room: int) -> Array:
	if room <= 1:
		return [&"rifleman", &"shotgunner", &"rifleman", &"shotgunner", &"rifleman"]
	if room == 2:
		return [&"rifleman", &"shotgunner", &"flanker", &"rifleman", &"shotgunner"]
	if room == 3:
		return [&"rifleman", &"rusher", &"shotgunner", &"flanker", &"rusher"]
	return [&"rifleman", &"heavy", &"rusher", &"grenadier", &"shotgunner", &"flanker"]

func spawn_at(spot: Node3D, skin_b := false) -> Rifleman:
	if (rogue != null and rogue.survival) or get_tree().get_meta(&"oms_survival", false):
		return null
	var e := RIFLEMAN.instantiate() as Rifleman
	e.in_parts = rogue != null
	var mix := mix_for(room_number)
	var kind: StringName = mix[_spawn_count % mix.size()]
	e.skin_b = skin_b if kind != &"grenadier" else true
	e.variant = kind
	e.equipment_seed = hash([room_number, _spawn_count])
	_spawn_count += 1
	add_child(e)
	e.global_position = spot.global_position
	e.rotation.y = spot.global_rotation.y
	e.home = e.global_position
	return e

func _spot_ok(spot: Node3D) -> bool:
	var ps := get_tree().get_nodes_in_group(&"player")
	if ps.is_empty():
		return true
	var p := ps[0] as Node3D
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if not enemy.is_dead() and enemy.global_position.distance_squared_to(spot.global_position) < 4.0:
			return false
	var cam := p.get_node_or_null("CameraRig/Camera3D") as Camera3D
	var fwd: Vector3 = -cam.global_basis.z if cam != null else -p.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 1.6, 0), spot.global_position + Vector3(0, 1.6, 0), 1)
	var clear := get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	return spawn_allowed(p.global_position, fwd, spot.global_position, clear)

func _physics_process(dt: float) -> void:
	if not spawn_on_start or rogue != null or goal.unlocked:
		return
	var alive := 0
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if is_instance_valid(e) and not e.is_dead():
			alive += 1
			if e.ai_enabled and e.brain.state == EnemyBrain.State.IDLE and e.brain.time_in_state > 6.0:
				e.brain.notify_hurt($Player.global_position, 1.0)
	# Initial spawns can fill vacancies while a respawn timer is still pending.
	while alive + _respawn.size() > TARGET_ALIVE and not _respawn.is_empty():
		_respawn.pop_back()
	if alive + _respawn.size() < TARGET_ALIVE:
		_respawn.append(RESPAWN_TIME + _respawn.size() * 0.55)
	if alive == 0 and not _respawn.is_empty():
		_respawn[0] = minf(_respawn[0], 0.65)
	for i in range(_respawn.size() - 1, -1, -1):
		_respawn[i] -= dt
		if _respawn[i] <= 0.0:
			_respawn[i] = 0.4
			var spots := get_tree().get_nodes_in_group(&"enemy_spawn")
			spots.shuffle()
			for s in spots:
				if _spot_ok(s as Node3D):
					spawn_at(s as Node3D, randf() < 0.4)
					_respawn.remove_at(i)
					break

# ---------------------------------------------------------------- blockout

func _build() -> void:
	var hw := W * 0.5
	var hd := D * 0.5
	_box("Floor", Vector3(0, -0.5, 0), Vector3(W, 1, D))
	_box("WallN", Vector3(0, 5, -hd - 0.5), Vector3(W + 2, 10, 1), true)
	_box("WallS", Vector3(0, 5, hd + 0.5), Vector3(W + 2, 10, 1), true)
	main_exit = RoomTransitions.build_main(self, room_number)
	exit_zone = main_exit.zone
	for side in [-1, 1]:
		_box("WallTunnel%d" % side, Vector3(hw + 4, 2, side * 2.2), Vector3(8, 4, 0.4))
	_box("WallHeader", Vector3(hw + 4, 7, 0), Vector3(8, 6, 4))
	_box("WallBack", Vector3(hw + 8, 2, 0), Vector3(0.5, 4, 4))
	_box("FloorExit", Vector3(hw + 4, -0.5, 0), Vector3(8, 1, 4))
	var door := RollerDoor.new()
	door.name = "Shutter"
	door.position = Vector3(hw + 0.15, 2, 0)
	add_child(door)
	_box("WallW", Vector3(-hw - 0.5, 5, 0), Vector3(1, 10, D), true)
	# wallrun corridor
	_box("RunWallA", Vector3(-6, 3, 4), Vector3(0.5, 6, 12), true)
	_box("RunWallB", Vector3(-10.5, 3, 4), Vector3(0.5, 6, 12), true)
	# cover: crates, barriers, pallet racks
	var covers := [
		["Crate1", Vector3(-12, 0.6, 10), Vector3(2.4, 1.2, 1.2)], ["Crate2", Vector3(-4, 0.6, 12), Vector3(1.2, 1.2, 2.4)],
		["Crate3", Vector3(2, 0.75, 8), Vector3(1.5, 1.5, 1.5)], ["Barrier1", Vector3(6, 0.5, 14), Vector3(4, 1.0, 0.6)],
		["Barrier2", Vector3(-2, 0.5, -3), Vector3(4, 1.0, 0.6)], ["Crate4", Vector3(-16, 0.6, -8), Vector3(2.4, 1.2, 1.2)],
		["Crate5", Vector3(5, 0.6, 0), Vector3(1.2, 1.2, 2.4)], ["Barrier3", Vector3(-9, 0.5, -14), Vector3(0.6, 1.0, 4)],
		["Rack1", Vector3(-18, 1.4, 0), Vector3(1.2, 2.8, 8)], ["Rack2", Vector3(0, 1.4, -10), Vector3(8, 2.8, 1.2)],
		["Rack3", Vector3(14, 1.4, 12), Vector3(8, 2.8, 1.2)], ["Crate6", Vector3(10, 0.6, 3), Vector3(2.4, 1.2, 1.2)],
	]
	# Rotate the freestanding rack layout, keeping the ramp and spawn lanes clear.
	match (room_number - 1) % 3:
		1:
			covers[8] = ["Rack1", Vector3(-16, 1.4, -2), Vector3(8, 2.8, 1.2)]
			covers[9] = ["Rack2", Vector3(2, 1.4, -8), Vector3(1.2, 2.8, 6)]
			covers[10] = ["Rack3", Vector3(15, 1.4, 7), Vector3(1.2, 2.8, 8)]
		2:
			covers[8] = ["Rack1", Vector3(-19, 1.4, 4), Vector3(1.2, 2.8, 7)]
			covers[9] = ["Rack2", Vector3(7, 1.4, -5), Vector3(7, 2.8, 1.2)]
			covers[10] = ["Rack3", Vector3(16, 1.4, 5), Vector3(8, 2.8, 1.2)]
	for c in covers:
		_box(c[0], c[1], c[2])
		_cover_markers(c[1], c[2])
	# second level (mezzanine) with a ramp, guard rail on three sides
	_box("Mezzanine", Vector3(15.5, 3.45, -13), Vector3(19, 0.3, 12))
	_box("MezzRailN", Vector3(15.5, 4.1, -18.85), Vector3(19, 1.0, 0.3))
	_box("MezzRailS", Vector3(15.5, 4.1, -7.15), Vector3(19, 1.0, 0.3))
	if RoomTransitions.variant_for(room_number) == RoomTransitions.CATWALK:   # the catwalk leaves the mezzanine here
		_box("MezzRailE1", Vector3(24.85, 4.1, -16.75), Vector3(0.3, 1.0, 4.5))
		_box("MezzRailE2", Vector3(24.85, 4.1, -8.75), Vector3(0.3, 1.0, 3.5))
	else:
		_box("MezzRailE", Vector3(24.85, 4.1, -13), Vector3(0.3, 1.0, 12))
	_box("MezzPostA", Vector3(7.0, 1.65, -17.5), Vector3(0.5, 3.3, 0.5))
	_box("MezzPostB", Vector3(7.0, 1.65, -8.5), Vector3(0.5, 3.3, 0.5))
	_ramp("Ramp", Vector3(-3, 0, -13), Vector3(6.04, 3.6, -13), 3.2)     # ends level with the deck: at 3.3 it stopped everybody 0.3 below
	_box("MezzCrate", Vector3(17, 4.2, -12), Vector3(2, 1.2, 1.2))
	_cover_markers(Vector3(17, 4.2, -12), Vector3(2, 1.2, 1.2))
	# grapple beams (overhead)
	_box("GrappleBeamA", Vector3(0, 8.5, 0), Vector3(18, 0.5, 0.5))
	_box("GrappleBeamB", Vector3(-15, 8.5, 12), Vector3(0.5, 0.5, 14))
	ChunkMats.warm()                             # tests and the arena open without a built room before them
	for z: float in [6.5, 17.5]:                 # it hangs from the roof on two rods, drawn only
		var rod := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = Vector3(0.09, 6.4, 0.09)
		bar.material = ChunkMats.get_mat(&"trim")
		rod.name = "BeamRod%d" % int(z)
		rod.mesh = bar
		rod.position = Vector3(-15, 8.7 + 3.2, z)
		add_child(rod)
	_box("BeamPostA", Vector3(-9, 4.2, 0), Vector3(0.7, 8.4, 0.7))
	_box("BeamPostB", Vector3(9, 4.2, 0), Vector3(0.7, 8.4, 0.7))
	# markers
	for p in [Vector3(-20, 0, -15), Vector3(20, 0, 15), Vector3(22, 0, 0), Vector3(-5, 0, -17), Vector3(16, 3.6, -12), Vector3(-22, 0, 3)]:
		_marker("Spawn", p, &"enemy_spawn", Vector3(0, 0, 0))
	if (room_number - 1) % 3 == 0:
		# One covered lane per rack. The starting view exposes most perimeter
		# markers, so the opening group cannot depend on reusing occupied spots.
		for p in [Vector3(-15.5, 0, -13), Vector3(3, 0, -16), Vector3(20, 0, 11.6)]:
			_marker("Spawn", p, &"enemy_spawn", Vector3.ZERO)
	_marker("PlayerStart", Vector3(-21, 0.1, 15), &"player_start", Vector3.ZERO)
	_marker("SpikeSpot1", Vector3(2, 1.6, -19.5), &"spike_wall_spot", Vector3.ZERO)
	_marker("SpikeSpot2", Vector3(-24.5, 1.6, -10), &"spike_wall_spot", Vector3.ZERO)
	for i in 4:
		_marker("BarrelSpot%d" % i, [Vector3(8, 0.55, 8), Vector3(-6, 0.55, -8), Vector3(12, 0.55, -3), Vector3(-14, 0.55, 14)][i], &"barrel_spot", Vector3.ZERO)
	if build_hazards:
		var sp := Hazard.new()
		sp.name = "SpikeWall"
		sp.hazard_type = "spikes"
		sp.size = Vector3(8, 3.2, 0.9)
		sp.position = Vector3(2, 1.6, -19.6)
		add_child(sp)
		for p in get_tree_markers(&"barrel_spot"):
			var b := ExplosiveBarrel.new()
			b.name = "Barrel%d" % get_child_count()
			b.position = p
			add_child(b)
	RoomTransitions.decorate(self, room_number, main_exit)
	preload("res://game/world/industrial.gd").new().finish(self, W, D, 10.0)

var _markers := {}
func get_tree_markers(group: StringName) -> Array:
	return _markers.get(group, [])

func _marker(nm: String, pos: Vector3, group: StringName, rot: Vector3) -> void:
	var m := Marker3D.new()
	m.name = nm
	m.position = pos
	m.rotation = rot
	m.add_to_group(group)
	add_child(m)
	if not _markers.has(group):
		_markers[group] = []
	_markers[group].append(pos)

func _cover_markers(pos: Vector3, size: Vector3) -> void:
	var base_y := pos.y - size.y * 0.5
	for off in [Vector3(size.x * 0.5 + 0.8, 0, 0), Vector3(-size.x * 0.5 - 0.8, 0, 0), Vector3(0, 0, size.z * 0.5 + 0.8), Vector3(0, 0, -size.z * 0.5 - 0.8)]:
		var p: Vector3 = Vector3(pos.x, base_y, pos.z) + off
		if absf(p.x) < W * 0.5 - 1.5 and absf(p.z) < D * 0.5 - 1.5:
			_marker("Cover", p, &"cover_point", Vector3.ZERO)

func _box(nm: String, pos: Vector3, size: Vector3, wallrun := false) -> void:
	_body(nm, Transform3D(Basis.IDENTITY, pos), size, wallrun)

func _ramp(nm: String, from: Vector3, to: Vector3, width: float) -> void:
	var dir := to - from
	var b := Basis.looking_at(dir.normalized(), Vector3.UP)
	_body(nm, Transform3D(b, (from + to) * 0.5 - b.y * 0.2), Vector3(width, 0.4, dir.length()), false)

func _body(nm: String, xf: Transform3D, size: Vector3, wallrun: bool) -> void:
	var sb := StaticBody3D.new()
	sb.name = nm
	sb.collision_layer = 1
	sb.transform = xf
	if nm.contains("Crate") or nm.contains("Barrier") or nm.contains("Rubble"):
		sb.add_to_group(&"surface_wood" if nm.contains("Crate") else &"surface_concrete")
	elif nm.begins_with("Rack") or nm.contains("Rail") or nm.contains("Catwalk") or nm.begins_with("Mezz"):
		sb.add_to_group(&"surface_metal")
	if wallrun:
		sb.add_to_group("wallrun")
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	sb.add_child(mi)
	add_child(sb)
