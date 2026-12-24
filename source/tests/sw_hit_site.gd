extends Node3D
## A visual cluster can differ from the damage contact. Use the actual moving rig
## and a single decal slot to verify attachment, reclamation and shutdown.
const Gore := preload("res://game/fx/gore_parts.gd")
const Pump := preload("res://game/data/weapons/pump.tres")
var errors: Array[String] = []

func _check(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)

func _ready() -> void:
	var saved := FxQuality.gore()
	GameSettings.set_value(&"gore", 1.0, false)
	var enemy := preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
	enemy.ai_enabled = false
	add_child(enemy)
	enemy.set_physics_process(false)
	var fx := ImpactFx.new()
	fx.pools = FxPools.new()
	fx.decals = DecalPool.new()
	fx.tuning = preload("res://game/fx/data/fx_tuning.tres")
	add_child(fx.pools)
	add_child(fx.decals)
	fx.pools.setup(FxQuality.load_preset("low"), fx.tuning)
	fx.decals.configure(1, 40)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var sk := enemy.skeleton
	var socket := sk.get_node("HitRightLeg") as BoneAttachment3D
	var here := socket.global_position + Vector3.RIGHT * 0.06
	var shot := {"weapon": Pump, "point": here + Vector3.UP, "dir": Vector3.LEFT,
			"hit_bone": "mixamorig_LeftArm", "pellet_hits": 7,
			"pellet_zones": {&"arm_l": 3, &"leg_r": 4}, "pellet_points": {&"arm_l": here + Vector3.UP, &"leg_r": here},
			"pellet_contacts": {&"leg_r": {"point": here, "normal": Vector3.BACK, "dir": Vector3.FORWARD,
			"hit_bone": socket.bone_name}}}
	_check(ImpactFx.hit_site(shot).point == here, "wrong cluster point")
	_check(Gore.cuts(shot, 1.0, sk) == [1, 4], "wrong limb side")
	fx.character_hit(enemy, shot, 1.0)
	var puff := fx.pools.pools.blood[0] as GPUParticles3D
	_check(puff.position.is_equal_approx(here) and puff.basis.y.dot(Vector3.FORWARD) > 0.999, "wrong entry direction")
	_check(fx.decals.count() == 0, "a stamp covers the hole in the skin")
	var view := enemy.trauma.view
	await get_tree().physics_frame          # one shot of pellets counts once per tick
	enemy.trauma.view = null                # a body that cannot be cut keeps the stamp
	fx.character_hit(enemy, shot, 1.0)
	enemy.trauma.view = view
	_check(fx.decals.count() == 1, "missing wound")
	if fx.decals.count():
		var d := fx.decals._decals[0]
		var track := d.get_meta(&"blood_flow") as Tween
		var offset := socket.to_local(here)
		enemy.position += Vector3(3, 0, 1)
		track.custom_step(0.1)
		_check(d.global_position.is_equal_approx(socket.to_global(offset)), "wound left its leg")
		fx.decals.add("hole", Vector3.ZERO, Vector3.UP, 0.1)
		track.custom_step(0.1)
		_check(d.global_position.is_equal_approx(Vector3.ZERO), "recycled mark followed the old wound")
	var blast := {"source": "explosion", "player_grenade": true, "blast_distance": 1.7,
			"blast_origin": Vector3.ZERO, "blast_falloff": 0.8, "point": enemy.aim_point(), "dir": Vector3.UP}
	_check(Gore.cuts(blast, 0.8, sk) == [1, 2, 3, 4, 5], "near grenade")
	blast.blast_distance = 3.0
	_check(Gore.cuts(blast, 0.6, sk).size() < 5, "distant grenade")
	blast.blast_distance = 1.7
	var press := {"source": "hazard", "environment": "press", "tags": ["roller"], "point": enemy.aim_point()}
	_check(Gore.cuts(press, 1.0, sk).size() == 4, "roller")
	GameSettings.set_value(&"gore", 0.0, false)
	_check(Gore.cuts(press, 0.0, sk).is_empty() and Gore.cuts(blast, 0.0, sk).is_empty(), "disabled gore")
	GameSettings.set_value(&"gore", 1.0, false)
	enemy.damageable.take_damage(999.0, blast)
	_check(get_tree().get_node_count_in_group(&"gore_parts") == 5, "grenade fragments")
	_check(enemy._mesh.mesh == Gore.KITS[0][0], "remaining core")
	GameSettings.set_value(&"gore", saved, false)
	print("SW HIT SITE ", "PASS" if errors.is_empty() else "FAIL", " errors=", errors)
	AudioDirector.quit_game(int(not errors.is_empty()))
