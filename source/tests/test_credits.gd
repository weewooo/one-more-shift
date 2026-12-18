extends RefCounted
## Headless: credits parse ASSET_LICENSES.md, the screen lists the CC-BY weapons with attribution, credits.json is current,
## and the credits open from Options > About and close on Escape.

func run() -> Array:
	var f: Array = []
	var md := FileAccess.get_file_as_string(CreditsSource.MD_PATH)
	var data := CreditsSource.parse_markdown(md)
	var by_name := {}
	for e in data.cc_by:
		by_name[e.name] = e
	for n in ["ar.glb", "smg.glb", "pump.glb"]:
		if not by_name.has(n):
			f.append("CC-BY entry missing: " + n)
		elif not str(by_name[n].attribution).begins_with(CreditsSource.ATTRIBUTION_PREFIX):
			f.append("attribution text missing for " + n)
	if by_name.has("pump.glb") and by_name["pump.glb"].title != "Remington 870 (PBR|GR)":
		f.append("escaped pipe not unescaped: " + str(by_name["pump.glb"].title))
	if data.cc0.is_empty(): f.append("no CC0 entries parsed")
	for e in data.cc0 + data.other:
		if str(e.author).to_lower().begins_with("project"): f.append("project-owned row listed: " + str(e.asset))

	# exported builds read credits.json: it must match the markdown
	var js = JSON.parse_string(FileAccess.get_file_as_string(CreditsSource.JSON_PATH))
	if not (js is Dictionary):
		f.append("credits.json missing/invalid")
	elif JSON.stringify(js) != JSON.stringify(JSON.parse_string(JSON.stringify(data))):
		f.append("credits.json out of date: run godot --headless --path . -s res://game/data/credits_build.gd")

	var scene := load("res://game/ui/credits_screen.tscn") as PackedScene
	var cs := scene.instantiate() as CreditsScreen
	if cs == null:
		return f + ["credits scene did not instantiate"]
	cs.build()
	var txt := cs.text_dump()
	for needle in ["ar.glb", "M16A1", "smg.glb", "MP-5", "pump.glb", "Remington 870", "CC-BY-4.0",
			"Made with Godot Engine", "ambientCG", "Kenney"]:
		if not txt.contains(needle): f.append("credits text lacks '%s'" % needle)
	if not txt.contains(Engine.get_license_text().strip_edges().substr(0, 40)): f.append("Godot license text missing")
	if txt.find("ar.glb") > txt.find("ambientCG"): f.append("CC-BY not listed before CC0")
	cs.free()

	# credits screen: Escape closes it
	# Escape / back closes the screen
	var cs2 := scene.instantiate() as CreditsScreen
	var closed := [false]
	cs2.closed.connect(func() -> void: closed[0] = true)
	cs2.open()
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	cs2._input(ev)
	if cs2.visible or not closed[0]: f.append("Escape did not close credits")
	cs2.free()

	# menu wiring: checked in source, because run() executes in SceneTree._init where autoloads used by
	# the UI scripts (GameSettings, Events) are not yet registered and they cannot compile there
	# ART-UI: credits moved from the title menu to Options > About (button "Credits and licences" -> open_credits)
	var opt_src := FileAccess.get_file_as_string("res://game/ui/options_menu.gd")
	if not opt_src.contains("_add_page(\"About\", _build_about)"): f.append("options have no About page")
	if not opt_src.contains("pressed.connect(open_credits)"): f.append("About page has no credits button")
	if not opt_src.contains("res://game/ui/credits_screen.tscn"): f.append("options do not load the credits scene")
	return f
