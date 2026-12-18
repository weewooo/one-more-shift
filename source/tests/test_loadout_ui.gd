extends RefCounted
## Headless: loadout panel logic (two picks, optic cycling, invalid pairs).

func run() -> Array:
	var f: Array = []
	Loadout.reset(false)
	var p := LoadoutPanel.new()
	p.open()
	var original := Loadout.slots()
	var first_optic := Loadout.optic_of(original[0])
	var av := Loadout.available()
	if av.size() < 2:
		f.append("need >=2 weapons")
		return f
	if p.cards.size() != av.size(): f.append("card per available weapon")
	if p.picks.size() != 2: f.append("default picks")
	# pick two, then a third replaces the oldest
	p.picks = []
	p.toggle(av[0]); p.toggle(av[1])
	if Loadout.slots() != [av[0], av[1]]: f.append("set_slots not applied: %s" % [Loadout.slots()])
	if p.start_button.disabled: f.append("start disabled with two picks")
	if av.size() > 2:
		p.toggle(av[2])
		if p.picks != [av[1], av[2]]: f.append("third pick should drop oldest: %s" % [p.picks])
	p.toggle(p.picks[0])
	if p.picks.size() != 2: f.append("unpick must keep two")
	# same-weapon pair refused
	if Loadout.set_slots(av[0], av[0]): f.append("same pair accepted")
	# optics
	for id in av:
		var opts := Loadout.optics_for(id)
		for i in opts.size() + 1:
			p.cycle_optic(id)
			if not Loadout.optic_of(id) in opts: f.append("unsupported optic for %s" % id)
	if &"sniper" in av:
		var o := Loadout.optics_for(&"sniper")
		if not (&"scope" in o and &"iron" in o): f.append("sniper optics")
	p.close()
	if Loadout.slots() != original or Loadout.optic_of(original[0]) != first_optic:
		f.append("Back did not discard staged loadout")
	var preview := p._preview
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(30, 200)
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	preview._gui_input(drag)
	if preview._pivot.rotation.y < 0.3 or not is_equal_approx(preview._pivot.rotation.x, 0.22):
		f.append("drag or tilt limit")
	var reset := InputEventMouseButton.new()
	reset.button_index = MOUSE_BUTTON_LEFT
	reset.double_click = true
	preview._gui_input(reset)
	if not preview._pivot.rotation_degrees.is_equal_approx(preview.ROT):
		f.append("double click did not reset preview")
	p.free()
	Loadout.reset(false)
	return f
