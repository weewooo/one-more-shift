class_name Loadout
extends RefCounted
## Two-slot loadout chosen before a run, with the sight, parts and skin of every gun.
## Persisted in user://loadout.cfg so a restart (and the next launch) keeps the choice. Pure data, no nodes.
## WeaponHolder builds its slots from `defs()` when the player scene does not set them explicitly.

const SafeConfig := preload("res://game/core/safe_config.gd")
const PATH := "user://loadout.cfg"
const WEAPONS: Array[StringName] = [&"revolver", &"smg", &"ar", &"pump", &"sniper", &"carbine", &"dmr", &"lmg"]
## Also found on the way, on enemies and on zombie walls. They have fixed sights and no mounts, so a save only knows their skin.
const FIELD: Array[StringName] = [&"midge", &"splitter", &"ridgeback"]
## Optics each weapon supports (first = default). iron = the gun's own sights; scope = magnified sniper scope.
const OPTICS := {
	&"revolver": [&"red_dot", &"iron"],
	&"smg": [&"iron", &"red_dot", &"holo"],
	&"ar": [&"iron", &"red_dot", &"holo"],
	&"carbine": [&"iron", &"red_dot", &"holo"],
	&"dmr": [&"scope", &"red_dot", &"iron", &"holo"],
	&"lmg": [&"iron", &"red_dot", &"holo"],
	&"pump": [&"iron"],
	&"sniper": [&"scope", &"red_dot", &"iron", &"holo"],
}
const OPTIC_NAMES := {&"iron": "Iron sights", &"red_dot": "Red dot", &"scope": "Scope", &"holo": "Holographic"}
const DEFAULT_SLOTS: Array[StringName] = [&"revolver", &"pump"]
## The loadout screen always shows this many profiles. Older saves may hold more, those stay.
const PLACES := 5
## Only guns that everybody owns from the start.
const STARTERS := [["Assault", &"ar", &"smg"], ["Precision", &"carbine", &"revolver"], ["Close range", &"pump", &"smg"],
	["All-round", &"ar", &"pump"], ["Runner", &"smg", &"revolver"]]
const SKIN_DIR := "res://game/data/weapon_skins/"
const SAVE_VERSION := 2     ## 2 = skins, and the found guns may be in a slot

const Progress := preload("res://game/progress/attachment_progress.gd")
const NAME_LIMIT := 24
static var _path := PATH
static var _progress_path := Progress.PATH
static var _profiles := {}
static var _active := "Standard"
static var _read_only := false
static var _slots: Array[StringName] = []
static var _optics := {}
static var _skins := {}                 ## weapon id -> skin id, stock guns are missing
static var _skin_list: Array[WeaponSkin] = []
static var _loaded := false

## Guns that can lie on the ground and be carried.
static func can_carry(id: StringName) -> bool:
	return id in WEAPONS or id in FIELD

static func def_path(id: StringName) -> String:
	return "res://game/data/weapons/%s.tres" % id

## Weapons whose def file exists (lets the menu hide a weapon that is not built yet).
static func available() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in WEAPONS + FIELD:
		if ResourceLoader.exists(def_path(id)):
			out.append(id)
	return out

## Every finished skin, quiet ones first. A new file in the folder is a new skin.
static func skins() -> Array[WeaponSkin]:
	if _skin_list.is_empty():
		for file in ResourceLoader.list_directory(SKIN_DIR):
			var skin := load(SKIN_DIR + file) as WeaponSkin
			if skin != null:
				_skin_list.append(skin)
		_skin_list.sort_custom(func(a: WeaponSkin, b: WeaponSkin) -> bool:
			return a.rarity < b.rarity if a.rarity != b.rarity else String(a.id) < String(b.id))
	return _skin_list

static func skin_named(skin: StringName) -> WeaponSkin:
	for entry in skins():
		if entry.id == skin:
			return entry
	return null

## Skin the player chose for this gun, null = stock look.
static func skin_of(id: StringName) -> WeaponSkin:
	_ensure()
	return skin_named(_skins[id]) if _skins.has(id) else null

## An empty skin id is the stock look.
static func set_skin(id: StringName, skin: StringName) -> bool:
	_ensure()
	if not id in available() or (skin != &"" and skin_named(skin) == null):
		return false
	if skin == &"":
		_skins.erase(id)
	else:
		_skins[id] = skin
	return true

static func optics_for(id: StringName) -> Array:
	return OPTICS.get(id, [&"iron"])

static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_slots = DEFAULT_SLOTS.duplicate()
	_optics = {}
	_skins = {}
	var cf := ConfigFile.new()
	var error := SafeConfig.read(_path, cf, _validate_save)
	if error != OK:
		_read_only = error != ERR_FILE_NOT_FOUND
		return
	if cf.has_section("profiles"):
		# The file sorts names by letter, the row on the screen keeps its own order.
		var items: Dictionary = cf.get_value("profiles", "items")
		var order: Variant = cf.get_value("profiles", "order", [])
		_profiles = {}
		for title: Variant in (order if order is Array else []) + items.keys():
			if items.has(title):
				_profiles[title] = items[title]
		_active = cf.get_value("profiles", "selected")
		_apply(_profiles[_active])
		# The equipment sidecar may still describe a newer profile generation.
		if cf.get_meta(&"recovered", false) and not restore_parts(_profiles[_active].parts):
			_read_only = true
			push_warning("Could not restore the recovered profile's equipment")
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
	if id not in WEAPONS or not o in optics_for(id):
		return false
	_optics[id] = o
	return true

static func _validate_save(cf: ConfigFile) -> Error:
	if not cf.has_section("profiles"):
		var a := StringName(str(cf.get_value("loadout", "slot_1", "")))
		var b := StringName(str(cf.get_value("loadout", "slot_2", "")))
		return OK if is_valid_pair(a, b) else ERR_FILE_CORRUPT
	var version: Variant = cf.get_value("profiles", "version", 0)
	if not version is int or version < 1:
		return ERR_FILE_CORRUPT
	if version > SAVE_VERSION:
		return ERR_UNAVAILABLE
	var data: Variant = cf.get_value("profiles", "items", {})
	var selected: Variant = cf.get_value("profiles", "selected", "")
	if not data is Dictionary or not selected is String or not data.has(selected):
		return ERR_FILE_CORRUPT
	var names := {}
	for title in data:
		if not title is String or not _well_formed(title) or names.has(title.to_lower()) or not _valid_profile(data[title]):
			return ERR_FILE_CORRUPT
		names[title.to_lower()] = true
	return OK

static func _valid_profile(data: Variant) -> bool:
	if not data is Dictionary or not data.get("slots") is Array or data.slots.size() != 2:
		return false
	if not data.get("parts") is Dictionary or not data.get("optics") is Dictionary:
		return false
	if not is_valid_pair(StringName(str(data.slots[0])), StringName(str(data.slots[1]))):
		return false
	# Earlier builds saved neither fitting entry for receivers added later.
	for id in [&"carbine", &"dmr", &"lmg"]:
		if not data.optics.has(id) and not data.parts.has(id):
			data.optics[id] = optics_for(id)[0]
			data.parts[id] = []
	for id in WEAPONS:
		if str(data.optics.get(id, "")) not in optics_for(id) or not data.parts.get(id) is Array:
			return false
	var worn := {}
	var saved: Variant = data.get("skins", {})
	if saved is Dictionary:
		for id in saved:
			# A skin or gun this build does not know falls back to the stock look.
			if StringName(str(id)) in available() and skin_named(StringName(str(saved[id]))) != null:
				worn[StringName(str(id))] = StringName(str(saved[id]))
	data.skins = worn
	return true

static func _well_formed(title: String) -> bool:
	return not title.is_empty() and title.length() <= NAME_LIMIT and title.strip_edges() == title and title == title.strip_escapes()

static func valid_name(title: String, except := "") -> bool:
	if not _well_formed(title):
		return false
	for existing: String in _profiles:
		if existing != except and existing.nocasecmp_to(title) == 0:
			return false
	return true

static func _progress() -> ConfigFile:
	if _progress_path == Progress.PATH:
		return Progress._read()
	var cfg := ConfigFile.new()
	return cfg if not FileAccess.file_exists(_progress_path) or cfg.load(_progress_path) == OK else null

static func snapshot(defaults := false) -> Dictionary:
	var data := {"slots": DEFAULT_SLOTS.duplicate() if defaults else slots(), "optics": {}, "parts": {},
		"skins": {} if defaults else _skins.duplicate()}
	var cfg := _progress()
	for id in WEAPONS:
		data.optics[id] = optics_for(id)[0] if defaults else optic_of(id)
		var parts: Variant = cfg.get_value("equipped", String(id), []) if cfg and not defaults else []
		data.parts[id] = Progress._validated(cfg, id, parts) if parts is Array else []
	return data

static func _apply(data: Dictionary) -> void:
	_slots.assign(data.slots)
	_optics = data.optics.duplicate()
	_skins = data.skins.duplicate()

## Only replace equipment. Unlock counters stay in the shared progression file.
static func restore_parts(parts: Dictionary) -> bool:
	var cfg := _progress()
	if cfg == null:
		return false
	var changed := false
	for id in WEAPONS:
		var valid := Progress._validated(cfg, id, parts[id])
		if cfg.get_value("equipped", String(id), []) != valid:
			cfg.set_value("equipped", String(id), valid)
			changed = true
	if not changed:
		return true
	return Progress._write(cfg) if _progress_path == Progress.PATH else cfg.save(_progress_path) == OK

static func profile_names() -> Array:
	_ensure()
	if _profiles.is_empty():
		_profiles[_active] = snapshot()
	return _profiles.keys()

static func active_profile() -> String:
	_ensure()
	return _active

## Roll the equipment sidecar back if the new profile generation cannot be committed.
static func _commit(items: Dictionary, title: String) -> bool:
	if _read_only or _progress() == null:
		return false
	var data: Dictionary = items[title]
	var cf := ConfigFile.new()
	cf.set_value("profiles", "version", SAVE_VERSION)
	cf.set_value("profiles", "selected", title)
	cf.set_value("profiles", "items", items)
	cf.set_value("profiles", "order", items.keys())
	cf.set_value("loadout", "slot_1", String(data.slots[0]))
	cf.set_value("loadout", "slot_2", String(data.slots[1]))
	for id in WEAPONS:
		cf.set_value("optics", String(id), String(data.optics[id]))
	var previous: Dictionary = snapshot().parts
	if not restore_parts(data.parts):
		return false
	if SafeConfig.write(_path, cf, _validate_save) != OK:
		restore_parts(previous)
		return false
	_profiles = items
	_active = title
	_apply(data)
	return true

static func save() -> bool:
	profile_names()
	var items := _profiles.duplicate()
	items[_active] = snapshot()
	return _commit(items, _active)

static func create_profile(title: String, copy_current := false) -> bool:
	profile_names()
	title = title.strip_edges()
	if not valid_name(title):
		return false
	var items := _profiles.duplicate()
	items[title] = snapshot(not copy_current)
	return _commit(items, title)

static func rename_profile(title: String) -> bool:
	profile_names()
	title = title.strip_edges()
	if not valid_name(title, _active):
		return false
	var items := {}   # rebuilt in order, so the profile keeps its place in the row
	for name: String in _profiles:
		if name == _active:
			items[title] = snapshot()
		else:
			items[name] = _profiles[name]
	return _commit(items, title)

## Fills the free places with ready-made pairs. Sights, parts and skins are copied from the active profile.
static func fill_places() -> bool:
	profile_names()
	var items := _profiles.duplicate()
	for starter: Array in STARTERS:
		if items.size() >= PLACES:
			break
		if not valid_name(starter[0]) or not is_valid_pair(starter[1], starter[2]):
			continue
		var data := snapshot()
		data.slots = [starter[1], starter[2]]
		items[starter[0]] = data
	return items.size() == _profiles.size() or _commit(items, _active)

static func select_profile(title: String) -> bool:
	profile_names()
	return _profiles.has(title) and _commit(_profiles, title)

static func delete_profile() -> bool:
	if profile_names().size() < 2:
		return false
	var items := _profiles.duplicate()
	items.erase(_active)
	return _commit(items, items.keys()[0])

static func restore_defaults() -> bool:
	profile_names()
	var items := _profiles.duplicate()
	items[_active] = snapshot(true)
	return _commit(items, _active)

## Forget the in-memory state (tests): next access reloads from disk, or defaults with `from_disk = false`.
static func reset(from_disk := true) -> void:
	_profiles = {}
	_active = "Standard"
	_read_only = false
	_loaded = not from_disk
	_slots = DEFAULT_SLOTS.duplicate()
	_optics = {}
	_skins = {}

## Fresh WeaponDef copies for the two slots, each with its chosen optic applied.
static func defs() -> Array[WeaponDef]:
	var out: Array[WeaponDef] = []
	for id in UnlockShop.playable(slots()):
		out.append(def_for(id))
	return out

static func def_for(id: StringName) -> WeaponDef:
	var d := (load(def_path(id)) as WeaponDef).duplicate() as WeaponDef
	d.optic = optic_of(id)
	return d
