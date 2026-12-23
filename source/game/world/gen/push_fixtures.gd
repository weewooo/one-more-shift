extends Node
## What both PCs build into the Push chain from the seed alone: the gun lockers. No decisions here, the guns ask the host.

const Rules := preload("res://game/world/gen/push_rules.gd")
const PushRoute := preload("res://game/world/gen/push_route.gd")
const Locker := preload("res://game/world/props/gun_locker.gd")

var streamer: ChunkStreamer
var lockers := {}             ## idx -> gun locker
var _queue: Array[int] = []

func _ready() -> void:
	streamer.chunk_loaded.connect(_on_loaded)
	streamer.chunk_releasing.connect(_on_releasing)
	for idx in streamer.live:
		_on_loaded(idx)

func _on_loaded(idx: int) -> void:
	var route := streamer.gen as PushRoute
	if route != null and route.info[idx].locker and not lockers.has(idx):
		_queue.append(idx)

func _on_releasing(idx: int, _node: Node3D) -> void:
	_queue.erase(idx)
	if lockers.has(idx) and is_instance_valid(lockers[idx]):
		lockers[idx].free()
	lockers.erase(idx)

func _physics_process(_dt: float) -> void:
	if _queue.is_empty():
		return
	var idx := _queue[0]
	var room := streamer.live.get(idx) as ChunkBase
	if room == null:
		_queue.pop_front()
		return
	if room._dyn_state != 2 or streamer._attached_tick:
		return
	_queue.pop_front()
	var spot: Dictionary = Locker.find_wall(room)
	if spot.is_empty():
		push_warning("Push: no wall for a locker in %s" % room.chunk_id)
		return
	# Alone, never a gun you already carry. For two both PCs need the same shelves, so only the seed decides.
	var carried: Array = []
	if not NetShare.online():
		carried = (streamer.player as Player).weapon_holder.states.map(func(s: WeaponState) -> StringName: return s.def.id)
	var route := streamer.gen as PushRoute
	var box := Locker.new()
	box.name = "GunLocker"
	room.add_child(box)
	box.transform = spot.xform
	box.stock(Rules.offers(route.seed_, int(route.info[idx].sector), carried), "locker_%d" % idx)
	lockers[idx] = box
