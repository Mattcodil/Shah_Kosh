## fps_player.gd
## First-person controller used during a capture duel.
## WASD move, Shift sprint, Space jump, mouse look, LMB fire, R reload.
## Camera is interpolated per rendered frame for smooth movement.
## Hitscan shooting (raycast from the screen centre).

class_name FpsPlayer
extends CharacterBody3D

signal hp_changed(cur: float, max_hp: float)
signal ammo_changed(cur: int, mag: int, reloading: bool)
signal damaged
signal hit_enemy(killed: bool)
signal died

const GRAVITY := 22.0
const JUMP_SPEED := 6.5
const SPRINT_MULT := 1.5
const EYE_HEIGHT := 1.6
const MAX_RANGE := 150.0
const MOUSE_SENS := 0.0022
const ACCEL_GROUND := 11.0       # fraction of top speed gained per second (lower = softer)
const ACCEL_AIR := 3.5
const FRICTION_GROUND := 13.0

signal shot_fired(from_pos: Vector3, to_pos: Vector3)

var def: Dictionary = {}
var hp: float = 100.0
var max_hp: float = 100.0
var ammo: int = 0
var enabled: bool = false     # input + shooting allowed
## Second human on the same keyboard (hot-seat duel). No mouse:
## arrows move, Alt sprint, Enter jump, Numpad 0 fire, Numpad 4/6 turn,
## Numpad 8/2 look up/down, Numpad . reload.
var is_p2: bool = false
## Player one may also use the arrow keys. Turned off in a shared-keyboard duel,
## where the arrows belong to the second player.
var use_arrows: bool = true
const KEY_LOOK_RATE := 2.2       # radians per second for the numpad look keys
var dead: bool = false
var camera: Camera3D = null

var _reloading: bool = false
var _reload_left: float = 0.0
var _cooldown: float = 0.0
var _trigger_was_down: bool = false
var _yaw: float = 0.0
var _pitch: float = 0.0
var _kick: float = 0.0          # visual recoil, decays
var _bob_t: float = 0.0
var _view: Node3D = null        # viewmodel root (child of camera)
var _muzzle: Node3D = null
var _flash_light: OmniLight3D = null
var _flash_timer: float = 0.0
var _fx_parent: Node = null     # where tracers/impacts are parented (the arena)
var _prev_pos: Vector3 = Vector3.ZERO
var _curr_pos: Vector3 = Vector3.ZERO
var _cam_drop: float = 0.0
var _cam_roll: float = 0.0
var _look_smooth: Vector2 = Vector2.ZERO
var _sens_mult: float = 1.0
var _invert_y: bool = false
var _shake: float = 0.0

func setup(weapon_def: Dictionary, fx_parent: Node) -> void:
	def = weapon_def
	_fx_parent = fx_parent
	max_hp = float(def["hp"])
	hp = max_hp
	ammo = int(def["mag"])

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	var u := FpsFx.unit
	cap.radius = 0.4 * u
	cap.height = 1.8 * u
	col.shape = cap
	col.position = Vector3(0, 0.9 * u, 0)
	add_child(col)

	# The camera is detached from the body (top_level) and placed every rendered
	# frame from an interpolated position, so movement and aiming stay smooth
	# regardless of the physics tick rate.
	camera = Camera3D.new()
	camera.top_level = true
	var cfg: Node = get_node_or_null("/root/CameraConfig")
	camera.fov = 78.0
	if cfg != null:
		camera.fov = float(cfg.get("duel_fov"))
		_sens_mult = float(cfg.get("duel_sensitivity")) / 5.0
		_invert_y = bool(cfg.get("duel_invert_y"))
	camera.near = 0.03 * u
	camera.far = 300.0
	add_child(camera)

	_view = Node3D.new()
	camera.add_child(_view)
	var gun := FpsWeaponModels.build(String(def["kind"]))
	_view.add_child(gun)
	_view.position = Vector3(0.20, -0.20, -0.42) * u
	_view.scale = Vector3.ONE * u
	_muzzle = gun.get_node_or_null("Muzzle") as Node3D
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.7, 0.3)
	_flash_light.omni_range = 6.0 * u
	_flash_light.light_energy = 0.0
	if _muzzle != null:
		_muzzle.add_child(_flash_light)
	else:
		_view.add_child(_flash_light)

	hp_changed.emit(hp, max_hp)
	ammo_changed.emit(ammo, int(def["mag"]), false)

## Called once the player has been placed in the world.
func snap_camera() -> void:
	_prev_pos = global_position
	_curr_pos = global_position
	_place_camera(1.0)

func set_yaw(radians: float) -> void:
	_yaw = radians
	rotation.y = _yaw

func get_yaw() -> float:
	return _yaw

func get_pitch() -> float:
	return _pitch

func _key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)

func _look_by(dyaw: float, dpitch: float) -> void:
	_yaw += dyaw
	_pitch = clampf(_pitch + dpitch, deg_to_rad(-88.0), deg_to_rad(88.0))

func _unhandled_input(event: InputEvent) -> void:
	if dead:
		return
	if is_p2:
		# The second duelist only uses the keyboard (numpad), so the mouse stays with player one.
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo \
				and (event as InputEventKey).physical_keycode == KEY_KP_PERIOD and enabled:
			_start_reload()
		return
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and enabled:
			var mm := event as InputEventMouseMotion
			var ys := 1.0 if _invert_y else -1.0
			_look_by(-mm.relative.x * MOUSE_SENS * _sens_mult, ys * mm.relative.y * MOUSE_SENS * _sens_mult)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and mb.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED   # click re-captures after Esc
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var key := (event as InputEventKey).physical_keycode
		if key == KEY_R and enabled:
			_start_reload()
		elif key == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE \
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED

## Camera follows the interpolated body position; yaw / pitch are applied
## immediately so the view never lags behind the mouse.
func _place_camera(frac: float) -> void:
	if camera == null:
		return
	var pos := _prev_pos.lerp(_curr_pos, frac)
	var jitter := Vector3.ZERO
	if _shake > 0.0:
		jitter = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * _shake * 0.05 * FpsFx.unit
	camera.global_transform = Transform3D(
			Basis.from_euler(Vector3(_pitch, _yaw, _cam_roll)),
			pos + Vector3(0, EYE_HEIGHT * FpsFx.unit - _cam_drop, 0) + camera.global_transform.basis * jitter)

func _process(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 3.0)
	_place_camera(Engine.get_physics_interpolation_fraction())

func _physics_process(delta: float) -> void:
	rotation.y = _yaw
	_prev_pos = _curr_pos
	var u := FpsFx.unit
	if dead:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		velocity.y -= GRAVITY * u * delta
		move_and_slide()
		_curr_pos = global_position
		return

	var wish := Vector3.ZERO
	if enabled and is_p2:
		# Numpad look: 4 turns left, 6 right, 8 looks up, 2 looks down.
		var ly := (1.0 if _key(KEY_KP_4) else 0.0) - (1.0 if _key(KEY_KP_6) else 0.0)
		var lp := (1.0 if _key(KEY_KP_8) else 0.0) - (1.0 if _key(KEY_KP_2) else 0.0)
		if ly != 0.0 or lp != 0.0:
			_look_by(ly * KEY_LOOK_RATE * _sens_mult * delta, lp * KEY_LOOK_RATE * _sens_mult * delta)
	if enabled:
		var f := 0.0
		var s := 0.0
		if is_p2:
			if _key(KEY_UP): f += 1.0
			if _key(KEY_DOWN): f -= 1.0
			if _key(KEY_RIGHT): s += 1.0
			if _key(KEY_LEFT): s -= 1.0
		else:
			if _key(KEY_W) or (use_arrows and _key(KEY_UP)): f += 1.0
			if _key(KEY_S) or (use_arrows and _key(KEY_DOWN)): f -= 1.0
			if _key(KEY_D) or (use_arrows and _key(KEY_RIGHT)): s += 1.0
			if _key(KEY_A) or (use_arrows and _key(KEY_LEFT)): s -= 1.0
		var b := global_transform.basis
		wish = -b.z * f + b.x * s
		if wish.length_squared() > 0.0:
			wish = wish.normalized()
	var speed := float(def["speed"]) * u
	if enabled and _key(KEY_ALT if is_p2 else KEY_SHIFT):
		speed *= float(def.get("sprint", SPRINT_MULT))
	var on_floor := is_on_floor()
	var hv := Vector2(velocity.x, velocity.z)
	var target := Vector2(wish.x, wish.z) * speed
	if wish == Vector3.ZERO and on_floor:
		hv = hv.move_toward(Vector2.ZERO, FRICTION_GROUND * speed * delta)
	else:
		var a := (ACCEL_GROUND if on_floor else ACCEL_AIR) * speed * delta
		hv = hv.move_toward(target, a)
	velocity.x = hv.x
	velocity.z = hv.y
	if not on_floor:
		velocity.y -= GRAVITY * u * delta
	elif enabled and _key(KEY_ENTER if is_p2 else KEY_SPACE):
		velocity.y = JUMP_SPEED * u * float(def.get("jump", 1.0))
	move_and_slide()
	_curr_pos = global_position

	# Viewmodel bob + recoil.
	var moving := hv.length() > 0.5 * u and is_on_floor()
	_bob_t += delta * (9.0 if moving else 2.0)
	var bob_amp := 0.012 if moving else 0.002
	_kick = move_toward(_kick, 0.0, delta * 6.0)
	_view.position = Vector3(0.20 + sin(_bob_t * 0.5) * bob_amp,
			-0.20 + absf(sin(_bob_t)) * bob_amp,
			-0.42 + _kick * 0.06) * u
	_view.rotation.x = _kick * 0.10
	if _reloading:
		_view.rotation.x = -0.5
		_view.position.y -= 0.06 * u

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_flash_light.light_energy = 0.0

	# Weapon timers + firing.
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _reloading:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_reloading = false
			ammo = int(def["mag"])
			ammo_changed.emit(ammo, int(def["mag"]), false)
	var trigger: bool
	if is_p2:
		trigger = enabled and _key(KEY_KP_0)
	else:
		trigger = enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
				and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if trigger and not _reloading and _cooldown <= 0.0:
		if bool(def["auto"]) or not _trigger_was_down:
			if ammo > 0:
				_fire()
			elif not _trigger_was_down:
				FpsFx.play(_fx_parent, FpsSfx.empty_click(), -6.0)
				_start_reload()
	_trigger_was_down = trigger

func _start_reload() -> void:
	if _reloading or ammo >= int(def["mag"]):
		return
	_reloading = true
	_reload_left = float(def["reload"])
	FpsFx.play(_fx_parent, FpsSfx.reload_click(), -3.0)
	ammo_changed.emit(ammo, int(def["mag"]), true)

func _fire() -> void:
	ammo -= 1
	_cooldown = float(def["interval"])
	_kick = minf(_kick + float(def["recoil"]), 3.0)
	_pitch = clampf(_pitch + deg_to_rad(0.35 * float(def["recoil"])), deg_to_rad(-88.0), deg_to_rad(88.0))
	_flash_light.light_energy = 3.0
	_flash_timer = 0.04
	ammo_changed.emit(ammo, int(def["mag"]), false)
	FpsFx.play(_fx_parent, FpsSfx.shot(String(def["kind"])), 0.0)

	var space := get_world_3d().direct_space_state
	var origin := camera.global_position
	var forward := -camera.global_transform.basis.z
	var muzzle_pos := _muzzle.global_position if _muzzle != null else origin + forward * 0.5
	var killed_any := false
	var hit_any := false
	for i in range(int(def["pellets"])):
		var dir := FpsFx.cone_dir(forward, float(def["spread"]))
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * MAX_RANGE)
		q.exclude = [get_rid()]
		var res := space.intersect_ray(q)
		var end := origin + dir * MAX_RANGE
		if not res.is_empty():
			end = res["position"]
			var collider: Object = res["collider"]
			if collider != null and collider.has_method("take_damage"):
				var dist := origin.distance_to(end)
				var dmg := float(def["damage"]) * FpsFx.falloff(dist / FpsFx.unit, float(def["range_eff"]))
				var killed: bool = collider.call("take_damage", dmg, end)
				hit_any = true
				killed_any = killed_any or killed
				FpsFx.impact(_fx_parent, end, Color(1.0, 0.3, 0.2))
				FpsFx.damage_number(_fx_parent, end, _dealt_amount(collider, dmg, end))
			else:
				FpsFx.impact(_fx_parent, end)
		FpsFx.tracer(_fx_parent, muzzle_pos, end)
		shot_fired.emit(muzzle_pos, end)
	if hit_any:
		hit_enemy.emit(killed_any)
		FpsFx.play(_fx_parent, FpsSfx.hit_marker(), -8.0)

## The damage the target really takes: shot damage x body zone x armour (same factors as take_damage).
func _dealt_amount(target: Object, dmg: float, hit_pos: Vector3) -> float:
	var armor := 1.0
	var d: Variant = target.get("def")
	if d is Dictionary:
		armor = float((d as Dictionary).get("armor", 1.0))
	var feet: Vector3 = (target as Node3D).global_position
	return dmg * armor * FpsFx.zone_mult(hit_pos, feet)

## Called by the enemy's bullets. Returns true if this hit killed the player.
func take_damage(amount: float, _hit_pos: Vector3) -> bool:
	if dead:
		return false
	amount *= float(def.get("armor", 1.0))
	amount *= FpsFx.zone_mult(_hit_pos, global_position)
	hp = maxf(hp - amount, 0.0)
	hp_changed.emit(hp, max_hp)
	damaged.emit()
	_shake = minf(_shake + clampf(amount / 25.0, 0.3, 1.0), 1.5)
	FpsFx.play(_fx_parent, FpsSfx.hurt(), -2.0)
	if hp <= 0.0:
		_die()
		return true
	return false

func _die() -> void:
	dead = true
	enabled = false
	_flash_light.light_energy = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "_cam_drop", (EYE_HEIGHT - 0.35) * FpsFx.unit, 0.6)
	tw.tween_property(self, "_cam_roll", deg_to_rad(65.0), 0.6)
	_view.visible = false
	died.emit()
