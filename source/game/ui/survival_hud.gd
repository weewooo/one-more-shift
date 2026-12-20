extends Control
## Separate Zombie overlay. The standard health, abilities, weapons, crosshair
## and the right-hand combat feeds keep their existing positions.
const Wave := preload("res://game/modes/survival_wave.gd")
const UI := preload("res://game/ui/ui_style.gd")
const GOLD := UI.ACCENT
const WHITE := UI.TEXT
const GREEN := UI.VITAL
const RED := Color("ff8269")
const INK := UI.INK
var run: Node
var shop: Node
var offer := {}
var _transaction := ""
var _receipt_item := ""
var _forge_receipt := false
var _transaction_color := GREEN
var _receipt_left := 0.0
var _round_left := 0.0
var _round := 0
var _points := -1
var _delta := 0
var _delta_left := 0.0
var _hurt := 0
var _hurt_left := 0.0
var _perks: Array[String] = []
var _count := -1
var _logical: Vector2
var _scale := 1.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_PAUSABLE
	get_node("/root/Events").player_damaged.connect(_damage)

func _damage(amount: float, _info: Dictionary) -> void:
	_hurt = (_hurt if _hurt_left > 0.6 else 0) + ceili(amount)
	_hurt_left = 0.95

func _purchase(item: String, price: int, success: bool, door: bool) -> void:
	_receipt_item = item
	var label := item.replace("\n", " ").to_upper()
	_transaction_color = GREEN if success else RED
	_forge_receipt = is_instance_valid(shop) and shop.prompt().get("action") == "OVERCLOCK"
	if success and _forge_receipt:
		_transaction = "OVERCLOCKED    /    +%d%% KILL POINTS" % roundi(run._player.weapon_holder.survival_tier() * Wave.TUNE.tier_reward * 100)
	elif success and price == 0:
		_transaction = "CLAIMED    %s" % label
	elif success:
		_transaction = "%s    %s    −%d PTS" % ["OPENED" if door else "BOUGHT", label, price]
	elif price > run.points:
		_transaction = "NEED %d MORE POINTS" % (price - run.points)
	else:
		_transaction = "PURCHASE UNAVAILABLE"
	_receipt_left = 1.0

func _process(dt: float) -> void:
	if not is_instance_valid(run):
		# UiRoot and Hud enter the arena before its run node.
		run = get_parent().get_parent().get_parent().get_node_or_null("ArenaRun")
		if run == null or not run.survival:
			return
	if not is_instance_valid(shop):
		shop = get_tree().get_first_node_in_group(&"survival_shop")
		if shop != null:
			shop.purchase.connect(_purchase)
			var map := preload("res://game/ui/survival_radar.gd").new()
			map.site = shop
			map.player = run._player
			add_child(map)
	# World interactions own aim, range and occlusion. Never infer a target
	# from proximity alone or draw two actions on the same input.
	offer = shop.prompt() if is_instance_valid(shop) else {}
	if offer.is_empty() and run._breach != null:
		offer = run._breach.prompt()
	# The forge immediately quotes the next tier. Keep its confirmation visible
	# during cooldown, but yield to any other target or fresh hold.
	var same_forge: bool = _forge_receipt and offer.get("action") == "OVERCLOCK"
	if not offer.is_empty() and ((not same_forge and offer.get("name", "") != _receipt_item) or float(offer.get("hold", 0)) > 0 or offer.get("action") == "WAIT"):
		_receipt_left = 0.0
	if _round != run.wave and run.state == ArenaRun.State.FIGHT:
		_round = run.wave
		_round_left = 2.0
	if _points < 0:
		_points = run.points
	elif _points != run.points:
		var change: int = run.points - _points
		_delta = change + (_delta if _delta_left > 0.65 and signi(_delta) == signi(change) else 0)
		_points = run.points
		_delta_left = 1.15
	if run.mods != null and _count != run.mods.taken.size():
		_count = run.mods.taken.size()
		_perks.clear()
		var stacks := {}
		for id in run.mods.taken:
			stacks[id] = int(stacks.get(id, 0)) + 1
		for id in stacks:
			var title := str(UpgradePool.get_option(id).get("name", id))
			_perks.append(title + (" ×%d" % stacks[id] if stacks[id] > 1 else ""))
	_receipt_left -= dt
	_round_left -= dt
	_delta_left -= dt
	_hurt_left -= dt
	queue_redraw()

func has_prompt() -> bool:
	return is_instance_valid(run) and (_receipt_left > 0.0 or not offer.is_empty() or run._empty_time > 0.0 or run._notice_left > 0.0)

func _draw() -> void:
	if not is_instance_valid(run) or not run.survival or run.state == ArenaRun.State.OVER or size.y <= 0.0:
		return
	var settings := get_node("/root/GameSettings")
	var preferred := size.y / 960.0 * float(settings.get_value(&"hud_scale"))
	_scale = minf(maxf(0.60, preferred), minf(size.x / 1290.0, size.y / 730.0))
	_logical = size / _scale
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _scale)
	var inset := 48.0 / _scale if settings.get_value(&"fps_counter") else 30.0
	# Bounties normally occupy the same space as the perk rows.
	var bounty: CanvasLayer = get_parent().get_parent().bounty
	var base_k: float = get_parent()._ui_scale()
	bounty.offset.y = maxf(0.0, (inset + 96 + 31 * mini(3, _perks.size())) * _scale - 142.0 * base_k)
	var rest: bool = run.state == ArenaRun.State.TRANSITION
	_ledger(Vector2(38, inset), rest)
	_alerts(rest)
	if _hurt_left > 0.0:
		# Keep the signed damage amount above the existing ability indicators.
		var k: float = get_parent()._ui_scale() / _scale
		var point := Vector2(48 * k, _logical.y - 143 * k)
		UI.hud_text(self, "−%d HP" % _hurt, point, 24, Color(RED, minf(_hurt_left * 4.0, 1.0)))
	if _receipt_left > 0.0:
		_interaction("", _transaction, "", _transaction_color, 0.0)
	elif not offer.is_empty():
		_shop_offer()
	elif run._empty_time > 0:
		var wait := ceili(maxf(run._rescue_left, Wave.TUNE.dry_seconds - run._empty_time))
		_strip("OUT OF AMMO    /    EMERGENCY ROUNDS IN %ds" % wait, _logical.y * 0.64, RED)
	elif run._notice_left > 0 and not run._notice.is_empty():
		_strip(run._notice, _logical.y * 0.64, GREEN)

func _ledger(at: Vector2, rest: bool) -> void:
	var remaining: int = maxi(run._quota - run.kills, 0)
	var ratio := 1.0 - float(remaining) / maxf(run._quota, 1)
	if rest:
		ratio = run._break_left / (Wave.TUNE.intro_seconds if run.wave == 1 else Wave.TUNE.respite_seconds)
	var font := UI.head_font()
	var badge := PackedVector2Array([at, at + Vector2(94, 0), at + Vector2(77, 84), at + Vector2(0, 84)])
	draw_rect(Rect2(at, Vector2(294, 84)), Color(INK, 0.89))
	draw_colored_polygon(badge, GOLD)
	draw_string(font, at + Vector2(1, 23), "ROUND", HORIZONTAL_ALIGNMENT_CENTER, 84, 18, INK)
	var digits := "%02d" % run.wave
	draw_string(font, at + Vector2(1, 69), digits, HORIZONTAL_ALIGNMENT_CENTER, 77, 48 if digits.length() <= 2 else 38, INK)
	var status := "STARTS IN  %02ds" % ceili(run._break_left) if rest else "%02d  %s LEFT" % [remaining, "ZOMBIE" if remaining == 1 else "ZOMBIES"]
	UI.hud_text(self, status, at + Vector2(109, 29), 22, WHITE)
	var wallet := "%d PTS" % run.points
	var pts_size := mini(32, floori(122.0 * 32 / UI.text_width(wallet, 32, font)))
	UI.hud_text(self, wallet, at + Vector2(103, 65), pts_size, GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, font)
	if _delta_left > 0.0:
		UI.hud_text(self, "%+d" % _delta, at + Vector2(191, 64), 21, GREEN if _delta > 0 else RED, HORIZONTAL_ALIGNMENT_RIGHT, 86)
	UI.segments(self, Rect2(at + Vector2(91, 77), Vector2(203, 5)), 12, clampf(ratio, 0, 1), GOLD if rest else GREEN)
	var count := mini(_perks.size(), 3)
	for i in count:
		var pos := at + Vector2(0, 91 + i * 31)
		var text := _perks[_perks.size() - count + i].to_upper() + "   %ds" % ceili(run.boost_left)
		if i == 0 and _perks.size() > count:
			text += "    +%d MORE" % (_perks.size() - count)
		UI.hud_plate(self, Rect2(pos, Vector2(UI.text_width(text, 19) + 43, 29)), 1.0, 0.80, GREEN)
		draw_arc(pos + Vector2(18, 14), 7, 0, TAU, 6, GREEN, 2, true)
		UI.hud_text(self, text, pos + Vector2(32, 21), 19, WHITE)

func _strip(message: String, y: float, tint: Color, compact := false) -> void:
	var font_size := 19 if compact else 24
	var limit := _logical.x * (0.37 if compact else (0.42 if y < 160 else 0.48))
	if UI.text_width(message, font_size) > limit:
		font_size = maxi(17, floori(font_size * limit / UI.text_width(message, font_size)))
	var w := minf(limit, UI.text_width(message, font_size)) + 30
	var height := 34.0 if compact else 46.0
	var pos := Vector2((_logical.x - w) * 0.5, y)
	UI.hud_plate(self, Rect2(pos, Vector2(w, height)), 1, 0.86 if compact else 1.0, tint)
	UI.hud_text(self, message, pos + Vector2(0, height * 0.5 + font_size * 0.35), font_size, tint, HORIZONTAL_ALIGNMENT_CENTER, w)

static func weapon_title(weapon: Resource) -> String:
	var name_text := str(weapon.get("display_name")).to_upper()
	var tier := int(weapon.get_meta(&"kiln_tier", 0))
	var grade := "BASE" if tier == 0 else "TIER %d" % tier
	return "%s   ·   %s" % [name_text, grade]

## Keep input, target and price in a single line. Zero-cost CLAIM is a
## distinct operation from a full weapon reserve at a normal chalk station.
static func prompt_parts(data: Dictionary, points: int) -> Dictionary:
	var cost := maxi(0, int(data.get("cost", 0)))
	var title := str(data.get("name", "")).replace("\n", " ").strip_edges().to_upper()
	var action := str(data.get("action", "OPEN" if data.get("door", false) else "BUY")).to_upper()
	var binding := str(data.get("binding", ""))
	if binding.is_empty():
		binding = Keybinds.prompt(&"weapon_pickup")
	var key := "HOLD [%s]" % binding
	var note := ""
	var tone := GOLD
	var fraction := clampf(float(data.get("hold", 0.0)), 0.0, 1.0)
	match action:
		"WAIT":
			return {"key": "", "target": "SALVAGING…", "note": "", "tone": UI.TEXT_DIM, "hold": 0.0}
		"REPAIR":
			var reward := int(data.get("reward", 0))
			note = "+%d PTS" % reward if reward > 0 else ""
			tone = GREEN
		"OVERCLOCK":
			if data.get("maxed", false):
				return {"key": "", "target": title, "note": "MAX TIER", "tone": GREEN, "hold": 0.0}
			var cooldown := ceili(float(data.get("cooldown", 0.0)))
			if cooldown > 0:
				return {"key": "", "target": "OVERCLOCK FORGE", "note": "READY IN %ds" % cooldown, "tone": UI.TEXT_DIM, "hold": 0.0}
			note = "%d PTS" % cost
			if cost > points:
				key = ""
				fraction = 0.0
		"DRAW":
			var upper := int(data.get("max_cost", cost))
			note = "%d PTS ON CLAIM" % cost if cost > 0 else "FREE"
			if upper > cost:
				note = "%d–%d PTS ON CLAIM" % [cost, upper]
		"CLAIM":
			note = "%d PTS" % cost if cost > 0 else "FREE"
			if data.has("seconds"):
				note += "   %ds" % ceili(maxf(0.0, float(data.seconds)))
		_:
			if cost == 0:
				return {"key": "", "target": title, "note": "", "tone": UI.TEXT_DIM, "hold": 0.0}
			note = "%d PTS" % cost
	if cost > points and action != "REPAIR":
		note += "   NEED %d" % (cost - points)
		tone = RED
	var target := (action + "  " + title).strip_edges()
	return {"key": key, "target": target, "note": note, "tone": tone, "hold": fraction}

func _shop_offer() -> void:
	var parts := prompt_parts(offer, run.points)
	_interaction(parts.key, parts.target, parts.note, parts.tone, parts.hold)

func _interaction(key: String, target: String, note: String, tone: Color, fraction: float) -> void:
	var limit := minf(610.0, _logical.x * 0.42)
	var width := UI.text_width(key + target + note, 21)
	var fs := clampi(floori(21.0 * (limit - 48.0) / maxf(width, 1.0)), 17, 21)
	var key_w := UI.text_width(key, fs) + 12 if not key.is_empty() else 0.0
	var note_w := UI.text_width(note, fs) + 12 if not note.is_empty() else 0.0
	var target_w := minf(UI.text_width(target, fs), maxf(32.0, limit - 24 - key_w - note_w))
	var w := target_w + key_w + note_w + 24
	var at := Vector2((_logical.x - w) * 0.5, _logical.y * 0.585)
	draw_rect(Rect2(at, Vector2(w, 36)), Color(INK, 0.79))
	var pos := at + Vector2(12, 18 + fs * 0.35)
	if not key.is_empty():
		UI.hud_text(self, key, pos, fs, WHITE)
		pos.x += key_w
	UI.hud_text(self, target, pos, fs, tone if key.is_empty() else WHITE, HORIZONTAL_ALIGNMENT_LEFT, target_w)
	if not note.is_empty():
		UI.hud_text(self, note, pos + Vector2(target_w + 12, 0), fs, tone)
	if not key.is_empty():
		draw_rect(Rect2(at + Vector2(0, 34), Vector2(w, 2)), Color(tone, 0.4))
		if fraction > 0.0:
			draw_rect(Rect2(at + Vector2(0, 33), Vector2(w * fraction, 3)), tone)

func _alerts(rest: bool) -> void:
	var middle := _logical.x * 0.5
	if is_instance_valid(run._boss) and not run._boss_dead:
		var hp: Damageable = run._boss.damageable
		var at := Vector2(middle - 216, 32)
		UI.hud_plate(self, Rect2(at, Vector2(432, 56)), 1, 0.92, RED)
		UI.hud_text(self, "BLOOM TYRANT", at + Vector2(14, 30), 25, WHITE)
		UI.hud_text(self, "%d / %d HP" % [ceili(hp.health), ceili(hp.max_health)], at + Vector2(0, 30), 21, RED, HORIZONTAL_ALIGNMENT_RIGHT, 416)
		UI.segments(self, Rect2(at + Vector2(14, 40), Vector2(402, 7)), 20, hp.health / maxf(hp.max_health, 1), RED)
	if is_instance_valid(run._shock) and run._shock.warning:
		_strip("SHOCKWAVE    /    [%s] JUMP OR TAKE COVER" % Keybinds.prompt(&"jump"), 108, RED)
	elif rest and offer.is_empty() and _receipt_left <= 0.0:
		if run.wave == 1:
			_strip("OPEN FOUNDRY FOR THE FORGE   ·   SECURITY FOR THE WEAPON BOX", 42, WHITE, true)
		elif run._break_left > Wave.TUNE.respite_seconds - 2.0:
			_strip("ROUND %02d CLEAR    ·    RESTOCK" % (run.wave - 1), 42, WHITE, true)
	elif _round_left > 0.0 and Wave.elite_wave(run.wave) and not is_instance_valid(run._boss):
		_strip("ELITE INBOUND", 42, GOLD, true)
