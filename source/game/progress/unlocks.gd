extends RefCounted
## What the loadout screen asks about locked guns and skins. This base has no account: everything is free.
## Ids are those of the catalogue: "weapon/dmr", "skin/night_tiger".

## False = no account, the screen shows neither prices nor a balance.
func active() -> bool:
	return false

func balance() -> int:
	return 0

func owned(_id: String) -> bool:
	return true

## {price, task, current, goal, why}: price in account points, the challenge that unlocks it for nothing with its progress,
## and the reason why it cannot be bought right now ("" = it can).
func offer(_id: String) -> Dictionary:
	return {"price": 0, "task": "", "current": 0, "goal": 0, "why": ""}

## Pays and unlocks. "" = done, otherwise the reason for the player.
func buy(_id: String) -> String:
	return "Not available yet"

## Unlocked since the player last looked at it.
func fresh(_id: String) -> bool:
	return false

func mark_seen(_id: String) -> void:
	pass
