## qajar_shop_page.gd
## Main menu "فروشگاه" page, laid out like the marketplace mockup:
## category tabs and search/sort on top, a rarity legend on the left, a grid of gun cards
## in the middle, and a detail panel (stat bars + buy button) on the right.
## Only guns exist yet, so the other tabs are shown but marked "به‌زودی".
## Buying uses ShopWallet, the same wallet the duel settings use.
## Built in code. main_menu.gd loads it with preload and calls setup().
extends VBoxContainer

const FONT_PATH := "res://assets/fonts/NotoNastaliqUrdu.ttf"
const CREAM := Color(0.96, 0.91, 0.78)
const GOLD := Color(0.98, 0.80, 0.30)
const DIM := Color(0.55, 0.50, 0.40)
const TAB_NAMES := ["همه آیتم‌ها", "تفنگ‌ها", "اسکین‌ها", "صفحه‌ها", "افکت‌ها"]
const PIECES := [ChessEnums.PieceType.PAWN, ChessEnums.PieceType.KNIGHT, ChessEnums.PieceType.BISHOP,
		ChessEnums.PieceType.ROOK, ChessEnums.PieceType.QUEEN, ChessEnums.PieceType.KING]

var _font: Font = null
var _points: Label = null
var _tab_buttons: Array = []
var _tab := 1            # 0 = all, 1 = guns (the only category that has items yet)
var _search: LineEdit = null
var _sort: OptionButton = null
var _grid: GridContainer = null
var _detail: VBoxContainer = null
var _cards: Dictionary = {}   # piece type -> refresh Callable
var _selected: int = ChessEnums.PieceType.PAWN

func setup(on_back: Callable) -> void:
	name = "ShopPage"
	# Fill the menu panel it is placed in, so the content scrolls and the back button stays on screen.
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_font = load(FONT_PATH) as Font if ResourceLoader.exists(FONT_PATH) else null

	# Header: title, points
	var head_bar := PanelContainer.new()
	head_bar.add_theme_stylebox_override("panel", _box(Color(0.04, 0.08, 0.11, 0.90), GOLD, 14, 14.0))
	add_child(head_bar)
	var head := HBoxContainer.new()
	head_bar.add_child(head)
	head.add_child(_label("فروشگاه", 40, GOLD))
	_points = _label("", 24, CREAM)
	_points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_child(_points)

	# Category tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	add_child(tabs)
	for i in range(TAB_NAMES.size()):
		var b := _tab_button(i)
		tabs.add_child(b)
		_tab_buttons.append(b)

	# Search and sort
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 8)
	add_child(filters)
	_search = LineEdit.new()
	_search.placeholder_text = "جستجو در بازار..."
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.add_theme_font_size_override("font_size", 20)
	if _font != null:
		_search.add_theme_font_override("font", _font)
	_search.text_changed.connect(func(_t: String) -> void: _rebuild_grid())
	filters.add_child(_search)
	_sort = OptionButton.new()
	_sort.add_theme_font_size_override("font_size", 20)
	if _font != null:
		_sort.add_theme_font_override("font", _font)
	_sort.add_item("پیش‌فرض", 0)
	_sort.add_item("ارزان‌ترین", 1)
	_sort.add_item("گران‌ترین", 2)
	_sort.add_item("کمیاب‌ترین", 3)
	_sort.select(0)
	_sort.item_selected.connect(func(_i: int) -> void: _rebuild_grid())
	filters.add_child(_sort)

	# Body: legend (left), cards (middle), detail (right)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	add_child(body)

	var legend := PanelContainer.new()
	legend.custom_minimum_size = Vector2(170, 0)
	legend.add_theme_stylebox_override("panel", _box(Color(0.04, 0.08, 0.11, 0.92), Color(0.80, 0.63, 0.24, 0.6), 12, 12.0))
	body.add_child(legend)
	var lcol := VBoxContainer.new()
	lcol.add_theme_constant_override("separation", 10)
	legend.add_child(lcol)
	lcol.add_child(_label("کمیابی", 24, GOLD))
	for pair in [["معمولی", Color(0.78, 0.78, 0.78)], ["نادر", Color(0.38, 0.66, 1.00)],
			["حماسی", Color(0.72, 0.42, 1.00)], ["افسانه‌ای", Color(0.98, 0.80, 0.30)]]:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		lcol.add_child(r)
		var dot := ColorRect.new()
		dot.color = pair[1]
		dot.custom_minimum_size = Vector2(14, 14)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(dot)
		r.add_child(_label(String(pair[0]), 18, CREAM))

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)

	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(250, 0)
	side.add_theme_stylebox_override("panel", _box(Color(0.04, 0.08, 0.11, 0.92), GOLD, 14, 16.0))
	# The detail panel scrolls on its own, so it does not push the back button off the screen.
	var side_scroll := ScrollContainer.new()
	side_scroll.custom_minimum_size = Vector2(250, 0)
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.add_child(side)
	body.add_child(side_scroll)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 10)
	side.add_child(_detail)

	# Back button
	var back := Button.new()
	back.text = "بازگشت"
	back.custom_minimum_size = Vector2(240, 52)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.add_theme_font_size_override("font_size", 28)
	back.add_theme_color_override("font_color", CREAM)
	back.add_theme_color_override("font_hover_color", GOLD)
	back.add_theme_stylebox_override("normal", _box(Color(0.04, 0.08, 0.11, 0.86), Color(0.80, 0.63, 0.24, 0.85), 14, 22.0))
	back.add_theme_stylebox_override("hover", _box(Color(0.08, 0.14, 0.18, 0.92), GOLD, 14, 22.0))
	back.add_theme_stylebox_override("pressed", _box(Color(0.02, 0.04, 0.06, 0.95), Color(0.62, 0.45, 0.12), 14, 22.0))
	back.add_theme_stylebox_override("focus", _box(Color(0.04, 0.08, 0.11, 0.86), GOLD, 14, 22.0))
	if _font != null:
		back.add_theme_font_override("font", _font)
	back.pressed.connect(on_back)
	add_child(back)

	visibility_changed.connect(_refresh_all)
	_update_tabs()
	_rebuild_grid()

## A category tab. Tabs without items yet are shown but disabled.
func _tab_button(i: int) -> Button:
	var b := Button.new()
	b.text = TAB_NAMES[i]
	b.add_theme_font_size_override("font_size", 19)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _font != null:
		b.add_theme_font_override("font", _font)
	var has_items := i <= 1
	if not has_items:
		b.disabled = true
		b.tooltip_text = "به‌زودی"
	b.pressed.connect(func() -> void:
		_tab = i
		_update_tabs()
		_rebuild_grid())
	return b

func _update_tabs() -> void:
	for i in range(_tab_buttons.size()):
		var b := _tab_buttons[i] as Button
		var active := i == _tab
		b.add_theme_stylebox_override("normal", _box(Color(0.85, 0.64, 0.22) if active else Color(0.04, 0.08, 0.11, 0.86),
				GOLD if active else Color(0.80, 0.63, 0.24, 0.6), 10, 8.0))
		b.add_theme_stylebox_override("hover", _box(GOLD, GOLD, 10, 8.0))
		b.add_theme_stylebox_override("disabled", _box(Color(0.04, 0.06, 0.08, 0.7), Color(0.30, 0.26, 0.18, 0.5), 10, 8.0))
		b.add_theme_color_override("font_color", Color(0.10, 0.06, 0.02) if active else CREAM)
		b.add_theme_color_override("font_disabled_color", DIM)

## Guns that match the search text, in the chosen sort order.
func _filtered() -> Array:
	var q := _search.text.strip_edges().to_lower()
	var out: Array = []
	for t in PIECES:
		var gun_name := String(FpsWeaponDefs.get_def(int(t))["name"]).to_lower()
		var piece := FpsWeaponDefs.piece_name(int(t)).to_lower()
		if q != "" and not (q in gun_name or q in piece):
			continue
		out.append(int(t))
	match _sort.get_selected_id():
		1:
			out.sort_custom(func(a, b) -> bool: return ShopWallet.GUN_PRICES[a] < ShopWallet.GUN_PRICES[b])
		2:
			out.sort_custom(func(a, b) -> bool: return ShopWallet.GUN_PRICES[a] > ShopWallet.GUN_PRICES[b])
		3:
			out.sort_custom(func(a, b) -> bool: return _rarity_rank(a) > _rarity_rank(b))
	return out

func _rebuild_grid() -> void:
	for c in _grid.get_children():
		c.queue_free()
	_cards.clear()
	if _tab == 0 or _tab == 1:
		var items := _filtered()
		for t in items:
			_grid.add_child(_card(t))
		if items.is_empty():
			_grid.add_child(_label("موردی پیدا نشد", 22, CREAM))
		elif not items.has(_selected):
			_selected = items[0]
	else:
		_grid.add_child(_label("به‌زودی", 22, CREAM))
	_refresh_all()

## One gun as a card: piece, gun name in its rarity colour, price and buy button.
## Clicking the card (outside the button) selects it for the detail panel.
func _card(t: int) -> PanelContainer:
	var rarity := _rarity_color(t)
	var def: Dictionary = FpsWeaponDefs.get_def(t)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(200, 0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tint := Color(rarity.r * 0.22 + 0.03, rarity.g * 0.22 + 0.04, rarity.b * 0.22 + 0.05, 0.94)
	card.add_theme_stylebox_override("panel", _box(tint, rarity, 12, 12.0))
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_select(t))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	card.add_child(col)

	col.add_child(_label(FpsWeaponDefs.piece_name(t), 18, CREAM))
	col.add_child(_label(String(def["name"]), 22, rarity))
	col.add_child(_label(_rarity_name(t), 16, rarity))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	var price := _label("", 19, GOLD)
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(price)
	var buy := Button.new()
	buy.custom_minimum_size = Vector2(100, 40)
	buy.add_theme_font_size_override("font_size", 19)
	buy.add_theme_color_override("font_color", Color(0.10, 0.06, 0.02))
	buy.add_theme_color_override("font_disabled_color", DIM)
	buy.add_theme_stylebox_override("normal", _box(Color(0.85, 0.64, 0.22), GOLD, 10, 8.0))
	buy.add_theme_stylebox_override("hover", _box(GOLD, GOLD, 10, 8.0))
	buy.add_theme_stylebox_override("pressed", _box(Color(0.62, 0.45, 0.14), GOLD, 10, 8.0))
	buy.add_theme_stylebox_override("disabled", _box(Color(0.22, 0.20, 0.16), Color(0.40, 0.36, 0.26), 10, 8.0))
	if _font != null:
		buy.add_theme_font_override("font", _font)
	buy.pressed.connect(func() -> void:
		ShopWallet.buy_gun(t)
		_refresh_all())
	row.add_child(buy)

	_cards[t] = func() -> void:
		var cost := int(ShopWallet.GUN_PRICES[t])
		price.text = "رایگان" if cost == 0 else "%s امتیاز" % FaText.digits(cost)
		var owned := ShopWallet.is_gun_owned(t)
		buy.text = "خریده شد" if owned else "خرید"
		buy.disabled = owned
	return card

func _select(t: int) -> void:
	_selected = t
	_refresh_detail()

## Detail panel: name, rarity, four stat bars (scaled to the strongest gun), and the buy button.
func _refresh_detail() -> void:
	for c in _detail.get_children():
		c.queue_free()
	var t := _selected
	var def: Dictionary = FpsWeaponDefs.get_def(t)
	var rarity := _rarity_color(t)

	_detail.add_child(_label(String(def["name"]), 28, rarity))
	_detail.add_child(_label("%s  ·  %s" % [FpsWeaponDefs.piece_name(t), _rarity_name(t)], 17, CREAM))

	var labels := ["آسیب", "سرعت شلیک", "خشاب", "برد"]
	var values := _stats(def)
	var maxes := _max_stats()
	for i in range(labels.size()):
		var line := HBoxContainer.new()
		_detail.add_child(line)
		var name_lbl := _label(labels[i], 17, CREAM)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_lbl)
		line.add_child(_label(FaText.digits(int(round(values[i]))), 17, GOLD))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = 100.0 * values[i] / maxes[i] if maxes[i] > 0.0 else 0.0
		bar.custom_minimum_size = Vector2(0, 12)
		bar.add_theme_stylebox_override("background", _box(Color(0.10, 0.10, 0.10, 0.85), Color(0, 0, 0, 0), 4, 0.0))
		bar.add_theme_stylebox_override("fill", _box(GOLD, Color(0, 0, 0, 0), 4, 0.0))
		_detail.add_child(bar)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(spacer)

	var owned := ShopWallet.is_gun_owned(t)
	var cost := int(ShopWallet.GUN_PRICES[t])
	_detail.add_child(_label(("قیمت: %s امتیاز" % FaText.digits(cost)) if cost > 0 else "رایگان", 20, GOLD))
	var buy := Button.new()
	buy.text = "خریده شد" if owned else "خرید فوری"
	buy.disabled = owned
	buy.custom_minimum_size = Vector2(0, 52)
	buy.add_theme_font_size_override("font_size", 24)
	buy.add_theme_color_override("font_color", Color(0.10, 0.06, 0.02))
	buy.add_theme_color_override("font_disabled_color", DIM)
	buy.add_theme_stylebox_override("normal", _box(Color(0.85, 0.64, 0.22), GOLD, 10, 12.0))
	buy.add_theme_stylebox_override("hover", _box(GOLD, GOLD, 10, 12.0))
	buy.add_theme_stylebox_override("disabled", _box(Color(0.22, 0.20, 0.16), Color(0.40, 0.36, 0.26), 10, 12.0))
	if _font != null:
		buy.add_theme_font_override("font", _font)
	buy.pressed.connect(func() -> void:
		ShopWallet.buy_gun(t)
		_refresh_all())
	_detail.add_child(buy)

## Raw stats of a gun: damage, shots per second, magazine, effective range.
func _stats(def: Dictionary) -> Array:
	var interval := maxf(float(def["interval"]), 0.01)
	return [float(def["damage"]), 1.0 / interval, float(def["mag"]), float(def["range_eff"])]

## The strongest value of each stat across all guns, so bars are comparable.
func _max_stats() -> Array:
	var m := [0.0, 0.0, 0.0, 0.0]
	for t in PIECES:
		var s := _stats(FpsWeaponDefs.get_def(int(t)))
		for i in range(4):
			m[i] = maxf(m[i], float(s[i]))
	return m

func _refresh_all() -> void:
	if _points != null:
		_points.text = "امتیاز شما: %s" % FaText.digits(ShopWallet.points())
	for k in _cards:
		(_cards[k] as Callable).call()
	_refresh_detail()

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if _font != null:
		l.add_theme_font_override("font", _font)
	return l

func _box(fill: Color, border: Color, radius: int, pad: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_border_width_all(2)
	sb.border_color = border
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.6
	sb.content_margin_bottom = pad * 0.6
	return sb

## Rarity by piece: common, rare, epic, legendary.
func _rarity_rank(t: int) -> int:
	if t == ChessEnums.PieceType.KING:
		return 3
	if t == ChessEnums.PieceType.ROOK or t == ChessEnums.PieceType.QUEEN:
		return 2
	if t == ChessEnums.PieceType.KNIGHT or t == ChessEnums.PieceType.BISHOP:
		return 1
	return 0

func _rarity_color(t: int) -> Color:
	match _rarity_rank(t):
		3:
			return Color(0.98, 0.80, 0.30)
		2:
			return Color(0.72, 0.42, 1.00)
		1:
			return Color(0.38, 0.66, 1.00)
	return Color(0.78, 0.78, 0.78)

func _rarity_name(t: int) -> String:
	match _rarity_rank(t):
		3:
			return "افسانه‌ای"
		2:
			return "حماسی"
		1:
			return "نادر"
	return "معمولی"
