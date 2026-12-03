## fps_puppet.gd
## The remote player's duelist in a LAN duel. It shows the piece model plus a
## floating gun, follows the position/aim streamed from the other machine, and
## is shootable: hits are forwarded to the real player's machine (the victim
## applies the damage) while a local mirror of its HP drives the HUD.

class_name FpsPuppet
extends CharacterBody3D

signal hp_changed(cur: float, max_hp: float)
signal hit_dealt(amount: float)      # arena forwards this over the network

const PIECE_SCALE := 0.10
const GUN_FORWARD := 0.95
const GUN_RIGHT := 0.30
const GUN_SCALE := 1.8

var def: Dictionary = {}
var hp: float = 100.0
var max_hp: float = 100.0
var dead: bool = false
var piece_label: String = ""

var _piece: BasePiece = null
var _gun_pivot: Node3D = null
var _muzzle: Node3D = null
var _tag: Label3D = null
var _target_pos: Vector3 = Vector3.ZERO
var _target_yaw: float = 0.0
var _target_pitch: float = 0.0
var _yaw: float = 0.0
var _have_state: bool = false
var _walking: bool = false

func setup(weapon_def: Dictionary, piece_scene: PackedScene, piece_type: int, piece_color: int) -> void:
	def = weapon_def
	max_hp = float(def["hp"])
	hp = max_hp
	var u := FpsFx.unit

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4 * u
	cap.height = 1.8 * u
	col.shape = cap
	col.position = Vector3(0, 0.9 * u, 0)
	add_child(col)

	if piece_scene != null:
		_piece = piece_scene.instantiate() as BasePiece
	if _piece != null:
		_piece.piece_type = piece_type
		_piece.piece_color = piece_color
		_piece.use_weapon = false
		_piece.scale = Vector3.ONE * PIECE_SCALE * u
		add_child(_piece)
		_piece.position = Vector3.ZERO
	else:
		var mi := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.4 * u
		cm.height = 1.8 * u
		mi.mesh = cm
		mi.position = Vector3(0, 0.9 * u, 0)
		add_child(mi)

	_gun_pivot = Node3D.new()
	_gun_pivot.position = Vector3(0, 1.15, 0) * u
	add_child(_gun_pivot)
	var gun := FpsWeaponModels.build(String(def["kind"]))
	gun.position = Vector3(GUN_RIGHT, 0.0, -GUN_FORWARD) * u
	gun.scale = Vector3.ONE * GUN_SCALE * u
	_gun_pivot.add_child(gun)
	_muzzle = gun.get_node_or_null("Muzzle") as Node3D

	_tag = Label3D.new()
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.fixed_size = true
	_tag.pixel_size = 0.0009
	_tag.font_size = 40
	_tag.outline_size = 10
	_tag.modulate = Color(1.0, 0.45, 0.35)
	if ResourceLoader.exists("res://assets/fonts/NotoNastaliqUrdu.ttf"):
		_tag.font = load("res://assets/fonts/NotoNastaliqUrdu.ttf") as Font
	_tag.position = Vector3(0, 2.7, 0) * u
	add_child(_tag)
	_update_tag()
	_target_pos = global_position

## Snapshot interpolation: each packet is stamped with its arrival time and the
## opponent is drawn INTERP_DELAY seconds in the past, between the two snapshots
## that bracket that moment. Irregular packet arrival (jitter) then does not show.
const INTERP_DELAY := 0.1
var _snaps: Array = []   # [time_sec, pos, yaw, pitch], oldest first
## True for the hot-seat second duelist: the state is set locally every frame.
var local_follow: bool = false

func set_remote_state(pos: Vector3, yaw: float, pitch: float) -> void:
	_target_pos = pos
	_target_yaw = yaw
	_target_pitch = pitch
	var now := Time.get_ticks_msec() / 1000.0
	_snaps.append([now, pos, yaw, pitch])
	# Keep about half a second of history; anything older than the render point is useless.
	while _snaps.size() > 2 and float(_snaps[1][0]) < now - 0.5:
		_snaps.pop_front()
	if not _have_state:
		_have_state = true
		global_position = pos
		_yaw = yaw

func muzzle_position() -> Vector3:
	return _muzzle.global_position if _muzzle != null else global_position + Vector3(0, 1.0 * FpsFx.unit, 0)

func _process(delta: float) -> void:
	if dead or not _have_state:
		return
	var old := global_position
	var render_t := Time.get_ticks_msec() / 1000.0 - INTERP_DELAY
	var pos := _target_pos
	var yaw := _target_yaw
	var pitch := _target_pitch
	if local_follow:
		# Driven by this machine's own input: no network delay to hide.
		pass
	elif not _snaps.is_empty():
		var a: Array = _snaps[0]
		var b: Array = _snaps[-1]
		for i in range(_snaps.size() - 1):
			if float(_snaps[i + 1][0]) >= render_t:
				a = _snaps[i]
				b = _snaps[i + 1]
				break
		var span := float(b[0]) - float(a[0])
		var t := 1.0 if span <= 0.0 else clampf((render_t - float(a[0])) / span, 0.0, 1.0)
		pos = (a[1] as Vector3).lerp(b[1] as Vector3, t)
		yaw = lerp_angle(float(a[2]), float(b[2]), t)
		pitch = lerpf(float(a[3]), float(b[3]), t)
	global_position = pos
	_yaw = yaw
	_target_pitch = pitch
	if _piece != null and is_instance_valid(_piece):
		_piece._face_direction(Vector3(-sin(_yaw), 0.0, -cos(_yaw)))
		var speed := (global_position - old).length() / maxf(delta, 0.001)
		var walking := speed > 0.4 * FpsFx.unit
		if walking != _walking:
			_walking = walking
			_piece._play(_piece.anim_walk if walking else _piece.anim_idle)
	if _gun_pivot != null:
		_gun_pivot.global_basis = Basis.from_euler(Vector3(_target_pitch, _yaw, 0.0))

## Called by the local player's bullets. Returns true if this (mirrored) HP hit zero.
func take_damage(amount: float, _hit_pos: Vector3) -> bool:
	if dead:
		return false
	# Runs on the shooter's machine, so the headshot bonus is in the damage sent to the other side.
	amount *= FpsFx.zone_mult(_hit_pos, global_position)
	hit_dealt.emit(amount)
	hp = maxf(hp - amount, 0.0)
	hp_changed.emit(hp, max_hp)
	_update_tag()
	if hp <= 0.0:
		mark_dead()
		return true
	return false

func mark_dead() -> void:
	if dead:
		return
	dead = true
	if _tag != null:
		_tag.visible = false
	if _gun_pivot != null:
		_gun_pivot.visible = false
	var shape := get_child(0) as CollisionShape3D
	if shape != null:
		shape.set_deferred("disabled", true)
	if _piece != null and is_instance_valid(_piece):
		_piece.die()

func _update_tag() -> void:
	if _tag != null:
		_tag.text = "%s  %d" % [piece_label, ceili(hp)]
