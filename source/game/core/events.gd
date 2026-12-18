extends Node
## Global signal bus (autoload "Events"). Emitters call the signal; listeners connect. No state here.

signal shot_fired(weapon: Resource)
signal hit(target: Node, info: Dictionary)
signal killed(target: Node, info: Dictionary)
signal player_damaged(amount: float, info: Dictionary)
signal ammo_changed(mag: int, reserve: int)
signal weapon_changed(weapon: Resource)
signal loadout_changed(active: Resource, other: Resource)   ## emitted with weapon_changed: exact active + inactive slot defs
signal health_changed(current: float, maximum: float)
signal player_died()
signal player_landed(speed: float, surface: StringName)   ## fall speed (m/s) and floor surface (collider meta "surface", default concrete); fx dust
signal skillshot(award: Dictionary)   ## id, name, points (after anti-farm decay), ammo (rounds gained), total
signal player_suppressed(amount: float)   ## 0..1: enemy bullets passed close to the player (enemy side emits; fx/camera/audio listen)
signal noise_made(point: Vector3, loudness: float)   ## world noise (glass breaking, crashes); enemies investigate within `loudness` metres
signal grenade_thrown()
signal grenade_cooldown(remaining: float, total: float)
signal mode_upgrade_offer(options: Array)   ## arena roguelike: Array of {id, name, desc}; UI shows a pick and calls back via mode_upgrade_picked
signal mode_upgrade_picked(id: StringName)
signal encounter_tier_changed(hall: int, tier: int)   ## Endless: player entered a new hall (1-based); tier 0 easy (1-3), 1 mixed (4-8), 2 dense (9+)
signal encounter_bounty_killed(hall: int, points: int, target: Node)   ## Endless hot hall: its marked target died (bonus points for the push/score worker)
signal push_multiplier_changed(mult: float, decay01: float)   ## Endless Push: multiplier value + hold ring 0..1 (~15 Hz while > x1)
signal push_score_changed(score: int, gained: int, mult: float)   ## Endless Push: run score after an award (gained = points x mult)
signal push_hall_reached(n: int, score: int)   ## Endless Push: new furthest hall (multiplier bonus applied)
signal push_run_end(stats: Dictionary)   ## Endless Push death: score, best, halls, max_mult, best_chain, daily, daily_rank, all_rank, new_best
