extends Node
## A stowed gun finishes its cooldown. Empty-mag animations and sounds share a clock.

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	Loadout.set_slots(&"smg", &"pump")
	var main := (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl := main.get_node("Player") as Player
	var holder := pl.weapon_holder
	await _wait(8)
	var failures: Array[String] = []
	var smg := holder.state()
	smg.try_fire()
	holder._swap(1)
	await _wait(ceili(smg.def.fire_interval * Engine.physics_ticks_per_second) + 2)
	holder._swap(0)
	if not smg.can_fire():
		failures.append("inactive weapon cooldown did not elapse")
	smg.mag = 0
	holder._start_reload()
	if not is_equal_approx(holder.view.reload_time, smg.reload_total):
		failures.append("empty magazine animation ignores charging time")
	holder._swap(1)
	var pump := holder.state()
	pump.mag = 0
	pump.reserve = 1
	holder._start_reload()
	await _wait(ceili((pump.reload_total - 0.2) * Engine.physics_ticks_per_second))
	pump.add_reserve(4)
	holder._swap(0)
	if pump.mag != 1 or pump.reserve != 4:
		failures.append("swap credited unanimated shells")
	for message in failures:
		printerr("PLAYER WEAPONS FAIL ", message)
	if failures.is_empty():
		print("SMOKE PLAYER WEAPONS PASSED")
	get_node("/root/AudioDirector").quit_game(0 if failures.is_empty() else 1)
