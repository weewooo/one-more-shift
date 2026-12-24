extends Node
## Push and Daily for two: one score, one hall count, the host's encounters. Everything else (rooms from the seed, enemies,
## guns) already travels. Sits beside the normal scene, the mode itself knows nothing of it.

const NET_CALLS: Array[StringName] = [&"signalled", &"award"]
const RELAYED: Array[StringName] = [&"sector_entered", &"hunters_coming", &"hunters_arrived", &"elite_entered"]
const SPREAD := 6                ## rooms between the two before the last one is fetched

var net: Node
var push: PushRun
var enc: Node
var streamer: ChunkStreamer
var score := 0
var mult := 1.0
var halls := 0
var hall := 0
var _far := 0.0
var _shown := [0, 1.0, 0, 0]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	push = net.world.get_node_or_null(^"Push") as PushRun
	enc = net.world.get_node_or_null(^"Encounters")
	streamer = net.world.get("streamer") as ChunkStreamer
	if push == null or enc == null or streamer == null:
		push_warning("PushLink: this scene is not a chain of rooms")
		set_physics_process(false)
		return
	NetShare.sync(self, &"push", [&"score", &"mult", &"halls", &"hall"], _arrived)
	if net.seat == 0:
		Events.encounter_tier_changed.connect(_new_hall)
		for s in RELAYED:
			if enc.has_signal(s):
				enc.connect(s, _relay_any(s))
	else:
		enc.set_physics_process(false)
		push.set_physics_process(false)
		for pair: Array in [[Events.skillshot, push._on_award], [Events.killed, push._on_killed]]:
			if (pair[0] as Signal).is_connected(pair[1]):
				(pair[0] as Signal).disconnect(pair[1])
		for c in Events.encounter_tier_changed.get_connections():
			if (c["callable"] as Callable).get_object() == push:
				Events.encounter_tier_changed.disconnect(c["callable"])
		Events.skillshot.connect(func(a: Dictionary) -> void: NetShare.ask(self, &"award", [int(a.get("points", 0))]))

func _args_of(signal_name: StringName) -> int:
	for s in enc.get_signal_list():
		if s["name"] == signal_name:
			return (s["args"] as Array).size()
	return 0

func _relay_any(name_: StringName) -> Callable:
	match _args_of(name_):
		0: return func() -> void: NetShare.tell(self, &"signalled", [name_, []])
		1: return func(a: Variant) -> void: NetShare.tell(self, &"signalled", [name_, [a]])
		2: return func(a: Variant, b: Variant) -> void: NetShare.tell(self, &"signalled", [name_, [a, b]])
	return func(a: Variant, b: Variant, c: Variant) -> void: NetShare.tell(self, &"signalled", [name_, [a, b, c]])

## Banner and warnings of the host's encounters appear here too.
func signalled(name_: StringName, args: Array) -> void:
	if name_ in RELAYED and enc.has_signal(name_):
		enc.callv(&"emit_signal", [name_] + args)

## Points of the guest's skill shots count for the shared score.
func award(points: int, _who: Node) -> void:
	push._score(clampi(points, 0, 5000))

func _new_hall(number: int, _tier: int) -> void:
	hall = number
	net.crew.bring_back()

func _physics_process(dt: float) -> void:
	if net.seat != 0:
		return
	score = push.scorer.score
	mult = snappedf(push.scorer.mult, 0.01)
	halls = push.scorer.halls
	_keep_together(dt)

## Somebody far behind is fetched, so that the rooms of both fit into memory.
func _keep_together(dt: float) -> void:
	var a := net.body_of(0) as Player
	var b := net.body_of(1) as Player
	if a == null or b == null:
		return
	var ra := streamer._room_at(a.global_position)
	var rb := streamer._room_at(b.global_position)
	if ra < 0 or rb < 0 or absi(streamer._depth(ra) - streamer._depth(rb)) < SPREAD:
		_far = 0.0
		return
	_far += dt
	if _far < 1.0:
		return
	_far = 0.0
	var last := 0 if streamer._depth(ra) < streamer._depth(rb) else 1
	var first: Player = [a, b][1 - last]
	net.crew.place_seat(last, first.global_position + net.world_offset())

func _arrived() -> void:
	var s := push.scorer
	var gained: int = score - int(_shown[0])
	s.score = score
	s.mult = mult
	s.halls = halls
	push._sync_stats()
	if gained > 0:
		push.meter.pulse(gained)
		Events.push_score_changed.emit(score, gained, mult)
	if mult != _shown[1]:
		Events.push_multiplier_changed.emit(mult, 1.0)
	if halls != _shown[2]:
		push.meter.hall_flash()
		Events.push_hall_reached.emit(halls, score)
	if hall != _shown[3]:
		Events.encounter_tier_changed.emit(hall, EncounterPlan.tier_for(hall))
	_shown = [score, mult, halls, hall]
