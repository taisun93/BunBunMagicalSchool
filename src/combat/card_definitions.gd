class_name CardDefinitions

# ── Bunny A — Tank / Force ────────────────────────────────────────────────────
# Position: (2,1) front center. Built to absorb hits and control pacing.
static func bunny_a_deck() -> Array:
	var E = CardData.EffectType
	var T = CardData.TargetType
	return [
		CardData.new("a_bash", "Bash", "Deal 5 damage.",
			["force"], 2, false, "bunny_a", T.SINGLE_ENEMY,
			[{type=E.DAMAGE, value=5}]),

		CardData.new("a_shield_wall", "Shield Wall", "Gain 6 shield.",
			["force"], 2, false, "bunny_a", T.SELF,
			[{type=E.SHIELD, value=6}]),

		CardData.new("a_taunt", "Taunt", "Reduce all enemy counters by 1.",
			["force"], 1, false, "bunny_a", T.ALL_ENEMIES,
			[{type=E.REDUCE_COUNTER, value=1}]),

		CardData.new("a_fortify", "Fortify", "Give 4 shield to all allies in a row.",
			["force"], 2, false, "bunny_a", T.ROW_ALLY,
			[{type=E.SHIELD, value=4}]),

		CardData.new("a_grit", "Grit", "Gain 3 shield. (+3 bonus if HP below 50%.)",
			["force"], 1, false, "bunny_a", T.SELF,
			[{type=E.SHIELD, value=3, bonus_if_low_hp=3}]),

		CardData.new("a_iron_hide", "Iron Hide", "Gain 10 shield. Consumable.",
			["force"], 3, true, "bunny_a", T.SELF,
			[{type=E.SHIELD, value=10}]),
	]

# ── Bunny B — Damage / Hex ────────────────────────────────────────────────────
# Position: (1,0) mid left. Hex damage and column/row burst.
static func bunny_b_deck() -> Array:
	var E = CardData.EffectType
	var T = CardData.TargetType
	return [
		CardData.new("b_bolt1", "Hex Bolt", "Deal 6 damage.",
			["hex"], 3, false, "bunny_b", T.SINGLE_ENEMY,
			[{type=E.DAMAGE, value=6}]),

		CardData.new("b_bolt2", "Hex Bolt", "Deal 6 damage.",
			["hex"], 3, false, "bunny_b", T.SINGLE_ENEMY,
			[{type=E.DAMAGE, value=6}]),

		CardData.new("b_jinx", "Jinx", "Apply 2 weakness to enemy.",
			["hex"], 2, false, "bunny_b", T.SINGLE_ENEMY,
			[{type=E.WEAKNESS, value=2}]),

		CardData.new("b_dark_pulse", "Dark Pulse", "Deal 4 damage to a row of enemies.",
			["hex"], 4, false, "bunny_b", T.ROW_ENEMY,
			[{type=E.DAMAGE, value=4}]),

		CardData.new("b_hex_shard", "Hex Shard", "Deal 3 damage to a column of enemies.",
			["hex"], 2, false, "bunny_b", T.COL_ENEMY,
			[{type=E.DAMAGE, value=3}]),

		CardData.new("b_overclock", "Overclock", "Reduce all ally counters by 2. Consumable.",
			["hex"], 4, true, "bunny_b", T.ALL_ALLIES,
			[{type=E.REDUCE_COUNTER, value=2}]),
	]

# ── Bunny C — Support / Charm ─────────────────────────────────────────────────
# Position: (0,1) back center. Healing and shields, shares column with Bunny A.
static func bunny_c_deck() -> Array:
	var E = CardData.EffectType
	var T = CardData.TargetType
	return [
		CardData.new("c_mend1", "Mend", "Heal an ally for 6.",
			["charm"], 2, false, "bunny_c", T.SINGLE_ALLY,
			[{type=E.HEAL, value=6}]),

		CardData.new("c_mend2", "Mend", "Heal an ally for 6.",
			["charm"], 2, false, "bunny_c", T.SINGLE_ALLY,
			[{type=E.HEAL, value=6}]),

		CardData.new("c_bolster", "Bolster", "Give 4 shield to an ally.",
			["charm"], 2, false, "bunny_c", T.SINGLE_ALLY,
			[{type=E.SHIELD, value=4}]),

		CardData.new("c_clarity", "Clarity", "Reduce an ally's counter by 2.",
			["charm"], 1, false, "bunny_c", T.SINGLE_ALLY,
			[{type=E.REDUCE_COUNTER, value=2}]),

		CardData.new("c_ward", "Ward", "Give 3 shield to all allies in a column.",
			["charm"], 3, false, "bunny_c", T.COL_ALLY,
			[{type=E.SHIELD, value=3}]),

		CardData.new("c_elixir", "Elixir", "Heal all allies for 5. Consumable.",
			["charm"], 3, true, "bunny_c", T.ALL_ALLIES,
			[{type=E.HEAL, value=5}]),
	]

# ── Enemy definitions ─────────────────────────────────────────────────────────
# grid_pos is on the enemy 3x3. Intents are cycled.
# Attack types: "attack" (single random bunny), "attack_row" (player row),
#               "attack_col" (player column), "attack_all"
static func get_enemies() -> Array:
	return [
		{
			id = "goblin",
			unit_name = "Goblin",
			max_hp = 15,
			max_counter = 3,
			color = Color(0.55, 0.75, 0.35),
			grid_pos = Vector2i(0, 0),
			intent_list = [
				{type = "attack", value = 4, label = "ATK 4"},
			],
		},
		{
			id = "golem",
			unit_name = "Stone Golem",
			max_hp = 28,
			max_counter = 5,
			color = Color(0.55, 0.55, 0.6),
			grid_pos = Vector2i(1, 1),
			# Column Crush: hits all bunnies in player col 1 (Bunny A + Bunny C)
			intent_list = [
				{type = "attack_col", value = 3, col = 1, label = "COL ATK 3"},
			],
		},
		{
			id = "witch",
			unit_name = "Shadow Witch",
			max_hp = 12,
			max_counter = 2,
			color = Color(0.6, 0.3, 0.75),
			grid_pos = Vector2i(2, 2),
			intent_list = [
				{type = "attack", value = 3, label = "ATK 3"},
				{type = "attack",  value = 2, weakness = 1, label = "ATK 2 + WEAK"},
			],
		},
	]

static func get_all_decks() -> Dictionary:
	return {
		"bunny_a": bunny_a_deck(),
		"bunny_b": bunny_b_deck(),
		"bunny_c": bunny_c_deck(),
	}

# ── Starter deck — used in "starter" mode (same 5 cards for every bunny) ─────
# Tonic (Potions, consumable) · Ward (Charms) · Swap (Transfiguration)
# Sting (Hexes) · Research (Herbology stub) · all cost 1 mana
static func starter_deck(owner_id: String) -> Array:
	var E = CardData.EffectType
	var T = CardData.TargetType
	return [
		CardData.new(owner_id + "_tonic",    "Tonic",
			"Heal a target for 5. Consumable.",
			["potions"], 1, true,  owner_id, T.SINGLE_ALLY,
			[{type=E.HEAL, value=5}]),

		CardData.new(owner_id + "_ward",     "Ward",
			"Apply 3 shield to a target.",
			["charms"], 1, false, owner_id, T.SINGLE_ALLY,
			[{type=E.SHIELD, value=3}]),

		CardData.new(owner_id + "_swap",     "Swap",
			"Select two allies to switch positions.",
			["transfiguration"], 1, false, owner_id, T.SINGLE_ALLY,
			[{type=E.SWAP, value=0}]),

		CardData.new(owner_id + "_sting",    "Sting",
			"Deal 3 damage to an enemy.",
			["hexes"], 1, false, owner_id, T.SINGLE_ENEMY,
			[{type=E.DAMAGE, value=3}]),

		CardData.new(owner_id + "_research", "Research",
			"Add data to the codex.",
			["herbology"], 1, false, owner_id, T.SELF,
			[{type=E.RESEARCH, value=0}]),
	]

# ── AoE decks — used in "aoe" test mode ──────────────────────────────────────
# Bunny A: mixed (Slash + Pierce + Strike + Block)
static func aoe_deck(owner_id: String) -> Array:
	var E = CardData.EffectType
	var T = CardData.TargetType
	return [
		CardData.new(owner_id + "_slash1",  "Slash",
			"Deal 6 damage to a row of enemies.",
			[], 3, false, owner_id, T.ROW_ENEMY, [{type=E.DAMAGE, value=6}]),
		CardData.new(owner_id + "_slash2",  "Slash",
			"Deal 6 damage to a row of enemies.",
			[], 3, false, owner_id, T.ROW_ENEMY, [{type=E.DAMAGE, value=6}]),
		CardData.new(owner_id + "_pierce1", "Pierce",
			"Deal 6 damage to a column of enemies.",
			[], 3, false, owner_id, T.COL_ENEMY, [{type=E.DAMAGE, value=6}]),
		CardData.new(owner_id + "_pierce2", "Pierce",
			"Deal 6 damage to a column of enemies.",
			[], 3, false, owner_id, T.COL_ENEMY, [{type=E.DAMAGE, value=6}]),
		CardData.new(owner_id + "_strike",  "Strike",
			"Deal 8 damage.",
			[], 2, false, owner_id, T.SINGLE_ENEMY, [{type=E.DAMAGE, value=8}]),
		CardData.new(owner_id + "_block",   "Block",
			"Gain 10 shield.",
			[], 2, false, owner_id, T.SELF, [{type=E.SHIELD, value=10}]),
	]

# Bunny B: Slash specialist (row attacks)
static func slash_deck(owner_id: String) -> Array:
	var E = CardData.EffectType
	var T = CardData.TargetType
	return [
		CardData.new(owner_id + "_slash1", "Slash", "Deal 6 damage to a row of enemies.",
			[], 3, false, owner_id, T.ROW_ENEMY, [{type=E.DAMAGE, value=6}]),
		CardData.new(owner_id + "_slash2", "Slash", "Deal 6 damage to a row of enemies.",
			[], 3, false, owner_id, T.ROW_ENEMY, [{type=E.DAMAGE, value=6}]),
		CardData.new(owner_id + "_slash3", "Slash", "Deal 6 damage to a row of enemies.",
			[], 3, false, owner_id, T.ROW_ENEMY, [{type=E.DAMAGE, value=6}]),
		CardData.new(owner_id + "_slash4", "Slash", "Deal 6 damage to a row of enemies.",
			[], 3, false, owner_id, T.ROW_ENEMY, [{type=E.DAMAGE, value=6}]),
		CardData.new(owner_id + "_block1", "Block", "Gain 10 shield.",
			[], 2, false, owner_id, T.SELF, [{type=E.SHIELD, value=10}]),
		CardData.new(owner_id + "_block2", "Block", "Gain 10 shield.",
			[], 2, false, owner_id, T.SELF, [{type=E.SHIELD, value=10}]),
	]

# Bunny C: Pierce specialist (column attacks)
static func pierce_deck(owner_id: String) -> Array:
	var E = CardData.EffectType
	var T = CardData.TargetType
	return [
		CardData.new(owner_id + "_pierce1", "Pierce", "Deal 6 damage to a column of enemies.",
			[], 3, false, owner_id, T.COL_ENEMY, [{type=E.DAMAGE, value=6}]),
		CardData.new(owner_id + "_pierce2", "Pierce", "Deal 6 damage to a column of enemies.",
			[], 3, false, owner_id, T.COL_ENEMY, [{type=E.DAMAGE, value=6}]),
		CardData.new(owner_id + "_pierce3", "Pierce", "Deal 6 damage to a column of enemies.",
			[], 3, false, owner_id, T.COL_ENEMY, [{type=E.DAMAGE, value=6}]),
		CardData.new(owner_id + "_pierce4", "Pierce", "Deal 6 damage to a column of enemies.",
			[], 3, false, owner_id, T.COL_ENEMY, [{type=E.DAMAGE, value=6}]),
		CardData.new(owner_id + "_block1", "Block", "Gain 10 shield.",
			[], 2, false, owner_id, T.SELF, [{type=E.SHIELD, value=10}]),
		CardData.new(owner_id + "_block2", "Block", "Gain 10 shield.",
			[], 2, false, owner_id, T.SELF, [{type=E.SHIELD, value=10}]),
	]

# ── Bare Bones deck — used by all three bunnies in "bare_bones" test mode ─────
# Three Strikes (5 dmg, SINGLE_ENEMY) + three Blocks (5 shield, SELF), 2 mana each.
static func bare_bones_deck(owner_id: String) -> Array:
	var E = CardData.EffectType
	var T = CardData.TargetType
	return [
		CardData.new(owner_id + "_strike1", "Strike", "Deal 8 damage.",
			[], 2, false, owner_id, T.SINGLE_ENEMY, [{type=E.DAMAGE, value=8}]),
		CardData.new(owner_id + "_strike2", "Strike", "Deal 8 damage.",
			[], 2, false, owner_id, T.SINGLE_ENEMY, [{type=E.DAMAGE, value=8}]),
		CardData.new(owner_id + "_strike3", "Strike", "Deal 8 damage.",
			[], 2, false, owner_id, T.SINGLE_ENEMY, [{type=E.DAMAGE, value=8}]),
		CardData.new(owner_id + "_block1", "Block", "Gain 10 shield.",
			[], 2, false, owner_id, T.SELF, [{type=E.SHIELD, value=10}]),
		CardData.new(owner_id + "_block2", "Block", "Gain 10 shield.",
			[], 2, false, owner_id, T.SELF, [{type=E.SHIELD, value=10}]),
		CardData.new(owner_id + "_block3", "Block", "Gain 10 shield.",
			[], 2, false, owner_id, T.SELF, [{type=E.SHIELD, value=10}]),
	]
