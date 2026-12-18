extends RefCounted
## Headless: bounty target choice (range, alive, minimum fight size, far-half preference) and interval.

func run() -> Array:
	var f: Array = []
	var cands := [{"dist": 5.0, "alive": true}, {"dist": 20.0, "alive": true}, {"dist": 40.0, "alive": true},
		{"dist": 30.0, "alive": false}, {"dist": 80.0, "alive": true}]
	for r in [0.0, 0.3, 0.99]:
		var i := BountyDirector.pick(cands, r)
		if i != 2 and i != 1:
			f.append("pick(%s) = %d: must be an alive enemy inside 12-45 m" % [r, i])
	if BountyDirector.pick(cands, 0.0) != 2:
		f.append("roll 0 must take the farthest valid enemy")
	if BountyDirector.pick([{"dist": 20.0, "alive": true}, {"dist": 25.0, "alive": true}], 0.5) != -1:
		f.append("fewer than MIN_ALIVE enemies: no bounty")
	if BountyDirector.pick([{"dist": 3.0, "alive": true}, {"dist": 4.0, "alive": true}, {"dist": 90.0, "alive": true}], 0.5) != -1:
		f.append("nobody in range: no bounty")
	var d0 := BountyDirector.next_delay(0.0)
	var d1 := BountyDirector.next_delay(1.0)
	if d0 != BountyDirector.INTERVAL.x or d1 != BountyDirector.INTERVAL.y:
		f.append("interval bounds wrong")
	var n := Node3D.new()
	n.set_meta(&"bounty", true)
	if not SkillshotScorer.with_context({"tags": []}, n, 1.0)["tags"].has("bounty"):
		f.append("a bounty kill must carry the bounty tag")
	n.free()
	return f
