class_name UnlockShop
extends "res://game/progress/unlocks.gd"
## The real account behind the questions of the loadout screen (base class), for guns and skins. Contract: docs/UNLOCKS.md.
## Give one to the screen: `panel.unlocks = UnlockShop.new()`. It keeps the answers until the account changes.
## The money is called wages, so that nobody mixes it up with the points inside a Zombie match.

signal changed                     ## bought, paid, challenge done, looked at. Read everything again

const NAME := "WAGES"
var path := UnlockAccount.PATH
var _view := {}

func _init(account := UnlockAccount.PATH) -> void:
	path = account
	UnlockAccount.bus.changed.connect(refresh)

## Forget the answers, for example when the screen opens.
func refresh() -> void:
	_view = {}
	changed.emit()

func view() -> Dictionary:
	if _view.is_empty():
		_view = UnlockAccount.state(path)
	return _view

func active() -> bool:
	return true

func balance() -> int:
	return view().balance

func owned(id: String) -> bool:
	return UnlockAccount.owns(id, view())

func offer(id: String) -> Dictionary:
	var entry := UnlockCatalog.item(id)
	return {"price": int(entry.get("price", 0)), "task": str(entry.get("task", "")), "current": int(view().counts.get(id, 0)),
		"goal": int(entry.get("goal", 0)), "why": UnlockAccount.blocked(id, view())}

func buy(id: String) -> String:
	return UnlockAccount.buy(id, path)

func fresh(id: String) -> bool:
	return view().fresh.has(id)

func mark_seen(id: String) -> void:
	if fresh(id):
		UnlockAccount.mark_seen(id, path)

## A damaged or unreadable save says so here, "" = all fine. clear_notice() after it was shown.
func notice() -> String:
	return view().notice

func clear_notice() -> void:
	UnlockAccount.clear_notice(path)

## What the player works towards: offer() plus id, title and missing wages of the cheapest locked gun, then of the skins.
## {} = everything is unlocked.
func next() -> Dictionary:
	for entry: Dictionary in UnlockCatalog.items():
		if not owned(entry.id):
			var out := offer(entry.id)
			out.merge({"id": entry.id, "title": entry.title, "missing": maxi(0, int(entry.price) - balance())})
			return out
	return {}

## The guns a run starts with: a locked one is replaced by the free gun closest to it. A choice can only be locked when a
## save was edited or its account got lost. Without an account file nothing is locked (the title creates it).
static func playable(slots: Array[StringName], account := UnlockAccount.PATH) -> Array[StringName]:
	if not FileAccess.file_exists(account):
		return slots
	var state := UnlockAccount.state(account)
	var out: Array[StringName] = []
	for id in slots:
		var entry := UnlockCatalog.item("weapon/" + String(id))
		if not UnlockAccount.owns("weapon/" + String(id), state):
			id = StringName(str(entry.instead))
			if id in slots or id in out:
				id = Loadout.DEFAULT_SLOTS.filter(func(gun: StringName) -> bool: return gun not in slots and gun not in out)[0]
		out.append(id)
	return out

static func amount(value: int) -> String:
	var text := str(value)
	for at in range(text.length() - 3, 0, -3):
		text = text.insert(at, " ")
	return text

## The sign of the wages: a punched time card. Fits into `at`, one flat colour, holes show what is behind.
static func draw_icon(c: CanvasItem, at: Rect2, color: Color) -> void:
	var w := minf(at.size.x, at.size.y * 0.74)
	var h := w / 0.74
	var o := at.position + (at.size - Vector2(w, h)) * 0.5
	var bar := func(x: float, y: float, bw: float, bh: float) -> void: c.draw_rect(Rect2(o + Vector2(x * w, y * h), Vector2(bw * w, bh * h)), color)
	c.draw_colored_polygon(PackedVector2Array([o, o + Vector2(w * 0.7, 0), o + Vector2(w, h * 0.22), o + Vector2(w, h * 0.3), o + Vector2(0, h * 0.3)]), color)
	for row in 3:                    # three rows of punches: solid card with two gaps each, one hole wanders
		var y := 0.3 + row * 0.2
		bar.call(0.0, y, 0.16, 0.2)
		bar.call(0.84, y, 0.16, 0.2)
		bar.call(0.42, y, 0.16, 0.2)
		bar.call(0.0, y + 0.13, 1.0, 0.07)
		bar.call([0.16, 0.58, 0.16][row], y, 0.26, 0.2)
	bar.call(0.0, 0.9, 1.0, 0.1)
