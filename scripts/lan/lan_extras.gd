## lan_extras.gd
## In-game extras for LAN matches: a live ping indicator and a "rematch" button on
## the game-over panel (colours swap, both players must agree).
## Added as a child of the GameController by setup_lan().

class_name LanExtras
extends Node

const FONT_PATH := "res://assets/fonts/NotoNastaliqUrdu.ttf"

var _ctrl: Node = null
var _session: LanSession = null
var _ping_label: Label = null
var _rematch_btn: Button = null
var _rematch_status: Label = null

func attach(controller: Node, session: Node) -> void:
	_ctrl = controller
	_session = session as LanSession
	if _session == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	_ping_label = Label.new()
	_ping_label.text = "پینگ: …"
	_ping_label.position = Vector2(14, 8)
	_ping_label.add_theme_font_size_override("font_size", 22)
	_ping_label.add_theme_constant_override("outline_size", 6)
	_ping_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	if ResourceLoader.exists(FONT_PATH):
		_ping_label.add_theme_font_override("font", load(FONT_PATH) as Font)
	layer.add_child(_ping_label)
	_session.ping_updated.connect(_on_ping)
	_session.rematch_status_changed.connect(_refresh_rematch)
	_session.rematch_go.connect(_on_rematch_go)
	if controller.has_signal("game_over"):
		controller.connect("game_over", _on_game_over)

func _on_ping(ms: int) -> void:
	if _ping_label == null:
		return
	_ping_label.text = "تأخیر: %s میلی‌ثانیه" % FaText.digits(ms)
	var c := Color(0.45, 1.0, 0.5) if ms < 60 else (Color(1.0, 0.85, 0.35) if ms < 150 else Color(1.0, 0.4, 0.35))
	_ping_label.add_theme_color_override("font_color", c)

func _on_game_over(_w: int, _r: int) -> void:
	await get_tree().create_timer(0.4).timeout
	_install_rematch_button()

func _install_rematch_button() -> void:
	if _rematch_btn != null or _ctrl == null or not is_instance_valid(_ctrl):
		return
	var row := _ctrl.get_node_or_null("HUD/GameOverPanel/VBox/ContentCenter/ContentVBox/ButtonsRow") as Control
	if row == null:
		return
	_rematch_btn = Button.new()
	_rematch_btn.text = "بازی مجدد (جابه‌جایی رنگ‌ها)"
	_rematch_btn.custom_minimum_size = Vector2(0, 54)
	_rematch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := row.get_node_or_null("BackButton") as Button
	if back != null:
		_rematch_btn.theme = back.theme
		for f in ["font"]:
			if back.has_theme_font_override(f):
				_rematch_btn.add_theme_font_override(f, back.get_theme_font(f))
		if back.has_theme_font_size_override("font_size"):
			_rematch_btn.add_theme_font_size_override("font_size", back.get_theme_font_size("font_size"))
	elif ResourceLoader.exists(FONT_PATH):
		_rematch_btn.add_theme_font_override("font", load(FONT_PATH) as Font)
	_rematch_btn.pressed.connect(func() -> void:
		_rematch_btn.disabled = true
		_session.request_rematch()
		_refresh_rematch())
	row.add_child(_rematch_btn)
	row.move_child(_rematch_btn, 0)
	_rematch_status = Label.new()
	_rematch_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rematch_status.add_theme_font_size_override("font_size", 22)
	_rematch_status.add_theme_color_override("font_color", Color(0.98, 0.85, 0.45))
	if ResourceLoader.exists(FONT_PATH):
		_rematch_status.add_theme_font_override("font", load(FONT_PATH) as Font)
	row.get_parent().add_child(_rematch_status)
	row.get_parent().move_child(_rematch_status, row.get_index())
	if not _session.is_connected_to_peer():
		_rematch_btn.disabled = true
		_rematch_status.text = "حریف رفته است"
	_refresh_rematch()

func _refresh_rematch() -> void:
	if _rematch_status == null or _session == null:
		return
	if _session.local_wants_rematch and not _session.remote_wants_rematch:
		_rematch_status.text = "منتظر پذیرش حریف…"
	elif _session.remote_wants_rematch and not _session.local_wants_rematch:
		_rematch_status.text = "حریف بازی مجدد می‌خواهد"
	elif not _session.is_connected_to_peer():
		_rematch_status.text = "حریف رفته است"

func _on_rematch_go(white: String, black: String, my_color: int) -> void:
	if _ctrl != null and is_instance_valid(_ctrl) and _ctrl.has_method("restart_lan_match"):
		_ctrl.restart_lan_match(white, black, my_color)
