extends RefCounted
## Transient per trigger pull. Cast all rays before damage changes the hitboxes or destroys cover.
## Each target receives one damage transaction, even if the first pellet alone would kill it.
var targets := {}

static func region(collider: Object, zone: int) -> StringName:
	if zone == WeaponDef.Zone.HEAD:
		return &"head"
	var attachment := (collider as Hitbox).get_parent() as BoneAttachment3D if collider is Hitbox else null
	if attachment == null:
		return &"torso"
	match String(attachment.bone_name).trim_prefix(EnemyRig.P):
		"LeftArm", "LeftForeArm", "LeftHand": return &"arm_l"
		"RightArm", "RightForeArm", "RightHand": return &"arm_r"
		"LeftUpLeg", "LeftLeg", "LeftFoot": return &"leg_l"
		"RightUpLeg", "RightLeg", "RightFoot": return &"leg_r"
		"Hips", "Spine", "Spine1": return &"belly"
	return &"torso"

func add(target: Node, collider: Object, zone: int, amount: float, info: Dictionary) -> void:
	var part := region(collider, zone)
	if part in [&"arm_l", &"arm_r", &"leg_l", &"leg_r"]:
		amount *= 0.75
	if not targets.has(target):
		targets[target] = {"hits": 0, "zones": {}, "points": {}, "damage": {},
				"contacts": {}, "head": 0.0, "body": 0.0}
	var batch: Dictionary = targets[target]
	var counts: Dictionary = batch.zones
	var amounts: Dictionary = batch.damage
	batch.hits += 1
	counts[part] = int(counts.get(part, 0)) + 1
	amounts[part] = float(amounts.get(part, 0.0)) + amount
	batch["head" if part == &"head" else "body"] += amount
	var contacts: Dictionary = batch.contacts
	if not contacts.has(part) or info.distance < contacts[part].info.distance:
		contacts[part] = {"collider": collider, "info": info}
		batch.points[part] = info.point

func resolve() -> void:
	for target in targets:
		if not is_instance_valid(target):
			continue
		var batch: Dictionary = targets[target]
		# A stray pellet clipping a head must not turn a torso kill into a headshot.
		var primary := &"head"
		if batch.body > batch.head:
			var best := -1.0
			for part: StringName in batch.damage:
				if part != &"head" and batch.damage[part] > best:
					best = batch.damage[part]
					primary = part
		var contact: Dictionary = batch.contacts[primary]
		var info: Dictionary = contact.info
		info["pellet_zones"] = batch.zones
		info["pellet_points"] = batch.points
		var samples := {}
		for part: StringName in batch.contacts:
			var sample: Dictionary = batch.contacts[part]
			var box := sample.collider as Hitbox
			var bone := box.get_parent() as BoneAttachment3D if is_instance_valid(box) else null
			samples[part] = {"point": sample.info.point, "normal": sample.info.normal,
					"dir": sample.info.dir, "hit_bone": bone.bone_name if bone != null else &""}
		info["pellet_contacts"] = samples
		info["pellet_hits"] = batch.hits
		info["pellet_head_damage"] = batch.head
		info["pellet_body_damage"] = batch.body
		if is_instance_valid(contact.collider):
			contact.collider.apply_hit(batch.head + batch.body, info)
			if info.get("kiln_effect") == &"hot_pellets":
				preload("res://game/combat/kiln_hits.gd").after_hit(target, info)
	targets.clear()
