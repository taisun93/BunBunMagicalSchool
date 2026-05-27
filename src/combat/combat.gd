extends Control

const CardDisplayScene = preload("res://src/combat/ui/card_display.tscn")
const UnitDisplayScene = preload("res://src/combat/ui/unit_display.tscn")

var manager: CombatManager

@onready var enemy_row: HBoxContainer = $Layout/BoardArea/EnemyRow
@onready var bunny_row: HBoxContainer = $Layout/BoardArea/BunnyRow
@onready var hand_row: HBoxContainer = $Layout/HandArea/HandRow
@onready var end_turn_btn: Button = $Layout/UIArea/EndTurnBtn
@onready var beat_label: Label = $Layout/UIArea/BeatLabel
@onready var log_label: Label = $Layout/UIArea/LogLabel
@onready var phase_label: Label = $Layout/UIArea/PhaseLabel
@onready var win_screen: Control = $WinScreen
@onready var lose_screen: Control = $LoseScreen
@onready var cancel_btn: Button = $Layout/UIArea/CancelBtn

var _enemy_displays: Array = []
var _bunny_displays: Array = []
var _card_displays: Array = []

func _ready() -> void:
	manager = CombatManager.new()
	add_child(manager)

	manager.ui_log_label = log_label
	manager.ui_beat_label = beat_label
	manager.ui_win_screen = win_screen
	manager.ui_lose_screen = lose_screen

	manager.state_changed.connect(_on_state_changed)

	end_turn_btn.pressed.connect(_on_end_turn)
	cancel_btn.pressed.connect(_on_cancel)

	win_screen.visible = false
	lose_screen.visible = false
	cancel_btn.visible = false

	manager.setup()
	_build_unit_displays()
	_rebuild_hand()

# ── Build displays ────────────────────────────────────────────────────────────
func _build_unit_displays() -> void:
	# Enemies
	for child in enemy_row.get_children():
		child.queue_free()
	_enemy_displays.clear()

	for enemy in manager.enemies:
		var d = UnitDisplayScene.instantiate()
		enemy_row.add_child(d)
		d.setup(enemy)
		d.unit_clicked.connect(_on_enemy_clicked.bind(enemy))
		_enemy_displays.append(d)

	# Bunnies
	for child in bunny_row.get_children():
		child.queue_free()
	_bunny_displays.clear()

	for bunny in manager.bunnies:
		var d = UnitDisplayScene.instantiate()
		bunny_row.add_child(d)
		d.setup(bunny)
		d.unit_clicked.connect(_on_bunny_clicked.bind(bunny))
		_bunny_displays.append(d)

func _rebuild_hand() -> void:
	for child in hand_row.get_children():
		child.queue_free()
	_card_displays.clear()

	for card in manager.hand:
		var d = CardDisplayScene.instantiate()
		hand_row.add_child(d)
		d.setup(card)
		d.card_clicked.connect(_on_card_clicked.bind(card))
		_card_displays.append(d)

# ── Refresh ───────────────────────────────────────────────────────────────────
func _refresh_all_units() -> void:
	for d in _enemy_displays:
		d.refresh()
	for d in _bunny_displays:
		d.refresh()

func _clear_targeting_highlight() -> void:
	for d in _enemy_displays:
		d.set_targeted(false)
	for d in _bunny_displays:
		d.set_targeted(false)
	for d in _card_displays:
		d.set_highlighted(false)

# ── Input handlers ────────────────────────────────────────────────────────────
func _on_card_clicked(card: CardData) -> void:
	_clear_targeting_highlight()
	manager.try_select_card(card)

	# Highlight selected card
	for d in _card_displays:
		if d.card_data == card:
			d.set_highlighted(true)

	# Show targeting highlights
	if manager.phase == CombatManager.Phase.TARGETING:
		if manager.pending_effect_target == "enemy":
			for d in _enemy_displays:
				if not d.unit_data.is_dead():
					d.set_targeted(true)
		elif manager.pending_effect_target == "ally":
			for d in _bunny_displays:
				if not d.unit_data.is_dead():
					d.set_targeted(true)
		cancel_btn.visible = true
	else:
		# Auto-resolved (SELF / ALL_ENEMIES) — rebuild hand
		_rebuild_hand()
		_refresh_all_units()
		cancel_btn.visible = false

func _on_enemy_clicked(enemy: UnitData) -> void:
	manager.try_target_enemy(enemy)
	_clear_targeting_highlight()
	_rebuild_hand()
	_refresh_all_units()
	cancel_btn.visible = false

func _on_bunny_clicked(bunny: UnitData) -> void:
	manager.try_target_ally(bunny)
	_clear_targeting_highlight()
	_rebuild_hand()
	_refresh_all_units()
	cancel_btn.visible = false

func _on_cancel() -> void:
	manager.cancel_targeting()
	_clear_targeting_highlight()
	cancel_btn.visible = false

func _on_end_turn() -> void:
	manager.end_turn()
	_rebuild_hand()
	_refresh_all_units()
	cancel_btn.visible = false

func _on_state_changed(new_state: String) -> void:
	phase_label.text = new_state.to_upper()
	end_turn_btn.disabled = (manager.phase != CombatManager.Phase.PLAYER_TURN)
