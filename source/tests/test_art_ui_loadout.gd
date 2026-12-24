extends RefCounted
## Headless: loadout model names, skillshot grouping / filtering.

func run() -> Array:
	var f: Array = []
	Loadout.reset(false)
	for id in Loadout.available():
		var n := LoadoutPanel.model_name(id)
		if n == String(id).capitalize() or n.length() < 4:
			f.append("no fictional model name for %s" % id)
	Loadout.reset(false)

	var set := load(SkillshotScorer.SET_PATH) as SkillshotSet
	var list := SkillshotList.entries(set, {"skeet": 1}, {})
	for e in list:
		if not e["group"] in SkillshotList.GROUPS: f.append("bad group %s" % e["group"])
	if SkillshotList.filtered(list, "", 1).size() != 1: f.append("found filter")
	if SkillshotList.filtered(list, "", 2).size() != list.size() - 1: f.append("locked filter")
	if SkillshotList.filtered(list, "skeet", 0).size() < 1: f.append("search by name")
	if SkillshotList.filtered(list, "zzzz", 0).size() != 0: f.append("search nothing")
	return f
