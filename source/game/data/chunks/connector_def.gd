class_name ConnectorDef
extends Resource
## Positions are the walking surface, including elevation. Facing is the outward
## horizontal normal. The streamer opens both sides at exactly this world plane.
const DOOR := &"corridor_door"
const STREET := &"street"
const ROOFTOP := &"rooftop_gap"
const VERTICAL := &"vertical"
const WINDOW := &"dispatch_window"
const EXCHANGE := [&"dispatch_floor", &"dispatch_drain", &"dispatch_gallery", WINDOW]
const MOVEMENT := preload("res://game/data/default_movement.tres")

@export var type: StringName = DOOR
@export var is_entry := false
@export var pos := Vector3.ZERO
@export var facing := Vector3.FORWARD
## Minimum action needed at this plane, not elsewhere inside the room.
@export var movement: StringName = &"walk"
## Guaranteed clear central span after opening, in metres (width, height).
@export var clearance := Vector2(3.0, 3.5)
@export var stream_boundary: StringName = &"door"
## Extra depth in metres useful before reaching this opening. Never a demand
## to unseal a socket or bypass the streamer's resident-room budget.
@export var prefetch_m := 0.0

static func make(t: StringName, entry: bool, p: Vector3, f: Vector3) -> ConnectorDef:
	var c := ConnectorDef.new()
	c.type = t
	c.is_entry = entry
	c.pos = p
	c.facing = f
	c.clearance = size_of(t)
	c.movement = &"break_glass" if t == WINDOW else &"walk"
	if t == STREET or t == ROOFTOP:
		c.stream_boundary = &"exterior"
		c.prefetch_m = 28.0
	elif t == VERTICAL:
		c.stream_boundary = &"vertical"
		c.prefetch_m = 16.0
	elif t in EXCHANGE:
		c.stream_boundary = &"exchange"
		c.prefetch_m = 12.0
	return c

static func size_of(t: StringName) -> Vector2:
	# Both open roofs and narrow stair landings share a 3 m central channel.
	return Vector2(10.0, 6.0) if t == STREET else Vector2(3.0, 3.5)

func usable() -> bool:
	if not pos.is_finite() or facing not in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		return false
	if not clearance.is_finite() or clearance.x < 2.0 * Locomotion.RADIUS + 0.1 or clearance.y < MOVEMENT.stand_height + 0.05:
		return false
	if not is_finite(prefetch_m) or prefetch_m < 0.0 or prefetch_m > 64.0:
		return false
	if movement != (&"break_glass" if type == WINDOW else &"walk"):
		return false
	match type:
		DOOR: return stream_boundary == &"door"
		STREET, ROOFTOP: return stream_boundary == &"exterior"
		VERTICAL: return stream_boundary == &"vertical"
	return type in EXCHANGE and stream_boundary == &"exchange"

## Check local contracts before selecting a candidate. The generator checks
## world coordinates separately, after computing the exact quarter turn.
func accepts(other: ConnectorDef) -> bool:
	return other != null and not is_entry and other.is_entry and type == other.type \
		and movement == other.movement and stream_boundary == other.stream_boundary \
		and clearance.is_equal_approx(other.clearance) and usable() and other.usable()
