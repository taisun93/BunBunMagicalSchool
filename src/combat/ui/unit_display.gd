## Compact unit card for a 3x3 grid slot (~90×100px).
## Rebuilt by combat.gd when units change; doesn't hold live references.
extends PanelContainer

signal unit_clicked(unit: UnitData)

var unit_data: UnitData = null
var _is_targeted: bool = false

@onready var portrait: ColorRect = $VBox/Portrait
@onready var name_label: Label = $VBox/NameLabel
@onready var hp_label: Label = $VBox/HPLabel
@onready var ctr_label: Label = $VBox/CtrLabel
@onready var intent_label: Label = $VBox/IntentLabel   # enemies only
@onready var status_label: Label = $VBox/StatusLabel   # shield / weakness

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

	# Status line: shield and weakness
	var parts: Array = []
	if unit_data.shield > 0:
		parts.append("🛡%d" % unit_data.shield)
	if unit_data.weakness > 0:
		parts.append("WEAK×%d" % unit_data.weakness)
	status_label.text = " ".join(parts)
	status_label.visible = parts.size() > 0

	# Intent (enemies only)
	intent_label.visible = unit_data.is_enemy
	if unit_data.is_enemy and not unit_data.current_intent().is_empty():
		intent_label.text = unit_data.current_intent().get("label", "?")

	# Dim when dead
	modulate = Color(0.35, 0.35, 0.35) if unit_data.is_dead() else Color.WHITE

func set_targeted(on: bool) -> void:
	_is_targeted = on
	_apply_style()

func set_hover(on: bool) -> void:
	_apply_style(on)

func _apply_style(hovering: bool = false) -> void:
	var sb = StyleBoxFlat.new()
	sb.set_corner_radius_all(3)
	if _is_targeted:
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

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		unit_clicked.emit(unit_data)

func _on_mouse_entered() -> void:
	if not _is_targeted:
		_apply_style(true)

func _on_mouse_exited() -> void:
	if not _is_targeted:
		_apply_style(false)
