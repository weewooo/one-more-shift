class_name Kick
extends Node
## Melee kick (action `kick`, F) and slide kick. Kick: cone ~2.2 m in front of the camera; each Launchable in it is launched
## along the camera forward with target-local slow motion. Lashed targets follow the reticle into the environment.
## Slide kick: sliding at speed into a Launchable launches it along the slide velocity, the player never stops.
## Usable mid-air, sliding, wallrunning. Every kick emits Events.hit (via Damageable) with tags (kick / slide_kick + player state).

signal kicked(targets: Array)

var player: CharacterBody3D
var camera: Camera3D
var locomotion: Locomotion
var tuning: CombatTuning
var cooldown := 0.0
var leg: KickLeg
var lash: Lash
var magnet: HazardMagnet
var punch: CombatPunch
const CONTACT_WINDOW := ViewChoreo.KICK_CONTACT
var _cue: Label3D
var _ring: MeshInstance3D
var _brackets: HookMarker
var _hook_choice := {}
var _cue_age := 0.0
var _cue_left := 0.0
var _incoming: Node3D
var _contact_left := 0.0
var past_view := Callable()   ## (on: bool) set by the net layer: pick targets where a remote player saw them
var overdrive := 0.0   ## seconds left of the adrenaline kick (charged by a maxed style chain, consumed by the next kick)
var _slid := {}   ## instance id -> time left before the same target can be slide-kicked again

const RUN_MODS := preload("res://game/modes/run_modifiers.gd")
func _m() -> RefCounted:
	return RUN_MODS.of(get_tree())

func _t() -> CombatTuning:
	if tuning == null:
		tuning = load("res://game/data/default_combat.tres")
	return tuning

func _ready() -> void:
	leg = KickLeg.new()
	leg.locomotion = locomotion
	camera.add_child(leg)
	if locomotion != null:
		locomotion.roll_started.connect(_cancel_strike)
		locomotion.mantled.connect(_cancel_strike)
	get_node("/root/Events").skillshot.connect(_on_skillshot)

func _physics_process(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	_cue_left -= dt
	_pulse_cue(dt)
	if _cue_left <= 0.0:
		_cue_left = Launch.response.cue_interval
		_update_cue()
	overdrive = maxf(0.0, overdrive - dt)
	for k in _slid.keys():
		_slid[k] -= dt
		if _slid[k] <= 0.0:
			_slid.erase(k)
	if _contact_left > 0.0:
		_tick_contact(dt)
	if InputSource.cmd_of(player).pressed(InputCmd.B.KICK):
		try_kick()
	tick_slide_kick()

const OVERDRIVE_TIME := 8.0
const OVERDRIVE_REACH := 2.2    ## range multiplier
const OVERDRIVE_CONE := 35.0    ## extra cone degrees
const OVERDRIVE_SPEED := 1.35

## Adrenaline kick (MISSING "eigene Ideen" 4): a style chain at the cap charges the next kick for OVERDRIVE_TIME s.
## It reaches further and wider, so a whole group flies; hits carry the `overdrive` tag.
func _on_skillshot(award: Dictionary) -> void:
	if SkillshotScorer.charges_overdrive(award):
		overdrive = OVERDRIVE_TIME

static func _clear(space: PhysicsDirectSpaceState3D, origin: Vector3, p: Vector3, n: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(origin, p, 1)
	if n is CollisionObject3D:
		q.exclude = [n.get_rid()]
	return space.intersect_ray(q).is_empty()

## Targets inside the kick cone with line of sight.
func targets_in_cone(origin: Vector3, fwd: Vector3, reach_mul := 1.0, cone_add := 0.0) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var space := player.get_world_3d().direct_space_state
	var base_reach: float = _t().kick_range * reach_mul * _m().kick_distance_mult
	var assisted: Array[Node3D] = []
	var aimed_normal := false
	for n in Launch.targets(get_tree()):
		if not Lash.live_target(n):
			continue
		var p := Launch.point_of(n)
		var r := Launch.radius_of(n)
		var reach := base_reach
		var combo := (lash != null and lash.is_pulling(n, true)) or (n.has_method("is_suspended") and bool(n.call("is_suspended")))
		if combo:
			reach = _combo_reach(reach)
		if origin.distance_to(p) - r > reach:
			continue
		var error := Launch.aim_error_deg(origin, fwd, p, r)
		if error > _t().kick_cone_deg + cone_add:
			continue
		if not _clear(space, origin, p, n):
			continue
		# A direct kick at another target should not cancel a nearby suspended combo.
		if combo and error > _t().lash_cone_deg:
			assisted.append(n)
		else:
			out.append(n)
			aimed_normal = aimed_normal or not combo and error <= _t().lash_cone_deg
	if not aimed_normal:
		out.append_array(assisted)
	return out

## A press begins the animation immediately. Its strike can meet an incoming
## lash during the 120 ms it takes the boot to extend. No other target inherits it.
func try_kick() -> bool:
	if cooldown > 0.0 or (locomotion != null and (locomotion.is_rolling() or locomotion.is_mantling())):
		return false
	cooldown = _t().kick_cooldown
	_contact_left = 0.0
	_incoming = null
	leg.play()
	if player.get("net_role") != 2:
		Sfx.play_or(&"kick_whoosh", &"jump", 0.1, 2.0)
	var origin := camera.global_position
	var fwd := -camera.global_basis.z
	var od := overdrive > 0.0
	if past_view.is_valid():
		past_view.call(true)
	var hit := targets_in_cone(origin, fwd, OVERDRIVE_REACH if od else 1.0, OVERDRIVE_CONE if od else 0.0)
	if past_view.is_valid():
		past_view.call(false)
	if not hit.is_empty():
		_strike(hit, origin, fwd)
		return true
	_incoming = lash.arriving(CONTACT_WINDOW) if lash != null else null
	if is_instance_valid(_incoming) and _in_view(_incoming, origin, fwd):
		_contact_left = CONTACT_WINDOW
	else:
		_incoming = null
		kicked.emit([])
	return false

func _combo_reach(base: float) -> float:
	return maxf(base, _t().lash_pull_ahead + 0.3)

func _in_view(n: Node3D, origin: Vector3, fwd: Vector3) -> bool:
	var point := Launch.point_of(n)
	return Launch.aim_error_deg(origin, fwd, point, Launch.radius_of(n)) <= _t().kick_cone_deg \
			and _clear(player.get_world_3d().direct_space_state, origin, point, n)

func _tick_contact(dt: float) -> void:
	var n := _incoming
	var origin := camera.global_position
	var fwd := -camera.global_basis.z
	_contact_left = maxf(0.0, _contact_left - dt)
	if is_instance_valid(n) and InputSource.cmd_of(player).live and lash.is_pulling(n, true) \
			and Lash.live_target(n) and _in_view(n, origin, fwd):
		var reach := _combo_reach(_t().kick_range * float(_m().kick_distance_mult))
		if origin.distance_to(Launch.point_of(n)) - Launch.radius_of(n) <= reach:
			_contact_left = 0.0
			_incoming = null
			_strike([n], origin, fwd)
			return
		if _contact_left > 0.0:
			return
	_contact_left = 0.0
	_incoming = null
	kicked.emit([])

## A traversal owns both legs. Clear pending lash contacts immediately, without
## refunding the strike or resetting recent slide victims on a quick dash.
func _cancel_strike() -> void:
	_incoming = null
	_contact_left = 0.0
	leg.interrupt()

func interrupt() -> void:
	_cancel_strike()
	_slid.clear()

## Props only: a real open lane under the crosshair. Characters use HazardMagnet. The trap still requires contact.
func _lane(origin: Vector3, direction: Vector3) -> EnvHazard:
	var cfg := Launch.response
	var score := cos(deg_to_rad(cfg.kick_guide_angle))
	var best: EnvHazard
	for item in get_tree().get_nodes_in_group(&"throw_lanes"):
		var trap := item as EnvHazard
		if not trap or not trap.accepts_throw(origin):
			continue
		var point := trap.throw_point(origin)
		var offset := point - origin
		if offset.length_squared() > cfg.kick_guide_range * cfg.kick_guide_range:
			continue
		var align := direction.dot(offset.normalized())
		if align <= score:
			continue
		var ray := PhysicsRayQueryParameters3D.create(origin, point, 1)
		var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.collider != trap:
			continue
		best = trap
		score = align
	return best

## What the next action would do right now: {} or {trap, point, verb}. A held enemy first, then the one in front of the
## boot, then the one under the crosshair of the hook.
func preview() -> Dictionary:
	var origin := camera.global_position
	var fwd := -camera.global_basis.z
	if lash != null:
		var sling := lash.sling_plan()
		if not sling.is_empty():
			return sling.merged({"verb": ("[%s] LET GO" % Keybinds.prompt(&"grapple")) if lash.hanging() != null else "[%s] [%s]" % [Keybinds.prompt(&"grapple"), Keybinds.prompt(&"kick")]})
	var near := targets_in_cone(origin, fwd, _t().magnet_cue_reach)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return origin.distance_squared_to(Launch.point_of(a)) < origin.distance_squared_to(Launch.point_of(b)))
	for n in near:
		if HazardMagnet.steers(n):
			var found := _catch(n, _base_velocity(fwd, _force_speed()), origin, fwd, false)
			if not found.is_empty():
				return found.merged({"verb": "[%s] KICK" % Keybinds.prompt(&"kick")})
			break
	if lash != null and near.is_empty():
		var pull := lash.pull_preview()
		if not pull.is_empty():
			return pull.merged({"verb": "[%s] PULL" % Keybinds.prompt(&"grapple")})
	return {}

## At most one depth-tested prompt, on the device that will really catch the target. It uses the player's current binding
## and disappears when the mechanism resets.
func _update_cue() -> void:
	var found := {}
	if camera.current and InputSource.cmd_of(player).live and magnet != null and DisplayServer.get_name() != "headless":
		found = preview()
	_mark_hook(found)
	if found.is_empty():
		if _cue:
			_cue.hide()
			_ring.hide()
		return
	var origin := camera.global_position
	if not _cue:
		_cue = Label3D.new()
		_cue.name = "ThrowHint"
		_cue.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_cue.modulate = Color("ffc464")
		_cue.outline_modulate = Color("14191e")
		_cue.font_size = 34
		_cue.outline_size = 9
		_cue.pixel_size = 0.003
		_cue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		camera.add_child(_cue)
		_cue.top_level = true
		_ring = _make_ring()
		camera.add_child(_ring)
		_ring.top_level = true
	if not _cue.visible:
		_cue_age = 0.0
	var point: Vector3 = found["point"]
	var toward := point.direction_to(origin)
	_ring.global_position = point + toward * Launch.response.contact_margin
	_ring.global_basis = Basis.looking_at(toward, Vector3.UP if absf(toward.y) < 0.98 else Vector3.RIGHT) * Basis(Vector3.RIGHT, PI * 0.5)
	_cue.global_position = _ring.global_position + Vector3.UP * 0.56
	_cue.text = "%s   %s" % [found["verb"], HazardMagnet.label_of(found["trap"])]
	_cue.show()
	_ring.show()
	_pulse_cue(0.0)

## Brackets on a near miss that the hook would still grab. The hazard ring has priority.
func _mark_hook(cue: Dictionary) -> void:
	_hook_choice = {}
	if lash == null or not cue.is_empty() or DisplayServer.get_name() == "headless" or not camera.current \
			or not InputSource.cmd_of(player).live or lash.hanging() != null:
		return
	var rope: Grapple = player.get("grapple")
	if rope == null or rope.is_active():
		return
	var choice := lash.choose() if lash.process_mode != Node.PROCESS_MODE_DISABLED else rope.choose()
	if not choice.is_empty() and (not choice["direct"] or choice.get("mark", false)):
		_hook_choice = choice

func _process(dt: float) -> void:
	if _hook_choice.is_empty() or player.get("grapple").is_active() or (lash != null and not lash.active.is_empty()):
		if _brackets != null:
			_brackets.hide()
		return
	if _brackets == null:
		_brackets = HookMarker.new()
		camera.add_child(_brackets)
	var target: Variant = _hook_choice.get("target")
	if _hook_choice.has("target") and not is_instance_valid(target):
		_hook_choice = {}
		return
	var at: Vector3 = Launch.point_of(target) if target != null else _hook_choice["point"]
	if _hook_choice.has("part"):
		if not is_instance_valid(_hook_choice["part"]) or _hook_choice["part"].gone:
			_hook_choice = {}
			return
		at = _hook_choice["part"].hook_point()
	_brackets.point_at(camera, at, dt)

func _make_ring() -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.33
	torus.outer_radius = 0.36
	torus.rings = 40
	torus.ring_segments = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.72, 0.3, 0.75)
	torus.material = mat
	var ring := MeshInstance3D.new()
	ring.name = "ThrowRing"
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring

## The ring closes on the hazard once, then breathes slightly.
func _pulse_cue(dt: float) -> void:
	if _ring == null or not _ring.visible:
		return
	_cue_age += dt
	var size := 1.0 + 0.7 * exp(-_cue_age * 11.0) + 0.05 * sin(_cue_age * 7.0)
	_ring.scale = Vector3.ONE * size

## Compensate for gravity while keeping the impulse speed and the actual
## target's starting position. Refuse a sharp turn across the player's view.
static func guided_velocity(offset: Vector3, facing: Vector3, speed: float, gravity: float) -> Vector3:
	if speed <= 0.0 or offset.dot(facing) < 0.75:
		return Vector3.ZERO
	var travel := offset.length() / speed
	var arc := offset + Vector3.UP * (0.5 * gravity * travel * travel)
	if facing.angle_to(arc) > deg_to_rad(Launch.response.throw_correction):
		return Vector3.ZERO
	return arc.normalized() * speed

## Hazard that catches `n` when it leaves with `vel`. A held enemy goes where the crosshair points, first of all.
func _catch(n: Node3D, vel: Vector3, origin: Vector3, fwd: Vector3, held: bool) -> Dictionary:
	if magnet == null:
		return {}
	if held:
		var aimed := magnet.find(n, vel.normalized() * maxf(vel.length(), _t().sling_speed), &"sling", origin, fwd)
		if not aimed.is_empty():
			return aimed
	return magnet.find(n, vel, &"kick", Launch.point_of(n), vel)

## Steer the launched body. The slow motion is short here: the throw is already decided.
func _track(n: Node3D, found: Dictionary) -> void:
	if magnet == null or found.is_empty():
		return
	magnet.track(n, found)
	Launch.slowmo(n, &"kick", _t().kick_slow_scale, _t().magnet_slow_time)

func _base_velocity(fwd: Vector3, speed: float) -> Vector3:
	var level := Vector3(fwd.x, maxf(fwd.y, 0.0), fwd.z).normalized()
	return (level + Vector3.UP * _t().kick_up).normalized() * speed + Vector3(player.velocity.x, 0.0, player.velocity.z) * 0.5

func _force_speed() -> float:
	var mods := _m()
	return _t().kick_speed * (OVERDRIVE_SPEED if overdrive > 0.0 else 1.0) * float(mods.kick_distance_mult) * float(mods.kick_force_mult)

func _guide(n: Node3D, origin: Vector3, direction: Vector3, speed: float) -> Vector3:
	var trap := _lane(origin, direction)
	if not trap:
		return Vector3.ZERO
	var p := Launch.point_of(n)
	var point := trap.throw_point(origin)
	if not trap.accepts_throw(p) or not _clear(player.get_world_3d().direct_space_state, p, point, trap):
		return Vector3.ZERO
	return guided_velocity(point - p, direction, speed, Launch.effective_gravity(n, _t().ragdoll_gravity))

func _throw(n: Node3D, origin: Vector3, fwd: Vector3, speed: float) -> Vector3:
	var p := Launch.point_of(n)
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + fwd * 14.0, 1)
	if n is CollisionObject3D:
		ray.exclude = [n.get_rid()]
	var contact := player.get_world_3d().direct_space_state.intersect_ray(ray)
	var aim := fwd
	var travel := 5.0
	if not contact.is_empty():
		var offset: Vector3 = contact.position - p
		if offset.dot(fwd) > 0.75:
			travel = offset.length()
			var bearing := offset / travel
			var turn := fwd.angle_to(bearing)
			aim = fwd.slerp(bearing, minf(1.0, deg_to_rad(15.0) / maxf(turn, 0.001)))
	var g := Launch.effective_gravity(n, _t().ragdoll_gravity)
	var lift := minf(_t().kick_up, 0.5 * g * travel / maxf(speed * speed, 1.0))
	# A low prop near the feet must lift clear of the floor.
	if n is RigidBody3D and p.y < origin.y - 0.8:
		aim.y = maxf(aim.y, 0.0)
	return (aim + Vector3.UP * lift).normalized() * speed

func _strike(hit: Array[Node3D], origin: Vector3, fwd: Vector3) -> void:
	var od := overdrive > 0.0
	var tags: Array = ["kick", "overdrive"] if od else ["kick"]
	if od:
		overdrive = 0.0
	var carry := Vector3(player.velocity.x, 0.0, player.velocity.z) * 0.5
	var mods := _m()
	var sup := 1.0
	if mods.super_kick_charges > 0:
		mods.super_kick_charges -= 1
		sup = mods.super_kick_mult
		tags.append("super_kick")
	var force: float = mods.kick_force_mult * sup
	var speed: float = _t().kick_speed * (OVERDRIVE_SPEED if od else 1.0) * mods.kick_distance_mult * force
	# Event subscribers see the contacting sole on this same simulation tick.
	leg.contact()
	for n in hit:
		var vel := _base_velocity(fwd, speed)
		var combo := lash != null and lash.is_pulling(n, true)
		if combo:
			# Keep forward momentum. Strafing must not bend a deliberate throw.
			vel = _throw(n, origin, fwd, speed + maxf(0.0, carry.dot(fwd)))
		var found := {}
		if HazardMagnet.steers(n):
			found = _catch(n, vel, origin, fwd, combo)
			vel = found.get("velocity", vel)
		else:
			var corrected := _guide(n, origin, fwd, speed + maxf(0.0, carry.dot(fwd)))
			if not corrected.is_zero_approx():
				vel = corrected
		_hit(n, vel, Launch.merge_tags(tags, ["lash", "pull_kick"]) if combo else tags, _t().kick_damage * force, vel.normalized())
		_track(n, found)
	if punch != null:
		punch.kick_contact(hit, fwd, od or sup > 1.0)
	kicked.emit(hit)

## Slide kick check (called every tick): launches Launchables just ahead of a fast slide.
func tick_slide_kick() -> Array:
	var done: Array = []
	if locomotion == null or not locomotion.is_sliding():
		return done
	var v := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var speed := v.length()
	if speed < _t().slide_kick_min_speed:
		return done
	var dirn := v / speed
	var origin := player.global_position + Vector3(0, 0.8, 0)
	for n in Launch.targets(get_tree()):
		if _slid.has(n.get_instance_id()) or Launch.is_launched(n) or not Lash.live_target(n):
			continue
		var p := Launch.point_of(n)
		var to := p - origin
		var h := Vector2(to.x, to.z).length() - Launch.radius_of(n)
		if h > _t().slide_kick_reach or absf(to.y) > 1.5:
			continue
		if Vector3(to.x, 0, to.z).normalized().dot(dirn) < 0.35:
			continue
		if not _clear(player.get_world_3d().direct_space_state, origin, p, n):
			continue
		_slid[n.get_instance_id()] = 0.8
		var vel := dirn * (speed * _t().slide_kick_speed_mul + _t().slide_kick_base) + Vector3.UP * _t().slide_kick_up
		var found := {}
		if HazardMagnet.steers(n):
			found = _catch(n, vel, origin, dirn, false)
			vel = found.get("velocity", vel)
		else:
			var corrected := _guide(n, origin, dirn, vel.length())
			if not corrected.is_zero_approx():
				vel = corrected
		_hit(n, vel, ["slide_kick"], _t().slide_kick_damage, dirn)
		_track(n, found)
		done.append(n)
	if not done.is_empty():
		if punch != null:
			punch.kick_contact(done, dirn)
		kicked.emit(done)
	return done

func _hit(n: Node3D, vel: Vector3, base_tags: Array, dmg: float, dir: Vector3) -> void:
	var tags := Launch.merge_tags(base_tags, Launch.player_tags(player))
	var d: Variant = n.get("damageable")
	if d is Damageable:
		d.take_damage(dmg, {"source": base_tags[0], "dir": dir, "point": Launch.point_of(n), "impulse": 1.0, "tags": tags.duplicate()})
	Launch.launch(n, vel, {"tags": tags, "source": base_tags[0]})
	Launch.slowmo(n, &"kick", _t().kick_slow_scale, _t().kick_slow_time * _m().slowmo_window_mult)
