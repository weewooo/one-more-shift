class_name NetIds
extends RefCounted
## Entity id registry: a u16 per entity, allocated by class so ids of different classes never collide and a freed id is
## not reused until the allocator wraps (a late packet for a dead entity then hits nothing instead of a new one).

enum Kind { NONE = 0, PLAYER = 1, ENEMY = 2, PROP = 3, PROJECTILE = 4 }

const FIRST_ID := 1
const MAX_ID := 0xFFFF

var _next := FIRST_ID
var _kind := {}    ## id -> Kind

func alloc(kind: int) -> int:
	for _i in MAX_ID:
		var id := _next
		_next = _next + 1 if _next < MAX_ID else FIRST_ID
		if not _kind.has(id):
			_kind[id] = kind
			return id
	return 0

## Claim a specific id (the client mirrors ids chosen by the host).
func claim(id: int, kind: int) -> bool:
	if id < FIRST_ID or id > MAX_ID or _kind.has(id):
		return false
	_kind[id] = kind
	return true

func free_id(id: int) -> void:
	_kind.erase(id)

func kind_of(id: int) -> int:
	return int(_kind.get(id, Kind.NONE))

func count() -> int:
	return _kind.size()

func clear() -> void:
	_kind.clear()
	_next = FIRST_ID
