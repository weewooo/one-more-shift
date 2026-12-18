extends SceneTree

const CreditsSource := preload("res://game/data/credits_source.gd")
## Writes game/data/credits.json from ASSET_LICENSES.md (the exported build ships only the JSON).
## Usage: godot --headless --path . -s res://game/data/credits_build.gd

func _init() -> void:
	if not FileAccess.file_exists(CreditsSource.MD_PATH):
		printerr("credits_build: %s missing" % CreditsSource.MD_PATH)
		quit(1)
		return
	var data := CreditsSource.parse_markdown(FileAccess.get_file_as_string(CreditsSource.MD_PATH))
	var f := FileAccess.open(CreditsSource.JSON_PATH, FileAccess.WRITE)
	if f == null:
		printerr("credits_build: cannot write %s" % CreditsSource.JSON_PATH)
		quit(1)
		return
	f.store_string(JSON.stringify(data, "\t", false) + "\n")
	f.close()
	print("credits_build: wrote %s (%d CC-BY, %d CC0, %d other)" % [CreditsSource.JSON_PATH,
		data.cc_by.size(), data.cc0.size(), data.other.size()])
	quit(0)
