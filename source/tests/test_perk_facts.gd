extends RefCounted
## The numbers on the perk rows are the numbers of the game: same modifiers, gun and tuning, nothing spent by looking.

class Holder:
	var gun: WeaponState
	func state() -> WeaponState:
		return gun

class Body extends Node:
	var weapon_holder := Holder.new()
	var health := {"tuning": load("res://game/player/default_health.tres")}
	var kick := Kick.new()
	var lash := Lash.new()
	var locomotion := {"tuning": load("res://game/data/default_movement.tres")}

var f: Array = []
var body := Body.new()

func gun(id: String) -> void:
	body.weapon_holder.gun = WeaponState.new(load("res://game/data/weapons/%s.tres" % id))

func pair(id: StringName, mods: RunModifiers, want: String) -> void:
	var p := PerkFacts.of(id, mods, body)
	var got := "%s > %s" % [p.before, p.after]
	if got != want:
		f.append("%s rank %d: %s, expected %s" % [p.name, p.level, got, want])

func with(ids: Array) -> RunModifiers:
	var m := RunModifiers.new()
	for id: StringName in ids:
		UpgradePool.apply(id, m)
	return m

func run() -> Array:
	gun("revolver")
	pair(&"headshot", with([]), "138 > 179")
	pair(&"headshot", with([&"headshot"]), "179 > 220")
	pair(&"glass_cannon", with([&"glass_cannon"]), "77 > 99")
	pair(&"headshot", with([&"dmg"]), "158 > 206")
	gun("ar")
	pair(&"headshot", with([]), "56 > 73")
	pair(&"headshot", with([&"headshot"]), "73 > 90")
	pair(&"dmg", with([]), "34 > 39")
	pair(&"fire_rate", with([]), "650 > 728")
	pair(&"mag", with([]), "30 > 38")
	pair(&"reload", with([]), "2.3 > 1.9 S")
	gun("pump")
	pair(&"headshot", with([]), "26×10 > 33×10")
	gun("splitter")
	pair(&"headshot", with([]), "21×14 > 27×14")
	pair(&"sling", with([]), "2.2 > 2.8 S")
	pair(&"slowmo", with([]), "1.6 > 2.2 S")
	pair(&"lash_cd", with([]), "1.0 > 0.8 S")
	pair(&"max_hp", with([]), "100 > 125")
	pair(&"kick_dist", with([]), "2.2 > 2.9 M")
	gun("ar")                                  # two rounds of the Splitter do not grow with every rank
	# Every perk through all its ranks: a line of text, an icon, each rank starts where the last one ended.
	for o: Dictionary in UpgradePool.POOL + UpgradePool.ARENA:
		var m := with([&"drift"] if o.id == &"sling" else [])
		var last := ""
		if not FileAccess.file_exists("res://assets/ui/perks/%s.svg.import" % o.id):
			f.append("no icon for %s" % o.id)
		for rank in mini(o.max, 6):
			var before := str(m.to_dict())
			var p := PerkFacts.of(o.id, m, body)
			if str(m.to_dict()) != before:
				f.append("looking at %s changed the run" % o.id)
			if p.gain == "" or p.lines.is_empty() or (p.after == "" and p.short.size() != 2) or p.level != rank + 1:
				f.append("%s rank %d says too little: %s" % [o.id, rank + 1, p])
			if p.after != "":
				if p.before == p.after.get_slice(" ", 0):
					f.append("%s rank %d shows no change" % [o.id, rank + 1])
				if last != "" and absf(float(last) - float(p.before)) > 0.051:
					f.append("%s rank %d starts at %s, the last one ended at %s" % [o.id, rank + 1, p.before, last])
				last = p.after
			UpgradePool.apply(o.id, m)
	# Notes and costs follow what is owned.
	if PerkFacts.of(&"wall_relay", with([]), body).limit != "1/4 MAG PER WALLRUN KILL  ·  FIRST 3 PER WAVE" \
			or not PerkFacts.of(&"wall_relay", with([&"sling"]), body).limit.begins_with("1/2 MAG"):
		f.append("wallrunner reward")
	if PerkFacts.of(&"deadeye", with([]), body).note != "" or PerkFacts.of(&"deadeye", with([&"headshot"]), body).note != "+5 HP WITH MARKSMAN":
		f.append("deadeye note")
	if PerkFacts.of(&"glass_cannon", with([&"glass_cannon"]), body).cost != "+40% DAMAGE TAKEN  ·  +80% TOTAL":
		f.append("glass cannon cost")
	body.kick.free()
	body.lash.free()
	body.free()
	return f
