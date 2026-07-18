extends Control
## Lightweight demo combat — tutorial + placement + auto-fight + card reward.
##
## Shown as a full-screen overlay by demo_map.gd. First fight of the game opens
## with a combat tutorial. The player places bunnies on a 3x3 grid (enemies focus
## the front-most occupied row), presses Start Fight, and the battle auto-resolves.
## A won fight offers a 3-card draft for the deck. Emits finished(won, deaths);
## dead bunnies cost the map 10 energy each and revive next fight. This is a
## stand-in, NOT the card-based combat_manager system.

signal finished(won: bool, deaths: int)

const DemoState = preload("res://src/demo/demo_state.gd")

const CELL := 92.0
const GRID_ORIGIN := Vector2(880, 280)
const TRAY_ORIGIN := Vector2(470, 780)
const TRAY_W := 170.0

const INTRO_TEXT := "How combat works\n\n• Place your bunnies on the grid, then press Start Fight.\n• Enemies focus the front-most occupied row — put a tough bunny up front to shield the others.\n• The fight resolves on its own. A bunny that falls costs 10 energy but returns for the next fight.\n• Lose every placed bunny, or run out of energy, and the run ends."

enum Phase { INTRO, PLACE, DONE, REWARD }

var enemies_def: Array = []   # set before add_child: [{name, hp, atk}]

var _phase: int = Phase.PLACE
var _party: Array = []        # {name, hp, max_hp, atk, alive, cell:Vector2i}
var _enemies: Array = []      # {name, hp, max_hp, atk, alive}
var _selected: int = -1       # party index picked up for placement
var _result_lines: Array = []
var _reward_cards: Array = []
var _won: bool = false
var _deaths: int = 0

var _font: Font
var _got_it_btn: Button
var _start_btn: Button
var _continue_btn: Button
var _skip_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	DemoState.ensure_ready()
	for p in DemoState.PARTY:
		_party.append({ name = p.name, hp = p.hp, max_hp = p.hp, atk = p.atk, alive = true, cell = Vector2i(-1, -1) })
	for e in enemies_def:
		_enemies.append({ name = e.name, hp = e.hp, max_hp = e.hp, atk = e.atk, alive = true })
	_build_buttons()
	_phase = Phase.PLACE if DemoState.seen_combat_tutorial else Phase.INTRO
	_refresh_buttons()
	queue_redraw()

func _build_buttons() -> void:
	_got_it_btn = _make_btn("Got it", Vector2(660, 500), Vector2(200, 44), _on_got_it)
	_start_btn = _make_btn("Start Fight", Vector2(1000, 620), Vector2(200, 48), _on_start)
	_start_btn.disabled = true
	_continue_btn = _make_btn("Continue", Vector2(620, 640), Vector2(200, 48), _on_continue)
	_skip_btn = _make_btn("Skip", Vector2(660, 560), Vector2(160, 44), _on_skip)

func _make_btn(text: String, pos: Vector2, sz: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.pressed.connect(cb)
	add_child(b)
	return b

func _refresh_buttons() -> void:
	_got_it_btn.visible = _phase == Phase.INTRO
	_start_btn.visible = _phase == Phase.PLACE
	_continue_btn.visible = _phase == Phase.DONE
	_skip_btn.visible = _phase == Phase.REWARD

# ── Phase transitions ─────────────────────────────────────────────────────────
func _on_got_it() -> void:
	DemoState.seen_combat_tutorial = true
	_phase = Phase.PLACE
	_refresh_buttons()
	queue_redraw()

func _on_start() -> void:
	if _placed_count() == 0:
		return
	_simulate()
	_phase = Phase.DONE
	_refresh_buttons()
	queue_redraw()

func _on_continue() -> void:
	if _won:
		_reward_cards = DemoState.draft_three()
		_phase = Phase.REWARD
		_refresh_buttons()
		queue_redraw()
	else:
		finished.emit(_won, _deaths)

func _choose_card(i: int) -> void:
	DemoState.deck.append(_reward_cards[i].duplicate())
	finished.emit(_won, _deaths)

func _on_skip() -> void:
	finished.emit(_won, _deaths)

# ── Placement input ───────────────────────────────────────────────────────────
func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var mp: Vector2 = event.position
	if _phase == Phase.PLACE:
		_place_input(mp)
	elif _phase == Phase.REWARD:
		for i in _reward_cards.size():
			if _card_rect(i).has_point(mp):
				_choose_card(i)
				return

func _place_input(mp: Vector2) -> void:
	var ti := _tray_at(mp)
	if ti != -1:
		_selected = ti
		queue_redraw()
		return
	var cell := _cell_at(mp)
	if cell.x != -1:
		var occ := _bunny_at_cell(cell)
		if occ != -1:
			_party[occ].cell = Vector2i(-1, -1)   # pick the placed bunny back up
			_selected = occ
		elif _selected != -1:
			_party[_selected].cell = cell
			_selected = -1
		_start_btn.disabled = _placed_count() == 0
		queue_redraw()

func _tray_rects() -> Array:
	var out: Array = []
	var j := 0
	for i in _party.size():
		if _party[i].cell.x == -1:
			out.append({ idx = i, rect = Rect2(TRAY_ORIGIN + Vector2(j * TRAY_W, 0), Vector2(150, 60)) })
			j += 1
	return out

func _tray_at(mp: Vector2) -> int:
	for r in _tray_rects():
		if r.rect.has_point(mp):
			return r.idx
	return -1

func _cell_rect(row: int, col: int) -> Rect2:
	return Rect2(GRID_ORIGIN + Vector2(col * CELL, row * CELL), Vector2(CELL, CELL))

func _cell_at(mp: Vector2) -> Vector2i:
	for row in 3:
		for col in 3:
			if _cell_rect(row, col).has_point(mp):
				return Vector2i(row, col)
	return Vector2i(-1, -1)

func _card_rect(i: int) -> Rect2:
	return Rect2(Vector2(340 + i * 280, 320), Vector2(210, 200))

func _bunny_at_cell(cell: Vector2i) -> int:
	for i in _party.size():
		if _party[i].cell == cell:
			return i
	return -1

func _placed_count() -> int:
	return _party.filter(func(b): return b.cell.x >= 0).size()

# ── Fight ─────────────────────────────────────────────────────────────────────
func _simulate() -> void:
	var placed: Array = _party.filter(func(b): return b.cell.x >= 0)
	var rounds := 0
	while _any_alive(_enemies) and _any_alive(placed) and rounds < 50:
		rounds += 1
		for b in placed:
			if not b.alive:
				continue
			var t = _lowest_enemy()
			if t == null:
				break
			t.hp -= b.atk
			if t.hp <= 0:
				t.alive = false
		if not _any_alive(_enemies):
			break
		var front := _front_row(placed)
		for e in _enemies:
			if not e.alive:
				continue
			var targets: Array = placed.filter(func(b): return b.alive and b.cell.x == front)
			if targets.is_empty():
				front = _front_row(placed)
				targets = placed.filter(func(b): return b.alive and b.cell.x == front)
			if targets.is_empty():
				break
			var t = targets[randi() % targets.size()]
			t.hp -= e.atk
			if t.hp <= 0:
				t.alive = false
	_won = not _any_alive(_enemies)
	_deaths = placed.filter(func(b): return not b.alive).size()
	_build_result(placed)

func _build_result(placed: Array) -> void:
	_result_lines.clear()
	_result_lines.append("Victory!" if _won else "Your party was overrun.")
	var dead: Array = placed.filter(func(b): return not b.alive)
	if dead.is_empty():
		_result_lines.append("Everyone made it out unhurt.")
	else:
		for b in dead:
			_result_lines.append("%s fell   (-10 energy)" % b.name)
		_result_lines.append("Fallen bunnies return for the next fight.")

func _any_alive(pool: Array) -> bool:
	return pool.any(func(u): return u.alive)

func _lowest_enemy():
	var best = null
	for e in _enemies:
		if e.alive and (best == null or e.hp < best.hp):
			best = e
	return best

func _front_row(placed: Array) -> int:
	var f := -1
	for b in placed:
		if b.alive and b.cell.x > f:
			f = b.cell.x
	return f

# ── Drawing ───────────────────────────────────────────────────────────────────
func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.04, 0.03, 0.07, 0.92), true)
	if _phase == Phase.INTRO:
		_draw_intro()
		return
	if _phase == Phase.REWARD:
		_draw_reward(vp)
		return
	var header := "Place your bunnies, then Start Fight" if _phase == Phase.PLACE else ("Victory!" if _won else "Defeat")
	_text(header, Vector2(vp.x / 2.0, 70), 26, Color(1, 0.95, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	if _phase == Phase.PLACE:
		_text("Click a bunny below, then a grid cell. Enemies hit the front-most occupied row.",
			Vector2(vp.x / 2.0, 108), 14, Color(0.7, 0.7, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	_draw_enemies()
	_draw_grid()
	_draw_tray()
	if _phase == Phase.DONE:
		_draw_result()

func _draw_intro() -> void:
	var box := Rect2(Vector2(460, 230), Vector2(520, 300))
	draw_rect(box, Color(0.1, 0.09, 0.14, 0.98), true)
	draw_rect(box, Color(0.5, 0.5, 0.6), false, 2.0)
	draw_multiline_string(_font, box.position + Vector2(28, 44), INTRO_TEXT,
		HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 56, 16, -1, Color(0.92, 0.92, 1))

func _draw_reward(vp: Vector2) -> void:
	_text("Victory!  Choose a card for your deck — or skip.", Vector2(vp.x / 2.0, 250), 22,
		Color(1, 0.95, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	for i in _reward_cards.size():
		var r := _card_rect(i)
		var c: Dictionary = _reward_cards[i]
		draw_rect(r, Color(0.14, 0.15, 0.20), true)
		draw_rect(r, Color(0.55, 0.57, 0.68), false, 2.0)
		_text(c.name, r.position + Vector2(r.size.x / 2.0, 36), 18, Color(1, 1, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
		_text("[%s]" % c.school, r.position + Vector2(r.size.x / 2.0, 62), 13, Color(0.7, 0.82, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
		draw_multiline_string(_font, r.position + Vector2(18, 100), c.text,
			HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 14, -1, Color(0.88, 0.88, 0.92))

func _draw_enemies() -> void:
	_text("ENEMIES", Vector2(300, 250), 16, Color(0.9, 0.7, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	var y := 280.0
	for e in _enemies:
		var box := Rect2(Vector2(180, y), Vector2(240, 66))
		var col := Color(0.5, 0.28, 0.30) if e.alive else Color(0.2, 0.16, 0.18)
		draw_rect(box, col, true)
		draw_rect(box, Color(0.7, 0.4, 0.42), false, 2.0)
		var label: String = e.name if e.alive else "%s (defeated)" % e.name
		_text(label, box.position + Vector2(14, 26), 15, Color(1, 0.95, 0.92))
		if e.alive:
			_text("HP %d / %d" % [e.hp, e.max_hp], box.position + Vector2(14, 50), 13, Color(0.85, 0.8, 0.8))
		y += 82.0

func _draw_grid() -> void:
	_text("YOUR GRID", GRID_ORIGIN + Vector2(CELL * 1.5, -22), 16, Color(0.7, 0.85, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	for row in 3:
		for col in 3:
			var r := _cell_rect(row, col)
			draw_rect(r, Color(0.12, 0.13, 0.18), true)
			draw_rect(r, Color(0.35, 0.37, 0.46), false, 2.0)
	for i in _party.size():
		var b: Dictionary = _party[i]
		if b.cell.x < 0:
			continue
		var r := _cell_rect(b.cell.x, b.cell.y)
		var fill := Color(0.35, 0.55, 0.4) if b.alive else Color(0.25, 0.22, 0.25)
		draw_rect(r.grow(-6.0), fill, true)
		_text(b.name, r.position + Vector2(CELL / 2.0, 40), 14, Color(1, 1, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
		_text("HP %d" % b.hp, r.position + Vector2(CELL / 2.0, 62), 12, Color(0.9, 0.95, 0.9), HORIZONTAL_ALIGNMENT_CENTER)

func _draw_tray() -> void:
	if _phase != Phase.PLACE:
		return
	_text("PARTY", TRAY_ORIGIN + Vector2(-6, -18), 14, Color(0.75, 0.75, 0.85))
	for r in _tray_rects():
		var b: Dictionary = _party[r.idx]
		var sel: bool = r.idx == _selected
		draw_rect(r.rect, Color(0.4, 0.45, 0.55) if sel else Color(0.24, 0.26, 0.34), true)
		draw_rect(r.rect, Color(1, 0.85, 0.3) if sel else Color(0.45, 0.47, 0.56), false, 3.0 if sel else 2.0)
		_text(b.name, r.rect.position + Vector2(14, 26), 15, Color(1, 1, 0.95))
		_text("HP %d  ATK %d" % [b.max_hp, b.atk], r.rect.position + Vector2(14, 48), 12, Color(0.85, 0.85, 0.9))

func _draw_result() -> void:
	var box := Rect2(Vector2(470, 300), Vector2(500, 210))
	draw_rect(box, Color(0.1, 0.09, 0.14, 0.98), true)
	draw_rect(box, Color(0.5, 0.5, 0.6), false, 2.0)
	var y := box.position.y + 44.0
	for line in _result_lines:
		_text(line, Vector2(box.position.x + box.size.x / 2.0, y), 18, Color(0.95, 0.95, 1), HORIZONTAL_ALIGNMENT_CENTER)
		y += 34.0

func _text(s: String, pos: Vector2, fsize: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var draw_pos := pos
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		draw_pos.x -= w / 2.0
	draw_string(_font, draw_pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, color)
