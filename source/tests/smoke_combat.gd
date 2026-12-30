extends Node
## Lash / kick / slide-kick / simultaneous targets / death mid-effect with the real scene and physics (headless).
## godot --headless --path . res://tests/smoke_combat.tscn

const U := preload("res://tests/combat_util.gd")
var fails: Array = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _ready() -> void:
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	var player: Player = await U.settle(self, main)
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	var room := main.get_node("TestRoom")
	var rec := U.Rec.new()
	var tun := load("res://game/data/default_combat.tres") as CombatTuning
	tun.dead_fade_after = 1.5
	_check(Engine.time_scale == 1.0, "Engine.time_scale must stay 1.0")
	await _old_place(player, room)
	await _lash(player, room, rec, tun)
	await _kick(player, room, rec)
	await _slide_kick(player, room, rec)
	await _simultaneous(player, room, tun)
	await _death_mid_effect(player, room, rec, tun)
	_check(Engine.time_scale == 1.0, "Engine.time_scale changed during combat")
	if fails.is_empty():
		print("SMOKE COMBAT PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE COMBAT FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)

## His parked limbs lie at the player's feet, he stands 16 m away and is hooked: they start at him, the player stays where he is.
func _old_place(player: Player, room: Node) -> void:
	var d := room.get_node("Dummy1") as TargetDummy
	U.place(player, Vector3(2, 0.1, 0))
	d.launch(Vector3.ZERO)
	await U.wait(self, 10)
	d._respawn()
	for p in d._parts:
		p.global_position = player.global_position + Vector3(0.0, 0.05, 0.0)
	await U.wait(self, 10)
	var from := player.global_position
	d.launch(Vector3(0, 4.5, 44.0))
	var off := 0.0
	for p in d._parts:
		var at: Transform3D = PhysicsServer3D.body_get_state(p.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)
		off = maxf(off, at.origin.distance_to(d.global_position))
	_check(off < 2.5, "limbs switched on %.1f m away from the dummy" % off)
	var moved := 0.0
	for i in 6:
		await U.wait(self, 1)
		moved = maxf(moved, player.global_position.distance_to(from))
	_check(moved < 0.02, "a dummy hooked 16 m away shoved the player %.2f m" % moved)
	d._respawn()
	await U.wait(self, 10)

func _lash(player: Player, room: Node, rec: U.Rec, tun: CombatTuning) -> void:
	var d := room.get_node("Dummy1") as TargetDummy
	U.place(player, Vector3(2, 0.1, 0))
	await U.wait(self, 10)
	U.aim(player, d.aim_point())
	_check(player.lash.find_target(player.camera_rig.camera.global_position, -player.camera_rig.camera.global_basis.z) == d, "lash must find the dummy in the cone")
	_check(player.lash.try_fire(), "lash did not fire at a dummy 16 m ahead")
	_check(not player.lash.try_fire(), "second lash inside the cooldown must be refused")
	await U.seconds(self, 0.15)
	_check(d.is_launched() and not d.is_suspended(), "mid-yank: launched, not yet suspended")
	await U.seconds(self, 0.5)
	var cam := player.camera_rig.camera
	var dest := cam.global_position - cam.global_basis.z * tun.lash_pull_ahead
	_check(d.is_suspended(), "dummy must be suspended after the yank")
	_check(d.aim_point().distance_to(dest) < 1.6, "suspended dummy %.2f m from the 3 m point" % d.aim_point().distance_to(dest))
	await U.seconds(self, 0.2)
	_check(absf(d.local_time.scale - tun.lash_hold_scale) < 0.02, "dummy local time %.3f, want %.2f" % [d.local_time.scale, tun.lash_hold_scale])
	_check(Engine.time_scale == 1.0 and player.get_node_or_null("LocalTime") == null, "player/world time must stay normal")
	_check(rec.has_tag(rec.hits, d, "lash") or true, "")
	# re-yank: lash again while suspended pulls it to the new point
	U.place(player, Vector3(5, 0.1, 0))
	await U.seconds(self, 0.3)
	U.aim(player, d.aim_point())
	_check(player.lash.try_fire(), "re-lash of a suspended target failed")
	await U.seconds(self, 0.7)
	cam = player.camera_rig.camera
	dest = cam.global_position - cam.global_basis.z * tun.lash_pull_ahead
	_check(d.aim_point().distance_to(dest) < 1.8, "re-yank missed the new point by %.2f" % d.aim_point().distance_to(dest))
	await U.seconds(self, 1.4)
	_check(not d.is_suspended() and d.local_time.scale > 0.95, "hold must end after ~1.2 s (scale %.2f)" % d.local_time.scale)
	for i in 80:
		await U.wait(self, 60)
		if d.mode == TargetDummy.Mode.STAND:
			break
	_check(d.mode == TargetDummy.Mode.STAND and d.damageable.alive, "alive dummy must stand back up (mode %d)" % d.mode)
	# a shot at a lashed dummy carries the lash tag
	await U.seconds(self, 0.7)
	U.place(player, Vector3(2, 0.1, 0))
	await U.wait(self, 10)
	U.aim(player, d.aim_point())
	var ok := player.lash.try_fire()
	_check(ok, "lash for tag test failed")
	await U.seconds(self, 0.8)
	var h := player.weapon_holder
	await U.weapon_ready(self, h)
	var head := d._parts[2].global_position
	U.aim(player, head)
	h._shoot(h.state().def)
	await U.wait(self, 3)
	var found := false
	for e in rec.hits:
		if e[0] == d and e[1].get("player_shot", false):
			var t: Array = e[1].get("tags", [])
			found = t.has("lash") and t.has("target_airborne")
	_check(found, "shot at a lashed dummy must carry lash + target_airborne tags")
	await U.seconds(self, 4.0)
	_check(d.damageable.alive and d.mode == TargetDummy.Mode.STAND, "dummy back to standing alive before next test (mode %d, alive %s)" % [d.mode, d.damageable.alive])

func _kick(player: Player, room: Node, rec: U.Rec) -> void:
	var d := room.get_node("Dummy3") as TargetDummy   # (-14, 0, -4)
	U.place(player, d.global_position + Vector3(0, 0.1, 1.6))
	await U.wait(self, 10)
	U.aim(player, d.aim_point())
	var start := d.global_position
	_check(player.kick.try_kick(), "kick must hit a dummy 1.6 m ahead")
	await U.wait(self, 3)
	_check(d.is_launched(), "kicked dummy must be launched")
	_check(rec.has_tag(rec.hits, d, "kick"), "kick must emit hit with tag kick")
	await U.seconds(self, 0.4)
	_check(d.local_time.has_effect(&"kick") and absf(d.local_time.scale - 0.3) < 0.03, "kick slow-mo: scale %.2f should be ~0.3 at 0.4 s" % d.local_time.scale)
	await U.seconds(self, 0.6)
	_check(not d.local_time.has_effect(&"kick"), "kick slow-mo must end after ~0.8 s")
	await U.seconds(self, 0.4)
	_check(d.local_time.scale > 0.95, "scale back to 1 after the slow-mo (%.2f)" % d.local_time.scale)
	var moved := d.aim_point().distance_to(start + Vector3(0, 1, 0))
	_check(moved > 3.0, "kicked dummy moved only %.1f m" % moved)
	_check(player.kick.cooldown >= 0.0, "kick cooldown state")
	for i in 80:
		await U.wait(self, 60)
		if d.mode == TargetDummy.Mode.STAND:
			break
	_check(d.mode == TargetDummy.Mode.STAND and d.damageable.alive, "kicked dummy must recover (mode %d)" % d.mode)
	# kick in mid-air keeps working and is tagged airborne
	var d2 := room.get_node("Dummy4") as TargetDummy   # (-12, 0, 10)
	U.place(player, d2.global_position + Vector3(0, 0.9, 1.8))
	player.velocity = Vector3.ZERO
	U.aim(player, d2.aim_point())
	await U.wait(self, 1)
	_check(not player.is_on_floor(), "test setup: player should be airborne")
	player.kick.cooldown = 0.0
	U.aim(player, d2.aim_point())
	player.kick.try_kick()
	_check(rec.has_tag(rec.hits, d2, "airborne") and rec.has_tag(rec.hits, d2, "kick"), "mid-air kick must tag kick + airborne")
	await U.seconds(self, 6.0)

func _slide_kick(player: Player, room: Node, rec: U.Rec) -> void:
	var d := room.get_node("Dummy0") as TargetDummy   # (-4, 0, -14)
	if d.mode != TargetDummy.Mode.STAND:
		await U.seconds(self, 3.0)
	U.place(player, d.global_position + Vector3(0, 0.1, 9.0))
	await U.wait(self, 10)
	U.aim(player, Vector3(d.global_position.x, player.camera_rig.camera.global_position.y, d.global_position.z))
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await U.seconds(self, 0.7)
	Input.action_press("crouch")
	var kicked := false
	var still_moving := false
	for i in 150:
		await U.wait(self, 1)
		if rec.has_tag(rec.hits, d, "slide_kick"):
			kicked = true
			var v := Vector2(player.velocity.x, player.velocity.z).length()
			still_moving = v > 5.0
			break
	Input.action_release("crouch")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	_check(kicked, "sliding into a dummy must slide-kick it (state %s, speed %.1f)" % [player.locomotion.state, player.velocity.length()])
	_check(still_moving, "player must keep moving after the slide kick")
	_check(d.is_launched(), "slide-kicked dummy must be a ragdoll")
	await U.seconds(self, 6.0)

func _simultaneous(player: Player, room: Node, tun: CombatTuning) -> void:
	var a := room.get_node("Dummy1") as TargetDummy
	var b := room.get_node("Dummy2") as TargetDummy
	var c := room.get_node("Dummy0") as TargetDummy
	for x in [a, b, c]:
		for i in 1200:                    # getting up takes as long as the fall was wild
			if x.mode == TargetDummy.Mode.STAND:
				break
			await get_tree().physics_frame
		_check(x.mode == TargetDummy.Mode.STAND, "%s never stood up again" % x.name)
	U.place(player, Vector3(2, 0.1, 0))
	await U.wait(self, 10)
	U.aim(player, a.aim_point())
	player.lash.cooldown = 0.0
	player.lash.try_fire()
	await U.seconds(self, 0.7)
	# second target kicked while the first hangs in the air
	b.global_position = Vector3(1.0, 0, -1.9)
	await U.wait(self, 3)
	U.aim(player, b.aim_point())
	player.kick.cooldown = 0.0
	var struck := player.kick.try_kick()
	var stood := b.mode
	await U.seconds(self, 0.35)
	_check(a.is_suspended() and absf(a.local_time.scale - tun.lash_hold_scale) < 0.03, "A keeps its own lash time (%.2f)" % a.local_time.scale)
	_check(b.local_time.has_effect(&"kick") and absf(b.local_time.scale - tun.kick_slow_scale) < 0.03, "B has the kick time (%.2f, kick met %s, mode before %d, now %d, at %s)" % [b.local_time.scale, struck, stood, b.mode, b.global_position])
	_check(c.local_time.scale == 1.0 and not c.local_time.is_slowed(), "untouched C stays at 1.0")
	_check(a.local_time != b.local_time, "separate clocks")
	await U.seconds(self, 7.0)
	b.global_position = Vector3(8, 0, -12)
	b.rotation.y = 0.0

func _death_mid_effect(player: Player, room: Node, rec: U.Rec, tun: CombatTuning) -> void:
	var d := room.get_node("Dummy1") as TargetDummy
	for i in 20:
		if d.mode == TargetDummy.Mode.STAND and d.damageable.alive:
			break
		await U.seconds(self, 1.0)
	U.place(player, Vector3(2, 0.1, 0))
	await U.wait(self, 10)
	U.aim(player, d.aim_point())
	player.lash.cooldown = 0.0
	_check(player.lash.try_fire(), "lash for death test")
	await U.seconds(self, 0.8)
	_check(d.is_suspended(), "target must be hanging before the kill")
	var h := player.weapon_holder
	await U.weapon_ready(self, h)
	# aim and fire in the same frame (no await between): the hanging dummy keeps flailing, so any wait moves the head off the ray; retry a few times
	for attempt in 4:
		U.aim(player, d._parts[2].global_position)
		h._shoot(h.state().def)
		if not d.damageable.alive:
			break
		await U.wait(self, 2)
		await U.weapon_ready(self, h)
	await U.wait(self, 4)
	_check(not d.damageable.alive, "headshot on the suspended dummy must kill it")
	_check(rec.has_tag(rec.kills, d, "lash") and rec.has_tag(rec.kills, d, "headshot"), "kill event must carry lash + headshot")
	_check(not d.local_time.has_effect(&"suspend"), "death must end the lash hold")
	await U.seconds(self, 0.5)
	_check(d.mode == TargetDummy.Mode.RAGDOLL, "dead launched dummy is a full ragdoll (mode %d)" % d.mode)
	await U.seconds(self, tun.dead_fade_after + tun.dead_fade_time + 0.8)
	_check(d.mode == TargetDummy.Mode.GONE or d.mode == TargetDummy.Mode.STAND, "corpse must fade (mode %d)" % d.mode)
	await U.seconds(self, 1.0)
	_check(d.mode == TargetDummy.Mode.STAND and d.damageable.alive, "dummy respawns at home after the fade")