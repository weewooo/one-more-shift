extends RefCounted
## What a player does while an enemy he has pulled floats in slow motion: one driver for the smoke test (smoke_hook2_lash) and the
## picture strips (live_combo.gd). Moves with the real input actions.
const U := preload("res://tests/combat_util.gd")
const HOLD_KEYS := ["move_forward", "move_right", "sprint", "jump"]

## from: m to the enemy. keys: [tick after the pull, action, down]. early: ticks the keys of tick 0 are already down before the pull.
## past: he turns round this far (m) behind the enemy and walks back to him. look: ticks from which he looks at the enemy again.
const CASES := {
	"stand": {"from": 12.0},
	"side": {"from": 12.0, "keys": [[20, "move_right", true], [62, "move_right", false]], "look": 62},
	"side_on": {"from": 12.0, "keys": [[20, "move_right", true]], "leaves": true},
	"run": {"from": 12.0, "keys": [[10, "move_forward", true]], "past": 1.2},
	"run_on": {"from": 12.0, "keys": [[0, "move_forward", true], [0, "sprint", true]], "early": 50, "leaves": true},
	"run_far": {"from": 28.0, "keys": [[0, "move_forward", true], [0, "sprint", true]], "early": 50, "past": 1.2},
	"jump": {"from": 12.0, "keys": [[10, "move_forward", true], [14, "jump", true], [20, "jump", false], [34, "jump", true]], "past": 1.2},
	"turn": {"from": 12.0, "spin": [36, 100]},
	"close": {"from": 3.4, "keys": [[6, "move_forward", true]], "past": 1.2},
}

static func release() -> void:
	for key: String in HOLD_KEYS:
		Input.action_release(key)

## Returns {start, held (ticks in slow motion), end_gap (m to the player when it ends), most_gap, creep (m/s, slowest), nearing (the same on the way to the player), after (m he
## travels level in the second after it), kick (did the kick at `kick_at` of the time hit), tags}. each: called every tick with
## (tick, enemy, ticks in slow motion).
static func play(node: Node, player: Player, enemy: Node3D, case: String, kick_at := 0.0, each := Callable()) -> Dictionary:
	var plan: Dictionary = CASES[case]
	var out := {"start": -1, "held": 0, "end_gap": -1.0, "most_gap": 0.0, "creep": INF, "nearing": INF, "after": 0.0, "kick": false, "tags": []}
	var cam := player.camera_rig.camera
	var full := int(player.lash._t().lash_hold_time * player.lash._m().slowmo_window_mult * 120.0)
	player.lash.cooldown = 0.0
	player.kick.cooldown = 0.0
	U.aim(player, Launch.point_of(enemy))
	var way := (-cam.global_basis.z).slide(Vector3.UP).normalized()
	var keys: Array = plan.get("keys", [])
	var early: int = plan.get("early", 0)
	if early > 0:
		for k: Array in keys:
			if k[0] == 0:
				Input.action_press(k[1])
		await U.wait(node, early)
		U.aim(player, Launch.point_of(enemy))
	Input.action_press("grapple")      # a tap, as he plays: until the release the enemy only jerks and lifts
	await U.wait(node, 1)
	if not player.lash.is_pulling(enemy, true):
		Input.action_release("grapple")
		release()
		return out
	var looks := false
	var ended := Vector3.INF
	var prev := Launch.point_of(enemy)
	var tick := 0
	var stop := full + 260
	while tick < stop:
		if tick == 5:
			Input.action_release("grapple")
		for k: Array in keys:
			if k[0] == tick and (early == 0 or tick > 0):
				if k[2]:
					Input.action_press(k[1])
				else:
					Input.action_release(k[1])
		var point := Launch.point_of(enemy)
		if plan.has("past") and not looks and out.start >= 0 and (cam.global_position - point).dot(way) > float(plan.past):
			release()
			looks = true
		if plan.has("look") and tick >= int(plan.look):
			looks = true
		if plan.has("spin"):
			var away: bool = tick >= int(plan.spin[0]) and tick < int(plan.spin[1])
			looks = tick >= int(plan.spin[1])
			if away:
				U.aim(player, cam.global_position - way * 5.0)
		if looks and out.held < full and ended == Vector3.INF:
			U.aim(player, point)
			if plan.has("past"):
				if (cam.global_position - point).slide(Vector3.UP).length() > 2.0:
					Input.action_press("move_forward")
				else:
					Input.action_release("move_forward")
		await node.get_tree().physics_frame
		tick += 1
		if not is_instance_valid(enemy):
			break
		point = Launch.point_of(enemy)
		var slow: bool = enemy.is_suspended()
		if slow:
			if out.start < 0:
				out.start = tick
			out.held += 1
			out.most_gap = maxf(out.most_gap, cam.global_position.distance_to(point))
			if out.held > 20:
				var pace := (point - prev).length() * 120.0
				out.creep = minf(out.creep, pace)
				if (point - cam.global_position).dot(way) > player.lash._t().lash_elbow_room + 0.2:      # nearer than that he is meant to stop
					out.nearing = minf(out.nearing, pace)
		elif out.start >= 0 and ended == Vector3.INF:
			ended = point
			out.end_gap = cam.global_position.distance_to(point)
			release()
			stop = tick + 120
		if ended != Vector3.INF:
			out.after = maxf(out.after, (point - ended).slide(Vector3.UP).length())
		prev = point
		if each.is_valid():
			await each.call(tick, enemy, int(out.held))
		if kick_at > 0.0 and not out.kick and out.held == int(full * kick_at):
			out["kick_gap"] = cam.global_position.distance_to(point)
			out.kick = player.kick.try_kick()
			await U.wait(node, 3)
			out.tags = (enemy.launch_tags as Array).duplicate()
			out["slow_after"] = enemy.is_suspended()
			stop = mini(stop, tick + 60)
			kick_at = 0.0
	release()
	return out
