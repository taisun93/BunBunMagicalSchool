extends Control

const CardDisplayScene = preload("res://src/combat/ui/card_display.tscn")
const UnitDisplayScene = preload("res://src/combat/ui/unit_display.tscn")
const PilePopupScene   = preload("res://src/combat/ui/pile_popup.tscn")

var manager: CombatManager

# Grid slots: Array[PanelContainer], index = row*3 + col
var _enemy_slots: Array = []
var _player_slots: Array = []

# Live unit display nodes keyed by unit id
var _unit_displays: Dictionary = {}

# Card display nodes (rebuilt on hand_changed)
var _card_displays: Array = []

# Dead unit IDs already shown in graveyard (avoids full rebuild each units_changed)
var _grave_ids: Array = []

# Tracks the currently open pile popup so opening a new one closes the old one
var _active_popup: Node = null

@onready var phase_label: Label         = $MainLayout/TopBar/PhaseLabel
@onready var mana_label: Label          = $MainLayout/BottomBar/ManaSection/ManaLabel
@onready var skip_btn: Button           = $MainLayout/BottomBar/ManaSection/SkipBtn
@onready var enemy_grid: GridContainer  = $MainLayout/ContentArea/BattleArea/EnemySide/EnemyGrid
@onready var player_grid: GridContainer = $MainLayout/ContentArea/BattleArea/PlayerSide/PlayerGrid
@onready var hand_row: HBoxContainer    = $MainLayout/BottomBar/HandSection/HandRow
@onready var log_label: Label           = $MainLayout/ContentArea/LogPanel/LogLabel
@onready var win_screen: Control        = $WinScreen
@onready var lose_screen: Control       = $LoseScreen
@onready var _overlay: Control          = $CombatOverlay
@onready var _deck_card: PanelContainer    = $MainLayout/BottomBar/PilesSection/PilesHBox/DeckPile/DeckCard
@onready var _deck_count: Label            = $MainLayout/BottomBar/PilesSection/PilesHBox/DeckPile/DeckCard/DeckCount
@onready var _discard_card: PanelContainer = $MainLayout/BottomBar/PilesSection/PilesHBox/DiscardPile/DiscardCard
@onready var _discard_count: Label         = $MainLayout/BottomBar/PilesSection/PilesHBox/DiscardPile/DiscardCard/DiscardCount
@onready var _grave_row: HBoxContainer       = $MainLayout/BottomBar/GraveyardSection/GraveyardRow
@onready var _graveyard_section: VBoxContainer = $MainLayout/BottomBar/GraveyardSection

func _ready() -> void:
	manager = CombatManager.new()
	add_child(manager)

	manager.on_before_attack = _play_attack_animation
	manager.on_projectile    = _fire_projectile
	manager.mana_changed.connect(_on_mana_changed)
	manager.phase_changed.connect(_on_phase_changed)
	manager.hand_changed.connect(_rebuild_hand)
	manager.units_changed.connect(_refresh_all_units)
	manager.units_changed.connect(_refresh_graveyard)
	manager.units_swapped.connect(_on_units_swapped)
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
	_style_pile_card(_deck_card, Color(0.10, 0.12, 0.30))
	_style_pile_card(_discard_card, Color(0.28, 0.10, 0.10))
	_refresh_piles()
	_refresh_graveyard()
	_setup_pile_clicks()

# ── Grid construction ─────────────────────────────────────────────────────────

const SLOT_SIZE := Vector2(138, 138)  # increase here to make grids larger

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
	var owner := _card_owner(card)
	if owner:
		await _play_attack_animation(owner)
	await _maybe_aoe_animation(card, target)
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
	await _confirm_target_with_animation(card, unit)

func _on_unit_clicked(unit: UnitData) -> void:
	if manager.phase != CombatManager.Phase.TARGETING:
		return
	var card = manager.selected_card
	if card == null or unit.is_dead():
		return
	if card.targets_enemy() != unit.is_enemy:
		return
	await _confirm_target_with_animation(card, unit)

## Shared logic for both slot-click and unit-click targeting.
## Handles the swap two-step: first pick highlights, second pick animates + executes.
func _confirm_target_with_animation(card: CardData, unit: UnitData) -> void:
	var is_swap_first  := card.is_swap() and manager.swap_first == null
	var is_swap_second := card.is_swap() and manager.swap_first != null

	# Prevent swapping a unit with itself — ignore the click and stay in second-pick state
	if is_swap_second and unit == manager.swap_first:
		return

	# Clear the swap highlight before executing the second pick
	if is_swap_second:
		_clear_target_highlights()

	# Play owner jiggle for all cards EXCEPT the first pick of a swap
	if not is_swap_first:
		var owner := _card_owner(card)
		if owner:
			await _play_attack_animation(owner)

	await _maybe_aoe_animation(card, unit)
	manager.confirm_target(unit)
	# After first swap pick, phase_changed("targeting_swap_second") handles the highlight update.
	# After second swap pick (or any normal card), _on_phase_changed or units_swapped handles cleanup.

# ── Hand ──────────────────────────────────────────────────────────────────────

func _rebuild_hand() -> void:
	for child in hand_row.get_children():
		child.queue_free()
	_card_displays.clear()
	_refresh_piles()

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
	# Click on already-selected card cancels targeting (works for both normal and swap two-step)
	if manager.phase == CombatManager.Phase.TARGETING and manager.selected_card == card:
		manager.cancel_targeting()
		_clear_target_highlights()
		for d in _card_displays:
			d.set_highlighted(false)
		return
	for d in _card_displays:
		d.set_highlighted(false)
	_clear_target_highlights()

	# Auto-play cards (SELF / ALL_*): animate the caster before executing
	if not card.needs_targeting():
		var owner := _card_owner(card)
		if owner:
			await _play_attack_animation(owner)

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
		d.set_swap_selected(false)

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

# ── Attack animation helpers ──────────────────────────────────────────────────

## Called by CombatManager (with await) before each enemy attacks.
func _play_attack_animation(unit: UnitData) -> void:
	var d = _unit_displays.get(unit.id)
	if d == null:
		return
	await d.play_attack_animation()

## Plays a Sweep (row) or Pierce (col) beam animation before AoE damage resolves.
func _maybe_aoe_animation(card: CardData, target: UnitData) -> void:
	match card.target_type:
		CardData.TargetType.ROW_ENEMY:
			await _animate_aoe_band(target.grid_pos.x, true,  Color(1.0, 0.78, 0.18))
		CardData.TargetType.COL_ENEMY:
			await _animate_aoe_band(target.grid_pos.y, false, Color(0.28, 0.72, 1.0))

## Flashes a full-row (is_row=true) or full-column band over the enemy grid.
func _animate_aoe_band(index: int, is_row: bool, color: Color) -> void:
	var min_x := INF;  var max_x := -INF
	var min_y := INF;  var max_y := -INF
	for i in range(3):
		var idx := (index * 3 + i) if is_row else (i * 3 + index)
		if idx >= _enemy_slots.size():
			continue
		var slot := _enemy_slots[idx] as Control
		var gp   := slot.global_position
		min_x = minf(min_x, gp.x);  max_x = maxf(max_x, gp.x + slot.size.x)
		min_y = minf(min_y, gp.y);  max_y = maxf(max_y, gp.y + slot.size.y)
	if min_x == INF:
		return
	const PAD := 22.0
	var beam := ColorRect.new()
	beam.color = Color(color.r, color.g, color.b, 0.0)
	beam.global_position = Vector2(min_x - PAD, min_y - PAD)
	beam.size = Vector2(max_x - min_x + PAD * 2.0, max_y - min_y + PAD * 2.0)
	add_child(beam)
	var tw := create_tween()
	tw.tween_property(beam, "color:a", 0.70, 0.08)
	tw.tween_property(beam, "color:a", 0.0,  0.30)
	await tw.finished
	beam.queue_free()

## Spawns a small circle that travels from attacker to target, then resolves.
## Awaited by CombatManager so damage is applied only after the projectile lands.
func _fire_projectile(from: UnitData, to: UnitData) -> void:
	var from_d := _unit_displays.get(from.id) as Control
	var to_d   := _unit_displays.get(to.id)   as Control
	if from_d == null or to_d == null:
		return

	const R := 7.0
	var proj := Panel.new()
	var sb   := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.45, 0.15) if from.is_enemy else Color(0.35, 0.85, 1.0)
	sb.set_corner_radius_all(int(R))
	proj.add_theme_stylebox_override("panel", sb)
	proj.size = Vector2(R * 2.0, R * 2.0)
	add_child(proj)

	var half  := Vector2.ONE * R
	var start := from_d.global_position + from_d.size * 0.5 - half
	var dest  := to_d.global_position   + to_d.size   * 0.5 - half
	proj.global_position = start

	var tw := create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(proj, "global_position", dest, 0.28)
	await tw.finished
	proj.queue_free()

## Returns the UnitData for whichever bunny owns the given card.
func _card_owner(card: CardData) -> UnitData:
	for b in manager.bunnies:
		if b.id == card.owner_id:
			return b
	return null

# ── Unit refresh ──────────────────────────────────────────────────────────────

func _refresh_all_units() -> void:
	for d in _unit_displays.values():
		d.refresh()

## Called when a Swap card resolves. Reparents display nodes to their new grid slots
## and plays a brief flash to make the exchange obvious.
func _on_units_swapped(a: UnitData, b: UnitData) -> void:
	var da := _unit_displays.get(a.id) as Control
	var db := _unit_displays.get(b.id) as Control
	if da == null or db == null or da == db:
		return
	var slot_a := da.get_parent()
	var slot_b := db.get_parent()
	slot_a.remove_child(da)
	slot_b.remove_child(db)
	slot_a.add_child(db)
	slot_b.add_child(da)
	# Teal flash on both units to signal the swap
	for d: Control in [da, db]:
		var tw := d.create_tween()
		tw.tween_property(d, "modulate", Color(0.5, 2.0, 1.8), 0.07)
		tw.tween_property(d, "modulate", Color.WHITE, 0.28)

# ── Mana / phase display ──────────────────────────────────────────────────────

func _on_mana_changed(current: int, threshold: int) -> void:
	# First `threshold` slots use diamonds (◆/◇) to mark the action threshold.
	# Remaining slots up to MANA_MAX use squares (■/□) for banked mana.
	# A space between the two segments makes the boundary obvious.
	var max_mana := CombatManager.MANA_MAX
	var bar := ""
	for i in range(max_mana):
		var filled := i < current
		if i < threshold:
			bar += "◆" if filled else "◇"
		else:
			bar += "■" if filled else "□"
		if i == threshold - 1:
			bar += " "   # gap marking the threshold boundary
	mana_label.text = "%s  %d/%d" % [bar, current, max_mana]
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
	var is_action = phase_name in ["player_can_act", "targeting", "targeting_swap_second"]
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
		"targeting_swap_second":
			phase_label.text = "🔄 NOW SELECT THE SECOND UNIT  (click card again to cancel)"
			phase_label.modulate = Color(0.35, 1.0, 0.88)
			skip_btn.visible = false
			# Re-highlight valid ally targets for the second pick
			_highlight_valid_targets(manager.selected_card)
			# Mark the already-chosen unit with the distinct teal border (renamed to avoid shadowing loop var)
			if manager.swap_first:
				var swap_d = _unit_displays.get(manager.swap_first.id)
				if swap_d:
					swap_d.set_swap_selected(true)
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

# ── Deck / Discard / Graveyard ───────────────────────────────────────────────

func _style_pile_card(panel: PanelContainer, bg_color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.set_corner_radius_all(4)
	sb.set_border_width_all(2)
	sb.border_color = bg_color.lightened(0.2)
	panel.add_theme_stylebox_override("panel", sb)

func _refresh_piles() -> void:
	var total_deck := 0
	var total_discard := 0
	for b in manager.bunnies:
		total_deck += b.deck.size()
		total_discard += b.discard.size()
	_deck_count.text = str(total_deck)
	_discard_count.text = str(total_discard)

func _refresh_graveyard() -> void:
	for u in manager.bunnies + manager.enemies:
		if u.is_dead() and not _grave_ids.has(u.id):
			_grave_ids.append(u.id)
			_grave_row.add_child(_make_grave_portrait(u))

func _make_grave_portrait(unit: UnitData) -> Control:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 1)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(36, 48)
	panel.tooltip_text = unit.unit_name
	# PASS so click events propagate up to GraveyardSection (which opens the popup)
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxFlat.new()
	sb.bg_color = unit.color.darkened(0.45)
	sb.set_corner_radius_all(3)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.15, 0.12, 0.20)
	sb.content_margin_left = 0.0
	sb.content_margin_right = 0.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	panel.add_theme_stylebox_override("panel", sb)

	var skull := Label.new()
	skull.text = "☠"
	skull.add_theme_font_size_override("font_size", 16)
	skull.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85, 0.9))
	skull.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skull.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	skull.set_anchors_preset(Control.PRESET_FULL_RECT)
	skull.layout_mode = 1
	panel.add_child(skull)

	vbox.add_child(panel)

	var name_lbl := Label.new()
	name_lbl.text = unit.unit_name
	name_lbl.add_theme_font_size_override("font_size", 7)
	name_lbl.add_theme_color_override("font_color", Color(0.65, 0.62, 0.58))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.clip_contents = true
	name_lbl.custom_minimum_size = Vector2(36, 0)
	vbox.add_child(name_lbl)

	return vbox

# ── Pile click / popup ───────────────────────────────────────────────────────

func _setup_pile_clicks() -> void:
	# Pile cards are PanelContainers (mouse_filter=STOP by default) — gui_input works.
	_deck_card.mouse_default_cursor_shape    = Control.CURSOR_POINTING_HAND
	_discard_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_deck_card.gui_input.connect(_on_deck_input)
	_discard_card.gui_input.connect(_on_discard_input)

	# GraveyardSection is a VBoxContainer (IGNORE by default) — flip it to STOP so it
	# receives gui_input. Children use MOUSE_FILTER_PASS (set in _make_grave_portrait)
	# so clicks on portraits propagate up here.
	_graveyard_section.mouse_filter = Control.MOUSE_FILTER_STOP
	_graveyard_section.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_graveyard_section.gui_input.connect(_on_graveyard_input)

	# Subtle hover highlight for pile widgets
	for node: Control in [_deck_card, _discard_card, _graveyard_section]:
		node.mouse_entered.connect(func():
			node.create_tween().set_ease(Tween.EASE_OUT)\
				.tween_property(node, "modulate", Color(1.18, 1.18, 1.22), 0.12)
		)
		node.mouse_exited.connect(func():
			node.create_tween().set_ease(Tween.EASE_OUT)\
				.tween_property(node, "modulate", Color.WHITE, 0.12)
		)

func _on_deck_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cards: Array = []
		for b in manager.bunnies:
			cards.append_array(b.deck)
		_open_pile_popup("DECK", cards)

func _on_discard_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cards: Array = []
		for b in manager.bunnies:
			cards.append_array(b.discard)
		_open_pile_popup("DISCARD", cards)

func _on_graveyard_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var dead: Array = []
		for u in manager.bunnies + manager.enemies:
			if u.is_dead():
				dead.append(u)
		_open_grave_popup(dead)

func _open_pile_popup(title: String, cards: Array) -> void:
	_close_active_popup()
	var popup := PilePopupScene.instantiate()
	add_child(popup)
	popup.popup_cards(title, cards)
	_active_popup = popup
	popup.tree_exiting.connect(func(): if _active_popup == popup: _active_popup = null)

func _open_grave_popup(dead: Array) -> void:
	_close_active_popup()
	var popup := PilePopupScene.instantiate()
	add_child(popup)
	popup.popup_units("GRAVEYARD", dead)
	_active_popup = popup
	popup.tree_exiting.connect(func(): if _active_popup == popup: _active_popup = null)

func _close_active_popup() -> void:
	if is_instance_valid(_active_popup):
		_active_popup.queue_free()
	_active_popup = null

# ── Log ───────────────────────────────────────────────────────────────────────

func _append_log(text: String) -> void:
	var lines = log_label.text.split("\n") if log_label.text != "" else []
	lines.append(text)
	if lines.size() > 6:
		lines = lines.slice(lines.size() - 6)
	log_label.text = "\n".join(lines)
