class_name UnitData

var id: String = ""
var unit_name: String = ""
var max_hp: int = 20
var current_hp: int = 20
var max_counter: int = 3
var current_counter: int = 3
var shield: int = 0
var weakness: int = 0       # stacks; consumed on next hit taken
var is_enemy: bool = false
var color: Color = Color.WHITE

# Player units only
var deck: Array = []        # Array[CardData] draw pile
var discard: Array = []     # Array[CardData] discard pile
var owner_id: String = ""

# Enemy units only
var intent_list: Array = [] # cycle through these
var intent_index: int = 0

func current_intent() -> Dictionary:
	if intent_list.is_empty():
		return {}
	return intent_list[intent_index % intent_list.size()]

func advance_intent() -> void:
	intent_index = (intent_index + 1) % max(intent_list.size(), 1)

func is_dead() -> bool:
	return current_hp <= 0

func take_damage(amount: int) -> int:
	# Apply weakness bonus
	var bonus = weakness
	weakness = 0
	var total = amount + bonus
	# Absorb shield first
	var absorbed = min(shield, total)
	shield -= absorbed
	total -= absorbed
	current_hp -= total
	current_hp = max(current_hp, 0)
	return total  # actual damage dealt (after shield)

func heal(amount: int) -> void:
	current_hp = min(current_hp + amount, max_hp)

func add_shield(amount: int) -> void:
	shield += amount

func reduce_counter(amount: int) -> void:
	current_counter = max(current_counter - amount, 0)

# Draw up to n cards from deck into hand, return drawn cards
func draw_cards(n: int) -> Array:
	var drawn = []
	for i in range(n):
		if deck.is_empty():
			reshuffle()
		if deck.is_empty():
			break
		drawn.append(deck.pop_back())
	return drawn

func reshuffle() -> void:
	deck.append_array(discard)
	discard.clear()
	deck.shuffle()

func discard_card(card: CardData) -> void:
	if not card.consumable:
		discard.append(card)
	# consumable cards are just gone
