extends Node
## HOOK-2 headless smoke (run by tools/test.ps1): the lash pull.
## - an enemy stays slowed for the whole time and close by, whatever the player does (lash_moves.gd: stand, step aside, run past,
##   jump over, turn round), and a kick late in that time still counts as the combo;
## - a loose prop flies on past the player at full speed;
## - presentation math: hook never drawn behind the hand, hook grows out of the muzzle, launcher recoil kicks and settles.
const U = preload("res://tests/combat_util.gd")
const Moves := preload("res://tests/lash_moves.gd")
const RIFLEMAN := preload("res://game/enemies/rifleman.tscn")
const DUMMY := preload("res://game/world/dummy.tscn")

var fails: Array = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		printerr("  CHECK FAILED: ", msg)

func _ready() -> void:
	_pure()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	add_child(floor_body)
	var player := (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	player.position = Vector3(0, 0.1, 10)
	add_child(player)
	await U.wait(self, 45)
	await _moves(player)
	await _prop(player)
	if fails.is_empty():
		print("SMOKE HOOK2 LASH PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		print("SMOKE HOOK2 LASH FAILED ", fails)
		get_node("/root/AudioDirector").quit_game(1)

func _pure() -> void:
	var hand := Vector3(0, 1.5, 0)
	var far := Vector3(0, 1.5, -30)
	for i in 20:
		var tip := LashMotion.cast_tip(hand, far, LashMotion.cast_progress(i * 0.005, LashMotion.cast_time(30.0)))
		_check((tip - hand).dot(far - hand) >= -LashMotion.DIP * 30.0 - 0.001, "hook drawn behind the hand (%s)" % tip)
		_check(tip.z > -0.001 - 30.0 and tip.z < LashMotion.DIP + 0.001, "wind-up dip larger than DIP: %.3f" % tip.z)
	_check(LashMotion.cast_time(30.0) > LashMotion.cast_time(5.0), "far hooks must fly visibly longer")
	_check(LashMotion.hook_scale(0.5) < 0.2 and LashMotion.hook_scale(5.0) >= 1.0, "hook must grow out of the muzzle")
	var Arms := load("res://game/weapons/first_person_arms.gd")
	var peak := 0.0
	for i in 40:
		peak = maxf(peak, Arms.launcher_recoil(i * 0.005))
	_check(Arms.launcher_recoil(0.0) == 0.0 and peak > 0.9, "launcher recoil missing (peak %.2f)" % peak)
	_check(absf(Arms.launcher_recoil(0.5)) < 0.05, "launcher recoil must settle")

## Whatever the player does, the slow motion of an enemy runs its whole time and he stays within reach.
func _moves(player: Player) -> void:
	var t := player.lash._t()
	var full := t.lash_hold_time * 120.0
	for case: String in Moves.CASES:
		var leaves: bool = Moves.CASES[case].get("leaves", false)
		for kick_at: float in ([0.0] if leaves else [0.0, 0.8]):
			var e := await _enemy(player, float(Moves.CASES[case]["from"]), RIFLEMAN)
			var r: Dictionary = await Moves.play(self, player, e, case, kick_at)
			if kick_at > 0.0:
				print("LASH MOVES %s kick at 80 %% hit=%s from %.1f m tags=%s" % [case, r.kick, r.get("kick_gap", -1.0), r.tags])
				_check(r.kick and (r.tags as Array).has("lash") and (r.tags as Array).has("kick") and not r.slow_after, "%s: a kick at 80 %% of the slow motion no longer makes a combo" % case)
			else:
				print("LASH MOVES %s slow %.3f s of %.3f, starts after %d ticks, %.1f m away at the end, slowest %.2f m/s, then %.1f m further" % [case, r.held / 120.0, t.lash_hold_time, r.start, r.end_gap, r.creep, r.after])
				_check(absf(r.held - full) <= 2.0, "%s: slow for %d ticks instead of %d" % [case, r.held, full])
				_check(r.creep > 0.05, "%s: he hangs frozen in the air (%.2f m/s)" % [case, r.creep])
				_check(leaves or r.end_gap > 1.1, "%s: the player looks out of the enemy's body (%.1f m)" % [case, r.end_gap])
				_check(r.after < 4.0, "%s: he shoots off after the slow motion (%.1f m)" % [case, r.after])
				_check(leaves or r.end_gap < t.lash_pull_ahead + 0.8, "%s: %.1f m away when the slow motion ends" % [case, r.end_gap])
				if case == "stand":
					_check(r.nearing > 1.0, "a pulled enemy must keep coming closer (%.2f m/s)" % r.nearing)
			e.queue_free()
			await U.wait(self, 30)
	var d := await _enemy(player, 12.0, DUMMY)
	var r2: Dictionary = await Moves.play(self, player, d, "run")
	print("LASH MOVES dummy run slow %.3f s, %.1f m away at the end" % [r2.held / 120.0, r2.end_gap])
	_check(absf(r2.held - full) <= 2.0, "dummy: slow for %d ticks instead of %d" % [r2.held, full])
	d.queue_free()
	await U.wait(self, 30)

func _enemy(player: Player, distance: float, scene: PackedScene) -> Node3D:
	U.place(player, Vector3(0, 0.1, 10))
	U.aim(player, player.camera_rig.camera.global_position + Vector3(0, 0, -5))
	await U.wait(self, 20)
	var e := scene.instantiate() as Node3D
	if e is Rifleman:
		(e as Rifleman).ai_enabled = false
	e.position = Vector3(0, 0, 10 - distance)
	add_child(e)
	await U.wait(self, 40)
	return e

## A loose prop is no combo partner: once past the player it leaves the slow motion and flies on with the speed of the yank.
func _prop(player: Player) -> void:
	U.place(player, Vector3(0, 0.1, 10))
	var prop := LashableProp.new()
	prop.prop_kind = &"plastic_crate"
	prop.position = Vector3(0, 0.6, -2)
	add_child(prop)
	await U.wait(self, 40)
	player.lash.cooldown = 0.0
	U.aim(player, Launch.point_of(prop))
	_check(player.lash.try_fire(prop), "no pull on the crate")
	var held := 0
	var fastest := 0.0
	Input.action_press("move_forward")
	for i in 200:
		await get_tree().physics_frame
		if prop.is_suspended():
			held += 1
		elif held > 0:
			fastest = maxf(fastest, prop.linear_velocity.length())
	Input.action_release("move_forward")
	print("LASH MOVES crate slow %.3f s, then %.1f m/s" % [held / 120.0, fastest])
	_check(held > 5 and held < player.lash._t().lash_hold_time * 100.0 and fastest > 12.0, "a crate that passed the player must fly on (%d ticks, %.1f m/s)" % [held, fastest])
	prop.queue_free()
	await U.wait(self, 10)
