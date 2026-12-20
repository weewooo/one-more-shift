class_name FallGuard
extends Node
## Safety net for hand-built levels (arena halls, training room). Remembers the player's last grounded spot every 0.3 s and
## teleports the player back when they drop below `kill_y` or keep falling for `max_fall_time` s (out of the level).
## `add_clip_box` builds invisible player-only containment (layer 5 "player_clip": blocks the player, not bullets, grapple,
## enemies or props) so nobody can wallrun / double-jump over the outer walls in the first place.
## Endless mode uses ChunkStreamer's kill plane + void check instead.

signal respawned(pos: Vector3)

const CLIP_LAYER := 16           ## physics layer 5

@export var kill_y := -6.0
@export var max_fall_time := 3.0
var player: CharacterBody3D
var falls := 0
var _safe := Vector3.ZERO
var _has_safe := false
var _t := 0.0
var _fall_t := 0.0
var _void_t := 0.0                  ## seconds falling with no collision anywhere below (fell through a floor / off the level)
const VOID_TIME := 0.4
const VOID_RAY := 120.0

static func attach(level: Node, pl: CharacterBody3D, kill_y_ := -6.0) -> FallGuard:
	var g := FallGuard.new()
	g.name = "FallGuard"
	g.player = pl
	g.kill_y = kill_y_
	level.add_child(g)
	return g

## Each arena wave can move the walkable basement below the old kill plane.
## Never restore a safe position from the previous room.
func enter_room(bounds: AABB, entrance: Vector3) -> void:
	kill_y = minf(-6.0, bounds.position.y - 2.0)
	_safe = entrance
	_has_safe = true
	_t = 0.0
	_fall_t = 0.0
	_void_t = 0.0

func _physics_process(dt: float) -> void:
	if player == null or not is_instance_valid(player) or not player.is_inside_tree():
		return
	var p := player.global_position
	if player.is_on_floor():
		_fall_t = 0.0
		_t += dt
		if _t >= 0.3 or not _has_safe:
			_t = 0.0
			_safe = p + Vector3(0, 0.1, 0)
			_has_safe = true
	elif player.velocity.y < -2.0:
		_fall_t += dt
	# below every walkable surface: a down ray finds nothing while the player drops = through the floor, respawn at once
	if not player.is_on_floor() and player.velocity.y < -3.0 and not _ground_below(p):
		_void_t += dt
	else:
		_void_t = 0.0
	if p.y < kill_y or _fall_t > max_fall_time or _void_t > VOID_TIME:
		_fall_t = 0.0
		_void_t = 0.0
		falls += 1
		var to := _safe if _has_safe else Vector3(0, 1, 0)
		push_warning("FallGuard: respawn from %s to %s" % [p, to])
		player.global_position = to
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
		respawned.emit(to)

func _ground_below(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p - Vector3(0, VOID_RAY, 0), 1)
	return not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Invisible player-only box walls around `area` (XZ footprint, floor at area.position.y) up to area.end.y, plus a lid on top.
static func add_clip_box(parent: Node3D, area: AABB, thick := 1.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = "PlayerClip"
	sb.collision_layer = CLIP_LAYER
	sb.collision_mask = 0
	var c := area.get_center()
	var s := area.size
	var parts := [
		[Vector3(c.x, c.y, area.position.z - thick * 0.5), Vector3(s.x + thick * 2.0, s.y, thick)],
		[Vector3(c.x, c.y, area.end.z + thick * 0.5), Vector3(s.x + thick * 2.0, s.y, thick)],
		[Vector3(area.position.x - thick * 0.5, c.y, c.z), Vector3(thick, s.y, s.z)],
		[Vector3(area.end.x + thick * 0.5, c.y, c.z), Vector3(thick, s.y, s.z)],
		[Vector3(c.x, area.end.y + thick * 0.5, c.z), Vector3(s.x + thick * 2.0, thick, s.z + thick * 2.0)],
	]
	for p in parts:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = p[1]
		cs.shape = bs
		cs.position = p[0]
		sb.add_child(cs)
	parent.add_child(sb)
	return sb
