class_name CombatManager
extends Node

# ── Constants ─────────────────────────────────────────────────────────────────
const MANA_THRESHOLD: int = 5
const TICK_INTERVAL: float = 0.6   # seconds per tick — lower = faster

## Set before calling setup() to choose a test mode.
## "" = normal  |  "quick" = fast ticks, 8HP enemies  |  "bare_bones" = identical units, Strike/Block only
static var test_mode: String = ""

# ── Signals ───────────────────────────────────────────────────────────────────
signal mana_changed(current: int, threshold: int)
signal phase_changed(phase_name: String)
signal hand_changed()
signal units_changed()
signal combat_ended(player_won: bool)
signal log_message(text: String)

# ── Phase ─────────────────────────────────────────────────────────────────────
enum Phase { TICKING, PLAYER_CAN_ACT, TARGETING, GAME_OVER }
var phase: Phase = Phase.TICKING

# ── State ─────────────────────────────────────────────────────────────────────
var mana: int = 0
var tick_count: int = 0
var bunnies: Array = []     # Array[UnitData]
var enemies: Array = []     # Array[UnitData]
var hand: Array = []        # Array[CardData] — current draw

var selected_card: CardData = null   # card awaiting target selection
var _threshold_crossed: bool = false # prevents re-draw while mana stays >= threshold

var _tick_timer: Timer

# ── Setup ─────────────────────────────────────────────────────────────────────
func _ready() -> void:
	_tick_timer = Timer.new()
	_tick_timer.wait_time = TICK_INTERVAL
	_tick_timer.one_shot = false
	_tick_timer.autostart = false
	_tick_timer.timeout.connect(_on_tick)
	add_child(_tick_timer)

func setup() -> void:
	match test_mode:
		"bare_bones":
			_build_bare_bones()
			_emit_log("🔨 BARE BONES — identical units, Strike/Block only")
		"quick":
			_build_bunnies()
			_build_enemies()
			_tick_timer.wait_time = 0.2
			for e in enemies:
				e.max_hp = 8
				e.current_hp = 8
				# Preserve relative speed differences; floor at 2 so nothing fires every tick
				e.max_counter = maxi(e.max_counter, 2)
				e.current_counter = e.max_counter
			_emit_log("⚡ QUICK MODE — enemies 8HP, fast ticks")
		_:
			_build_bunnies()
			_build_enemies()
			_emit_log("Combat started! Filling mana...")
	mana = 0
	tick_count = 0
	phase = Phase.TICKING
	_threshold_crossed = false
	_tick_timer.start()

# ── Build units ───────────────────────────────────────────────────────────────
func _build_bunnies() -> void:
	var cfgs = [
		# All three bunnies in column 1 (centre lane), stacked front-to-back.
		# Row 2 = front (tank), row 1 = mid (damage), row 0 = back (support).
		{id="bunny_a", name="Bunny A", hp=24, counter=4, color=Color(0.85,0.55,0.55), pos=Vector2i(2,1)},
		{id="bunny_b", name="Bunny B", hp=18, counter=3, color=Color(0.55,0.55,0.9),  pos=Vector2i(1,1)},
		{id="bunny_c", name="Bunny C", hp=20, counter=3, color=Color(0.55,0.85,0.55), pos=Vector2i(0,1)},
	]
	var decks = CardDefinitions.get_all_decks()
	for cfg in cfgs:
		var u = UnitData.new()
		u.id = cfg.id;  u.unit_name = cfg.name
		u.max_hp = cfg.hp;  u.current_hp = cfg.hp
		u.max_counter = cfg.counter;  u.current_counter = cfg.counter
		u.color = cfg.color;  u.grid_pos = cfg.pos
		u.owner_id = cfg.id;  u.is_enemy = false
		for card in decks[cfg.id]:
			u.deck.append(card.copy())
		u.deck.shuffle()
		bunnies.append(u)

func _build_enemies() -> void:
	for edef in CardDefinitions.get_enemies():
		var u = UnitData.new()
		u.id = edef.id;  u.unit_name = edef.unit_name
		u.max_hp = edef.max_hp;  u.current_hp = edef.max_hp
		u.max_counter = edef.max_counter;  u.current_counter = edef.max_counter
		u.color = edef.color;  u.grid_pos = edef.grid_pos
		u.is_enemy = true;  u.intent_list = edef.intent_list
		enemies.append(u)

func _build_bare_bones() -> void:
	# Three identical bunnies in column 1, front-to-back. Each gets Strike × 3 + Block × 3.
	var bunny_cfgs = [
		{id="bunny_a", name="Bunny A", color=Color(0.85, 0.55, 0.55), pos=Vector2i(2, 1)},
		{id="bunny_b", name="Bunny B", color=Color(0.55, 0.55, 0.9),  pos=Vector2i(1, 1)},
		{id="bunny_c", name="Bunny C", color=Color(0.55, 0.85, 0.55), pos=Vector2i(0, 1)},
	]
	for cfg in bunny_cfgs:
		var u = UnitData.new()
		u.id = cfg.id;  u.unit_name = cfg.name
		u.max_hp = 20;  u.current_hp = 20
		u.max_counter = 3;  u.current_counter = 3
		u.color = cfg.color;  u.grid_pos = cfg.pos
		u.owner_id = cfg.id;  u.is_enemy = false
		for card in CardDefinitions.bare_bones_deck(cfg.id):
			u.deck.append(card)
		u.deck.shuffle()
		bunnies.append(u)

	# Three identical enemies, one per corner diagonal.
	var enemy_cfgs = [
		{id="enemy_1", name="Enemy 1", pos=Vector2i(0, 0)},
		{id="enemy_2", name="Enemy 2", pos=Vector2i(1, 1)},
		{id="enemy_3", name="Enemy 3", pos=Vector2i(2, 2)},
	]
	for cfg in enemy_cfgs:
		var u = UnitData.new()
		u.id = cfg.id;  u.unit_name = cfg.name
		u.max_hp = 20;  u.current_hp = 20
		u.max_counter = 3;  u.current_counter = 3
		u.color = Color(0.75, 0.42, 0.42)
		u.grid_pos = cfg.pos
		u.is_enemy = true
		u.intent_list = [{type = "attack", value = 4, label = "ATK 4"}]
		enemies.append(u)

# ── Tick loop ─────────────────────────────────────────────────────────────────
func _on_tick() -> void:
	if phase != Phase.TICKING:
		return   # timer runs always; we only process ticks in TICKING state

	tick_count += 1

	# Decrement all counters, collect units that hit 0
	var acting: Array = []
	for u in bunnies + enemies:
		if u.is_dead():
			continue
		u.current_counter -= 1
		if u.current_counter <= 0:
			acting.append(u)

	# Resolve: enemies auto-act; all units reset counter
	for u in acting:
		if u.is_dead():
			continue
		if u.is_enemy:
			_resolve_enemy_action(u)
		u.current_counter = u.max_counter
		if u.is_enemy:
			u.advance_intent()

	units_changed.emit()

	if _check_game_over():
		return

	# Increment mana; detect threshold crossing
	var was_below: bool = mana < MANA_THRESHOLD
	mana += 1
	mana_changed.emit(mana, MANA_THRESHOLD)

	if was_below and mana >= MANA_THRESHOLD:
		_threshold_crossed = true
		_draw_hand()
		phase = Phase.PLAYER_CAN_ACT
		phase_changed.emit("player_can_act")
		_emit_log("Mana ready! Play a card or skip. (%d cards in hand)" % hand.size())

# ── Enemy actions ─────────────────────────────────────────────────────────────
func _resolve_enemy_action(enemy: UnitData) -> void:
	var intent = enemy.current_intent()
	if intent.is_empty():
		return
	if bunnies.all(func(b): return b.is_dead()):
		return

	match intent.get("type", ""):
		"attack":
			var t := _get_attack_target(enemy)
			if t == null:
				return
			var dmg := _deal_damage_to(enemy, t, intent.value)
			if intent.has("weakness"):
				t.weakness += intent.get("weakness", 0)
				_emit_log("%s hits %s for %d + weakness!" % [enemy.unit_name, t.unit_name, dmg])
			else:
				_emit_log("%s → %s for %d." % [enemy.unit_name, t.unit_name, dmg])

		"attack_row":
			var row: int = intent.get("row", 0)
			var targets = bunnies.filter(func(b): return not b.is_dead() and b.grid_pos.x == row)
			for t in targets:
				_deal_damage_to(enemy, t, intent.value)
			_emit_log("%s Row Slam! Row %d hit for %d." % [enemy.unit_name, row, intent.value])

		"attack_col":
			var col: int = intent.get("col", 0)
			var targets = bunnies.filter(func(b): return not b.is_dead() and b.grid_pos.y == col)
			for t in targets:
				_deal_damage_to(enemy, t, intent.value)
			_emit_log("%s Column Crush! Col %d hit for %d." % [enemy.unit_name, col, intent.value])

		"attack_all":
			for b in bunnies:
				if not b.is_dead():
					_deal_damage_to(enemy, b, intent.value)
			_emit_log("%s hits everyone for %d!" % [enemy.unit_name, intent.value])

## Targeting logic: hit what's in the same column, front-to-back (row 2→0).
## If the column is empty, fall through to the next lane.
## Mid lane (col 1) picks a side randomly when empty.
func _get_attack_target(enemy: UnitData) -> UnitData:
	var col := enemy.grid_pos.y

	# Try own column first
	var t := _frontmost_in_col(col)
	if t:
		return t

	# Own column empty — determine fallback order
	var fallback: Array
	match col:
		0:   fallback = [1, 2]        # left → centre → right
		2:   fallback = [1, 0]        # right → centre → left
		_:                             # mid: random side first
			if randf() < 0.5:
				fallback = [0, 2]
			else:
				fallback = [2, 0]

	for alt in fallback:
		t = _frontmost_in_col(alt)
		if t:
			return t

	return null  # board fully empty

## Returns the frontmost (highest row index) living bunny in `col`, or null.
func _frontmost_in_col(col: int) -> UnitData:
	# Row 2 = front, row 1 = mid, row 0 = back
	for row in [2, 1, 0]:
		for b in bunnies:
			if not b.is_dead() and b.grid_pos == Vector2i(row, col):
				return b
	return null

func _deal_damage_to(_source: UnitData, target: UnitData, amount: int) -> int:
	return target.take_damage(amount)

# ── Card play ─────────────────────────────────────────────────────────────────
func try_play_card(card: CardData) -> void:
	if phase != Phase.PLAYER_CAN_ACT:
		return
	if mana < card.mana_cost:
		_emit_log("Not enough mana! (%d/%d)" % [mana, card.mana_cost])
		return

	if card.needs_targeting():
		selected_card = card
		phase = Phase.TARGETING
		phase_changed.emit("targeting")
	else:
		# Auto-resolve (SELF, ALL_ENEMIES, ALL_ALLIES)
		var auto_target: UnitData = null
		match card.target_type:
			CardData.TargetType.SELF:
				auto_target = _get_bunny(card.owner_id)
			CardData.TargetType.ALL_ENEMIES:
				auto_target = enemies.filter(func(e): return not e.is_dead()).front()
			CardData.TargetType.ALL_ALLIES:
				auto_target = bunnies.filter(func(b): return not b.is_dead()).front()
		if auto_target:
			_execute_card(card, auto_target)

func confirm_target(target: UnitData) -> void:
	if phase != Phase.TARGETING or selected_card == null:
		return
	var card = selected_card
	selected_card = null
	_execute_card(card, target)

## Direct play from drag-and-drop — bypasses the TARGETING phase entirely.
## `target` is the primary target (for ALL_* cards any live unit on the right side works).
func play_card_with_target(card: CardData, target: UnitData) -> void:
	if phase != Phase.PLAYER_CAN_ACT and phase != Phase.TARGETING:
		return
	if mana < card.mana_cost:
		_emit_log("Not enough mana! (%d/%d)" % [mana, card.mana_cost])
		return
	# Clear any pending click-targeting state
	if phase == Phase.TARGETING:
		selected_card = null
	_execute_card(card, target)

func cancel_targeting() -> void:
	if phase != Phase.TARGETING:
		return
	selected_card = null
	phase = Phase.PLAYER_CAN_ACT
	phase_changed.emit("player_can_act")

func skip_action() -> void:
	if phase != Phase.PLAYER_CAN_ACT:
		return
	_return_hand_to_decks()
	# Soft-reset mana so next threshold crossing draws a fresh hand
	mana = MANA_THRESHOLD - 1
	_threshold_crossed = false
	phase = Phase.TICKING
	mana_changed.emit(mana, MANA_THRESHOLD)
	phase_changed.emit("ticking")
	hand_changed.emit()
	_emit_log("Skipped.")

# ── Card execution ────────────────────────────────────────────────────────────
func _execute_card(card: CardData, primary_target: UnitData) -> void:
	var targets: Array = _resolve_targets(card, primary_target)
	var owner: UnitData = _get_bunny(card.owner_id)

	for t in targets:
		_apply_effects(card, t, owner)

	# Spend mana, remove card from hand, owner discards it
	mana -= card.mana_cost
	hand.erase(card)
	if owner:
		owner.discard_card(card)

	_emit_log("Played [%s] on %s. Mana: %d" % [card.card_name, primary_target.unit_name, mana])

	units_changed.emit()
	if _check_game_over():
		return

	# If mana dropped below threshold, return remaining hand and resume ticking
	if mana < MANA_THRESHOLD:
		_return_hand_to_decks()
		_threshold_crossed = false
		phase = Phase.TICKING
		phase_changed.emit("ticking")
	else:
		# Still at/above threshold — player can continue acting with same hand
		phase = Phase.PLAYER_CAN_ACT
		phase_changed.emit("player_can_act")

	hand_changed.emit()

func _resolve_targets(card: CardData, primary: UnitData) -> Array:
	match card.target_type:
		CardData.TargetType.SINGLE_ENEMY, CardData.TargetType.SINGLE_ALLY, CardData.TargetType.SELF:
			return [primary]
		CardData.TargetType.ROW_ENEMY:
			return enemies.filter(func(e): return not e.is_dead() and e.grid_pos.x == primary.grid_pos.x)
		CardData.TargetType.COL_ENEMY:
			return enemies.filter(func(e): return not e.is_dead() and e.grid_pos.y == primary.grid_pos.y)
		CardData.TargetType.ROW_ALLY:
			return bunnies.filter(func(b): return not b.is_dead() and b.grid_pos.x == primary.grid_pos.x)
		CardData.TargetType.COL_ALLY:
			return bunnies.filter(func(b): return not b.is_dead() and b.grid_pos.y == primary.grid_pos.y)
		CardData.TargetType.ALL_ENEMIES:
			return enemies.filter(func(e): return not e.is_dead())
		CardData.TargetType.ALL_ALLIES:
			return bunnies.filter(func(b): return not b.is_dead())
	return [primary]

func _apply_effects(card: CardData, target: UnitData, owner: UnitData) -> void:
	for fx in card.effects:
		match fx.type:
			CardData.EffectType.DAMAGE:
				var dealt = target.take_damage(fx.value)
				if dealt > 0:
					_emit_log("  %s → %s: %d dmg" % [card.card_name, target.unit_name, dealt])
			CardData.EffectType.HEAL:
				target.heal(fx.value)
				_emit_log("  %s heals %s +%d HP" % [card.card_name, target.unit_name, fx.value])
			CardData.EffectType.SHIELD:
				var amount: int = fx.value
				if fx.has("bonus_if_low_hp") and owner != null and owner.hp_pct() < 0.5:
					amount += fx.get("bonus_if_low_hp")
				target.add_shield(amount)
				_emit_log("  %s gives %s +%d shield" % [card.card_name, target.unit_name, amount])
			CardData.EffectType.REDUCE_COUNTER:
				target.reduce_counter(fx.value)
				_emit_log("  %s reduces %s counter by %d" % [card.card_name, target.unit_name, fx.value])
			CardData.EffectType.WEAKNESS:
				target.weakness += fx.value
				_emit_log("  %s applies %d weakness to %s" % [card.card_name, fx.value, target.unit_name])

# ── Hand management ───────────────────────────────────────────────────────────
func _draw_hand() -> void:
	hand.clear()
	for b in bunnies:
		if not b.is_dead():
			hand.append_array(b.draw_cards(2))
	hand_changed.emit()

func _return_hand_to_decks() -> void:
	for card in hand:
		var owner = _get_bunny(card.owner_id)
		if owner:
			owner.return_to_bottom(card)
	hand.clear()

# ── Win / Lose ────────────────────────────────────────────────────────────────
func _check_game_over() -> bool:
	if enemies.all(func(e): return e.is_dead()):
		phase = Phase.GAME_OVER
		_tick_timer.stop()
		_emit_log("✨ Victory!")
		combat_ended.emit(true)
		phase_changed.emit("game_over")
		return true
	if bunnies.all(func(b): return b.is_dead()):
		phase = Phase.GAME_OVER
		_tick_timer.stop()
		_emit_log("💀 Defeat.")
		combat_ended.emit(false)
		phase_changed.emit("game_over")
		return true
	return false

# ── Helpers ───────────────────────────────────────────────────────────────────
func _get_bunny(owner_id: String) -> UnitData:
	for b in bunnies:
		if b.id == owner_id:
			return b
	return null

func get_unit_at(pos: Vector2i, is_enemy_side: bool) -> UnitData:
	var pool: Array = enemies if is_enemy_side else bunnies
	for u in pool:
		if u.grid_pos == pos and not u.is_dead():
			return u
	return null

func _emit_log(text: String) -> void:
	log_message.emit(text)
