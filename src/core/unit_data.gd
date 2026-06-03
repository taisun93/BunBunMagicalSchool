class_name UnitData

var id: String = ""
var unit_name: String = ""
var max_hp: int = 20
var current_hp: int = 20
var max_counter: int = 3
var current_counter: int = 3
var shield: int = 0
var attack: int = 0         # auto-attack damage when counter expires (0 = no auto-attack)
var weakness: int = 0       # stacks; consumed on next hit taken
var is_enemy: bool = false
var color: Color = Color.WHITE
var grid_pos: Vector2i = Vector2i(0, 0)  # (row, col) on their side's 3x3 grid

# Player units only
var deck: Array = []        # draw pile, Array[CardData]
var discard: Array = []     # discard pile
var owner_id: String = ""   # matches card.owner_id

# Enemy units only
var intent_list: Array = [] # cycle of intent dicts
var intent_index: int = 0

func current_intent() -> Dictionary:
	if intent_list.is_empty():
		return {}
	return intent_list[intent_index % intent_list.size()]

func advance_intent() -> void:
	if intent_list.size() > 0:
		intent_index = (intent_index + 1) % intent_list.size()

func is_dead() -> bool:
	return current_hp <= 0

## Apply damage, accounting for shield and weakness stacks. Returns damage dealt after shield.
func take_damage(base_amount: int) -> int:
	var total = base_amount + weakness
	weakness = 0
	var absorbed = min(shield, total)
	shield = max(shield - absorbed, 0)
	total -= absorbed
	current_hp = max(current_hp - total, 0)
	return total

func heal(amount: int) -> void:
	current_hp = min(current_hp + amount, max_hp)

func add_shield(amount: int) -> void:
	shield += amount

func reduce_counter(amount: int) -> void:
	current_counter = max(current_counter - amount, 0)

func hp_pct() -> float:
	return float(current_hp) / float(max_hp) if max_hp > 0 else 0.0

# ── Deck management ───────────────────────────────────────────────────────────

func draw_cards(n: int) -> Array:
	var drawn: Array = []
	for _i in range(n):
		if deck.is_empty():
			_reshuffle()
		if deck.is_empty():
			break
		drawn.append(deck.pop_back())
	return drawn

func discard_card(card: CardData) -> void:
	if not card.consumable:
		discard.append(card)
	# consumable cards are permanently removed

func return_to_bottom(card: CardData) -> void:
	deck.insert(0, card)

func _reshuffle() -> void:
	deck.append_array(discard)
	discard.clear()
	deck.shuffle()
