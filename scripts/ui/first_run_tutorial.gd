## first_run_tutorial.gd
## Short illustrated-by-text guide shown once, before the first offline game.
## Pages explain the goal, captures + duels, duel controls and the board rule.
## "Seen" is remembered in user://saves/tutorial.cfg (delete it to see it again).
class_name FirstRunTutorial
extends CanvasLayer

const _FONT_PATH := "res://assets/fonts/NotoNastaliqUrdu.ttf"
const _CFG_PATH := "user://saves/tutorial.cfg"
const GOLD := Color(0.98, 0.80, 0.30)
const CREAM := Color(0.96, 0.91, 0.78)

const PAGES := [
	{"title": "هدف بازی", "body": "مثل شطرنج، شاه حریف را مات کن.\nمهره‌ها همان حرکت‌های شطرنج را دارند؛ روی مهره کلیک کن و خانهٔ مقصد را انتخاب کن."},
	{"title": "گرفتن مهره", "body": "وقتی مهره‌ای با حرکت خود مهرهٔ حریف را بگیرد، به‌جای انیمیشن، یک دوئل تیراندازی شروع می‌شود."},
	{"title": "نتیجهٔ دوئل", "body": "اگر مهاجم ببرد، مهرهٔ حریف از صفحه حذف می‌شود.\nاگر مهاجم ببازد، هیچ مهره‌ای حرکت نمی‌کند و نوبتش می‌سوزد.\nاگر شاهش زیر کیش باشد، باخت در دوئل یعنی مات."},
	{"title": "کنترل دوئل", "body": "حرکت: W A S D    ·    نشانه‌روی: ماوس\nشلیک: کلیک چپ    ·    خشاب: R\nدویدن: Shift    ·    پرش: Space"},
	{"title": "نکتهٔ موقعیت", "body": "جان مهره‌ها به چیدمان صفحه بستگی دارد: مهره‌های هم‌تیمی کنارِ مهره، جانش را بیشتر می‌کنند و مهره‌های حریف کنارش، کمتر.\nموفق باشی، سرور!"},
]

var _page := 0
var _title: Label
var _body: Label
var _next: Button
var _dots: Label

static func has_seen() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(_CFG_PATH) == OK and bool(cfg.get_value("tutorial", "seen", false))

static func mark_seen() -> void:
	DirAccess.make_dir_recursive_absolute("user://saves")
	var cfg := ConfigFile.new()
	cfg.set_value("tutorial", "seen", true)
	cfg.save(_CFG_PATH)

## Shows the guide under `owner` if it has not been seen yet; returns when closed.
static func maybe_show(owner: Node) -> void:
	if has_seen():
		return
	var t := FirstRunTutorial.new()
	owner.add_child(t)
	await t._run()
	mark_seen()
	t.queue_free()

func _font(label: Control) -> void:
	if ResourceLoader.exists(_FONT_PATH):
		label.add_theme_font_override("font", load(_FONT_PATH) as Font)

func _run() -> void:
	layer = 96
	var vp := get_viewport().get_visible_rect().size

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0, 0, 0, 0.72)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(min(vp.x * 0.78, 820.0), 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.07, 0.06, 0.98)
	sb.set_border_width_all(4)
	sb.border_color = GOLD
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	panel.add_child(box)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.text_direction = Control.TEXT_DIRECTION_RTL
	_title.add_theme_font_size_override("font_size", 46)
	_title.add_theme_color_override("font_color", GOLD)
	_font(_title)
	box.add_child(_title)

	_body = Label.new()
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.text_direction = Control.TEXT_DIRECTION_RTL
	_body.custom_minimum_size = Vector2(0, 170)
	_body.add_theme_font_size_override("font_size", 30)
	_body.add_theme_color_override("font_color", CREAM)
	_font(_body)
	box.add_child(_body)

	_dots = Label.new()
	_dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dots.add_theme_font_size_override("font_size", 26)
	_dots.add_theme_color_override("font_color", GOLD)
	box.add_child(_dots)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var skip := Button.new()
	skip.text = "رد کردن"
	skip.custom_minimum_size = Vector2(0, 68)
	skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_font(skip)
	skip.add_theme_font_size_override("font_size", 28)
	skip.pressed.connect(func() -> void: _page = PAGES.size() - 1; _advance())
	row.add_child(skip)
	_next = Button.new()
	_next.custom_minimum_size = Vector2(0, 68)
	_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_font(_next)
	_next.add_theme_font_size_override("font_size", 28)
	_next.pressed.connect(_advance)
	row.add_child(_next)

	_show_page()
	_next.grab_focus()
	await _closed

signal _closed

func _show_page() -> void:
	var p: Dictionary = PAGES[_page]
	_title.text = p["title"]
	_body.text = p["body"]
	var dots := ""
	for i in PAGES.size():
		dots += "●  " if i == _page else "○  "
	_dots.text = dots.strip_edges()
	_next.text = "شروع بازی" if _page == PAGES.size() - 1 else "بعدی"

func _advance() -> void:
	if _page >= PAGES.size() - 1:
		emit_signal("_closed")
		return
	_page += 1
	_show_page()
