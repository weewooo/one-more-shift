extends RefCounted
## Text that comes from outside: codes people paste, results a mode hands over.

const ALPHABET := "23456789ABCDEFGHJKMNPQRSTUVWXYZ"

## The code inside any text: an own word of six characters, also written as "abc 234" or "ABC-234".
static func find_code(text: String) -> String:
	var plain := text.strip_edges().to_upper().replace("-", "").replace(" ", "")
	if is_code(plain):
		return plain
	var best := ""
	for word in text.replace("\n", " ").replace("\t", " ").split(" ", false):
		var bare := word.lstrip(":\"'(").rstrip(".,!\"')")
		if bare == bare.to_upper() and is_code(bare):
			best = bare
	return best

static func is_code(text: String) -> bool:
	if text.length() != 6:
		return false
	for c in text:
		if not ALPHABET.contains(c):
			return false
	return true

static func clean_result(raw: Dictionary) -> Dictionary:
	var rows: Array = []
	var given: Variant = raw.get("rows", [])
	if given is Array:
		for row: Variant in given.slice(0, 12):
			if row is Array and row.size() >= 3:
				rows.append([str(row[0]).left(32), str(row[1]).left(24), str(row[2]).left(24)])
	var out := {"title": str(raw.get("title", "")).left(48), "rows": rows}
	if raw.get("winner") in [0, 1]:          # 1 v 1: seat of the winner, and of the winner of every round
		out["winner"] = int(raw["winner"])
		out["rounds"] = ""
		for c in str(raw.get("rounds", "")).left(24):
			if c in "01":
				out["rounds"] += c
	return out
