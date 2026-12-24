extends Node
## A map from the editor for two: one clock, and the run ends when everybody who can still walk stands on the green goal.
## The course scene builds the map and shows time and direction on both PCs.

const HOLD := 0.25               ## s both have to stand there

var net: Node
var course: Node
var clock := 0.0                 ## shared
var _on_goal := 0.0
var _ended := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	course = net.world
	NetShare.sync(self, &"course", [&"clock"], func() -> void: course.elapsed = clock)
	net.local.global_position = course.start + Vector3(-0.8 + 1.6 * net.seat, 0.15, 0.0)
	net.local.reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	if net.phase != net.Phase.PLAYING or _ended:
		return
	var me: Player = net.local
	if me.global_position.y < -2.0:
		net.crew.place(course.start + Vector3.UP * 0.15)
	if net.seat != 0:
		course.elapsed += dt
		return
	var there := 0
	var away := 0
	var moved := false
	for seat in NetRules.MAX_PLAYERS:
		var p := net.body_of(seat) as Player
		if p == null:
			continue
		moved = moved or p.global_position.distance_to(course.start) > 1.8
		if course.at_goal(p):
			there += 1
		else:
			away += 1
	if course.elapsed > 0.0 or moved:
		course.elapsed += dt
	clock = snappedf(course.elapsed, 0.5)
	_on_goal = _on_goal + dt if there > 0 and away == 0 else 0.0
	if _on_goal >= HOLD:
		_ended = true
		net.finish({"title": "FINISH   /   %.2f s" % course.elapsed, "rows": [["Times down", net.crew.downs[0], net.crew.downs[1]]]})
