class_name CombatManager
extends Node

# ── Constants ─────────────────────────────────────────────────────────────────
const MANA_THRESHOLD: int = 5   # mana needed before player can act
const MANA_MAX: int      = 10   # mana is capped here
const TICK_INTERVAL: float = 0.6

## Set before calling setup() to choose a test mode.
## "" = normal | "quick" = fast ticks, 8HP enemies | "bare_bones" = identical units, Strike/Block only
## "aoe" = 9 weak enemies, sweep/pierce decks | "starter" = tanky enemies, shared starter deck
static var test_mode: String = ""

## Set before setup() to fight with a specific deck (Array[CardData]). Consumed
## on setup (one-shot) so unrelated fights aren't affected; overrides test_mode's
## deck. Cards are distributed round-robin across the bunnies with owners assigned.
static var custom_deck: Array = []

# ── Signals ───────────────────────────────────────────────────────────────────
signal mana_changed(current: int, threshold: int)
signal phase_changed(phase_name: String)
signal hand_changed()
signal units_changed()
signal units_swapped(a: UnitData, b: UnitData)   # fired after a Swap card resolves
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

var selected_card: CardData = null
var swap_first: UnitData = null   # first unit chosen during a two-step Swap
var _threshold_crossed: bool = false

## Set by combat.gd before setup(). Called (with await) before each attack.
## Signature: func(attacker: UnitData)
var on_before_attack: Callable

## Set by combat.gd before setup(). Called (with await) per target to fly a
## projectile from attacker to target before damage is applied.
## Signature: func(attacker: UnitData, target: UnitData)
var on_projectile: Callable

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
	var strat_deck := custom_deck
	custom_deck = []   # one-shot: consume so unrelated (debug-menu) fights are unaffected
	if not strat_deck.is_empty():
		_build_bunnies_custom(strat_deck)
		_build_enemies()
		_emit_log("Combat started! Fighting with your strategy deck.")
		mana = 0
		tick_count = 0
		phase = Phase.TICKING
		_threshold_crossed = false
		_draw_hand()
		_tick_timer.start()
		return
	match test_mode:
		"bare_bones":
			_build_bare_bones()
			_emit_log("🔨 BARE BONES — identical units, Strike/Block only")
		"aoe":
			_build_aoe()
			_emit_log("💥 AOE TEST — 9 weak enemies, Sweep/Pierce deck")
		"starter":
			_build_starter()
			_emit_log("📚 STARTER — tanky enemies, shared starter deck")
		"quick":
			_build_bunnies()
			_build_enemies()
			_tick_timer.wait_time = 0.2
			for e in enemies:
				e.max_hp = 8
				e.current_hp = 8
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
	_draw_hand()   # deal the opening hand (2 cards per bunny = 6 total)
	_tick_timer.start()

# ── Build units ───────────────────────────────────────────────────────────────
func _build_bunnies() -> void:
	var cfgs = [
		{id="bunny_a", name="Bunny A", hp=24, counter=4, attack=5, color=Color(0.85,0.55,0.55), pos=Vector2i(2,1)},
		{id="bunny_b", name="Bunny B", hp=18, counter=3, attack=8, color=Color(0.55,0.55,0.9),  pos=Vector2i(1,1)},
		{id="bunny_c", name="Bunny C", hp=20, counter=3, attack=3, color=Color(0.55,0.85,0.55), pos=Vector2i(0,1)},
	]
	var decks = CardDefinitions.get_all_decks()
	for cfg in cfgs:
		var u = UnitData.new()
		u.id = cfg.id;  u.unit_name = cfg.name
		u.max_hp = cfg.hp;  u.current_hp = cfg.hp
		u.max_counter = cfg.counter;  u.current_counter = cfg.counter
		u.attack = cfg.attack
		u.color = cfg.color;  u.grid_pos = cfg.pos
		u.owner_id = cfg.id;  u.is_enemy = false
		for card in decks[cfg.id]:
			u.deck.append(card.copy())
		u.deck.shuffle()
		bunnies.append(u)

## Build the three bunnies with a shared strategy deck (from the map layer)
## distributed round-robin across them, instead of the hardcoded per-bunny decks.
func _build_bunnies_custom(strat_deck: Array) -> void:
	var cfgs = [
		{id="bunny_a", name="Bunny A", hp=24, counter=4, attack=5, color=Color(0.85,0.55,0.55), pos=Vector2i(2,1)},
		{id="bunny_b", name="Bunny B", hp=18, counter=3, attack=8, color=Color(0.55,0.55,0.9),  pos=Vector2i(1,1)},
		{id="bunny_c", name="Bunny C", hp=20, counter=3, attack=3, color=Color(0.55,0.85,0.55), pos=Vector2i(0,1)},
	]
	for cfg in cfgs:
		var u = UnitData.new()
		u.id = cfg.id;  u.unit_name = cfg.name
		u.max_hp = cfg.hp;  u.current_hp = cfg.hp
		u.max_counter = cfg.counter;  u.current_counter = cfg.counter
		u.attack = cfg.attack
		u.color = cfg.color;  u.grid_pos = cfg.pos
		u.owner_id = cfg.id;  u.is_enemy = false
		bunnies.append(u)
	for i in strat_deck.size():
		var b: UnitData = bunnies[i % bunnies.size()]
		var card: CardData = strat_deck[i].copy()
		card.owner_id = b.id
		card.id = "%s_%d" % [card.id, i]
		b.deck.append(card)
	for b in bunnies:
		b.deck.shuffle()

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
	var bunny_cfgs = [
		{id="bunny_a", name="Bunny A", color=Color(0.85, 0.55, 0.55), pos=Vector2i(2, 1)},
		{id="bunny_b", name="Bunny B", color=Color(0.55, 0.55, 0.9),  pos=Vector2i(1, 1)},
		{id="bunny_c", name="Bunny C", color=Color(0.55, 0.85, 0.55), pos=Vector2i(0, 1)},
	]
	for cfg in bunny_cfgs:
		var u = UnitData.new()
		u.id = cfg.id;  u.unit_name = cfg.name
		u.max_hp = 30;  u.current_hp = 30
		u.max_counter = 2;  u.current_counter = 2
		u.attack = 6
		u.color = cfg.color;  u.grid_pos = cfg.pos
		u.owner_id = cfg.id;  u.is_enemy = false
		for card in CardDefinitions.bare_bones_deck(cfg.id):
			u.deck.append(card)
		u.deck.shuffle()
		bunnies.append(u)

	var enemy_cfgs = [
		{id="enemy_1", name="Enemy 1", pos=Vector2i(0, 0)},
		{id="enemy_2", name="Enemy 2", pos=Vector2i(1, 1)},
		{id="enemy_3", name="Enemy 3", pos=Vector2i(2, 2)},
	]
	for cfg in enemy_cfgs:
		var u = UnitData.new()
		u.id = cfg.id;  u.unit_name = cfg.name
		u.max_hp = 24;  u.current_hp = 24
		u.max_counter = 3;  u.current_counter = 3
		u.color = Color(0.75, 0.42, 0.42)
		u.grid_pos = cfg.pos
		u.is_enemy = true
		u.intent_list = [{type = "attack", value = 6, label = "ATK 6"}]
		enemies.append(u)

func _build_starter() -> void:
	# Three bunnies — shared starter deck, modest attack, normal HP
	var bunny_cfgs = [
		{id="bunny_a", name="Bunny A", color=Color(0.85, 0.55, 0.55), pos=Vector2i(2, 1)},
		{id="bunny_b", name="Bunny B", color=Color(0.55, 0.55, 0.90), pos=Vector2i(1, 1)},
		{id="bunny_c", name="Bunny C", color=Color(0.55, 0.85, 0.55), pos=Vector2i(0, 1)},
	]
	for cfg in bunny_cfgs:
		var u = UnitData.new()
		u.id = cfg.id;  u.unit_name = cfg.name
		u.max_hp = 22;  u.current_hp = 22
		u.max_counter = 4;  u.current_counter = 4
		u.attack = 2
		u.color = cfg.color;  u.grid_pos = cfg.pos
		u.owner_id = cfg.id;  u.is_enemy = false
		for card in CardDefinitions.starter_deck(cfg.id):
			u.deck.append(card)
		u.deck.shuffle()
		bunnies.append(u)

	# Three tanky, slow, weak-hitting enemies — spread diagonally
	var enemy_cfgs = [
		{id="iron_brute",   name="Iron Brute",   hp=38, counter=5, atk=2,
			color=Color(0.52, 0.45, 0.35), pos=Vector2i(0, 0)},
		{id="stone_golem",  name="Stone Golem",  hp=45, counter=6, atk=1,
			color=Color(0.55, 0.55, 0.60), pos=Vector2i(1, 1)},
		{id="moss_troll",   name="Moss Troll",   hp=32, counter=4, atk=3,
			color=Color(0.35, 0.52, 0.32), pos=Vector2i(2, 2)},
	]
	for e in enemy_cfgs:
		var u = UnitData.new()
		u.id = e.id;  u.unit_name = e.name
		u.max_hp = e.hp;  u.current_hp = e.hp
		u.max_counter = e.counter;  u.current_counter = e.counter
		u.color = e.color;  u.grid_pos = e.pos
		u.is_enemy = true
		u.intent_list = [{type = "attack", value = e.atk, label = "ATK %d" % e.atk}]
		enemies.append(u)

func _build_aoe() -> void:
	# Bunnies with Sweep + Pierce deck
	var bunny_cfgs = [
		{id="bunny_a", name="Bunny A", color=Color(0.85, 0.55, 0.55), pos=Vector2i(2, 1)},
		{id="bunny_b", name="Bunny B", color=Color(0.55, 0.55, 0.9),  pos=Vector2i(1, 1)},
		{id="bunny_c", name="Bunny C", color=Color(0.55, 0.85, 0.55), pos=Vector2i(0, 1)},
	]
	var aoe_decks := {
		"bunny_a": CardDefinitions.aoe_deck("bunny_a"),
		"bunny_b": CardDefinitions.slash_deck("bunny_b"),
		"bunny_c": CardDefinitions.pierce_deck("bunny_c"),
	}
	for cfg in bunny_cfgs:
		var u = UnitData.new()
		u.id = cfg.id;  u.unit_name = cfg.name
		u.max_hp = 30;  u.current_hp = 30
		u.max_counter = 2;  u.current_counter = 2
		u.attack = 4
		u.color = cfg.color;  u.grid_pos = cfg.pos
		u.owner_id = cfg.id;  u.is_enemy = false
		for card in aoe_decks[cfg.id]:
			u.deck.append(card)
		u.deck.shuffle()
		bunnies.append(u)

	# 9 weak enemies filling every grid slot
	for row in range(3):
		for col in range(3):
			var u = UnitData.new()
			u.id = "mook_%d_%d" % [row, col]
			u.unit_name = "Mook"
			u.max_hp = 8;  u.current_hp = 8
			u.max_counter = 3;  u.current_counter = 3
			u.color = Color(0.68, 0.36, 0.36)
			u.grid_pos = Vector2i(row, col)
			u.is_enemy = true
			u.intent_list = [{type = "attack", value = 2, label = "ATK 2"}]
			enemies.append(u)

# ── Tick loop ─────────────────────────────────────────────────────────────────

func _on_tick() -> void:
	if phase != Phase.TICKING:
		return
	_tick_timer.stop()          # halt timer during async tick so it can't re-fire mid-animation
	await _do_tick_core()
	if phase == Phase.TICKING:  # restart only if still ticking (not game over / player acting)
		_tick_timer.start()

## Core tick logic — async so attack animations can be awaited.
func _do_tick_core() -> void:
	tick_count += 1

	# Decrement all counters, collect units whose counter hit 0
	var acting: Array = []
	for u in bunnies + enemies:
		if u.is_dead():
			continue
		u.current_counter -= 1
		if u.current_counter <= 0:
			u.current_counter = 0   # explicit clamp so UI always shows 0
			acting.append(u)

	# Show counters at 0 so the player sees the flash before the attack lands
	if not acting.is_empty():
		units_changed.emit()
		await get_tree().create_timer(0.22).timeout

	# Resolve acting units — each awaited so jiggle → projectile → damage → next unit
	for u in acting:
		if u.is_dead():
			continue
		if u.is_enemy:
			if on_before_attack.is_valid():
				await on_before_attack.call(u)
			await _resolve_enemy_action(u)
		else:
			if u.attack > 0:
				if on_before_attack.is_valid():
					await on_before_attack.call(u)
				await _resolve_bunny_auto_attack(u)
		u.current_counter = u.max_counter
		if u.is_enemy:
			u.advance_intent()

	units_changed.emit()   # final cleanup pass

	if _check_game_over():
		return

	# Advance mana, capped at MANA_MAX
	mana = mini(mana + 1, MANA_MAX)
	mana_changed.emit(mana, MANA_THRESHOLD)

	# Draw 1 card per alive bunny every 4 ticks (hand accumulates; never discarded on pass)
	if tick_count % 4 == 0:
		for b in bunnies:
			if not b.is_dead():
				hand.append_array(b.draw_cards(1))
		hand_changed.emit()

	# Give the player control whenever mana reaches/exceeds the threshold.
	# _threshold_crossed is reset when the player passes.
	if not _threshold_crossed and mana >= MANA_THRESHOLD:
		_threshold_crossed = true
		phase = Phase.PLAYER_CAN_ACT
		phase_changed.emit("player_can_act")
		_emit_log("Mana ready! Play cards or pass. (%d cards in hand)" % hand.size())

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
			if on_projectile.is_valid():
				await on_projectile.call(enemy, t)
			var dmg := _deal_damage_to(enemy, t, intent.value)
			if intent.has("weakness"):
				t.weakness += intent.get("weakness", 0)
				_emit_log("%s hits %s for %d + weakness!" % [enemy.unit_name, t.unit_name, dmg])
			else:
				_emit_log("%s → %s for %d." % [enemy.unit_name, t.unit_name, dmg])
			units_changed.emit()

		"attack_row":
			var row: int = intent.get("row", 0)
			var targets = bunnies.filter(func(b): return not b.is_dead() and b.grid_pos.x == row)
			for t in targets:
				if on_projectile.is_valid():
					await on_projectile.call(enemy, t)
				_deal_damage_to(enemy, t, intent.value)
				units_changed.emit()
			_emit_log("%s Row Slam! Row %d hit for %d." % [enemy.unit_name, row, intent.value])

		"attack_col":
			var col: int = intent.get("col", 0)
			var targets = bunnies.filter(func(b): return not b.is_dead() and b.grid_pos.y == col)
			for t in targets:
				if on_projectile.is_valid():
					await on_projectile.call(enemy, t)
				_deal_damage_to(enemy, t, intent.value)
				units_changed.emit()
			_emit_log("%s Column Crush! Col %d hit for %d." % [enemy.unit_name, col, intent.value])

		"attack_all":
			for b in bunnies:
				if not b.is_dead():
					if on_projectile.is_valid():
						await on_projectile.call(enemy, b)
					_deal_damage_to(enemy, b, intent.value)
					units_changed.emit()
			_emit_log("%s hits everyone for %d!" % [enemy.unit_name, intent.value])

## Targeting: hit a bunny in the same row first, fall back to adjacent rows.
func _get_attack_target(enemy: UnitData) -> UnitData:
	return _pick_from_rows(bunnies, enemy.grid_pos.x)

func _pick_from_rows(pool: Array, preferred_row: int) -> UnitData:
	var order: Array
	match preferred_row:
		0:   order = [0, 1, 2]
		2:   order = [2, 1, 0]
		_:   order = [1, 0, 2]
	for r in order:
		var candidates = pool.filter(func(u): return not u.is_dead() and u.grid_pos.x == r)
		if not candidates.is_empty():
			return candidates[randi() % candidates.size()]
	return null

func _deal_damage_to(_source: UnitData, target: UnitData, amount: int) -> int:
	return target.take_damage(amount)

# ── Bunny auto-attacks ────────────────────────────────────────────────────────
func _resolve_bunny_auto_attack(bunny: UnitData) -> void:
	var t := _get_bunny_auto_target(bunny)
	if t == null:
		return
	if on_projectile.is_valid():
		await on_projectile.call(bunny, t)
	var dmg := _deal_damage_to(bunny, t, bunny.attack)
	_emit_log("%s → %s for %d!" % [bunny.unit_name, t.unit_name, dmg])
	units_changed.emit()

func _get_bunny_auto_target(bunny: UnitData) -> UnitData:
	# Same row first, then adjacent rows
	return _pick_from_rows(enemies, bunny.grid_pos.x)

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

	# Swap is a two-step selection: first click stores source, second click executes.
	if card.is_swap():
		if swap_first == null:
			swap_first = target
			phase_changed.emit("targeting_swap_second")
		else:
			var first := swap_first
			swap_first    = null
			selected_card = null
			_execute_swap(card, first, target)
		return

	selected_card = null
	_execute_card(card, target)

## Direct play from drag-and-drop — bypasses the TARGETING phase entirely.
func play_card_with_target(card: CardData, target: UnitData) -> void:
	if card.is_swap():
		return   # Swap requires two-step click selection; drag-and-drop not supported
	if phase != Phase.PLAYER_CAN_ACT and phase != Phase.TARGETING:
		return
	if mana < card.mana_cost:
		_emit_log("Not enough mana! (%d/%d)" % [mana, card.mana_cost])
		return
	if phase == Phase.TARGETING:
		selected_card = null
	_execute_card(card, target)

func cancel_targeting() -> void:
	if phase != Phase.TARGETING:
		return
	selected_card = null
	swap_first    = null
	phase = Phase.PLAYER_CAN_ACT
	phase_changed.emit("player_can_act")

## Pass: player is done with their turn. Return hand to decks and resume ticking.
## _threshold_crossed is cleared so the next tick at/above threshold gives control again.
func skip_action() -> void:
	if phase != Phase.PLAYER_CAN_ACT:
		return
	_emit_log("Passing turn.")
	# Hand is persistent — cards are NOT returned to the deck on pass.
	# _on_phase_changed("ticking") will grey out the display; no rebuild needed.
	_threshold_crossed = false
	phase = Phase.TICKING
	phase_changed.emit("ticking")
	_tick_timer.start()

# ── Card execution ────────────────────────────────────────────────────────────
func _execute_card(card: CardData, primary_target: UnitData) -> void:
	var targets: Array = _resolve_targets(card, primary_target)
	var owner: UnitData = _get_bunny(card.owner_id)

	for t in targets:
		_apply_effects(card, t, owner)

	mana -= card.mana_cost
	mana_changed.emit(mana, MANA_THRESHOLD)   # update the bar immediately on spend
	hand.erase(card)
	if owner:
		owner.discard_card(card)

	_emit_log("Played [%s] on %s. Mana: %d" % [card.card_name, primary_target.unit_name, mana])

	units_changed.emit()
	if _check_game_over():
		return

	# Player keeps control until they explicitly press Pass.
	phase = Phase.PLAYER_CAN_ACT
	phase_changed.emit("player_can_act")

	hand_changed.emit()

## Swap grid positions of two allied units, then resolve mana/discard like any card play.
func _execute_swap(card: CardData, first: UnitData, second: UnitData) -> void:
	var tmp := first.grid_pos
	first.grid_pos  = second.grid_pos
	second.grid_pos = tmp

	mana -= card.mana_cost
	mana_changed.emit(mana, MANA_THRESHOLD)
	hand.erase(card)
	var owner := _get_bunny(card.owner_id)
	if owner:
		owner.discard_card(card)

	_emit_log("Played [%s]: %s ↔ %s swapped." % [card.card_name, first.unit_name, second.unit_name])

	units_swapped.emit(first, second)
	units_changed.emit()
	if _check_game_over():
		return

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
			CardData.EffectType.SWAP:
				# TODO: reparent unit display nodes once grid-position tracking is in place
				_emit_log("  %s: position swap (visual move not yet implemented)" % card.card_name)
			CardData.EffectType.RESEARCH:
				_emit_log("  %s: entry added to codex. 📖" % card.card_name)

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
