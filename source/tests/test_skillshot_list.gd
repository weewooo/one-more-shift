extends RefCounted
## Headless: pause skillshot list descriptions (every award readable, no raw tags) and earned-first ordering.

func run() -> Array:
	var f: Array = []
	var set := load(SkillshotScorer.SET_PATH) as SkillshotSet
	for d in set.defs:
		var s := SkillshotList.describe(d)
		if s.length() < 6 or s.contains("environment:") or s.contains("_"):
			f.append("%s: unreadable how-to '%s'" % [d.id, s])
	var list := SkillshotList.entries(set, {"skeet": 2}, {"dome_shot": 5})
	if list.size() != set.defs.size():
		f.append("list must hold every award")
	var first_two := [list[0]["id"], list[1]["id"]]
	if not (first_two.has("skeet") and first_two.has("dome_shot")):
		f.append("earned awards must come first, got %s" % [first_two])
	if int(list.filter(func(e: Dictionary) -> bool: return e["id"] == "skeet")[0]["run"]) != 2:
		f.append("run count missing")
	return f
