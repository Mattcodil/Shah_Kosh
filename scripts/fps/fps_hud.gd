## fps_hud.gd
## In-duel HUD, built entirely in code: crosshair, hit marker, both health
## bars, ammo, countdown timer, big result banner and a damage flash.

class_name FpsHud
extends CanvasLayer

const PLAYER_BAR_W := 300.0
const ENEMY_BAR_W := 380.0

var _title: Label
var _title_sub: Label
var _timer: Label
var _banner: Label
var _sub_banner: Label
var _weapon_label: Label
var _ammo_label: Label
var _hp_fill: ColorRect
var _hp_num: Label
var _enemy_num: Label
var _hp_label: Label
var _enemy_fill: ColorRect
var _enemy_label: Label
var _flash: ColorRect
var _hit_marker: Control
var _hit_tween: Tween = null
var _debug_label: Label

func _init() -> void:
	layer = 50

func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Damage flash (under everything else).
	_flash = ColorRect.new()
	_flash.color = Color(0.8, 0.0, 0.0, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)

	# Top centre: who attacks whom, role line, enemy name + health bar.
	var top := VBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.anchor_left = 0.5
	top.anchor_right = 0.5
	top.offset_left = -ENEMY_BAR_W * 0.75
	top.offset_right = ENEMY_BAR_W * 0.75
	top.offset_top = 4
	top.add_theme_constant_override("separation", -6)
	root.add_child(top)
	_title = _make_label("", 24, Color(1, 0.92, 0.7))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_title)
	_title_sub = _make_label("", 19, Color(0.98, 0.80, 0.30))
	_title_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_title_sub)
	var en_row := HBoxContainer.new()
	en_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en_row.alignment = BoxContainer.ALIGNMENT_CENTER
	en_row.add_theme_constant_override("separation", 8)
	top.add_child(en_row)
	_enemy_num = _make_num_label("", 16, Color(1, 0.7, 0.7))
	en_row.add_child(_enemy_num)
	_enemy_label = _make_label("", 20, Color(1, 0.7, 0.7))
	en_row.add_child(_enemy_label)
	var enemy_bg := _make_bar(top, ENEMY_BAR_W, 14.0)
	enemy_bg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_enemy_fill = enemy_bg.get_child(0) as ColorRect
	_enemy_fill.color = Color(0.85, 0.15, 0.15)

	# Top right: timer.
	_timer = _make_num_label("", 28, Color.WHITE)
	_timer.anchor_left = 1.0
	_timer.anchor_right = 1.0
	_timer.offset_left = -170
	_timer.offset_right = -20
	_timer.offset_top = 4
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_timer)

	# Bottom left: player health.
	var bl := VBoxContainer.new()
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl.anchor_top = 1.0
	bl.anchor_bottom = 1.0
	bl.offset_left = 24
	bl.offset_right = 24 + PLAYER_BAR_W
	bl.offset_bottom = -64
	bl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bl.add_theme_constant_override("separation", -4)
	root.add_child(bl)
	var hp_row := HBoxContainer.new()
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.alignment = BoxContainer.ALIGNMENT_END
	hp_row.add_theme_constant_override("separation", 8)
	bl.add_child(hp_row)
	_hp_num = _make_num_label("", 22, Color.WHITE)
	hp_row.add_child(_hp_num)
	_hp_label = _make_label("جان", 26, Color.WHITE)
	hp_row.add_child(_hp_label)
	var hp_bg := _make_bar(bl, PLAYER_BAR_W, 20.0)
	_hp_fill = hp_bg.get_child(0) as ColorRect
	_hp_fill.color = Color(0.2, 0.8, 0.3)

	# Bottom right: weapon + ammo.
	var br := VBoxContainer.new()
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br.anchor_left = 1.0
	br.anchor_right = 1.0
	br.anchor_top = 1.0
	br.anchor_bottom = 1.0
	br.offset_left = -340
	br.offset_right = -24
	br.offset_bottom = -56
	br.grow_vertical = Control.GROW_DIRECTION_BEGIN
	br.add_theme_constant_override("separation", -10)
	root.add_child(br)
	_weapon_label = _make_label("", 28, Color(1, 0.92, 0.7))
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	br.add_child(_weapon_label)
	_ammo_label = _make_num_label("", 36, Color.WHITE)
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	br.add_child(_ammo_label)

	# Crosshair + hit marker (screen centre).
	var center := Control.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	for r: Rect2 in [Rect2(-15, -1, 10, 2), Rect2(5, -1, 10, 2), Rect2(-1, -15, 2, 10), Rect2(-1, 5, 2, 10)]:
		var cr := ColorRect.new()
		cr.color = Color(1, 1, 1, 0.9)
		cr.position = r.position
		cr.size = r.size
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(cr)
	_hit_marker = Control.new()
	_hit_marker.modulate.a = 0.0
	_hit_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_hit_marker)
	for ang: float in [PI * 0.25, -PI * 0.25]:
		var line := ColorRect.new()
		line.color = Color.WHITE
		line.size = Vector2(22, 3)
		line.position = Vector2(-11, -1.5)
		line.pivot_offset = Vector2(11, 1.5)
		line.rotation = ang
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hit_marker.add_child(line)

	# Debug line (F3), bottom centre, hidden unless text is set.
	_debug_label = _make_label("", 14, Color(0.7, 1.0, 0.7))
	_debug_label.anchor_left = 0.0
	_debug_label.anchor_right = 1.0
	_debug_label.anchor_top = 1.0
	_debug_label.anchor_bottom = 1.0
	_debug_label.offset_top = -130
	_debug_label.offset_bottom = -105
	_debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_debug_label)

	# Big banner (countdown / result) with a hint line under it.
	var bn := VBoxContainer.new()
	bn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bn.anchor_left = 0.0
	bn.anchor_right = 1.0
	bn.anchor_top = 0.22
	bn.add_theme_constant_override("separation", -14)
	root.add_child(bn)
	_banner = _make_label("", 72, Color.WHITE)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bn.add_child(_banner)
	_sub_banner = _make_label("", 24, Color(0.95, 0.95, 0.9))
	_sub_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bn.add_child(_sub_banner)

const _FONT_PATH := "res://assets/fonts/NotoNastaliqUrdu.ttf"

func _make_label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	if ResourceLoader.exists(_FONT_PATH):
		l.add_theme_font_override("font", load(_FONT_PATH) as Font)
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	return l

## Numbers use Vazirmatn: the Nastaliq digits are slanted and hard to read.
const _NUM_FONT_PATH := "res://assets/fonts/Vazirmatn-Bold.ttf"

func _make_num_label(text: String, font_size: int, color: Color) -> Label:
	var l := _make_label(text, font_size, color)
	if ResourceLoader.exists(_NUM_FONT_PATH):
		l.add_theme_font_override("font", load(_NUM_FONT_PATH) as Font)
	return l

## Background rect (fixed size, laid out by its container) with one child fill rect.
func _make_bar(parent: Control, w: float, h: float) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.custom_minimum_size = Vector2(w, h)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	var fill := ColorRect.new()
	fill.position = Vector2(2, 2)
	fill.size = Vector2(w - 4, h - 4)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(fill)
	return bg

# ── Public API ─────────────────────────────────────────────────────────────
func set_title(text: String, sub: String = "") -> void:
	_title.text = text
	_title_sub.text = sub

func set_timer(seconds_left: float) -> void:
	var s := maxi(int(ceil(seconds_left)), 0)
	_timer.text = FaText.digits("%d:%02d" % [s / 60, s % 60])

func set_player_hp(cur: float, max_hp: float) -> void:
	var ratio := clampf(cur / maxf(max_hp, 1.0), 0.0, 1.0)
	_hp_fill.size.x = (PLAYER_BAR_W - 4.0) * ratio
	_hp_fill.color = Color(0.2, 0.8, 0.3).lerp(Color(0.9, 0.15, 0.1), 1.0 - ratio)
	_hp_num.text = FaText.digits("%d / %d" % [ceili(cur), int(max_hp)])

func set_enemy(enemy_name: String, cur: float, max_hp: float) -> void:
	var ratio := clampf(cur / maxf(max_hp, 1.0), 0.0, 1.0)
	_enemy_fill.size.x = (ENEMY_BAR_W - 4.0) * ratio
	_enemy_label.text = enemy_name
	_enemy_num.text = FaText.digits("%d / %d" % [ceili(cur), int(max_hp)])

func set_weapon(weapon_name: String) -> void:
	_weapon_label.text = weapon_name

func set_ammo(cur: int, mag: int, reloading: bool) -> void:
	if reloading:
		_ammo_label.text = "در حال پر کردن…"
		_ammo_label.add_theme_color_override("font_color", Color(1, 0.8, 0.3))
	else:
		_ammo_label.text = FaText.digits("%d / %d" % [cur, mag])
		var low := cur <= maxi(int(mag * 0.25), 1)
		_ammo_label.add_theme_color_override("font_color", Color(1, 0.4, 0.3) if low else Color.WHITE)

func set_debug(text: String) -> void:
	_debug_label.text = text

func show_banner(text: String, sub: String = "", color: Color = Color.WHITE) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_sub_banner.text = sub

func clear_banner() -> void:
	_banner.text = ""
	_sub_banner.text = ""

func flash_damage() -> void:
	_flash.color.a = 0.35
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 0.35)

func hit_marker(killed: bool) -> void:
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	var col := Color(1, 0.2, 0.2) if killed else Color.WHITE
	for c in _hit_marker.get_children():
		(c as ColorRect).color = col
	_hit_marker.modulate.a = 1.0
	_hit_tween = create_tween()
	_hit_tween.tween_property(_hit_marker, "modulate:a", 0.0, 0.22)
