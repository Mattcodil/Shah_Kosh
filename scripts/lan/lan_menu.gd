## lan_menu.gd
## Builds the LAN panel of the main menu in code: host a game (you play White) or
## join a friend's game by IP (you play Black). Works over a LAN cable between two
## computers, or with both connected to the same modem / router (Wi-Fi or cable).

class_name LanMenu
extends RefCounted

const FONT_PATH := "res://assets/fonts/NotoNastaliqUrdu.ttf"
const FONT_REG := "res://assets/fonts/NotoNastaliqUrdu.ttf"
const PREFS := "user://lan_prefs.cfg"

var panel: VBoxContainer = null
var _box: VBoxContainer = null     # scrollable body (everything except title and back button)
var _tree: SceneTree = null
var _on_back: Callable
var _on_start: Callable            # (white_name, black_name, my_color)
var _session: LanSession = null

var _name_input: LineEdit
var _ip_input: LineEdit
var _host_btn: Button
var _color_opt: OptionButton
var _start_btn: Button
var _join_btn: Button
var _status: Label
var _bold: Font
var _reg: Font

func setup(menu: Control, host_parent: Control, on_back: Callable, on_start: Callable) -> VBoxContainer:
	_tree = menu.get_tree()
	_on_back = on_back
	_on_start = on_start
	_bold = load(FONT_PATH) as Font if ResourceLoader.exists(FONT_PATH) else null
	_reg = load(FONT_REG) as Font if ResourceLoader.exists(FONT_REG) else null
	panel = VBoxContainer.new()
	panel.name = "LanVBox"
	panel.visible = false
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 14)
	host_parent.add_child(panel)

	_box = panel
	_add_label("بازی شبکه‌ای محلی", 34, true, Color(0.98, 0.80, 0.30))
	var hint := _add_label("دو رایانه را با کابل شبکه به هم وصل کنید، یا هر دو را به یک مودم یا روتر وصل کنید.", 22, false, Color(0.95, 0.90, 0.75))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(0, 50)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 14)
	scroll.add_child(_box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_box.add_child(row)
	var nl := Label.new()
	nl.text = "نام شما"
	nl.custom_minimum_size = Vector2(330, 0)
	_style(nl, 28, false, Color(0.95, 0.9, 0.75))
	row.add_child(nl)
	_name_input = LineEdit.new()
	_name_input.text = _load_pref("name", "بازیکن")
	_name_input.max_length = 15
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.custom_minimum_size = Vector2(0, 46)
	_style(_name_input, 26, false, Color(1, 1, 1))
	row.add_child(_name_input)

	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 16)
	_box.add_child(crow)
	var cl := Label.new()
	cl.text = "رنگ (میزبان)"
	cl.custom_minimum_size = Vector2(330, 0)
	_style(cl, 28, false, Color(0.95, 0.9, 0.75))
	crow.add_child(cl)
	_color_opt = OptionButton.new()
	_color_opt.add_item("سفید", 0)
	_color_opt.add_item("سیاه", 1)
	_color_opt.add_item("تصادفی", 2)
	_color_opt.select(int(_load_pref("color", "0")))
	_style(_color_opt, 26, false, Color(1, 1, 1))
	crow.add_child(_color_opt)

	_status = _add_label("", 24, false, Color(0.85, 0.95, 0.9))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.visible = false

	_host_btn = _add_button("ساخت بازی  (میزبان)", _on_host_pressed)

	var jrow := HBoxContainer.new()
	jrow.add_theme_constant_override("separation", 16)
	_box.add_child(jrow)
	_ip_input = LineEdit.new()
	_ip_input.placeholder_text = "آدرس میزبان، مثلاً ۱۹۲٫۱۶۸٫۱٫۵"
	_ip_input.text = _load_pref("ip", "")
	_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_input.custom_minimum_size = Vector2(0, 46)
	_style(_ip_input, 24, false, Color(1, 1, 1))
	jrow.add_child(_ip_input)
	_join_btn = _add_button("اتصال به میزبان", _on_join_pressed)

	_start_btn = _add_button("شروع بازی", _on_start_pressed)
	_start_btn.visible = false
	var pad := Control.new()          # breathing room so the last button is never cut off
	pad.custom_minimum_size = Vector2(0, 20)
	_box.add_child(pad)
	scroll.follow_focus = true
	_box = panel     # back button stays pinned below the scroll area
	_add_button("بازگشت", _on_back_pressed)
	QajarMenuTheme.style_field(_name_input)
	QajarMenuTheme.style_field(_ip_input)
	QajarMenuTheme.style_field(_color_opt)
	_color_opt.custom_minimum_size = Vector2(0, 56)
	_color_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel

# ── Small UI helpers ──────────────────────────────────────────────────────
func _style(c: Control, size: int, bold: bool, col: Color) -> void:
	var f := _bold if bold else _reg
	if f != null:
		c.add_theme_font_override("font", f)
	c.add_theme_font_size_override("font_size", size)
	c.add_theme_color_override("font_color", col)

func _add_label(text: String, size: int, bold: bool, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style(l, size, bold, col)
	_box.add_child(l)
	return l

func _add_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 78)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	QajarMenuTheme.style_button(b)
	_style(b, 26, true, Color(0.97, 0.93, 0.8))
	b.pressed.connect(cb)
	_box.add_child(b)
	return b

func _set_status(msg: String, error: bool = false) -> void:
	_status.text = msg
	_status.visible = msg != ""
	_status.add_theme_color_override("font_color",
			Color(1.0, 0.45, 0.4) if error else Color(0.85, 0.95, 0.9))

func _load_pref(key: String, def: String) -> String:
	var cf := ConfigFile.new()
	if cf.load(PREFS) == OK:
		return str(cf.get_value("lan", key, def))
	return def

func _save_prefs() -> void:
	var cf := ConfigFile.new()
	cf.load(PREFS)
	cf.set_value("lan", "name", _name_input.text)
	cf.set_value("lan", "ip", _ip_input.text)
	cf.set_value("lan", "color", str(_color_opt.get_selected_id()))
	cf.save(PREFS)

# ── Session handling ──────────────────────────────────────────────────────
func _fresh_session() -> LanSession:
	var old := _tree.root.get_node_or_null("LanSession")
	if old != null:
		old.free()
	var s := LanSession.new()
	_tree.root.add_child(s)
	s.peer_joined.connect(_on_peer_joined)
	s.connected_to_host.connect(_on_connected_to_host)
	s.connection_failed.connect(_on_failed)
	s.peer_left.connect(_on_peer_left)
	s.game_started.connect(_on_game_started)
	return s

func _player_name() -> String:
	var n := _name_input.text.strip_edges()
	return n if n != "" else "بازیکن"

func _on_host_pressed() -> void:
	_save_prefs()
	_session = _fresh_session()
	var err := _session.host_game(_player_name())
	if err != OK:
		_set_status("ساخت بازی ناموفق بود (پورت %s اشغال است؟)" % FaText.digits(LanSession.DEFAULT_PORT), true)
		return
	var ips := LanSession.local_ips()
	var ip_text := "، ".join(ips) if not ips.is_empty() else "نامشخص (کابل یا وای‌فای وصل است؟)"
	_set_status("آدرس شما: %s\nپورت: %s\nاین آدرس را به دوستتان بدهید و منتظر اتصال بمانید…" % [FaText.digits(ip_text), FaText.digits(LanSession.DEFAULT_PORT)])
	_host_btn.disabled = true
	_join_btn.disabled = true
	_start_btn.visible = true
	_start_btn.disabled = true

func _on_join_pressed() -> void:
	var ip := _ip_input.text.strip_edges()
	if ip == "":
		_set_status("آدرس IP میزبان را وارد کنید.", true)
		return
	_save_prefs()
	_session = _fresh_session()
	var err := _session.join_game(ip, _player_name())
	if err != OK:
		_set_status("آدرس نامعتبر است.", true)
		return
	_set_status("در حال اتصال به %s …" % ip)
	_host_btn.disabled = true
	_join_btn.disabled = true

func _on_peer_joined(peer_name: String) -> void:
	_set_status("«%s» متصل شد. هر وقت آماده بودید «شروع بازی» را بزنید." % peer_name)
	_start_btn.disabled = false

func _on_connected_to_host() -> void:
	_set_status("متصل شد! منتظر شروع بازی توسط میزبان…")

func _on_failed(reason: String) -> void:
	_set_status(reason, true)
	reset_ui()

func _on_peer_left() -> void:
	_set_status("ارتباط قطع شد.", true)
	reset_ui()

func _on_start_pressed() -> void:
	if _session != null:
		var sel := _color_opt.get_selected_id()
		_save_prefs()
		_session.start_game(-1 if sel == 2 else sel)

func _on_game_started(white: String, black: String, my_color: int) -> void:
	_on_start.call(white, black, my_color)

func _on_back_pressed() -> void:
	close_session()
	reset_ui()
	_on_back.call()

func reset_ui() -> void:
	if _host_btn == null:
		return
	_host_btn.disabled = false
	_join_btn.disabled = false
	_start_btn.visible = false

func close_session() -> void:
	var s := _tree.root.get_node_or_null("LanSession")
	if s != null:
		s.free()
	_session = null
	_set_status("")
