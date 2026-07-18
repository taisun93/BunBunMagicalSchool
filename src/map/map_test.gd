extends Control
## Map-layer proof of concept — bunny night exploration.
##
## Traverse a node graph room to room. Each hop spends energy and surfaces a
## random flavor message. Movement is restricted to rooms connected by an edge.
## Colored shapes + text only — no art assets.

const TRAVERSAL_COST := 3
const START_ENERGY := 20
const NODE_SIZE := Vector2(76, 76)

var nodes: Array = []       # [{ name, pos, visited }]
var edges: Array = []       # [Vector2i(i, j)]
var current: int = 0
var energy: int = START_ENERGY

var _buttons: Array = []
var _status: Label
var _popup_layer: Control
var _popup_label: Label

const MESSAGES := [
	"A dust bunny scurries into the shadows under the sofa.",
	"Moonlight spills across the kitchen tiles. All clear.",
	"You sniff out a forgotten cracker behind the bookshelf.",
	"The vacuum sits dormant in its dock. Menacing, even asleep.",
	"A draft from the hallway makes your whiskers twitch.",
	"Scratch marks on the pantry door — something came before you.",
	"You find a stray hair tie. Treasure? Treasure.",
	"The fish tank bubbles quietly. The fish judges you.",
	"A patch of warm carpet tempts you to nap. You press on.",
	"Something skitters behind the wall. Best not to investigate.",
]

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_graph()
	_build_ui()
	queue_redraw()
	_refresh()

func _build_graph() -> void:
	nodes = [
		{ name = "Burrow",  pos = Vector2(180, 470), visited = true },
		{ name = "Hallway", pos = Vector2(400, 300), visited = false },
		{ name = "Kitchen", pos = Vector2(380, 600), visited = false },
		{ name = "Pantry",  pos = Vector2(680, 470), visited = false },
		{ name = "Study",   pos = Vector2(700, 210), visited = false },
		{ name = "Sunroom", pos = Vector2(980, 360), visited = false },
	]
	edges = [
		Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2),
		Vector2i(1, 4), Vector2i(1, 3), Vector2i(2, 3),
		Vector2i(3, 5), Vector2i(4, 5),
	]
	current = 0

func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.09, 0.08, 0.14), true)
	for e in edges:
		var a: Vector2 = nodes[e.x].pos
		var b: Vector2 = nodes[e.y].pos
		draw_line(a, b, Color(0.30, 0.28, 0.44), 4.0)

func _build_ui() -> void:
	var title := Label.new()
	title.text = "Night Exploration — click a connected room to travel"
	title.position = Vector2(24, 18)
	title.add_theme_font_size_override("font_size", 22)
	add_child(title)

	_status = Label.new()
	_status.position = Vector2(24, 52)
	_status.add_theme_font_size_override("font_size", 18)
	add_child(_status)

	for i in nodes.size():
		var btn := Button.new()
		btn.text = nodes[i].name
		btn.size = NODE_SIZE
		btn.position = nodes[i].pos - NODE_SIZE * 0.5
		btn.pressed.connect(_on_node_pressed.bind(i))
		add_child(btn)
		_buttons.append(btn)

	_build_popup()

func _build_popup() -> void:
	_popup_layer = Control.new()
	_popup_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popup_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup_layer.visible = false
	add_child(_popup_layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popup_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popup_layer.add_child(center)

	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(460, 190)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	margin.add_child(vbox)

	_popup_label = Label.new()
	_popup_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_popup_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_popup_label.add_theme_font_size_override("font_size", 18)
	vbox.add_child(_popup_label)

	var cont := Button.new()
	cont.text = "Continue"
	cont.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cont.pressed.connect(_on_continue_pressed)
	vbox.add_child(cont)

func _on_node_pressed(idx: int) -> void:
	if _popup_layer.visible:
		return
	if idx == current:
		return
	if not _is_adjacent(current, idx):
		_show_popup("No path from %s to %s. Pick a connected room." % [nodes[current].name, nodes[idx].name])
		return
	if energy <= 0:
		_show_popup("You're out of energy — time to head back to the Burrow.")
		return
	current = idx
	energy = max(energy - TRAVERSAL_COST, 0)
	nodes[idx].visited = true
	_refresh()
	_show_popup(MESSAGES[randi() % MESSAGES.size()])

func _on_continue_pressed() -> void:
	_popup_layer.visible = false

func _is_adjacent(a: int, b: int) -> bool:
	for e in edges:
		if (e.x == a and e.y == b) or (e.x == b and e.y == a):
			return true
	return false

func _show_popup(text: String) -> void:
	_popup_label.text = text
	_popup_layer.visible = true

func _refresh() -> void:
	_status.text = "Energy: %d / %d      Location: %s" % [energy, START_ENERGY, nodes[current].name]
	for i in _buttons.size():
		var btn: Button = _buttons[i]
		if i == current:
			btn.modulate = Color(1.0, 0.86, 0.30)   # current room
		elif _is_adjacent(current, i):
			btn.modulate = Color(0.72, 0.95, 0.72)   # reachable
		elif nodes[i].visited:
			btn.modulate = Color(0.62, 0.62, 0.74)   # visited
		else:
			btn.modulate = Color(0.40, 0.40, 0.50)   # unexplored / far
