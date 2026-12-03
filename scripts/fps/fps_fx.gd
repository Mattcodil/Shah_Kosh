## fps_fx.gd
## Small static helpers shared by the player and the enemy: aim spread,
## tracers, impact sparks and one-shot sounds.

class_name FpsFx
extends RefCounted

## World scale of the current duel: 1.0 in the stand-alone arena (metres), 0.5 when the
## duel is fought on the chess board itself (pieces are about half human size).
static var unit: float = 1.0

## Hitboxes by height above the feet (in units): legs, torso, head.
const LEG_ZONE_U := 0.55         # below this height is the legs
const HEAD_ZONE_U := 1.0         # at or above this height is the head
const LEG_MULT := 0.5            # legs take half damage
const HEAD_MULT := 1.6           # head takes extra damage

## Damage multiplier for a hit at `hit_pos` on a duelist whose feet are at `feet`.
## Used by every duelist type (AI enemy, second player, LAN puppet), so the zones work the same everywhere.
static func zone_mult(hit_pos: Vector3, feet: Vector3) -> float:
	var h := (hit_pos.y - feet.y) / maxf(unit, 0.001)
	var m := 1.0
	if h >= HEAD_ZONE_U:
		m = HEAD_MULT
	elif h < LEG_ZONE_U:
		m = LEG_MULT
	return m

## Random direction inside a cone of `half_angle_deg` around `dir`.
static var _last_muzzle_ms: int = 0

static func cone_dir(dir: Vector3, half_angle_deg: float) -> Vector3:
	var b := dir.normalized()
	if half_angle_deg <= 0.0:
		return b
	var r := tan(deg_to_rad(half_angle_deg)) * sqrt(randf())
	var th := randf() * TAU
	var up := Vector3.UP
	if absf(b.dot(up)) > 0.99:
		up = Vector3.RIGHT
	var right := b.cross(up).normalized()
	var u := right.cross(b).normalized()
	return (b + right * (cos(th) * r) + u * (sin(th) * r)).normalized()

## Damage multiplier by distance: full inside `range_eff`, fading to 35% at 2x.
static func falloff(dist: float, range_eff: float) -> float:
	if range_eff <= 0.0:
		return 1.0
	return clampf(1.0 - (dist - range_eff) / range_eff, 0.35, 1.0)

static func tracer(parent: Node, from: Vector3, to: Vector3, color: Color = Color(1.0, 0.85, 0.4)) -> void:
	var dist := from.distance_to(to)
	if dist < 0.1 or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	# Muzzle smoke (one puff per volley, not per pellet)
	var now := Time.get_ticks_msec()
	if now - _last_muzzle_ms > 60:
		_last_muzzle_ms = now
		GunpowderSmoke.spawn(parent, from, 0.14 * unit * 2.0, false, 0, false)
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.006 * unit
	mesh.bottom_radius = 0.006 * unit
	mesh.height = dist
	mesh.radial_segments = 4
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	# Cylinder axis is Y: place at the midpoint and rotate Y onto the shot direction.
	var dir := (to - from).normalized()
	var mid := (from + to) * 0.5
	var up := Vector3.UP
	if absf(dir.dot(up)) > 0.99:
		up = Vector3.RIGHT
	var x := up.cross(dir).normalized()
	var z := x.cross(dir).normalized()
	mi.global_transform = Transform3D(Basis(x, dir, z), mid)
	# Timer as a child of the mesh: if the mesh is freed first, the timer goes with it,
	# so no callback runs against a dead node.
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.05
	mi.add_child(timer)
	timer.timeout.connect(mi.queue_free)
	timer.start()

static func impact(parent: Node, pos: Vector3, color: Color = Color(1.0, 0.8, 0.4)) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.07 * unit
	mesh.height = 0.14 * unit
	mesh.radial_segments = 8
	mesh.rings = 4
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	GunpowderSmoke.spawn(parent, pos, 0.18 * unit * 2.0)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ZERO, 0.18)
	tw.tween_callback(mi.queue_free)

## Fire-and-forget sound. Pass `pos` for positional 3D audio, otherwise it is 2D.
static func play(parent: Node, stream: AudioStream, volume_db: float = 0.0,
		pos: Variant = null) -> void:
	if stream == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	if pos is Vector3:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = stream
		p3.volume_db = volume_db
		p3.unit_size = 10.0 * unit
		p3.bus = "SFX"
		parent.add_child(p3)
		p3.global_position = pos
		p3.finished.connect(p3.queue_free)
		p3.play()
	else:
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.volume_db = volume_db
		p.bus = "SFX"
		parent.add_child(p)
		p.finished.connect(p.queue_free)
		p.play()

## Floating damage number that rises and fades at the point of impact.
static func damage_number(parent: Node, pos: Vector3, amount: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var l := Label3D.new()
	l.text = FaText.digits(int(round(amount)))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0012
	l.font_size = 46
	if ResourceLoader.exists("res://assets/fonts/Vazirmatn-Bold.ttf"):
		l.font = load("res://assets/fonts/Vazirmatn-Bold.ttf") as Font
	l.outline_size = 12
	l.modulate = Color(1.0, 0.85, 0.35)
	parent.add_child(l)
	l.global_position = pos + Vector3(0, 0.15 * unit, 0)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position:y", pos.y + 0.9 * unit, 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.chain().tween_callback(l.queue_free)
