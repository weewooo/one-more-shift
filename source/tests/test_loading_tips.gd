extends RefCounted

const Loading := preload("res://game/ui/shift_loading.gd")

func run() -> Array:
	var failures := []
	var seen := []
	for pool in Loading.TIPS.data.values():
		for tip in pool:
			if tip in seen:
				failures.append("Duplicate loading tip: " + tip)
			seen.append(tip)
			var rendered := Loading.format_tip(tip)
			if rendered.contains("{") or rendered.contains("[]"):
				failures.append("Unresolved input: " + rendered)
	if seen.size() < 30:
		failures.append("Insufficient loading tips")
	var history := []
	for mode in ["startup", "training", "arena", "push", "endless", "main menu"]:
		for i in 30:
			var previous := history.duplicate()
			var text := Loading.pick_tip(mode, history)
			if text in previous:
				failures.append("Repeated a recent tip")
			for other in ["training", "arena", "push", "endless"]:
				if other != mode and text in Loading.TIPS.data[other]:
					failures.append("Tip for wrong mode " + mode)
	for mode in ["private session", "zombie"]:
		history.clear()
		var pool: Array = Loading.TIPS.data[mode]
		for i in 30:
			var recent := history.slice(maxi(0, history.size() - pool.size() + 1))
			var tip := Loading.pick_tip(mode, history)
			if not tip in pool or tip in recent:
				failures.append("Unrelated or repeated hint in " + mode)
			if mode == "zombie" and (tip.to_lower().contains("revolver") or tip.to_lower().contains("survival")):
				failures.append("Stale Zombie hint")
	var pad := ToggleState.using_pad
	var old := Keybinds.get_bindings(&"jump")
	ToggleState.using_pad = false
	Keybinds._apply(&"jump", ["mouse:5"])
	if Loading.format_tip("{jump}") != "[" + Keybinds.label("mouse:5") + "]":
		failures.append("Mouse remap ignored")
	Keybinds._apply(&"jump", old)
	ToggleState.using_pad = true
	if Loading.format_tip("{jump}") != "[" + Keybinds.prompt(&"jump") + "]":
		failures.append("Controller prompt ignored")
	if Loading.format_tip("{weapon_pickup}") != "[" + Keybinds.prompt(&"weapon_pickup") + "]":
		failures.append("Zombie purchase controller prompt ignored")
	ToggleState.using_pad = pad
	return failures
