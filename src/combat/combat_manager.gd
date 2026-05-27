class_name CombatManager
extends Node

# ── Signals ───────────────────────────────────────────────────────────────────
signal state_changed(new_state: String)
signal log_message(text: String)

# ── State ─────────────────────────────────────────────────────────────────────
enum Phase { PLAYER_TURN, TARGETING, BEAT, GAME_OVER }

var phase: Phase = Phase.PLAYER_TURN
var beat_count: int = 0

var bunnies: Array = []   # Array[UnitData]
var enemies: Array = []   # Array[UnitData]
var hand: Array = []      # Array[CardData] currently in hand

var selected_card: CardData = null
var pending_effect_target: String = ""  # "enemy" or "ally"

# weakness_bonus_next: track for buff-next-card — future extension point

# ── Node references (set by combat.gd after scene ready) ──────────────────────
var ui_hand_node: Node = null        # the HBoxContainer for cards
var ui_enemies_node: Node = null
var ui_bunnies_node: Node = null
var ui_log_label: Node = null
var ui_beat_label: Node = null
var ui_end_turn_btn: Node = null
var ui_win_screen: Node = null
var ui_lose_screen: Node = null

# ── Initialization ────────────────────────────────────────────────────────────
func setup() -> void:
	_build_bunnies()
	_build_enemies()
	draw_initial_hand()
	refresh_ui()
	emit_log("Combat start! Draw your hand and play cards.")

func _build_bunnies() -> void:
	var defs = CardDefinitions.get_all_decks()
	var configs = [
		{id="bunny_a", name="Bunny A", hp=20, color=Color(0.8,0.5,0.5)},
		{id="bunny_b", name="Bunny B", hp=16, color=Color(0.5,0.5,0.9)},
		{id="bunny_c", name="Bunny C", hp=18, color=Color(0.5,0.8,0.5)},
	]
	for cfg in configs:
		var u = UnitData.new()
		u.id = cfg.id
		u.unit_name = cfg.name
		u.max_hp = cfg.hp
		u.current_hp = cfg.hp
		u.max_counter = 3
		u.current_counter = 3
		u.color = cfg.color
		u.owner_id = cfg.id
		u.is_enemy = false
		# Deep copy deck
		for card in defs[cfg.id]:
			u.deck.append(card.copy())
		u.deck.shuffle()
		bunnies.append(u)

func _build_enemies() -> void:
	for edef in CardDefinitions.get_enemies():
		var u = UnitData.new()
		u.id = edef.id
		u.unit_name = edef.unit_name
		u.max_hp = edef.max_hp
		u.current_hp = edef.max_hp
		u.max_counter = edef.max_counter
		u.current_counter = edef.max_counter
		u.color = edef.color
		u.is_enemy = true
		u.intent_list = edef.intent_list
		enemies.append(u)

# ── Hand management ───────────────────────────────────────────────────────────
func draw_initial_hand() -> void:
	hand.clear()
	for b in bunnies:
		if not b.is_dead():
			hand.append_array(b.draw_cards(2))

func draw_extra_per_bunny(n: int) -> void:
	for b in bunnies:
		if not b.is_dead():
			hand.append_array(b.draw_cards(n))

# ── Card playing ──────────────────────────────────────────────────────────────
func try_select_card(card: CardData) -> void:
	if phase != Phase.PLAYER_TURN:
		return
	selected_card = card
	match card.target_type:
		CardData.TargetType.SINGLE_ENEMY:
			emit_log("Select an enemy target.")
			phase = Phase.TARGETING
			pending_effect_target = "enemy"
		CardData.TargetType.ALL_ENEMIES:
			_execute_card_all_enemies(card)
		CardData.TargetType.SINGLE_ALLY:
			emit_log("Select a bunny target.")
			phase = Phase.TARGETING
			pending_effect_target = "ally"
		CardData.TargetType.SELF:
			var owner = _get_bunny(card.owner_id)
			if owner:
				_execute_card_on_unit(card, owner)
	state_changed.emit("player_turn")

func try_target_enemy(enemy: UnitData) -> void:
	if phase != Phase.TARGETING or pending_effect_target != "enemy":
		return
	if enemy.is_dead():
		return
	_execute_card_on_unit(selected_card, enemy)

func try_target_ally(bunny: UnitData) -> void:
	if phase != Phase.TARGETING or pending_effect_target != "ally":
		return
	if bunny.is_dead():
		return
	_execute_card_on_unit(selected_card, bunny)

func cancel_targeting() -> void:
	if phase == Phase.TARGETING:
		phase = Phase.PLAYER_TURN
		selected_card = null
		emit_log("Cancelled.")
		state_changed.emit("player_turn")

func _execute_card_on_unit(card: CardData, target: UnitData) -> void:
	var owner = _get_bunny(card.owner_id)
	for fx in card.effects:
		match fx.type:
			CardData.EffectType.DAMAGE:
				var dealt = target.take_damage(fx.value)
				emit_log("%s → %s: %d damage (-%d HP)" % [card.card_name, target.unit_name, fx.value, dealt])
			CardData.EffectType.HEAL:
				var heal_target = target
				if fx.has("target") and fx.target == "self" and owner:
					heal_target = owner
				heal_target.heal(fx.value)
				emit_log("%s heals %s for %d." % [card.card_name, heal_target.unit_name, fx.value])
			CardData.EffectType.SHIELD:
				target.add_shield(fx.value)
				emit_log("%s gives %s +%d shield." % [card.card_name, target.unit_name, fx.value])
			CardData.EffectType.REDUCE_COUNTER:
				var ctr_target = target
				if fx.has("target") and fx.target == "self" and owner:
					ctr_target = owner
				ctr_target.reduce_counter(fx.value)
				emit_log("%s reduces %s counter by %d." % [card.card_name, ctr_target.unit_name, fx.value])
			CardData.EffectType.WEAKNESS:
				target.weakness += fx.value
				emit_log("%s applies %d weakness to %s." % [card.card_name, fx.value, target.unit_name])
			CardData.EffectType.DRAW:
				draw_extra_per_bunny(fx.value)
				emit_log("Lucky Clover! Drew extra cards.")

	# Remove card from hand, discard if not consumable
	hand.erase(card)
	if owner:
		owner.discard_card(card)

	phase = Phase.PLAYER_TURN
	selected_card = null
	pending_effect_target = ""
	_check_game_over()
	refresh_ui()

func _execute_card_all_enemies(card: CardData) -> void:
	for e in enemies:
		if not e.is_dead():
			_execute_card_on_unit(card, e)
	# _execute_card_on_unit handles hand removal on first call but we need to
	# handle the multi-target case; card is already removed after first call
	# above — this is fine since erase on missing element is a no-op in Godot.

# ── Beat resolution ───────────────────────────────────────────────────────────
func end_turn() -> void:
	if phase != Phase.PLAYER_TURN:
		return
	phase = Phase.BEAT
	beat_count += 1
	emit_log("─── Beat %d ───" % beat_count)

	# Discard remaining hand
	for card in hand:
		var owner = _get_bunny(card.owner_id)
		if owner:
			owner.discard_card(card)
	hand.clear()

	# Tick all counters
	var acting_units: Array = []
	for u in bunnies + enemies:
		if u.is_dead():
			continue
		u.current_counter -= 1
		if u.current_counter <= 0:
			acting_units.append(u)

	# Resolve acting units: enemies first (player chose not to block in time)
	for u in acting_units:
		if u.is_dead():
			continue
		if u.is_enemy:
			_resolve_enemy_action(u)
		u.current_counter = u.max_counter
		u.advance_intent()

	if _check_game_over():
		return

	# Draw new hand
	draw_initial_hand()
	phase = Phase.PLAYER_TURN
	emit_log("Draw phase — play your cards!")
	refresh_ui()

func _resolve_enemy_action(enemy: UnitData) -> void:
	var intent = enemy.current_intent()
	if intent.is_empty():
		return
	match intent.type:
		"attack":
			# Target random living bunny
			var targets = bunnies.filter(func(b): return not b.is_dead())
			if targets.is_empty():
				return
			var t: UnitData = targets[randi() % targets.size()]
			var dealt = t.take_damage(intent.value)
			emit_log("%s attacks %s for %d (-%d HP)!" % [enemy.unit_name, t.unit_name, intent.value, dealt])
		"attack_all":
			for b in bunnies:
				if not b.is_dead():
					var dealt = b.take_damage(intent.value)
					emit_log("%s hits %s for %d!" % [enemy.unit_name, b.unit_name, dealt])

# ── Win/Lose ──────────────────────────────────────────────────────────────────
func _check_game_over() -> bool:
	var all_enemies_dead = enemies.all(func(e): return e.is_dead())
	var all_bunnies_dead = bunnies.all(func(b): return b.is_dead())

	if all_enemies_dead:
		phase = Phase.GAME_OVER
		emit_log("✨ Victory! All enemies defeated!")
		if ui_win_screen:
			ui_win_screen.visible = true
		return true
	if all_bunnies_dead:
		phase = Phase.GAME_OVER
		emit_log("💀 Defeat... all bunnies fell.")
		if ui_lose_screen:
			ui_lose_screen.visible = true
		return true
	return false

# ── Helpers ───────────────────────────────────────────────────────────────────
func _get_bunny(owner_id: String) -> UnitData:
	for b in bunnies:
		if b.id == owner_id:
			return b
	return null

func emit_log(text: String) -> void:
	log_message.emit(text)
	if ui_log_label:
		# Keep last 6 lines
		var lines = ui_log_label.text.split("\n")
		lines.append(text)
		if lines.size() > 8:
			lines = lines.slice(lines.size() - 8)
		ui_log_label.text = "\n".join(lines)

func refresh_ui() -> void:
	state_changed.emit(Phase.keys()[phase].to_lower())
	if ui_beat_label:
		ui_beat_label.text = "Beat: %d" % beat_count
