extends Control

const CardDisplayScene = preload("res://src/combat/ui/card_display.tscn")
const UnitDisplayScene = preload("res://src/combat/ui/unit_display.tscn")

var manager: CombatManager

# Grid slots: Array[PanelContainer], index = row*3 + col
var _enemy_slots: Array = []
var _player_slots: Array = []

# Live unit display nodes keyed by unit id
var _unit_displays: Dictionary = {}

# Card display nodes (rebuilt on hand_changed)
var _card_displays: Array = []

@onready var mana_label: Label          = $MainLayout/TopBar/ManaArea/ManaLabel
@onready var phase_label: Label         = $MainLayout/TopBar/PhaseLabel
@onready var skip_btn: Button           = $MainLayout/TopBar/SkipBtn
@onready var enemy_grid: GridContainer  = $MainLayout/ContentArea/BattleArea/EnemySide/EnemyGrid
@onready var player_grid: GridContainer = $MainLayout/ContentArea/BattleArea/PlayerSide/PlayerGrid
@onready var hand_row: HBoxContainer    = $MainLayout/HandArea/HandRow
@onready var log_label: Label           = $MainLayout/ContentArea/LogPanel/LogLabel
@onready var win_screen: Control        = $WinScreen
@onready var lose_screen: Control       = $LoseScreen
@onready var _overlay: Control          = $CombatOverlay

func _ready() -> void:
	manager = CombatManager.new()
	add_child(manager)

	manager.mana_changed.connect(_on_mana_changed)
	manager.phase_changed.connect(_on_phase_changed)
	manager.hand_changed.connect(_rebuild_hand)
	manager.units_changed.connect(_refresh_all_units)
	manager.log_message.connect(_append_log)
	manager.combat_ended.connect(_on_combat_ended)

	skip_btn.pressed.connect(func(): manager.skip_action())
	win_screen.visible = false
	lose_screen.visible = false

	_build_grid_slots()
	manager.setup()
	_place_unit_displays()
	_on_mana_changed(0, CombatManager.MANA_THRESHOLD)
	_on_phase_changed("ticking")

# ── Grid construction ─────────────────────────────────────────────────────────

const SLOT_SIZE := Vector2(118, 118)  # increase here to make grids larger

func _build_grid_slots() -> void:
	_enemy_slots.clear()
	_player_slots.clear()
	for row in range(3):
		for col in range(3):
			var es = _make_slot(Vector2i(row, col), true)
			enemy_grid.add_child(es)
			_enemy_slots.append(es)
			var ps = _make_slot(Vector2i(row, col), false)
			player_grid.add_child(ps)
			_player_slots.append(ps)

func _make_slot(pos: Vector2i, is_enemy: bool) -> PanelContainer:
	var slot = PanelContainer.new()
	slot.custom_minimum_size = SLOT_SIZE
	slot.set_meta("grid_pos", pos)
	slot.set_meta("is_enemy", is_enemy)
	_reset_slot_style(slot)
	slot.gui_input.connect(_on_slot_input.bind(slot))
	return slot

func _reset_slot_style(slot: PanelContainer) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.11)
	sb.border_color = Color(0.18, 0.18, 0.25)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	slot.add_theme_stylebox_override("panel", sb)

func _place_unit_displays() -> void:
	for enemy in manager.enemies:
		var idx = enemy.grid_pos.x * 3 + enemy.grid_pos.y
		var d = UnitDisplayScene.instantiate() as PanelContainer
		_enemy_slots[idx].add_child(d)
		d.setup(enemy)
		d.unit_clicked.connect(_on_unit_clicked.bind(enemy))
		d.on_card_dropped = _on_card_dropped_on_unit
		_unit_displays[enemy.id] = d

	for bunny in manager.bunnies:
		var idx = bunny.grid_pos.x * 3 + bunny.grid_pos.y
		var d = UnitDisplayScene.instantiate() as PanelContainer
		_player_slots[idx].add_child(d)
		d.setup(bunny)
		d.unit_clicked.connect(_on_unit_clicked.bind(bunny))
		d.on_card_dropped = _on_card_dropped_on_unit
		_unit_displays[bunny.id] = d

# ── Drag-and-drop card delivery ───────────────────────────────────────────────

func _on_card_dropped_on_unit(card: CardData, target: UnitData) -> void:
	manager.play_card_with_target(card, target)
	_clear_target_highlights()
	_update_hand_playability()

# ── Slot click (click-to-target flow) ────────────────────────────────────────

func _on_slot_input(event: InputEvent, slot: PanelContainer) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if manager.phase != CombatManager.Phase.TARGETING:
		return
	var pos: Vector2i = slot.get_meta("grid_pos")
	var is_enemy: bool = slot.get_meta("is_enemy")
	var unit = manager.get_unit_at(pos, is_enemy)
	if unit == null or unit.is_dead():
		return
	var card = manager.selected_card
	if card == null:
		return
	if card.targets_enemy() != is_enemy:
		return
	manager.confirm_target(unit)

func _on_unit_clicked(unit: UnitData) -> void:
	if manager.phase != CombatManager.Phase.TARGETING:
		return
	var card = manager.selected_card
	if card == null or unit.is_dead():
		return
	if card.targets_enemy() != unit.is_enemy:
		return
	manager.confirm_target(unit)

# ── Hand ──────────────────────────────────────────────────────────────────────

func _rebuild_hand() -> void:
	for child in hand_row.get_children():
		child.queue_free()
	_card_displays.clear()

	var is_action_phase = manager.phase in [
		CombatManager.Phase.PLAYER_CAN_ACT, CombatManager.Phase.TARGETING
	]

	for card in manager.hand:
		var d = CardDisplayScene.instantiate()
		hand_row.add_child(d)
		d.setup(card)
		d.set_affordable(manager.mana >= card.mana_cost)
		d.set_playable(is_action_phase)
		d.card_clicked.connect(_on_card_clicked.bind(card))
		d.drag_started.connect(_on_card_drag_started)
		_card_displays.append(d)

func _on_card_clicked(card: CardData) -> void:
	# Click on already-selected card cancels targeting
	if manager.phase == CombatManager.Phase.TARGETING and manager.selected_card == card:
		manager.cancel_targeting()
		return
	for d in _card_displays:
		d.set_highlighted(false)
	_clear_target_highlights()
	manager.try_play_card(card)
	if manager.phase == CombatManager.Phase.TARGETING:
		for d in _card_displays:
			if d.card_data == card:
				d.set_highlighted(true)
		_highlight_valid_targets(card)
		_overlay.start_arc_target(_card_display_center(card))

func _on_card_drag_started(card: CardData) -> void:
	_clear_target_highlights()
	_highlight_valid_targets(card)
	_overlay.start_arc_drag(_card_display_center(card))

func _update_hand_playability() -> void:
	var is_action = manager.phase in [
		CombatManager.Phase.PLAYER_CAN_ACT, CombatManager.Phase.TARGETING
	]
	for d in _card_displays:
		d.set_playable(is_action)
		d.set_affordable(manager.mana >= d.card_data.mana_cost)

# ── Targeting highlights ──────────────────────────────────────────────────────

func _highlight_valid_targets(card: CardData) -> void:
	var is_enemy_target = card.targets_enemy()
	# For SELF/ALL_*, still show the relevant side
	if card.target_type == CardData.TargetType.SELF:
		is_enemy_target = false
	elif card.target_type == CardData.TargetType.ALL_ALLIES:
		is_enemy_target = false

	var slots = _enemy_slots if is_enemy_target else _player_slots
	for slot in slots:
		var pos: Vector2i = slot.get_meta("grid_pos")
		var unit = manager.get_unit_at(pos, is_enemy_target)
		if unit and not unit.is_dead():
			_set_slot_highlighted(slot, true)

func _clear_target_highlights() -> void:
	for slot in _enemy_slots + _player_slots:
		_reset_slot_style(slot)
	for d in _unit_displays.values():
		d.set_targeted(false)

func _set_slot_highlighted(slot: PanelContainer, on: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(3)
	if on:
		sb.bg_color = Color(0.12, 0.1, 0.08)
		sb.border_color = Color(1.0, 0.55, 0.2)
		sb.set_border_width_all(2)
	else:
		sb.bg_color = Color(0.08, 0.08, 0.11)
		sb.border_color = Color(0.18, 0.18, 0.25)
		sb.set_border_width_all(1)
	slot.add_theme_stylebox_override("panel", sb)

# ── Unit refresh ──────────────────────────────────────────────────────────────

func _refresh_all_units() -> void:
	for d in _unit_displays.values():
		d.refresh()

# ── Mana / phase display ──────────────────────────────────────────────────────

func _on_mana_changed(current: int, threshold: int) -> void:
	var filled = mini(current, threshold)
	var bar = ""
	for i in range(threshold):
		bar += "■" if i < filled else "□"
	var extra = " +%d" % (current - threshold) if current > threshold else ""
	mana_label.text = "MANA  %s  %d/%d%s" % [bar, current, threshold, extra]
	for d in _card_displays:
		d.set_affordable(current >= d.card_data.mana_cost)

func _card_display_center(card: CardData) -> Vector2:
	for d in _card_displays:
		if d.card_data == card:
			return d.global_position + d.size * 0.5
	return get_viewport().get_visible_rect().size * 0.5

func _on_phase_changed(phase_name: String) -> void:
	if phase_name != "targeting":
		_overlay.stop_arc()
	var is_action = phase_name in ["player_can_act", "targeting"]
	for d in _card_displays:
		d.set_playable(is_action)

	match phase_name:
		"ticking":
			phase_label.text = "⏳ TICKING"
			phase_label.modulate = Color(0.65, 0.65, 0.65)
			skip_btn.visible = false
			_clear_target_highlights()
			for d in _card_displays:
				d.set_highlighted(false)
		"player_can_act":
			phase_label.text = "▶ YOUR TURN"
			phase_label.modulate = Color(0.9, 1.0, 0.5)
			skip_btn.visible = true
		"targeting":
			phase_label.text = "🎯 SELECT TARGET  (click card again to cancel)"
			phase_label.modulate = Color(1.0, 0.7, 0.3)
			skip_btn.visible = false
		"game_over":
			phase_label.text = "— GAME OVER —"
			phase_label.modulate = Color(0.75, 0.75, 0.75)
			skip_btn.visible = false
			_clear_target_highlights()

# ── Win / Lose ────────────────────────────────────────────────────────────────

func _on_combat_ended(player_won: bool) -> void:
	_refresh_all_units()
	if player_won:
		win_screen.visible = true
	else:
		lose_screen.visible = true

func _on_back_to_menu() -> void:
	CombatManager.test_mode = ""
	manager._tick_timer.stop()
	get_tree().change_scene_to_file("res://src/menus/debug_menu.tscn")

# ── Log ───────────────────────────────────────────────────────────────────────

func _append_log(text: String) -> void:
	var lines = log_label.text.split("\n") if log_label.text != "" else []
	lines.append(text)
	if lines.size() > 6:
		lines = lines.slice(lines.size() - 6)
	log_label.text = "\n".join(lines)
