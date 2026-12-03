## fps_maps.gd
## Themed duel arenas, built from primitives (no extra assets needed):
##   1 باغ (garden)   2 تالار آینه (mirror hall)   3 بازار (bazaar)   4 حیاط کاخ (palace courtyard)
## Every layout is point-symmetric (each object is mirrored through the centre)
## so both fighters get the same cover. Spawns are at z = ±13 (see FpsArena).
class_name FpsMaps
extends RefCounted

const WALL_H := 6.0

# ── Environment (sky, ambient light, fog) per map ───────────────────────────
static func environment(map_id: int) -> Environment:
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	match map_id:
		1:   # garden: bright afternoon
			env.background_mode = Environment.BG_SKY
			env.sky = _sky(Color(0.35, 0.58, 0.85), Color(0.85, 0.9, 0.95), Color(0.35, 0.45, 0.3))
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_energy = 0.45
			env.fog_enabled = true
			env.fog_light_color = Color(0.8, 0.88, 0.9)
			env.fog_density = 0.004
		2:   # mirror hall: warm dark interior
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.05, 0.03, 0.03)
			env.ambient_light_color = Color(0.9, 0.7, 0.5)
			env.ambient_light_energy = 0.55
			env.glow_enabled = true
			env.glow_intensity = 0.6
		3:   # bazaar: dusty golden haze
			env.background_mode = Environment.BG_SKY
			env.sky = _sky(Color(0.75, 0.62, 0.42), Color(0.95, 0.78, 0.5), Color(0.5, 0.38, 0.25))
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_energy = 0.4
			env.fog_enabled = true
			env.fog_light_color = Color(0.9, 0.72, 0.48)
			env.fog_density = 0.012
		_:   # palace courtyard: sunset
			env.background_mode = Environment.BG_SKY
			env.sky = _sky(Color(0.28, 0.42, 0.7), Color(0.98, 0.6, 0.38), Color(0.4, 0.3, 0.28))
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_energy = 0.4
			env.fog_enabled = true
			env.fog_light_color = Color(0.95, 0.65, 0.5)
			env.fog_density = 0.006
	return env

static func _sky(top: Color, horizon: Color, ground: Color) -> Sky:
	var m := ProceduralSkyMaterial.new()
	m.sky_top_color = top
	m.sky_horizon_color = horizon
	m.ground_horizon_color = horizon
	m.ground_bottom_color = ground
	var sky := Sky.new()
	sky.sky_material = m
	return sky

# ── Public entry ────────────────────────────────────────────────────────────
static func build(arena: Node3D, map_id: int, half_x: float, half_z: float) -> void:
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	arena.add_child(sun)
	match map_id:
		1: _garden(arena, sun, half_x, half_z)
		2: _mirror_hall(arena, sun, half_x, half_z)
		3: _bazaar(arena, sun, half_x, half_z)
		_: _courtyard(arena, sun, half_x, half_z)

# ── Primitive helpers ───────────────────────────────────────────────────────
static func _mat(color: Color, rough: float = 0.9, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit
	return m

## Solid box with collision.
static func _box(arena: Node3D, pos: Vector3, size: Vector3, mat: Material, collide: bool = true) -> void:
	var holder: Node3D = StaticBody3D.new() if collide else Node3D.new()
	holder.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	holder.add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		holder.add_child(cs)
	arena.add_child(holder)

static func _cyl(arena: Node3D, pos: Vector3, radius: float, height: float, mat: Material, collide: bool = true) -> void:
	var holder: Node3D = StaticBody3D.new() if collide else Node3D.new()
	holder.position = pos + Vector3(0, height * 0.5, 0)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	mi.mesh = cm
	mi.material_override = mat
	holder.add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = radius
		sh.height = height
		cs.shape = sh
		holder.add_child(cs)
	arena.add_child(holder)

static func _ball(arena: Node3D, pos: Vector3, radius: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	arena.add_child(mi)

static func _light(arena: Node3D, pos: Vector3, color: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	arena.add_child(l)

## Floor and the four boundary walls.
static func _shell(arena: Node3D, hx: float, hz: float, floor_mat: Material, wall_mat: Material, wall_h: float = WALL_H) -> void:
	_box(arena, Vector3(0, -0.5, 0), Vector3(hx * 2.0, 1.0, hz * 2.0), floor_mat)
	_box(arena, Vector3(0, wall_h * 0.5, -hz - 0.5), Vector3(hx * 2.0 + 2.0, wall_h, 1.0), wall_mat)
	_box(arena, Vector3(0, wall_h * 0.5, hz + 0.5), Vector3(hx * 2.0 + 2.0, wall_h, 1.0), wall_mat)
	_box(arena, Vector3(-hx - 0.5, wall_h * 0.5, 0), Vector3(1.0, wall_h, hz * 2.0), wall_mat)
	_box(arena, Vector3(hx + 0.5, wall_h * 0.5, 0), Vector3(1.0, wall_h, hz * 2.0), wall_mat)

## Same box on both halves (point symmetry through the centre).
static func _box2(arena: Node3D, x: float, z: float, size: Vector3, mat: Material) -> void:
	_box(arena, Vector3(x, size.y * 0.5, z), size, mat)
	_box(arena, Vector3(-x, size.y * 0.5, -z), size, mat)

static func _cyl2(arena: Node3D, x: float, z: float, r: float, h: float, mat: Material) -> void:
	_cyl(arena, Vector3(x, 0, z), r, h, mat)
	_cyl(arena, Vector3(-x, 0, -z), r, h, mat)

# ── 1. Garden ───────────────────────────────────────────────────────────────
static func _garden(arena: Node3D, sun: DirectionalLight3D, hx: float, hz: float) -> void:
	sun.rotation_degrees = Vector3(-50, 40, 0)
	sun.light_energy = 0.7
	sun.light_color = Color(1.0, 0.96, 0.85)
	_shell(arena, hx, hz, _mat(Color(0.14, 0.3, 0.12), 1.0), _mat(Color(0.7, 0.62, 0.5)), 4.5)
	# stone path down the middle (decoration)
	_box(arena, Vector3(0, 0.01, 0), Vector3(3.0, 0.02, hz * 2.0 - 2.0), _mat(Color(0.5, 0.44, 0.34)), false)
	# hedges
	var hedge := _mat(Color(0.1, 0.32, 0.1), 1.0)
	_box2(arena, -7.0, -8.0, Vector3(6.0, 1.5, 1.3), hedge)
	_box2(arena, 8.0, -13.0, Vector3(1.3, 1.5, 6.0), hedge)
	_box2(arena, -11.0, -3.0, Vector3(1.3, 1.5, 5.0), hedge)
	_box2(arena, 5.0, -5.0, Vector3(3.5, 1.3, 1.3), hedge)
	# trees: trunk is cover, canopy is decoration
	var trunk := _mat(Color(0.35, 0.22, 0.12))
	var leaf := _mat(Color(0.12, 0.42, 0.14))
	for t in [Vector2(-4.0, -17.0), Vector2(12.0, -7.0), Vector2(-12.0, -11.0)]:
		for s in [1.0, -1.0]:
			_cyl(arena, Vector3(t.x * s, 0, t.y * s), 0.55, 3.2, trunk)
			_ball(arena, Vector3(t.x * s, 4.6, t.y * s), 2.3, leaf)
	# central fountain
	_cyl(arena, Vector3(0, 0, 0), 2.4, 0.9, _mat(Color(0.82, 0.78, 0.7), 0.6))
	_cyl(arena, Vector3(0, 0.88, 0), 2.0, 0.06, _mat(Color(0.2, 0.55, 0.8), 0.1, 0.0, 0.3), false)
	_cyl(arena, Vector3(0, 0.9, 0), 0.4, 1.4, _mat(Color(0.82, 0.78, 0.7), 0.6))

# ── 2. Mirror hall ──────────────────────────────────────────────────────────
static func _mirror_hall(arena: Node3D, sun: DirectionalLight3D, hx: float, hz: float) -> void:
	sun.light_energy = 0.0
	sun.shadow_enabled = false
	var marble := _mat(Color(0.7, 0.66, 0.6), 0.2, 0.1)
	var mirror := _mat(Color(0.6, 0.68, 0.75), 0.15, 0.35, 0.25)
	_shell(arena, hx, hz, marble, mirror, 6.5)
	# red carpet strip + gold border (decoration)
	_box(arena, Vector3(0, 0.012, 0), Vector3(4.5, 0.02, hz * 2.0 - 2.0), _mat(Color(0.5, 0.05, 0.08), 1.0), false)
	_box(arena, Vector3(0, 0.014, 0), Vector3(5.1, 0.015, hz * 2.0 - 1.6), _mat(Color(0.85, 0.65, 0.2), 0.3, 0.8), false)
	# columns in two rows
	var col := _mat(Color(0.92, 0.9, 0.85), 0.25, 0.1)
	var gold := _mat(Color(0.88, 0.68, 0.25), 0.25, 0.9)
	for z in [-18.0, -9.0]:
		for x in [-7.5, 7.5]:
			_cyl2(arena, x, z, 0.8, 6.0, col)
			_cyl2(arena, x, z, 1.0, 0.4, gold)
	# low marble benches and gilded tables
	_box2(arena, -3.5, -5.0, Vector3(2.6, 0.9, 1.0), gold)
	_box2(arena, 4.0, -12.5, Vector3(1.0, 1.0, 3.0), marble)
	_box2(arena, -11.0, -4.0, Vector3(1.2, 1.1, 3.0), marble)
	# chandeliers: glowing orbs with warm light
	for z in [-16.0, 0.0, 16.0]:
		for x in [-6.0, 6.0]:
			_ball(arena, Vector3(x, 5.2, z), 0.45, _mat(Color(1.0, 0.85, 0.55), 0.3, 0.0, 4.0))
			_light(arena, Vector3(x, 4.8, z), Color(1.0, 0.82, 0.55), 1.3, 18.0)

# ── 3. Bazaar ───────────────────────────────────────────────────────────────
static func _bazaar(arena: Node3D, sun: DirectionalLight3D, hx: float, hz: float) -> void:
	sun.rotation_degrees = Vector3(-42, 25, 0)
	sun.light_energy = 0.6
	sun.light_color = Color(1.0, 0.85, 0.6)
	_shell(arena, hx, hz, _mat(Color(0.38, 0.28, 0.18), 1.0), _mat(Color(0.5, 0.38, 0.26)), 5.5)
	var wood := _mat(Color(0.4, 0.25, 0.12))
	var crate := _mat(Color(0.5, 0.35, 0.18))
	var awn_red := _mat(Color(0.7, 0.12, 0.1))
	var awn_tq := _mat(Color(0.1, 0.55, 0.6))
	# stalls: table (cover) + awning on posts (decoration, above head height)
	var stalls := [Vector3(-7.0, 0, -8.0), Vector3(8.0, 0, -13.0), Vector3(-10.0, 0, -2.0)]
	for i in stalls.size():
		var p: Vector3 = stalls[i]
		for s in [1.0, -1.0]:
			var c := Vector3(p.x * s, 0, p.z * s)
			_box(arena, c + Vector3(0, 0.55, 0), Vector3(3.4, 1.1, 1.6), wood)
			for dx in [-1.6, 1.6]:
				_cyl(arena, c + Vector3(dx, 0, 0.7), 0.08, 3.0, wood, false)
			_box(arena, c + Vector3(0, 3.0, 0.2), Vector3(4.0, 0.12, 2.4), awn_red if i % 2 == 0 else awn_tq, false)
	# crates and barrels
	_box2(arena, 4.0, -5.0, Vector3(1.4, 1.4, 1.4), crate)
	_box2(arena, 5.5, -5.0, Vector3(1.4, 0.9, 1.4), crate)
	_box2(arena, 0.0, -15.0, Vector3(1.4, 2.2, 1.4), crate)
	_cyl2(arena, -3.0, -10.0, 0.6, 1.2, wood)
	_cyl2(arena, 11.0, -3.0, 0.6, 1.2, wood)
	# hanging carpets as thin walls
	_box2(arena, -2.0, -4.0, Vector3(3.0, 2.4, 0.2), _mat(Color(0.6, 0.12, 0.2)))
	_box2(arena, 12.0, -16.0, Vector3(0.2, 2.4, 3.5), _mat(Color(0.15, 0.3, 0.55)))
	_light(arena, Vector3(0, 5.0, -8.0), Color(1.0, 0.75, 0.45), 0.8, 20.0)
	_light(arena, Vector3(0, 5.0, 8.0), Color(1.0, 0.75, 0.45), 0.8, 20.0)

# ── 4. Palace courtyard ─────────────────────────────────────────────────────
static func _courtyard(arena: Node3D, sun: DirectionalLight3D, hx: float, hz: float) -> void:
	sun.rotation_degrees = Vector3(-22, 60, 0)
	sun.light_energy = 0.7
	sun.light_color = Color(1.0, 0.72, 0.5)
	var tile := _mat(Color(0.6, 0.54, 0.44), 0.7)
	var ivory := _mat(Color(0.7, 0.64, 0.54), 0.8)
	_shell(arena, hx, hz, tile, ivory, 7.0)
	# turquoise band along the walls (decoration)
	var tq := _mat(Color(0.08, 0.55, 0.6), 0.4, 0.2)
	_box(arena, Vector3(0, 3.0, -hz + 0.02), Vector3(hx * 2.0, 0.8, 0.06), tq, false)
	_box(arena, Vector3(0, 3.0, hz - 0.02), Vector3(hx * 2.0, 0.8, 0.06), tq, false)
	# long reflecting pool (shallow: walkable) with raised rims as cover
	_box(arena, Vector3(0, 0.012, 0), Vector3(6.0, 0.02, 22.0), _mat(Color(0.1, 0.32, 0.5), 0.1, 0.2, 0.15), false)
	var rim := _mat(Color(0.65, 0.6, 0.5), 0.6)
	_box(arena, Vector3(-3.3, 0.35, 0), Vector3(0.6, 0.7, 22.0), rim)
	_box(arena, Vector3(3.3, 0.35, 0), Vector3(0.6, 0.7, 22.0), rim)
	# turquoise columns
	var col := _mat(Color(0.1, 0.5, 0.55), 0.35, 0.3)
	var cap := _mat(Color(0.88, 0.68, 0.25), 0.3, 0.8)
	for z in [-18.0, -9.0]:
		_cyl2(arena, 9.5, z, 0.7, 6.0, col)
		_cyl2(arena, 9.5, z, 0.9, 0.35, cap)
	# stone benches / planters
	_box2(arena, 6.5, -4.0, Vector3(2.8, 0.9, 1.0), rim)
	_box2(arena, -7.0, -14.0, Vector3(1.0, 1.1, 3.4), rim)
	_box2(arena, 12.5, -10.0, Vector3(1.4, 1.2, 1.4), _mat(Color(0.3, 0.45, 0.25)))
