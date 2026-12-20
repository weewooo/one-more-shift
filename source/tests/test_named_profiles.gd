extends RefCounted

func run() -> Array:
	var failures := []
	var test_path := "user://test_named_profiles_%d.cfg" % Time.get_ticks_usec()
	Loadout._path = test_path
	Loadout._progress_path = test_path + ".parts"
	var parts := ConfigFile.new()
	parts.set_value("counts", "brake", 1)
	parts.set_value("equipped", "ar", ["brake", "rail"])
	parts.save(Loadout._progress_path)
	Loadout.reset()
	var legacy := ConfigFile.new()
	legacy.set_value("loadout", "slot_1", "ar")
	legacy.set_value("loadout", "slot_2", "smg")
	legacy.save(test_path)
	if Loadout.slots() != [&"ar", &"smg"] or Loadout.optic_of(&"revolver") != &"iron":
		failures.append("legacy pair and optic migration")
	if Loadout.delete_profile() or Loadout.create_profile(" ") or Loadout.create_profile("standard"):
		failures.append("empty, duplicate or last profile")
	if not Loadout.create_profile("Precision") or Loadout.slots() != Loadout.DEFAULT_SLOTS:
		failures.append("new profile")
	if not Loadout.snapshot().parts.ar.is_empty():
		failures.append("new profile inherited attachments")
	Loadout.set_slots(&"sniper", &"ar")
	Loadout.set_optic(&"sniper", &"red_dot")
	if not Loadout.save() or not Loadout.create_profile("Copy", true):
		failures.append("save or duplicate")
	if not Loadout.rename_profile("Scout") or Loadout.rename_profile("Precision"):
		failures.append("rename or collision")
	Loadout.reset()
	if Loadout.active_profile() != "Scout" or Loadout.slots() != [&"sniper", &"ar"] or Loadout.defs()[0].optic != &"red_dot":
		failures.append("active profile reload")
	if not Loadout.restore_defaults() or Loadout.slots() != Loadout.DEFAULT_SLOTS:
		failures.append("restore defaults")
	if not Loadout.select_profile("Precision") or Loadout.optic_of(&"sniper") != &"red_dot":
		failures.append("duplicate changed source")
	if not Loadout.delete_profile() or Loadout.select_profile("Precision"):
		failures.append("delete")
	if not Loadout.select_profile("Standard") or Loadout.slots() != [&"ar", &"smg"]:
		failures.append("legacy loadout lost")
	if Loadout.snapshot().parts.ar != ["brake"]:
		failures.append("unlocked parts lost or locked part applied")
	legacy.set_value("profiles", "version", 999)
	legacy.save(test_path)
	Loadout.reset()
	if Loadout.save():
		failures.append("overwrote future profile format")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Loadout._progress_path))
	Loadout._progress_path = Loadout.Progress.PATH
	Loadout._path = Loadout.PATH
	Loadout.reset()
	return failures
