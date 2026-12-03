## qajar_pigeon.gd
## A small procedural pigeon: pecks, strolls, and now and then flutters to a new spot.

class_name QajarPigeon
extends Node3D

const GROUND := 0.0
var _zone: Callable                 # () -> Vector3 : random spot on the courtyard floor
var _state := 0                     # 0 idle, 1 walk, 2 fly
var _timer := 1.0
var _time := randf() * 10.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _prog := 0.0
var _dur := 1.0
var _body: Node3D
var _head: Node3D
var _wing_l: Node3D
var _wing_r: Node3D

func setup(zone: Callable, size: float = 2.0) -> void:
	_zone = zone
	scale = Vector3.ONE * size
	_build()
	position = _zone.call()
	rotation.y = randf() * TAU
	_timer = randf_range(0.5, 3.0)

func _m(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

func _part(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _build() -> void:
	var grey := _m(Color(0.52, 0.54, 0.60))
	var dark := _m(Color(0.30, 0.32, 0.38))
	var neck := _m(Color(0.20, 0.50, 0.48))
	var beak := _m(Color(0.85, 0.65, 0.40))
	var feet := _m(Color(0.75, 0.30, 0.30))
	_body = Node3D.new()
	_body.position = Vector3(0, 0.13, 0)
	add_child(_body)
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 10
	sph.rings = 5
	var b := _part(sph, grey, Vector3.ZERO, _body)
	b.scale = Vector3(0.12, 0.10, 0.19)          # body, long axis = Z (front = -Z)
	var n := _part(sph, neck, Vector3(0, 0.05, -0.10), _body)
	n.scale = Vector3(0.08, 0.09, 0.09)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.09, -0.14)
	_body.add_child(_head)
	var h := _part(sph, grey, Vector3.ZERO, _head)
	h.scale = Vector3(0.06, 0.06, 0.07)
	var bk := BoxMesh.new()
	bk.size = Vector3(0.015, 0.012, 0.04)
	_part(bk, beak, Vector3(0, -0.005, -0.055), _head)
	var tail := BoxMesh.new()
	tail.size = Vector3(0.07, 0.01, 0.10)
	var t := _part(tail, dark, Vector3(0, 0.0, 0.20), _body)
	t.rotation.x = deg_to_rad(-12.0)
	var wing := BoxMesh.new()
	wing.size = Vector3(0.10, 0.012, 0.17)
	_wing_l = Node3D.new(); _wing_l.position = Vector3(-0.065, 0.03, 0.02); _body.add_child(_wing_l)
	_wing_r = Node3D.new(); _wing_r.position = Vector3(0.065, 0.03, 0.02); _body.add_child(_wing_r)
	_part(wing, dark, Vector3(-0.05, 0, 0), _wing_l)
	_part(wing, dark, Vector3(0.05, 0, 0), _wing_r)
	var leg := CylinderMesh.new()
	leg.top_radius = 0.006; leg.bottom_radius = 0.006; leg.height = 0.09
	for sx in [-0.03, 0.03]:
		_part(leg, feet, Vector3(sx, -0.08, 0.0), _body)
	_fold_wings()

func _fold_wings() -> void:
	_wing_l.rotation.z = 0.8
	_wing_r.rotation.z = -0.8

func _process(delta: float) -> void:
	_time += delta
	match _state:
		0: _idle(delta)
		1: _walk(delta)
		2: _fly(delta)

func _idle(delta: float) -> void:
	# peck now and then
	var peck: float = maxf(0.0, sin(_time * 3.1)) * (1.0 if fmod(_time, 4.0) < 1.6 else 0.0)
	_head.rotation.x = peck * 0.9
	_body.rotation.x = peck * 0.25
	_timer -= delta
	if _timer <= 0.0:
		var r := randf()
		if r < 0.55:
			_start_walk()
		elif r < 0.8:
			_start_fly()
		else:
			_timer = randf_range(1.5, 4.0)

func _face(target: Vector3, delta: float) -> void:
	var d := target - position
	if Vector2(d.x, d.z).length() > 0.01:
		var want := atan2(-d.x, -d.z)
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * 8.0))

func _start_walk() -> void:
	_state = 1
	_to = position + Vector3(randf_range(-2.0, 2.0), 0, randf_range(-2.0, 2.0))
	var z: Vector3 = _zone.call()
	if absf(_to.x - z.x) > 6.0 or absf(_to.z - z.z) > 6.0:
		_to = z
	_to.y = GROUND

func _walk(delta: float) -> void:
	_face(_to, delta)
	var d := _to - position
	var step := 0.9 * delta
	if d.length() <= step:
		position = _to
		_state = 0
		_timer = randf_range(1.0, 4.0)
		return
	position += d.normalized() * step
	_head.rotation.x = sin(_time * 12.0) * 0.12       # head-bob while walking
	_body.rotation.x = 0.0

func _start_fly() -> void:
	_state = 2
	_from = position
	_to = _zone.call()
	_to.y = GROUND
	_prog = 0.0
	_dur = clampf(_from.distance_to(_to) / 4.0, 0.9, 3.0)

func _fly(delta: float) -> void:
	_prog += delta / _dur
	var t := clampf(_prog, 0.0, 1.0)
	var p := _from.lerp(_to, t)
	p.y = GROUND + sin(t * PI) * 2.2
	_face(_to, delta)
	position = p
	var flap := sin(_time * 30.0) * 0.9
	_wing_l.rotation.z = flap
	_wing_r.rotation.z = -flap
	_body.rotation.x = -0.25 * sin(t * PI)
	_head.rotation.x = 0.0
	if t >= 1.0:
		_state = 0
		_timer = randf_range(1.5, 5.0)
		_fold_wings()
		_body.rotation.x = 0.0
