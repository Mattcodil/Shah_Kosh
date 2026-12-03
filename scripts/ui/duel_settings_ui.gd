## duel_settings_ui.gd
## Adds the "duel" section (mouse sensitivity, field of view, invert Y, opponent
## difficulty) to the settings panel at runtime and keeps CameraConfig in sync.

class_name DuelSettingsUI
extends RefCounted

const FONT_PATH := "res://assets/fonts/NotoNastaliqUrdu.ttf"
const CREAM := Color(0.96, 0.91, 0.78)

static func _pascal(prop: String) -> String:
	var out := ""
	for part in prop.split("_"):
		out += part.capitalize().replace(" ", "")
	return out

## Regroups the settings page into two sections:
##   ظاهر و صدا  (look and sound)
##   بازی و دوئل  (choose your shah, the time of day and the place, then controls)
## Nodes are only moved, never rebuilt, so their signals and values are kept.
static func arrange(content: VBoxContainer) -> void:
	var font: Font = load(FONT_PATH) as Font if ResourceLoader.exists(FONT_PATH) else null
	var appearance := ["VFXRow", "NotationVisibleRow", "NotationHighlightRow", "MusicVolRow", "SFXVolRow"]
	var gameplay := ["DuelTitle", "DuelsEnabledCheck", "ShahRow", "GunsBox", "CourtyardRow", "MapRow", "DifficultyRow",
		"DuelSensitivityRow", "DuelFovRow", "InvertYCheck", "KillCamRow", "FacePlayerRow", "PanSensRow", "TiltSensRow"]
	var idx := 0
	var head := _section_header("ظاهر و صدا", font)
	head.name = "AppearanceHeader"
	content.add_child(head)
	content.move_child(head, idx)
	idx += 1
	for nm in appearance:
		var n := content.get_node_or_null(nm)
		if n != null:
			content.move_child(n, idx)
			idx += 1
	var gheader := _section_header("بازی و دوئل", font)
	gheader.name = "GameplayHeader"
	content.add_child(gheader)
	content.move_child(gheader, idx)
	idx += 1
	var duel_title := content.get_node_or_null("DuelTitle")
	if duel_title != null:
		content.remove_child(duel_title)
		duel_title.queue_free()
	for nm in gameplay:
		if nm == "DuelTitle":
			continue
		var n := content.get_node_or_null(nm)
		if n != null:
			content.move_child(n, idx)
			idx += 1
	# Anything else (e.g. the spacer) stays at the bottom
	var tail := content.get_node_or_null("SettingsTail")
	if tail != null:
		content.move_child(tail, content.get_child_count() - 1)

## Gives a settings switch the gold switch theme (the page's own theme has no
## CheckButton style) and keeps it next to its label instead of the far edge.
static func _style_switch(cb: CheckButton) -> void:
	cb.theme = load("res://themes/check_button.tres") as Theme
	cb.size_flags_horizontal = Control.SIZE_SHRINK_END

static func _section_header(text: String, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", GOLD)
	if font != null:
		l.add_theme_font_override("font", font)
	return l
const GOLD := Color(0.98, 0.80, 0.30)

static func build(content: VBoxContainer) -> void:
	var cfg: Node = content.get_node_or_null("/root/CameraConfig")
	if cfg == null:
		return
	var font: Font = load(FONT_PATH) as Font if ResourceLoader.exists(FONT_PATH) else null

	var title := Label.new()
	title.text = "بازی و دوئل"
	title.name = "DuelTitle"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", GOLD)
	if font != null:
		title.add_theme_font_override("font", font)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)

	_slider_row(content, font, cfg, "حساسیت ماوس", "duel_sensitivity", 1, 10, 1, "%d")
	_slider_row(content, font, cfg, "میدان دید (FOV)", "duel_fov", 60, 100, 1, "%d°")

	var duels := CheckButton.new()
	duels.text = "دوئل تیراندازی فعال باشد"
	duels.name = "DuelsEnabledCheck"
	duels.button_pressed = bool(cfg.get("duels_enabled"))
	duels.add_theme_font_size_override("font_size", 26)
	duels.add_theme_color_override("font_color", CREAM)
	if font != null:
		duels.add_theme_font_override("font", font)
	_style_switch(duels)
	duels.toggled.connect(func(on: bool) -> void:
		cfg.set("duels_enabled", on)
		cfg.save_config())
	content.add_child(duels)

	var inv := CheckButton.new()
	inv.text = "وارونه کردن محور عمودی ماوس"
	inv.name = "InvertYCheck"
	inv.button_pressed = bool(cfg.get("duel_invert_y"))
	inv.add_theme_font_size_override("font_size", 26)
	inv.add_theme_color_override("font_color", CREAM)
	if font != null:
		inv.add_theme_font_override("font", font)
	_style_switch(inv)
	inv.toggled.connect(func(on: bool) -> void:
		cfg.set("duel_invert_y", on)
		cfg.save_config())
	content.add_child(inv)

	_courtyard_row(content, font, cfg)
	_map_row(content, font, cfg)
	_shah_row(content, font, cfg)
	_gun_rows(content, font, cfg)

	var row := HBoxContainer.new()
	row.name = "DifficultyRow"
	row.add_theme_constant_override("separation", 20)
	content.add_child(row)
	var l := Label.new()
	l.text = "سختی حریف رایانه‌ای در دوئل"
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", CREAM)
	if font != null:
		l.add_theme_font_override("font", font)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var opt := OptionButton.new()
	opt.add_item("آسان", 0)
	opt.add_item("متوسط", 1)
	opt.add_item("سخت", 2)
	opt.select(int(cfg.get("duel_difficulty")))
	opt.add_theme_font_size_override("font_size", 26)
	if font != null:
		opt.add_theme_font_override("font", font)
	opt.item_selected.connect(func(idx: int) -> void:
		cfg.set("duel_difficulty", idx)
		cfg.save_config())
	row.add_child(opt)

static func _courtyard_row(content: VBoxContainer, font: Font, cfg: Node) -> void:
	var row := HBoxContainer.new()
	row.name = "CourtyardRow"
	row.add_theme_constant_override("separation", 20)
	content.add_child(row)
	var l := Label.new()
	l.text = "زمان روز در حیاط"
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", CREAM)
	if font != null:
		l.add_theme_font_override("font", font)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var opt := OptionButton.new()
	opt.add_item("غروب", 0)
	opt.add_item("روز", 1)
	opt.add_item("شب", 2)
	opt.add_item("خودکار", 3)
	opt.select(int(cfg.get("courtyard_time")))
	opt.add_theme_font_size_override("font_size", 26)
	if font != null:
		opt.add_theme_font_override("font", font)
	opt.item_selected.connect(func(idx: int) -> void:
		cfg.set("courtyard_time", idx)
		cfg.save_config())
	row.add_child(opt)

## Which Qajar shah the player's king looks like (appearance only).
static func _shah_row(content: VBoxContainer, font: Font, cfg: Node) -> void:
	var row := HBoxContainer.new()
	row.name = "ShahRow"
	row.add_theme_constant_override("separation", 20)
	content.add_child(row)
	var l := Label.new()
	l.text = "شاه شما در بازی"
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", CREAM)
	if font != null:
		l.add_theme_font_override("font", font)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var opt := OptionButton.new()
	for i in range(QajarShahs.COUNT):
		opt.add_item(_shah_item_text(i), i)
	var cur := clampi(int(cfg.get("shah")), 0, QajarShahs.COUNT - 1)
	if not ShopWallet.is_shah_unlocked(cur):
		cur = 0
	opt.select(cur)
	opt.add_theme_font_size_override("font_size", 26)
	if font != null:
		opt.add_theme_font_override("font", font)
	row.add_child(opt)

	var pts := Label.new()
	pts.add_theme_font_size_override("font_size", 22)
	pts.add_theme_color_override("font_color", CREAM)
	if font != null:
		pts.add_theme_font_override("font", font)
	row.add_child(pts)

	var buy := Button.new()
	buy.text = "خرید"
	buy.add_theme_font_size_override("font_size", 22)
	if font != null:
		buy.add_theme_font_override("font", font)
	row.add_child(buy)

	# Points and the buy button are shown only while the selected shah is locked.
	var refresh := func() -> void:
		buy.visible = not ShopWallet.is_shah_unlocked(opt.get_selected_id())
		pts.text = "امتیاز: %d" % ShopWallet.points()
	refresh.call()

	opt.item_selected.connect(func(idx: int) -> void:
		if not ShopWallet.is_shah_unlocked(idx):
			# Locked: stay on the shah in use and show the price.
			opt.select(int(cfg.get("shah")))
			refresh.call()
			return
		cfg.set("shah", idx)
		cfg.save_config()
		refresh.call())

	buy.pressed.connect(func() -> void:
		var sel := opt.get_selected_id()
		if ShopWallet.buy_shah(sel):
			opt.set_item_text(opt.get_item_index(sel), _shah_item_text(sel))
			cfg.set("shah", sel)
			cfg.save_config()
		refresh.call())

## One row per piece: its gun, bought with points (the pawn's pistol is free).
static func _gun_rows(content: VBoxContainer, font: Font, cfg: Node) -> void:
	var box := VBoxContainer.new()
	box.name = "GunsBox"
	box.add_theme_constant_override("separation", 10)
	content.add_child(box)
	var head := Label.new()
	head.text = "تفنگ هر مهره (با امتیاز)"
	head.add_theme_font_size_override("font_size", 26)
	head.add_theme_color_override("font_color", GOLD)
	if font != null:
		head.add_theme_font_override("font", font)
	box.add_child(head)
	for t in [ChessEnums.PieceType.PAWN, ChessEnums.PieceType.KNIGHT, ChessEnums.PieceType.BISHOP,
			ChessEnums.PieceType.ROOK, ChessEnums.PieceType.QUEEN, ChessEnums.PieceType.KING]:
		box.add_child(_gun_row(font, int(t)))

## Rarity colour of a piece's gun (mockup style: common, rare, epic, legendary).
static func _rarity_color(t: int) -> Color:
	if t == ChessEnums.PieceType.KING:
		return Color(0.98, 0.80, 0.30)
	if t == ChessEnums.PieceType.ROOK or t == ChessEnums.PieceType.QUEEN:
		return Color(0.72, 0.42, 1.00)
	if t == ChessEnums.PieceType.KNIGHT or t == ChessEnums.PieceType.BISHOP:
		return Color(0.38, 0.66, 1.00)
	return Color(0.78, 0.78, 0.78)

static func _card_box(border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.08, 0.11, 0.90)
	sb.set_border_width_all(2)
	sb.border_color = border
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	return sb

static func _gold_button_box(fill: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_border_width_all(2)
	sb.border_color = Color(0.98, 0.80, 0.30)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	return sb

## One gun as a card: name in its rarity colour, and a gold buy button.
static func _gun_row(font: Font, t: int) -> PanelContainer:
	var rarity := _rarity_color(t)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_box(rarity))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	var l := Label.new()
	l.text = "%s\n%s" % [FpsWeaponDefs.piece_name(t), String(FpsWeaponDefs.get_def(t)["name"])]
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", rarity)
	if font != null:
		l.add_theme_font_override("font", font)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var buy := Button.new()
	buy.add_theme_font_size_override("font_size", 22)
	buy.add_theme_color_override("font_color", Color(0.10, 0.06, 0.02))
	buy.add_theme_color_override("font_disabled_color", Color(0.55, 0.50, 0.40))
	buy.add_theme_stylebox_override("normal", _gold_button_box(Color(0.85, 0.64, 0.22)))
	buy.add_theme_stylebox_override("hover", _gold_button_box(Color(0.98, 0.80, 0.30)))
	buy.add_theme_stylebox_override("pressed", _gold_button_box(Color(0.62, 0.45, 0.14)))
	buy.add_theme_stylebox_override("disabled", _gold_button_box(Color(0.22, 0.20, 0.16)))
	if font != null:
		buy.add_theme_font_override("font", font)
	row.add_child(buy)
	var refresh := func() -> void:
		if ShopWallet.is_gun_owned(t):
			buy.text = "رایگان" if int(ShopWallet.GUN_PRICES[t]) == 0 else "خریده شد"
			buy.disabled = true
		else:
			buy.text = "خرید (%s امتیاز)" % FaText.digits(int(ShopWallet.GUN_PRICES[t]))
			buy.disabled = false
	refresh.call()
	buy.pressed.connect(func() -> void:
		ShopWallet.buy_gun(t)
		refresh.call())
	return card

## Shah name in the picker, with its price while it is still locked.
static func _shah_item_text(i: int) -> String:
	var t := QajarShahs.label(i)
	if not ShopWallet.is_shah_unlocked(i):
		t += "  (قفل: %d امتیاز)" % ShopWallet.SHAH_PRICES[i]
	return t

static func _map_row(content: VBoxContainer, font: Font, cfg: Node) -> void:
	var row := HBoxContainer.new()
	row.name = "MapRow"
	row.add_theme_constant_override("separation", 20)
	content.add_child(row)
	var l := Label.new()
	l.text = "نقشهٔ دوئل"
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", CREAM)
	if font != null:
		l.add_theme_font_override("font", font)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var opt := OptionButton.new()
	opt.add_item("روی صفحهٔ شطرنج", 0)
	opt.add_item("باغ", 1)
	opt.add_item("تالار آینه", 2)
	opt.add_item("بازار", 3)
	opt.add_item("حیاط کاخ", 4)
	opt.add_item("تصادفی", 5)
	opt.select(clampi(int(cfg.get("duel_map")), 0, 5))
	opt.add_theme_font_size_override("font_size", 26)
	if font != null:
		opt.add_theme_font_override("font", font)
	opt.item_selected.connect(func(idx: int) -> void:
		cfg.set("duel_map", idx)
		cfg.save_config())
	row.add_child(opt)

static func _slider_row(content: VBoxContainer, font: Font, cfg: Node, label: String,
		prop: String, lo: int, hi: int, step: int, fmt: String) -> void:
	var row := HBoxContainer.new()
	row.name = "%sRow" % _pascal(prop)
	row.add_theme_constant_override("separation", 20)
	content.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(300, 0)
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", CREAM)
	if font != null:
		l.add_theme_font_override("font", font)
	row.add_child(l)
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = step
	sl.value = int(cfg.get(prop))
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sl)
	var v := Label.new()
	v.text = fmt % int(sl.value)
	v.custom_minimum_size = Vector2(80, 0)
	v.add_theme_font_size_override("font_size", 26)
	v.add_theme_color_override("font_color", GOLD)
	row.add_child(v)
	sl.value_changed.connect(func(val: float) -> void:
		v.text = fmt % int(val)
		cfg.set(prop, int(val))
		cfg.save_config())
