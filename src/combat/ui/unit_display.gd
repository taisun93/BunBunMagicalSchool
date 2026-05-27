extends PanelContainer

signal unit_clicked(unit: UnitData)

var unit_data: UnitData = null

@onready var portrait: ColorRect = $VBox/Portrait
@onready var name_label: Label = $VBox/NameLabel
@onready var hp_label: Label = $VBox/HPLabel
@onready var counter_label: Label = $VBox/CounterLabel
@onready var shield_label: Label = $VBox/ShieldLabel
@onready var intent_label: Label = $VBox/IntentLabel
@onready var status_label: Label = $VBox/StatusLabel

func setup(data: UnitData) -> void:
	unit_data = data
	portrait.color = data.color
	refresh()

func refresh() -> void:
	if unit_data == null:
		return
	name_label.text = unit_data.unit_name
	hp_label.text = "HP: %d/%d" % [unit_data.current_hp, unit_data.max_hp]
	counter_label.text = "CTR: %d" % unit_data.current_counter

	# Shield
	shield_label.visible = unit_data.shield > 0
	shield_label.text = "🛡 %d" % unit_data.shield

	# Weakness
	var status_parts = []
	if unit_data.weakness > 0:
		status_parts.append("WEAK×%d" % unit_data.weakness)
	status_label.text = " ".join(status_parts)
	status_label.visible = not status_parts.is_empty()

	# Intent (enemies only)
	if intent_label:
		intent_label.visible = unit_data.is_enemy
		if unit_data.is_enemy and not unit_data.current_intent().is_empty():
			intent_label.text = "▶ %s" % unit_data.current_intent().get("label", "?")

	# Dim if dead
	modulate = Color(0.4, 0.4, 0.4) if unit_data.is_dead() else Color.WHITE

func set_targeted(on: bool) -> void:
	var sb = get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	if sb == null:
		return
	if on:
		sb.border_color = Color(1.0, 0.3, 0.3)
		sb.set_border_width_all(3)
	else:
		sb.border_color = Color(0.4, 0.4, 0.5)
		sb.set_border_width_all(1)
	add_theme_stylebox_override("panel", sb)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		unit_clicked.emit(unit_data)
