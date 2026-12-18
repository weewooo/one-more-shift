class_name Loadout
extends RefCounted
## Two-slot loadout chosen before a run: which two of the five weapons, and which optic each one uses.
## Persisted in user://loadout.cfg so a restart (and the next launch) keeps the choice. Pure data, no nodes.
## WeaponHolder builds its slots from `defs()` when the player scene does not set them explicitly.

const PATH := "user://loadout.cfg"
const WEAPONS: Array[StringName] = [&"revolver", &"smg", &"ar", &"pump", &"sniper"]
## Optics each weapon supports (first = default). iron = the gun's own sights; scope = magnified sniper scope.
const OPTICS := {
	&"revolver": [&"red_dot", &"iron"],
	&"smg": [&"iron", &"red_dot"],
	&"ar": [&"iron", &"red_dot"],
	&"pump": [&"iron"],
	&"sniper": [&"scope", &"red_dot", &"iron"],
}
const OPTIC_NAMES := {&"iron": "Iron sights", &"red_dot": "Red dot", &"scope": "Scope"}
const DEFAULT_SLOTS: Array[StringName] = [&"revolver", &"pump"]

static var _slots: Array[StringName] = []
static var _optics := {}
static var _loaded := false

static func def_path(id: StringName) -> String:
	return "res://game/data/weapons/%s.tres" % id

## Weapons whose def file exists (lets the menu hide a weapon that is not built yet).
static func available() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in WEAPONS:
		if ResourceLoader.exists(def_path(id)):
			out.append(id)
	return out

static func optics_for(id: StringName) -> Array:
	return OPTICS.get(id, [&"iron"])

static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_slots = DEFAULT_SLOTS.duplicate()
	_optics = {}
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	var a := StringName(str(cf.get_value("loadout", "slot_1", DEFAULT_SLOTS[0])))
	var b := StringName(str(cf.get_value("loadout", "slot_2", DEFAULT_SLOTS[1])))
	if is_valid_pair(a, b):
		_slots = [a, b]
	for id in WEAPONS:
		_optics[id] = _stored_optic(cf, id)

## Legacy saves omitted an unchanged default. The former revolver default was iron sights.
static func _stored_optic(cf: ConfigFile, id: StringName) -> StringName:
	var saved := StringName(str(cf.get_value("optics", String(id), "")))
	if saved in optics_for(id):
		return saved
	return &"iron" if id == &"revolver" else optics_for(id)[0]

static func is_valid_pair(a: StringName, b: StringName) -> bool:
	var av := available()
	return a != b and a in av and b in av

static func slots() -> Array[StringName]:
	_ensure()
	return _slots.duplicate()

static func optic_of(id: StringName) -> StringName:
	_ensure()
	return _optics.get(id, optics_for(id)[0])

## Returns false (and changes nothing) for an invalid pair: two different, available weapons.
static func set_slots(a: StringName, b: StringName) -> bool:
	_ensure()
	if not is_valid_pair(a, b):
		return false
	_slots = [a, b]
	return true

static func set_optic(id: StringName, o: StringName) -> bool:
	_ensure()
	if not o in optics_for(id):
		return false
	_optics[id] = o
	return true

static func save() -> void:
	_ensure()
	var cf := ConfigFile.new()
	cf.set_value("loadout", "slot_1", String(_slots[0]))
	cf.set_value("loadout", "slot_2", String(_slots[1]))
	for id in WEAPONS:
		cf.set_value("optics", String(id), String(optic_of(id)))
	cf.save(PATH)

## Forget the in-memory state (tests): next access reloads from disk, or defaults with `from_disk = false`.
static func reset(from_disk := true) -> void:
	_loaded = not from_disk
	_slots = DEFAULT_SLOTS.duplicate()
	_optics = {}

## Fresh WeaponDef copies for the two slots, each with its chosen optic applied.
static func defs() -> Array[WeaponDef]:
	var out: Array[WeaponDef] = []
	for id in slots():
		out.append(def_for(id))
	return out

static func def_for(id: StringName) -> WeaponDef:
	var d := (load(def_path(id)) as WeaponDef).duplicate() as WeaponDef
	d.optic = optic_of(id)
	return d
