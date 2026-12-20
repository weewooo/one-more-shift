extends RefCounted
## Only the four presentation strings below are stored or shared.
const Safe := preload("res://game/core/safe_config.gd")
const PATH := "user://player_card.cfg"
const BADGES: Array[String] = ["WING", "BOLT", "STAR", "FANG"]
const ACCENTS: Array[String] = ["f5a838", "69dbc1", "7db9ff", "ff877c", "ce9cff", "dde5e4"]
const DEFAULTS := {"name": "Player", "badge": "WING", "callsign": "SHIFT", "accent": "f5a838"}

static func _text(raw: Dictionary, key: String) -> String:
	var value: Variant = raw.get(key, "")
	if not value is String:
		return ""
	var filtered := ""
	for ch in String(value).left(96):
		var u := ch.unicode_at(0)
		if u < 32 or (u >= 127 and u <= 159) or u in [0x00ad, 0x061c, 0xfeff]:
			continue
		if (u >= 0x200b and u <= 0x200f) or (u >= 0x2028 and u <= 0x202e) or (u >= 0x2060 and u <= 0x206f):
			continue
		filtered += ch
	return filtered.strip_edges()

static func sanitize(raw: Dictionary) -> Dictionary:
	var badge := _text(raw, "badge").to_upper()
	var accent := _text(raw, "accent").to_lower()
	var callsign := ""
	for ch in _text(raw, "callsign").to_upper():
		if ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789":
			callsign += ch
			if callsign.length() == 10:
				break
	return {
		"name": Wire.display_name(_text(raw, "name")),
		"badge": badge if badge in BADGES else DEFAULTS.badge,
		"callsign": callsign if callsign.length() >= 2 else DEFAULTS.callsign,
		"accent": accent if accent in ACCENTS else DEFAULTS.accent,
	}

static func _validate(cfg: ConfigFile) -> Error:
	for key in DEFAULTS:
		if not cfg.get_value("card", key, null) is String:
			return ERR_FILE_CORRUPT
	return OK

static func profile() -> Dictionary:
	var cfg := ConfigFile.new()
	if Safe.read(PATH, cfg, _validate) != OK:
		return DEFAULTS.duplicate()
	var raw := {}
	for key in DEFAULTS:
		raw[key] = cfg.get_value("card", key)
	return sanitize(raw)

static func save(data: Dictionary) -> Error:
	var cfg := ConfigFile.new()
	var card := sanitize(data)
	for key in DEFAULTS:
		cfg.set_value("card", key, card[key])
	return Safe.write(PATH, cfg, _validate)
