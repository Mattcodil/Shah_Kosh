## fps_arena.gd
## One capture duel: a small walled arena with cover, the human's first-person
## player, an AI-controlled opponent, a HUD, a countdown and a time limit.
##
## Usage (see GameController._run_fps_duel):
##   var arena := FpsArena.new()
##   add_child(arena)
##   arena.begin({...})
##   var attacker_won: bool = await arena.duel_finished
##   arena.queue_free()
##
## The arena is built in code (no .tscn) and is meant to be placed far away
## from the chess board so the two never overlap.

class_name FpsArena
extends Node3D

signal duel_finished(attacker_won: bool)

const HALF_X := 16.0
const HALF_Z := 24.0
const WALL_H := 6.0
const COUNTDOWN := 3.0
const CONTROLS_HINT := "حرکت: W A S D   ·   نشانه‌روی: ماوس   ·   شلیک: کلیک چپ   ·   خشاب: R   ·   دویدن: Shift   ·   پرش: Space   ·   توقف: P یا Esc"
const TIME_LIMIT := 90.0
const END_DELAY := 2.4
const SPAWN_Z := 13.0
const _PauseMenuScript := preload("res://scripts/fps/fps_pause_menu.gd")

enum _State { COUNTDOWN, FIGHTING, ENDED }

var _state: int = _State.COUNTDOWN
var _t: float = 0.0
var _time_left: float = TIME_LIMIT
var _player_is_attacker: bool = true
var _enemy_name: String = ""
var _player: FpsPlayer = null
var _enemy: FpsEnemy = null
var _hud: FpsHud = null
# Hot-seat with two humans: the defender is a second FpsPlayer (numpad keys) with a
# visible puppet model. _p2_view just follows _p2 on this machine.
var _p2: FpsPlayer = null
var _p2_view: FpsPuppet = null

# LAN duel: the opponent is a remote human shown as a puppet (see LanSession).
var _lan: bool = false
var _puppet: FpsPuppet = null
var _session: Node = null
var _net_timer: float = 0.0
var _ready_sent: bool = false

# Pause (hot-seat / vs AI only; LAN cannot pause without desyncing the other side).
var _pause: Node = null
var _paused: bool = false

# In-place mode: the duel is fought on the real chess board and its surroundings.
var _in_place: bool = false
var _map: int = 0                      # 0 = fight on the chess board, 1..4 = themed arena (FpsMaps)
var _spawn_att := Vector3(0, 0.05, -SPAWN_Z)
var _spawn_def := Vector3(0, 0.05, SPAWN_Z)
const IN_PLACE_UNIT := 0.5            # duelists are half human size (same as board pieces)
const IN_PLACE_LIMIT := 6.8           # invisible walls around the board + frame
const BYSTANDER_H := {1: 0.85, 2: 1.05, 3: 1.15, 4: 1.15, 5: 1.25, 6: 1.4}
const BYSTANDER_R := {1: 0.24, 2: 0.34, 3: 0.30, 4: 0.28, 5: 0.32, 6: 0.34}

## Reads the in-place keys of cfg: "in_place", "attacker_pos", "defender_pos" (world
## positions on the board), "bystanders" (Array of {pos: Vector3, type: int}).
func _read_in_place(cfg: Dictionary) -> void:
	_in_place = bool(cfg.get("in_place", false))
	if not _in_place:
		return
	FpsFx.unit = IN_PLACE_UNIT
	var a: Vector3 = cfg["attacker_pos"]
	var d: Vector3 = cfg["defender_pos"]
	a.y = 0.02
	d.y = 0.02
	# Start at least 5 squares apart so nobody spawns in the other's face.
	var flat := Vector3(d.x - a.x, 0.0, d.z - a.z)
	var dist := flat.length()
	var axis := flat.normalized() if dist > 0.01 else Vector3(0, 0, 1)
	var want := 5.0
	if dist < want:
		var push := (want - dist) * 0.5
		a -= axis * push
		d += axis * push
	a.x = clampf(a.x, -5.5, 5.5)
	a.z = clampf(a.z, -5.5, 5.5)
	d.x = clampf(d.x, -5.5, 5.5)
	d.z = clampf(d.z, -5.5, 5.5)
	_spawn_att = a
	_spawn_def = d
	_build_in_place_world(cfg.get("bystanders", []))

func _yaw_towards(from: Vector3, to: Vector3) -> float:
	var dx := to.x - from.x
	var dz := to.z - from.z
	return atan2(-dx, -dz)

## Invisible floor + walls around the table, and a collider for every piece
## still standing on the board so they work as cover.
func _build_in_place_world(bystanders: Array) -> void:
	var courtyard := get_tree().root.find_child("QajarEnvironment", true, false) if is_inside_tree() else null
	if courtyard != null and courtyard.has_method("build_duel_colliders"):
		# Whole courtyard is the arena: real floor, boundary and cover from the environment.
		courtyard.build_duel_colliders(self)
		_add_bystanders(bystanders)
		return
	_add_invisible_block(Vector3(0, -0.5, 0), Vector3(IN_PLACE_LIMIT * 2.0, 1.0, IN_PLACE_LIMIT * 2.0))
	var h := 6.0
	var L := IN_PLACE_LIMIT
	_add_invisible_block(Vector3(0, h * 0.5, -L - 0.5), Vector3(L * 2.0 + 2.0, h, 1.0))
	_add_invisible_block(Vector3(0, h * 0.5, L + 0.5), Vector3(L * 2.0 + 2.0, h, 1.0))
	_add_invisible_block(Vector3(-L - 0.5, h * 0.5, 0), Vector3(1.0, h, L * 2.0))
	_add_invisible_block(Vector3(L + 0.5, h * 0.5, 0), Vector3(1.0, h, L * 2.0))
	_add_bystanders(bystanders)

func _add_bystanders(bystanders: Array) -> void:
	for b in bystanders:
		var t: int = int(b["type"])
		var ph: float = float(BYSTANDER_H.get(t, 1.0))
		var pr: float = float(BYSTANDER_R.get(t, 0.3))
		var body := StaticBody3D.new()
		body.position = (b["pos"] as Vector3) + Vector3(0, ph * 0.5, 0)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = pr
		sh.height = ph
		cs.shape = sh
		body.add_child(cs)
		add_child(body)

func _add_invisible_block(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	add_child(body)

## cfg keys: attacker_type, attacker_color, defender_type, defender_color (ints),
## player_is_attacker (bool), piece_scenes (Dictionary PieceType -> PackedScene)
func begin(cfg: Dictionary) -> void:
	var a_type: int = cfg["attacker_type"]
	var a_color: int = cfg["attacker_color"]
	var d_type: int = cfg["defender_type"]
	var d_color: int = cfg["defender_color"]
	_player_is_attacker = cfg["player_is_attacker"]
	var scenes: Dictionary = cfg.get("piece_scenes", {})

	_map = int(cfg.get("map", 0))
	_lan = bool(cfg.get("lan", false))
	if _lan:
		_session = get_node("/root/LanSession")
	_read_in_place(cfg)
	if not _in_place:
		_build_world()

	_hud = FpsHud.new()
	add_child(_hud)
	if not bool(cfg.get("lan", false)):
		_pause = _PauseMenuScript.new()
		add_child(_pause)
		_pause.pause_requested.connect(_on_pause_requested)
		_pause.resume_requested.connect(_on_resume_requested)
		_pause.exit_requested.connect(_on_exit_requested)

	var p_type := a_type if _player_is_attacker else d_type
	var e_type := d_type if _player_is_attacker else a_type
	var e_color := d_color if _player_is_attacker else a_color
	_enemy_name = FpsWeaponDefs.piece_name(e_type)

	# Player.
	_player = FpsPlayer.new()
	add_child(_player)
	var p_spawn := _spawn_att if _player_is_attacker else _spawn_def
	var e_spawn := _spawn_def if _player_is_attacker else _spawn_att
	_player.position = p_spawn
	_player.set_yaw(_yaw_towards(p_spawn, e_spawn))
	_player.hp_changed.connect(_hud.set_player_hp)
	_player.ammo_changed.connect(_hud.set_ammo)
	_player.damaged.connect(_hud.flash_damage)
	_player.hit_enemy.connect(_hud.hit_marker)
	_player.died.connect(_on_player_died)
	var p_mult := float(cfg.get("attacker_hp_mult" if _player_is_attacker else "defender_hp_mult", 1.0))
	var e_mult := float(cfg.get("defender_hp_mult" if _player_is_attacker else "attacker_hp_mult", 1.0))
	var p_def := FpsWeaponDefs.get_owned_def(p_type)
	p_def["hp"] = roundf(float(p_def["hp"]) * p_mult)
	_player.setup(p_def, self)
	_player.snap_camera()
	_hud.set_weapon(String(p_def["name"]))
	if not _in_place:
		_player.camera.environment = FpsMaps.environment(_map) if _map > 0 else _make_environment()
	_player.camera.make_current()

	# The defender is a second human only in a hot-seat duel; an AI or a LAN opponent keeps its full loadout.
	var e_def: Dictionary = FpsWeaponDefs.get_owned_def(e_type) if bool(cfg.get("two_human", false)) \
			else FpsWeaponDefs.get_def(e_type).duplicate()
	e_def["hp"] = roundf(float(e_def["hp"]) * e_mult)
	if _lan:
		_puppet = FpsPuppet.new()
		add_child(_puppet)
		_puppet.position = e_spawn
		_puppet.piece_label = _enemy_name
		_puppet.setup(e_def, scenes.get(e_type) as PackedScene, e_type, e_color)
		_puppet.hp_changed.connect(_on_enemy_hp)
		_puppet.hit_dealt.connect(func(dmg: float) -> void: _session.send_hit(dmg))
		_player.shot_fired.connect(func(from_pos: Vector3, to_pos: Vector3) -> void: _session.send_shot(from_pos, to_pos))
		_hud.set_enemy("%s  (%s)" % [_enemy_name, String(e_def["name"])], _puppet.hp, _puppet.max_hp)
		_connect_lan()
	elif bool(cfg.get("two_human", false)):
		_setup_p2(e_def, scenes, e_type, e_color, e_spawn, p_spawn)
	else:
		# Enemy.
		_enemy = FpsEnemy.new()
		add_child(_enemy)
		_enemy.position = e_spawn
		_enemy.hp_changed.connect(_on_enemy_hp)
		_enemy.died.connect(_on_enemy_died)
		_enemy.piece_label = _enemy_name
		var cc: Node = get_node_or_null("/root/CameraConfig")
		_enemy.apply_difficulty(int(cc.get("duel_difficulty")) if cc != null else 1)
		_enemy.setup(e_def, scenes.get(e_type) as PackedScene, e_type, e_color, _player, self)
		_hud.set_enemy("%s  (%s)" % [_enemy_name, String(e_def["name"])], _enemy.hp, _enemy.max_hp)

	var a_name := "%s %s" % [FpsWeaponDefs.piece_name(a_type),
			"سفید" if a_color == ChessEnums.PieceColor.WHITE else "سیاه"]
	var d_name := "%s %s" % [FpsWeaponDefs.piece_name(d_type),
			"سفید" if d_color == ChessEnums.PieceColor.WHITE else "سیاه"]
	var role := "مهاجم" if _player_is_attacker else "مدافع"
	if _lan:
		_ready_sent = true
		_session.send_duel_ready()
	var sub := "شما %s هستید" % role
	if absf(p_mult - 1.0) > 0.01:
		var pct := int(roundf((p_mult - 1.0) * 100.0))
		sub += "  ·  %s جان از موقعیت: %s٪" % ["افزایش" if pct > 0 else "کاهش", FaText.digits(absi(pct))]
	_hud.set_title("%s به %s حمله می‌کند" % [a_name, d_name], sub)
	_hud.set_timer(TIME_LIMIT)

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	if _paused:
		get_tree().paused = false
	if _lan:
		_disconnect_lan()
	FpsFx.unit = 1.0
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

var _debug_on: bool = false
var _f3_was_down: bool = false
var _debug_timer: float = 0.0

func _process(delta: float) -> void:
	if _hud == null:
		return
	# F3 toggles a small debug line (enemy distance / size / visibility).
	var f3 := Input.is_physical_key_pressed(KEY_F3)
	if f3 and not _f3_was_down:
		_debug_on = not _debug_on
		if not _debug_on:
			_hud.set_debug("")
	_f3_was_down = f3
	if _lan:
		_process_lan(delta)
	if _debug_on and _enemy != null:
		_debug_timer -= delta
		if _debug_timer <= 0.0:
			_debug_timer = 0.25
			_hud.set_debug(_enemy.debug_text())
	if _p2 != null and _p2_view != null:
		_p2_view.set_remote_state(_p2.global_position, _p2.get_yaw(), _p2.get_pitch())
	match _state:
		_State.COUNTDOWN:
			if _lan and not (_ready_sent and _session.remote_duel_ready):
				_hud.show_banner("…", "منتظر بازیکن دیگر", Color(1, 0.9, 0.5))
				return
			_t += delta
			var left := COUNTDOWN - _t
			if left > 0.0:
				_hud.show_banner(FaText.digits(int(ceil(left))), CONTROLS_HINT, Color(1, 0.9, 0.5))
			else:
				_state = _State.FIGHTING
				_player.enabled = true
				if _enemy != null:
					_enemy.active = true
				if _p2 != null:
					_p2.enabled = true
				_hud.show_banner("شلیک!", "", Color(1, 0.4, 0.3))
				# Method connection (not a lambda): if the arena is freed before the
				# timer fires, Godot drops the connection instead of calling a dead node.
				get_tree().create_timer(0.8).timeout.connect(_on_shot_banner_timeout)
		_State.FIGHTING:
			_time_left -= delta
			_hud.set_timer(_time_left)
			if _lan:
				# The host owns the clock; the guest only waits for its verdict.
				if _time_left <= 0.0 and _session.is_host:
					_host_decide(false, "وقت تمام شد")
				elif _time_left <= -6.0:
					_finish(false, "وقت تمام شد")
			elif _time_left <= 0.0:
				# Nobody won in time: the defender holds the square.
				_finish(false, "وقت تمام شد")

# ── LAN duel plumbing ──────────────────────────────────────────────────────
func _connect_lan() -> void:
	_session.duel_state_received.connect(_on_net_state)
	_session.duel_shot_received.connect(_on_net_shot)
	_session.duel_hit_received.connect(_on_net_hit)
	_session.duel_died_received.connect(_on_remote_died)
	_session.duel_result_received.connect(_on_net_result)
	_session.peer_left.connect(_on_net_peer_left)

func _disconnect_lan() -> void:
	if _session == null or not is_instance_valid(_session):
		return
	for pair in [[_session.duel_state_received, _on_net_state], [_session.duel_shot_received, _on_net_shot],
			[_session.duel_hit_received, _on_net_hit], [_session.duel_died_received, _on_remote_died],
			[_session.duel_result_received, _on_net_result], [_session.peer_left, _on_net_peer_left]]:
		if pair[0].is_connected(pair[1]):
			pair[0].disconnect(pair[1])
	_session.reset_duel()

func _on_net_state(pos: Vector3, yaw: float, pitch: float) -> void:
	if _puppet != null:
		_puppet.set_remote_state(pos, yaw, pitch)

func _on_net_shot(from_pos: Vector3, to_pos: Vector3) -> void:
	FpsFx.tracer(self, from_pos, to_pos)
	if _puppet != null:
		FpsFx.play(self, FpsSfx.shot(String(_puppet.def["kind"])), -4.0)

func _on_net_hit(dmg: float) -> void:
	if _player != null and not _player.dead and _state == _State.FIGHTING:
		_player.take_damage(dmg, _player.global_position)

func _on_net_result(won: bool) -> void:
	_finish(won)

func _on_net_peer_left() -> void:
	_finish(_player_is_attacker, "حریف رفت")

func _process_lan(delta: float) -> void:
	_net_timer -= delta
	if _net_timer <= 0.0 and _player != null:
		_net_timer = 0.033   # ~30 Hz; the puppet interpolates, so denser updates look smoother
		_session.send_state(_player.global_position, _player.get_yaw(), _player.get_pitch())

## The guest's duelist died (guest reports it to the host, who decides).
func _on_remote_died() -> void:
	if not _session.is_host:
		return
	# The remote player is the defender exactly when the local one is the attacker.
	_host_decide(_player_is_attacker)

func _host_decide(attacker_won: bool, reason: String = "") -> void:
	if _state == _State.ENDED:
		return
	_session.send_result(attacker_won)
	_finish(attacker_won, reason)

func _on_enemy_hp(cur: float, max_hp: float) -> void:
	_hud.set_enemy(_enemy_name, cur, max_hp)

func _on_player_died() -> void:
	if _lan:
		if _session.is_host:
			_host_decide(not _player_is_attacker)
		else:
			_session.send_died()
		return
	# If the player was attacking, the attack failed. If defending, the capture succeeds.
	_finish(not _player_is_attacker)

func _on_enemy_died() -> void:
	_finish(_player_is_attacker)

## Hot-seat second human: a keyboard-controlled FpsPlayer (hit box and controls) with
## the piece model added as a puppet that copies its position every frame.
func _setup_p2(e_def: Dictionary, scenes: Dictionary, e_type: int, e_color: int,
		e_spawn: Vector3, p_spawn: Vector3) -> void:
	_p2 = FpsPlayer.new()
	_p2.is_p2 = true
	add_child(_p2)
	_p2.position = e_spawn
	_p2.set_yaw(_yaw_towards(e_spawn, p_spawn))
	_p2.hp_changed.connect(_on_enemy_hp)
	_p2.hit_enemy.connect(_hud.hit_marker)
	_p2.died.connect(_on_p2_died)
	_p2.setup(e_def, self)
	_p2.snap_camera()

	_p2_view = FpsPuppet.new()
	add_child(_p2_view)
	_p2_view.piece_label = _enemy_name
	_p2_view.setup(e_def, scenes.get(e_type) as PackedScene, e_type, e_color)
	_p2_view.local_follow = true
	# The puppet's own collider must not take hits: the FpsPlayer capsule is the hitbox.
	for c in _p2_view.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = true
	_p2_view.set_remote_state(e_spawn, _p2.get_yaw(), _p2.get_pitch())
	_hud.set_enemy("%s  (%s)" % [_enemy_name, String(e_def["name"])], _p2.hp, _p2.max_hp)

func _on_p2_died() -> void:
	if _p2_view != null:
		_p2_view.mark_dead()
	_on_enemy_died()

## Pause is allowed only in a running, non-LAN duel.
func _on_pause_requested() -> void:
	if _lan or _pause == null or _paused or _state != _State.FIGHTING:
		return
	_paused = true
	get_tree().paused = true
	_pause.open()

func _on_resume_requested() -> void:
	if not _paused:
		return
	_paused = false
	get_tree().paused = false
	_pause.close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## "خروج" during a duel is a surrender: attacker loses, or defender is taken.
func _on_exit_requested() -> void:
	if not _paused:
		return
	_paused = false
	get_tree().paused = false
	_pause.close()
	_finish(not _player_is_attacker, "تسلیم")

func _finish(attacker_won: bool, reason: String = "") -> void:
	if _state == _State.ENDED:
		return
	_state = _State.ENDED
	_player.enabled = false
	if _p2 != null:
		_p2.enabled = false
	if _enemy != null:
		_enemy.active = false
	if attacker_won:
		_hud.show_banner("گرفتن مهره!", "مهرهٔ مدافع حذف شد", Color(0.4, 1.0, 0.4))
	else:
		var sub := "مهاجم شکست خورد — نوبتش سوخت"
		if reason != "":
			sub = reason + " — " + sub
		_hud.show_banner("حمله دفع شد", sub, Color(1.0, 0.35, 0.3))
	await get_tree().create_timer(END_DELAY).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	duel_finished.emit(attacker_won)

# ── World construction ─────────────────────────────────────────────────────
func _make_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return env

func _build_world() -> void:
	if _map > 0:
		FpsMaps.build(self, _map, HALF_X, HALF_Z)
		return
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)

	# Floor and walls.
	_add_block(Vector3(0, -0.5, 0), Vector3(HALF_X * 2.0, 1.0, HALF_Z * 2.0), Color(0.30, 0.33, 0.28))
	var wall_col := Color(0.46, 0.43, 0.38)
	_add_block(Vector3(0, WALL_H * 0.5, -HALF_Z - 0.5), Vector3(HALF_X * 2.0 + 2.0, WALL_H, 1.0), wall_col)
	_add_block(Vector3(0, WALL_H * 0.5, HALF_Z + 0.5), Vector3(HALF_X * 2.0 + 2.0, WALL_H, 1.0), wall_col)
	_add_block(Vector3(-HALF_X - 0.5, WALL_H * 0.5, 0), Vector3(1.0, WALL_H, HALF_Z * 2.0), wall_col)
	_add_block(Vector3(HALF_X + 0.5, WALL_H * 0.5, 0), Vector3(1.0, WALL_H, HALF_Z * 2.0), wall_col)

	# Cover. Defined for one half, then mirrored through the centre so both
	# sides get exactly the same layout (x, z, size_x, size_y, size_z).
	var cover: Array = [
		[-6.0, -8.0, 3.5, 1.3, 1.0],
		[6.0, -12.0, 1.0, 2.4, 3.0],
		[0.0, -4.0, 2.2, 1.1, 2.2],
		[-11.0, -14.0, 1.0, 2.2, 4.0],
		[10.0, -5.0, 3.0, 1.3, 1.0],
		[-3.0, -16.0, 1.6, 2.2, 1.6],
	]
	var colors: Array[Color] = [Color(0.45, 0.30, 0.16), Color(0.52, 0.52, 0.50)]
	for i in range(cover.size()):
		var c: Array = cover[i]
		var size := Vector3(c[2], c[3], c[4])
		var col: Color = colors[i % 2]
		_add_block(Vector3(c[0], size.y * 0.5, c[1]), size, col)
		_add_block(Vector3(-float(c[0]), size.y * 0.5, -float(c[1])), size, col)

func _add_block(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	mi.material_override = m
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	add_child(body)

func _on_shot_banner_timeout() -> void:
	if _state == _State.FIGHTING and _hud != null:
		_hud.clear_banner()
