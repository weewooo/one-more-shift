class_name HudFeedback
extends CanvasLayer
## Damage feedback layered over the world, under the menus: red edge flash on damage, pulsing low-HP vignette with a
## washed-out tint, death fade + "YOU DIED", and the grenade icon (radial cooldown, flash when ready) beside the
## health bar. Driven by Events (player_damaged, health_changed, player_died, grenade_cooldown).
## `flash_reduction` removes pulsing and shrinks flashes. State is plain fields so tests can drive it without rendering.

const LOW_HP := 0.3
const HUD_PATH := "res://game/ui/hud.gd"   # loaded lazily: hud.gd uses the Events autoload, which does not compile in `-s` test runs
const DEATH_FADE := 0.9
const RED_MOST := 0.38     ## all red edges together, at the very border. The middle of the picture always stays clear
const CLEAR := 0.68        ## share of the way from the middle to the border without any red

var flash := 0.0            ## damage edge flash 0..1 (decays)
var ready_flash := 0.0      ## ring pulse when the grenade cooldown ends
var worn := 0.0             ## 0..1, many hits in a row: each new flash is weaker, a crowd must not paint the screen
var low := 0.0              ## 0 healthy .. 1 nearly dead (pulse driver)
var dead := false
var quiet := false          ## a death that only ends a round (duel): the mode says it, the picture stays half visible
var death_t := 0.0
var fade_after := 0.0
var fade_time := DEATH_FADE
var hp := 100.0
var hp_max := 100.0
var grenade_remaining := 0.0
var grenade_total := 0.0
var _t := 0.0
var _effects: CanvasLayer
var _edge: TextureRect
var _low_edge: TextureRect
var _wash: ColorRect
var _fade: ColorRect
var _text: Label
var _icon: Control

func _ready() -> void:
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The damage tint belongs over the world, below health, ammunition and the reticle.
	_effects = CanvasLayer.new()
	_effects.layer = 0
	add_child(_effects)
	visibility_changed.connect(func() -> void: _effects.visible = visible)
	var tex := _vignette_texture()
	_wash = ColorRect.new()
	_wash.color = Color(0.55, 0.57, 0.62, 0.0)
	_wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_effects.add_child(_wash)
	_low_edge = _edge_rect(tex, Color(0.55, 0.0, 0.02))
	_edge = _edge_rect(tex, Color(1.0, 0.05, 0.03))
	_icon = Control.new()
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.draw.connect(_draw_icon)
	add_child(_icon)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_text = UiStyle.heading("YOU DIED", 84)
	_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.modulate = Color(1, 0.35, 0.3, 0.0)
	add_child(_text)
	var ev := get_node("/root/Events")   # looked up by path: autoloads are not compile-time visible to headless test scripts
	ev.player_damaged.connect(on_damaged)
	ev.health_changed.connect(on_health)
	ev.player_died.connect(on_died)
	ev.grenade_cooldown.connect(on_grenade_cooldown)

func _edge_rect(tex: Texture2D, col: Color) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.self_modulate = Color(col.r, col.g, col.b, 0.0)
	_effects.add_child(r)
	return r

## White radial gradient: transparent centre, opaque edge. Tinted per rect with self_modulate.
static func _vignette_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, CLEAR, 0.86, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0.20), Color(1, 1, 1, 1)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 256
	t.height = 256
	return t

static func reduced() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var gs: Node = tree.root.get_node_or_null("GameSettings") if tree != null else null
	return gs != null and gs.get_value(&"flash_reduction") == true

# ---------- event handlers (public: tests call them directly) ----------
func on_damaged(amount: float, _info: Dictionary = {}) -> void:
	if dead:
		return
	var strength := clampf(0.35 + amount / 45.0, 0.35, 1.0)
	flash = maxf(flash, strength * lerpf(1.0, 0.4, worn) * (0.45 if reduced() else 1.0))
	worn = minf(1.0, worn + 0.3)

func on_health(cur: float, maximum: float) -> void:
	hp = cur
	hp_max = maxf(maximum, 1.0)
	var frac := clampf(cur / hp_max, 0.0, 1.0)
	low = clampf((LOW_HP - frac) / LOW_HP, 0.0, 1.0) if cur > 0.0 else 0.0
	if cur > 0.0 and dead:   # respawn / revive
		dead = false
		death_t = 0.0

func on_died() -> void:
	dead = true
	death_t = -fade_after           # the black waits for the stop moment (fx/juice_stop.gd)
	low = 0.0

func on_grenade_cooldown(remaining: float, total: float) -> void:
	var was_cooling := grenade_remaining > 0.0
	grenade_remaining = maxf(remaining, 0.0)
	grenade_total = maxf(total, 0.001)
	if was_cooling and grenade_remaining <= 0.0:
		ready_flash = 1.0

# ---------- per frame ----------
func _process(dt: float) -> void:
	tick(dt)

func tick(dt: float) -> void:
	_t += dt
	flash = maxf(0.0, flash - dt * 2.4)
	worn = maxf(0.0, worn - dt * 0.45)
	ready_flash = maxf(0.0, ready_flash - dt * 1.6)
	if dead:
		death_t += dt
	if _edge == null:
		return
	var pulse := 0.0
	if low > 0.0 and not dead:
		pulse = 0.5 + 0.5 * sin(_t * lerpf(4.5, 8.0, low)) if not reduced() else 0.35
	var low_a := low * (0.20 + 0.18 * pulse)
	_low_edge.self_modulate.a = low_a
	_edge.self_modulate = Color(1.0, 0.05, 0.03, minf(flash * 0.38, maxf(0.0, RED_MOST - low_a)))
	_wash.color.a = low * (0.10 if reduced() else 0.13) + (0.25 if dead else 0.0) * clampf(death_t / fade_time, 0.0, 1.0)
	var f := clampf(death_t / fade_time, 0.0, 1.0) if dead else 0.0
	_fade.color.a = f * (0.5 if quiet else 0.88)
	_text.modulate.a = 0.0 if quiet else clampf((f - 0.35) / 0.65, 0.0, 1.0)
	_icon.queue_redraw()

# ---------- grenade icon ----------
func _draw_icon() -> void:
	if dead or no_grenade(get_tree()) or get_tree().has_meta(&"oms_survival"):   # the zombie HUD draws its own with a count
		return
	var k := clampf(_icon.size.y / 1080.0, 0.6, 3.0) * float(_hud_scale())
	var c: Vector2 = (load(HUD_PATH) as GDScript).grenade_center(_icon.size, k)
	UiStyle.ability(_icon, c, k, &"grenade", grenade_remaining, grenade_total)
	if ready_flash > 0.0 and grenade_remaining <= 0.0 and not reduced():
		var r := maxf(7.0, 11.0 * k) + (1.0 - ready_flash) * 9.0 * k
		_icon.draw_arc(c, r, 0.0, TAU, 36, Color(UiStyle.TEXT, ready_flash * 0.75), maxf(1.5, 2.0 * k), true)

## A mode without grenades (duel) switched them off for its player.
static func no_grenade(tree: SceneTree) -> bool:
	var player := tree.get_first_node_in_group(&"player")
	var ability: Variant = player.get("grenade") if player != null else null
	return is_instance_valid(ability) and (ability as Node).has_meta(&"mode_off")

func _hud_scale() -> float:
	var gs := get_node_or_null("/root/GameSettings")
	return float(gs.get_value(&"hud_scale")) if gs != null else 1.0
