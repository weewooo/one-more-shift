extends RefCounted
## Headless logic tests of the M5 viewmodels (smg, ar, sniper): build, ADS sight centring per optic, optic part visibility,
## red dot projection, sniper bolt cycle, scope overlay fade, bounded recoil under auto fire. No rendering involved.

const OPTICS := {
	&"revolver": [&"iron", &"red_dot"], &"pump": [&"iron"], &"smg": [&"iron", &"red_dot"], &"ar": [&"iron", &"red_dot"],
	&"sniper": [&"scope", &"red_dot", &"iron"],
}

func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root

## RevolverView is created through load(): it uses the GameSettings autoload, which is not registered while this file compiles.
func _make(style: StringName, optic: StringName):
	var v = (load("res://game/weapons/revolver_view.gd") as GDScript).new()
	v.style = style
	v.optic = optic
	_root().add_child(v)
	return v

func _vis(v, n: String) -> int:
	var node := v.model.find_child(n, true, false) as Node3D
	if node == null:
		return -1
	return 1 if node.visible else 0

## run_tests.gd compiles tests before the autoloads exist, so the view tests (they need GameSettings) only run there when it
## is present; tests/smoke_viewmodels_m5.tscn always runs them (scene start = autoloads ready).
func run() -> Array:
	var f: Array = run_pure()
	var ml := Engine.get_main_loop() as SceneTree
	if ml != null and ml.root != null and ml.root.has_node("GameSettings"):
		f.append_array(run_views())
	return f

func run_pure() -> Array:
	var f: Array = []
	if ScopeOverlay.sway_at(3.7).length() > ScopeOverlay.SWAY_AMP * 2.0:
		f.append("scope sway out of bounds")
	# --- mag reload hand curves: neutral outside, well -> pouch -> insert -> handle in order
	var mp: Array[float] = [0.5, 1.6, 2.3]
	var h0: Array = ViewChoreo.mag_hand(0.0, mp)
	var h1: Array = ViewChoreo.mag_hand(1.0, mp)
	var h2: Array = ViewChoreo.mag_hand(1.6, mp)
	var h3: Array = ViewChoreo.mag_hand(2.2, mp)
	var h4: Array = ViewChoreo.mag_hand(3.2, mp)
	if h0[0] != 0.0 or h4[0] != 0.0 or h4[3] != 0.0:
		f.append("mag hand must be at rest before and after the reload")
	if h1[1] < 0.9 or h2[2] < 0.95 or h3[3] < 0.9:
		f.append("mag hand sequence wrong: pouch %.2f insert %.2f handle %.2f" % [h1[1], h2[2], h3[3]])
	# bolt cycle curve: closed at both ends, fully open in the middle, always inside the fire interval
	if SniperAnim.cycle(0.0, 1.25) != 0.0 or SniperAnim.cycle(1.25, 1.25) > 0.001 or SniperAnim.cycle(0.6, 1.25) < 0.99:
		f.append("sniper bolt cycle curve wrong")
	return f

func run_views() -> Array:
	var f: Array = []
	var leg = load("res://game/player/kick_leg.gd").new()
	leg._kick_pose(0.14)
	if leg.rotation_degrees.x > 24.0 or leg.position.z < -1.12 or leg.position.z > -1.05:
		f.append("kick extension exceeded ankle or reach limits")
	leg.free()
	for style in OPTICS:
		for optic in OPTICS[style]:
			var v = _make(style, optic)
			if v.model == null or v.anim == null or v.arms == null:
				f.append("%s/%s: view did not build" % [style, optic])
				v.free()
				continue
			var s: Vector3 = v.ads_pos() + v.sight_local()
			if absf(s.x) > 0.0005 or absf(s.y) > 0.0005:
				f.append("%s/%s: ADS sight not centred (%s)" % [style, optic, s])
			if v.muzzle_local().z > -0.1:
				f.append("%s/%s: muzzle not in front of the view (%s)" % [style, optic, v.muzzle_local()])
			v.free()
	# --- sniper optic parts
	var sn = _make(&"sniper", &"iron")
	if _vis(sn, "Scope") != 0 or _vis(sn, "ScopeMount") != 0 or _vis(sn, "RedDot") != 0 or sn.scope != null:
		f.append("sniper iron: scope, mount and red dot must be hidden, no overlay")
	sn.set_optic(&"red_dot")
	if _vis(sn, "RedDot") != 1 or _vis(sn, "Scope") != 0:
		f.append("sniper red_dot: dot shown, scope hidden")
	sn.set_optic(&"scope")
	if _vis(sn, "Scope") != 1 or _vis(sn, "ScopeMount") != 1 or _vis(sn, "RedDot") != 0 or sn.scope == null:
		f.append("sniper scope: scope + mount shown, dot hidden, overlay present")
	if not sn.sight_local().is_equal_approx(sn.to_local((sn.model.find_child("SightPoint_Scope", true, false) as Node3D).global_position)):
		f.append("sniper scope must aim through SightPoint_Scope")
	# scope overlay: fades in only when fully aimed, gun hidden above half, not while reloading
	for i in 40:
		sn.update_view(1.0 / 60.0, 0.0, true, true, 0.0, false)
	if sn.scope.amount < 0.99 or sn.model.visible:
		f.append("scoped: overlay must be fully in and the gun hidden (%s, %s)" % [sn.scope.amount, sn.model.visible])
	for i in 20:
		sn.update_view(1.0 / 60.0, 0.0, true, true, 0.1, true)
	if sn.scope.amount > 0.01 or not sn.model.visible:
		f.append("reloading must drop the scope overlay")
	for i in 40:
		sn.update_view(1.0 / 60.0, 0.0, true, false, 0.0, false)
	if sn.scope.amount > 0.01:
		f.append("scope overlay must fade out when not aiming")
	# --- sniper bolt: rest -> open -> rest within the fire interval
	var an: SniperAnim = sn.anim
	var rest := an.bolt.position
	var rest_rot := an.bolt.rotation_degrees
	sn.on_fire()
	var peak_back := 0.0
	var peak_lift := 0.0
	var t := 0.0
	while t < an.fire_interval:
		sn.update_view(1.0 / 60.0, 0.0, true, false, 0.0, false)
		peak_back = maxf(peak_back, an.bolt.position.z - rest.z)
		peak_lift = maxf(peak_lift, an.bolt.rotation_degrees.z)
		t += 1.0 / 60.0
	for i in 12:
		sn.update_view(1.0 / 60.0, 0.0, true, false, 0.0, false)
	if peak_back < SniperAnim.TRAVEL * 0.95 or peak_lift < SniperAnim.LIFT_DEG * 0.95:
		f.append("bolt must lift and slide back after a shot (back %.3f lift %.1f)" % [peak_back, peak_lift])
	if not an.bolt.position.is_equal_approx(rest) or not an.bolt.rotation_degrees.is_equal_approx(rest_rot):
		f.append("bolt must return to rest (%s, %s)" % [an.bolt.position, an.bolt.rotation_degrees])
	# bolt reload: open at the first slot, closed after the last
	var plan: Array[float] = [0.4, 1.0, 1.5, 2.2]
	sn.reload_time = 3.0
	var evs: Array[StringName] = [&"bolt_open", &"insert", &"insert", &"bolt_close"]
	sn.reload_events = evs
	sn.begin_reload(2, 0, plan)
	for i in int(1.2 * 60.0):
		sn.update_view(1.0 / 60.0, 0.0, true, false, float(i) / 60.0 / 3.0, true)
	if an.bolt.position.z - rest.z < SniperAnim.TRAVEL * 0.9:
		f.append("bolt must be open while loading")
	for i in int(2.0 * 60.0):
		sn.update_view(1.0 / 60.0, 0.0, true, false, minf(0.99, (1.2 + float(i) / 60.0) / 3.0), true)
	sn.update_view(1.0 / 60.0, 0.0, true, false, 0.0, false)
	if absf(an.bolt.position.z - rest.z) > 0.001:
		f.append("bolt must be closed after the reload")
	sn.free()
	# --- shared reflex window, reticle projection and sight point above the receiver
	for style in [&"smg", &"ar", &"sniper"]:
		var v = _make(style, &"red_dot")
		var dot := v.model.find_child("RedDot", true, false) as Node3D
		var ret := v.model.find_child("RedDotReticle", true, false) as Node3D
		var sp := v.model.find_child("SightPoint_RedDot", true, false) as Node3D
		if dot == null or ret == null or sp == null or not dot.visible:
			f.append("%s red_dot: reflex sight parts missing or hidden" % style)
		elif v.sight_local().distance_to(v.to_local(sp.global_position)) > 0.0001:
			f.append("%s red_dot must aim through SightPoint_RedDot" % style)
		var lens := v.model.find_child("RedDotLens", true, false) as MeshInstance3D
		var glass: ShaderMaterial = lens.get_active_material(0) as ShaderMaterial if lens != null else null
		if lens == null or not lens.is_visible_in_tree() or glass == null \
				or glass.shader != preload("res://game/weapons/reflex.gdshader") or glass.get_shader_parameter(&"reticle") != false:
			f.append("%s red dot must have a visible transparent reflex lens" % style)
		for tick in 35:
			v.update_view(1.0 / 60.0, 0.0, true, true, 0.0, false)
		if ret == null or not ret.is_visible_in_tree() or Vector2(ret.global_position.x, ret.global_position.y).length() > 0.0001:
			f.append("%s red dot must project directly onto the ADS ray" % style)
		var vi = _make(style, &"iron")
		if _vis(vi, "RedDot") != 0:
			f.append("%s iron: red dot must be hidden" % style)
		vi.free()
		v.free()
	# --- auto fire: 30 shots at the weapon's rate keep the recoil springs bounded and settled afterwards
	for style in [&"smg", &"ar"]:
		var v = _make(style, &"iron")
		var interval := 0.075 if style == &"smg" else 0.1
		var max_rot := 0.0
		var max_pos := 0.0
		v.on_fire()
		v.update_view(1.0 / 240.0, 0.0, true, false, 0.0, false)
		var shift: Vector3 = v.model.basis * v.anim.root.position
		if shift.is_zero_approx() or not v.arms.right.position.is_equal_approx(v.arms.holds.r + shift) or not v.arms.left.position.is_equal_approx(v.arms.holds.l + shift):
			f.append("%s gloves must track the receiver during recoil" % style)
		for i in 30:
			v.on_fire()
			var steps := int(interval * 240.0)
			for j in steps:
				v.update_view(1.0 / 240.0, 0.0, true, false, 0.0, false)
				max_rot = maxf(max_rot, v._rec_rot.value.length())
				max_pos = maxf(max_pos, v._rec_pos.value.length())
		if max_rot > v.motion.recoil_max_rot * 1.01 or max_pos > v.motion.recoil_max_pos * 1.01:
			f.append("%s auto fire recoil unbounded (rot %.1f pos %.1f)" % [style, max_rot, max_pos])
		if max_rot > 14.0:
			f.append("%s auto fire recoil too large for a held trigger (%.1f deg)" % [style, max_rot])
		for j in 240:
			v.update_view(1.0 / 120.0, 0.0, true, false, 0.0, false)
		if v._rec_rot.value.length() > 0.2:
			f.append("%s recoil must settle after auto fire (%.2f)" % [style, v._rec_rot.value.length()])
		v.free()
	return f
