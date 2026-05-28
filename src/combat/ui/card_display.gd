## Card widget shown in the shared hand row.
extends PanelContainer

signal card_clicked(card: CardData)

var card_data: CardData = null
var _highlighted: bool = false

const OWNER_COLORS: Dictionary = {
	"bunny_a": Color(0.85, 0.55, 0.55),
	"bunny_b": Color(0.55, 0.55, 0.9),
	"bunny_c": Color(0.55, 0.85, 0.55),
}

@onready var owner_strip: ColorRect = $OwnerStrip
@onready var name_label: Label = $VBox/TopRow/NameLabel
@onready var mana_label: Label = $VBox/TopRow/ManaLabel
@onready var consumable_label: Label = $VBox/TopRow/ConsumableLabel
@onready var tags_label: Label = $VBox/TagsLabel
@onready var desc_label: Label = $VBox/DescLabel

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
	mana_label.modulate = Color.WHITE if can_afford else Color(0.6, 0.4, 0.4)

func _apply_style() -> void:
	var sb = StyleBoxFlat.new()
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

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card_clicked.emit(card_data)
