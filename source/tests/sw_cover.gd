extends Node
## Real EnemyArena geometry and navigation, standard rifleman with its own movement and burst logic.
const Plan := preload("res://game/enemies/cover_plan.gd")
var failures := []

func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)

func spawn(arena: EnemyArena, pos: Vector3) -> Rifleman:
	var e := preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
	e.ai_enabled = false
	e.position = pos
	e.rotation.y = PI * 0.5
	arena.add_child(e)
	return e

func _ready() -> void:
	failures.append_array(preload("res://tests/test_enemy_ai.gd").new().run())
	failures.append_array(preload("res://tests/test_enemy_squad.gd").new().run())
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	arena.spawn_on_start = false
	arena.build_hazards = false
	add_child(arena)
	var player := arena.get_node("Player") as Player
	player.global_position = Vector3(-19, 0.1, 12)
	player.velocity = Vector3.ZERO
	var hide := Vector3(-2.6, 0, 12)
	var e := spawn(arena, hide + Vector3.UP * 0.06)
	for i in 45:
		await get_tree().physics_frame
	e.brain.last_known = player.global_position
	var target := e.brain.last_known + Vector3.UP * 1.55
	check(e._nav_ready(), "Arena navigation")
	check(Plan.shields(e, hide, target), "Crate2 shields a crouched body")
	check(not Plan.shields(e, Vector3(-3, 0, 15), target), "Exposed marker rejected")
	var step := Plan.exit_step(e, hide, target)
	check(step.length() > 0.8, "Crate2 offers a side lane")
	var rack := Vector3(-16.6, 0, 0)
	check(Plan.exit_step(e, rack, Vector3(-21, 1.55, 0)).is_zero_approx(), "No lane from middle of wide rack")
	var upper := Vector3(18.8, 3.6, -12)
	var upper_target := Vector3(10, 5.15, -12)
	check(Plan.shields(e, upper, upper_target) and not Plan.exit_step(e, upper, upper_target).is_zero_approx(), "Mezzanine peek")
	check(not is_finite(e._route_length(upper, 8, true)), "Reject distant upper floor")
	e.brain._go(EnemyBrain.State.COVER)
	e._prev_state = e.brain.state
	e._pick_cover()
	var selected := e._cover
	check(is_instance_valid(selected) and selected.global_position.distance_to(hide) < 0.4, "Reserve nearest viable cover")
	var ally := spawn(arena, Vector3(-1, 0.06, 15))
	ally.brain.last_known = player.global_position
	ally._pick_cover()
	check(ally._cover != selected, "Reservation excludes a second shooter")
	ally._release_cover()
	ally.config.melee_range = 1.7
	ally._pick_cover()
	check(ally._cover == null, "Melee cannot claim firing cover")
	ally.queue_free()
	e.brain.state_timer = 6.5
	e.ai_enabled = true
	var hid := false
	var out := false
	var back := false
	var hidden_shots := 0
	var fired := 0
	for i in int(5.8 * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		var distance := e.global_position.distance_to(hide)
		if e.in_cover() and not e._peeking and distance < 0.4:
			hid = true
			if out:
				back = true
		if e._peeking and distance > 0.72:
			out = true
		if e.shots_fired > fired and not e._peeking:
			hidden_shots += 1
		fired = e.shots_fired
		if back:
			break
	check(hid and out and back, "Hide, expose shoulder and return")
	check(fired > 0 and hidden_shots == 0, "Shoot only during observed exposure")
	check(e._cover == selected, "Stable cover for the cycle")
	e._release_cover()
	check(not Rifleman._claimed.has(selected), "Release reservation")
	print("SW_COVER step=", step, " hide=", hid, " exposed=", out, " return=", back, " shots=", fired, " hidden=", hidden_shots, " failures=", failures)
	get_node("/root/AudioDirector").quit_game(int(not failures.is_empty()))
