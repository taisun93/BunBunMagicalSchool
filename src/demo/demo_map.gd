extends Control
## Demo map — night-exploration node graph view (proof of concept).
##
## Data-driven: the graph (node positions, display types, edges, and weighted
## per-node ENCOUNTER TABLES) comes from demo_map_data.gd — nothing about the
## layout is hardcoded here. On arrival the view rolls one encounter from the
## node's table (today a single 100%-weight entry) and routes by its `kind`:
## combat launches the real battle, rest offers a tunnel dig, event/boss/start
## show text. Travel is gated to edges and costs energy; running out — or End
## Run — ends the night. Tunnels dug at rest nodes persist between runs.
## Drawn as numbered circles; no art. Renaming this to a generic map.gd later is
## just a matter of feeding in a different map definition.

const R := 24.0            # node radius
const HIT := 28.0          # click radius
const MAX_ENERGY := 40
const TRAVEL_COST := 5
const TUNNEL_COST := 15

const RealCombat := preload("res://src/combat/combat.tscn")
const RewardDraft := preload("res://src/demo/reward_draft.gd")
const DemoState := preload("res://src/demo/demo_state.gd")
const MapData := preload("res://src/demo/demo_map_data.gd")

const NAV_TUTORIAL := "How to explore\n\n• Click a room connected to your current one (green ring) to travel there — each hop costs 5 energy.\n• Rest points (blue) let you dig a permanent tunnel back for 15 energy; it stays open on future nights.\n• Combat rooms start a fight; reach the boss at the top.\n• Run out of energy or press End Run and the night ends — you restart the next night fresh, but tunnels persist."

const COMBAT_TUTORIAL := "How combat works\n\n• Each unit has a counter that ticks down — at 0 it attacks, then resets.\n• Mana fills as time ticks. When it reaches the threshold it's your turn: play a card by clicking it then a target, or dragging it onto one.\n• Press Skip to pass and let time keep ticking.\n• Defeat every enemy to win. If all your bunnies fall, the run ends."

# Node display type -> fill color
const TYPE_COLOR := {
	"start":  Color(0.45, 0.82, 0.55),
	"boss":   Color(0.86, 0.36, 0.42),
	"rest":   Color(0.45, 0.70, 0.95),
	"combat": Color(0.82, 0.52, 0.46),
	"event":  Color(0.92, 0.82, 0.42),
}

# ── Persistent across runs (survives new nights + re-entering the demo) ────────
static var dug_edges: Array = []   # [Vector2i] tunnels dug at rest nodes
static var night: int = 1

var nodes: Array = []      # [{ id, type, pos, encounters, visited }]
var edges: Array = []      # [Vector2i(a, b)] — endpoints are node IDs
var rest_prev: Dictionary = {}   # node id -> tunnel-target id (from map data)
var current: int = 10
var energy: int = MAX_ENERGY

var _by_id: Dictionary = {}      # node id -> node dict
var _start_node: int = 10
var _font: Font
var _status: Label
var _energy_label: Label
var _energy_bar: ProgressBar
var _popup_layer: Control
var _popup_label: Label
var _popup_action_btn: Button
var _popup_continue_btn: Button
var _popup_action: Callable = Callable()
var _pending_new_night: bool = false
var _combat_node: int = -1
var _combat_overlay = null
var _reward_overlay: Control = null
var _pending_combat_start: int = -1
var _pending_combat_battle: String = ""
var _last_deaths: int = 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font
	DemoState.ensure_ready()
	_build_graph()
	_build_ui()
	queue_redraw()
	_update_hud()
	if not DemoState.seen_nav_tutorial:
		DemoState.seen_nav_tutorial = true
		_show_popup(NAV_TUTORIAL)

# ── Graph (built from fed-in map data) ────────────────────────────────────────
func _build_graph() -> void:
	var data := MapData.build()
	_start_node = data.start
	rest_prev = data.rest_prev
	nodes.clear()
	_by_id.clear()
	for d in data.nodes:
		var nd := { id = d.id, type = d.type, pos = d.pos, encounters = d.encounters, visited = d.id == _start_node }
		nodes.append(nd)
		_by_id[d.id] = nd
	edges = data.edges.duplicate()
	edges.append_array(dug_edges)   # re-apply persisted tunnels
	current = _start_node

func _node(id: int) -> Dictionary:
	return _by_id[id]

## Pick one encounter from a node's weighted table. Today every table holds a
## single 100%-weight entry, but weighted odds work with no further changes.
func _roll_encounter(node: Dictionary) -> Dictionary:
	var table: Array = node.encounters
	if table.is_empty():
		return {}
	var total := 0.0
	for entry in table:
		total += entry.weight
	var r := randf() * total
	for entry in table:
		r -= entry.weight
		if r <= 0.0:
			return entry.enc
	return table[-1].enc

# ── Drawing ───────────────────────────────────────────────────────────────────
func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.09, 0.08, 0.14), true)

	# Edges (dug tunnels drawn in amber)
	for e in edges:
		var col := Color(0.85, 0.65, 0.35) if _is_dug(e) else Color(0.32, 0.30, 0.46)
		draw_line(_node(e.x).pos, _node(e.y).pos, col, 4.0)

	# Nodes
	for nd in nodes:
		var p: Vector2 = nd.pos
		var fill: Color = TYPE_COLOR.get(nd.type, Color(0.5, 0.5, 0.5))
		if not nd.visited and nd.id != current:
			fill = fill.darkened(0.35)
		draw_circle(p, R, fill)

		# State ring: current = gold, reachable = green, else dark
		var ring := Color(0.15, 0.15, 0.20)
		var ring_w := 2.0
		if nd.id == current:
			ring = Color(1.0, 0.85, 0.25); ring_w = 5.0
		elif _is_adjacent(current, nd.id):
			ring = Color(0.5, 0.95, 0.5); ring_w = 3.0
		draw_arc(p, R, 0.0, TAU, 48, ring, ring_w, true)

		# Node number, centered
		var num := str(nd.id)
		var nsz := _font.get_string_size(num, HORIZONTAL_ALIGNMENT_CENTER, -1, 18)
		draw_string(_font, Vector2(p.x - nsz.x / 2.0, p.y + nsz.y / 4.0), num,
			HORIZONTAL_ALIGNMENT_CENTER, -1, 18, Color(0.08, 0.06, 0.12))

		# Type tag, under the circle
		var tag := (nd.type as String).to_upper()
		var tsz := _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_CENTER, -1, 11)
		draw_string(_font, Vector2(p.x - tsz.x / 2.0, p.y + R + 15.0), tag,
			HORIZONTAL_ALIGNMENT_CENTER, -1, 11, Color(0.65, 0.65, 0.78))

	_draw_legend(Vector2(1180, 96))

func _draw_legend(origin: Vector2) -> void:
	var order := ["start", "rest", "combat", "boss"]
	var y := origin.y
	for t in order:
		draw_circle(Vector2(origin.x, y), 9.0, TYPE_COLOR[t])
		draw_string(_font, Vector2(origin.x + 18.0, y + 5.0), (t as String).capitalize(),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.8, 0.8, 0.88))
		y += 26.0

# ── UI (labels + energy + popup) ──────────────────────────────────────────────
func _build_ui() -> void:
	var title := Label.new()
	title.text = "Bunny Academy — night exploration  (demo map)"
	title.position = Vector2(24, 16)
	title.add_theme_font_size_override("font_size", 22)
	add_child(title)

	var hint := Label.new()
	hint.text = "Click a connected room to travel (−5 energy). Dig tunnels at rest nodes. Green ring = reachable."
	hint.position = Vector2(24, 46)
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.62, 0.62, 0.72))
	add_child(hint)

	_energy_label = Label.new()
	_energy_label.position = Vector2(24, 76)
	_energy_label.add_theme_font_size_override("font_size", 16)
	add_child(_energy_label)

	_energy_bar = ProgressBar.new()
	_energy_bar.position = Vector2(24, 100)
	_energy_bar.size = Vector2(320, 20)
	_energy_bar.min_value = 0
	_energy_bar.max_value = MAX_ENERGY
	_energy_bar.show_percentage = false
	add_child(_energy_bar)

	_status = Label.new()
	_status.position = Vector2(24, 130)
	_status.add_theme_font_size_override("font_size", 16)
	_status.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
	add_child(_status)

	var end_btn := Button.new()
	end_btn.text = "End Run"
	end_btn.position = Vector2(1120, 16)
	end_btn.size = Vector2(140, 36)
	end_btn.pressed.connect(_on_end_run_pressed)
	add_child(end_btn)

	var back := Button.new()
	back.text = "Debug Menu"
	back.position = Vector2(1280, 16)
	back.size = Vector2(144, 36)
	back.pressed.connect(_on_back_pressed)
	add_child(back)

	var deck_btn := Button.new()
	deck_btn.text = "Deck"
	deck_btn.position = Vector2(24, 162)
	deck_btn.size = Vector2(130, 34)
	deck_btn.pressed.connect(_show_deck)
	add_child(deck_btn)

	var party_btn := Button.new()
	party_btn.text = "Party"
	party_btn.position = Vector2(164, 162)
	party_btn.size = Vector2(130, 34)
	party_btn.pressed.connect(_show_party)
	add_child(party_btn)

	_build_popup()

func _build_popup() -> void:
	_popup_layer = Control.new()
	_popup_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup_layer.visible = false
	add_child(_popup_layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup_layer.add_child(center)

	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(500, 210)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 24)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	margin.add_child(vbox)

	_popup_label = Label.new()
	_popup_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_popup_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_popup_label.add_theme_font_size_override("font_size", 18)
	vbox.add_child(_popup_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	_popup_action_btn = Button.new()
	_popup_action_btn.visible = false
	_popup_action_btn.pressed.connect(_on_popup_action)
	btn_row.add_child(_popup_action_btn)

	_popup_continue_btn = Button.new()
	_popup_continue_btn.text = "Continue"
	_popup_continue_btn.pressed.connect(_on_continue_pressed)
	btn_row.add_child(_popup_continue_btn)

# ── Interaction ───────────────────────────────────────────────────────────────
func _gui_input(event: InputEvent) -> void:
	if _popup_layer.visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var idx := _node_at(event.position)
		if idx != -1:
			_try_move(idx)

func _node_at(pos: Vector2) -> int:
	for nd in nodes:
		if pos.distance_to(nd.pos) <= HIT:
			return nd.id
	return -1

func _try_move(idx: int) -> void:
	if idx == current:
		return
	if not _is_adjacent(current, idx):
		return
	if energy < TRAVEL_COST:
		_end_run("The party has no strength left to move. Night %d ends." % night)
		return
	energy -= TRAVEL_COST
	current = idx
	_node(idx).visited = true
	queue_redraw()
	_update_hud()
	if energy <= 0:
		_end_run("The party staggers into node %d and collapses — out of energy. Night %d ends." % [idx, night])
		return
	_resolve_encounter(idx, _roll_encounter(_node(idx)))

## Route the rolled encounter to the right handler by kind.
func _resolve_encounter(idx: int, enc: Dictionary) -> void:
	match enc.get("kind", ""):
		"combat":
			_start_combat(idx, enc.get("battle", ""))
		"rest":
			_show_rest_event(idx, enc.get("text", ""))
		_:
			# event / boss / start — text popup (boss is a stub for a future battle)
			_show_popup(enc.get("text", ""))

func _show_rest_event(idx: int, base: String) -> void:
	var prev: int = rest_prev.get(idx, -1)
	if prev == -1:
		_show_popup(base)
		return
	var dest := _dest_name(prev)
	if _is_dug(Vector2i(idx, prev)):
		_show_popup("%s\nThe tunnel to %s is already open." % [base, dest])
	elif energy >= TUNNEL_COST:
		_show_popup(
			"%s\nDig a tunnel to %s? Costs %d energy and stays open on future nights." % [base, dest, TUNNEL_COST],
			"Skip", "Dig tunnel (−%d)" % TUNNEL_COST, _dig_tunnel.bind(idx, prev))
	else:
		_show_popup("%s\nYou could dig a tunnel to %s, but it needs %d energy (you have %d)." % [base, dest, TUNNEL_COST, energy])

func _dig_tunnel(rest_id: int, prev_id: int) -> void:
	energy -= TUNNEL_COST
	var e := Vector2i(rest_id, prev_id)
	if not _is_dug(e):
		dug_edges.append(e)
		edges.append(e)
	_popup_layer.visible = false
	queue_redraw()
	_update_hud()
	if energy <= 0:
		_end_run("You dig through the last of your strength. Night %d ends." % night)

# ── Combat ────────────────────────────────────────────────────────────────────
func _start_combat(idx: int, battle: String) -> void:
	# First fight opens with the combat tutorial; Continue then launches the fight.
	if not DemoState.seen_combat_tutorial:
		DemoState.seen_combat_tutorial = true
		_pending_combat_start = idx
		_pending_combat_battle = battle
		_show_popup(COMBAT_TUTORIAL)
	else:
		_launch_combat(idx, battle)

func _launch_combat(idx: int, battle: String) -> void:
	_combat_node = idx
	CombatManager.test_mode = battle   # which prepared enemies to run (test_mode)
	# The fight uses YOUR strategy-layer deck, not hardcoded bunny decks.
	var strat_deck: Array = []
	for spec in DemoState.deck:
		strat_deck.append(DemoState.make_card(spec))
	CombatManager.custom_deck = strat_deck
	var c = RealCombat.instantiate()
	add_child(c)
	_combat_overlay = c
	c.manager.combat_ended.connect(_on_real_combat_ended)

func _on_real_combat_ended(won: bool) -> void:
	_last_deaths = 0
	if is_instance_valid(_combat_overlay):
		_last_deaths = _combat_overlay.manager.bunnies.filter(func(b): return b.is_dead()).size()
		_combat_overlay.queue_free()
	_combat_overlay = null
	energy = maxi(energy - _last_deaths * 10, 0)
	queue_redraw()
	_update_hud()
	if not won:
		_end_run("Your party was defeated at node %d. Night %d ends." % [_combat_node, night])
	elif energy <= 0:
		_end_run("The wounds cost the last of your energy. Night %d ends." % night)
	else:
		_show_reward()

func _show_reward() -> void:
	var r := RewardDraft.new()
	r.finished.connect(_on_reward_finished)
	add_child(r)
	_reward_overlay = r

func _on_reward_finished() -> void:
	if is_instance_valid(_reward_overlay):
		_reward_overlay.queue_free()
	_reward_overlay = null
	var msg := "Node %d cleared." % _combat_node
	if _last_deaths > 0:
		msg += " %d bunny down (-%d energy)." % [_last_deaths, _last_deaths * 10]
	_show_popup(msg)

# ── Run flow ──────────────────────────────────────────────────────────────────
func _end_run(msg: String) -> void:
	_pending_new_night = true
	_show_popup(msg, "Begin Night %d" % (night + 1))

func _start_next_night() -> void:
	night += 1
	energy = MAX_ENERGY
	current = _start_node
	for nd in nodes:
		nd.visited = (nd.id == _start_node)
	queue_redraw()
	_update_hud()

func _on_end_run_pressed() -> void:
	if _popup_layer.visible:
		return
	_end_run("You call it a night and slip back to the burrow. Night %d ends." % night)

func _on_popup_action() -> void:
	var act := _popup_action
	_popup_action = Callable()
	if act.is_valid():
		act.call()   # action handles closing / re-opening the popup

func _on_continue_pressed() -> void:
	_popup_layer.visible = false
	if _pending_new_night:
		_pending_new_night = false
		_start_next_night()
	elif _pending_combat_start >= 0:
		var n := _pending_combat_start
		var b := _pending_combat_battle
		_pending_combat_start = -1
		_launch_combat(n, b)

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://src/menus/debug_menu.tscn")

func _show_deck() -> void:
	if _popup_layer.visible:
		return
	var lines: Array = ["Deck — %d cards" % DemoState.deck.size(), ""]
	for c in DemoState.deck:
		lines.append("• %s   [%s]" % [c.name, c.school])
	_show_popup("\n".join(lines))

func _show_party() -> void:
	if _popup_layer.visible:
		return
	var lines: Array = ["Your bunnies", ""]
	for b in DemoState.PARTY:
		lines.append("• %s — HP %d, ATK %d   [%s]" % [b.name, b.hp, b.atk, b.school])
	_show_popup("\n".join(lines))

# ── Helpers ───────────────────────────────────────────────────────────────────
func _is_adjacent(a: int, b: int) -> bool:
	for e in edges:
		if (e.x == a and e.y == b) or (e.x == b and e.y == a):
			return true
	return false

func _is_dug(e: Vector2i) -> bool:
	for d in dug_edges:
		if (d.x == e.x and d.y == e.y) or (d.x == e.y and d.y == e.x):
			return true
	return false

func _dest_name(id: int) -> String:
	return "the start (node %d)" % id if _node(id).type == "start" else "rest node %d" % id

func _show_popup(text: String, continue_text := "Continue", action_text := "", action := Callable()) -> void:
	_popup_label.text = text
	_popup_continue_btn.text = continue_text
	if action_text != "" and action.is_valid():
		_popup_action_btn.text = action_text
		_popup_action_btn.visible = true
		_popup_action = action
	else:
		_popup_action_btn.visible = false
		_popup_action = Callable()
	_popup_layer.visible = true

func _update_hud() -> void:
	var nd: Dictionary = _node(current)
	_status.text = "Night %d   •   Location: node %d  (%s)" % [night, nd.id, (nd.type as String).capitalize()]
	_energy_label.text = "Energy: %d / %d" % [energy, MAX_ENERGY]
	_energy_bar.value = energy
