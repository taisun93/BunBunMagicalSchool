## Compact unit card for a 3x3 grid slot.
## Handles both click targeting and drag-and-drop card delivery.
extends PanelContainer

signal unit_clicked(unit: UnitData)

var unit_data: UnitData = null
var _is_targeted: bool = false
var _drag_hover: bool = false   # true while a valid card hovers over this unit

## Set by combat.gd: called when a card is drag-dropped onto this unit.
## Signature: func(card: CardData, target: UnitData)
var on_card_dropped: Callable

@onready var portrait: ColorRect  = $VBox/Portrait
@onready var name_label: Label    = $VBox/NameLabel
@onready var hp_label: Label      = $VBox/HPLabel
@onready var ctr_label: Label     = $VBox/CtrLabel
@onready var intent_label: Label  = $VBox/IntentLabel
@onready var status_label: Label  = $VBox/StatusLabel

func _ready() -> void:
	mouse_exited.connect(_on_mouse_exited_handler)

func setup(data: UnitData) -> void:
	unit_data = data
	portrait.color = data.color
	refresh()

func refresh() -> void:
	if unit_data == null:
		return
	name_label.text = unit_data.unit_name
	hp_label.text = "HP %d/%d" % [unit_data.current_hp, unit_data.max_hp]
	ctr_label.text = "⏱%d" % unit_data.current_counter

	var parts: Array = []
	if unit_data.shield > 0:
		parts.append("🛡%d" % unit_data.shield)
	if unit_data.weakness > 0:
		parts.append("WEAK×%d" % unit_data.weakness)
	status_label.text = " ".join(parts)
	status_label.visible = parts.size() > 0

	intent_label.visible = unit_data.is_enemy
	if unit_data.is_enemy and not unit_data.current_intent().is_empty():
		intent_label.text = unit_data.current_intent().get("label", "?")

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

# ── Style ─────────────────────────────────────────────────────────────────────

func set_targeted(on: bool) -> void:
	_is_targeted = on
	_apply_style()

func _apply_style(hovering: bool = false) -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(3)
	if _drag_hover:
		# A dragged card is hovering — green "ready to drop" highlight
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
	# Also clears drag_hover when cursor leaves (drag moved away)
	if _drag_hover:
		_drag_hover = false
	if not _is_targeted:
		_apply_style(false)
