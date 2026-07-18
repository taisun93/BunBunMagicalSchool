extends RefCounted
## Shared persistent demo state: deck, tutorial flags, party & card defs.
## Accessed statically via preload — never instantiated. Persists across nights
## and across leaving/re-entering the demo within a Godot session.
##
## Cards are "specs" (Dictionaries) that carry BOTH display fields (name/school/
## text) AND the data needed to build a real combat CardData with a coded effect
## (cost/consumable/target/effects). make_card() turns a spec into a CardData the
## combat engine can actually execute — no placeholder no-op cards.

const PARTY := [
	{ name = "Thistle", hp = 20, atk = 5, school = "Charms" },
	{ name = "Clover",  hp = 14, atk = 7, school = "Hexes" },
	{ name = "Pip",     hp = 26, atk = 3, school = "Force" },
]

static var deck: Array = []
static var seen_nav_tutorial: bool = false
static var seen_combat_tutorial: bool = false
static var _ready_done: bool = false

# ── Card specs (each maps to a real, coded CardData effect) ────────────────────
static func starter_specs() -> Array:
	var E = CardData.EffectType
	var T = CardData.TargetType
	return [
		{ id = "sting", name = "Sting", school = "Hexes", text = "Deal 3 damage to an enemy.",
			cost = 1, consumable = false, target = T.SINGLE_ENEMY, effects = [{ type = E.DAMAGE, value = 3 }] },
		{ id = "ward", name = "Ward", school = "Charms", text = "Give an ally 3 shield.",
			cost = 1, consumable = false, target = T.SINGLE_ALLY, effects = [{ type = E.SHIELD, value = 3 }] },
		{ id = "tonic", name = "Tonic", school = "Potions", text = "Heal an ally for 5. Consumable.",
			cost = 1, consumable = true, target = T.SINGLE_ALLY, effects = [{ type = E.HEAL, value = 5 }] },
		{ id = "swap", name = "Swap", school = "Transfiguration", text = "Swap two allies' positions.",
			cost = 1, consumable = false, target = T.SINGLE_ALLY, effects = [{ type = E.SWAP, value = 0 }] },
		{ id = "sow", name = "Sow", school = "Herbology", text = "Coax an ally onward — reduce their counter by 1.",
			cost = 1, consumable = false, target = T.SINGLE_ALLY, effects = [{ type = E.REDUCE_COUNTER, value = 1 }] },
	]

static func reward_specs() -> Array:
	var E = CardData.EffectType
	var T = CardData.TargetType
	return [
		{ id = "hex_bolt", name = "Hex Bolt", school = "Hexes", text = "Deal 6 damage to an enemy.",
			cost = 3, consumable = false, target = T.SINGLE_ENEMY, effects = [{ type = E.DAMAGE, value = 6 }] },
		{ id = "mend", name = "Mend", school = "Charms", text = "Heal an ally for 6.",
			cost = 2, consumable = false, target = T.SINGLE_ALLY, effects = [{ type = E.HEAL, value = 6 }] },
		{ id = "bramble", name = "Bramble", school = "Herbology", text = "Deal 3 damage to a column of enemies.",
			cost = 3, consumable = false, target = T.COL_ENEMY, effects = [{ type = E.DAMAGE, value = 3 }] },
		{ id = "shuffle", name = "Shuffle", school = "Transfiguration", text = "Swap two allies on the grid.",
			cost = 1, consumable = false, target = T.SINGLE_ALLY, effects = [{ type = E.SWAP, value = 0 }] },
		{ id = "bash", name = "Bash", school = "Force", text = "Deal 5 damage to an enemy.",
			cost = 2, consumable = false, target = T.SINGLE_ENEMY, effects = [{ type = E.DAMAGE, value = 5 }] },
		{ id = "jinx", name = "Jinx", school = "Hexes", text = "Apply 2 Weak to an enemy.",
			cost = 2, consumable = false, target = T.SINGLE_ENEMY, effects = [{ type = E.WEAKNESS, value = 2 }] },
		{ id = "bolster", name = "Bolster", school = "Charms", text = "Give an ally 4 shield.",
			cost = 2, consumable = false, target = T.SINGLE_ALLY, effects = [{ type = E.SHIELD, value = 4 }] },
		{ id = "elixir", name = "Elixir", school = "Potions", text = "Heal all allies for 5. Consumable.",
			cost = 3, consumable = true, target = T.ALL_ALLIES, effects = [{ type = E.HEAL, value = 5 }] },
	]

static func ensure_ready() -> void:
	if not _ready_done:
		_ready_done = true
		deck = starter_specs().duplicate(true)

## Return 3 distinct random reward specs.
static func draft_three() -> Array:
	var pool := reward_specs()
	pool.shuffle()
	return pool.slice(0, 3)

## Build a real combat CardData from a spec (owner assigned later by the fight).
static func make_card(spec: Dictionary) -> CardData:
	return CardData.new(
		spec.id, spec.name, spec.text, [String(spec.school).to_lower()],
		spec.cost, spec.get("consumable", false), "",
		spec.target, spec.effects.duplicate(true))
