## Card widget shown in the shared hand row.
## Supports both click-to-select and drag-to-target.
extends PanelContainer

signal card_clicked(card: CardData)
signal drag_started(card: CardData)

var card_data: CardData = null
var _highlighted: bool = false
var _playable: bool = true   # false during non-action phases
var _affordable: bool = true # false when mana < cost
var _view_only: bool = false # true in pile-viewer popup — hover works, click/drag disabled
var _hover_tween: Tween = null

const OWNER_COLORS: Dictionary = {
	"bunny_a": Color(0.85, 0.55, 0.55),
	"bunny_b": Color(0.55, 0.55, 0.9),
	"bunny_c": Color(0.55, 0.85, 0.55),
}

@onready var owner_strip: ColorRect       = $OwnerStrip
@onready var name_label: Label            = $VBox/TopRow/NameLabel
@onready var mana_label: Label            = $VBox/TopRow/ManaLabel
@onready var consumable_label: Label      = $VBox/TopRow/ConsumableLabel
@onready var tags_label: Label            = $VBox/TagsLabel
@onready var desc_label: Label            = $VBox/DescLabel

func _ready() -> void:
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

func setup(data: CardData) -> void:
	card_data = data
	name_label.text = data.card_name
	mana_label.text = "◆%d" % data.mana_cost
	consumable_label.visible = data.consumable
	tags_label.text = " ".join(data.tags.map(func(t): return "[%s]" % t))
	desc_label.text = data.description
	if OWNER_COLORS.has(data.owner_id):
		owner_strip.color = OWNER_COLORS[data.owner_id]
	_apply_style()

func set_highlighted(on: bool) -> void:
	_highlighted = on
	_apply_style()

func set_affordable(can_afford: bool) -> void:
	_affordable = can_afford
	mana_label.modulate = Color.WHITE if can_afford else Color(0.65, 0.35, 0.35)

func set_playable(on: bool) -> void:
	_playable = on
	modulate = Color.WHITE if on else Color(0.6, 0.6, 0.6)
	if not on:
		_cancel_lift()   # snap back if phase changes while card is hovered

func set_view_only(on: bool) -> void:
	_view_only = on

# ── Drag ──────────────────────────────────────────────────────────────────────

func _get_drag_data(at_position: Vector2) -> Variant:
	if _view_only or not _playable or not _affordable or card_data == null:
		return null
	if card_data.is_swap():
		return null   # Swap needs two clicks; drag-and-drop not supported
	# Invisible 1×1 stub — suppresses Godot's default ghost preview.
	# The CombatOverlay draws the arc + custom cursor instead.
	var stub := Control.new()
	stub.custom_minimum_size = Vector2(1, 1)
	set_drag_preview(stub)
	drag_started.emit(card_data)
	return card_data

# ── Click (keeps working alongside drag) ─────────────────────────────────────

func _gui_input(event: InputEvent) -> void:
	if _view_only:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card_clicked.emit(card_data)

# ── Hover lift ───────────────────────────────────────────────────────────────

func _on_mouse_entered() -> void:
	if not _playable:
		return
	if _hover_tween:
		_hover_tween.kill()
	pivot_offset = Vector2(size.x * 0.5, size.y)   # scale upward from bottom edge
	_hover_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_hover_tween.tween_property(self, "scale", Vector2(1.08, 1.08), 0.13)

func _on_mouse_exited() -> void:
	_cancel_lift()

func _cancel_lift() -> void:
	if _hover_tween:
		_hover_tween.kill()
	pivot_offset = Vector2(size.x * 0.5, size.y)
	_hover_tween = create_tween().set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.10)

# ── Style ─────────────────────────────────────────────────────────────────────

func _apply_style() -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(4)
	if _highlighted:
		sb.bg_color = Color(0.2, 0.2, 0.12)
		sb.border_color = Color(1.0, 1.0, 0.3)
		sb.set_border_width_all(3)
	elif card_data != null and card_data.consumable:
		sb.bg_color = Color(0.22, 0.18, 0.1)
		sb.border_color = Color(0.9, 0.75, 0.2)
		sb.set_border_width_all(2)
	else:
		sb.bg_color = Color(0.12, 0.12, 0.18)
		sb.border_color = Color(0.35, 0.35, 0.5)
		sb.set_border_width_all(1)
	add_theme_stylebox_override("panel", sb)
