## Wildfrost-style unit card for a 3x3 grid slot.
## Layout: portrait (top, fills space) → name banner → effect text → badge row.
## Left badge  = ATK intent value (enemies) / current shield (bunnies)
## Center badge = counter / timer
## Right badge  = current HP
extends PanelContainer

signal unit_clicked(unit: UnitData)

var unit_data: UnitData = null
var _is_targeted: bool = false
var _drag_hover: bool = false   # true while a valid card hovers over this unit

## Set by combat.gd: called when a card is drag-dropped onto this unit.
## Signature: func(card: CardData, target: UnitData)
var on_card_dropped: Callable

@onready var portrait: ColorRect          = $VBox/Portrait
@onready var name_label: Label            = $VBox/NameBanner/NameLabel
@onready var effect_label: Label          = $VBox/EffectLabel
@onready var atk_badge: PanelContainer    = $VBox/BottomRow/AtkBadge
@onready var atk_label: Label             = $VBox/BottomRow/AtkBadge/AtkLabel
@onready var ctr_badge: PanelContainer    = $VBox/BottomRow/CtrBadge
@onready var ctr_label: Label             = $VBox/BottomRow/CtrBadge/CtrLabel
@onready var hp_badge: PanelContainer     = $VBox/BottomRow/HPBadge
@onready var hp_label: Label              = $VBox/BottomRow/HPBadge/HPLabel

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
	_style_badge(ctr_badge, Color(0.22, 0.22, 0.38))   # dark blue-gray — timer
	_style_badge(hp_badge,  Color(0.18, 0.52, 0.22))   # green — HP

func _style_badge(panel: PanelContainer, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(15)   # half of 30px minimum size = circle
	sb.content_margin_left   = 2.0
	sb.content_margin_right  = 2.0
	sb.content_margin_top    = 2.0
	sb.content_margin_bottom = 2.0
	panel.add_theme_stylebox_override("panel", sb)

func setup(data: UnitData) -> void:
	unit_data = data
	portrait.color = data.color
	_style_badge(atk_badge, Color(0.72, 0.22, 0.22))   # always red — attack damage / shield
	refresh()

func refresh() -> void:
	if unit_data == null:
		return

	name_label.text = unit_data.unit_name

	# Counter badge — shows current countdown; tooltip reveals max
	ctr_label.text = str(unit_data.current_counter)
	ctr_badge.tooltip_text = "%d / %d" % [unit_data.current_counter, unit_data.max_counter]

	# HP badge — turns red when critically low (≤ 25%); tooltip reveals max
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
		atk_label.text = str(unit_data.shield)
		var parts: Array = []
		if unit_data.weakness > 0:
			parts.append("WEAK×%d" % unit_data.weakness)
		effect_label.text = " ".join(parts)

	modulate = Color(0.35, 0.35, 0.35) if unit_data.is_dead() else Color.WHITE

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

func _apply_style(hovering: bool = false) -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(3)
	if _drag_hover:
		sb.bg_color = Color(0.1, 0.2, 0.1)
		sb.border_color = Color(0.3, 1.0, 0.4)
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
