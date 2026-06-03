class_name CardData
extends Resource

enum TargetType {
	SINGLE_ENEMY,   # click one enemy
	SINGLE_ALLY,    # click one ally
	SELF,           # auto-target owner
	ROW_ENEMY,      # all enemies in clicked enemy's row
	COL_ENEMY,      # all enemies in clicked enemy's column
	ROW_ALLY,       # all allies in clicked ally's row
	COL_ALLY,       # all allies in clicked ally's column
	ALL_ENEMIES,
	ALL_ALLIES,
}

enum EffectType {
	DAMAGE,
	HEAL,
	SHIELD,
	REDUCE_COUNTER,
	WEAKNESS,
	SWAP,      # swap grid positions with a target ally (visual move TBD)
	RESEARCH,  # add entry to codex (stub — codex system TBD)
}

var id: String = ""
var card_name: String = ""
var description: String = ""
var tags: Array = []
var mana_cost: int = 1
var consumable: bool = false
var owner_id: String = ""
var target_type: TargetType = TargetType.SINGLE_ENEMY
var effects: Array = []
# effects entries: {type: EffectType, value: int}
# optional key: bonus_if_low_hp (int) — extra shield value if owner HP < 50%

func _init(
		p_id: String = "", p_name: String = "", p_desc: String = "",
		p_tags: Array = [], p_cost: int = 1, p_consumable: bool = false,
		p_owner: String = "", p_target: TargetType = TargetType.SINGLE_ENEMY,
		p_effects: Array = []) -> void:
	id = p_id
	card_name = p_name
	description = p_desc
	tags = p_tags
	mana_cost = p_cost
	consumable = p_consumable
	owner_id = p_owner
	target_type = p_target
	effects = p_effects

func copy() -> CardData:
	return CardData.new(id, card_name, description, tags.duplicate(),
		mana_cost, consumable, owner_id, target_type, effects.duplicate(true))

## True if this card needs the player to click a target unit
func needs_targeting() -> bool:
	return target_type not in [TargetType.SELF, TargetType.ALL_ENEMIES, TargetType.ALL_ALLIES]

## True if any effect is SWAP (two-step targeting: pick source, then destination)
func is_swap() -> bool:
	for fx in effects:
		if fx.type == EffectType.SWAP:
			return true
	return false

## True if the target must be an enemy
func targets_enemy() -> bool:
	return target_type in [
		TargetType.SINGLE_ENEMY, TargetType.ROW_ENEMY,
		TargetType.COL_ENEMY, TargetType.ALL_ENEMIES
	]
