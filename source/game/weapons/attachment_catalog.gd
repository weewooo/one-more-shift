extends RefCounted
## Shared by the bench, the player and carried weapons. IDs remain plain save-file strings.
const MAX_EQUIPPED := 2
const SLOTS: Array[String] = ["muzzle", "fore", "grip"]
const IDS: Array[String] = ["brake", "extension", "brace", "rail", "wrap", "quickgrip"]
# Enemy drops use the standard pool. Mastery hardware is earned on each receiver.
const MASTERY := {"index_grip": 5, "counterweight": 15, "compensator": 30}
const WEAPONS := [&"revolver", &"smg", &"ar", &"pump", &"sniper", &"carbine", &"dmr", &"lmg"]
const PARTS := {
	"index_grip": {"slot": "grip", "name": "Index grip", "benefit": "−14% reload time", "cost": "+12% recoil",
		"factors": {"reload_time": 0.86, "recoil_pitch": 1.12}},
	"counterweight": {"slot": "fore", "name": "Trim weight", "benefit": "+18% recovery", "cost": "−8% range",
		"factors": {"recoil_recovery": 1.18, "range_m": 0.92}},
	"compensator": {"slot": "muzzle", "name": "Vector comp", "benefit": "−18% recoil", "cost": "+12% reload time",
		"factors": {"recoil_pitch": 0.82, "reload_time": 1.12}},
	"brake": {"slot": "muzzle", "name": "Ported brake", "benefit": "−12% recoil", "cost": "−10% range",
		"factors": {"recoil_pitch": 0.88, "range_m": 0.90}},
	"extension": {"slot": "muzzle", "name": "Barrel extension", "benefit": "+14% range", "cost": "−9% recovery",
		"factors": {"range_m": 1.14, "recoil_recovery": 0.91}},
	"brace": {"slot": "fore", "name": "Balance weight", "benefit": "+13% recovery", "cost": "+9% reload time",
		"factors": {"recoil_recovery": 1.13, "reload_time": 1.09}},
	"rail": {"slot": "fore", "name": "Light rail", "benefit": "−8% reload time", "cost": "+9% recoil",
		"factors": {"reload_time": 0.92, "recoil_pitch": 1.09}},
	"wrap": {"slot": "grip", "name": "Grip wrap", "benefit": "−8% recoil", "cost": "−7% recovery",
		"factors": {"recoil_pitch": 0.92, "recoil_recovery": 0.93}},
	"quickgrip": {"slot": "grip", "name": "Quick grip", "benefit": "−11% reload time", "cost": "−12% range",
		"factors": {"reload_time": 0.89, "range_m": 0.88}},
}

const META_IDS := &"attachment_ids"
const META_BASE := &"attachment_base"
const FIELDS := ["recoil_pitch", "recoil_recovery", "range_m", "reload_time", "recoil_climb", "reload_empty_extra"]

static func info(id: String) -> Dictionary:
	if not PARTS.has(id):
		return {}
	var part: Dictionary = PARTS[id].duplicate(true)
	part["id"] = id
	return part

static func slot_of(id: String) -> String:
	return PARTS[id]["slot"] if PARTS.has(id) else ""

static func compatible(weapon_id: StringName, id: String) -> bool:
	return weapon_id in WEAPONS and PARTS.has(id)

static func sanitize(weapon_id: StringName, ids: Array) -> Array[String]:
	var clean: Array[String] = []
	var used := {}
	for value in ids:
		if not (value is String or value is StringName):
			continue
		var id := String(value)
		var slot := slot_of(id)
		if not compatible(weapon_id, id) or used.has(slot):
			continue
		clean.append(id)
		used[slot] = true
		if clean.size() == MAX_EQUIPPED:
			break
	return clean

static func ids_of(weapon: WeaponDef) -> Array[String]:
	return sanitize(weapon.id, weapon.get_meta(META_IDS, []))

## A new selection replaces the old one, even when previewing an already fitted copy.
## Keep optics, damage, shot intervals, capacity and all untouched resource fields.
static func apply(base: WeaponDef, ids: Array) -> WeaponDef:
	var d := base.duplicate() as WeaponDef
	var clean := sanitize(d.id, ids)
	var stock: Dictionary = base.get_meta(META_BASE, {})
	if stock.is_empty():
		stock = {}
		for key in FIELDS:
			stock[key] = base.get(key)
	else:
		for key in FIELDS:
			d.set(key, stock[key])
	if clean.is_empty():
		if d.has_meta(META_IDS):
			d.remove_meta(META_IDS)
		if d.has_meta(META_BASE):
			d.remove_meta(META_BASE)
		return d
	d.set_meta(META_IDS, clean)
	d.set_meta(META_BASE, stock.duplicate())
	for id in clean:
		var factors: Dictionary = PARTS[id]["factors"]
		for key in factors:
			var factor := float(factors[key])
			d.set(key, float(d.get(key)) * factor)
			if key == "reload_time":
				d.reload_empty_extra *= factor
			elif key == "recoil_pitch":
				d.recoil_climb *= factor
	return d
