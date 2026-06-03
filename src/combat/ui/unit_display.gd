## Wildfrost-style unit card for a 3x3 grid slot.
## Layout: portrait (top, fills space) → name banner → effect text → badge row.
## Left badge  = ATK intent value (enemies) / current shield (bunnies)
## Center badge = counter / timer
## Right badge  = current HP
extends PanelContainer

signal unit_clicked(unit: UnitData)

var unit_data: UnitData = null
var _is_targeted: bool = false
var _swap_selected: bool = false  # true when this unit is the FIRST pick in a two-step Swap
var _drag_hover: bool = false   # true while a valid card hovers over this unit

## Set by combat.gd: called when a card is drag-dropped onto this unit.
## Signature: func(card: CardData, target: UnitData)
var on_card_dropped: Callable

# ── Animation state ───────────────────────────────────────────────────────────
var _last_hp: int = -1           # -1 = not yet initialized; used to detect damage in refresh()
var _last_counter: int = -1      # used to detect counter reaching 0 in refresh()
var _attack_tween: Tween = null
var _hit_tween: Tween = null
var _ctr_tween: Tween = null

@onready var portrait: ColorRect          = $VBox/Portrait
@onready var name_label: Label            = $VBox/NameBanner/NameLabel
@onready var effect_label: Label          = $VBox/EffectLabel
@onready var atk_badge: PanelContainer    = $VBox/BottomRow/AtkBadge
@onready var atk_label: Label             = $VBox/BottomRow/AtkBadge/AtkLabel
@onready var ctr_badge: PanelContainer    = $VBox/BottomRow/CtrBadge
@onready var ctr_label: Label             = $VBox/BottomRow/CtrBadge/CtrLabel
@onready var hp_badge: PanelContainer     = $VBox/BottomRow/HPBadge
@onready var hp_label: Label              = $VBox/BottomRow/HPBadge/HPLabel
@onready var shield_badge: PanelContainer = $ShieldOverlay/ShieldBadge
@onready var shield_label: Label          = $ShieldOverlay/ShieldBadge/ShieldLabel

func _ready() -> void:
	# Name banner — dark strip separating portrait from effect text
	var name_sb := StyleBoxFlat.new()
	name_sb.bg_color = Color(0.06, 0.06, 0.10, 0.93)
	name_sb.content_margin_left   = 2.0
	name_sb.content_margin_right  = 2.0
	name_sb.content_margin_top    = 1.0
	name_sb.content_margin_bottom = 1.0
	$VBox/NameBanner.add_theme_stylebox_override("panel", name_sb)

	# Persistent badge colors (ATK badge color is set per-unit in setup)
	_style_badge(ctr_badge,    Color(0.22, 0.22, 0.38))   # dark blue-gray — timer
	_style_badge(hp_badge,     Color(0.18, 0.52, 0.22))   # green — HP
	_style_badge(shield_badge, Color(0.25, 0.50, 0.90))   # blue — shield overlay
	# Make the shield badge a circle
	var shield_sb := shield_badge.get_theme_stylebox("panel") as StyleBoxFlat
	if shield_sb:
		shield_sb.set_corner_radius_all(16)

func _style_badge(panel: PanelContainer, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(15)
	sb.content_margin_left   = 2.0
	sb.content_margin_right  = 2.0
	sb.content_margin_top    = 2.0
	sb.content_margin_bottom = 2.0
	panel.add_theme_stylebox_override("panel", sb)

func setup(data: UnitData) -> void:
	unit_data = data
	portrait.color = data.color
	_style_badge(atk_badge, Color(0.72, 0.22, 0.22))   # always red
	refresh()

func refresh() -> void:
	if unit_data == null:
		return

	# Detect whether HP dropped since the last refresh (= unit was hit)
	var just_hit := _last_hp > 0 and unit_data.current_hp < _last_hp
	_last_hp = unit_data.current_hp

	name_label.text = unit_data.unit_name

	# Counter badge — flash when it hits 0
	var counter_hit_zero := unit_data.current_counter == 0 and _last_counter > 0
	_last_counter = unit_data.current_counter
	ctr_label.text = str(unit_data.current_counter)
	ctr_badge.tooltip_text = "%d / %d" % [unit_data.current_counter, unit_data.max_counter]
	if counter_hit_zero:
		_play_counter_ready()

	# HP badge — turns red when critically low (≤ 25%)
	hp_label.text = str(unit_data.current_hp)
	hp_badge.tooltip_text = "%d / %d" % [unit_data.current_hp, unit_data.max_hp]
	if unit_data.current_hp <= unit_data.max_hp / 4:
		_style_badge(hp_badge, Color(0.78, 0.18, 0.18))
	else:
		_style_badge(hp_badge, Color(0.18, 0.52, 0.22))

	# ATK/Shield badge + effect text
	if unit_data.is_enemy:
		var intent = unit_data.current_intent()
		var dmg: int = intent.get("value", 0)
		atk_label.text = str(dmg) if dmg > 0 else "?"
		effect_label.text = intent.get("label", "")
	else:
		# ATK badge always shows the unit's base attack value
		atk_label.text = str(unit_data.attack)
		var parts: Array = []
		if unit_data.weakness > 0:
			parts.append("WEAK×%d" % unit_data.weakness)
		effect_label.text = " ".join(parts)

	# Shield circle — shown on all units when they have shield
	shield_badge.visible = unit_data.shield > 0
	if unit_data.shield > 0:
		shield_label.text = str(unit_data.shield)

	# Modulate: hit flash overrides normal; otherwise grey for dead, white for alive
	if just_hit:
		play_hit_animation()
	elif unit_data.is_dead():
		modulate = Color(0.35, 0.35, 0.35)
	else:
		modulate = Color.WHITE

# ── Counter-ready flash (counter just hit 0, attack incoming) ────────────────

func _play_counter_ready() -> void:
	if _ctr_tween and _ctr_tween.is_valid():
		_ctr_tween.kill()
	# Snap to bright yellow-white and oversized, then ease back
	ctr_badge.modulate = Color(2.4, 1.8, 0.2)
	ctr_badge.scale = Vector2(1.45, 1.45)
	_ctr_tween = create_tween()
	_ctr_tween.set_parallel(true)
	_ctr_tween.set_ease(Tween.EASE_OUT)
	_ctr_tween.set_trans(Tween.TRANS_BACK)
	_ctr_tween.tween_property(ctr_badge, "modulate", Color.WHITE, 0.38)
	_ctr_tween.tween_property(ctr_badge, "scale",    Vector2.ONE,  0.28)

# ── Attack animation (played on the attacker before damage lands) ─────────────

func play_attack_animation() -> void:
	if _attack_tween and _attack_tween.is_valid():
		_attack_tween.kill()
	scale = Vector2.ONE

	# Windup — compress horizontally, stretch vertically (coiling up)
	_attack_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_attack_tween.tween_property(self, "scale", Vector2(0.88, 1.14), 0.14)
	await _attack_tween.finished

	# Strike — burst outward (punch forward)
	_attack_tween = create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_attack_tween.tween_property(self, "scale", Vector2(1.22, 0.84), 0.10)
	await _attack_tween.finished

	# Settle — spring back with a little elastic bounce
	_attack_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	_attack_tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.30)
	await _attack_tween.finished

# ── Hit animation (played on the target when refresh detects HP drop) ─────────

func play_hit_animation() -> void:
	if _hit_tween and _hit_tween.is_valid():
		_hit_tween.kill()
	# Flash bright red, then fade to the correct final colour
	modulate = Color(1.6, 0.4, 0.4)
	var final_color := Color(0.35, 0.35, 0.35) if unit_data.is_dead() else Color.WHITE
	_hit_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_hit_tween.tween_property(self, "modulate", final_color, 0.45)

# ── Drag-and-drop target ──────────────────────────────────────────────────────

func _can_drop_data(at_pos: Vector2, data: Variant) -> bool:
	var valid := _check_drop_valid(data)
	if valid != _drag_hover:
		_drag_hover = valid
		_apply_style()
	return valid

func _drop_data(at_pos: Vector2, data: Variant) -> void:
	_drag_hover = false
	_apply_style()
	if _check_drop_valid(data) and on_card_dropped.is_valid():
		on_card_dropped.call(data as CardData, unit_data)

func _check_drop_valid(data: Variant) -> bool:
	if not (data is CardData) or unit_data == null or unit_data.is_dead():
		return false
	var card := data as CardData
	match card.target_type:
		CardData.TargetType.SELF:
			return not unit_data.is_enemy and unit_data.id == card.owner_id
		CardData.TargetType.ALL_ENEMIES:
			return unit_data.is_enemy
		CardData.TargetType.ALL_ALLIES:
			return not unit_data.is_enemy
		_:
			return card.targets_enemy() == unit_data.is_enemy

# ── Click ─────────────────────────────────────────────────────────────────────

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		unit_clicked.emit(unit_data)

# ── Outer card style (hover / targeting / drag-over states) ──────────────────

func set_targeted(on: bool) -> void:
	_is_targeted = on
	_apply_style()

## Gold-teal border: marks the first unit chosen in a two-step Swap.
func set_swap_selected(on: bool) -> void:
	_swap_selected = on
	_apply_style()

func _apply_style(hovering: bool = false) -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(3)
	if _drag_hover:
		sb.bg_color = Color(0.1, 0.2, 0.1)
		sb.border_color = Color(0.3, 1.0, 0.4)
		sb.set_border_width_all(3)
	elif _swap_selected:
		sb.bg_color = Color(0.08, 0.18, 0.18)
		sb.border_color = Color(0.25, 1.0, 0.82)   # bright teal — "this unit is chosen, pick its partner"
		sb.set_border_width_all(3)
	elif _is_targeted:
		sb.bg_color = Color(0.18, 0.12, 0.12)
		sb.border_color = Color(1.0, 0.35, 0.35)
		sb.set_border_width_all(3)
	elif hovering:
		sb.bg_color = Color(0.14, 0.14, 0.2)
		sb.border_color = Color(0.7, 0.7, 0.9)
		sb.set_border_width_all(2)
	else:
		sb.bg_color = Color(0.1, 0.1, 0.14)
		sb.border_color = Color(0.25, 0.25, 0.35)
		sb.set_border_width_all(1)
	add_theme_stylebox_override("panel", sb)

func _on_mouse_entered() -> void:
	if not _is_targeted and not _drag_hover:
		_apply_style(true)

func _on_mouse_exited_handler() -> void:
	if _drag_hover:
		_drag_hover = false
	if not _is_targeted:
		_apply_style(false)
