class_name CardDefinitions

# Returns full starting deck for all three bunnies
static func get_all_decks() -> Dictionary:
	return {
		"bunny_a": get_bunny_a_deck(),
		"bunny_b": get_bunny_b_deck(),
		"bunny_c": get_bunny_c_deck(),
	}

# ── Bunny A: Brawler ──────────────────────────────────────────────────────────
static func get_bunny_a_deck() -> Array:
	return [
		CardData.new("a_kick", "Bunny Kick", "Deal 3 damage.",
			["force"], false, "bunny_a",
			CardData.TargetType.SINGLE_ENEMY,
			[{type=CardData.EffectType.DAMAGE, value=3}]),

		CardData.new("a_kick2", "Bunny Kick", "Deal 3 damage.",
			["force"], false, "bunny_a",
			CardData.TargetType.SINGLE_ENEMY,
			[{type=CardData.EffectType.DAMAGE, value=3}]),

		CardData.new("a_smash", "Carrot Smash", "Deal 6 damage. Consumable.",
			["force"], true, "bunny_a",
			CardData.TargetType.SINGLE_ENEMY,
			[{type=CardData.EffectType.DAMAGE, value=6}]),

		CardData.new("a_guard", "Guard Stance", "Gain 3 shield.",
			["force"], false, "bunny_a",
			CardData.TargetType.SELF,
			[{type=CardData.EffectType.SHIELD, value=3}]),

		CardData.new("a_hop", "Counter Hop", "Deal 2 damage. Reduce own counter by 1.",
			["force"], false, "bunny_a",
			CardData.TargetType.SINGLE_ENEMY,
			[{type=CardData.EffectType.DAMAGE, value=2},
			 {type=CardData.EffectType.REDUCE_COUNTER, value=1, target="self"}]),
	]

# ── Bunny B: Hexer ────────────────────────────────────────────────────────────
static func get_bunny_b_deck() -> Array:
	return [
		CardData.new("b_bolt", "Hex Bolt", "Deal 2 damage. Apply 1 weakness.",
			["hex"], false, "bunny_b",
			CardData.TargetType.SINGLE_ENEMY,
			[{type=CardData.EffectType.DAMAGE, value=2},
			 {type=CardData.EffectType.WEAKNESS, value=1}]),

		CardData.new("b_bolt2", "Hex Bolt", "Deal 2 damage. Apply 1 weakness.",
			["hex"], false, "bunny_b",
			CardData.TargetType.SINGLE_ENEMY,
			[{type=CardData.EffectType.DAMAGE, value=2},
			 {type=CardData.EffectType.WEAKNESS, value=1}]),

		CardData.new("b_curse", "Dark Curse", "Apply 3 weakness to target enemy.",
			["hex"], false, "bunny_b",
			CardData.TargetType.SINGLE_ENEMY,
			[{type=CardData.EffectType.WEAKNESS, value=3}]),

		CardData.new("b_nova", "Hex Nova", "Deal 2 damage to ALL enemies. Consumable.",
			["hex"], true, "bunny_b",
			CardData.TargetType.ALL_ENEMIES,
			[{type=CardData.EffectType.DAMAGE, value=2}]),

		CardData.new("b_drain", "Life Drain", "Deal 3 damage. Heal self for 2.",
			["hex"], false, "bunny_b",
			CardData.TargetType.SINGLE_ENEMY,
			[{type=CardData.EffectType.DAMAGE, value=3},
			 {type=CardData.EffectType.HEAL, value=2, target="self"}]),
	]

# ── Bunny C: Support ──────────────────────────────────────────────────────────
static func get_bunny_c_deck() -> Array:
	return [
		CardData.new("c_heal", "Carrot Heal", "Heal an ally for 4.",
			["charm"], false, "bunny_c",
			CardData.TargetType.SINGLE_ALLY,
			[{type=CardData.EffectType.HEAL, value=4}]),

		CardData.new("c_heal2", "Carrot Heal", "Heal an ally for 4.",
			["charm"], false, "bunny_c",
			CardData.TargetType.SINGLE_ALLY,
			[{type=CardData.EffectType.HEAL, value=4}]),

		CardData.new("c_shield", "Shield Aura", "Give an ally 3 shield.",
			["charm"], false, "bunny_c",
			CardData.TargetType.SINGLE_ALLY,
			[{type=CardData.EffectType.SHIELD, value=3}]),

		CardData.new("c_haste", "Haste Charm", "Reduce an ally's counter by 2. Consumable.",
			["charm"], true, "bunny_c",
			CardData.TargetType.SINGLE_ALLY,
			[{type=CardData.EffectType.REDUCE_COUNTER, value=2}]),

		CardData.new("c_draw", "Lucky Clover", "Draw 1 extra card from each bunny.",
			["charm"], false, "bunny_c",
			CardData.TargetType.SELF,
			[{type=CardData.EffectType.DRAW, value=1}]),
	]

# ── Enemy intents ─────────────────────────────────────────────────────────────
static func get_enemies() -> Array:
	return [
		{
			id = "goblin",
			unit_name = "Goblin",
			max_hp = 15,
			max_counter = 3,
			color = Color(0.6, 0.3, 0.1),
			intent_list = [
				{type = "attack", value = 4, label = "ATK 4"},
			]
		},
		{
			id = "wolf",
			unit_name = "Wolf",
			max_hp = 22,
			max_counter = 4,
			color = Color(0.4, 0.4, 0.5),
			intent_list = [
				{type = "attack", value = 6, label = "ATK 6"},
			]
		},
		{
			id = "witch",
			unit_name = "Dark Witch",
			max_hp = 12,
			max_counter = 2,
			color = Color(0.5, 0.1, 0.6),
			intent_list = [
				{type = "attack_all", value = 2, label = "ATK ALL 2"},
			]
		},
	]
