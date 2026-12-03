## qajar_menu_theme.gd
## Re-skins the main menu as "شاه‌کُش" (Shah-Kosh) with a Qajar look:
## tiled turquoise/gold star pattern, Persian title + buttons, an ornamental
## pointed arch (ayvan) with the two kings of the Turquoise and Lacquer armies.
## Everything is built in code on top of the existing menu scene.
## Call QajarMenuTheme.apply(menu) from main_menu.gd _ready().

class_name QajarMenuTheme
extends RefCounted

const GAME_NAME := "شاه‌کُش"
const FONT_BOLD_PATH := "res://assets/fonts/NotoNastaliqUrdu.ttf"
const FONT_REG_PATH  := "res://assets/fonts/NotoNastaliqUrdu.ttf"
const BG_PATH        := "res://assets/textures/qajar/qajar_bg.png"
const BG_MOCK_PATH   := "res://assets/textures/qajar/qajar_bg_mockup.jpg"

const GOLD       := Color(0.98, 0.80, 0.30)
const GOLD_DARK  := Color(0.62, 0.45, 0.12)
const TURQ       := Color(0.10, 0.66, 0.70)
const TURQ_DEEP  := Color(0.03, 0.22, 0.26)

# Persian labels keyed by the existing button node names.
const BUTTON_TEXT := {
	"PvPBtn":       "  دو نفره",
	"PvAIBtn":      "  مقابل رایانه",
	"OnlineBtn":    "  شبکه محلی",
	"StatsBtn":     "  آمار",
	"SettingsBtn":  "  تنظیمات",
	"QuitBtn":      "  خروج",
}

static func apply(menu: Control) -> void:
	DisplayServer.window_set_title(GAME_NAME)
	_readable_theme(menu)
	var bold := _load_font(FONT_BOLD_PATH)
	var reg  := _load_font(FONT_REG_PATH)
	_restyle_background(menu)
	_restyle_title(menu, bold)
	_add_logo_knights(menu)
	_fix_layout(menu)
	_place_main_column(menu)
	_restyle_buttons(menu, bold)
	_style_main_buttons(menu)
	_style_page_buttons(menu)
	_add_points_pill(menu, reg)
	_add_top_icons(menu)
	_add_account_panel(menu, reg)
	_add_news_panel(menu, reg)
	_add_footer_slogan(menu, reg)
	_restyle_credit(menu, reg)
	_add_splash(menu, bold, reg)

static func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		return load(path) as Font
	return null

static func _restyle_background(menu: Control) -> void:
	for n in ["Bg", "Circuit", "DukeIcon", "Panel"]:
		var c := menu.get_node_or_null(n) as CanvasItem
		if c != null:
			c.visible = false
	if ResourceLoader.exists(BG_MOCK_PATH):
		# Palace picture from the mockup (its UI is removed), behind everything.
		var pic := TextureRect.new()
		pic.name = "QajarBackdrop"
		pic.texture = load(BG_MOCK_PATH) as Texture2D
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu.add_child(pic)
		menu.move_child(pic, 0)
	else:
		# Live 3D courtyard behind everything
		var backdrop := QajarBackdrop.new()
		backdrop.name = "QajarBackdrop"
		backdrop.z_index = -5
		menu.add_child(backdrop)
		menu.move_child(backdrop, 0)
	# Dark edges (left column and right cards) so the panels stay readable over the picture.
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.62, 0.70, 1.0])
	grad.colors = PackedColorArray([Color(0.02, 0.07, 0.10, 0.85), Color(0.02, 0.07, 0.10, 0.0),
			Color(0.02, 0.07, 0.10, 0.0), Color(0.02, 0.06, 0.09, 0.80), Color(0.02, 0.06, 0.09, 0.90)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	gt.width = 512
	gt.height = 4
	var shade := TextureRect.new()
	shade.name = "QajarShade"
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.z_index = -4
	menu.add_child(shade)
	menu.move_child(shade, 1)

static func _restyle_title(menu: Control, bold: Font) -> void:
	var title := menu.get_node_or_null("Title") as Label
	if title == null:
		return
	title.text = GAME_NAME
	title.add_theme_color_override("font_color", GOLD)
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.10))
	title.add_theme_constant_override("outline_size", 14)
	if bold != null:
		title.add_theme_font_override("font", bold)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Nastaliq has very tall glyphs: give the title its own band above the panel.
	title.anchor_top = 0.03
	title.anchor_bottom = 0.25
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

## Right-to-left layout (Persian) and spacing that leaves room for the tall Nastaliq title.
static func _fix_layout(menu: Control) -> void:
	var panel := menu.get_node_or_null("MainPanel") as Control
	if panel != null:
		panel.anchor_top = 0.27
		panel.offset_top = 0.0
		panel.anchor_bottom = 0.97
		panel.offset_bottom = 0.0
	# Form pages: compact, even rows with narrower label column so fields get the space.
	for page_name in ["PvPVBox", "PvAIVBox"]:
		var page := menu.get_node_or_null("MainPanel/" + page_name) as VBoxContainer
		if page == null:
			continue
		page.add_theme_constant_override("separation", 10)
		for c in page.get_children():
			if c is HBoxContainer:
				c.add_theme_constant_override("separation", 20)
				for cc in c.get_children():
					if cc is Label:
						(cc as Label).custom_minimum_size.x = 190.0
						(cc as Label).size_flags_vertical = Control.SIZE_SHRINK_CENTER
					elif cc is OptionButton:
						(cc as Control).custom_minimum_size.y = 64.0
			elif c is Button:
				(c as Button).custom_minimum_size.y = 84.0
	for field in panel.find_children("*", "OptionButton", true, false):
		style_field(field as Control)
	for field in panel.find_children("*", "LineEdit", true, false):
		style_field(field as Control)
	var grid := menu.get_node_or_null("MainPanel/MainVBox") as GridContainer
	if grid != null:
		# One column, like the mockup's left-hand button stack; shorter buttons so all fit.
		grid.columns = 1
		grid.add_theme_constant_override("v_separation", 6)
		for c in grid.get_children():
			if c is Button:
				(c as Button).custom_minimum_size.y = 70.0

## Visible framed look for input fields (dark teal fill, thin gold border).
static func style_field(c: Control) -> void:
	if c is Button:
		(c as Button).flat = false
	for state in ["normal", "hover", "pressed", "focus", "read_only", "normal_mirrored", "hover_mirrored", "pressed_mirrored", "disabled", "disabled_mirrored"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.14, 0.18, 0.92)
		sb.set_border_width_all(2)
		sb.border_color = Color(0.80, 0.63, 0.24, 0.95 if state == "focus" else 0.65)
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 14.0
		sb.content_margin_right = 14.0
		sb.content_margin_top = 4.0
		sb.content_margin_bottom = 4.0
		c.add_theme_stylebox_override(state, sb)

## Flips every page inside MainPanel to right-to-left (call after all pages exist).
static func apply_rtl(menu: Control) -> void:
	# Subtitles go last: Help, About, Shop and Profile buttons only exist once _ready has run this far.
	_add_subtitles(menu, _load_font(FONT_REG_PATH))
	var panel := menu.get_node_or_null("MainPanel") as Control
	if panel == null:
		return
	for page in panel.get_children():
		if page is Control:
			(page as Control).layout_direction = Control.LAYOUT_DIRECTION_RTL
	if panel is PanelContainer:
		_bind_page_glass(panel as PanelContainer)

## One glass frame for every sub-page (duel setup, stats, settings, LAN, info, shop, profile):
## the frame shows only while a sub-page is open, so the main column stays on the picture.
static func _bind_page_glass(panel: PanelContainer) -> void:
	var glass := _panel_box()
	var clear := StyleBoxEmpty.new()
	var refresh := func() -> void:
		var sub_open := false
		for c in panel.get_children():
			if c.name != "MainVBox" and c is CanvasItem and (c as CanvasItem).visible:
				sub_open = true
		panel.add_theme_stylebox_override("panel", glass if sub_open else clear)
	for c in panel.get_children():
		if c.name != "MainVBox" and c is CanvasItem:
			(c as CanvasItem).visibility_changed.connect(refresh)
	refresh.call()

static func _restyle_buttons(menu: Control, bold: Font) -> void:
	for node_name in BUTTON_TEXT:
		var b := menu.find_child(node_name, true, false) as Button
		if b == null:
			continue
		b.text = BUTTON_TEXT[node_name]
		if bold != null:
			b.add_theme_font_override("font", bold)
		b.add_theme_font_size_override("font_size", 30)
		b.add_theme_constant_override("outline_size", 8)

## Main page: the button column and the title move to the left, like the mockup.
## Sub-pages (stats, settings, forms) keep the original right-hand place.
static func _place_main_column(menu: Control) -> void:
	var panel := menu.get_node_or_null("MainPanel") as Control
	var main_page := menu.get_node_or_null("MainPanel/MainVBox") as Control
	var title := menu.get_node_or_null("Title") as Control
	if panel == null or main_page == null:
		return
	var place := func(on_main: bool) -> void:
		if on_main:
			# Column starts below the title band and ends above the bottom edge.
			panel.anchor_left = 0.035
			panel.anchor_right = 0.30
			panel.anchor_top = 0.17
			panel.anchor_bottom = 0.97
			if title != null:
				title.anchor_left = 0.30
				title.anchor_right = 0.70
				title.anchor_top = 0.02
				title.anchor_bottom = 0.21
		else:
			panel.anchor_left = 0.47864583
			panel.anchor_right = 0.9546875
			panel.anchor_top = 0.27
			panel.anchor_bottom = 0.97
			if title != null:
				title.anchor_left = 0.30
				title.anchor_right = 0.70
				title.anchor_top = 0.02
				title.anchor_bottom = 0.21
	place.call(main_page.is_visible_in_tree())
	main_page.visibility_changed.connect(func() -> void: place.call(main_page.visible))

## Mockup look for the main menu buttons: dark glass fill, gold frame, and a soft
## gold glow on hover.
static func _style_main_buttons(menu: Control) -> void:
	var column := menu.get_node_or_null("MainPanel/MainVBox")
	if column == null:
		return
	for child in column.get_children():
		if not (child is Button):
			continue
		var btn := child as Button
		btn.add_theme_stylebox_override("normal", _menu_box(Color(0.04, 0.08, 0.11, 0.86), Color(0.80, 0.63, 0.24, 0.85), 0))
		btn.add_theme_stylebox_override("hover", _menu_box(Color(0.08, 0.14, 0.18, 0.92), GOLD, 14))
		btn.add_theme_stylebox_override("pressed", _menu_box(Color(0.02, 0.04, 0.06, 0.95), GOLD_DARK, 0))
		btn.add_theme_stylebox_override("focus", _menu_box(Color(0.04, 0.08, 0.11, 0.86), GOLD, 0))
		btn.add_theme_color_override("font_color", Color(0.96, 0.91, 0.78))
		btn.add_theme_color_override("font_hover_color", GOLD)
		btn.add_theme_color_override("font_pressed_color", GOLD)
		btn.add_theme_font_size_override("font_size", 24)
		btn.custom_minimum_size.y = 70.0

static func _menu_box(fill: Color, border: Color, glow: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_border_width_all(2)
	sb.border_color = border
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 22.0
	sb.content_margin_right = 22.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	if glow > 0:
		sb.shadow_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.45)
		sb.shadow_size = glow
	return sb

const PROFILE := preload("res://scripts/systems/player_profile.gd")

## Points pill, top-right, shown only on the main page (like the coin counter in the mockup).
static func _add_points_pill(menu: Control, reg: Font) -> void:
	var pill := PanelContainer.new()
	pill.name = "QajarPoints"
	pill.z_index = 10
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.anchor_left = 1.0
	pill.anchor_right = 1.0
	pill.anchor_top = 0.0
	pill.anchor_bottom = 0.0
	pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pill.offset_left = -236.0
	pill.offset_right = -236.0
	pill.offset_top = 20.0
	pill.offset_bottom = 20.0
	pill.add_theme_stylebox_override("panel", _menu_box(Color(0.04, 0.08, 0.11, 0.88), GOLD, 0))
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.add_theme_color_override("font_color", GOLD)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.09))
	lbl.add_theme_constant_override("outline_size", 6)
	if reg != null:
		lbl.add_theme_font_override("font", reg)
	var pill_row := HBoxContainer.new()
	pill_row.add_theme_constant_override("separation", 10)
	var coin := TextureRect.new()
	coin.custom_minimum_size = Vector2(36, 36)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(ICON_DIR + "ic_coin.png"):
		coin.texture = load(ICON_DIR + "ic_coin.png") as Texture2D
	pill_row.add_child(coin)
	pill_row.add_child(lbl)
	pill.add_child(pill_row)
	menu.add_child(pill)
	var main_page := menu.get_node_or_null("MainPanel/MainVBox") as Control
	var refresh := func() -> void:
		lbl.text = "امتیاز  %s  ＋" % FaText.digits(ShopWallet.points())
	refresh.call()
	if main_page != null:
		pill.visible = main_page.visible
		main_page.visibility_changed.connect(func() -> void:
			pill.visible = main_page.visible
			if main_page.visible:
				refresh.call())

## Profile card, top-left: avatar, name and rating of the profile this PC plays as.
static func _add_profile_card(menu: Control, reg: Font) -> void:
	var card := PanelContainer.new()
	card.name = "QajarProfileCard"
	card.z_index = 10
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.position = Vector2(24, 20)
	card.custom_minimum_size = Vector2(380, 0)
	var card_box := _menu_box(Color(0.04, 0.08, 0.11, 0.90), GOLD, 0)
	card_box.content_margin_top = 14.0
	card_box.content_margin_bottom = 14.0
	card_box.content_margin_left = 16.0
	card_box.content_margin_right = 16.0
	card.add_theme_stylebox_override("panel", card_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var avatar := TextureRect.new()
	avatar.custom_minimum_size = Vector2(84, 84)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists("res://assets/textures/ui/duke.png"):
		avatar.texture = load("res://assets/textures/ui/duke.png") as Texture2D
	row.add_child(avatar)
	var col := VBoxContainer.new()
	row.add_child(col)
	var name_lbl := Label.new()
	name_lbl.add_theme_font_size_override("font_size", 26)
	name_lbl.add_theme_color_override("font_color", GOLD)
	var stat_lbl := Label.new()
	stat_lbl.add_theme_font_size_override("font_size", 18)
	stat_lbl.add_theme_color_override("font_color", Color(0.96, 0.91, 0.78))
	if reg != null:
		name_lbl.add_theme_font_override("font", reg)
		stat_lbl.add_theme_font_override("font", reg)
	col.add_child(name_lbl)
	col.add_child(stat_lbl)
	var xp := ProgressBar.new()
	xp.show_percentage = false
	xp.min_value = 0.0
	xp.max_value = 100.0
	xp.custom_minimum_size = Vector2(0, 12)
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = GOLD
	xp.add_theme_stylebox_override("fill", xp_fill)
	var xp_back := StyleBoxFlat.new()
	xp_back.bg_color = Color(0.10, 0.10, 0.10, 0.85)
	xp.add_theme_stylebox_override("background", xp_back)
	col.add_child(xp)
	menu.add_child(card)
	var refresh := func() -> void:
		card.visible = PROFILE.has_profile()
		if not card.visible:
			return
		var n: String = PROFILE.current_name()
		name_lbl.text = n
		avatar.texture = PROFILE.avatar_for(PROFILE.current_shah())
		var elo := 1000
		var games := 0
		var save := menu.get_node_or_null("/root/SaveManager")
		if save != null and bool(save.call("player_exists", n)):
			var p: Dictionary = save.call("get_player", n)
			elo = int(p.get("elo", 1000))
			games = int(p.get("games_played", 0))
		stat_lbl.text = "%s  ·  ELO %s  ·  بازی‌ها %s" % [_rank_name(elo), FaText.digits(elo), FaText.digits(games)]
		xp.value = _rank_progress(elo) * 100.0
	refresh.call()
	var main_page := menu.get_node_or_null("MainPanel/MainVBox") as Control
	if main_page != null:
		main_page.visibility_changed.connect(func() -> void:
			if main_page.visible:
				refresh.call())

## Top-right icon row (bell, settings, power), as in the mockup.
static func _add_top_icons(menu: Control) -> void:
	var row := HBoxContainer.new()
	row.name = "QajarTopIcons"
	row.z_index = 10
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.anchor_top = 0.0
	row.anchor_bottom = 0.0
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_left = -24.0
	row.offset_right = -24.0
	row.offset_top = 28.0
	row.offset_bottom = 28.0
	row.add_theme_constant_override("separation", 12)
	menu.add_child(row)
	var settings_btn := menu.get_node_or_null("MainPanel/MainVBox/SettingsBtn") as Button
	row.add_child(_icon_tex_button("ic_bell", "🔔", "اعلان‌ها", func() -> void: pass))
	row.add_child(_icon_tex_button("ic_gear", "⚙", "تنظیمات", func() -> void:
		if settings_btn != null:
			settings_btn.emit_signal("pressed")))
	row.add_child(_icon_tex_button("ic_power", "⏻", "خروج", func() -> void: menu.get_tree().quit()))

## Icon button: the mockup icon file when it exists, otherwise the text glyph.
static func _icon_tex_button(file: String, glyph: String, tip: String, handler: Callable) -> Button:
	var b := _icon_button(glyph, tip, handler)
	var p := ICON_DIR + file + ".png"
	if ResourceLoader.exists(p):
		b.text = ""
		b.icon = load(p) as Texture2D
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(56, 56)
	return b

static func _icon_button(glyph: String, tip: String, handler: Callable) -> Button:
	var b := Button.new()
	b.text = glyph
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(52, 52)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", GOLD)
	b.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	var normal := _menu_box(Color(0.04, 0.08, 0.11, 0.86), Color(0.80, 0.63, 0.24, 0.85), 0)
	var hover := _menu_box(Color(0.08, 0.14, 0.18, 0.92), GOLD, 0)
	for sb in [normal, hover]:
		sb.content_margin_left = 0.0
		sb.content_margin_right = 0.0
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.pressed.connect(handler)
	return b

## "آمار سریع" card on the right of the main page (mockup's Quick Stats).
static func _add_quick_stats(menu: Control, reg: Font) -> void:
	var main_page := menu.get_node_or_null("MainPanel/MainVBox") as Control
	var card := PanelContainer.new()
	card.name = "QajarQuickStats"
	card.z_index = 10
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.anchor_left = 0.665
	card.anchor_right = 0.965
	card.anchor_top = 0.55
	card.anchor_bottom = 0.86
	card.add_theme_stylebox_override("panel", _menu_box(Color(0.04, 0.08, 0.11, 0.88), GOLD, 0))
	_side_host(menu).add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	card.add_child(col)
	col.add_child(_quick_label("آمار سریع", 26, GOLD, reg))
	var values: Array[Label] = []
	for title_text in ["امتیاز ELO", "برد", "باخت", "بازی‌ها", "رتبه"]:
		var row := HBoxContainer.new()
		col.add_child(row)
		var name_lbl := _quick_label(title_text, 20, Color(0.96, 0.91, 0.78), reg)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)
		var val := _quick_label("-", 20, GOLD, reg)
		row.add_child(val)
		values.append(val)
	var keys := ["elo", "wins", "losses", "games_played"]
	# Progress toward the next rank
	var rank_bar := ProgressBar.new()
	rank_bar.show_percentage = false
	rank_bar.min_value = 0.0
	rank_bar.max_value = 100.0
	rank_bar.custom_minimum_size = Vector2(0, 12)
	var rank_fill := StyleBoxFlat.new()
	rank_fill.bg_color = GOLD
	rank_bar.add_theme_stylebox_override("fill", rank_fill)
	var rank_back := StyleBoxFlat.new()
	rank_back.bg_color = Color(0.10, 0.10, 0.10, 0.85)
	rank_bar.add_theme_stylebox_override("background", rank_back)
	col.add_child(rank_bar)
	var refresh := func() -> void:
		if main_page != null:
			card.visible = main_page.visible
		var has := PROFILE.has_profile()
		var p: Dictionary = {}
		if has:
			var save := menu.get_node_or_null("/root/SaveManager")
			var n: String = PROFILE.current_name()
			if save != null and bool(save.call("player_exists", n)):
				var got: Variant = save.call("get_player", n)
				if got is Dictionary:
					p = got
		for i in range(keys.size()):
			var fallback := 1000 if i == 0 else 0
			values[i].text = FaText.digits(int(p.get(keys[i], fallback))) if has else "-"
		values[4].text = _rank_name(int(p.get("elo", 1000))) if has else "-"
		rank_bar.value = _rank_progress(int(p.get("elo", 1000))) * 100.0 if has else 0.0
	refresh.call()
	if main_page != null:
		main_page.visibility_changed.connect(refresh)

static func _quick_label(text: String, size: int, color: Color, reg: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if reg != null:
		l.add_theme_font_override("font", reg)
	return l

## Mockup-style menu buttons: a Persian title and a small subtitle under it.
const SUBTITLES := {
	"PvPBtn": ["دو نفره", "شطرنج کلاسیک با دوست"],
	"PvAIBtn": ["مقابل رایانه", "بازی با هوش مصنوعی"],
	"OnlineBtn": ["شبکه محلی", "بازی در شبکهٔ محلی"],
	"StatsBtn": ["آمار", "سوابق و رتبه‌بندی"],
	"SettingsBtn": ["تنظیمات", "صدا، کنترل و دوئل"],
	"HelpBtn": ["راهنما", "یادگیری بازی"],
	"AboutBtn": ["درباره", "دربارهٔ شاه‌کُش"],
	"ShopBtn": ["فروشگاه", "خرید تفنگ و شاه"],
	"ProfileBtn": ["پروفایل", "نام و آمار شما"],
	"QuitBtn": ["خروج", "بستن بازی"],
}

const ICON_BY_NODE := {
	"PvPBtn": "ic_local", "PvAIBtn": "ic_online", "OnlineBtn": "ic_friends", "StatsBtn": "ic_stats",
	"SettingsBtn": "ic_gear", "HelpBtn": "ic_chat", "AboutBtn": "ic_news",
	"ShopBtn": "ic_market", "ProfileBtn": "ic_avatar", "QuitBtn": "ic_exit",
}
const ICON_DIR := "res://assets/textures/icons/"

## Icon file for a menu button, or null if the file is not in assets/textures/icons yet.
static func _icon_for(node_name: String) -> Texture2D:
	var key := String(ICON_BY_NODE.get(node_name, ""))
	if key == "":
		return null
	var p := ICON_DIR + key + ".png"
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null

static func _add_subtitles(menu: Control, reg: Font) -> void:
	for node_name in SUBTITLES:
		var b := menu.find_child(node_name, true, false) as Button
		if b == null:
			push_warning("QajarMenuTheme: button %s not found" % node_name)
			continue
		var pair: Array = SUBTITLES[node_name]
		# Title and subtitle as two lines of the button's own text (renders reliably).
		b.text = "%s  ·  %s" % [String(pair[0]), String(pair[1])]
		b.add_theme_font_size_override("font_size", 19)
		b.custom_minimum_size.y = 62.0
		if node_name == "PvPBtn":
			b.add_theme_stylebox_override("normal", _menu_box(Color(0.12, 0.09, 0.03, 0.92), GOLD, 16))
		var tex := _icon_for(node_name)
		if tex != null:
			b.icon = tex
			b.add_theme_constant_override("icon_max_width", 56)
			b.layout_direction = Control.LAYOUT_DIRECTION_LTR
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.expand_icon = false

## Entry screen shown once per launch: Persian title, slogan and an «ورود» button.
static var _splash_shown: bool = false

static func _add_splash(menu: Control, bold: Font, reg: Font) -> void:
	if _splash_shown:
		return
	_splash_shown = true
	var layer := Control.new()
	layer.name = "QajarSplash"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.z_index = 100
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	menu.add_child(layer)
	var bg := TextureRect.new()
	if ResourceLoader.exists(BG_PATH):
		bg.texture = load(BG_PATH) as Texture2D
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.06, 0.09, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 28)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(col)
	var title := Label.new()
	title.text = GAME_NAME
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 80)
	title.add_theme_color_override("font_color", GOLD)
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.10))
	title.add_theme_constant_override("outline_size", 14)
	if bold != null:
		title.add_theme_font_override("font", bold)
	col.add_child(title)
	var slogan := _quick_label("راهبرد  +  مهارت  +  افتخار", 26, Color(0.95, 0.84, 0.52), reg)
	slogan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(slogan)
	var enter := Button.new()
	enter.text = "ورود"
	enter.custom_minimum_size = Vector2(280, 64)
	enter.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	enter.add_theme_font_size_override("font_size", 28)
	enter.add_theme_color_override("font_color", Color(0.96, 0.91, 0.78))
	enter.add_theme_color_override("font_hover_color", GOLD)
	enter.add_theme_stylebox_override("normal", _menu_box(Color(0.04, 0.08, 0.11, 0.86), Color(0.80, 0.63, 0.24, 0.85), 0))
	enter.add_theme_stylebox_override("hover", _menu_box(Color(0.08, 0.14, 0.18, 0.92), GOLD, 14))
	if reg != null:
		enter.add_theme_font_override("font", reg)
	enter.pressed.connect(func() -> void: _leave_splash(layer, menu))
	col.add_child(enter)

## Fades the entry screen out. A first-time player (no profile) goes straight to the profile page.
static func _leave_splash(layer: Control, menu: Control) -> void:
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := layer.create_tween()
	tw.tween_property(layer, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func() -> void:
		layer.queue_free()
		if not PROFILE.has_profile():
			var pb := menu.find_child("ProfileBtn", true, false) as Button
			if pb != null:
				pb.emit_signal("pressed"))

## One column on the right of the main page holding the three cards, so they stack.
static func _side_host(menu: Control) -> VBoxContainer:
	var existing := menu.get_node_or_null("QajarSideColumn") as VBoxContainer
	if existing != null:
		return existing
	var col := VBoxContainer.new()
	col.name = "QajarSideColumn"
	col.z_index = 10
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.anchor_left = 0.665
	col.anchor_right = 0.965
	col.anchor_top = 0.19
	col.anchor_bottom = 0.98
	col.add_theme_constant_override("separation", 10)
	menu.add_child(col)
	return col

## Right-hand cards for the main page (mockup): featured gun, then the player's loadout.
const SHOP_PIECES := [ChessEnums.PieceType.PAWN, ChessEnums.PieceType.KNIGHT, ChessEnums.PieceType.BISHOP,
		ChessEnums.PieceType.ROOK, ChessEnums.PieceType.QUEEN, ChessEnums.PieceType.KING]

static func _add_side_cards(menu: Control, reg: Font) -> void:
	var main_page := menu.get_node_or_null("MainPanel/MainVBox") as Control
	var cream := Color(0.96, 0.91, 0.78)
	var box := _menu_box(Color(0.04, 0.08, 0.11, 0.88), GOLD, 0)

	# Featured gun, with a shortcut to the shop
	var featured := PanelContainer.new()
	featured.name = "QajarFeatured"
	featured.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	featured.z_index = 10
	featured.mouse_filter = Control.MOUSE_FILTER_IGNORE
	featured.anchor_left = 0.665
	featured.anchor_right = 0.965
	featured.anchor_top = 0.19
	featured.anchor_bottom = 0.36
	featured.add_theme_stylebox_override("panel", box)
	_side_host(menu).add_child(featured)
	var fcol := VBoxContainer.new()
	fcol.add_theme_constant_override("separation", 8)
	featured.add_child(fcol)
	fcol.add_child(_quick_label("تفنگ ویژه", 22, cream, reg))
	var gun: Dictionary = FpsWeaponDefs.get_def(ChessEnums.PieceType.PAWN)
	fcol.add_child(_quick_label(String(gun["name"]), 30, GOLD, reg))
	var shop_btn := Button.new()
	shop_btn.text = "فروشگاه"
	shop_btn.custom_minimum_size = Vector2(200, 44)
	shop_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	shop_btn.add_theme_font_size_override("font_size", 22)
	shop_btn.add_theme_color_override("font_color", Color(0.10, 0.06, 0.02))
	shop_btn.add_theme_stylebox_override("normal", _menu_box(Color(0.85, 0.64, 0.22), GOLD, 0))
	shop_btn.add_theme_stylebox_override("hover", _menu_box(GOLD, GOLD, 0))
	if reg != null:
		shop_btn.add_theme_font_override("font", reg)
	shop_btn.pressed.connect(func() -> void:
		var sb := menu.get_node_or_null("MainPanel/MainVBox/ShopBtn") as Button
		if sb != null:
			sb.emit_signal("pressed"))
	fcol.add_child(shop_btn)

	# Loadout: the guns this player has bought
	var loadout := PanelContainer.new()
	loadout.name = "QajarLoadout"
	loadout.z_index = 10
	loadout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loadout.anchor_left = 0.665
	loadout.anchor_right = 0.965
	loadout.anchor_top = 0.37
	loadout.anchor_bottom = 0.53
	loadout.add_theme_stylebox_override("panel", box)
	_side_host(menu).add_child(loadout)
	var lcol := VBoxContainer.new()
	lcol.add_theme_constant_override("separation", 8)
	loadout.add_child(lcol)
	lcol.add_child(_quick_label("جنگ‌افزار شما", 24, GOLD, reg))
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 8)
	lcol.add_child(tiles)

	var refresh := func() -> void:
		if main_page != null:
			featured.visible = main_page.visible
			loadout.visible = main_page.visible
		for c in tiles.get_children():
			c.queue_free()
		var shown := 0
		for t in SHOP_PIECES:
			if not ShopWallet.is_gun_owned(t) or shown >= 4:
				continue
			shown += 1
			var tile := PanelContainer.new()
			tile.custom_minimum_size = Vector2(120, 60)
			tile.add_theme_stylebox_override("panel", _menu_box(Color(0.02, 0.05, 0.07, 0.9), Color(0.80, 0.63, 0.24, 0.6), 0))
			var tcol := VBoxContainer.new()
			tile.add_child(tcol)
			tcol.add_child(_quick_label(FpsWeaponDefs.piece_name(t), 16, cream, reg))
			tcol.add_child(_quick_label(String(FpsWeaponDefs.get_def(t)["name"]), 16, GOLD, reg))
			tiles.add_child(tile)
	refresh.call()
	if main_page != null:
		main_page.visibility_changed.connect(refresh)

## Slogan at the bottom-right of the main page (mockup footer).
static func _add_footer_slogan(menu: Control, reg: Font) -> void:
	var main_page := menu.get_node_or_null("MainPanel/MainVBox") as Control
	var lbl := _quick_label("راهبرد  +  مهارت  +  افتخار", 22, Color(0.95, 0.84, 0.52), reg)
	lbl.name = "QajarSlogan"
	lbl.z_index = 10
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.anchor_left = 0.665
	lbl.anchor_right = 0.965
	lbl.anchor_top = 1.0
	lbl.anchor_bottom = 1.0
	lbl.offset_top = -64.0
	lbl.offset_bottom = -32.0
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.add_child(lbl)
	if main_page != null:
		lbl.visible = main_page.visible
		main_page.visibility_changed.connect(func() -> void: lbl.visible = main_page.visible)

## Share of the way from the current rank to the next one (0 to 1).
static func _rank_progress(elo: int) -> float:
	var bands := [[0, 1100], [1100, 1300], [1300, 1500], [1500, 2000]]
	for b in bands:
		if elo < int(b[1]):
			return clampf(float(elo - int(b[0])) / float(int(b[1]) - int(b[0])), 0.0, 1.0)
	return 1.0

## Rank name from the ELO rating (thresholds are a first guess).
static func _rank_name(elo: int) -> String:
	if elo >= 1500:
		return "الماس"
	if elo >= 1300:
		return "طلا"
	if elo >= 1100:
		return "نقره"
	return "برنز"

static func _restyle_credit(menu: Control, reg: Font) -> void:
	var lbl := menu.get_node_or_null("Version") as Label
	if lbl == null:
		return
	var v := str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	lbl.text = "شاه‌کُش  |  نسخهٔ %s" % FaText.digits(FaText.decimal(v))
	lbl.anchor_top = 0.958
	lbl.anchor_bottom = 0.99
	lbl.offset_top = 0.0
	lbl.offset_bottom = 0.0
	lbl.text_direction = Control.TEXT_DIRECTION_RTL
	lbl.add_theme_color_override("font_color", Color(0.95, 0.84, 0.52))
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.09))
	lbl.add_theme_constant_override("outline_size", 8)
	if reg != null:
		lbl.add_theme_font_override("font", reg)

# ── Thin gold ornament above and below the button column ────────────────
static func _add_arch_with_kings(menu: Control) -> void:
	var holder := Control.new()
	holder.name = "QajarOrnament"
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.z_index = -3
	menu.add_child(holder)
	var orn := _Ornament.new()
	orn.set_anchors_preset(Control.PRESET_FULL_RECT)
	orn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(orn)


class _Ornament extends Control:
	func _draw() -> void:
		var gold := Color(0.80, 0.63, 0.24, 0.9)
		var x0 := size.x * 0.495
		var x1 := size.x * 0.965
		var y_top := size.y * 0.075
		var y_bot := size.y * 0.925
		# vertical gold rule on the left edge of the panel with a star at each end
		draw_line(Vector2(x0, y_top), Vector2(x0, y_bot), Color(gold.r, gold.g, gold.b, 0.5), 1.5, true)
		draw_line(Vector2(x0 + 8, y_top + 10), Vector2(x0 + 8, y_bot - 10), Color(gold.r, gold.g, gold.b, 0.25), 1.0, true)
		_star(Vector2(x0, y_top), 11.0, gold)
		_star(Vector2(x0, y_bot), 11.0, gold)
		# horizontal rules under the title area
		var yt := size.y * 0.252
		draw_line(Vector2(x0 + 30, yt), Vector2(x1, yt), Color(gold.r, gold.g, gold.b, 0.55), 1.5, true)
		_star(Vector2((x0 + x1) * 0.5 + 15, yt), 9.0, gold)

	func _star(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for k in range(16):
			var a := TAU * float(k) / 16.0
			var rr := r if k % 2 == 0 else r * 0.5
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		pts.append(pts[0])
		draw_polyline(pts, col, 1.6, true)

## Logo knights on both sides of the title (from the mockup).
static func _add_logo_knights(menu: Control) -> void:
	var path := ICON_DIR + "tg_knight_l.png"
	if not ResourceLoader.exists(path):
		return
	var tex := load(path) as Texture2D
	for side in [0, 1]:
		var k := TextureRect.new()
		k.name = "QajarKnight%s" % ("L" if side == 0 else "R")
		k.texture = tex
		k.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		k.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		k.flip_h = side == 1
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		k.anchor_top = 0.02
		k.anchor_bottom = 0.21
		if side == 0:
			k.anchor_left = 0.315
			k.anchor_right = 0.355
		else:
			k.anchor_left = 0.645
			k.anchor_right = 0.685
		menu.add_child(k)

static func _panel_box() -> StyleBoxFlat:
	return _menu_box(Color(0.04, 0.08, 0.11, 0.90), GOLD, 0)

## Account status card, right side (mockup): rank, ELO, record and progress.
static func _add_account_panel(menu: Control, reg: Font) -> void:
	var main_page := menu.get_node_or_null("MainPanel/MainVBox") as Control
	var cream := Color(0.96, 0.91, 0.78)
	var card := PanelContainer.new()
	card.name = "QajarAccount"
	card.z_index = 10
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.anchor_left = 0.697
	card.anchor_right = 0.984
	card.anchor_top = 0.19
	card.anchor_bottom = 0.53
	card.add_theme_stylebox_override("panel", _panel_box())
	menu.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	var crown := TextureRect.new()
	crown.custom_minimum_size = Vector2(40, 40)
	crown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(ICON_DIR + "tg_crown.png"):
		crown.texture = load(ICON_DIR + "tg_crown.png") as Texture2D
	head.add_child(crown)
	head.add_child(_quick_label("وضعیت حساب", 26, GOLD, reg))
	col.add_child(head)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	col.add_child(body)
	var emblem := TextureRect.new()
	emblem.custom_minimum_size = Vector2(120, 120)
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(ICON_DIR + "ic_rank.png"):
		emblem.texture = load(ICON_DIR + "ic_rank.png") as Texture2D
	body.add_child(emblem)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(info)
	var rank_lbl := _quick_label("-", 24, GOLD, reg)
	var elo_lbl := _quick_label("-", 20, cream, reg)
	var rec_lbl := _quick_label("-", 20, cream, reg)
	info.add_child(rank_lbl)
	info.add_child(elo_lbl)
	info.add_child(rec_lbl)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.custom_minimum_size = Vector2(0, 12)
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD
	bar.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.10, 0.10, 0.10, 0.85)
	bar.add_theme_stylebox_override("background", back)
	col.add_child(bar)
	var refresh := func() -> void:
		var has := PROFILE.has_profile()
		var p: Dictionary = {}
		if has:
			var save := menu.get_node_or_null("/root/SaveManager")
			var n: String = PROFILE.current_name()
			if save != null and bool(save.call("player_exists", n)):
				var got: Variant = save.call("get_player", n)
				if got is Dictionary:
					p = got
		var elo := int(p.get("elo", 1000))
		rank_lbl.text = "رتبه: %s" % _rank_name(elo) if has else "رتبه: -"
		elo_lbl.text = "ELO: %s" % FaText.digits(elo) if has else "ELO: -"
		rec_lbl.text = "برد %s  ·  باخت %s" % [FaText.digits(int(p.get("wins", 0))), FaText.digits(int(p.get("losses", 0)))] if has else "-"
		bar.value = _rank_progress(elo) * 100.0 if has else 0.0
	refresh.call()
	if main_page != null:
		card.visible = main_page.visible
		main_page.visibility_changed.connect(func() -> void:
			card.visible = main_page.visible
			if main_page.visible:
				refresh.call())

## News card, right side (mockup): three rows with thumbnails. Sample text for now.
static func _add_news_panel(menu: Control, reg: Font) -> void:
	var main_page := menu.get_node_or_null("MainPanel/MainVBox") as Control
	var cream := Color(0.96, 0.91, 0.78)
	var card := PanelContainer.new()
	card.name = "QajarNews"
	card.z_index = 10
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.anchor_left = 0.697
	card.anchor_right = 0.984
	card.anchor_top = 0.555
	card.anchor_bottom = 0.887
	card.add_theme_stylebox_override("panel", _panel_box())
	menu.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	col.add_child(_quick_label("آخرین اخبار", 26, GOLD, reg))
	var items := [
		["tg_news1", "رویداد ویژه کریسمس آغاز شد!", "تا ۱۵ دی فرصت دارید"],
		["tg_news2", "مسابقات هفتگی", "جوایز بزرگ در انتظار شماست!"],
		["tg_news3", "بروزرسانی جدید", "نسخه ۱.۲.۰ منتشر شد"],
	]
	for it in items:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		col.add_child(row)
		var pic := TextureRect.new()
		pic.custom_minimum_size = Vector2(130, 60)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var p := ICON_DIR + String(it[0]) + ".png"
		if ResourceLoader.exists(p):
			pic.texture = load(p) as Texture2D
		row.add_child(pic)
		var txt := VBoxContainer.new()
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.add_child(_quick_label(String(it[1]), 18, GOLD, reg))
		txt.add_child(_quick_label(String(it[2]), 15, cream, reg))
		row.add_child(txt)
	if main_page != null:
		card.visible = main_page.visible
		main_page.visibility_changed.connect(func() -> void: card.visible = main_page.visible)

## Sub-pages inside the main panel (duel setup, stats, settings): same glass and gold buttons
## as the main column. Option and check buttons keep their own look.
static func _style_page_buttons(menu: Control) -> void:
	for page_name in ["PvPVBox", "PvAIVBox", "StatsVBox", "SettingsVBox"]:
		var page := menu.get_node_or_null("MainPanel/" + page_name)
		if page == null:
			continue
		for c in page.find_children("*", "Button", true, false):
			if c is OptionButton or c is CheckButton:
				continue
			style_button(c as Button)

## Dark outline for all labels and buttons, so text stays readable over the bright palace picture.
static func _readable_theme(menu: Control) -> void:
	var t := Theme.new()
	t.set_color("font_outline_color", "Label", Color(0.02, 0.04, 0.06))
	t.set_constant("outline_size", "Label", 4)
	t.set_color("font_outline_color", "Button", Color(0.02, 0.04, 0.06))
	t.set_constant("outline_size", "Button", 3)
	menu.theme = t

## The main menu's button look (glass, gold border, gold on hover). Used by the sub-pages and the LAN page.
static func style_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", _menu_box(Color(0.04, 0.08, 0.11, 0.86), Color(0.80, 0.63, 0.24, 0.85), 0))
	btn.add_theme_stylebox_override("hover", _menu_box(Color(0.08, 0.14, 0.18, 0.92), GOLD, 14))
	btn.add_theme_stylebox_override("pressed", _menu_box(Color(0.02, 0.04, 0.06, 0.95), GOLD_DARK, 0))
	btn.add_theme_stylebox_override("focus", _menu_box(Color(0.04, 0.08, 0.11, 0.86), GOLD, 0))
	btn.add_theme_color_override("font_color", Color(0.96, 0.91, 0.78))
	btn.add_theme_color_override("font_hover_color", GOLD)
	btn.add_theme_font_size_override("font_size", 24)
