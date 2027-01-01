extends Node3D
## Run headless or via bg.ps1 with --fixed-fps 60 --resolution 2560x1440 '--' before|after.
const U := preload("res://tests/combat_util.gd")
const OUT := "res://docs/reports/SWARM/lash/"
var failures: Array[String] = []
var _awards: Array[Dictionary] = []
var player: Player

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		printerr("LASH FAIL ", message)

func _ready() -> void:
	seed(2048)
	var main := preload("res://game/main.tscn").instantiate()
	add_child(main)
	player = await U.settle(self, main)
	if DisplayServer.get_name() == "headless":
		await _redirect(false)
		await _redirect(true)
		var dummy := main.get_node("TestRoom/Dummy1") as TargetDummy
		dummy.damageable.take_damage(999.0)
		_check(not player.lash.can_lash(dummy), "A corpse steals the hook from geometry")
	await _kick()
	await _combos()
	if DisplayServer.get_name() == "headless":
		# The real run summary pauses the tree 1.1 s after a death. Exercise it last.
		player.reset_traversal()
		U.place(player, Vector3(0, 0.1, 15))
		await U.wait(self, 124)
		await _death()
		await _slide_cover()
		_rope()
	print("SW-LASH ", "PASSED" if failures.is_empty() else "FAILED", " ", failures.size())
	AudioDirector.quit_game(0 if failures.is_empty() else 1)

func _redirect(held: bool) -> void:
	var prop := LashableProp.new()
	prop.prop_kind = &"plastic_crate"
	prop.position = Vector3(0, 0.6, 4)
	add_child(prop)
	await U.wait(self, 30)
	player.lash.cooldown = 0.0
	U.aim(player, prop.global_position)
	_check(player.lash.try_fire() and player.lash.is_pulling(prop), "No initial pull")
	await U.wait(self, 42 if held else 6)
	_check(prop.is_suspended() == held, "Wrong hold phase")
	if held:
		Launch.launch(prop, Vector3(9, 3, 0), {"source": "shotgun"})
	else:
		Explosion.detonate(self, prop.global_position + Vector3.LEFT, [], prop.tuning)
	_check(player.lash.active.is_empty(), "Stale pull after " + ("shotgun" if held else "blast"))
	await U.wait(self, 42)
	_check(not prop.is_suspended(), "Redirected prop was caught a second time")
	_check(prop.linear_velocity.x > 1.0, "New trajectory lost")
	prop.queue_free()
	await U.wait(self, 2)

func _kick() -> void:
	var drum := ExplosiveBarrel.new()
	drum.position = Vector3(0, 0.48, 4)
	add_child(drum)
	await U.wait(self, 50)
	U.aim(player, drum.global_position)
	player.lash.cooldown = 0.0
	seed(622)
	Input.action_press("grapple")
	await U.wait(self, 2)
	Input.action_release("grapple")
	_check(player.lash.is_pulling(drum) and not player.grapple.is_active(), "Q chose the wrong target")
	await U.wait(self, 16)
	await _shot("lash")
	await U.wait(self, 24)
	_check(drum.is_suspended() and not drum._kicked, "Lash did not hold the unarmed barrel")
	# Give the redirected barrel a solid target. An open lane and a soft landing are safe.
	var target_wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(3.0, 4.0, 0.3)
	shape.shape = slab
	target_wall.add_child(shape)
	target_wall.position = Vector3(drum.global_position.x, 2, drum.global_position.z - 5.75)
	add_child(target_wall)
	_check(player.kick.try_kick(), "Kick missed the pulled barrel")
	_check(player.lash.active.is_empty() and not drum.is_suspended(), "Kick did not detach the rope")
	await U.wait(self, 18)
	_check(drum.tags.has("lash") and drum.tags.has("kick") and drum._warning.emission_enabled, "Lost launch tags or flight marker")
	await _shot("kick")
	await U.wait(self, 20)
	await _shot("flight")
	_check(drum.visible, "The flying drum detonated without an impact")
	for tick in 250:
		await U.wait(self, 1)
		if not drum.visible:
			break
	_check(not drum.visible and absf(drum.global_position.z - target_wall.global_position.z) < 0.85, "Explosion must follow the actual wall strike at %s, got %s" % [target_wall.position, drum.position])
	target_wall.queue_free()
	await U.wait(self, 90)

func _shot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] not in ["before", "after"]:
		_check(false, "Expected before or after")
		return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := OUT + args[0] + "_" + label + ".jpg"
	_check(image.get_size() == Vector2i(2560, 1440), "Expected 1440p")
	_check(image.save_jpg(path, 0.96) == OK, "Could not save " + path)
	print(label, " ", image.get_size(), " ", player.camera_rig.camera.global_transform)

func _death() -> void:
	player.health.auto_restart = false
	var drum := LashableProp.new()
	drum.prop_kind = &"barrel_steel"
	drum.position = Vector3(0, 0.5, 4)
	add_child(drum)
	await U.wait(self, 24)
	U.aim(player, drum.global_position)
	_check(player.lash.try_fire(), "No death test pull")
	await U.wait(self, 32)
	_check(drum.is_suspended(), "Missing death test hold")
	if not player.lash.active.is_empty():
		var pull: Dictionary = player.lash.active[0]
		var dest: Vector3 = pull.dest
		var beam := pull.beam as LashBeam
		_check(is_instance_valid(beam), "Missing active lash beam")
		if is_instance_valid(beam):
			var tip := beam.end_point
			var shift := Vector3(2500, 0, -2500)
			player.rebase_traversal(shift)
			_check(pull.dest == dest - shift and beam.end_point == tip - shift, "Rebase left the lash behind")
			player.rebase_traversal(-shift)
	player.health.damageable.take_damage(999.0)
	await U.wait(self, 4)
	_check(player.lash.active.is_empty() and player.lash.get_child_count() == 0, "Frozen hook on death")
	_check(not drum.is_suspended(), "Death left the target suspended")
	player.health.damageable.reset()
	player.sim_step(1.0 / Engine.physics_ticks_per_second)
	drum.queue_free()
	await U.wait(self, 3)
	_check(not player.dead and player.lash.active.is_empty(), "Pull resumed after revival")
	U.aim(player, Vector3(3, 10.7, 0))
	Input.action_press("grapple")
	await U.wait(self, 40)
	Input.action_release("grapple")
	_check(player.grapple.is_attached(), "Death test needs a live grapple")
	player.health.damageable.take_damage(999.0)
	await U.wait(self, 4)
	_check(player.grapple.phase == Grapple.Phase.IDLE and not player.grapple._vis._live, "Frozen grapple on death")
	player.health.damageable.reset()
	player.sim_step(1.0 / Engine.physics_ticks_per_second)
	await U.wait(self, 4)

func _slide_cover() -> void:
	# The training lane's wall at x=-6 is half a metre thick.
	U.place(player, Vector3(-5.3, 0.1, 5))
	var prop := LashableProp.new()
	prop.prop_kind = &"plastic_crate"
	prop.position = Vector3(-6.8, 0.6, 5)
	add_child(prop)
	await U.wait(self, 6)
	player.velocity = Vector3.LEFT * 10
	player.locomotion._sliding = true
	_check(not player.kick.tick_slide_kick().has(prop), "Slide kick crossed solid cover")
	U.place(player, Vector3(-7.9, 0.1, 5))
	player.velocity = Vector3.RIGHT * 10
	_check(player.kick.tick_slide_kick().has(prop), "Slide kick missed in the clear")
	player.locomotion._sliding = false
	prop.queue_free()

func _rope() -> void:
	var rope := player.grapple._vis
	rope.hide_all()
	var hand := RopeVisual.start_point(player.camera_rig.camera)
	for span in [7.0, 5.0, 2.0, 0.4, 0.12]:
		rope.show_rope(hand, hand + Vector3.FORWARD * span, 0.03 * span, Vector3.BACK, false)
		var chord := hand.distance_to(rope._pts[-1])
		var length := 0.0
		for i in RopeVisual.SEGMENTS:
			length += rope._pts[i].distance_to(rope._pts[i + 1])
		_check(length < chord * 1.25 + 0.01, "Loose coil at %.2f m (cable %.2f m)" % [chord, length])
	rope.hide_all()

# Use the training room's firing line and an off-axis production spike wall.
# The same Q and F actions drive the headless assertions and the game captures.
func _combos() -> void:
	Events.skillshot.connect(_record_award)
	await _throw_into_wall(true)
	if DisplayServer.get_name() == "headless":
		await _throw_into_wall(false)
		await _aborted_kick()
	Events.skillshot.disconnect(_record_award)

func _record_award(award: Dictionary) -> void:
	_awards.append(award.duplicate())

func _throw_into_wall(early: bool) -> void:
	_awards.clear()
	var wall := preload("res://game/world/hazards/spike_wall.tscn").instantiate() as Hazard
	wall.position = Vector3(3 if early else -3, 1.05, 9)
	add_child(wall)
	var target: Node3D
	if early:
		var enemy := preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
		enemy.ai_enabled = false
		target = enemy
	else:
		target = preload("res://game/world/dummy.tscn").instantiate() as TargetDummy
	target.position = Vector3(0, 0.0, 1)
	add_child(target)
	var rec := U.Rec.new()
	await _pull_in_lane(target)
	await U.wait(self, 21 if early else 51)
	if early:
		_check(player.lash.is_pulling(target) and Launch.point_of(target).z < 12.5, "Early press must start out of reach")
	else:
		_check(bool(target.call("is_suspended")), "Expected the held kick window")
		U.aim(player, wall.global_position)
	Input.action_press("kick")
	await U.wait(self, 2)
	Input.action_release("kick")
	if early:
		_check(player.kick._contact_left > 0.0 and not rec.has_tag(rec.hits, target, "kick"), "Early input applied outside reach")
		U.aim(player, wall.global_position)
	var rig := player.camera_rig
	var angles := Vector2(rig.pitch, rig.yaw)
	await U.wait(self, 18)
	var velocity := Launch.lash_velocity(target)
	print("QF early=", early, " position=", Launch.point_of(target), " launch m/s=", velocity)
	_check(velocity.x * (1 if early else -1) > 3.0 and velocity.z < -5.0, "Kick followed old pull direction")
	_check(rec.has_tag(rec.hits, target, "pull_kick"), "Missing ordered Q-F contact")
	_check(player.lash.active.is_empty() and not bool(target.call("is_suspended")), "Throw kept the target suspended")
	_check(player.kick.leg._contact and player.kick.cooldown > 0.0, "Missing kick confirmation or cooldown")
	_check(angles == Vector2(rig.pitch, rig.yaw) and is_zero_approx(rig._recoil_pitch), "Kick moved the player's aim")
	_check(Engine.time_scale == 1.0, "Global time changed")
	if early:
		await _shot("throw")
	var elapsed := 0
	while elapsed < 170 and not rec.has_tag(rec.kills, target, "environment:spikes"):
		await U.wait(self, 1)
		elapsed += 1
		if elapsed % 6 == 0 and early:
			var actor := target as Rifleman
			var hips := actor.physical.by_name["Hips"] as PhysicalBone3D
			print("QF tick=", elapsed, " hips=", hips.global_position, " v=", hips.linear_velocity,
					" scale=", actor.local_time.scale, " overlaps=", wall._zone.get_overlapping_areas().size())
	_check(not get_tree().paused, "Run summary interrupted the throw")
	print("QF spike contact ticks=", elapsed, " awards=", _awards)
	for tag in ["lash", "kick", "pull_kick", "environment:spikes"]:
		_check(rec.has_tag(rec.kills, target, tag), "Missing " + tag + " in physical spike kill")
	var strikes := 0
	for event in rec.hits:
		if event[0] == target and event[1].get("source") == "kick":
			strikes += 1
	_check(strikes == 1, "One input must hit exactly once")
	if early and is_instance_valid(target) and rec.has_tag(rec.kills, target, "environment:spikes"):
		await U.wait(self, 19)
		_check((target as Rifleman).physical.is_pinned(), "Physical attachment lost after the spike kill")
		_check(_awards.size() == 1, "Expected exactly one trap skillshot")
		if _awards.size() == 1:
			var award := _awards[0]
			_check(award.get("id") == &"pin_finish" and award.get("stage") == 3 and award.get("base") == 340,
					"Missing three-stage spike reward")
			var feed: SkillshotFeed = player.get_parent().get_node("UI").feed
			_check(feed.total == player.skillshots.total and feed.visible_count() > 0, "Skillshot feed missed the pin")
		await _shot("pin")
		await _retry_wall(wall)
	if is_instance_valid(target):
		target.queue_free()
	wall.queue_free()
	await U.wait(self, 5)

# The second target has a clear path to a different part of the same trap.
# Keep the real cooldown of the first kick and check that this contact does not score.
func _retry_wall(wall: Hazard) -> void:
	var target := preload("res://game/world/dummy.tscn").instantiate() as TargetDummy
	target.position = wall.global_position + Vector3(0.94, -1.05, 1.55)
	add_child(target)
	player.reset_traversal()
	U.place(player, target.position + Vector3(0, 0.1, 1.8))
	await U.wait(self, 12)
	_check(not wall.is_armed() and not wall.is_in_group(&"hazard") and wall.cooldown_left > 0.0, "Spikes still armed")
	U.aim(player, target.aim_point())
	var prev := _awards.size()
	Input.action_press("kick")
	await U.wait(self, 2)
	Input.action_release("kick")
	var nearest := INF
	for tick in 40:
		await U.wait(self, 1)
		nearest = minf(nearest, wall.to_local(target.aim_point()).z)
	print("QF retry z=", nearest, " cooldown left=", wall.cooldown_left, " alive=", target.damageable.alive)
	_check(target.launch_tags.has("kick") and nearest < 0.93, "Second kick did not reach the wall")
	_check(target.damageable.alive and _awards.size() == prev and wall.kills == 1, "Cooling trap killed or scored twice")
	await _shot("retry")
	target.queue_free()

func _pull_in_lane(target: Node3D) -> void:
	player.reset_traversal()
	U.place(player, Vector3(0, 0.1, 17))
	player.lash.cooldown = 0.0
	player.kick.cooldown = 0.0
	player.kick.overdrive = 0.0
	await U.wait(self, 32)
	U.aim(player, Launch.point_of(target))
	Input.action_press("grapple")
	await U.wait(self, 2)
	Input.action_release("grapple")
	_check(player.lash.is_pulling(target) and not player.grapple.is_active(), "Q missed the open lane")

func _aborted_kick() -> void:
	var target := preload("res://game/world/dummy.tscn").instantiate() as TargetDummy
	target.position = Vector3(0, 0.0, 1)
	add_child(target)
	await _pull_in_lane(target)
	await U.wait(self, 21)
	Input.action_press("kick")
	await U.wait(self, 2)
	Input.action_release("kick")
	_check(player.kick._contact_left > 0.0, "Cancellation test needs an incoming pull")
	U.aim(player, Vector3(12, 1.6, 17))
	await U.wait(self, 20)
	_check(not target.launch_tags.has("kick") and player.kick._contact_left == 0.0, "Turning away still hit the incoming target")
	player.reset_traversal()
	target.queue_free()
	await U.wait(self, 5)
