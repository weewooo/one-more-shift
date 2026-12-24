class_name NetInfo
extends RefCounted
## The `info` of a hit on its way to the other PC: numbers, text and vectors stay, weapon, shooter and attacker become names.

const Attachments := preload("res://game/weapons/attachment_catalog.gd")
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const MAX_KEYS := 40
const PLACES := ["point", "blast_origin", "exit_point"]
const PELLETS := ["pellet_zones", "pellet_points", "pellet_contacts"]
const PLAIN := [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_COLOR]

static func pack(info: Dictionary, net: Node) -> Dictionary:
	var out := {}
	for key: Variant in info:
		var v: Variant = info[key]
		if typeof(v) in PLAIN:
			out[key] = v
		elif v is Array and v.size() <= 24 and v.all(func(x: Variant) -> bool: return typeof(x) in PLAIN):
			out[key] = v.duplicate()
	var zero: Vector3 = net.world_offset()
	for key: String in PLACES:
		if out.get(key) is Vector3:
			out[key] += zero
	# A shotgun hit per zone: without it the host could neither count limbs nor place wounds like alone.
	for key: String in PELLETS:
		if info.get(key) is Dictionary:
			out[key] = _parts(info[key], zero)
	var weapon: Variant = info.get("weapon")
	if weapon is WeaponDef:
		out["~gun"] = [String(weapon.id), Array(Attachments.ids_of(weapon)), Kiln.tier(weapon)]
	var attacker: Variant = info.get("attacker")
	if attacker is Node:
		out["~by"] = net.hub.seat_of(attacker)
	var shooter: Variant = info.get("shooter")
	if is_instance_valid(shooter) and shooter is Node and shooter.has_meta(&"net_unit"):
		out["~from"] = shooter.get_meta(&"net_unit")
	return out

## Zone -> number, place or {point, normal, dir, hit_bone}. Anything else is left out.
static func _parts(data: Dictionary, shift: Vector3, deep := true) -> Dictionary:
	var out := {}
	for key: Variant in data.keys().slice(0, 12):
		var v: Variant = data[key]
		if v is Vector3 and (deep or key == "point"):
			if v.is_finite():
				out[key] = v + shift
		elif typeof(v) in PLAIN:
			out[key] = v
		elif v is Dictionary and deep:
			out[key] = _parts(v, shift, false)
	return out

static func unpack(data: Dictionary, net: Node) -> Dictionary:
	var out := {}
	if data.size() > MAX_KEYS:
		return out
	for key: Variant in data:
		if (key is String or key is StringName) and not String(key).begins_with("~"):
			out[key] = data[key]
	var zero: Vector3 = net.world_offset()
	for key: String in PLACES:
		if out.get(key) is Vector3:
			out[key] -= zero
	for key: String in PELLETS:
		if data.get(key) is Dictionary:
			out[key] = _parts(data[key], -zero)
		else:
			out.erase(key)
	for key: String in ["point", "dir", "normal", "exit_point"]:
		if out.has(key) and (not out[key] is Vector3 or not (out[key] as Vector3).is_finite()):
			out.erase(key)
	if not out.get("tags", []) is Array:
		out.erase("tags")
	var gun: Variant = data.get("~gun")
	if gun is Array and gun.size() == 3 and gun[1] is Array:
		var def := _gun(StringName(gun[0]), gun[1], int(gun[2]))
		if def != null:
			out["weapon"] = def
	if data.has("~by"):
		var who: Node = net.hub.player(int(data["~by"]))
		if who != null:
			out["attacker"] = who
	if data.has("~from") and is_instance_valid(net.units):
		var from: Node = net.units.unit(int(data["~from"]))
		if from != null:
			out["shooter"] = from
	return out

static var _guns := {}

static func _gun(id: StringName, parts: Array, tier: int) -> WeaponDef:
	var key := "%s|%s|%d" % [id, ",".join(parts.map(func(x: Variant) -> String: return str(x))), tier]
	if not _guns.has(key):
		if _guns.size() > 64:
			_guns.clear()
		_guns[key] = def_of(id, parts, tier)
	return _guns[key]

## The gun with these parts and this refit tier, null when this version does not know it.
static func def_of(id: StringName, parts: Array, tier: int) -> WeaponDef:
	if tier > 0 or id in Kiln.SPECIAL or id == &"pistol":
		var d: WeaponDef = Kiln.stock(id)
		for i in clampi(tier, 0, 4):
			d = Kiln.upgrade(d) if d != null else null
		return d
	if not ResourceLoader.exists(Loadout.def_path(id)):
		return null
	return Attachments.apply(Loadout.def_for(id), parts)
