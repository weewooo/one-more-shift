extends Node
## What the body of the local player answers: feet, hands and walls roll the view a little, the controller knocks, death silences the
## world. Also notices the last enemy of a hall. Child of CombatPunch, never on a remote player. Values: juice.gd.

const Juice := preload("res://game/fx/juice.gd")
const Sound := preload("res://game/fx/juice_sound.gd")
const PushRoute := preload("res://game/world/gen/push_route.gd")

var player: Player
var rig: CameraRig
var cleared := {}            ## hall number -> true
var leans := 0               ## tests
var stop: Node               ## fx/juice_stop.gd
var _bell_t := -1.0
var _sliding := false
var _hand := 1.0             ## the hand that takes the ledge, the other one next time
var _rung := 0
var _where := Vector3.ZERO   ## where the last one died
var _streamer: ChunkStreamer
var _enc: Node

func _ready() -> void:
	var punch := get_parent() as CombatPunch
	player = punch.player as Player
	rig = punch.rig
	if player == null or not player.is_node_ready():
		_begin.call_deferred()
	else:
		_begin()

func _begin() -> void:
	if player == null:
		player = (get_parent() as CombatPunch).player as Player
	if player == null:
		return
	var move := player.locomotion
	move.landed.connect(_landed)
	move.mantled.connect(func() -> void:
		_hand = -_hand
		_lean(Juice.MANTLE, _sideways() if absf(_sideways()) > 0.3 else _hand)
		Juice.pad(&"mantle"))
	move.wallrun_started.connect(func() -> void: Juice.pad(&"wall"))
	var events := get_node_or_null("/root/Events")
	if events == null:
		return
	events.player_damaged.connect(func(amount: float, _i: Dictionary) -> void: Juice.pad(&"hurt", clampf(amount / 20.0, 0.35, 1.0)))
	events.player_died.connect(_died)
	events.health_changed.connect(func(now: float, _most: float) -> void:
		if now > 0.0:
			Sound.world(0.0))
	events.killed.connect(_someone_died)
	stop = (load("res://game/fx/juice_stop.gd") as GDScript).new()
	stop.player = player
	stop.rig = rig
	add_child(stop)

func _exit_tree() -> void:
	Sound.world(0.0)

## Share of sideways speed, -1 left to 1 right, seen from the player.
func _sideways() -> float:
	var v := player.velocity
	v.y = 0.0
	return 0.0 if v.length() < 1.0 else clampf(v.normalized().dot(Vector3.RIGHT.rotated(Vector3.UP, rig.yaw)), -1.0, 1.0)

func _lean(shape: Vector3, side: float) -> void:
	if Juice.on(&"body") and absf(side) > 0.15:
		leans += 1
		rig.lean(shape.x * side, shape.y, shape.z)

func _landed(speed: float) -> void:
	var hard := clampf((speed - Juice.LAND_FROM) / (Juice.LAND_FULL - Juice.LAND_FROM), 0.0, 1.0)
	_lean(Vector3(Juice.LAND.x * hard, Juice.LAND.y, Juice.LAND.z), -_sideways())
	Juice.pad(&"land", hard)

func _physics_process(dt: float) -> void:
	if player == null:
		return
	var sliding := player.locomotion.is_sliding()
	if _sliding and not sliding and player.is_on_floor():
		_lean(Juice.SLIDE_END, -_sideways())
		Juice.pad(&"slide_end")
	_sliding = sliding
	if _bell_t > 0.0:
		_bell_t -= dt
		if _bell_t <= 0.0:
			_ring()

func _died() -> void:
	stop.die()

# --- the last enemy of a hall ---------------------------------------------------------------------------------------------
func _someone_died(target: Node, _info: Dictionary) -> void:
	if Juice.on(&"hall") and is_instance_valid(target) and target.is_in_group(&"enemy"):
		_where = (target as Node3D).global_position
		_look_for_the_rest.call_deferred(target)      # after all others of the same blast

## Works on both PCs: nobody new comes into a hall once somebody stands in it, except the hunters, and they count while they live.
func _look_for_the_rest(last: Node) -> void:
	if not is_instance_valid(_enc):
		_enc = get_tree().current_scene.get_node_or_null(^"Encounters") if get_tree().current_scene != null else null
		_streamer = _enc.get("streamer") as ChunkStreamer if _enc != null else null
	if not is_instance_valid(_streamer) or not _streamer.gen is PushRoute:
		return
	var room := _streamer._room_at(_where)
	if room <= 0:
		return
	var piece: Dictionary = (_streamer.gen as PushRoute).info[room]
	var hall := int(piece.hall)
	if piece.link or cleared.has(hall):
		return
	var team: Dictionary = _enc.get("armed").get(room, {}) if not NetShare.guest() else {}
	if not team.is_empty() and team.spawned < team.want and not _enc.get("_spent").has(room):
		return                          # shot from the door, the rest of them is still to come
	var box := _streamer.chunk_world_aabb(room).grow(1.0)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e is Rifleman and not e.is_dead() and (box.has_point(e.global_position) or box.has_point(e.home)):
			return
	if _enc.has_method(&"hunters_alive") and int(_enc.call(&"hunters_alive")) > 0:
		return
	cleared[hall] = true
	_rung = hall
	_bell_t = Juice.CLEAR_AT                     # the kill itself is heard first
	if is_instance_valid(last):
		stop.kill(last, &"last")

func _ring() -> void:
	get_tree().call_group(&"push_meter", &"hall_clear", _rung)
	Sound.play(&"juice_hall_bell")
	Sound.play(&"juice_press_lock", 1.0, -4.0, 0.075)
	Juice.pad(&"clear")
