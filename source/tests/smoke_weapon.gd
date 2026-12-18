extends Node
## Regression for "shooting stopped working" (headless, real scene): godot --headless --path . res://tests/smoke_weapon.tscn
## Fires through the whole mag + reserve, reload mid-fire, reload while sprinting, ADS, pause/resume, focus loss, crate refill.

var fails: Array = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().process_frame   # input is flushed per process frame: under load several physics ticks can pass between two process frames
	await get_tree().physics_frame
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)
	await get_tree().process_frame

## Wait (fixed physics ticks, bounded) until the weapon is idle: not reloading, no cooldown, nothing buffered.
func _idle(h: WeaponHolder) -> void:
	for i in 1200:
		var s := h.state()
		if not s.reloading and s.cooldown <= 0.0 and h._fire_buffer <= 0.0:
			return
		await get_tree().physics_frame

## One trigger pull, then wait out the fire interval. Returns true if a shot left the barrel.
func _pull(h: WeaponHolder) -> bool:
	var before := h.shots_fired
	await _press("fire")
	await _wait(75)   # 0.625 s > fire_interval
	return h.shots_fired > before

func _ready() -> void:
	# Pull spacing and refill checks assume the default revolver. Leave the saved loadout untouched.
	Loadout.reset(false)
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _wait(30)
	var player := main.get_node("Player") as Player
	var h := player.weapon_holder
	var d := h.state().def
	var total := d.mag_size + d.reserve_max
	# 1. through the whole mag + reserve with auto reload on empty
	var fired := 0
	for i in total + 6:
		if await _pull(h):
			fired += 1
		if h.state().reloading:
			await _wait(int((d.reload_time + 0.2) * 120.0))
	_check(fired == total, "fired %d of expected %d rounds" % [fired, total])
	_check(h.state().mag == 0 and h.state().reserve == 0, "ammo should be 0/0, is %d/%d" % [h.state().mag, h.state().reserve])
	var dry := h.dry_fires
	_check(not await _pull(h), "must not fire with no ammo")
	_check(h.dry_fires > dry, "empty trigger pull must register a dry fire (feedback)")
	# 2. ammo drop from a dead dummy brings shooting back (mag refilled by reload)
	(main.get_node("TestRoom/Dummy3") as TargetDummy).damageable.take_damage(500.0, {})
	await _wait(2)
	var drop := get_tree().get_nodes_in_group(&"ammo_drop")[0] as Node3D
	player.global_position = drop.global_position + Vector3(0.5, 0.1, 0)
	await _wait(10)
	_check(h.state().reserve > 0, "ammo drop gave nothing: %d/%d" % [h.state().mag, h.state().reserve])
	await _press("reload")
	await _wait(int((d.reload_time + 0.2) * 120.0))
	player.global_position = Vector3(0, 0.1, 15)
	await _wait(10)
	_check(await _pull(h), "cannot shoot after refill")
	h.states[0].reserve = d.reserve_max   # test setup: later steps need a full reserve (drops only give one mag)
	# 3. reload cancel (GP-WPN): a fire press with a round available cancels the reload and shoots, no rounds are lost;
	#    then a fresh reload runs to the end and ends consistent
	await _idle(h)
	_check(h.state().mag < d.mag_size, "test setup: a round must be missing before the manual reload")
	await _press("reload")
	_check(h.state().reloading, "manual reload did not start")
	var before := h.state().mag + h.state().reserve
	_check(await _pull(h), "fire press during reload (round in mag) must cancel the reload and shoot")
	_check(not h.state().reloading, "reload still running after the cancelling shot")
	_check(h.state().mag + h.state().reserve == before - 1, "reload cancel lost rounds (%d -> %d)" % [before, h.state().mag + h.state().reserve])
	await _idle(h)
	await _press("reload")
	_check(h.state().reloading, "second manual reload did not start")
	await _wait(int((d.reload_time + 0.2) * 120.0))
	_check(h.state().mag == d.mag_size and not h.state().reloading, "reload did not finish cleanly (mag %d)" % h.state().mag)
	_check(await _pull(h), "cannot shoot after reload")
	# 4. reload while sprinting + moving
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _press("reload")
	await _wait(int((d.reload_time + 0.3) * 120.0))
	Input.action_release("sprint")
	Input.action_release("move_forward")
	_check(not h.state().reloading and h.state().mag == d.mag_size, "reload while sprinting stuck (mag %d reloading %s)" % [h.state().mag, h.state().reloading])
	_check(await _pull(h), "cannot shoot after sprint reload")
	# 5. ADS held + toggle
	Input.action_press("ads")
	await _wait(10)
	_check(await _pull(h), "cannot shoot while ADS held")
	Input.action_release("ads")
	ToggleState.enabled[&"ads"] = true
	ToggleState.latched[&"ads"] = true
	_check(await _pull(h), "cannot shoot with ADS toggle latched")
	ToggleState.latched.clear()
	ToggleState.enabled.clear()
	# 6. pause / resume
	var ui := main.get_node("UI") as UiRoot
	ui.open_pause()
	await _wait(20)
	ui.resume()
	await _wait(10)
	_check(await _pull(h), "cannot shoot after pause/resume")
	# 7. focus loss / regain
	h.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait(5)
	h.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _wait(5)
	_check(await _pull(h), "cannot shoot after focus loss/regain")
	# 8. weapon swap mid-reload then shoot
	await _press("reload")
	await _press("weapon_2")
	_check(not h.states[0].reloading, "swap must cancel the old weapon's reload")
	_check(await _pull(h), "cannot shoot slot 2 after swap")
	# 9. health: debug damage + regen signal path
	var hp := player.health.damageable.health
	player.health.take_debug_damage()
	_check(player.health.damageable.health == hp - 25.0, "debug damage not applied")
	player.health.since_damage = 999.0
	await _wait(60)
	_check(player.health.damageable.health > hp - 25.0, "health did not regenerate")
	if fails.is_empty():
		print("SMOKE WEAPON PASSED (shots %d, dry %d, sfx plays %d)" % [h.shots_fired, h.dry_fires, Sfx.plays])
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for msg in fails:
			printerr("SMOKE WEAPON FAIL " + msg)
		get_node("/root/AudioDirector").quit_game(1)
