extends RefCounted
## Headless unit tests (T3.4x): squad blackboard planning, role configs, suppression maths, two-bone IK solve, look/hit springs.

func _entry(id: int, dist: float, aggr: float, role: StringName, hostile := true) -> Dictionary:
	return {"id": id, "dist": dist, "aggression": aggr, "role": role, "hostile": hostile}

func run() -> Array:
	var f: Array = []
	var O := SquadBoard.Order
	# --- plan: one suppresses while another flanks
	var plan := SquadBoard.plan([_entry(1, 8.0, 0.4, &"rifleman"), _entry(2, 14.0, 0.9, &"flanker"), _entry(3, 18.0, 0.3, &"rifleman")], 1.0, 3)
	if plan[1] != O.SUPPRESS:
		f.append("nearest gun should suppress, got %s" % plan[1])
	if plan[2] != O.FLANK:
		f.append("most aggressive remaining should flank, got %s" % plan[2])
	if plan[3] != O.NONE:
		f.append("third gun has no special order")
	# heavy always suppresses and never flanks
	plan = SquadBoard.plan([_entry(1, 5.0, 1.0, &"flanker"), _entry(2, 20.0, 0.0, &"heavy")], 1.0, 2)
	if plan[2] != O.SUPPRESS or plan[1] != O.FLANK:
		f.append("heavy holds, other flanks: %s" % [plan])
	# a lone enemy gets no order; rushers always rush
	plan = SquadBoard.plan([_entry(1, 5.0, 1.0, &"rifleman")], 1.0, 1)
	if plan[1] != O.NONE:
		f.append("single enemy: no order")
	plan = SquadBoard.plan([_entry(1, 5.0, 1.0, &"rusher"), _entry(2, 9.0, 0.5, &"rifleman")], 1.0, 2)
	if plan[1] != O.RUSH:
		f.append("rusher rushes")
	# retreat under 40 percent of a squad of >= 3, rushers excepted
	plan = SquadBoard.plan([_entry(1, 8.0, 0.4, &"rifleman"), _entry(2, 9.0, 0.5, &"rusher")], 0.33, 6)
	if plan[1] != O.RETREAT or plan[2] != O.RUSH:
		f.append("retreat below 40 percent: %s" % [plan])
	plan = SquadBoard.plan([_entry(1, 8.0, 0.4, &"rifleman"), _entry(2, 9.0, 0.5, &"rifleman")], 0.5, 4)
	if plan[1] == O.RETREAT or plan[2] == O.RETREAT:
		f.append("no retreat at 50 percent")
	plan = SquadBoard.plan([_entry(1, 8.0, 0.4, &"rifleman")], 0.5, 2)
	if plan[1] == O.RETREAT:
		f.append("a squad of two never routs")
	# board bookkeeping
	SquadBoard.reset_all()
	var b := SquadBoard.for_key("room-a")
	if b != SquadBoard.for_key("room-a") or b == SquadBoard.for_key("room-b"):
		f.append("boards are per key")
	if b.has_contact():
		f.append("fresh board has no contact")
	b.report_contact(Vector3(3, 0, 4))
	if not b.has_contact() or b.last_known != Vector3(3, 0, 4):
		f.append("contact report stored")
	var spoken := b.say(&"contact", null)
	if not spoken or b.say(&"flank", null):
		f.append("callouts are rate limited per squad")
	b.update(2.0, 1)
	b.update(2.0, 1)    # same frame: ignored
	if not is_equal_approx(b.clock, 2.0):
		f.append("board clock advances once per frame, got %s" % b.clock)
	if not b.say(&"flank", null):
		f.append("callout allowed after the gap")
	b.update(0.5, 3)
	if not b.say(&"grenade", null):
		f.append("grenade call always goes out")
	SquadBoard.reset_all()
	# --- role configs
	var sg := load("res://game/data/enemies/shotgunner.tres") as EnemyConfig
	var ru := load("res://game/data/enemies/rusher.tres") as EnemyConfig
	var hv := load("res://game/data/enemies/heavy.tres") as EnemyConfig
	var rb := load("res://game/data/enemies/rifleman_b.tres") as EnemyConfig
	if sg == null or ru == null or hv == null or rb == null:
		return f + ["role config missing"]
	if sg.role != &"shotgunner" or sg.pellets < 5 or sg.fire_range > 25.0 or sg.preferred_max > 12.0:
		f.append("shotgunner: close range, several pellets")
	if ru.role != &"rusher" or ru.melee_range < 1.0 or ru.run_speed <= 5.0 or ru.melee_windup < 0.3:
		f.append("rusher: fast melee with a readable wind-up")
	if not hv.helmet or hv.armor <= 0.0 or hv.helmet_hit_factor >= 1.0 or hv.max_health < 150.0:
		f.append("heavy: armor and helmet")
	if rb.grenade_cooldown <= 0.0:
		f.append("gas-mask rifleman throws grenades")
	if ru.tint == sg.tint or sg.tint == hv.tint:
		f.append("roles need distinct tints")
	for c in [sg, ru, hv]:
		if c.step_sound == &"" or c.bark_sound == &"":
			f.append("%s needs footstep/bark hooks" % c.display_name)
	if load("res://game/data/enemies/rifleman.tres").pellets != 1:
		f.append("default rifleman fires one ray")
	# --- suppression
	var from := Vector3(0, 1.6, 0)
	var to := Vector3(0, 1.6, -30)
	var near := EnemyBrain.suppression(from, to, Vector3(0.4, 1.6, -10))
	var far := EnemyBrain.suppression(from, to, Vector3(1.9, 1.6, -10))
	if not (near > far and far > 0.0 and near <= 1.0):
		f.append("closer miss suppresses more: %s vs %s" % [near, far])
	if EnemyBrain.suppression(from, to, Vector3(5.0, 1.6, -10)) != 0.0:
		f.append("a wide miss does not suppress")
	if EnemyBrain.suppression(from, to, Vector3(0, 1.6, 8.0)) > 0.0:
		f.append("a shot flying away from the player does not suppress")
	# --- two-bone IK
	var h := Vector3(0, 1.0, 0)
	var k := Vector3(0, 0.55, 0.12)
	var a := Vector3(0, 0.1, 0)
	var l1 := (k - h).length()
	var l2 := (a - k).length()
	var t := Vector3(0.05, 0.22, 0.0)
	var nk := EnemyFootIK.solve_knee(h, k, t, l1, l2)
	if absf((nk - h).length() - l1) > 0.001 or absf((t - nk).length() - l2) > 0.001:
		f.append("IK keeps both bone lengths")
	if nk.z <= 0.0:
		f.append("IK keeps the knee bending forward")
	var out := EnemyFootIK.solve_knee(h, k, Vector3(0, -2, 0), l1, l2)
	if absf((out - h).length() - l1) > 0.001:
		f.append("IK clamps unreachable targets to a straight leg")
	# --- hit regions
	if EnemyLook.region_of("Head") != &"head" or EnemyLook.region_of("LeftForeArm") != &"l_arm" \
			or EnemyLook.region_of("RightArm") != &"r_arm" or EnemyLook.region_of("LeftUpLeg") != &"legs" \
			or EnemyLook.region_of("Spine2") != &"torso":
		f.append("hit region mapping")
	# --- brain: orders
	var cfg := EnemyConfig.new()
	var br := EnemyBrain.new(cfg, 3)
	br.tick(0.1, true, Vector3(0, 0, -10), 1.0)
	br.tick(1.0, true, Vector3(0, 0, -10), 1.0)
	if br.state != EnemyBrain.State.ENGAGE:
		f.append("setup: engage")
	br.apply_order(O.RETREAT)
	if br.state != EnemyBrain.State.COVER or br.state_timer < 4.9:
		f.append("retreat order = long cover phase")
	var br2 := EnemyBrain.new(cfg, 4)
	br2.tick(0.1, true, Vector3(0, 0, -10), 1.0)
	br2.tick(1.0, true, Vector3(0, 0, -10), 1.0)
	br2.apply_order(O.FLANK)
	br2.tick(2.0, true, Vector3(0, 0, -10), 1.0)
	if br2.state != EnemyBrain.State.FLANK:
		f.append("flank order sends an engaged enemy around, got %s" % br2.state)
	var br3 := EnemyBrain.new(cfg, 5)
	br3.tick(0.1, true, Vector3(0, 0, -10), 1.0)
	br3.tick(1.0, true, Vector3(0, 0, -10), 1.0)
	br3.apply_order(O.SUPPRESS)
	for i in 400:
		br3.tick(0.1, true, Vector3(0, 0, -10), 1.0)
	if br3.state != EnemyBrain.State.ENGAGE:
		f.append("suppressor never leaves its post on its own, got %s" % br3.state)
	br3.duck(Vector3(1, 1, 1))
	if br3.state != EnemyBrain.State.COVER or not br3.ducking:
		f.append("duck sends it into short cover")
	return f
