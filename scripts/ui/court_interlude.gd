## court_interlude.gd
## A framed Qajar court painting with a short caption, shown for a few seconds
## when a game starts (click or press a key to skip).
class_name CourtInterlude
extends CanvasLayer

const _FONT_PATH := "res://assets/fonts/NotoNastaliqUrdu.ttf"
const _DIR := "res://assets/textures/qajar/court/court_%d.jpg"
const GOLD := Color(0.86, 0.68, 0.28)
const HOLD := 2.6

const _CAPTIONS := [
	"به نام شاه، نبرد آغاز می‌شود",
	"دربار آراسته است و میدان در انتظار",
	"تدبیر و شمشیر، هر دو لازم است",
	"تاج و تخت در گرو یک حرکت است",
	"سپاه آماده، فرمان با شماست",
	"شاه را پاس بدار",
]

var _skip := false
var _root: Control

## Shows the interlude under `owner` and returns when it has finished.
static func play(owner: Node) -> void:
	var inst = new()
	owner.add_child(inst)
	await inst._run()
	inst.queue_free()

func _run() -> void:
	layer = 95
	var idx := randi_range(1, 6)
	var path := _DIR % idx
	if not ResourceLoader.exists(path):
		return
	var tex := load(path) as Texture2D
	if tex == null:
		return
	var vp := get_viewport().get_visible_rect().size

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.modulate.a = 0.0
	add_child(_root)
	_root.gui_input.connect(_on_input)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.03, 0.04, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(box)

	var ratio := float(tex.get_width()) / float(tex.get_height())
	var h := vp.y * 0.66
	var w := h * ratio
	if w > vp.x * 0.8:
		w = vp.x * 0.8
		h = w / ratio

	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.07, 0.05)
	sb.set_border_width_all(7)
	sb.border_color = GOLD
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(12)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 18
	frame.add_theme_stylebox_override("panel", sb)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(frame)
	var pic := TextureRect.new()
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(w, h)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(pic)

	var cap := Label.new()
	cap.text = _CAPTIONS[idx - 1]
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.text_direction = Control.TEXT_DIRECTION_RTL
	cap.add_theme_font_size_override("font_size", 44)
	cap.add_theme_color_override("font_color", GOLD)
	cap.add_theme_color_override("font_outline_color", Color.BLACK)
	cap.add_theme_constant_override("outline_size", 8)
	if ResourceLoader.exists(_FONT_PATH):
		cap.add_theme_font_override("font", load(_FONT_PATH) as Font)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(cap)

	var tin := create_tween()
	tin.tween_property(_root, "modulate:a", 1.0, 0.7)
	await tin.finished
	var t := 0.0
	while t < HOLD and not _skip:
		await get_tree().process_frame
		t += get_process_delta_time()
	var tout := create_tween()
	tout.tween_property(_root, "modulate:a", 0.0, 0.5)
	await tout.finished

func _on_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventKey and ev.pressed):
		_skip = true

func _unhandled_key_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed:
		_skip = true
