extends RefCounted

const Overlay := preload("res://game/ui/survival_hud.gd")
const Breach := preload("res://game/modes/survival_breach.gd")
const Gate := preload("res://game/modes/survival_barricade.gd")

func run() -> Array:
	var failures := []
	var buy := {"action": "BUY", "name": "AMMO\nGale P9 +12", "cost": 150, "binding": "Mouse 4", "hold": 0.6}
	var line := Overlay.prompt_parts(buy, 140)
	if line.key != "HOLD [Mouse 4]" or line.hold != 0.6 or line.target.contains("\n") or not line.note.contains("NEED 10"):
		failures.append("Chalk prompt must preserve binding, progress and deficit in one line")
	var machine := {"action": "DRAW", "name": "Salvage", "cost": 850, "binding": "X"}
	if Overlay.prompt_parts(machine, 900).note != "850 PTS ON CLAIM":
		failures.append("Draw must explain deferred payment")
	machine.max_cost = 1450
	if Overlay.prompt_parts(machine, 1500).note != "850–1450 PTS ON CLAIM":
		failures.append("Salvage must show the full possible price range before drawing")
	machine.action = "WAIT"
	if not Overlay.prompt_parts(machine, 900).key.is_empty():
		failures.append("Cannot act while salvage draw is pending")
	machine.action = "CLAIM"
	machine.seconds = 5.2
	machine.cost = 1450
	machine.name = "Rivet Arc"
	line = Overlay.prompt_parts(machine, 1500)
	if not line.note.begins_with("1450 PTS") or line.note.contains("850") or not line.target.contains("RIVET ARC"):
		failures.append("Claim must show only the actual weapon and price")
	machine.cost = 0
	line = Overlay.prompt_parts(machine, 0)
	if line.key.is_empty() or not line.note.contains("FREE") or not line.note.contains("6s"):
		failures.append("Zero cost claim lost input or deadline")
	buy.cost = 0
	if not Overlay.prompt_parts(buy, 0).key.is_empty():
		failures.append("Full reserve must not request payment")
	var forge := {"action": "OVERCLOCK", "binding": "Mouse 5", "name": "Furnace 8 · TIER 1", "cost": 2500, "hold": 0.4}
	line = Overlay.prompt_parts(forge, 2500)
	if line.key != "HOLD [Mouse 5]" or line.hold != 0.4 or line.note != "2500 PTS" or line.target != "OVERCLOCK  FURNACE 8 · TIER 1":
		failures.append("Forge must show the bound key, next tier, hold progress and exact price")
	forge.cost = 5000
	forge.name = "Furnace 8 · TIER 2"
	line = Overlay.prompt_parts(forge, 4750)
	if not line.key.is_empty() or line.hold != 0.0 or not line.note.contains("5000 PTS") or not line.note.contains("NEED 250"):
		failures.append("An unaffordable upgrade should explain the shortfall without inviting a hold")
	forge.cooldown = 1.2
	line = Overlay.prompt_parts(forge, 5000)
	if not line.key.is_empty() or line.note != "READY IN 2s" or line.hold != 0.0:
		failures.append("Cooling forge offered an immediate upgrade")
	forge.maxed = true
	forge.cost = 0
	line = Overlay.prompt_parts(forge, 5000)
	if not line.key.is_empty() or line.note != "MAX TIER" or not line.target.contains("TIER 2"):
		failures.append("Max tier must take precedence over cooldown and price")
	var weapon := WeaponDef.new()
	weapon.display_name = "Rivet Arc"
	if Overlay.weapon_title(weapon) != "RIVET ARC   ·   BASE":
		failures.append("Stock weapon displayed as upgraded")
	weapon.set_meta(&"kiln_tier", 2)
	if Overlay.weapon_title(weapon) != "RIVET ARC   ·   TIER 2":
		failures.append("Ammo HUD must show the actual equipped tier")
	var director := Breach.new()
	var gate := Gate.new()
	director._active = gate
	if not director.prompt().is_empty():
		failures.append("Intact barricade showed an interaction")
	gate.boards = 1
	gate.work(true, Breach.Wave.TUNE.repair_seconds * 0.5)
	line = Overlay.prompt_parts(director.prompt(), 0)
	if not is_equal_approx(line.hold, 0.5) or not line.note.begins_with("+") or line.key.is_empty():
		failures.append("Board prompt must show held fraction and available reward")
	director.paid = Breach.Wave.TUNE.repair_cap
	if not Overlay.prompt_parts(director.prompt(), 0).note.is_empty():
		failures.append("No repair reward after cap")
	gate.warning = true
	if not director.prompt().is_empty():
		failures.append("Incoming breach must suppress repair prompt")
	gate.free()
	return failures
