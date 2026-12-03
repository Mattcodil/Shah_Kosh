## info_panels.gd
## "Help" (راهنما) and "About" (درباره) pages of the main menu, built in code.

class_name InfoPanels
extends RefCounted

const FONT_PATH := "res://assets/fonts/NotoNastaliqUrdu.ttf"

const HELP_TEXT := """[center][color=#fbcc4c][font_size=40]راهنمای شاه‌کُش[/font_size][/color][/center]

[color=#fbcc4c]قانون اصلی[/color]
شطرنج مثل همیشه بازی می‌شود، اما [b]هر گرفتن مهره با یک دوئل تیراندازی اول‌شخص[/b] تعیین می‌شود.
• اگر مهاجم برنده شود، مهرهٔ مدافع حذف می‌شود و مهاجم جای او را می‌گیرد.
• اگر مهاجم ببازد، مهره‌ای حذف نمی‌شود و [b]نوبت مهاجم می‌سوزد[/b].
• اگر شاهِ شما در کیش باشد و دوئل را ببازید، مثل مات شدن است.
• هر مهره اسلحهٔ خودش را دارد: مهره‌های قوی‌تر اسلحهٔ قوی‌تر و جان بیشتر.

[color=#fbcc4c]کنترل در دوئل[/color]
• W A S D: حرکت     • Shift: دویدن     • Space: پرش
• ماوس: نشانه‌روی     • کلیک چپ: شلیک     • R: پر کردن خشاب
• Esc: آزاد کردن موس (با کلیک دوباره برمی‌گردد)
حساسیت ماوس، میدان دید و سختی حریف را از «تنظیمات» عوض کنید.

[color=#fbcc4c]بازی شبکه‌ای (LAN)[/color]
دو کامپیوتر را با کابل شبکه یا هر دو را به یک مودم/روتر وصل کنید. یک نفر «ساخت بازی» را می‌زند و IP نمایش‌داده‌شده را به دیگری می‌دهد؛ نفر دوم همان IP را وارد و «اتصال» را می‌زند. میزبان سفید است. اگر وصل نشد، فایروال و پورت UDP شمارهٔ ۲۴۶۸۰ را بررسی کنید.
"""

const ABOUT_TEXT := """[center][color=#fbcc4c][font_size=44]شاه‌کُش[/font_size][/color]

شطرنج سه‌بعدی در دربار قاجار، با دوئل تیراندازی برای هر گرفتن مهره.

فونت: Noto Nastaliq Urdu (لایسنس OFL)[/center]
"""

## Builds a panel with a rich-text page and a back button. Returns the panel.
static func make(host: Control, bbcode: String, on_back: Callable) -> VBoxContainer:
	var font: Font = load(FONT_PATH) as Font if ResourceLoader.exists(FONT_PATH) else null
	var panel := VBoxContainer.new()
	panel.visible = false
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 12)
	host.add_child(panel)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.text = bbcode
	rt.fit_content = false
	rt.scroll_active = true
	rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.layout_direction = Control.LAYOUT_DIRECTION_RTL
	rt.add_theme_font_size_override("normal_font_size", 26)
	rt.add_theme_font_size_override("bold_font_size", 26)
	rt.add_theme_color_override("default_color", Color(0.96, 0.91, 0.78))
	if font != null:
		rt.add_theme_font_override("normal_font", font)
		rt.add_theme_font_override("bold_font", font)
	panel.add_child(rt)
	var b := Button.new()
	b.text = "بازگشت"
	b.custom_minimum_size = Vector2(0, 62)
	if ResourceLoader.exists("res://themes/menu_button.tres"):
		b.theme = load("res://themes/menu_button.tres") as Theme
	if font != null:
		b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 30)
	b.pressed.connect(on_back)
	panel.add_child(b)
	return panel
