extends RefCounted

const P := preload("res://game/progress/attachment_progress.gd")
const Catalog := preload("res://game/weapons/attachment_catalog.gd")

func run() -> Array:
	var f := []
	var path := "user://mastery_%d.cfg" % Time.get_ticks_usec()
	var cfg := ConfigFile.new()
	cfg.set_value("counts", "brake", 1)
	cfg.set_value("equipped", "ar", ["brake"])
	cfg.save(path)
	cfg = P._read(path)
	for i in 30:
		P.credit(cfg, &"ar", i < 12, false)
		for part in Catalog.MASTERY:
			if P._earned(cfg, part, &"ar") != (i + 1 >= Catalog.MASTERY[part]) or P._earned(cfg, part, &"smg"):
				f.append("wrong reward tier or weapon " + part)
	for gun in [&"smg", &"pump", &"dmr"]:
		for i in 5:
			P.credit(cfg, gun, false, false)
	for i in 5:
		P.credit(cfg, &"", false, true)
	if not P._write(cfg, path):
		f.append("could not save mastery")
	cfg = P._read(path)
	if cfg.get_value("equipped", "ar") != ["brake"] or not P._earned(cfg, "brake"):
		f.append("lost previous unlock or equipment")
	for key in P.ACHIEVEMENTS:
		if P.achievement(cfg, key) != P.ACHIEVEMENTS[key][2]:
			f.append("missing achievement " + key)
	if P._validated(cfg, &"ar", ["compensator", "brake", "counterweight", "index_grip"]) != ["compensator", "counterweight"]:
		f.append("slot conflict or capacity")
	var ar := Loadout.def_for(&"ar")
	if Catalog.apply(ar, ["index_grip"]).reload_time >= ar.reload_time or Catalog.apply(ar, ["counterweight"]).recoil_recovery <= ar.recoil_recovery or Catalog.apply(ar, ["compensator"]).recoil_pitch >= ar.recoil_pitch:
		f.append("reward does not alter weapon handling")
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	return f
