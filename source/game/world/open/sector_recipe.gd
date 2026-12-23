class_name SectorRecipe
extends RefCounted
## Content base class of the open world (docs/OPEN_WORLD.md). One file per recipe in recipes/, registered in recipes/registry.gd.
## A recipe fills ONE lot of a sector: buildings, yards, cover, hazards, enemy posts. It never leaves lot.rect, never uses
## global randomness (only c.rng, seeded from lot.seed) and builds the same thing for the same lot every time.
## How to write one: recipes/README.md.

## Weight of this recipe for a lot (0 = does not fit). area: town, freight, depot, port, sawmill, wilds, quarry (WorldPlan.AREAS).
## role = zone of the area: landmark (the core lot of the area, next to its relay mast), dense (inner ring), open (outer ring).
## size: lot size in metres (x, z), 10 to 76.
static func fits(_area: StringName, _role: StringName, _size: Vector2) -> float:
	return 0.0

## Builds the lot on the canvas. lot = {rect: Rect2 (sector-local x, z), y, front: Vector3, district, role, seed, id, flat, road}.
static func build(_c: SectorCanvas, _lot: Dictionary) -> void:
	pass

## Optional. Silhouette for the far field (no collision, seen beyond ~200 m): [[centre: Vector3, size: Vector3, tint: Color], ...]
## in sector-local coordinates. Return the big volumes of build() so a building does not change shape when its sector streams in.
## Empty = nothing visible from afar (plazas, yards).
static func far(_lot: Dictionary) -> Array:
	return []
