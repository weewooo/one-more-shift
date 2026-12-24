extends Node
const _ML := preload("res://game/core/mouse_lock.gd")
## Playtest probe: do enemies FACE the player when they shoot, is the gun pointing where the bullet goes, and do their FEET SLIDE
## when they are hit while moving? One enemy of each variant vs a god-mode player in the enemy arena (real AI, real player shots).
## Facing is measured from the animated skeleton (shoulder line), not from the capsule: what the player actually sees.
##   facing_err  = flat angle between the shoulder-line forward and the direction to the player, at every enemy shot
##   body_err    = same for the capsule forward (-basis.z): if body_err is small but facing_err big, the model/animation is turned
##   barrel_err  = 3D angle between the gun (right hand -> muzzle) and the shot ray
##   foot slide  = horizontal speed of a planted foot (< 0.18 m above the enemy origin at both ends of a 50 ms window)
## Run: godot --headless --path . --fixed-fps 120 --audio-driver Dummy res://tests/playtest/pt_enemies.tscn
## Writes docs/reports/playtest/enemies.json (+ shots/*.jpg when run with a renderer). Exit 1 when an issue is found.

const U := preload("res://tests/playtest/pt_util.gd")
const DT := 1.0 / 120.0
const VARIANTS := [["rifleman", false, 13.0], ["rifleman", true, 13.0], ["heavy", false, 13.0], ["shotgunner", false, 7.0],
		["flanker", false, 10.0], ["rusher", false, 9.0]]
const PLAYER_POS := Vector3(-21, 0.1, 15)

var arena: EnemyArena
var player: Player
var results: Array = []
var issues: Array = []

func _ready() -> void:
	if U.can_shoot():
		_ML.capture()
	arena = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	await U.frames(self, 60)
	player = arena.get_node("Player") as Player
	for v in VARIANTS:
		await _probe(v[0], v[1], v[2])
	var path := U.write_json("enemies", {"probe": "enemies", "results": results, "issues": issues})
	for r in results:
		print("PT ENEMY ", JSON.stringify({"name": r["name"], "shots": r["shots"], "facing_err": r["facing_err_at_shot"].get("median"),
				"body_err": r["body_err_at_shot"].get("median"), "barrel_err": r["barrel_err"].get("median"),
				"slide_hit": r["foot_slide_hit"].get("mean"), "slide_normal": r["foot_slide_normal"].get("mean"),
				"root_speed_hit": r["root_speed_hit"].get("mean")}))
	for i in issues:
		print("PT ISSUE ", JSON.stringify(i))
	print("PT ENEMIES issues=%d -> %s" % [issues.size(), path])
	get_tree().quit(1 if not issues.is_empty() else 0)

func _bone_pos(e: Rifleman, bone: String) -> Vector3:
	var i := e.skeleton.find_bone(U.P + bone)
	if i < 0:
		return e.global_position
	return e.skeleton.global_transform * e.skeleton.get_bone_global_pose(i).origin

## Forward of the visible upper body: perpendicular to the shoulder line (left -> right), horizontal.
func _shoulder_fwd(e: Rifleman) -> Vector3:
	var right := _bone_pos(e, "RightArm") - _bone_pos(e, "LeftArm")
	return Vector3.UP.cross(right).normalized()

func _hips_fwd(e: Rifleman) -> Vector3:
	var right := _bone_pos(e, "RightUpLeg") - _bone_pos(e, "LeftUpLeg")
	return Vector3.UP.cross(right).normalized()

func _probe(variant: String, skin_b: bool, dist: float) -> void:
	var name_ := variant + ("_b" if skin_b else "")
	U.release_all()
	U.place(player, PLAYER_POS, U.yaw_of(Vector3(1, 0, 0)))
	U.godmode(player)
	var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	e.variant = StringName(variant)
	e.skin_b = skin_b
	arena.add_child(e)
	e.global_position = PLAYER_POS + Vector3(dist, -0.1, 0)
	e.rotation.y = PI * 0.5
	e.home = e.global_position
	var r := {"name": name_, "dist": dist, "shots": 0, "melee": 0}
	var facing: Array = []
	var body: Array = []
	var hips: Array = []
	var barrel: Array = []
	var tracer_vs_face: Array = []
	var look_samples: Array = []
	var shot_taken := [false]
	var cb := func(en: Rifleman, from: Vector3, to: Vector3) -> void:
		if en != e:
			return
		r["shots"] += 1
		var to_p := player.global_position - e.global_position
		facing.append(U.flat_angle_deg(_shoulder_fwd(e), to_p))
		hips.append(U.flat_angle_deg(_hips_fwd(e), to_p))
		body.append(U.flat_angle_deg(-e.global_basis.z, to_p))
		var gun: Vector3 = e._tip.global_position - _bone_pos(e, "RightHand")
		barrel.append(rad_to_deg(gun.angle_to(to - from)))
		tracer_vs_face.append(U.flat_angle_deg(_shoulder_fwd(e), to - from))
	e.shot.connect(cb)
	e.melee_hit.connect(func(_en: Rifleman) -> void:
		r["melee"] += 1
		facing.append(U.flat_angle_deg(_shoulder_fwd(e), player.global_position - e.global_position)))
	# phase A: 14 s of real combat, player stands and watches
	var normal_slide: Array = []
	var foot_prev := {}
	for f in int(14.0 / DT):
		U.godmode(player)
		U.aim(player, e.aim_point())
		await get_tree().physics_frame
		if not is_instance_valid(e) or e.is_dead():
			break
		if f % 6 == 0:
			_foot_sample(e, foot_prev, normal_slide)
			if e.sees_player and e.brain.is_hostile():
				look_samples.append(U.flat_angle_deg(_shoulder_fwd(e), player.global_position - e.global_position))
		if r["shots"] > 0 and not shot_taken[0]:
			shot_taken[0] = true
			r["shot_first_fire"] = await U.shot(self, "enemy_%s_firing" % name_)
	r["state_after_combat"] = e.state_name() if is_instance_valid(e) else "freed"
	# phase B: hit the enemy with real revolver shots while it moves (healed after each hit), watch its feet
	var hit_slide: Array = []
	var hit_root: Array = []
	var hit_moving := 0
	if is_instance_valid(e) and not e.is_dead():
		U.place(player, e.global_position + Vector3(-7.0, 0.1, 0), U.yaw_of(Vector3(1, 0, 0)))
		await U.frames(self, 30)
		for k in 6:
			U.aim(player, e.aim_point())
			await _ready_weapon(player.weapon_holder)
			U.aim(player, e.aim_point())
			var hp_before := e.damageable.health
			U.tap(&"fire")
			await get_tree().physics_frame
			var was_hit := e.damageable.health < hp_before
			if e.damageable.alive:
				e.damageable.health = e.damageable.max_health
			var moving := U.flat(e.velocity).length() > 0.5
			if was_hit and moving:
				hit_moving += 1
			foot_prev.clear()
			for f in int(0.8 / DT):
				U.godmode(player)
				await get_tree().physics_frame
				if not is_instance_valid(e) or e.is_dead():
					break
				if was_hit:
					hit_root.append(U.flat(e.velocity).length())
					if f % 6 == 0:
						_foot_sample(e, foot_prev, hit_slide)
				if k == 1 and f == 12 and was_hit:
					r["shot_hit_reaction"] = await U.shot(self, "enemy_%s_hit_reaction" % name_)
			if not is_instance_valid(e) or e.is_dead():
				break
	r["facing_err_at_shot"] = U.stats(facing)
	r["hips_err_at_shot"] = U.stats(hips)
	r["body_err_at_shot"] = U.stats(body)
	r["barrel_err"] = U.stats(barrel)
	r["tracer_vs_facing"] = U.stats(tracer_vs_face)
	r["facing_err_while_engaged"] = U.stats(look_samples)
	r["foot_slide_normal"] = U.stats(normal_slide)
	r["foot_slide_hit"] = U.stats(hit_slide)
	r["root_speed_hit"] = U.stats(hit_root)
	r["hits_while_moving"] = hit_moving
	_judge(r, variant)
	results.append(r)
	if is_instance_valid(e):
		e.queue_free()
	await U.frames(self, 10)

func _foot_sample(e: Rifleman, prev: Dictionary, out: Array) -> void:
	var base := e.global_position.y
	for b in ["LeftFoot", "RightFoot"]:
		var p := _bone_pos(e, b)
		var planted := p.y - base < 0.18
		if prev.has(b) and planted and prev[b][1]:
			out.append(U.flat(p - prev[b][0]).length() / (6.0 * DT))
		prev[b] = [p, planted]

func _issue(r: Dictionary, kind: String, msg: String) -> void:
	issues.append({"kind": kind, "enemy": r["name"], "msg": msg})

func _judge(r: Dictionary, variant: String) -> void:
	var fe: Dictionary = r["facing_err_at_shot"]
	if variant != "rusher" and r["shots"] == 0:
		_issue(r, "NO_SHOTS", "never fired at a visible player in 14 s (state %s)" % r["state_after_combat"])
	if fe.get("n", 0) > 0 and (fe["median"] > 25.0 or fe["p90"] > 45.0):
		_issue(r, "ENEMY_NOT_FACING_WHEN_FIRING", "upper body is %.0f deg (median) / %.0f deg (p90) off the player when it fires; capsule %.0f deg, hips %.0f deg" % [
				fe["median"], fe["p90"], r["body_err_at_shot"].get("median", -1.0), r["hips_err_at_shot"].get("median", -1.0)])
	var be: Dictionary = r["barrel_err"]
	if be.get("n", 0) > 0 and be["median"] > 20.0:
		_issue(r, "GUN_NOT_ALIGNED_WITH_SHOT", "gun points %.0f deg (median) away from the bullet direction" % be["median"])
	var le: Dictionary = r["facing_err_while_engaged"]
	if le.get("n", 0) > 4 and le["median"] > 35.0:
		_issue(r, "ENEMY_NOT_LOOKING_AT_PLAYER", "while engaged and seeing the player the upper body is %.0f deg off (median)" % le["median"])
	var sh: Dictionary = r["foot_slide_hit"]
	var sn: Dictionary = r["foot_slide_normal"]
	if sh.get("n", 0) > 3 and (sh["mean"] > 0.45 or (sn.get("n", 0) > 3 and sh["mean"] > 2.0 * maxf(sn["mean"], 0.15))):
		_issue(r, "FOOT_SLIDE_ON_HIT", "planted feet slide %.2f m/s during hit reactions (normal %.2f m/s, root %.2f m/s)" % [
				sh["mean"], sn.get("mean", -1.0), r["root_speed_hit"].get("mean", -1.0)])
	if sn.get("n", 0) > 10 and sn["mean"] > 0.45:
		_issue(r, "FOOT_SLIDE", "planted feet slide %.2f m/s in normal combat movement" % sn["mean"])

func _ready_weapon(h: WeaponHolder) -> void:
	for i in 600:
		var s := h.state()
		if not s.reloading and s.cooldown <= 0.0 and s.mag > 0:
			return
		if s.mag == 0 and not s.reloading:
			s.reserve = s.def.reserve_max
			U.tap(&"reload")
		await get_tree().physics_frame
