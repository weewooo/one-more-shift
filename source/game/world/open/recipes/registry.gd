extends RefCounted
## Registry of all open-world recipes: one preload per recipe file. Order matters for determinism: append new recipes at the
## end of their district block and never reorder shipped ones (a reorder changes every Daily seed).

const RECIPES: Array = [
	# city
	preload("res://game/world/open/recipes/city_walkup.gd"),
	preload("res://game/world/open/recipes/city_plaza.gd"),
	preload("res://game/world/open/recipes/city_garage.gd"),
	# industry
	preload("res://game/world/open/recipes/ind_warehouse.gd"),
	preload("res://game/world/open/recipes/ind_yard.gd"),
	preload("res://game/world/open/recipes/ind_tanks.gd"),
	# harbor
	preload("res://game/world/open/recipes/harbor_stacks.gd"),
	preload("res://game/world/open/recipes/harbor_shed.gd"),
	# forest
	preload("res://game/world/open/recipes/forest_cabin.gd"),
	preload("res://game/world/open/recipes/forest_camp.gd"),
	preload("res://game/world/open/recipes/forest_tower.gd"),
	# quarry
	preload("res://game/world/open/recipes/quarry_plant.gd"),
	preload("res://game/world/open/recipes/quarry_camp.gd"),
]

static var _ids := {}

static func id_of(recipe: GDScript) -> StringName:
	var id = _ids.get(recipe)
	if id == null:
		id = StringName(recipe.resource_path.get_file().get_basename())
		_ids[recipe] = id
	return id

## Fills the id cache on the main thread (worker builds only read it afterwards).
static func warm() -> void:
	for r: GDScript in RECIPES:
		id_of(r)

## [[recipe, weight], ...] of everything that fits the lot, registry order.
static func candidates(lot: Dictionary) -> Array:
	var out: Array = []
	var size: Vector2 = lot.rect.size
	for r: GDScript in RECIPES:
		var w: float = r.fits(lot.area, lot.role, size)
		if w > 0.0:
			out.append([r, w])
	return out

static func _roll(cands: Array, seed_: int, skip: Dictionary) -> GDScript:
	var total := 0.0
	for c: Array in cands:
		if not skip.has(c[0]):
			total += float(c[1])
	if total <= 0.0:
		return null
	var roll := float(hash([seed_, 9173]) % 100000) / 100000.0 * total
	for c: Array in cands:
		if skip.has(c[0]):
			continue
		roll -= float(c[1])
		if roll < 0.0:
			return c[0]
	return cands[-1][0]

## First real lot of a sector (the mast site is built by the core).
static func main_lot(lots: Array) -> Dictionary:
	for lot: Dictionary in lots:
		if lot.role != &"mast":
			return lot
	return {}

## Recipe for a lot. `taken` = recipes already used in this sector (avoided while another one fits). The main lot of a
## sector also avoids the main recipe of its four neighbours: sectors with even cx + cz keep their seeded pick, odd
## sectors step aside, so the rule needs no build order.
static func pick(plan: WorldPlan, cx: int, cz: int, lot: Dictionary, taken: Dictionary) -> GDScript:
	var cands := candidates(lot)
	if cands.is_empty():
		return null
	var skip := taken.duplicate()
	if posmod(cx + cz, 2) == 1 and lot.id == main_lot(plan.lots(cx, cz)).get("id", -1):
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var other := main_lot(plan.lots(cx + d.x, cz + d.y))
			if not other.is_empty():
				var theirs := _roll(candidates(other), other.seed, {})
				if theirs != null:
					skip[theirs] = true
	var choice := _roll(cands, lot.seed, skip)
	if choice == null:
		choice = _roll(cands, lot.seed, taken)
	return choice if choice != null else _roll(cands, lot.seed, {})
