class_name RevolverView
extends Node3D
## First-person viewmodel of the current weapon (generic despite the name: `style` picks the model): revolver | pump.
## Pure presentation: holder feeds it state, it never decides gameplay. Models are the imported glb files; their materials
## are converted to viewmodel.gdshader (own FOV from the viewmodel_fov setting + depth squash = no wall clipping).
## Procedural animation = additive layers on top of the hip/ADS base pose, each a spring or a pure curve (ViewChoreo):
## breathing, walk bob (figure eight), look sway (spring), velocity inertia, vertical air lag + jump anticipation,
## landing dip (spring), sprint / slide / wallrun / mantle / kick / hook poses, recoil (shot envelope per
## weapon), reload choreography from the sound plan, draw / holster, inspect. Tuning: ViewMotion (game/anim/profiles).
## Interrupt rules: reload > inspect; fire, ADS, sprint, reload and swap cancel inspect; swap cancels reload (holder).

const HIP_POS := Vector3(0.17, -0.157, -0.61)
## Place at the hip per gun (m), so that every long gun takes about the same share of the picture. Tall and thick ones lie lower and further out.
const HIP_SHIFT := {&"pump": Vector3(0.020, -0.020, -0.070), &"kiln_scatter": Vector3(0.018, -0.024, -0.070), &"smg": Vector3(0.016, -0.062, -0.055),
	&"sniper": Vector3(0.008, -0.018, -0.020), &"ridgeback": Vector3(-0.016, 0.014, 0.110)}
## Turn of the one-handed guns at the hip (degrees), away while aiming and loading: the arm comes in from the lower right.
const HIP_TURN := {&"revolver": Vector3(1.65, 16.0, 3.5), &"pistol": Vector3(1.0, 14.0, 2.0)}
## Per style: glb, model scale + offset inside the view (scale is relative to real size: the glbs are authored in real metres,
## revolver.glb ~10 % oversized vs. a 6" .44 magnum (295 x 155 mm), pump_v2.glb uses real metres; keep both near real size so
## the revolver never reads bigger than the shotgun), camera distance of the sight when aiming, flash size, and tints for materials whose base-colour texture is missing.
const KilnView := preload("res://game/weapons/kiln_view.gd")
const PistolAnim := preload("res://game/weapons/pistol_anim.gd")
const MODELS := {
	&"pistol": {"path": "res://assets/models/oms_pistol/pistol.glb", "scale": 1.0, "offset": Vector3(0, 0, 0.05), "ads_dist": 0.45, "flash": 0.025, "tints": {},
		"motion": "res://game/weapons/pistol_motion.tres", "interval": 0.175},
	&"dmr": {"path": "res://assets/models/oms_arsenal/dmr.glb", "tints": {}, "flash": 0.047},
	&"lmg": {"path": "res://assets/models/oms_arsenal/lmg.glb", "tints": {}, "flash": 0.043},
	&"carbine": {"path": "res://assets/models/oms_carbine/carbine.glb", "tints": {}},
	&"revolver": {"path": "res://assets/models/weapons/revolver.glb", "scale": 0.9, "offset": Vector3(0.0, -0.03, 0.04), "ads_dist": 0.5, "flash": 0.03, "tints": {},
		"motion": "res://game/anim/profiles/revolver.tres"},
	&"pump": {"path": "res://assets/models/weapons_v2/pump_v2.glb", "scale": 1.0, "offset": Vector3(-0.08, 0.03, 0.2), "ads_dist": 0.62, "flash": 0.05,
		"tints": {}, "motion": "res://game/anim/profiles/pump.tres"},
	## "handle" = charging handle added at run time (model space), "interval" = default fire interval. Hands: hand_grips.gd, written by blender/oms_hands.
	&"smg": {"path": "res://assets/models/weapons_v2/smg_v2.glb", "scale": 0.95, "offset": Vector3(0.0, -0.015, 0.0515), "ads_dist": 0.42, "flash": 0.03, "tints": {},
		"motion": "res://game/anim/profiles/smg.tres", "interval": 0.075, "dot_rail": Vector3(0, 0.1515, -0.08),
		"handle": Vector3(-0.045, 0.127, -0.163)},
	&"ar": {"path": "res://assets/models/weapons_v2/ar_v2.glb", "scale": 0.8, "offset": Vector3(0.0, -0.015, 0.014), "ads_dist": 0.42, "flash": 0.035, "tints": {},
		"motion": "res://game/anim/profiles/ar.tres", "interval": 0.1, "dot_rail": Vector3(0, 0.1425, -0.07),
		"handle": Vector3(-0.045, 0.118, -0.139)},
	&"sniper": {"path": "res://assets/models/weapons/sniper.glb", "scale": 0.72, "offset": Vector3(0.0, -0.015, 0.042), "ads_dist": 0.4, "cut_margin": 0.1, "ads_dist_scope": 0.3, "flash": 0.05,
		"tints": {}, "motion": "res://game/anim/profiles/sniper.tres", "interval": 1.25},
	## Guns of blender/oms_weapons/guns.py. "own" = the model brings its sights and moving parts, nothing is mounted at run time.
	## "break" and "lever" are rigs as well as entries; a gun on another rig only lists what differs from it.
	&"break": {"path": "res://assets/models/oms_guns/splitter.glb", "scale": 1.0, "offset": Vector3(-0.02, 0.005, 0.03), "ads_dist": 0.48, "flash": 0.055, "tints": {}, "own": true,
		"motion": "res://game/weapons/break_motion.tres", "interval": 0.22},
	&"lever": {"path": "res://assets/models/oms_guns/ridgeback.glb", "scale": 0.94, "offset": Vector3(-0.02, -0.005, 0.03), "ads_dist": 0.42, "flash": 0.042, "tints": {}, "own": true,
		"motion": "res://game/weapons/lever_motion.tres", "interval": 0.62},
	&"splitter": {"path": "res://assets/models/oms_guns/splitter.glb", "tints": {}},
	&"ridgeback": {"path": "res://assets/models/oms_guns/ridgeback.glb", "tints": {}},
	&"midge": {"path": "res://assets/models/oms_guns/midge.glb", "tints": {}, "own": true, "flash": 0.028},
	&"tacker": {"path": "res://assets/models/oms_guns/tacker.glb", "tints": {}, "own": true, "flash": 0.018, "scale": 0.92, "offset": Vector3(0, -0.012, 0.045), "cut_margin": 0.07},
}
const ADS_SECONDS := {&"pistol": 0.085, &"smg": 0.082, &"revolver": 0.10, &"ar": 0.115, &"pump": 0.132, &"sniper": 0.155,
	&"dmr": 0.145, &"lmg": 0.175, &"kiln_arc": 0.145, &"midge": 0.075, &"break": 0.09, &"lever": 0.11, &"tacker": 0.125}
const SCOPE_FADE := 10.0                     ## 1/s: ~0.1 s fade of the scope overlay
const INSPECT_ACTION := &"inspect"

var style: StringName = &"revolver"
var kiln_tier := 0  ## Holder recreates the view on upgrade.
var _kiln: KilnView
var model_id: StringName = &""  ## Different receivers can share the same animation rig.
var skin: WeaponSkin                ## set before the view enters the tree; null = stock finish
var attachment_ids: Array[String] = []
var optic: StringName = &"iron"     ## iron | red_dot | holo | scope (sniper); optic parts of the model are hidden unless chosen
var fire_interval := -1.0           ## s between shots (holder may set it); < 0 = the style default (MODELS "interval")
var reload_events: Array[StringName] = []  ## per plan slot: open/insert/close (revolver, pump), mag_out/mag_in/charge (smg, ar), bolt_open/insert/bolt_close (sniper)
var kick_scale := 2.2               ## WeaponDef.view_kick; recoil impulses scale with kick_scale / 2.2
var reload_time := 2.2
var motion: ViewMotion
var model: Node3D                   ## wrapper holding the glb (scale/offset)
var anim: ViewAnim
const Arms = preload("res://game/weapons/first_person_arms.gd")
const Reflex = preload("res://game/weapons/revolver_reflex.gd")
const AttachmentVisuals := preload("res://game/weapons/attachment_visuals.gd")
var _collimator: MeshInstance3D
var arms: Arms
var inspect_t := -1.0               ## s into the inspect, < 0 = not inspecting
var layers := {}                    ## last frame's layer offsets (debug / tests): name -> [pos, rot_deg]
var _rec_pos := Spring3.new(7.5, 0.55)
var _rec_rot := Spring3.new(6.0, 0.5)    ## degrees
var _sway := Spring3.new(4.5, 0.62)      ## degrees (pitch, yaw, roll)
var _land := Spring3.new(3.2, 0.45)      ## metres
var _settle := Spring3.new(5.0, 0.45)    ## reload / draw event impulses (degrees)
var _ads_progress := 0.0
var _ads_t := 0.0
var _reload_weight := 0.0
var _load_pos := Vector3.ZERO
var _load_rot := Vector3.ZERO
var _bob_phase := 0.0
var _bob_amt := 0.0
var _breath_t := 0.0
var _draw := 1.0           ## 1 = lowered, 0 = ready
var _holster := 0.0        ## 1 = lowered while sprinting hard into a mantle etc.
var _lag := Vector3.ZERO   ## smoothed velocity inertia offset (m, view space)
var _air := 0.0            ## smoothed vertical velocity lag (m)
var _look_prev := Vector2.ZERO
var _look_init := false
var _pose_sprint := 0.0
var _sprint_block := 0.0   ## s: firing holds the sprint pose off (the gun is raised); resumes afterwards
var _sprint_raise := 0.1   ## s to leave the sprint pose when firing
var _follow_t := -1.0      ## s until the pump-action follow-through impulse (negative = none)
var _pose_slide := 0.0
var _entry_age := 1.0
var _entry_wall := 0.0
var _entry_offset := Vector3.ZERO
var _pose_wall := 0.0      ## signed: +1 wall on the right
var _pose_mantle := 0.0
var _hook := 0.0
var _kick_t := 99.0
var _item: Node3D          ## the loose round in the hand of guns that load one by one
var _item_seat := Transform3D.IDENTITY
var weapon: WeaponDef      ## set by the holder, needed when the host runs the reload
var rounds_left := -1      ## rounds in the gun as the co-op modes know them, < 0 = unknown
var _begun := false
var moves: ReloadMoves     ## hands, gun and magazine of the current reload
var _reload_t := -1.0      ## s into the current reload, < 0 = none
var _plan: Array[float] = []
var snap := RecoilSnap.new()
const FLASH_TIME := 0.055
const FLASH_HIP := 1.5
const FLASH_ADS := 0.62
var _flash_time := 0.0
var _flash_material := ShaderMaterial.new()
var _mats: Array[ShaderMaterial] = []
var _gun_mats: Array[ShaderMaterial] = []   ## the imported model's materials only (near cut while aiming)
var _flash_mesh: MeshInstance3D
var _flash_light: OmniLight3D
var _sight_node: Node3D
var _inst: Node3D                   ## the glb root inside `model`
var scope: ScopeOverlay
var _scope_a := 0.0                 ## 0..1 fade of the scope overlay (the gun is hidden above 0.5)
var _scope_t := 0.0
var _throw_model: Node3D
var _throwing := false
var _loco_hooked := false

func _ready() -> void:
	# Direct scene previews may specify a receiver instead of a rig.
	if style in [&"carbine", &"dmr", &"lmg"]:
		model_id = style
		style = &"ar"
	if KilnView.RIG.has(style):
		model_id = style
	if KilnView.RIG.has(model_id):
		style = KilnView.RIG[model_id]
		optic = &"iron"
		attachment_ids = []
	# A receiver that borrows another rig still carries its own weight.
	var own := "res://game/anim/profiles/%s.tres" % model_id
	motion = load(own if ResourceLoader.exists(own) else String(MODELS.get(style, MODELS[&"revolver"])["motion"])) as ViewMotion
	if motion == null:
		motion = ViewMotion.new()
	_rec_pos.freq = motion.recoil_pos_freq
	_rec_pos.damping = motion.recoil_pos_damp
	_rec_rot.freq = motion.recoil_rot_freq
	_rec_rot.damping = motion.recoil_rot_damp
	_sway.freq = motion.sway_freq
	_sway.damping = motion.sway_damp
	_build()
	position = HIP_POS
	arms = Arms.new(self, _mats)
	_apply_fov()
	GameSettings.changed.connect(func(key: StringName) -> void:
		if key == &"viewmodel_fov":
			_apply_fov())
	if not InputMap.has_action(INSPECT_ACTION):
		# Not in project.godot yet (shared file): registered at runtime with a default key, remappable like the rest.
		InputMap.add_action(INSPECT_ACTION)
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_T
		InputMap.action_add_event(INSPECT_ACTION, ev)

static func weapon_model(id: StringName) -> Node3D:
	if KilnView.PATH.has(id):
		var receiver := (load(KilnView.PATH[id]) as PackedScene).instantiate() as Node3D
		apply_sights(receiver, KilnView.RIG[id], &"iron")
		return receiver
	var def: Dictionary = MODELS[id]
	var inst := (load(def["path"]) as PackedScene).instantiate() as Node3D
	if id == &"pistol" or def.has("own") or id in [&"splitter", &"ridgeback"]:
		return inst
	if id == &"revolver":
		Reflex.barrel_details(inst)
		Reflex.mount(inst)
	if id in [&"carbine", &"dmr", &"lmg"]:
		Reflex.mount_long(inst, MODELS[&"ar"]["dot_rail"], 25.0)
	elif id in [&"smg", &"ar"]:
		MagAnim.attach_handle(inst, def["handle"])
		Reflex.mount_long(inst, def["dot_rail"], 23.0 if id == &"smg" else 25.0)
	elif id == &"sniper":
		Reflex.mount_long(inst, Vector3(0.0, 0.1733, -0.067), 2.4)
	preload("res://game/weapons/holo.gd").mount(inst)
	return inst

## Rig values with the differences of this gun on top.
func _spec() -> Dictionary:
	var rig: Dictionary = MODELS.get(style, MODELS[&"revolver"])
	return rig if model_id == style or not MODELS.has(model_id) else rig.merged(MODELS[model_id], true)

func _build() -> void:
	var def := _spec()
	model = Node3D.new()
	model.name = "Model"
	model.scale = Vector3.ONE * float(def["scale"])
	model.position = def["offset"]
	add_child(model)
	var receiver := style if MODELS.has(style) else &"revolver"
	if MODELS.has(model_id) or KilnView.RIG.has(model_id):
		receiver = model_id
	var inst := weapon_model(receiver)
	model.add_child(inst)
	_inst = inst
	if not attachment_ids.is_empty():
		AttachmentVisuals.fit(inst, style, attachment_ids)
	if kiln_tier > 0:
		skin = load("res://game/data/weapons/refit_%d.tres" % clampi(kiln_tier, 1, 2)) as WeaponSkin   # the whole gun shows its refit
	ViewMaterials.convert_tree(inst, _gun_mats, def["tints"], style == &"revolver", true, skin)
	_mats.append_array(_gun_mats)
	var lens := inst.find_child("RedDotLens", true, false) as Node3D
	if lens != null and not lens.has_meta(&"reflex_surface"):
		lens.visible = false   # Other models use an opaque imported lens.
	# Source markers on the AR and SMG sit inside the receiver. Calibrate to the
	# top of the front post, with a luminous insert just below the sight line.
	var iron := inst.find_child("SightPoint", true, false) as Node3D
	if iron == null:
		iron = inst.find_child("SightPoint_Iron", true, false) as Node3D
	if iron and style != &"pistol" and not def.has("own"):
		var post: Vector2 = {&"ar": Vector2(0.166, -0.54), &"smg": Vector2(0.177, -0.33),
			&"pump": Vector2(0.081, -0.63), &"revolver": Vector2(0.133, -0.265),
			&"sniper": Vector2(0.177, -0.61)}[style]
		iron.position.y = post.x
		var bead := MeshInstance3D.new()
		bead.name = "FrontInsert"
		var sphere := SphereMesh.new()
		sphere.radius = 0.0022
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 10
		sphere.rings = 5
		bead.mesh = sphere
		bead.position = Vector3(0, post.x - sphere.radius, post.y)
		if style in [&"ar", &"smg"]:
			bead.position.z += 0.006
		var paint := ViewMaterials.solid(Color("ff5718"), 0.0, 0.7, true)
		bead.set_surface_override_material(0, paint)
		bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mats.append(paint)
		iron.get_parent().add_child(bead)
	var reticle := inst.find_child("RedDotReticle", true, false) as MeshInstance3D
	if reticle != null and reticle.has_meta(&"reflex_surface"):
		_collimator = reticle
		_collimator.visible = false
	elif reticle:
		var dot := ViewMaterials.solid(Color("ff1008"), 0.0, 0.7, true)
		reticle.material_override = dot
		_mats.append(dot)
	set_optic(optic)
	var interval := _interval()
	match style:
		&"pistol":
			anim = PistolAnim.new(inst, interval)
		&"pump":
			anim = PumpAnim.new(inst, 0.85)
		&"smg", &"ar":
			anim = MagAnim.new(inst, interval, style)
		&"sniper":
			anim = SniperAnim.new(inst, interval)
		&"break":
			anim = BreakAnim.new(inst, interval)
		&"lever":
			anim = LeverAnim.new(inst, interval)
		_:
			anim = RevolverAnim.new(inst, interval)
	anim.fire_interval = interval
	anim.unit = model.scale.x
	_item = _loose_round()
	var muzzle := (inst.find_child("Muzzle", true, false) as Node3D)
	var mpos := model.position + model.basis * (muzzle.position if muzzle != null else Vector3(0, 0, -0.4))
	_flash_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	var fr := float(def["flash"])
	sm.radius = fr
	sm.height = fr * 2.0
	_flash_mesh.mesh = sm
	_flash_material.shader = preload("res://game/weapons/muzzle_flash.gdshader")
	_mats.append(_flash_material)
	_flash_mesh.material_override = _flash_material
	_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_mesh.extra_cull_margin = 4.0
	_flash_mesh.position = mpos
	_flash_mesh.visible = false
	add_child(_flash_mesh)
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.75, 0.4)
	_flash_light.light_energy = 0.0
	# FxDirector illuminates the room. This shorter pulse only reaches the weapon and gloves.
	_flash_light.light_cull_mask = ViewMaterials.LAYER
	_flash_light.light_volumetric_fog_energy = 0.0
	_flash_light.omni_range = 1.4
	_flash_light.position = mpos + Vector3(0, 0, -0.03)
	_flash_light.visible = false
	add_child(_flash_light)
	if kiln_tier > 0 or KilnView.RIG.has(model_id):
		_kiln = KilnView.new()
		_kiln.fit(self, inst, model_id, style, clampi(kiln_tier, 0, 2), _mats, _flash_material, _flash_light)

## The hand of round-fed guns follows this node. Guns that show their own rounds (revolver, sawn-off) leave it empty.
func _loose_round() -> Node3D:
	if not ReloadMoves.ROUNDS.has(style):
		return null
	var d: Dictionary = ReloadMoves.ROUNDS[style]
	var item := Node3D.new()
	item.name = "Item"
	var parent := _inst
	if style in [&"revolver", &"break"]:
		parent = anim.part("Yoke" if style == &"revolver" else "Barrels")
	parent.add_child(item)
	# The seat is written down in view size against the gun at rest, the parent has its own origin.
	var local := Transform3D.IDENTITY
	var up := parent
	while up != _inst:
		local = up.transform * local
		up = up.get_parent() as Node3D
	item.transform = local.affine_inverse() * Transform3D(Basis.IDENTITY, (d.seat as Vector3) / model.scale.x)
	_item_seat = item.transform
	if float(d.shell) > 0.0:
		var hot := model_id == &"kiln_scatter"
		var hull := Color("bc3216") if style == &"pump" else Color("c08a45")
		var brass := Color("c79a4e")
		var r: float = d.shell / model.scale.x
		var long: float = d["size"] / model.scale.x
		for row: Array in ([[r, r, long * 0.74, -long * 0.13, hull, 0.05], [r * 1.07, r * 1.07, long * 0.26, long * 0.37, brass, 0.7]] if style == &"pump" \
				else [[r, r, long * 0.72, long * 0.14, hull, 0.7], [0.001, r * 0.72, long * 0.30, -long * 0.36, Color("8a5a3c"), 0.5]]):
			var tube := CylinderMesh.new()
			tube.top_radius = row[0]
			tube.bottom_radius = row[1]
			tube.height = row[2]
			tube.radial_segments = 10
			tube.rings = 0
			var piece := MeshInstance3D.new()
			piece.mesh = tube
			piece.rotation.x = -PI * 0.5
			piece.position.z = row[3]
			var paint := ViewMaterials.solid(row[4], row[5], 0.45, hot and row[5] < 0.1)
			if hot:
				paint.set_shader_parameter(&"emission_energy", 0.8)
			_mats.append(paint)
			piece.material_override = paint
			piece.layers = ViewMaterials.LAYER
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piece.extra_cull_margin = 4.0
			item.add_child(piece)
	item.visible = false
	return item

func _carry_round(reloading: bool, t: float) -> void:
	if _item == null:
		return
	_item.visible = reloading and moves != null and anim.hand_free and moves.mag_shown(t)
	if reloading and moves != null:
		moves.carry(_item, _item_seat, Vector3.ZERO, model.scale.x, t)
	else:
		_item.transform = _item_seat

func _interval() -> float:
	return fire_interval if fire_interval > 0.0 else float(MODELS.get(style, MODELS[&"revolver"]).get("interval", 0.55))

## Scope + dot parts are hidden unless chosen; sniper iron sights are dropped when an optic covers them.
func set_optic(o: StringName) -> void:
	optic = o
	if _inst == null:
		return
	apply_sights(_inst, style, o)
	var want: String = {&"red_dot": "SightPoint_RedDot", &"holo": "SightPoint_Holo",
		&"scope": "SightPoint_Scope"}.get(o, "SightPoint_Iron")
	var n := _inst.find_child(want, true, false) as Node3D
	if n == null:
		n = _inst.find_child("SightPoint", true, false) as Node3D
	_sight_node = n
	if o == &"scope":
		if scope == null:
			scope = ScopeOverlay.new()
			add_child(scope)
	elif scope != null:
		scope.apply(0.0, _scope_t)
		model.visible = true
		if arms != null:
			arms.set_shown(true)
		scope.queue_free()
		scope = null
		_scope_a = 0.0

static func apply_sights(inst: Node3D, id: StringName, o: StringName) -> void:
	var sniper := id == &"sniper"
	var dot := "RedDotSight" if inst.find_child("RedDotSight", true, false) != null else "RedDot"
	var parts := {
		dot: o == &"red_dot",
		"Holo": o == &"holo",
		"Scope": o == &"scope",
		"ScopeMount": o == &"scope",
		"FrontInsert": o == &"iron",
		"IronRear": o == &"iron" or not sniper,
		"IronFront": o == &"iron" or not sniper,
	}
	if id == &"revolver":
		parts["RearSight"] = o == &"iron"
		parts["Rib"] = o == &"iron"
	for part in parts:
		var node := inst.find_child(part, true, false) as Node3D
		if node != null:
			node.visible = parts[part]

## Position of the aiming point (rear sight, red dot or scope rear lens) in the view's local space.
## Test: ads_pos() + sight_local() must have x = y = 0 (then the sight sits at the screen centre whatever the FOV).
func sight_local() -> Vector3:
	if _sight_node == null:
		return Vector3(0, 0.07, -0.06)
	return to_local(_sight_node.global_position)

## Everything closer to the eye than this (view-space metres) is dropped while aiming, so the rear of the gun (stock, bolt, receiver end)
## never fills the sight picture: the rear sight stays, `cut_margin` (per optic override `cut_margin_<optic>`) metres of it spare.
func ads_cut() -> float:
	var d := _spec()
	var margin := float(d.get("cut_margin_" + String(optic), d.get("cut_margin", -1.0)))
	return maxf(ads_distance() - margin, 0.0) if margin >= 0.0 else 0.0

func ads_distance() -> float:
	if style == &"revolver" and optic == &"red_dot" and _collimator != null:
		return Reflex.DISTANCE
	var d := _spec()
	return float(d["ads_dist_scope"]) if optic == &"scope" and d.has("ads_dist_scope") else float(d["ads_dist"])

func ads_pos() -> Vector3:
	var s := sight_local()
	var dist := ads_distance()
	return Vector3(-s.x, -s.y, -dist - s.z)

## Position of the muzzle in the view's local space (flash origin).
func muzzle_local() -> Vector3:
	return _flash_mesh.position if _flash_mesh != null else Vector3.ZERO

func _apply_fov() -> void:
	var fov := float(GameSettings.get_value(&"viewmodel_fov"))
	for m in _mats:
		m.set_shader_parameter(&"vm_fov", fov)


func on_fire(action_rate := 1.0) -> void:
	anim.action_rate = maxf(0.1, action_rate)
	snap.reach = absf(muzzle_local().z)
	snap.fire(lerpf(1.0, snap.feel.snap_ads, _ads_t))
	if anim is MagAnim:
		(anim as MagAnim).shot_back = snap.feel.body_jolt * float(GameSettings.get_value(&"motion_scale"))
	inspect_t = -1.0
	_flash_time = 0.0 if GameSettings.get_value(&"flash_reduction") else FLASH_TIME
	if style == &"pump":
		_follow_t = PumpAnim.BACK_START / anim.action_rate
	_flash_mesh.visible = _flash_time > 0.0
	var glare := snap.feel.flash_size
	_flash_mesh.scale = Vector3.ONE * randf_range(0.85, 1.2) * lerpf(FLASH_HIP * glare, FLASH_ADS * lerpf(1.0, glare, 0.4), _ads_t)
	_flash_mesh.rotation.z = randf() * TAU
	_flash_light.visible = _flash_mesh.visible
	anim.on_fire()
	arms.squeeze()

## The reload is through: the gun drops into the hands. `weight` 0..1 from the light pistol to the machine gun.
func on_ready(weight: float) -> void:
	_rec_pos.impulse(Vector3(0.0, lerpf(-0.35, -0.9, weight), lerpf(0.5, 1.1, weight)) * (1.0 - 0.6 * _ads_t))
	_settle.impulse(Vector3(lerpf(-55.0, -80.0, weight), 0.0, lerpf(26.0, 44.0, weight)) * (1.0 - 0.6 * _ads_t))

## Empty trigger: the wrist jerks for a shot that does not come.
func on_dry() -> void:
	inspect_t = -1.0
	arms.squeeze()
	_settle.impulse(Vector3(-34.0, 9.0, 0.0) * (1.0 - 0.6 * _ads_t))

## The hand that works the action pulls the view along.
func _view_beat(degrees: Vector3) -> void:
	var holder := get_parent() as WeaponHolder
	if holder != null and holder.rig != null and snap.feel.action_beat > 0.0:
		holder.rig.impact(degrees * snap.feel.action_beat, 0.0, 5.0)

## Firing while sprinting: the sprint pose is dropped within `raise_t` and held off for `resume` seconds after the last shot.
func raise_from_sprint(raise_t: float, resume: float) -> void:
	_sprint_block = resume
	_sprint_raise = maxf(raise_t, 0.02)

## Current sprint-pose weight 0..1 (tests/diagnostics).
func sprint_pose() -> float:
	return _pose_sprint

func start_draw() -> void:
	_entry_age = 1.0
	_draw = 1.0
	inspect_t = -1.0
	_reload_t = -1.0
	_reload_weight = 0.0
	_ads_progress = 0.0
	_ads_t = 0.0
	_look_init = false
	_sprint_block = 0.0
	_follow_t = -1.0
	_flash_time = 0.0
	_flash_mesh.visible = false
	_flash_light.visible = false
	snap.clear()
	for spring in [_rec_pos, _rec_rot, _sway, _land, _settle]:
		spring.snap(Vector3.ZERO)
	_lag = Vector3.ZERO
	_air = 0.0
	# Skip the holstered bolt, pump or magazine cycle without replaying its sound window.
	anim.action_rate = 1.0
	anim.update(maxf(1.0, anim.fire_interval), 1.0, false, 0.0)

## Reload started: `n` rounds will be loaded into a weapon holding `mag_before`; `times` = sound plan (open, inserts, close).
func begin_reload(n: int, mag_before: int, times: Array[float]) -> void:
	_begun = true
	_plan = times.duplicate()
	_reload_t = 0.0
	inspect_t = -1.0
	moves = ReloadMoves.make(model_id if model_id != &"" else style, style, times, reload_time, n, mag_before)
	anim.moves = moves
	anim.begin_reload(n, mag_before, reload_time, times)
	arms.begin_reload(moves)

## Online only the host starts reloads and the view just sees one running: work out the same plan as the holder does.
func _begin_from_host() -> void:
	var left := rounds_left if rounds_left >= 0 else (weapon.mag_size / 2 if weapon != null else 1)
	if weapon == null:
		begin_reload(1, left, [0.15 * reload_time, WeaponState.MAG_IN_FRAC * reload_time])
		return
	var plan: Array[float] = []
	var events: Array[StringName] = []
	reload_time = weapon.reload_time + (weapon.reload_empty_extra if left == 0 else 0.0)
	var n := maxi(1, weapon.mag_size - left)
	if weapon.reload_kind == &"mag":
		plan = [0.15 * weapon.reload_time, WeaponState.MAG_IN_FRAC * weapon.reload_time]
		events = [&"mag_out", &"mag_in"]
		if left == 0 and weapon.reload_empty_extra > 0.0:
			plan.append(reload_time - 0.25)
			events.append(&"charge")
	else:
		plan = WeaponState.reload_plan(reload_time, n)
		for k in plan.size():
			events.append(&"open" if k == 0 else (&"close" if k == plan.size() - 1 else &"insert"))
		if weapon.sound == &"sniper":
			events[0] = &"bolt_open"
			events[-1] = &"bolt_close"
	reload_events = events
	begin_reload(n, left, plan)

## One crossed reload slot: event name from the holder (reload_events) or, without it, derived from the style and slot position.
func _reload_event(slot: int, is_last: bool, m: ViewMotion) -> void:
	var ev: StringName = reload_events[slot] if slot < reload_events.size() else (&"close" if is_last else &"insert")
	match ev:
		&"insert":
			_rec_pos.impulse(m.insert_push * (1.0 - 0.5 * _ads_t))
			_settle.impulse(Vector3(-14.0, 0.0, 8.0) if style == &"pump" else Vector3(-25.0, 0.0, -30.0))
		&"mag_out":
			_rec_pos.impulse(Vector3(0.0, -0.8, 0.5) * (1.0 - 0.5 * _ads_t))
			_settle.impulse(Vector3(18.0, 0.0, -45.0))
		&"mag_in":
			_rec_pos.impulse(m.insert_push * 1.6 * (1.0 - 0.5 * _ads_t))
			_settle.impulse(Vector3(-70.0, 0.0, 28.0))
		&"charge":
			_rec_pos.impulse(Vector3(0.0, 0.1, 0.6) * (1.0 - 0.5 * _ads_t))
			_settle.impulse(Vector3(-20.0, 14.0, m.close_flick * 0.45))
		&"bolt_open":
			_settle.impulse(Vector3(-14.0, 0.0, 55.0))
		&"bolt_close":
			_settle.impulse(Vector3(-30.0, 0.0, -m.close_flick * 0.25))
		_:
			_settle.impulse(Vector3(0.0, 0.0, m.close_flick) if style != &"pump" else Vector3(-m.close_flick * 0.3, 0.0, 0.0))

## Landing: the hand drops with the camera dip (peak about `meters`).
func land(meters: float) -> void:
	_land.impulse(Vector3(0.0, -meters * 28.0 * motion.land_dip, -meters * 6.0))

## Jump: a short dip (anticipation), the air lag then lifts it.
func _on_jumped() -> void:
	_entry_age = 0.0
	_entry_offset = Vector3(0, -0.0026, 0)
	_land.impulse(Vector3(0.0, -0.5, 0.1))
	_sway.impulse(Vector3(-40.0, 0.0, 0.0))

func _on_mantled() -> void:
	_settle.impulse(Vector3(-160.0, 0.0, -120.0))

func _player() -> Player:
	var holder := get_parent() as WeaponHolder
	return holder.player as Player if holder != null else null

func _hook_signals(p: Player) -> void:
	if _loco_hooked or p == null or p.locomotion == null:
		return
	_loco_hooked = true
	p.locomotion.jumped.connect(_on_jumped)
	p.locomotion.mantled.connect(_on_mantled)

## Seconds since the last kick (the leg owns the timing).
func _kick_since(p: Player) -> float:
	if p == null or p.kick == null or p.kick.leg == null:
		return 99.0
	return p.kick.leg.since_kick

## `cock`: 0 right after a shot -> 1 when the next shot is ready (drives the hammer / pump).
func update_view(dt: float, horiz_speed: float, grounded: bool, ads: bool, reload_p: float, reloading: bool, cock := 1.0) -> void:
	var m := motion
	var p := _player()
	if not reloading:
		_begun = false
	elif not _begun:
		_begin_from_host()
	_hook_signals(p)
	var phase := p.grenade.throw_phase if p != null and p.grenade != null else -1.0
	_throwing = phase >= 0.0
	if _throwing:
		ads = false
		reloading = false
		inspect_t = -1.0
	var fx := float(GameSettings.get_value(&"motion_scale"))
	var bobfx := fx * float(GameSettings.get_value(&"bob_scale"))
	for s in [_rec_pos, _rec_rot, _sway, _land, _settle]:
		s.step(dt)
	_sway.value = _sway.value.clampf(-m.sway_max, m.sway_max)
	_rec_rot.value = _rec_rot.value.clampf(-m.recoil_max_rot, m.recoil_max_rot)
	_rec_pos.value = _rec_pos.value.clampf(-m.recoil_max_pos, m.recoil_max_pos)
	var draw_time := minf(m.draw_time, _sprint_raise) if _sprint_block > 0.0 else m.draw_time
	_draw = move_toward(_draw, 0.0, dt / maxf(draw_time, 0.05))
	if _follow_t >= 0.0:
		_follow_t -= dt
		if _follow_t < 0.0:   # pump-action follow-through: the gun is pulled back and pushed forward as the slide is worked
			_rec_pos.impulse(Vector3(0.0, 0.05, 0.9) * kick_scale / 2.2)
			_settle.impulse(Vector3(-22.0, 0.0, 9.0))
			_view_beat(Vector3(-0.9, 0.35, -1.3))
	var raise_seconds := snap.feel.aim_time if snap.feel.aim_time > 0.0 else float(ADS_SECONDS.get(model_id, ADS_SECONDS.get(style, 0.12)))
	_ads_progress = move_toward(_ads_progress, 1.0 if ads else 0.0, dt / raise_seconds)
	_ads_t = smoothstep(0.0, 1.0, _ads_progress)
	var cut := ads_cut() * _ads_t
	for gm in _gun_mats:
		gm.set_shader_parameter(&"near_cut", cut)
	if _flash_time > 0.0:
		_flash_time -= dt
		var heat := smoothstep(0.0, FLASH_TIME, _flash_time)
		_flash_material.set_shader_parameter(&"heat", heat)
		_flash_light.light_energy = 1.6 * heat * heat
		if _flash_time <= 0.0:
			_flash_mesh.visible = false
			_flash_light.visible = false
	# --- state from the player
	var st := Locomotion.State.GROUND
	var vel := Vector3.ZERO
	var wall := 0.0
	var sliding := false
	if p != null and p.locomotion != null:
		st = p.locomotion.state
		vel = p.velocity
		wall = p.locomotion.wall_side()
		sliding = p.locomotion.is_sliding()
	var k := 1.0 - exp(-9.0 * dt)
	_sprint_block = maxf(0.0, _sprint_block - dt)
	# The free hand has the rope, the gun stays up and ready.
	var roped := p != null and p.grapple != null and p.grapple.is_active()
	var want_sprint := st == Locomotion.State.SPRINT and not roped and _ads_t < 0.1 and _sprint_block <= 0.0
	# leaving the pose by fire is fast (about _sprint_raise s), coming back is the relaxed default
	_pose_sprint = lerpf(_pose_sprint, 1.0 if want_sprint else 0.0, 1.0 - exp(-(4.0 / _sprint_raise) * dt) if _sprint_block > 0.0 else k)
	_pose_slide = lerpf(_pose_slide, 1.0 if sliding else 0.0, k)
	if wall != 0.0 and wall * _entry_wall <= 0.0:
		_entry_age = 0.0
		_entry_offset = Vector3(-0.0024 * signf(wall), -0.001, 0)
	_entry_wall = wall
	_entry_age = minf(1.0, _entry_age + dt / 0.19)
	_pose_wall = lerpf(_pose_wall, wall, k)
	_pose_mantle = lerpf(_pose_mantle, 1.0 if st == Locomotion.State.MANTLE else 0.0, 1.0 - exp(-14.0 * dt))
	# --- inspect (interrupted by fire, ADS, reload, sprint, swap)
	if not _throwing and inspect_t < 0.0 and visible and _draw < 0.05 and not reloading and not ads and _pose_sprint < 0.2 \
			and ToggleState.input_live() and InputMap.has_action(INSPECT_ACTION) and Input.is_action_just_pressed(INSPECT_ACTION):
		inspect_t = 0.0
	if inspect_t >= 0.0:
		inspect_t += dt
		if ads or reloading or _pose_sprint > 0.3 or inspect_t >= m.inspect_time:
			inspect_t = -1.0
	# --- reload timeline + events
	var reload_pose := [Vector3.ZERO, Vector3.ZERO]
	if reloading:
		var t := reload_p * reload_time
		if _reload_t >= 0.0 and not _plan.is_empty():
			for ev in ViewChoreo.events_between(_plan, _reload_t, t):
				_reload_event(ev[1], ev[0] == "close", m)
		_reload_t = t
		reload_pose = moves.gun_at(t)
		_load_pos = reload_pose[0]
		_load_rot = reload_pose[1]
	else:
		_reload_t = -1.0
	# Keep the last pose briefly when a shot interrupts a reload, including while aiming.
	var loading := reloading and reload_time - _reload_t > 0.12
	_reload_weight = move_toward(_reload_weight, 1.0 if loading else 0.0, dt * 10.0)
	var rw := smoothstep(0.0, 1.0, _reload_weight)
	# --- layers: [position (m), rotation (deg)]
	var L := {}
	_breath_t += dt
	var br := TAU * m.breath_rate * _breath_t
	var calm := (1.0 - 0.88 * _ads_t) * fx
	L["breath"] = [Vector3(sin(br * 0.5) * m.breath_amp.x, sin(br) * m.breath_amp.y, 0.0) * calm,
			Vector3(sin(br) * 0.3, sin(br * 0.5) * 0.2, 0.0) * calm * (1.0 - 0.9 * _ads_t)]
	var stride := 1.5 + 0.22 * horiz_speed
	var on_ground := grounded and not sliding and st != Locomotion.State.WALLRUN
	_bob_phase += horiz_speed * dt * PI / stride if on_ground else 0.0
	_bob_amt = lerpf(_bob_amt, clampf(horiz_speed / 4.5, 0.0, 1.5) if on_ground else 0.0, 1.0 - exp(-8.0 * dt))
	var bob := ViewChoreo.bob(_bob_phase, _bob_amt * lerpf(1.0, m.sprint_bob_scale, _pose_sprint), m)
	var bobw := (1.0 - 0.85 * _ads_t) * bobfx
	L["bob"] = [bob[0] * bobw, bob[1] * bobw]
	# look sway: a spring kicked opposite to the look change, so the weapon trails and settles with a little overshoot
	if p != null:
		var holder := get_parent() as WeaponHolder
		if holder != null and holder.rig != null:
			var look := Vector2(holder.rig.yaw, holder.rig.pitch)
			if _look_init:
				var d := look - _look_prev
				d.x = wrapf(d.x, -PI, PI)
				var w := TAU * m.sway_freq
				_sway.impulse(Vector3(-rad_to_deg(d.y), -rad_to_deg(d.x), rad_to_deg(d.x) * 0.7) * m.sway_gain * w * fx * (1.0 - 0.65 * _ads_t))
			_look_prev = look
			_look_init = true
			# velocity inertia (camera space): the weapon lags behind movement
			var lv := holder.rig.camera.global_basis.inverse() * vel
			# Short, high-frequency weapons catch up quickly. A long barrel trails a stop a little longer.
			var weight := clampf(4.2 / m.sway_freq, 0.70, 1.35)
			var want := Vector3(-lv.x, 0.0, -lv.z) * (0.0022 * weight)
			var follow := clampf(m.sway_freq * 2.7, 8.0, 17.0)
			_lag = _lag.lerp(want.limit_length(0.035) * fx * (1.0 - 0.7 * _ads_t), 1.0 - exp(-follow * dt))
			var air_want := clampf(-vel.y * m.air_lag, -m.air_lag_max, m.air_lag_max) if not grounded and st != Locomotion.State.WALLRUN else 0.0
			_air = lerpf(_air, air_want * fx * (1.0 - 0.7 * _ads_t), 1.0 - exp(-8.0 * dt))
	var sw := _sway.value
	L["sway"] = [Vector3(-sw.y * 0.0018, sw.x * 0.0018, 0.0), sw]
	L["inertia"] = [_lag + Vector3(0.0, _air, 0.0), Vector3(_air * 160.0, 0.0, -_lag.x * 200.0)]
	L["land"] = [_land.value * fx, Vector3(_land.value.y * 220.0, 0.0, _land.value.y * -80.0) * fx]
	# movement poses (reload keeps the gun up: sprint pose is reduced while loading)
	var sp := _pose_sprint * (1.0 - 0.65 * rw)
	var slide_side := signf(-(p.locomotion.roll_target if p != null and p.locomotion != null else 0.0) + 0.0001)
	var pose_pos := m.sprint_pos * sp + m.slide_pos * _pose_slide + Vector3(-0.09 * _pose_wall, 0.0, 0.0) + m.mantle_pos * _pose_mantle
	var pose_rot := m.sprint_rot * sp + Vector3(0.0, 0.0, m.slide_roll * _pose_slide * slide_side - 17.0 * _pose_wall) + m.mantle_rot * _pose_mantle
	var kick := ViewChoreo.kick_leg(_kick_since(p))
	pose_pos += m.kick_pos * kick.y
	pose_rot += m.kick_rot * kick.y
	_hook = arms.cast_amount()
	pose_pos += m.hook_pos * _hook
	L["pose"] = [pose_pos * fx, pose_rot * fx]
	snap.hip = 1.0 - _ads_t
	snap.step(dt)
	L["recoil"] = [(_rec_pos.value * 0.01 + snap.pos + snap.heave_pos) * fx, (_rec_rot.value + snap.rot + snap.heave_rot) * fx]
	L["reload"] = [_load_pos * rw, _load_rot * rw]
	L["settle"] = [Vector3.ZERO, _settle.value * fx]
	L["draw"] = ViewChoreo.draw_pose(_draw, m)
	L["inspect"] = ViewChoreo.inspect_pose(inspect_t / m.inspect_time) if inspect_t >= 0.0 else [Vector3.ZERO, Vector3.ZERO]
	anim.hand_free = arms.busy() < 0.05
	anim.update(dt, cock, reloading, reload_p * reload_time)
	_carry_round(reloading, reload_p * reload_time)
	if anim is PumpAnim:
		var pump := anim as PumpAnim
		var rack := (pump.rack_amount() - 0.28 * pump.lock_amount()) * fx
		var beat := snap.feel.action_beat
		if pump.after_reload():      # calm work of the hands, not the throw after a shot
			rack *= 0.4
		L["rack"] = [Vector3(0.0, -0.004, -0.014).lerp(Vector3(-0.012, -0.012, 0.035), beat) * rack, Vector3(4.0, 0.0, 6.0).lerp(Vector3(9.0, 5.0, 17.0), beat) * rack]
	elif anim is RevolverAnim:
		var latch := (anim as RevolverAnim).catch_amount() * fx
		L["rack"] = [Vector3(0.0, 0.001, -0.0025) * latch, Vector3(-0.65, 0.0, 0.8) * latch]
	elif anim is SniperAnim:
		var rifle := anim as SniperAnim
		var lift := rifle.bolt_amount() * fx
		var back := rifle.back_amount() * fx
		L["rack"] = [Vector3(0.002 * lift, -0.003 * lift, 0.009 * back), Vector3(-1.5 * lift, 0.0, 3.0 * lift + 1.4 * back)]
	elif anim is LeverAnim:
		var swing := (anim as LeverAnim).lever_amount() * fx
		L["rack"] = [Vector3(0.0, 0.004, 0.010) * swing, Vector3(5.0, 0.0, -4.0) * swing]
	elif anim is MagAnim:
		var ch := (anim as MagAnim).charge_amount() * fx
		L["rack"] = [Vector3(0.0, 0.0, 0.01) * ch, Vector3(-3.0, 2.0, 2.0) * ch]
	if anim is SniperAnim or anim is LeverAnim:   # bolt and lever work move the whole rifle
		for i in 2:
			L["rack"][i] *= 1.0 + 3.0 * snap.feel.action_beat
	layers = L
	var gun := model_id if model_id != &"" else style
	var pos := HIP_POS.lerp(ads_pos(), _ads_t * (1.0 - 0.8 * rw)) + (HIP_SHIFT.get(gun, Vector3.ZERO) as Vector3) * (1.0 - _ads_t) * (1.0 - rw)
	var rot := Vector3.ZERO
	for key in L:
		pos += L[key][0]
		rot += L[key][1]
	# One hand holds it: cant the resting gun inwards. Roll the entire rig together, including the grips.
	rot += (HIP_TURN.get(gun, Vector3.ZERO) as Vector3) * (1.0 - _ads_t) * (1.0 - rw)
	# Recoil already rotates the camera. Keep the optical axis on its ray while banking.
	var lock := _ads_t * (1.0 - rw) * (1.0 - _draw)
	rot.x *= 1.0 - lock
	rot.y *= 1.0 - lock
	rot.z = lerpf(rot.z, (snap.rot.z * snap.feel.ads_roll - 5.0 * _pose_wall) * fx, lock)
	# While aimed the gun turns about its sight point, not about its own origin: the sight stays on the shot ray and most of
	# the kick goes straight back. Only `ads_show` of the lift and of the muzzle rise is left to see.
	var show := snap.feel.ads_show * lock * fx
	rot.x += (snap.rot.x + snap.heave_rot.x) * show
	rotation = Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z))
	var rest := sight_local()
	var sight := basis * rest
	pos.x = lerpf(pos.x, -sight.x, lock)
	pos.y = lerpf(pos.y, -sight.y, lock) + snap.pos.y * show
	pos.z += (rest.z - sight.z) * lock
	# Short sight housing dip. Collimator projection below keeps the dot on the shot ray.
	var tail := 1.0 - _entry_age
	pos += _entry_offset * (9.48148 * _entry_age * tail * tail * tail * lock * fx)
	if _throwing:
		var lower := smoothstep(0.0, 0.28, phase) * (1.0 - smoothstep(0.52, 1.0, phase))
		pos += Vector3(0.052, -0.108, 0.024) * lower * fx
		rotation.x -= 0.15 * lower * fx
	position = pos
	if optic == &"red_dot" and _collimator != null:
		var mount := _collimator.get_parent() as Node3D
		var optic_frame := transform * model.transform * _inst.transform * mount.transform
		Reflex.project(_collimator, optic_frame.affine_inverse().origin)
	arms.pose(self, anim, dt, reload_p * reload_time if reloading else -1.0, p)
	var holding := _throwing and phase < p.grenade.RELEASE
	if holding and _throw_model == null:
		_throw_model = preload("res://game/fx/grenade_visual.gd").held(arms.left)
	if _throw_model != null:
		_throw_model.visible = holding
	_update_scope(dt, reloading)

func is_scoped_view() -> bool:
	var holder := get_parent()
	if holder != null and holder.has_method("scoped"):
		return bool(holder.call("scoped"))
	return optic == &"scope" and _ads_t > 0.95

## Scope optic fully aimed: fade to the full-screen scope overlay and hide the gun; reloading, drawing or a hidden view drop it.
func _update_scope(dt: float, reloading: bool) -> void:
	if scope == null:
		return
	_scope_t += dt
	var want := visible and not reloading and not _throwing and _draw < 0.05 and is_scoped_view()
	_scope_a = move_toward(_scope_a, 1.0 if want else 0.0, dt * SCOPE_FADE)
	scope.apply(_scope_a, _scope_t)
	var show_gun := _scope_a < 0.5
	model.visible = show_gun
	arms.set_shown(show_gun)

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible and scope != null:
		_scope_a = 0.0
		scope.apply(0.0, _scope_t)
