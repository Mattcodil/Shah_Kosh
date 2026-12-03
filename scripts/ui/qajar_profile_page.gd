## qajar_profile_page.gd
## Main menu "پروفایل" page. With no profile: a registration form (name + shah look).
## With a profile: the avatar, name, rating and record of that player.
## Built in code. main_menu.gd loads it with preload and calls setup().
extends VBoxContainer

const PROFILE := preload("res://scripts/systems/player_profile.gd")
const FONT_PATH := "res://assets/fonts/NotoNastaliqUrdu.ttf"
const AVATAR_PATH := "res://assets/textures/ui/duke.png"
const CREAM := Color(0.96, 0.91, 0.78)
const GOLD := Color(0.98, 0.80, 0.30)
const RED := Color(1.0, 0.45, 0.50)
const MAX_NAME := 15
const RESERVED := ["ai", "computer", "bot", "duke's ai", "dukes ai", "duke ai", "رایانه", "simple ai"]

var _font: Font = null
var _form: VBoxContainer = null
var _view: VBoxContainer = null
var _name_edit: LineEdit = null
var _shah_opt: OptionButton = null
var _status: Label = null
var _v_name: Label = null
var _v_stats: Label = null
var _v_shah: Label = null
var _v_shah_opt: OptionButton = null
var _avatar: TextureRect = null

func setup(on_back: Callable) -> void:
	name = "ProfilePage"
	visible = false
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 16)
	_font = load(FONT_PATH) as Font if ResourceLoader.exists(FONT_PATH) else null

	add_child(_label("پروفایل", 44, GOLD))
	# Content scrolls; the back button below always stays on screen.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	scroll.add_child(body)

	# ── Registration form (no profile yet) ──
	_form = VBoxContainer.new()
	_form.add_theme_constant_override("separation", 14)
	body.add_child(_form)
	_form.add_child(_label("ثبت‌نام بازیکن", 30, GOLD))
	_form.add_child(_label("نام شما (۱ تا ۱۵ حرف)", 22, CREAM))
	_name_edit = LineEdit.new()
	_name_edit.max_length = MAX_NAME
	_name_edit.placeholder_text = "نام شما"
	_name_edit.custom_minimum_size = Vector2(0, 52)
	_name_edit.add_theme_font_size_override("font_size", 24)
	if _font != null:
		_name_edit.add_theme_font_override("font", _font)
	QajarMenuTheme.style_field(_name_edit)
	_form.add_child(_name_edit)
	_form.add_child(_label("شاه شما در بازی", 22, CREAM))
	_shah_opt = OptionButton.new()
	_shah_opt.add_theme_font_size_override("font_size", 22)
	if _font != null:
		_shah_opt.add_theme_font_override("font", _font)
	QajarMenuTheme.style_field(_shah_opt)
	_form.add_child(_shah_opt)
	_status = _label("", 22, RED)
	_form.add_child(_status)
	_form.add_child(_button("ساخت پروفایل", _on_create_pressed))

	# ── Profile card (has a profile) ──
	_view = VBoxContainer.new()
	_view.add_theme_constant_override("separation", 14)
	body.add_child(_view)
	var avatar := TextureRect.new()
	avatar.custom_minimum_size = Vector2(160, 160)
	avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(AVATAR_PATH):
		avatar.texture = load(AVATAR_PATH) as Texture2D
	# Avatar in a round gold frame.
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _ring_box())
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_view.add_child(frame)
	frame.add_child(avatar)
	_avatar = avatar
	_v_name = _label("", 36, GOLD)
	_view.add_child(_v_name)
	_v_stats = _label("", 24, CREAM)
	_view.add_child(_v_stats)
	_v_shah = _label("", 22, CREAM)
	_view.add_child(_v_shah)
	_v_shah_opt = OptionButton.new()
	_v_shah_opt.add_theme_font_size_override("font_size", 22)
	if _font != null:
		_v_shah_opt.add_theme_font_override("font", _font)
	_v_shah_opt.item_selected.connect(_on_profile_shah_selected)
	QajarMenuTheme.style_field(_v_shah_opt)
	_view.add_child(_v_shah_opt)
	_view.add_child(_label("شاه‌های قفل با خرید در بخش تنظیمات دوئل باز می‌شوند", 18, CREAM))
	_view.add_child(_button("پروفایل جدید", _on_new_pressed))

	add_child(_button("بازگشت", on_back))
	visibility_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	if _form == null:
		return
	var has: bool = PROFILE.has_profile()
	_form.visible = not has
	_view.visible = has
	if not has:
		_fill_shah_options()
		_status.text = ""
		return
	var n: String = PROFILE.current_name()
	_v_name.text = n
	_avatar.texture = PROFILE.avatar_for(PROFILE.current_shah())
	var p := _player_record(n)
	_v_stats.text = "امتیاز ELO: %s\nبرد %s  ·  باخت %s  ·  مساوی %s\nبازی‌ها: %s" % [
		FaText.digits(int(p.get("elo", 1000))), FaText.digits(int(p.get("wins", 0))),
		FaText.digits(int(p.get("losses", 0))), FaText.digits(int(p.get("draws", 0))),
		FaText.digits(int(p.get("games_played", 0)))]
	_v_shah.text = "شاه شما: %s" % QajarShahs.label(PROFILE.current_shah())
	_fill_shah_list(_v_shah_opt, PROFILE.current_shah())

## Every shah is listed. Locked ones are shown but disabled, so only owned shahs can be picked.
func _fill_shah_options() -> void:
	_fill_shah_list(_shah_opt, 0)

func _fill_shah_list(opt: OptionButton, selected: int) -> void:
	opt.clear()
	for i in range(QajarShahs.COUNT):
		var unlocked := ShopWallet.is_shah_unlocked(i)
		opt.add_item(QajarShahs.label(i) + ("" if unlocked else "  (قفل)"), i)
		opt.set_item_disabled(i, not unlocked)
	var idx := opt.get_item_index(selected)
	opt.select(idx if idx >= 0 else 0)

## Changing the shah of an existing profile (unlocked shahs only).
func _on_profile_shah_selected(index: int) -> void:
	var id := _v_shah_opt.get_item_id(index)
	if not ShopWallet.is_shah_unlocked(id):
		_fill_shah_list(_v_shah_opt, PROFILE.current_shah())
		return
	PROFILE.set_profile(PROFILE.current_name(), id)
	_refresh()

func _on_create_pressed() -> void:
	var n := _name_edit.text.strip_edges()
	var err := _name_error(n)
	if err != "":
		_status.text = err
		return
	var save := get_node_or_null("/root/SaveManager")
	if save != null and not bool(save.call("player_exists", n)):
		save.call("create_player", n)
	var sel := _shah_opt.get_selected_id()
	if not ShopWallet.is_shah_unlocked(sel):
		sel = 0
	PROFILE.set_profile(n, sel)
	_name_edit.text = ""
	_refresh()

func _on_new_pressed() -> void:
	PROFILE.clear()
	_refresh()

func _name_error(n: String) -> String:
	if n.is_empty():
		return "نام را وارد کنید"
	var k := n.to_lower()
	for r in RESERVED:
		if k == r:
			return "نام «%s» برای بازیکن انسانی مجاز نیست" % n
	return ""

## The saved record of a player (empty if the player is not in SaveManager).
func _player_record(n: String) -> Dictionary:
	var save := get_node_or_null("/root/SaveManager")
	if save == null or not bool(save.call("player_exists", n)):
		return {}
	var p: Variant = save.call("get_player", n)
	return p if p is Dictionary else {}

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if _font != null:
		l.add_theme_font_override("font", _font)
	return l

func _button(text: String, handler: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(260, 56)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	QajarMenuTheme.style_button(btn)
	if _font != null:
		btn.add_theme_font_override("font", _font)
	btn.pressed.connect(handler)
	return btn

## Round frame around the avatar: glass with a gold ring.
func _ring_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.08, 0.11, 0.92)
	sb.border_color = GOLD
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(96)
	sb.set_content_margin_all(12.0)
	return sb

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
