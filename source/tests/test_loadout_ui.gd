extends RefCounted
## Loadout screen: a save from 0.4.1 is taken over, five profiles, every click saves, locked things say why.
const OLD := """; One More Shift save
[profiles]

version=1
selected="Night shift"
items={
"Night shift": {
"optics": {&"ar": &"iron", &"carbine": &"iron", &"dmr": &"red_dot", &"lmg": &"iron", &"pump": &"iron", &"revolver": &"red_dot", &"smg": &"red_dot", &"sniper": &"holo"},
"parts": {&"ar": Array[String](["rail", "quickgrip"]), &"carbine": Array[String]([]), &"dmr": Array[String]([]), &"lmg": Array[String]([]), &"pump": Array[String](["quickgrip", "extension"]), &"revolver": Array[String](["extension", "quickgrip"]), &"smg": Array[String](["brake", "brace"]), &"sniper": Array[String](["brake", "wrap"])},
"slots": Array[StringName]([&"dmr", &"revolver"])
},
"Heavy": {
"optics": {&"ar": &"holo", &"carbine": &"iron", &"dmr": &"scope", &"lmg": &"holo", &"pump": &"iron", &"revolver": &"iron", &"smg": &"iron", &"sniper": &"scope"},
"parts": {&"ar": Array[String]([]), &"carbine": Array[String]([]), &"dmr": Array[String]([]), &"lmg": Array[String](["brake"]), &"pump": Array[String]([]), &"revolver": Array[String]([]), &"smg": Array[String]([]), &"sniper": Array[String]([])},
"slots": Array[StringName]([&"lmg", &"pump"])
}
}

[loadout]

slot_1="dmr"
slot_2="revolver"

; End of save
"""
const PARTS := "; One More Shift save\n[counts]\n\nquickgrip=2\nbrake=1\nrail=3\nextension=3\nbrace=3\nwrap=2\n\n[meta]\n\nversion=1\n\n[equipped]\n\nrevolver=Array[String]([\"extension\", \"quickgrip\"])\n\n; End of save\n"
var f: Array = []
var path := "user://test_loadout_ui_%d.cfg" % Time.get_ticks_usec()

func _check(ok: bool, text: String) -> void:
	if not ok:
		f.append(text)

func _put(file: String, text: String) -> void:
	var out := FileAccess.open(file, FileAccess.WRITE)
	out.store_string(text)
	out.close()

func run() -> Array:
	Loadout._path = path
	Loadout._progress_path = path + ".parts"
	_put(path, OLD)
	_put(path + ".parts", PARTS)
	Loadout.reset()
	_takeover()
	_too_many()
	_found_guns()
	for file in [path, path + ".bak", path + ".parts", path + ".parts.bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	Loadout._path = Loadout.PATH
	Loadout._progress_path = Loadout.Progress.PATH
	Loadout.reset(false)
	_screen()
	Loadout.reset(false)
	return f

func _takeover() -> void:
	_check(Loadout.active_profile() == "Night shift" and Loadout.slots() == [&"dmr", &"revolver"] and Loadout.optic_of(&"dmr") == &"red_dot", "old profile is not active")
	_check(Loadout.fill_places() and Loadout.profile_names().size() == Loadout.PLACES, "not five profiles: %s" % [Loadout.profile_names()])
	_check(Loadout.profile_names().slice(0, 2) == ["Night shift", "Heavy"], "old profiles lost their places")
	_check(Loadout.slots() == [&"dmr", &"revolver"], "filling the places changed the guns")
	_check(Loadout.set_skin(&"dmr", &"night_tiger") and not Loadout.set_skin(&"dmr", &"no_such_skin") and Loadout.save(), "skin not saved")
	_check(Loadout.rename_profile("Scout") and Loadout.profile_names()[0] == "Scout", "a new name moved the profile")
	var row := Loadout.profile_names()
	Loadout.reset()          # restart
	_check(Loadout.profile_names() == row, "a restart moved the profiles: %s, before %s" % [Loadout.profile_names(), row])
	_check(Loadout.profile_names().size() == Loadout.PLACES and Loadout.skin_of(&"dmr") != null and Loadout.skin_of(&"dmr").id == &"night_tiger", "skin or profiles lost after a restart")
	_check(Loadout.snapshot().parts.revolver == ["extension", "quickgrip"] and Loadout.snapshot().parts.smg == ["brake", "brace"], "parts of the old profile lost")
	_check(Loadout.select_profile("Heavy") and Loadout.slots() == [&"lmg", &"pump"] and Loadout.optic_of(&"ar") == &"holo" and Loadout.snapshot().parts.lmg == ["brake"], "second old profile lost something")
	_check(Loadout.skin_of(&"dmr") == null, "a skin leaked into another profile")
	_check(Loadout.select_profile("Scout") and Loadout.skin_of(&"dmr") != null, "skin did not come back")

func _too_many() -> void:
	for i in 4:
		Loadout.create_profile("Extra %d" % i, true)
	Loadout.reset()
	_check(Loadout.fill_places() and Loadout.profile_names().size() == 9, "profiles of an old save were dropped")

func _found_guns() -> void:
	_check(Loadout.set_slots(&"midge", &"splitter") and Loadout.set_skin(&"midge", &"overspray") and Loadout.save(), "the new guns cannot be carried")
	Loadout.reset()
	_check(Loadout.slots() == [&"midge", &"splitter"] and Loadout.defs()[0].id == &"midge" and Loadout.skin_of(&"midge") != null, "the new guns are lost after a restart")
	_check(not Loadout.set_slots(&"pistol", &"ar") and not Loadout.set_slots(&"tacker", &"ar"), "guns that are only found were accepted")

func _screen() -> void:
	for id in Loadout.available():
		_check(LoadoutPanel.MODEL_NAMES.has(id), "%s has no name" % id)
		_check(ResourceLoader.exists(Loadout.def_path(id)), "%s has no data" % id)
	for file in ResourceLoader.list_directory("res://game/data/weapons"):
		if file.ends_with(".tres") and load("res://game/data/weapons/" + file) is WeaponDef:
			_check(LoadoutPanel.MODEL_NAMES.has(StringName(file.get_basename())), "%s is missing on the loadout screen" % file)
	_check(Loadout.skins().size() == 6, "expected six skins, found %d" % Loadout.skins().size())
	var p := LoadoutPanel.new()
	p.unlocks = LoadoutPanel.Unlocks.new()
	p.visible = true
	p._names = Loadout.profile_names()
	p._snaps = Loadout._profiles
	p.place = &"gun"
	p.refresh()
	_check(p._options.size() == 11 and p.weapon() == &"revolver", "not every gun is on the first page: %d" % p._options.size())
	_check(&"tacker" not in p._options and &"ridgeback" in p._options, "a gun that is only found in Zombie lies on the bench")
	for id in Loadout.available():
		Loadout._slots = [id, &"ar" if id != &"ar" else &"smg"] as Array[StringName]
		p.refresh()
		_check(p._choices(&"sight") == Loadout.optics_for(id), "sights of %s" % id)
		_check(p._choices(&"muzzle").size() == (4 if id in Loadout.WEAPONS else 0), "muzzle parts of %s" % id)
		_check(p._choices(&"skin").size() == 7, "skins of %s" % id)
	_unlocking(p)
	p.free()

func _unlocking(p: LoadoutPanel) -> void:
	for starter: Array in Loadout.STARTERS:
		for i in [1, 2]:
			_check(starter[i] in [&"smg", &"ar", &"carbine", &"pump", &"revolver"], "%s needs a gun new players do not own" % starter[0])
	_check(not p.unlocks.active() and not p.for_sale(&"gun", &"lmg"), "without an account something is locked")
	var account := preload("res://tests/unlock_stub.gd").new()
	p.unlocks = account
	Loadout.set_slots(&"ar", &"smg")
	p.hold = 0
	p.place = &"gun"
	p.refresh()
	p.press_tile(p._options.find(&"midge"))
	_check(p.look == &"midge" and Loadout.slots() == [&"ar", &"smg"] and account.points == 7400, "looking at a locked gun changed something")
	_check(p.unlock_button.visible and not p.unlock_button.disabled and p._setup().id == &"midge", "the locked gun is not in the middle with its button")
	p._press_unlock()
	_check(not account.owned("weapon/midge") and p._message.begins_with("Hold"), "a short click bought the gun")
	p.press_tile(p._options.find(&"lmg"))
	_check(p.unlock_button.disabled, "a gun that costs too much can be bought")
	p.press_tile(p._options.find(&"ar"))
	_check(p.look == &"" and not p.unlock_button.visible, "an owned gun did not end the look")
