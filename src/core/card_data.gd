class_name CardData
extends Resource

enum TargetType {
	SINGLE_ENEMY,
	ALL_ENEMIES,
	SINGLE_ALLY,
	SELF
}

enum EffectType {
	DAMAGE,
	HEAL,
	SHIELD,
	REDUCE_COUNTER,
	DRAW,
	WEAKNESS  # enemy takes +1 dmg per stack next hit
}

var id: String = ""
var card_name: String = ""
var description: String = ""
var tags: Array = []          # e.g. ["force"], ["hex"], ["charm"]
var consumable: bool = false
var owner_id: String = ""     # "bunny_a", "bunny_b", "bunny_c"
var target_type: TargetType = TargetType.SINGLE_ENEMY
var effects: Array = []       # Array of {type: EffectType, value: int}

func _init(p_id: String = "", p_name: String = "", p_desc: String = "",
		p_tags: Array = [], p_consumable: bool = false, p_owner: String = "",
		p_target: TargetType = TargetType.SINGLE_ENEMY, p_effects: Array = []) -> void:
	id = p_id
	card_name = p_name
	description = p_desc
	tags = p_tags
	consumable = p_consumable
	owner_id = p_owner
	target_type = p_target
	effects = p_effects

func copy() -> CardData:
	return CardData.new(id, card_name, description, tags.duplicate(),
		consumable, owner_id, target_type, effects.duplicate(true))
