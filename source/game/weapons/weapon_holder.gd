class_name WeaponHolder
extends Node3D
## Current weapon owner: input -> WeaponState, hitscan, recoil/flash feedback.
## Interrupt rules: reload continues while moving/ADS/sprinting; a weapon swap or a fire press (with a round available) cancels it and keeps the rounds already loaded.

const Attachments := preload("res://game/weapons/attachment_catalog.gd")
const Progress := preload("res://game/progress/attachment_progress.gd")
const Volley := preload("res://game/weapons/pellet_volley.gd")
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const KilnHits := preload("res://game/combat/kiln_hits.gd")
const WeaponDrop := preload("res://game/combat/weapon_drop.gd")
const DIFFICULTY := preload("res://game/settings/difficulty.gd")
const ScarceAmmo := preload("res://game/combat/scarce_ammo.gd")
const ENDLESS := 9999   ## reserve published for the sidearm that never runs out
const IMPACT_MAX := 48
const TRACER_AIR := 80.0   ## m a tracer flies when the shot meets nothing
const FIRE_BUFFER := 0.3   ## s a trigger press is remembered while on cooldown/reloading
const RELOAD_WAIT := 0.6   ## s a reload press waits for a running burst, a buffered shot or the grenade hand
const BURST_RESET := 0.25  ## s after the last shot (beyond fire_interval) until the consecutive-shot counter resets
const HIP_HOLD := 1.15      ## fire intervals after a shot at the hip in which the view stays up (WeaponFeel.hip_recovery)
const SPRINT_RESUME := 0.35  ## s after the last shot until the sprint pose may come back

@export var defs: Array[WeaponDef] = []
@export var player: CharacterBody3D
@export var rig: CameraRig

var states: Array[WeaponState] = []
var current := 0
var _pickup: WeaponDrop
var view: RevolverView          ## viewmodel of the current slot
var views: Array[RevolverView] = []
var last_shot := {}              ## diagnostics/tests: origin, dir (first pellet), hit (ray result), def
var _fire_buffer := 0.0
var _fire_next := 0.0          ## second press while the first still waits (fast double taps)
var _press_in_reload := false  ## trigger pulled on an empty gun: if it is still down, the shot follows the reload
var _raise := 0.0              ## s until the gun drawn last is up and fires
var _reload_ask := 0.0
var shots_fired := 0          ## diagnostics/tests
var dry_fires := 0
var burst := 0                 ## consecutive shots in the current burst (recoil pattern index)
var bloom := 0.0               ## current spread bloom, degrees
var last_spread := 0.0         ## diagnostics: total spread (deg) of the last shot
var _since_shot := 99.0
var _dry_latched := false      ## clicked empty: the same held trigger neither clicks again nor fires the next gun
var _mag_was_empty := false
var _rl_times: Array[float] = []   ## reload sound schedule (seconds into the reload)
var _rl_names: Array[StringName] = []
var _reward_carry: Array[float] = []   ## fractional ammo owed per weapon (skillshot reward)
var _impacts: Array[MeshInstance3D] = []
var _impact_mesh: CylinderMesh
var _impact_mat: StandardMaterial3D
var _survival := false
var _misses := []            ## [point, normal] on world geometry of the last shot
var _scarce := false           ## Push and Roaming: guns are the ammunition (game/combat/scarce_ammo.gd)
var swap_hold := 0.0           ## s the pickup key has been held on the current offer
var _swap_lock := false        ## one hold is one swap
var _swap_slot := -1           ## slot the requested gun goes into
var last_take := {}            ## {id, rounds, at (ms)} of the last rounds collected by walking (HUD)

const GrenadeAbility := preload("res://game/player/grenade_ability.gd")
var _grenade: GrenadeAbility

func _bind_grenade() -> void:
	_grenade = player.get_node_or_null("Grenade") as GrenadeAbility
	if _grenade != null:
		_grenade.thrown.connect(_prepare_throw)
		# Resolve the grenade command before weapon edges in the same scripted frame.
		process_physics_priority = maxi(process_physics_priority, _grenade.process_physics_priority + 1)

func _throw_locked() -> bool:
	return is_instance_valid(_grenade) and _grenade.throw_phase >= 0.0

func _prepare_throw() -> void:
	var s := state()
	_drop_presses()
	_dry_latched = false
	s.interrupt_burst()
	_rl_times.clear()
	_rl_names.clear()
	if rig != null:
		rig.set_ads(false, 1.0)
	if s.reloading:
		s.cancel_reload()
		_mag_was_empty = s.mag == 0
		_publish_ammo()

func _ready() -> void:
	# Player creates its ability in its own _ready, after the holder.
	if player != null:
		if player.is_node_ready():
			_bind_grenade()
		else:
			player.ready.connect(_bind_grenade, CONNECT_ONE_SHOT)
	Events.player_died.connect(func() -> void:
		state().interrupt_burst()
		_drop_presses()
		_rl_times.clear()
		_rl_names.clear())
	# Fit once at spawn. Holstering or changing a bench preset cannot stack bonuses.
	_survival = bool(get_tree().get_meta(&"oms_survival", false))
	if _survival:
		# Wall purchases are run-local. Never read or overwrite a bench profile.
		defs = [Kiln.stock(&"pistol")]
	_scarce = not _survival and ScarceAmmo.active(get_tree())
	var selected := defs.is_empty()
	var source := Loadout.defs() if selected else defs
	if selected and source.size() < 2:
		source = [load("res://game/data/weapons/revolver.tres"), load("res://game/data/weapons/pump.tres")]
	var daily := not DailySeed.active(get_tree()).is_empty()
	defs = []
	for template in source:
		var ids: Array[String] = []
		if not daily:
			ids = Progress.equipped(template.id) if selected else Attachments.ids_of(template)
		var d := Attachments.apply(template, ids)
		defs.append(d)
		if _scarce:
			ScarceAmmo.limit(d)
		states.append(WeaponState.new(d, ScarceAmmo.start_reserve(d, ScarceAmmo.paired(get_tree())) if _scarce else -1))
		_reward_carry.append(0.0)
		views.append(_make_view(d, states.size() == 1))
	if _scarce and ScarceAmmo.has_sidearm(get_tree()):
		_add_sidearm()
	view = views[0]
	var loco := player.get_node_or_null("Locomotion") if player != null else null
	if loco != null:
		loco.landed.connect(_on_landed)
		loco.roll_started.connect(_on_roll_started)
	_impact_mesh = CylinderMesh.new()
	_impact_mesh.top_radius = 0.035
	_impact_mesh.bottom_radius = 0.035
	_impact_mesh.height = 0.004
	_impact_mat = StandardMaterial3D.new()
	_impact_mat.albedo_color = Color(0.05, 0.05, 0.05)
	_publish_ammo()
	_announce()
	_announce.call_deferred()   # HUD built after us still gets the starting weapon

## Third slot in Roaming and on own routes, never in Push. A loadout that already holds the pistol keeps its two slots.
func _add_sidearm() -> void:
	for s in states:
		if s.def.id == ScarceAmmo.SIDEARM:
			s.endless = true
			return
	var d := (load(Loadout.def_path(ScarceAmmo.SIDEARM)) as WeaponDef).duplicate() as WeaponDef
	var s := WeaponState.new(d)
	s.endless = true
	defs.append(d)
	states.append(s)
	_reward_carry.append(0.0)
	views.append(_make_view(d, false))

func _make_view(d: WeaponDef, shown: bool) -> RevolverView:
	var v := RevolverView.new()
	v.weapon = d
	v.style = d.view_style
	v.model_id = d.id
	v.kiln_tier = Kiln.tier(d) if _survival else 0
	v.fire_interval = d.fire_interval
	v.kick_scale = d.view_kick
	v.snap.feel = d.feel
	v.optic = d.optic
	v.skin = Loadout.skin_of(d.id)
	v.attachment_ids = Attachments.ids_of(d)
	v.reload_time = d.reload_time
	v.visible = shown
	add_child(v)
	return v

## Resolve the equipped slot synchronously. A later swap cannot redirect a refill.
func _on_roll_started() -> void:
	if _throw_locked():
		return
	var s := state()
	s.set_mods(_mods(get_tree()))
	var moved := s.roll_reload()
	_rl_times.clear()
	_rl_names.clear()
	_mag_was_empty = s.mag == 0
	if moved > 0:
		_dry_latched = false
		_play_snd("equip", s.def, 0.02, -5.0)
		_publish_ammo()

func _on_landed(speed: float) -> void:
	var t := (player as Player).locomotion.tuning
	var s := pow(clampf((speed - t.landing_min_speed) / (t.landing_full_speed - t.landing_min_speed), 0.0, 1.0), t.landing_curve)
	for v in views:
		v.land(s * t.landing_hand_dip)

func _announce() -> void:
	_bus().weapon_changed.emit(defs[current])
	_bus().loadout_changed.emit(defs[current], _other_def())

## The other gun beside the ammo counter. The sidearm is always there, so it never takes that place.
func _other_def() -> WeaponDef:
	if defs.size() == 2:
		return defs[1 - current]
	return defs[1 if current == 0 else 0] if defs.size() == 3 else null

func state() -> WeaponState:
	return states[current]

## Push: two guns, no pistol that never runs out.
func two_guns_only() -> bool:
	return _scarce and ScarceAmmo.sidearm_slot(states) < 0

func all_dry() -> bool:
	return two_guns_only() and states.all(ScarceAmmo.dry)

func current_def() -> WeaponDef:
	return defs[current]

## True while ADS is fully in with a scope optic (view/HUD hides the gun and shows the scope overlay).
func scoped() -> bool:
	return rig != null and rig.ads and defs[current].is_scoped() and rig.camera.fov <= \
			float(GameSettings.get_value(&"fov")) * defs[current].scope_fov_scale * 1.25

func _play_snd(suffix: String, def: WeaponDef, pitch := 0.04, db := 0.0) -> void:
	var b := StringName("%s_%s" % [def.sound, suffix])
	var fb := StringName("revolver_" + ("dry_fire" if suffix == "dry" else suffix))
	Sfx.play_or(b, fb, pitch, db)


func _unhandled_input(event: InputEvent) -> void:
	if not ToggleState.input_live() or not _handles_events():
		return
	if event.is_action_pressed("fire"):
		_press_fire()   # shoot at input time: the ray uses the camera exactly as the crosshair shows it right now
	elif event.is_action_pressed("weapon_next"):
		_swap((current + 1) % states.size())
	elif event.is_action_pressed("weapon_prev"):
		_swap((current - 1 + states.size()) % states.size())
	elif event.is_action_pressed("reload"):
		_ask_reload()
	elif event.is_action_pressed("weapon_1"):
		_swap(0)
	elif event.is_action_pressed("weapon_2"):
		_swap(1)
	elif event.is_action_pressed("weapon_3"):
		_swap(2)

## Every press counts: one may wait for the gun, a second one behind it.
func _press_fire() -> void:
	var s := state()
	_press_in_reload = s.reloading and s.mag == 0
	if _fire_buffer > 0.0 and not s.def.auto:
		_fire_next = FIRE_BUFFER
	else:
		_fire_buffer = FIRE_BUFFER
	_try_fire()

## A reload pressed too early starts as soon as the running burst and the shots already asked for are out.
func _ask_reload() -> void:
	var s := state()
	if s.reloading:
		return
	var shots_first := s.mag > 0 and (s.burst_left > 0 or _fire_buffer > 0.0)
	if shots_first or not _start_reload():
		_reload_ask = RELOAD_WAIT

func _drop_presses() -> void:
	_fire_buffer = 0.0
	_fire_next = 0.0
	_press_in_reload = false

func _swap(i: int) -> void:
	if i == current or i < 0 or i >= states.size():
		return
	state().cancel_reload()
	state().interrupt_burst()
	_select(i)

func _select(i: int) -> void:
	_rl_times.clear()
	_rl_names.clear()
	current = i
	view.visible = false
	view = views[i]
	view.visible = true
	view.start_draw()
	_drop_presses()
	_reload_ask = 0.0
	_raise = defs[i].feel.ready_time
	_dry_latched = false
	burst = 0
	bloom = 0.0
	_play_snd("equip", state().def, 0.02)
	_publish_ammo()
	_announce()

## Arena modifiers (neutral outside the arena); the script is loaded by path so this file compiles without the class cache.
const RUN_MODS := preload("res://game/modes/run_modifiers.gd")
func _mods(tree: SceneTree) -> RefCounted:
	return RUN_MODS.of(tree)

func _damage_mult(zone: int) -> float:
	var m = _mods(get_tree())
	return m.damage_mult * (m.headshot_mult if zone == WeaponDef.Zone.HEAD else 1.0)

func _publish_ammo() -> void:
	if view != null and view.anim is RevolverView.PistolAnim:
		(view.anim as RevolverView.PistolAnim).slide_locked = state().mag == 0
	_bus().ammo_changed.emit(state().mag, ENDLESS if state().endless else state().reserve)

func pickup_candidate() -> WeaponDef:
	return _pickup.weapon if is_instance_valid(_pickup) and not _pickup.is_queued_for_deletion() else null

## Rounds inside the offered gun, -1 where drops always hold one full magazine.
func pickup_rounds() -> int:
	return _pickup.rounds if _scarce and pickup_candidate() != null else -1

func survival_tier(slot: int = -1) -> int:
	var index := current if slot == -1 else slot
	return Kiln.tier(defs[index]) if _survival and index >= 0 and index < defs.size() else 0

func survival_upgrade_quote() -> Dictionary:
	if not _survival or _throw_locked() or current < 0 or current >= states.size():
		return {}
	return Kiln.quote(current_def(), current)

## The station owns payment. A stale offer cannot upgrade a swapped weapon.
func survival_upgrade(expected: Dictionary = {}) -> bool:
	var offer := survival_upgrade_quote()
	if offer.is_empty():
		return false
	if not expected.is_empty() and (expected.get("slot") != current or expected.get("gun") != current_def() or expected.get("tier") != offer.tier):
		return false
	var upgraded := Kiln.upgrade(current_def())
	var s := state()
	s.set_mods(_mods(get_tree()))
	if not Kiln.install(s, upgraded):
		return false
	var replacement := _make_view(upgraded, false)
	view.queue_free()
	defs[current] = upgraded
	views[current] = replacement
	_mag_was_empty = false
	_select(current)
	return true

## The vendor handles refills of owned guns. A new purchase equips immediately.
func survival_buy(gun: WeaponDef) -> void:
	if not _survival or gun == null:
		return
	for owned in defs:
		if owned.id == gun.id:
			return
	# A replacement starts at stock even if the vendor was handed a modified
	# resource. No saved optic, mastery attachment or previous tier transfers.
	var d := Kiln.stock(gun.id)
	if d == null:
		return
	var fresh := WeaponState.new(d)
	fresh.set_mods(_mods(get_tree()))
	fresh.mag = fresh.mag_cap()
	var replacement := _make_view(d, false)
	if defs.size() == 1:
		defs.append(d)
		states.append(fresh)
		views.append(replacement)
		_reward_carry.append(0.0)
		_swap(1)
	else:
		view.queue_free()
		defs[current] = d
		states[current] = fresh
		views[current] = replacement
		_reward_carry[current] = 0.0
		_select(current)

## The cache replenishes reserves only. In-progress reloads keep their original
## insert plan, while a live burst keeps its rounds, cooldown and cadence.
func grant_max_ammo() -> void:
	for slot in states:
		slot.reserve = slot.def.reserve_max
	_publish_ammo()

func _check_pickup(dt: float) -> void:
	var before := _pickup
	_pickup = null
	if not InputSource.cmd_of(player).live or (defs.size() != 2 and not _scarce):
		return
	var best := -1.0
	for node in get_tree().get_nodes_in_group(WeaponDrop.GROUP):
		var drop := node as WeaponDrop
		if drop == null or drop.weapon == null:
			continue
		if _scarce and ScarceAmmo.carries(states, drop.weapon.id):
			_collect(drop)
			continue
		if drop.weapon.id == defs[0].id or drop.weapon.id == defs[1].id:
			continue
		if drop.weapon.id in Kiln.SPECIAL or Kiln.tier(drop.weapon) > 0:
			continue
		var score := drop.alignment(rig.camera)
		if score > best:
			best = score
			_pickup = drop
	if _scarce:
		_hold_swap(dt, is_instance_valid(before) and before == _pickup)
		return
	if _pickup == null or not InputSource.cmd_of(player).pressed(InputCmd.B.PICKUP):
		return
	# One loaded magazine only. Loose ammunition is still collected separately.
	# Keep the dropped weapon's own parts, never the player's saved selection.
	var d := _pickup.weapon
	if not DailySeed.active(get_tree()).is_empty():
		d = Attachments.apply(d, [])
	var replacement := _make_view(d, false)
	_pickup.take()
	_pickup = null
	view.queue_free()
	defs[current] = d
	states[current] = WeaponState.new(d, 0)
	views[current] = replacement
	_reward_carry[current] = 0.0
	_select(current)

## Walking over a gun of a carried type empties it into the reserve.
func _collect(drop: WeaponDrop) -> void:
	if drop.rounds <= 0 or drop.display:
		return
	var off := drop.to_global(drop.center) - player.global_position
	if absf(off.y) > 1.9 or Vector2(off.x, off.z).length_squared() > ScarceAmmo.TAKE_RADIUS * ScarceAmmo.TAKE_RADIUS:
		return
	for s in states:
		if s.def.id == drop.weapon.id:
			var room := ScarceAmmo.room_for(s)
			if room > 0 and drop.may_ask():
				NetShare.ask(drop, &"claim_rounds", [room])
			return

## The host gave us rounds out of a gun on the floor.
func accept_rounds(id: StringName, rounds: int) -> void:
	var n := ScarceAmmo.take(states, id, rounds)
	if n <= 0:
		return
	var now := Time.get_ticks_msec()
	last_take = {"id": id, "rounds": n + (int(last_take.rounds) if last_take.get("id") == id and now - int(last_take.at) < 900 else 0), "at": now}
	preload("res://game/fx/juice.gd").took_ammo()
	_publish_ammo()

func _hold_swap(dt: float, same: bool) -> void:
	var held := InputSource.cmd_of(player).held(InputCmd.B.PICKUP)
	if not held:
		_swap_lock = false
	if not held or _swap_lock or _pickup == null or not same or _throw_locked():
		swap_hold = 0.0
		return
	swap_hold += dt
	if swap_hold < ScarceAmmo.SWAP_HOLD:
		return
	swap_hold = 0.0
	_swap_lock = true
	swap_for(_pickup)

## Asks for the offered gun. The host answers with accept_gun() and lays our old one on the floor with all it still holds.
func swap_for(drop: WeaponDrop) -> void:
	_swap_slot = ScarceAmmo.swap_slot(states, current)
	if _swap_slot < 0 or drop == null or drop.weapon == null or not drop.may_ask():
		return
	state().cancel_reload()
	state().interrupt_burst()
	var old := states[_swap_slot]
	var aim := -rig.camera.global_basis.z
	NetShare.ask(drop, &"claim_gun", [WeaponDrop.note(old.def, old.mag + old.reserve,
			rig.camera.global_position + aim * 0.5 + Vector3.DOWN * 0.35, Vector3(aim.x, 0.0, aim.z).normalized() * 1.6 + Vector3.UP * 1.2)])

## The gun is ours, with the rounds that were inside.
func accept_gun(gun: WeaponDef, rounds: int) -> void:
	var slot := _swap_slot if _swap_slot >= 0 and _swap_slot < states.size() else ScarceAmmo.swap_slot(states, current)
	var d := ScarceAmmo.limit(gun if DailySeed.active(get_tree()).is_empty() else Attachments.apply(gun, []))
	var fresh := WeaponState.new(d, 0)
	fresh.mag = mini(rounds, fresh.mag_cap())
	fresh.reserve = mini(rounds - fresh.mag, d.reserve_max)
	_pickup = null
	views[slot].queue_free()
	defs[slot] = d
	states[slot] = fresh
	views[slot] = _make_view(d, false)
	_reward_carry[slot] = 0.0
	_select(slot)

## Relay masts and similar: a share of the cap for every gun. Returns true if anything was added.
func refill_reserve(fraction: float) -> bool:
	var added := 0
	for s in states:
		added += ScarceAmmo.take(states, s.def.id, ceili(s.def.reserve_max * fraction))
	if added > 0:
		_publish_ammo()
	return added > 0

func _physics_process(dt: float) -> void:
	_apply_cmd_edges()
	_check_pickup(dt)
	var s := state()
	var mods := _mods(get_tree())
	for st in states:
		st.set_mods(mods)
		if st != s:
			st.tick(dt)
	var was_reloading := s.reloading
	# Automatic intervals seldom divide a physics frame. Carry only the fraction that
	# elapsed while the trigger stayed down. Never backdate a new press or a reload.
	var carry := 0.0
	if (s.def.auto or s.burst_left > 0) and not was_reloading and s.cooldown > 0.0 and _fire_buffer <= 0.0:
		carry = maxf(0.0, dt - s.cooldown)
	_raise = maxf(0.0, _raise - dt)
	if s.tick(dt):
		_rl_times.clear()
		_rl_names.clear()
		view.on_ready(clampf(s.def.feel.ready_time / 0.4, 0.0, 1.0))
		_play_snd("ready", s.def, 0.02)
		if _press_in_reload and not s.def.auto and InputSource.cmd_of(player).held(InputCmd.B.FIRE):
			_fire_buffer = FIRE_BUFFER
		_press_in_reload = false
		_publish_ammo()
	elif was_reloading:
		_play_reload_sounds(s)
	_since_shot += dt
	bloom = maxf(0.0, bloom - s.def.bloom_recovery * dt)
	if _since_shot > s.def.fire_interval + BURST_RESET:
		burst = 0
	var before := shots_fired
	_hold_fire(s)
	_try_fire()
	if carry > 0.0 and shots_fired > before:
		s.cooldown = maxf(0.0, s.cooldown - carry)
	if _raise <= 0.0:   # the draw does not eat a press
		_fire_buffer = maxf(0.0, _fire_buffer - dt)
		_fire_next = maxf(0.0, _fire_next - dt)
	if _fire_buffer <= 0.0:
		_fire_buffer = _fire_next
		_fire_next = 0.0
	if _reload_ask > 0.0:
		_reload_ask -= dt
		if _fire_buffer <= 0.0 and s.burst_left == 0 and not _throw_locked() and s == state():
			if _start_reload() or not s.can_reload():
				_reload_ask = 0.0
	var ads := not _throw_locked() and InputSource.cmd_of(player).held(InputCmd.B.ADS)
	rig.set_ads(ads, s.def.ads_fov())
	rig.scope_sens = s.def.scope_sens_scale if s.def.is_scoped() else 1.0

## Only explicit presses may queue a shot across a cooldown after trigger release.
func _hold_fire(s: WeaponState) -> void:
	if _throw_locked():
		return
	var c := InputSource.cmd_of(player)
	if not c.live:
		s.interrupt_burst()
		_drop_presses()
	elif s.burst_left > 0 and s.can_fire():
		_fire_buffer = FIRE_BUFFER
	if not (c.live and c.held(InputCmd.B.FIRE)):
		_dry_latched = false
		_press_in_reload = false
		return
	if s.mag == 0 and not s.reloading and s.cooldown <= 0.0 and _raise <= 0.0:
		# Held on past the last round: reload, or let an automatic gun click once when there is nothing left.
		if not _start_reload() and s.def.auto and not _dry_latched:
			_fire_buffer = FIRE_BUFFER
	elif s.def.auto and s.can_fire() and not _dry_latched:
		_fire_buffer = FIRE_BUFFER

## An empty gun hands over to the other one, then to the sidearm where there is one. -1 = nothing left.
func _next_loaded() -> int:
	for i in states.size():
		if i != current and not states[i].endless and states[i].mag + states[i].reserve > 0:
			return i
	return ScarceAmmo.sidearm_slot(states)

## Shoots if a trigger press is buffered and the weapon is ready (called at input time, every physics tick and every frame).
func _try_fire() -> void:
	if _throw_locked():
		_drop_presses()
		return
	if _fire_buffer <= 0.0 or _raise > 0.0:
		return
	var s := state()
	if s.reloading and s.cooldown <= _fire_buffer and s.mag + s.cancel_gain() > 0:
		s.cancel_reload()   # trigger cancels the reload: per-round weapons keep every inserted round
		_rl_times.clear()
		_rl_names.clear()
		_publish_ammo()
	var starting_burst := s.def.burst_size > 1 and s.burst_left == 0
	if s.try_fire():
		if starting_burst:
			burst = 0
		_fire_buffer = _fire_next
		_fire_next = 0.0
		_mag_was_empty = s.mag == 0
		_shoot(s.def)
		_publish_ammo()
	elif s.mag == 0 and not s.reloading:
		_fire_buffer = 0.0     # empty trigger pull: reload, without reserve only a click
		if _start_reload() or s.def.auto and _dry_latched:
			return
		view.on_dry()
		_dry_latched = true
		dry_fires += 1
		_play_snd("dry", s.def, 0.02)
		if _scarce and ScarceAmmo.dry(s):
			_swap(_next_loaded())
			_dry_latched = true      # the held trigger does not empty the next gun

func _process(dt: float) -> void:
	_update_crosshair_fade(dt)
	if _handles_events():
		_try_fire()
	var v := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var s := state()
	var cock := clampf(1.0 - s.cooldown * view.anim.action_rate / s.def.fire_interval, 0.0, 1.0)
	view.update_view(dt, v.length(), player.is_on_floor(), rig.ads, s.reload_progress(), s.reloading, cock)

func _shoot(def: WeaponDef) -> void:
	var cam := rig.camera
	var origin := cam.global_position
	var basis := cam.global_basis
	var dir := -basis.z
	last_shot = {"origin": origin, "dir": dir, "hit": {}, "def": def, "ends": PackedVector3Array()}
	var ends := PackedVector3Array()
	_misses.clear()
	var ads := rig.ads
	var rc := def.recoil_for(burst, ads)
	var ryaw := def.feel.shot_noise(burst, 6) * def.recoil_yaw * (def.recoil_ads_mult if ads else 1.0)
	# Preserve the weapon's ballistic recoil. The optional short camera impulse follows comfort settings.
	var motion := float(GameSettings.get_value(&"motion_scale"))
	rig.punch(def.feel, burst, (def.recoil_ads_mult if ads else def.feel.hip_snap) * motion)
	rig.kick(rc.x, rc.y + ryaw, def.recoil_recovery, 0.0 if ads else def.feel.hip_recovery, def.fire_interval * HIP_HOLD)   # after the ray is read: the shot is never pushed by its own kick
	if def.shake_trauma > 0.0:
		rig.add_shake(def.shake_trauma)
	view.on_fire(state().fire_rate_mult)
	view.raise_from_sprint(def.sprint_raise_time, SPRINT_RESUME)   # the gun snaps up out of the sprint pose; sprint pose returns after a short pause
	if def.fov_punch > 0.0:
		var strength := motion * float(GameSettings.get_value(&"fov_kick_scale"))
		rig.camera.fov += def.fov_punch * (def.feel.cam_fov_ads if ads else 1.0) * strength
	shots_fired += 1
	var sound := StringName(def.sound + "_shot")
	Sfx.play_or(sound, &"revolver_shot", 0.04, def.shot_db)
	_bus().shot_fired.emit(def)   # AudioDirector chooses one tail for the current room.
	var hs := Vector2(player.velocity.x, player.velocity.z).length() if player != null else 0.0
	var spread := def.spread_for(ads, hs, bloom, burst)
	last_spread = spread
	bloom = minf(def.spread_bloom_max, bloom + def.spread_bloom)
	burst += 1
	_since_shot = 0.0
	var phase := NetRng.spread_phase(spread_salt, player.get(&"peer_id") if player != null else 0, shots_fired) if def.core_radius > 0.0 else 0.0
	var struck := {}   # target -> pellet hits this shot
	var volley := Volley.new() if def.pellets > 1 else null
	for i in def.pellets:
		var d := dir
		if spread > 0.0:
			var polar := def.pellet_polar(i, phase)
			var ang := polar.x
			var r := deg_to_rad(spread) * polar.y
			d = (basis * Vector3(sin(r) * cos(ang), sin(r) * sin(ang), -cos(r))).normalized()
		var hit := _cast(origin, d, def, struck, volley)
		if i == 0:
			last_shot["hit"] = hit
		ends.append(hit.get("position", origin + d * minf(def.range_m, TRACER_AIR)))
	last_shot["ends"] = ends
	if volley != null:
		volley.resolve()
	_knock_back(def, origin, dir, struck)
	KilnHits.fired(self, def, ends, _misses)

## Close-range knockback (pump): a living target hit by enough pellets of one shot is launched along the shot.
func _knock_back(def: WeaponDef, origin: Vector3, dir: Vector3, struck: Dictionary) -> void:
	if def.knock_speed <= 0.0:
		return
	for t in struck:
		var tgt := t as Node3D
		if tgt == null or not is_instance_valid(tgt) or int(struck[t]) < def.knock_pellets:
			continue
		if tgt is Rifleman:
			continue      # bullets never move the living, and the dead have their ragdoll
		if origin.distance_to(tgt.global_position) > def.knock_range:
			continue
		var flat := Vector3(dir.x, 0.0, dir.z).normalized()
		Launch.launch(tgt, flat * def.knock_speed + Vector3.UP * def.knock_speed * 0.3, {"source": "shotgun", "dir": dir, "tags": []})

func _cast(origin: Vector3, dir: Vector3, def: WeaponDef, struck := {}, volley: Volley = null) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * def.range_m, 0b11 | EnemyPhysical.CORPSE_LAYER)
	q.collide_with_areas = true
	var hit := BulletRay.cast(get_world_3d().direct_space_state, q)
	if hit.is_empty():
		return hit
	var col: Object = hit["collider"]
	if col is PhysicalBone3D:
		EnemyPhysical.hit_corpse(col, hit, dir, def, struck)
		if not EnemyPhysical.staggers(col):
			return hit
		var beyond := _cast_past(q, hit)
		if beyond.is_empty():
			return hit
		hit = beyond
		col = hit["collider"]
		if col is PhysicalBone3D:
			EnemyPhysical.hit_corpse(col, hit, dir, def, struck)
			return hit
	if col is Hitbox or (col is Node and col.has_method("apply_hit")):
		var zone: int = col.zone if col is Hitbox else WeaponDef.Zone.BODY
		var tags: Array = Launch.player_tags(player)
		if zone == WeaponDef.Zone.HEAD:
			tags.append("headshot")
		var tgt: Node = (col.damageable.get_parent() if col.damageable != null else null) if col is Hitbox else col
		if tgt != null and def.knock_speed > 0.0:
			struck[tgt] = int(struck.get(tgt, 0)) + 1
		if tgt != null and Launch.is_launched(tgt):
			tags.append("target_airborne")
		var distance := origin.distance_to(hit["position"])
		var region := Volley.region(col, zone) if def.limb_multiplier != 1.0 else &""
		var amount := def.damage_at(zone, distance, region) * _damage_mult(zone)
		var info := {"weapon": def, "point": hit["position"], "normal": hit["normal"],
				"player_shot": true, "dir": dir, "impulse": def.hit_impulse, "tags": tags,
				"distance": distance, "last_bullet": state().mag == 0}
		if _survival or def.id in Kiln.SPECIAL:      # what the two guns do beyond their bullets works in every mode
			Kiln.mark_hit(def, info)
		if NetProp.forward(col, amount, info):
			EnemyFx.surface(get_tree().current_scene, col, hit["position"], hit["normal"])
			return hit
		if volley != null and tgt != null:
			volley.add(tgt, col, zone, amount, info)
		else:
			col.apply_hit(amount, info)
			if volley == null and info.has("kiln_effect") and is_instance_valid(tgt):
				KilnHits.after_hit(tgt, info)
	else:
		_add_impact(hit["position"], hit["normal"], volley != null)
		_misses.append([hit["position"], hit["normal"]])
		EnemyFx.surface(get_tree().current_scene, col, hit["position"], hit["normal"])
	return hit

## What the bullet meets behind a dead man who has not fallen yet.
func _cast_past(q: PhysicsRayQueryParameters3D, hit: Dictionary) -> Dictionary:
	var out: Array[RID] = []
	for i in 4:
		var bone := hit["collider"] as PhysicalBone3D
		if bone == null or not EnemyPhysical.staggers(bone):
			return hit
		for pb in (bone.get_meta(&"hazard_target") as Rifleman).physical.bones:
			out.append(pb.get_rid())
		q.exclude = out
		hit = BulletRay.cast(get_world_3d().direct_space_state, q)
		if hit.is_empty():
			return hit
	return {}

## The disc is a real body and sticks out beside a thin mast. Where there are decals they do it alone: they only colour what is
## there. FxDirector marks the bullet of a shot, the pellets get theirs here.
func _add_impact(pos: Vector3, normal: Vector3, pellet := false) -> void:
	var fx := get_node_or_null(^"/root/FxDirector")
	if fx != null and fx.visuals and fx.decals != null and fx.decals.max_count > 0:
		if pellet:
			fx.decals.add("hole", pos + normal * 0.01, normal, 0.12)
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _impact_mesh
	mi.material_override = _impact_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(mi)
	var up := Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var b := Basis.looking_at(normal, up) * Basis(Vector3.RIGHT, PI * 0.5)  # cylinder axis (Y) -> normal
	mi.global_transform = Transform3D(b, pos + normal * 0.003)
	_impacts.append(mi)
	if _impacts.size() > IMPACT_MAX:
		_impacts.pop_front().queue_free()

## Sound/animation times (s into the reload): open, one insert per round, close.
static func reload_plan(reload_time: float, n: int) -> Array[float]:
	return WeaponState.reload_plan(reload_time, n)
## Starts a reload and schedules its sounds (per reload_kind).
func _start_reload() -> bool:
	if _throw_locked():
		return false
	var s := state()
	var was_empty := s.mag == 0
	if not s.start_reload():
		return false
	_dry_latched = false
	var n := s.reload_rounds
	_rl_times.clear()
	_rl_names.clear()
	var plan: Array[float] = []
	var events: Array[StringName] = []
	var total := s.reload_total
	if s.def.reload_kind == &"mag":
		plan = [0.15 * s.def.reload_time, WeaponState.MAG_IN_FRAC * s.def.reload_time]
		events = [&"mag_out", &"mag_in"]
		if was_empty and s.def.reload_empty_extra > 0.0:
			plan.append(total - 0.25)
			events.append(&"charge")
	else:
		plan = reload_plan(total, n)
		var sniper := s.def.sound == &"sniper"
		for k in plan.size():
			if k == 0:
				events.append(&"bolt_open" if sniper else &"open")
			elif k == plan.size() - 1:
				events.append(&"bolt_close" if sniper else &"close")
			else:
				events.append(&"insert_round" if sniper else &"insert")
	for k in plan.size():
		var silent := not was_empty and events[k] == &"close" and s.def.view_style in [&"pump", &"lever"]   # a round is still chambered: no rack
		_rl_names.append(&"" if silent else WeaponState.reload_sound(s.def.sound, events[k]))
		var from: float = plan[k]
		_rl_times.append(maxf(from - float(Sfx.LEAD.get(_rl_names[-1], 0.0)), 0.0))   # its click falls on the visible contact
	if "reload_events" in view:
		view.set("reload_events", events)
	view.reload_time = total
	view.begin_reload(n, s.mag, plan)
	_play_reload_sounds(s)
	_publish_ammo()
	return true

func _play_reload_sounds(s: WeaponState) -> void:
	var elapsed := s.reload_total - s.reload_left if s.reloading else 1e9
	while not _rl_times.is_empty() and _rl_times[0] <= elapsed:
		_rl_times.remove_at(0)
		var nm: StringName = _rl_names.pop_front()
		if nm != &"":
			Sfx.play(nm, 0.028 if String(nm).contains("insert") else 0.012)

func _ammo_scale() -> float:
	return _mods(get_tree()).ammo_drop_mult * DIFFICULTY.scale(get_tree(), &"ammo")

## Only fixed Resupply upgrades bypass the drop and reward multipliers.
func add_ammo(mags: float, scale_drop := true) -> bool:
	if AmmoDrop.give(states, mags * _ammo_scale() if scale_drop else mags):
		_publish_ammo()
		return true
	return false

## Skillshot reward: `points` become ammo for every weapon (carry keeps the fractions). Returns rounds actually added.
func reward_points(points: float) -> int:
	if _scarce:
		return 0
	var n := AmmoReward.give(states, _reward_carry, points * _ammo_scale())
	if n > 0:
		_publish_ammo()
	return n

func total_ammo() -> int:
	var n := 0
	for s in states:
		n += s.mag + s.reserve
	return n

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_drop_presses()
		if not states.is_empty():
			state().interrupt_burst()

const CROSSHAIR_FADE_RATE := 12.0   ## 1/s: ~0.08 s fade of the crosshair when aiming

## Crosshair fades out while aiming down sights (sight picture), back in for hipfire. The HUD crosshair control is redrawn while it changes.
func _update_crosshair_fade(dt: float) -> void:
	var want := 1.0 if rig != null and rig.ads else 0.0
	var cur := CrosshairPainter.ads_fade
	if is_equal_approx(cur, want):
		return
	CrosshairPainter.ads_fade = move_toward(cur, want, CROSSHAIR_FADE_RATE * dt)
	var cross := _hud_cross()
	if cross != null:
		cross.queue_redraw()

func _exit_tree() -> void:
	CrosshairPainter.ads_fade = 0.0

var _cross_ctl: Control

func _hud_cross() -> Control:
	if is_instance_valid(_cross_ctl):
		return _cross_ctl
	var scene := get_tree().current_scene if is_inside_tree() else null
	if scene == null:
		return null
	for n in scene.find_children("*", "CanvasLayer", true, false):
		if n is Hud and n.get("_cross") is Control:
			_cross_ctl = n.get("_cross")
			return _cross_ctl
	return null

# --- command routing -------------------------------------------------------------

## Per-session salt for the spread phase: random offline, set to the shared match seed online.
var spread_salt := randi()

func _bus() -> Node:
	var e: Variant = player.get(&"events") if player != null else null
	return e if e is Node else Events

## Local controls shoot, swap and reload from input events (the shot ray follows the crosshair at input time). Scripted and
## remote commands carry the same presses as edges instead.
func _handles_events() -> bool:
	var src := InputSource.source_of(player)
	return src == null or src.handles_events

func _apply_cmd_edges() -> void:
	if _handles_events():
		return
	var c := InputSource.cmd_of(player)
	if not c.live:
		return
	if c.pressed(InputCmd.B.FIRE):
		_press_fire()
	if c.pressed(InputCmd.B.SWAP_NEXT):
		_swap((current + 1) % states.size())
	elif c.pressed(InputCmd.B.SWAP_PREV):
		_swap((current - 1 + states.size()) % states.size())
	if c.pressed(InputCmd.B.RELOAD):
		_ask_reload()
	if c.slot == 1:
		_swap(0)
	elif c.slot >= 2:
		_swap(c.slot - 1)
