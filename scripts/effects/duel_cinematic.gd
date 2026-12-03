## duel_cinematic.gd
## Short face-off shown on the chess board right before an FPS duel:
## letterbox bars slide in, both fighters' names rush in from the sides with a
## «در برابر» between them, then a white flash cuts into the arena.
class_name DuelCinematic
extends CanvasLayer

const _FONT_PATH := "res://assets/fonts/NotoNastaliqUrdu.ttf"
const BAR := 0.14   # fraction of screen height

var _top: ColorRect
var _bot: ColorRect
var _flash: ColorRect
var _vig: ColorRect
var _a: Label
var _d: Label
var _mid: Label
var _tag: Label

func _make_label(txt: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 10)
	if ResourceLoader.exists(_FONT_PATH):
		l.add_theme_font_override("font", load(_FONT_PATH) as Font)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text_direction = Control.TEXT_DIRECTION_RTL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.modulate.a = 0.0
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	return l

func _bar(top: bool) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color.BLACK
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = 0.0
	r.anchor_right = 1.0
	if top:
		r.anchor_top = 0.0
		r.anchor_bottom = 0.0
		r.offset_bottom = 0.0
	else:
		r.anchor_top = 1.0
		r.anchor_bottom = 1.0
		r.offset_top = 0.0
	return r

## Plays the face-off. Awaitable; returns right after the flash peaks so the
## caller can switch to the arena underneath it. Call finish() afterwards.
func play(attacker_text: String, defender_text: String, attacker_is_player: bool,
		attacker_line: String = "", defender_line: String = "") -> void:
	layer = 90
	var vp := get_viewport().get_visible_rect().size
	var bar_h := vp.y * BAR
	_vig = ColorRect.new()
	_vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vig.color = Color(0.25, 0.0, 0.0, 0.0)
	_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vig)
	_top = _bar(true)
	_bot = _bar(false)
	add_child(_top)
	add_child(_bot)

	_tag = _make_label("نبرد تن‌به‌تن!", 64, Color(1.0, 0.82, 0.35))
	_tag.anchor_top = 0.0
	_tag.anchor_bottom = 0.0
	_tag.offset_top = bar_h + vp.y * 0.04
	_tag.offset_bottom = bar_h + vp.y * 0.04 + 120.0
	add_child(_tag)

	var row_top := vp.y * 0.40
	_a = _make_label(attacker_text, 54, Color(1.0, 0.95, 0.85))
	_d = _make_label(defender_text, 54, Color(1.0, 0.55, 0.45))
	_mid = _make_label("در برابر", 40, Color(1.0, 0.82, 0.35))
	for l in [_a, _d, _mid]:
		l.anchor_top = 0.0
		l.anchor_bottom = 0.0
		l.offset_top = row_top
		l.offset_bottom = row_top + 110.0
		add_child(l)
	_a.offset_top = row_top - 90.0
	_a.offset_bottom = row_top + 10.0
	_d.offset_top = row_top + 110.0
	_d.offset_bottom = row_top + 210.0
	_mid.offset_top = row_top
	_mid.offset_bottom = row_top + 100.0

	# Court-style one-liners from both fighters.
	var la: Label = _make_label("«%s»" % attacker_line, 30, Color(1.0, 0.95, 0.85))
	var ld: Label = _make_label("«%s»" % defender_line, 30, Color(1.0, 0.65, 0.55))
	for l in [la, ld]:
		l.anchor_top = 0.0
		l.anchor_bottom = 0.0
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.visible = (attacker_line != "")
		add_child(l)
	la.offset_top = row_top + 215.0
	la.offset_bottom = row_top + 265.0
	ld.offset_top = row_top + 270.0
	ld.offset_bottom = row_top + 320.0

	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)

	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_top, "offset_bottom", bar_h, 0.5)
	tw.tween_property(_bot, "offset_top", -bar_h, 0.5)
	tw.tween_property(_vig, "color:a", 0.28, 0.9)
	tw.tween_property(_tag, "modulate:a", 1.0, 0.5).set_delay(0.25)
	# names rush in from opposite sides
	_a.position.x = -vp.x * 0.5
	_d.position.x = vp.x * 0.5
	tw.tween_property(_a, "position:x", 0.0, 0.55).set_delay(0.55)
	tw.tween_property(_d, "position:x", 0.0, 0.55).set_delay(0.8)
	tw.tween_property(_a, "modulate:a", 1.0, 0.3).set_delay(0.55)
	tw.tween_property(_d, "modulate:a", 1.0, 0.3).set_delay(0.8)
	tw.tween_property(_mid, "modulate:a", 1.0, 0.3).set_delay(1.1)
	tw.tween_property(la, "modulate:a", 1.0, 0.35).set_delay(1.35)
	tw.tween_property(ld, "modulate:a", 1.0, 0.35).set_delay(1.85)
	await get_tree().create_timer(2.9).timeout
	# cut: white flash
	var ft := create_tween()
	ft.tween_property(_flash, "color:a", 1.0, 0.14)
	await ft.finished

## Remove everything after the arena is up behind the flash.
func finish() -> void:
	var ft := create_tween()
	ft.tween_property(_flash, "color:a", 0.0, 0.45)
	await ft.finished
	queue_free()
