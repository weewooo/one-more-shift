extends RefCounted
## Headless: mid-run personal-best cue fires once per key, never without a stored best.

func run() -> Array:
	var f: Array = []
	var best := {"score": 500, "distance": 100.0, "room": 3}
	if not BestWatch.crossed(best, {"score": 400, "distance": 50.0, "room": 2}, []).is_empty():
		f.append("below the best: no cue")
	if BestWatch.crossed(best, {"score": 600, "distance": 120.0, "room": 3}, []) != ["score", "distance"]:
		f.append("score + distance beaten must cue both (hall equal is no best)")
	if BestWatch.crossed(best, {"score": 600, "distance": 120.0, "room": 4}, ["score", "distance"]) != ["room"]:
		f.append("announced keys must not repeat")
	if not BestWatch.crossed({"score": 0}, {"score": 50}, []).is_empty():
		f.append("no stored best: no cue")
	return f
