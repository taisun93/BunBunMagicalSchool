## Modal overlay that displays the contents of a deck/discard pile or the graveyard.
## Instantiated dynamically by combat.gd; closes itself via queue_free().
extends Control

const CardDisplayScene = preload("res://src/combat/ui/card_display.tscn")

@onready var _backdrop: ColorRect         = $Backdrop
@onready var _popup_panel: PanelContainer = $PopupPanel
@onready var _title_label: Label          = $PopupPanel/VBox/TitleRow/TitleLabel
@onready var _close_btn: Button           = $PopupPanel/VBox/TitleRow/CloseBtn
@onready var _scroll: ScrollContainer     = $PopupPanel/VBox/Scroll
@onready var _card_flow: HFlowContainer   = $PopupPanel/VBox/Scroll/CardFlow
@onready var _empty_label: Label          = $PopupPanel/VBox/EmptyLabel

func _ready() -> void:
	_close_btn.pressed.connect(close)
	_backdrop.gui_input.connect(_on_backdrop_input)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_style_panel()
	# Scale-in entrance animation (deferred so layout is computed first)
	_popup_panel.scale    = Vector2(0.90, 0.90)
	_popup_panel.modulate.a = 0.0
	call_deferred("_animate_in")

func _style_panel() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.09, 0.16)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.36, 0.32, 0.56)
	sb.set_corner_radius_all(6)
	sb.content_margin_left   = 14.0
	sb.content_margin_right  = 14.0
	sb.content_margin_top    = 10.0
	sb.content_margin_bottom = 12.0
	_popup_panel.add_theme_stylebox_override("panel", sb)

func _animate_in() -> void:
	_popup_panel.pivot_offset = _popup_panel.size * 0.5
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_popup_panel, "scale",       Vector2(1.0, 1.0), 0.20)
	tw.parallel().tween_property(_popup_panel, "modulate:a", 1.0,     0.15)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()

# ── Public API ────────────────────────────────────────────────────────────────

## Populate with a flat list of CardData objects (deck or discard).
func popup_cards(title: String, cards: Array) -> void:
	_title_label.text = title
	_clear_flow()
	var has := not cards.is_empty()
	_empty_label.visible = not has
	_scroll.visible      = has
	for card in cards:
		var d := CardDisplayScene.instantiate()
		_card_flow.add_child(d)
		d.setup(card)
		d.set_view_only(true)
		d.set_affordable(true)
		d.set_playable(true)

## Populate with dead UnitData objects (graveyard view).
func popup_units(title: String, units: Array) -> void:
	_title_label.text = title
	_clear_flow()
	var has := not units.is_empty()
	_empty_label.visible = not has
	_scroll.visible      = has
	for unit in units:
		_card_flow.add_child(_make_unit_card(unit))

func close() -> void:
	queue_free()

# ── Private helpers ───────────────────────────────────────────────────────────

func _clear_flow() -> void:
	for child in _card_flow.get_children():
		child.queue_free()

## Builds a small portrait card for a dead unit.
func _make_unit_card(unit: UnitData) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(100, 130)

	var sb := StyleBoxFlat.new()
	sb.bg_color = unit.color.darkened(0.42)
	sb.set_corner_radius_all(5)
	sb.set_border_width_all(2)
	sb.border_color = unit.color.darkened(0.15)
	sb.content_margin_left   = 6.0
	sb.content_margin_right  = 6.0
	sb.content_margin_top    = 8.0
	sb.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	panel.add_child(vbox)

	var skull := Label.new()
	skull.text = "☠"
	skull.add_theme_font_size_override("font_size", 36)
	skull.add_theme_color_override("font_color", Color(0.9, 0.85, 0.78, 0.88))
	skull.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skull.size_flags_vertical   = Control.SIZE_EXPAND_FILL
	skull.vertical_alignment    = VERTICAL_ALIGNMENT_CENTER
	vbox.add_child(skull)

	var name_lbl := Label.new()
	name_lbl.text = unit.unit_name
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", Color(0.88, 0.84, 0.80))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(name_lbl)

	var hp_lbl := Label.new()
	hp_lbl.text = "%d HP" % unit.max_hp
	hp_lbl.add_theme_font_size_override("font_size", 10)
	hp_lbl.add_theme_color_override("font_color", Color(0.62, 0.58, 0.55))
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hp_lbl)

	var side_lbl := Label.new()
	side_lbl.text = "Enemy" if unit.is_enemy else "Ally"
	side_lbl.add_theme_font_size_override("font_size", 9)
	side_lbl.add_theme_color_override("font_color",
		Color(0.85, 0.38, 0.38) if unit.is_enemy else Color(0.38, 0.75, 0.58))
	side_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(side_lbl)

	# Hover lift (no tween tracking needed — 130 ms, glitch-free in practice)
	panel.mouse_entered.connect(func():
		panel.pivot_offset = panel.size * 0.5
		panel.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)\
			.tween_property(panel, "scale", Vector2(1.08, 1.08), 0.13)
	)
	panel.mouse_exited.connect(func():
		panel.pivot_offset = panel.size * 0.5
		panel.create_tween().set_ease(Tween.EASE_OUT)\
			.tween_property(panel, "scale", Vector2(1.0, 1.0), 0.10)
	)

	return panel

func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()
