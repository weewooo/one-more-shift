class_name ConnectorDef
extends Resource
## Typed socket on a chunk. `facing` is the OUTWARD horizontal axis direction (chunk-local). An exit of one chunk and an entry of
## the next coincide exactly: same position, opposite facing, same type.

const DOOR := &"corridor_door"      ## 3 x 3.5 m opening
const STREET := &"street"           ## 10 m wide road opening
const ROOFTOP := &"rooftop_gap"     ## roof level gap (reserved for alt routes)
const VERTICAL := &"vertical"       ## shaft (reserved)

@export var type: StringName = DOOR
@export var is_entry := false
@export var pos := Vector3.ZERO
@export var facing := Vector3(0, 0, -1)

static func make(t: StringName, entry: bool, p: Vector3, f: Vector3) -> ConnectorDef:
	var c := ConnectorDef.new()
	c.type = t
	c.is_entry = entry
	c.pos = p
	c.facing = f
	return c

static func size_of(t: StringName) -> Vector2:
	return Vector2(10.0, 6.0) if t == STREET else Vector2(3.0, 3.5)
