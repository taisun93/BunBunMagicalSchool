extends Control
## Post-victory card reward — draw 3 cards, pick one for the deck or skip.
## Shown as a full-screen overlay by demo_map.gd. Emits finished() when done.

signal finished()

const DemoState = preload("res://src/demo/demo_state.gd")

var _cards: Array = []
var _font: Font
var _skip_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	DemoState.ensure_ready()
	_cards = DemoState.draft_three()
	_skip_btn = Button.new()
	_skip_btn.text = "Skip"
	_skip_btn.position = Vector2(660, 560)
	_skip_btn.size = Vector2(160, 44)
	_skip_btn.pressed.connect(func(): finished.emit())
	add_child(_skip_btn)
	queue_redraw()

func _card_rect(i: int) -> Rect2:
	return Rect2(Vector2(340 + i * 280, 320), Vector2(210, 200))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in _cards.size():
			if _card_rect(i).has_point(event.position):
				DemoState.deck.append(_cards[i].duplicate())
				finished.emit()
				return

func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.04, 0.03, 0.07, 0.92), true)
	_text("Victory!  Choose a card for your deck — or skip.", Vector2(vp.x / 2.0, 250), 22,
		Color(1, 0.95, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	for i in _cards.size():
		var r := _card_rect(i)
		var c: Dictionary = _cards[i]
		draw_rect(r, Color(0.14, 0.15, 0.20), true)
		draw_rect(r, Color(0.55, 0.57, 0.68), false, 2.0)
		_text(c.name, r.position + Vector2(r.size.x / 2.0, 36), 18, Color(1, 1, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
		_text("[%s]" % c.school, r.position + Vector2(r.size.x / 2.0, 62), 13, Color(0.7, 0.82, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
		draw_multiline_string(_font, r.position + Vector2(18, 100), c.text,
			HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 14, -1, Color(0.88, 0.88, 0.92))

func _text(s: String, pos: Vector2, fsize: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var draw_pos := pos
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		draw_pos.x -= w / 2.0
	draw_string(_font, draw_pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, color)
