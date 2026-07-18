## Card widget shown in the shared hand row.
## Supports both click-to-select and drag-to-target.
## Visual style inspired by Slay the Spire: school-colored border frame,
## mana coin badge (top-left), name banner, art area, type pill, centered text.
extends Control

signal card_clicked(card: CardData)
signal drag_started(card: CardData)

var card_data: CardData = null
var _highlighted: bool = false
var _playable: bool = true
var _affordable: bool = true
var _view_only: bool = false
var _hover_tween: Tween = null

# ── Color tables ──────────────────────────────────────────────────────────────

# Frame border colour per school
const SCHOOL_COLORS: Dictionary = {
	"hex":             Color(0.62, 0.22, 0.88),
	"hexes":           Color(0.62, 0.22, 0.88),
	"charm":           Color(0.22, 0.78, 0.52),
	"charms":          Color(0.22, 0.78, 0.52),
	"potions":         Color(0.92, 0.65, 0.12),
	"transfiguration": Color(0.22, 0.52, 0.95),
	"herbology":       Color(0.32, 0.72, 0.22),
}

# Art area background tint per school (darker version of above)
const SCHOOL_ART_COLORS: Dictionary = {
	"hex":             Color(0.12, 0.05, 0.24),
	"hexes":           Color(0.12, 0.05, 0.24),
	"charm":           Color(0.05, 0.17, 0.13),
	"charms":          Color(0.05, 0.17, 0.13),
	"potions":         Color(0.20, 0.14, 0.03),
	"transfiguration": Color(0.04, 0.11, 0.24),
	"herbology":       Color(0.07, 0.17, 0.05),
}

# Thin owner strip at very top of frame (bunny identity)
const OWNER_COLORS: Dictionary = {
	"bunny_a": Color(0.85, 0.55, 0.55),
	"bunny_b": Color(0.55, 0.55, 0.90),
	"bunny_c": Color(0.55, 0.85, 0.55),
}

# ── Node refs ─────────────────────────────────────────────────────────────────

@onready var card_frame: PanelContainer  = $CardFrame
@onready var name_banner: PanelContainer = $CardFrame/VBox/NameBanner
@onready var name_label: Label           = $CardFrame/VBox/NameBanner/NameLabel
@onready var art_area: ColorRect         = $CardFrame/VBox/ArtSection/ArtArea
@onready var type_badge: PanelContainer  = $CardFrame/VBox/ArtSection/TypeBadge
@onready var type_label: Label           = $CardFrame/VBox/ArtSection/TypeBadge/TypeLabel
@onready var desc_label: Label           = $CardFrame/VBox/DescPad/DescLabel
@onready var mana_badge: PanelContainer  = $ManaBadge
@onready var mana_label: Label           = $ManaBadge/ManaLabel
@onready var consumable_label: Label     = $ConsumableLabel

func _ready() -> void:
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	_style_mana_badge()
	# CardFrame and the other child controls default to MOUSE_FILTER_STOP and
	# would swallow clicks/drags before they reach this Control's _gui_input /
	# _get_drag_data. Make the whole visual subtree click-through so the card
	# root is the sole input receiver (clicking/dragging a card actually works).
	_make_subtree_click_through(self)

func _make_subtree_click_through(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_make_subtree_click_through(child)

func setup(data: CardData) -> void:
	card_data = data
	name_label.text = data.card_name
	mana_label.text = str(data.mana_cost)
	consumable_label.visible = data.consumable
	desc_label.text = data.description

	# Type badge: first tag capitalized, or "Spell" fallback
	type_label.text = data.tags[0].capitalize() if not data.tags.is_empty() else "Spell"

	# Resolve school color from first matching tag
	var school_color := Color(0.48, 0.38, 0.68)
	var art_color    := Color(0.10, 0.08, 0.18)
	for tag in data.tags:
		var key: String = (tag as String).to_lower()
		if SCHOOL_COLORS.has(key):
			school_color = SCHOOL_COLORS[key]
			art_color    = SCHOOL_ART_COLORS[key]
			break
	art_area.color = art_color

	_apply_style(school_color)

# ── Public setters ────────────────────────────────────────────────────────────

func set_highlighted(on: bool) -> void:
	_highlighted = on
	_refresh_style()

func set_affordable(can_afford: bool) -> void:
	_affordable = can_afford
	mana_label.modulate = Color.WHITE if can_afford else Color(0.7, 0.3, 0.3)

func set_playable(on: bool) -> void:
	_playable = on
	modulate = Color.WHITE if on else Color(0.6, 0.6, 0.6)
	if not on:
		_cancel_lift()

func set_view_only(on: bool) -> void:
	_view_only = on

# ── Drag ──────────────────────────────────────────────────────────────────────

func _get_drag_data(_at_position: Vector2) -> Variant:
	if _view_only or not _playable or not _affordable or card_data == null:
		return null
	if card_data.is_swap():
		return null
	var stub := Control.new()
	stub.custom_minimum_size = Vector2(1, 1)
	set_drag_preview(stub)
	drag_started.emit(card_data)
	return card_data

# ── Click ─────────────────────────────────────────────────────────────────────

func _gui_input(event: InputEvent) -> void:
	if _view_only:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card_clicked.emit(card_data)

# ── Hover lift ───────────────────────────────────────────────────────────────

func _on_mouse_entered() -> void:
	if not _playable:
		return
	z_index = 1   # draw above overlapping neighbours so the whole card is readable
	if _hover_tween:
		_hover_tween.kill()
	pivot_offset = Vector2(size.x * 0.5, size.y)
	_hover_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_hover_tween.tween_property(self, "scale", Vector2(1.08, 1.08), 0.13)

func _on_mouse_exited() -> void:
	_cancel_lift()

func _cancel_lift() -> void:
	z_index = 0   # back to normal draw order once no longer hovered
	if _hover_tween:
		_hover_tween.kill()
	pivot_offset = Vector2(size.x * 0.5, size.y)
	_hover_tween = create_tween().set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.10)

# ── Style ─────────────────────────────────────────────────────────────────────

func _refresh_style() -> void:
	if card_data == null:
		return
	var school_color := Color(0.48, 0.38, 0.68)
	for tag in card_data.tags:
		var key: String = (tag as String).to_lower()
		if SCHOOL_COLORS.has(key):
			school_color = SCHOOL_COLORS[key]
			break
	_apply_style(school_color)

func _apply_style(school_color: Color) -> void:
	# ── Card frame: thick school-colored border ───────────────────────────────
	var frame_sb := StyleBoxFlat.new()
	frame_sb.set_corner_radius_all(6)
	frame_sb.bg_color = Color(0.10, 0.08, 0.14)
	if _highlighted:
		frame_sb.border_color = Color(1.0, 1.0, 0.3)
		frame_sb.set_border_width_all(4)
	else:
		frame_sb.border_color = school_color
		frame_sb.set_border_width_all(3)
		# inner glow: slightly lighter inset on top/left
		frame_sb.shadow_color  = school_color.lightened(0.25)
		frame_sb.shadow_size   = 2
	card_frame.add_theme_stylebox_override("panel", frame_sb)

	# ── Name banner: grey scroll ───────────────────────────────────────────────
	var banner_sb := StyleBoxFlat.new()
	banner_sb.bg_color = Color(0.68, 0.66, 0.64)
	banner_sb.set_corner_radius_all(0)
	name_label.add_theme_color_override("font_color", Color(0.08, 0.06, 0.10))
	name_banner.add_theme_stylebox_override("panel", banner_sb)

	# ── Type pill ─────────────────────────────────────────────────────────────
	var pill_sb := StyleBoxFlat.new()
	pill_sb.set_corner_radius_all(8)
	pill_sb.bg_color     = Color(0.65, 0.63, 0.61)
	pill_sb.border_color = Color(0.42, 0.40, 0.38)
	pill_sb.set_border_width_all(1)
	type_badge.add_theme_stylebox_override("panel", pill_sb)
	type_label.add_theme_color_override("font_color", Color(0.08, 0.06, 0.10))

func _style_mana_badge() -> void:
	# Amber coin — always the same regardless of school
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(15)   # 30px / 2 = full circle
	sb.bg_color     = Color(0.84, 0.50, 0.07)
	sb.border_color = Color(0.48, 0.26, 0.02)
	sb.set_border_width_all(2)
	mana_badge.add_theme_stylebox_override("panel", sb)
	mana_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.80))
