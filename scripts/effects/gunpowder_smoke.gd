## gunpowder_smoke.gd
## Procedural black-powder smoke + sparks, replacing the old purple "spell" VFX.
## Fire-and-forget: GunpowderSmoke.spawn(parent, world_pos, scale, with_sound)

class_name GunpowderSmoke
extends RefCounted

const _HIT_SFX := "res://assets/sounds/hit.mp3"
const _DEATH_SFX := "res://assets/sounds/spell.mp3"

static var _soft_tex: Texture2D = null

static func _soft() -> Texture2D:
	if _soft_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_soft_tex = t
	return _soft_tex

static func _quad(mat_color: Color, additive: bool, fade: bool = false) -> QuadMesh:
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft()
	m.albedo_color = mat_color
	m.disable_receive_shadows = true
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if fade:
		# Particles close to the camera fade out so they never blot out the view.
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		m.distance_fade_min_distance = 0.8
		m.distance_fade_max_distance = 3.0
	q.material = m
	return q

## `size` ≈ 1.0 for a piece-death cloud; use ~0.25 for a bullet impact puff.
static var _active_smokes: int = 0
const MAX_SMOKES := 8

static func spawn(parent: Node, world_pos: Vector3, size: float = 1.0,
		with_sound: bool = false, sound_kind: int = 0, smoke_on: bool = true) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	# Never smoke up the screen: cap simultaneous clouds, skip anything right at the camera.
	var cam := parent.get_viewport().get_camera_3d() if parent.get_viewport() != null else null
	var near_cam := cam != null and cam.global_position.distance_to(world_pos) < 1.0
	if _active_smokes >= MAX_SMOKES or near_cam:
		smoke_on = false
	var cfg: Node = parent.get_node_or_null("/root/CameraConfig")
	var vfx_on: bool = cfg == null or cfg.get("vfx_enabled") != false
	var root := Node3D.new()
	root.position = (parent as Node3D).to_local(world_pos) if parent is Node3D else world_pos
	parent.add_child.call_deferred(root)

	if vfx_on and smoke_on:
		_active_smokes += 1
		# Grey-brown smoke cloud
		var smoke := CPUParticles3D.new()
		smoke.mesh = _quad(Color(0.72, 0.68, 0.62, 0.45), false, true)
		smoke.amount = int(clampf(16.0 * size, 3.0, 22.0))
		smoke.lifetime = 0.5 + 0.9 * size
		smoke.one_shot = true
		smoke.explosiveness = 0.9
		smoke.direction = Vector3.UP
		smoke.spread = 70.0
		smoke.initial_velocity_min = 0.3 * size
		smoke.initial_velocity_max = 1.1 * size
		smoke.gravity = Vector3(0, 0.25, 0)
		smoke.damping_min = 0.6
		smoke.damping_max = 1.2
		smoke.scale_amount_min = 0.6 * size
		smoke.scale_amount_max = 1.2 * size
		var sc := Curve.new()
		sc.add_point(Vector2(0, 0.35))
		sc.add_point(Vector2(1, 1.6))
		smoke.scale_amount_curve = sc
		var col := Gradient.new()
		col.set_color(0, Color(0.95, 0.9, 0.8, 0.85))
		col.set_color(1, Color(0.35, 0.33, 0.3, 0.0))
		smoke.color_ramp = col
		root.add_child(smoke)
		smoke.emitting = true
		parent.get_tree().create_timer(smoke.lifetime + 0.3).timeout.connect(func() -> void: _active_smokes = maxi(_active_smokes - 1, 0))
	if vfx_on:

		# Hot flash (short, additive)
		var flash := CPUParticles3D.new()
		flash.mesh = _quad(Color(1.0, 0.75, 0.35, 1.0), true, true)
		flash.amount = 4
		flash.lifetime = 0.16
		flash.one_shot = true
		flash.explosiveness = 1.0
		flash.spread = 180.0
		flash.initial_velocity_min = 0.0
		flash.initial_velocity_max = 0.3 * size
		flash.scale_amount_min = 0.5 * size
		flash.scale_amount_max = 0.8 * size
		root.add_child(flash)
		flash.emitting = true

		# Sparks / embers
		var sparks := CPUParticles3D.new()
		sparks.mesh = _quad(Color(1.0, 0.7, 0.25, 1.0), true, true)
		sparks.amount = int(clampf(14.0 * size, 4.0, 24.0))
		sparks.lifetime = 0.6
		sparks.one_shot = true
		sparks.explosiveness = 1.0
		sparks.spread = 180.0
		sparks.initial_velocity_min = 1.5 * size
		sparks.initial_velocity_max = 3.5 * size
		sparks.gravity = Vector3(0, -6, 0)
		sparks.scale_amount_min = 0.03 * size
		sparks.scale_amount_max = 0.07 * size
		root.add_child(sparks)
		sparks.emitting = true

	if with_sound:
		var path := _DEATH_SFX if sound_kind == 1 else _HIT_SFX
		if ResourceLoader.exists(path):
			var p := AudioStreamPlayer3D.new()
			p.stream = load(path) as AudioStream
			p.bus = &"SFX"
			p.volume_db = -3.0
			p.autoplay = true
			root.add_child(p)

	var tree := parent.get_tree()
	tree.create_timer(3.0).timeout.connect(func() -> void:
		if is_instance_valid(root):
			root.queue_free())
