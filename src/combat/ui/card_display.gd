extends PanelContainer

signal card_clicked(card: CardData)

var card_data: CardData = null

# Owner color map — set from combat scene
const OWNER_COLORS = {
	"bunny_a": Color(0.8, 0.5, 0.5),
	"bunny_b": Color(0.5, 0.5, 0.9),
	"bunny_c": Color(0.5, 0.8, 0.5),
}

@onready var name_label: Label = $VBox/NameRow/NameLabel
@onready var consumable_label: Label = $VBox/NameRow/ConsumableLabel
@onready var tags_label: Label = $VBox/TagsLabel
@onready var desc_label: Label = $VBox/DescLabel
@onready var owner_strip: ColorRect = $OwnerStrip

func setup(data: CardData) -> void:
	card_data = data
	name_label.text = data.card_name
	desc_label.text = data.description
	tags_label.text = " ".join(data.tags.map(func(t): return "[%s]" % t))
	consumable_label.visible = data.consumable
	consumable_label.text = "★"

	# Color the owner strip
	if OWNER_COLORS.has(data.owner_id):
		owner_strip.color = OWNER_COLORS[data.owner_id]

	# Consumable cards get a slightly different background
	if data.consumable:
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.25, 0.22, 0.15)
		sb.border_color = Color(0.9, 0.8, 0.2)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(4)
		add_theme_stylebox_override("panel", sb)
	else:
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.15, 0.15, 0.2)
		sb.border_color = Color(0.5, 0.5, 0.7)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		add_theme_stylebox_override("panel", sb)

func set_highlighted(on: bool) -> void:
	var sb = get_theme_stylebox("panel").duplicate()
	if on:
		sb.border_color = Color(1.0, 1.0, 0.3)
		sb.set_border_width_all(3)
	else:
		sb.set_border_width_all(1 if not card_data.consumable else 2)
	add_theme_stylebox_override("panel", sb)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card_clicked.emit(card_data)
