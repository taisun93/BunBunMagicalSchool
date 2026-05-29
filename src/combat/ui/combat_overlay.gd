## Full-screen overlay drawn on top of all combat UI.
## Responsibilities:
##   • Custom cartoony cursor (replaces OS cursor while scene is active)
##   • Bezier arc from a card origin to the cursor during drag / targeting
extends Control

var arc_active: bool = false
var arc_from: Vector2 = Vector2.ZERO
var _arc_from_drag: bool = false   # true = drag arc; false = targeting arc

# ── Cursor polygon ────────────────────────────────────────────────────────────
# Classic arrow pointing upper-left, tip at origin. Chunky proportions.
# Going clockwise: tip → left-side down → notch → tail → inner → right-shoulder
const _CUR_PTS: Array = [
	Vector2(0,  0),
	Vector2(0,  26),
	Vector2(8,  19),
	Vector2(12, 30),
	Vector2(15, 27),
	Vector2(10, 16),
	Vector2(19, 16),
]
const _CUR_FILL    := Color(1.00, 0.96, 0.78, 1.00)
const _CUR_OUTLINE := Color(0.07, 0.04, 0.13, 1.00)

# ── Arc colours ───────────────────────────────────────────────────────────────
const _ARC_INNER   := Color(1.00, 0.84, 0.28, 0.92)
const _ARC_OUTER   := Color(0.07, 0.04, 0.13, 0.86)

# ─────────────────────────────────────────────────────────────────────────────

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ── Arc control ───────────────────────────────────────────────────────────────

func start_arc_drag(from_global: Vector2) -> void:
	arc_from = from_global
	arc_active = true
	_arc_from_drag = true

func start_arc_target(from_global: Vector2) -> void:
	arc_from = from_global
	arc_active = true
	_arc_from_drag = false

func stop_arc() -> void:
	arc_active = false
	_arc_from_drag = false
	queue_redraw()

# ── Input ─────────────────────────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		queue_redraw()
	# Detect drag release: only stops drag arcs (targeting arcs die via phase change)
	if event is InputEventMouseButton \
			and not event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and _arc_from_drag:
		stop_arc()

# ── Draw ──────────────────────────────────────────────────────────────────────

func _draw() -> void:
	var mp := get_viewport().get_mouse_position()
	if arc_active:
		_draw_arc(arc_from, mp)
	_draw_cursor(mp)

func _draw_cursor(pos: Vector2) -> void:
	var pts := PackedVector2Array()
	for p in _CUR_PTS:
		pts.append(pos + p)
	# Outline first, fill on top
	var closed := pts + PackedVector2Array([pts[0]])
	draw_polyline(closed, _CUR_OUTLINE, 3.5, true)
	draw_colored_polygon(pts, _CUR_FILL)

func _draw_arc(from: Vector2, to: Vector2) -> void:
	if from.distance_to(to) < 4.0:
		return
	# Quadratic bezier; control point arcs upward proportionally to distance
	var lift := clampf(from.distance_to(to) * 0.45, 40.0, 220.0)
	var ctrl := Vector2((from.x + to.x) * 0.5, min(from.y, to.y) - lift)

	var steps := 48
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var p := (1.0 - t) * (1.0 - t) * from \
				+ 2.0 * (1.0 - t) * t * ctrl \
				+ t * t * to
		pts.append(p)

	draw_polyline(pts, _ARC_OUTER, 7.0, true)
	draw_polyline(pts, _ARC_INNER, 3.5, true)

	if pts.size() >= 6:
		_draw_arrowhead(to, (to - pts[pts.size() - 5]).normalized())

func _draw_arrowhead(tip: Vector2, dir: Vector2) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var sz   := 16.0
	var base := tip - dir * sz
	var outer := PackedVector2Array([tip, base + perp * sz * 0.6, base - perp * sz * 0.6])
	var inner := PackedVector2Array([
		tip - dir * 2.0,
		base + dir * 1.5 + perp * sz * 0.42,
		base + dir * 1.5 - perp * sz * 0.42,
	])
	draw_colored_polygon(outer, _ARC_OUTER)
	draw_colored_polygon(inner, _ARC_INNER)
