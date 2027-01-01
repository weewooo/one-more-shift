extends Node
## Arena for two: the host's waves, one score, everybody picks his own upgrade and the next room opens when both have picked.
## Rooms come from the seed and the number of the wave, enemies travel by themselves.

const NET_CALLS: Array[StringName] = [&"offer", &"picked", &"go"]

const Text := preload("res://game/ui/online_text.gd")

var net: Node
var run: ArenaRun
var wave := 1
var numbers := [0, 0, 0, 0]        ## kills, quota, alive, score
var _choice: StringName = &""
var _chose := false
var _friend_chose := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS          # picking pauses the world of the one who picks
	run = net.world.get("rogue") as ArenaRun
	if run == null:
		push_warning("ArenaLink: no arena run in this scene")
		set_physics_process(false)
		return
	NetShare.sync(self, &"arena", [&"wave", &"numbers"], _arrived)
	Events.mode_upgrade_picked.disconnect(run._on_picked)
	Events.mode_upgrade_picked.connect(_on_own_pick)
	run.wave_started.connect(_room_stands)
	if net.seat == 0:
		run.wave_cleared.connect(func(_w: int) -> void:
			_forget_picks()
			NetShare.tell(self, &"offer", []))
	else:
		run.set_physics_process(false)
		Events.killed.disconnect(run._on_killed)
		Events.killed.connect(_own_kill)

func _forget_picks() -> void:
	_chose = false
	_friend_chose = false

func _room_stands(_wave: int, _room: StringName) -> void:
	var p: Player = net.local
	p.global_position += p.camera_rig.global_basis.x.slide(Vector3.UP).normalized() * (0.7 if net.seat == 0 else -0.7)
	p.reset_physics_interpolation()
	if net.seat == 0:
		net.crew.bring_back()

func _physics_process(dt: float) -> void:
	if net.seat != 0:
		run._kit_delay = maxf(0.0, run._kit_delay - dt)
		return
	wave = run.wave
	numbers = [run.kills, run._quota, run._alive, run.score]
	if run.state == ArenaRun.State.PICK and _chose and (_friend_chose or not _friend_here()):
		NetShare.emit(self, &"go", [run.wave])

## Nobody waits for somebody who has gone or whose line is broken.
func _friend_here() -> bool:
	return net.body_of(1) != null and net.members.size() > 1 and net.members[1].state == &"playing"

# --- picking -----------------------------------------------------------------------------------------------------------

## Guest: the wave is over, his own three cards.
func offer() -> void:
	_forget_picks()
	run._clear_wave()

func _on_own_pick(id: StringName) -> void:
	if run.state != ArenaRun.State.PICK or _chose or not run._offered.has(id):
		return
	_choice = id
	_chose = true
	if net.seat != 0 or (not _friend_chose and _friend_here()):
		run._picker.wait_for(Text.name_of(Text.friend(net)))
	if net.seat != 0:
		NetShare.ask(self, &"picked", [])

func picked(_who: Node) -> void:
	_friend_chose = true
	run._picker.partner_ready(Text.name_of(Text.friend(net)))      # only the host hears of it

## Both go on together, each with his own card. Somebody who has not picked gets none.
func go(number: int) -> void:
	if run.state != ArenaRun.State.PICK or number != run.wave:
		return
	run._on_picked(_choice if _chose else &"")
	if run.state == ArenaRun.State.PICK:          # no card taken
		run._offered.assign([&""])
		run._on_picked(&"")

# --- guest -------------------------------------------------------------------------------------------------------------

## His own kills bring him his own ammunition and points, the count of the wave comes from the host.
func _own_kill(target: Node, info: Dictionary) -> void:
	if run.state == ArenaRun.State.FIGHT and target is Rifleman:
		run.roll_kit(target)
	if run.state == ArenaRun.State.FIGHT and target is Rifleman and NetShare.mine(info):
		run._classic_kill(info)

func _arrived() -> void:
	run.kills = numbers[0]
	run._quota = numbers[1]
	run._alive = numbers[2]
	run.score = numbers[3]
	if wave > run.wave and run.state == ArenaRun.State.PICK:
		go(run.wave)
	elif wave > run.wave and run.state == ArenaRun.State.FIGHT:
		_catch_up()

## Came into a running match: the rooms before decide which one this is.
func _catch_up() -> void:
	run._history.clear()
	for w in range(1, wave):
		var def := ArenaRun.pick_room(ChunkLibrary.all(), run.seed_, w, run._history)
		if def != null:
			run._history.append(def.id)
			if run._history.size() > 2:
				run._history.pop_front()
	run.wave = wave
	run._set_state(ArenaRun.State.TRANSITION)
	run._build_room.call_deferred()
