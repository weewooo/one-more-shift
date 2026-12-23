class_name CreditsSource
extends RefCounted
## Credits data, generated from ASSET_LICENSES.md (project root).
## ASSET_LICENSES.md is not a resource, so an exported build does not contain it; the build ships
## game/data/credits.json instead. Regenerate after editing ASSET_LICENSES.md:
##   godot --headless --path . -s res://game/data/credits_build.gd
## tests/test_credits.gd fails while credits.json is out of date.
## In the editor / a source checkout the markdown is read directly, so new rows always show up there.

const MD_PATH := "res://ASSET_LICENSES.md"
const JSON_PATH := "res://game/data/credits.json"
const ATTRIBUTION_PREFIX := "This work is based on"

## Returns {cc_by: Array[Dictionary], cc0: Array[Dictionary], other: Array[Dictionary]}.
## Each entry: {asset, name, title, author, source, license, attribution}.
static func load_credits() -> Dictionary:
	if FileAccess.file_exists(MD_PATH):
		return parse_markdown(FileAccess.get_file_as_string(MD_PATH))
	if FileAccess.file_exists(JSON_PATH):
		var data = JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH))
		if data is Dictionary:
			return data
	push_warning("Credits: neither %s nor %s found" % [MD_PATH, JSON_PATH])
	return {"cc_by": [], "cc0": [], "other": []}

## Splits a markdown table row on unescaped '|' and unescapes '\|'.
static func split_row(line: String) -> PackedStringArray:
	var cells := PackedStringArray()
	var s := line.strip_edges()
	if s.begins_with("|"):
		s = s.substr(1)
	if s.ends_with("|") and not s.ends_with("\\|"):
		s = s.substr(0, s.length() - 1)
	var cur := ""
	var i := 0
	while i < s.length():
		var ch := s[i]
		if ch == "\\" and i + 1 < s.length() and s[i + 1] == "|":
			cur += "|"
			i += 2
			continue
		if ch == "|":
			cells.append(cur.strip_edges())
			cur = ""
		else:
			cur += ch
		i += 1
	cells.append(cur.strip_edges())
	return cells

static func parse_markdown(md: String) -> Dictionary:
	var out := {"cc_by": [], "cc0": [], "other": []}
	var cols := {}
	for raw in md.split("\n"):
		var line := raw.strip_edges()
		if not line.begins_with("|"):
			cols = {}
			continue
		var cells := split_row(line)
		if cols.is_empty():
			for i in cells.size():
				cols[cells[i].to_lower()] = i
			continue
		if cells.size() > 0 and cells[0].replace("-", "").replace(":", "").strip_edges() == "":
			continue   # separator row
		var entry := _entry(cells, cols)
		if entry.is_empty():
			continue
		var lic: String = entry.license.to_upper()
		if lic.contains("CC-BY") or lic.contains("CC BY"):
			out.cc_by.append(entry)
		elif lic.contains("CC0") and not lic.contains("PIXABAY"):
			out.cc0.append(entry)
		else:
			out.other.append(entry)
	return out

static func _cell(cells: PackedStringArray, cols: Dictionary, key: String) -> String:
	for k in cols:
		if str(k).begins_with(key):
			var i: int = cols[k]
			return cells[i].replace("`", "") if i < cells.size() else ""
	return ""

static func _entry(cells: PackedStringArray, cols: Dictionary) -> Dictionary:
	var asset := _cell(cells, cols, "asset")
	var author := _cell(cells, cols, "author")
	var license := _cell(cells, cols, "license")
	var source := _cell(cells, cols, "source")
	if license.to_lower().begins_with("as listed above"):
		return {}   # a note on rows that are credited already
	if asset == "" or license.to_lower().begins_with("original") or author.to_lower().begins_with("project"):
		return {}   # project-owned work needs no credit
	var attribution := ""
	for c in cells:
		if c.begins_with(ATTRIBUTION_PREFIX):
			attribution = c
	var title := ""
	if attribution != "":
		var a := attribution.find("\"")
		var b := attribution.find("\"", a + 1)
		if a >= 0 and b > a:
			title = attribution.substr(a + 1, b - a - 1)
	var lic_up := license.to_upper()
	if attribution == "" and (lic_up.contains("CC-BY") or lic_up.contains("CC BY")):
		attribution = "\"%s\" by %s (%s), licensed under %s" % [display_name(asset), author, source, license]
	return {"asset": asset, "name": display_name(asset), "title": title, "author": author, "source": source,
		"license": license, "attribution": attribution}

## Short readable name: parenthetical notes removed, "assets/" dropped, single model files reduced to the file name.
static func display_name(asset: String) -> String:
	var re := RegEx.create_from_string("\\([^()]*\\)")
	var name := re.sub(asset, "", true).strip_edges()
	while name.contains("  "):
		name = name.replace("  ", " ")
	name = name.trim_suffix(",").strip_edges()
	if name.begins_with("assets/"):
		name = name.substr(7)
	if not name.contains(" ") and name.get_extension() in ["glb", "gltf", "fbx", "blend"]:
		name = name.get_file()
	return name if name != "" else asset
