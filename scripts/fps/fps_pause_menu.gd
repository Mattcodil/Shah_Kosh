## fps_pause_menu.gd
## Pause overlay for a one-on-one duel (hot-seat or vs AI). It keeps running while
## the tree is paused (process_mode ALWAYS), so it still hears P / Pause / Esc and its
## buttons still work. The arena decides when a pause is allowed and what
## "exit" means. Settings: the sound sliders and the duel section of the main
## settings page (built by DuelSettingsUI, the same code the main menu uses).
extends CanvasLayer

signal pause_requested
signal resume_requested
signal exit_requested

const FONT_PATH := "res://assets/fonts/NotoNastaliqUrdu.ttf"
const CREAM := Color(0.96, 0.91, 0.78)
const GOLD := Color(0.98, 0.80, 0.30)

var _panel: Control = null
var _main_box: VBoxContainer = null
var _settings_box: VBoxContainer = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	var font: Font = load(FONT_PATH) as Font if ResourceLoader.exists(FONT_PATH) else null

	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false
	if font != null:
		_panel.add_theme_font_override("font", font)
	add_child(_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(center)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_box())
	center.add_child(card)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	card.add_child(stack)

	# ── Main pause page ──
	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 14)
	stack.add_child(_main_box)
	_main_box.add_child(_label("مکث", 44, GOLD))
	_main_box.add_child(_label("برای ادامه P را بزنید", 24, CREAM))
	_main_box.add_child(_button("ادامه", _on_resume_pressed))
	_main_box.add_child(_button("تنظیمات", _show_settings))
	_main_box.add_child(_button("خروج از دوئل", _on_exit_pressed))

	# ── Settings page ──
	_settings_box = VBoxContainer.new()
	_settings_box.add_theme_constant_override("separation", 14)
	_settings_box.visible = false
	stack.add_child(_settings_box)
	_settings_box.add_child(_label("تنظیمات", 40, GOLD))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 460)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_box.add_child(scroll)

	var content := VBoxContainer.new()
	content.custom_minimum_size = Vector2(580, 0)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)
	_add_audio_sliders(content)
	DuelSettingsUI.build(content)

	_settings_box.add_child(_button("بازگشت", _show_main))

func open() -> void:
	_show_main()
	if _panel != null:
		_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	if _panel != null:
		_panel.visible = false

func is_open() -> bool:
	return _panel != null and _panel.visible

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_P or k.physical_keycode == KEY_PAUSE or k.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if is_open():
			resume_requested.emit()
		else:
			pause_requested.emit()

func _show_main() -> void:
	if _settings_box != null:
		_settings_box.visible = false
	if _main_box != null:
		_main_box.visible = true

func _show_settings() -> void:
	if _main_box != null:
		_main_box.visible = false
	if _settings_box != null:
		_settings_box.visible = true

func _on_resume_pressed() -> void:
	resume_requested.emit()

func _on_exit_pressed() -> void:
	exit_requested.emit()

# ── Helpers ────────────────────────────────────────────────────────────────
func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

## Glass card with a gold border, the same look as the main menu panels.
func _card_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.08, 0.11, 0.94)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(24.0)
	return sb

func _button(text: String, handler: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(320, 56)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	QajarMenuTheme.style_button(btn)
	if ResourceLoader.exists(FONT_PATH):
		btn.add_theme_font_override("font", load(FONT_PATH) as Font)
	btn.pressed.connect(handler)
	return btn

func _add_audio_sliders(content: VBoxContainer) -> void:
	var cfg: Node = get_node_or_null("/root/CameraConfig")
	var mv: int = int(cfg.get("music_volume")) if cfg != null else 50
	var sv: int = int(cfg.get("sfx_volume")) if cfg != null else 100
	content.add_child(_slider_row("موسیقی", mv, func(v: int) -> void:
		MusicManager.set_music_volume(v)
		if cfg != null:
			cfg.set("music_volume", v)
			cfg.save_config()))
	content.add_child(_slider_row("جلوه‌های صدا", sv, func(v: int) -> void:
		MusicManager.set_sfx_volume(v)
		if cfg != null:
			cfg.set("sfx_volume", v)
			cfg.save_config()))

func _slider_row(text: String, value: int, on_change: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var name_lbl := _label(text, 26, CREAM)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	name_lbl.custom_minimum_size = Vector2(200, 0)
	row.add_child(name_lbl)
	var sl := HSlider.new()
	sl.min_value = 0
	sl.max_value = 100
	sl.step = 1
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sl)
	var val_lbl := _label(FaText.digits("%d%%" % value), 26, GOLD)
	val_lbl.custom_minimum_size = Vector2(80, 0)
	row.add_child(val_lbl)
	sl.set_value_no_signal(value)
	sl.value_changed.connect(func(v: float) -> void:
		val_lbl.text = FaText.digits("%d%%" % int(v))
		on_change.call(int(v)))
	return row
