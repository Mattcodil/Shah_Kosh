## qajar_environment.gd
## A Qajar-era Persian courtyard built entirely in code, replacing the old
## terrain model. Place it at the board centre; everything is laid out around
## the origin (the board sits in the middle, y = 0 is the board surface).
##
## Contents: patterned tile floor, four walls with pointed-arch niches,
## two reflecting pools, cypress trees, lantern posts with warm lights and
## four corner towers with turquoise domes.
##
## Usage:
##   var env := QajarEnvironment.new()
##   add_child(env)
##   env.position = board_center
##
## `quality`: 0 = low (few lights, no shadows), 1 = normal, 2 = high.

extends Node3D

@export_range(0, 2) var quality: int = 1

const HALF := 26.0              # half size of the courtyard floor
const WALL_H := 9.0
const WALL_T := 1.2
const FLOOR_Y := -0.18          # just below the board's table surface

const C_TURQUOISE := Color(0.10, 0.62, 0.64)
const C_TURQUOISE_DARK := Color(0.05, 0.30, 0.40)
const C_CREAM := Color(0.93, 0.86, 0.70)
const C_BRICK := Color(0.62, 0.38, 0.27)
const C_BRICK_DARK := Color(0.46, 0.27, 0.20)
const C_GOLD := Color(0.85, 0.66, 0.22)
const C_NAVY := Color(0.07, 0.12, 0.30)

var _mats: Dictionary = {}

func _ready() -> void:
	_build_ground()
	_build_floor()
	_build_walls()
	_build_towers()
	_build_pools()
	_build_trees()
	_build_lanterns()

# ── Helpers ────────────────────────────────────────────────────────────────
func _mat(color: Color, rough: float = 0.85, metallic: float = 0.0,
		emission: float = 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s_%s" % [color.to_html(), rough, metallic, emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m

func _add_mesh(parent: Node, mesh: Mesh, mat: Material, pos: Vector3,
		cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _box(parent: Node, pos: Vector3, size: Vector3, mat: Material,
		cast_shadow: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _add_mesh(parent, bm, mat, pos, cast_shadow)

func _cylinder(parent: Node, pos: Vector3, r_top: float, r_bottom: float,
		height: float, mat: Material, segments: int = 24) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bottom
	cm.height = height
	cm.radial_segments = segments
	cm.rings = 1
	return _add_mesh(parent, cm, mat, pos)

# ── Procedural tile texture ────────────────────────────────────────────────
## Cream tile with a turquoise diamond, gold line, navy corners and thin grout.
func _make_tile_texture() -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in range(size):
		for x in range(size):
			var u := float(x) / float(size)
			var v := float(y) / float(size)
			var d := absf(u - 0.5) + absf(v - 0.5)       # diamond distance
			var col := C_CREAM
			if d < 0.14:
				col = C_TURQUOISE_DARK
			elif d < 0.26:
				col = C_TURQUOISE
			elif d < 0.30:
				col = C_GOLD
			elif d > 0.78:
				col = C_NAVY                              # corner triangles
			elif d > 0.70:
				col = C_TURQUOISE
			# Tiny eight-petal sparkle in the centre.
			var cx := u - 0.5
			var cy := v - 0.5
			var ang := atan2(cy, cx)
			var rad := sqrt(cx * cx + cy * cy)
			if rad < 0.07 + 0.025 * cos(ang * 8.0):
				col = C_CREAM
			# Grout lines on the tile border.
			if x < 2 or y < 2:
				col = col.darkened(0.45)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ── Ground + floor ─────────────────────────────────────────────────────────
func _build_ground() -> void:
	# Far dusty ground so the horizon is never empty.
	var pm := PlaneMesh.new()
	pm.size = Vector2(400.0, 400.0)
	_add_mesh(self, pm, _mat(Color(0.52, 0.40, 0.30), 1.0), Vector3(0, FLOOR_Y - 0.12, 0), false)

func _build_floor() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(HALF * 2.0, HALF * 2.0)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_tile_texture()
	m.uv1_scale = Vector3(HALF * 2.0 / 4.0, HALF * 2.0 / 4.0, 1.0)   # one tile = 4 units
	m.roughness = 0.55
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_add_mesh(self, pm, m, Vector3(0, FLOOR_Y, 0), false)

# ── Walls with pointed-arch niches ─────────────────────────────────────────
## Pointed-arch outline (width w, straight height h1, arc radius r), facing +Z.
## The outline is convex, so a fan from the bottom centre triangulates it.
func _arch_mesh(w: float, h1: float, r: float) -> ArrayMesh:
	var half := w * 0.5
	var cx := -half + r                        # centre of the left arc
	var dx := 0.0 - cx
	var apex_y := h1 + sqrt(maxf(r * r - dx * dx, 0.0001))
	var a_start := PI                          # left spring point
	var a_end := atan2(apex_y - h1, dx)        # apex
	var pts: Array[Vector2] = []
	pts.append(Vector2(-half, 0.0))
	var steps := 14
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var a := lerpf(a_start, a_end, t)
		pts.append(Vector2(cx + r * cos(a), h1 + r * sin(a)))
	# Mirror for the right side (skip the duplicated apex).
	for i in range(steps - 1, -1, -1):
		var p := pts[1 + i]
		pts.append(Vector2(-p.x, p.y))
	pts.append(Vector2(half, 0.0))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3(0, 0, 1))
	var centre := Vector2(0.0, 0.0)
	for i in range(pts.size()):
		var p0 := pts[i]
		var p1 := pts[(i + 1) % pts.size()]
		# Counter-clockwise when seen from +Z.
		st.set_uv(Vector2(centre.x / w + 0.5, 1.0 - centre.y / apex_y))
		st.add_vertex(Vector3(centre.x, centre.y, 0.0))
		st.set_uv(Vector2(p0.x / w + 0.5, 1.0 - p0.y / apex_y))
		st.add_vertex(Vector3(p0.x, p0.y, 0.0))
		st.set_uv(Vector2(p1.x / w + 0.5, 1.0 - p1.y / apex_y))
		st.add_vertex(Vector3(p1.x, p1.y, 0.0))
	return st.commit()

func _build_walls() -> void:
	var brick := _mat(C_BRICK, 0.95)
	var brick_dark := _mat(C_BRICK_DARK, 0.95)
	var cream := _mat(C_CREAM, 0.7)
	var turq := _mat(C_TURQUOISE, 0.35)
	var navy := _mat(C_NAVY, 0.6)
	var gold := _mat(C_GOLD, 0.3, 0.8)
	var frame_mesh := _arch_mesh(5.4, 3.0, 4.4)
	var inner_mesh := _arch_mesh(4.6, 2.7, 3.7)
	var niche_mesh := _arch_mesh(3.4, 2.2, 2.7)

	for side in range(4):
		var wall := Node3D.new()
		wall.rotation.y = side * PI * 0.5
		add_child(wall)
		# Wall body, facing the board (+Z faces inward after the rotation below).
		wall.position = Vector3.ZERO
		var d := HALF + WALL_T * 0.5
		var body := Node3D.new()
		body.position = Vector3(0, 0, -d)         # the wall stands at -Z, faces +Z
		wall.add_child(body)

		_box(body, Vector3(0, WALL_H * 0.5 + FLOOR_Y, 0),
				Vector3(HALF * 2.0 + WALL_T * 2.0, WALL_H, WALL_T), brick)
		# Plinth and cornice bands.
		_box(body, Vector3(0, FLOOR_Y + 0.4, WALL_T * 0.5 + 0.1),
				Vector3(HALF * 2.0 + WALL_T * 2.0, 0.8, 0.3), brick_dark)
		_box(body, Vector3(0, WALL_H + FLOOR_Y - 0.5, WALL_T * 0.5 + 0.1),
				Vector3(HALF * 2.0 + WALL_T * 2.0, 0.5, 0.3), navy)
		_box(body, Vector3(0, WALL_H + FLOOR_Y + 0.15, 0),
				Vector3(HALF * 2.0 + WALL_T * 2.0 + 0.4, 0.3, WALL_T + 0.4), gold, false)
		# Crenellated parapet.
		var merlons := 26
		for i in range(merlons):
			var x := -HALF + (float(i) + 0.5) * (HALF * 2.0 / float(merlons))
			_box(body, Vector3(x, WALL_H + FLOOR_Y + 0.75, 0),
					Vector3(1.1, 1.0, WALL_T * 0.6), brick_dark, false)

		# Arch bays: cream frame -> turquoise tile -> deep niche.
		var bays := [-16.0, -8.0, 0.0, 8.0, 16.0]
		for bx in bays:
			var z := WALL_T * 0.5 + 0.02
			var y := FLOOR_Y + 0.8
			var f := _add_mesh(body, frame_mesh, cream, Vector3(bx, y, z), false)
			f.position.z = z
			var i2 := _add_mesh(body, inner_mesh, turq, Vector3(bx, y, z + 0.02), false)
			i2.position.z = z + 0.02
			var n := _add_mesh(body, niche_mesh, navy, Vector3(bx, y, z + 0.04), false)
			n.position.z = z + 0.04
			# Small gold boss at the niche apex.
			var boss := SphereMesh.new()
			boss.radius = 0.22
			boss.height = 0.44
			_add_mesh(body, boss, gold, Vector3(bx, y + 4.5, z + 0.1), false)

# ── Corner towers ──────────────────────────────────────────────────────────
func _build_towers() -> void:
	var brick := _mat(C_BRICK, 0.9)
	var brick_dark := _mat(C_BRICK_DARK, 0.9)
	var dome_mat := _mat(C_TURQUOISE, 0.3, 0.2)
	var gold := _mat(C_GOLD, 0.25, 0.9)
	var cream := _mat(C_CREAM, 0.7)
	var h := 15.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var t := Node3D.new()
			t.position = Vector3(sx * (HALF + 0.6), FLOOR_Y, sz * (HALF + 0.6))
			add_child(t)
			_cylinder(t, Vector3(0, 0.6, 0), 2.7, 3.0, 1.2, brick_dark, 20)
			_cylinder(t, Vector3(0, h * 0.5 + 1.2, 0), 2.2, 2.5, h, brick, 20)
			_cylinder(t, Vector3(0, h + 1.5, 0), 2.7, 2.4, 0.6, cream, 20)
			# Turquoise tile band.
			_cylinder(t, Vector3(0, h * 0.62, 0), 2.32, 2.34, 1.4, _mat(C_TURQUOISE, 0.35), 20)
			# Balcony ring + dome.
			_cylinder(t, Vector3(0, h + 1.9, 0), 2.9, 2.9, 0.25, gold, 20)
			var dome := SphereMesh.new()
			dome.radius = 2.3
			dome.height = 4.6
			dome.radial_segments = 24
			dome.rings = 12
			var dm := _add_mesh(t, dome, dome_mat, Vector3(0, h + 2.1, 0))
			dm.scale = Vector3(1.0, 1.25, 1.0)
			# Gold finial.
			_cylinder(t, Vector3(0, h + 5.6, 0), 0.04, 0.12, 1.4, gold, 8)
			var ball := SphereMesh.new()
			ball.radius = 0.2
			ball.height = 0.4
			_add_mesh(t, ball, gold, Vector3(0, h + 6.4, 0), false)

# ── Pools ──────────────────────────────────────────────────────────────────
func _build_pools() -> void:
	var stone := _mat(Color(0.82, 0.77, 0.66), 0.7)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.08, 0.50, 0.58)
	water.roughness = 0.05
	water.metallic = 0.35
	water.emission_enabled = true
	water.emission = Color(0.04, 0.30, 0.36)
	water.emission_energy_multiplier = 0.5
	for sx in [-1.0, 1.0]:
		var c := Vector3(sx * 15.5, FLOOR_Y, 0.0)
		var w := 7.0
		var l := 20.0
		var b := 0.5   # border thickness
		var hgt := 0.25
		# Four border slabs.
		_box(self, c + Vector3(0, hgt * 0.5, -(l * 0.5 + b * 0.5)), Vector3(w + b * 2.0, hgt, b), stone, false)
		_box(self, c + Vector3(0, hgt * 0.5, (l * 0.5 + b * 0.5)), Vector3(w + b * 2.0, hgt, b), stone, false)
		_box(self, c + Vector3(-(w * 0.5 + b * 0.5), hgt * 0.5, 0), Vector3(b, hgt, l), stone, false)
		_box(self, c + Vector3((w * 0.5 + b * 0.5), hgt * 0.5, 0), Vector3(b, hgt, l), stone, false)
		var pm := PlaneMesh.new()
		pm.size = Vector2(w, l)
		_add_mesh(self, pm, water, c + Vector3(0, 0.12, 0), false)
		# Small central fountain bowl.
		_cylinder(self, c + Vector3(0, 0.3, 0), 0.9, 1.1, 0.5, stone, 16)
		_cylinder(self, c + Vector3(0, 0.75, 0), 0.3, 0.3, 0.5, _mat(C_TURQUOISE, 0.4), 12)

# ── Cypress trees ──────────────────────────────────────────────────────────
func _build_trees() -> void:
	var leaf := _mat(Color(0.07, 0.24, 0.13), 0.95)
	var trunk := _mat(Color(0.28, 0.18, 0.10), 0.95)
	var spots: Array[Vector2] = []
	var zs: Array[float] = [-9.0, 9.0]
	if quality > 0:
		zs = [-9.0, 9.0, -21.0, 21.0]
	for sx in [-1.0, 1.0]:
		for z in zs:
			spots.append(Vector2(sx * 22.5, z))
	for p in spots:
		var t := Node3D.new()
		t.position = Vector3(p.x, FLOOR_Y, p.y)
		add_child(t)
		_cylinder(t, Vector3(0, 0.4, 0), 0.18, 0.25, 0.8, trunk, 8)
		var tiers := 3
		for i in range(tiers):
			var r := 1.25 - float(i) * 0.25
			_cylinder(t, Vector3(0, 1.9 + float(i) * 1.7, 0), 0.05, r, 2.6, leaf, 10)

# ── Lanterns ───────────────────────────────────────────────────────────────
func _build_lanterns() -> void:
	var post_mat := _mat(C_BRICK_DARK, 0.6, 0.3)
	var glass := _mat(Color(1.0, 0.72, 0.35), 0.2, 0.0, 3.0)
	var gold := _mat(C_GOLD, 0.3, 0.8)
	var spots: Array[Vector3] = [
		Vector3(-9.0, 0, -9.0), Vector3(9.0, 0, -9.0),
		Vector3(-9.0, 0, 9.0), Vector3(9.0, 0, 9.0),
		Vector3(0.0, 0, -16.0), Vector3(0.0, 0, 16.0),
		Vector3(-16.0, 0, 0.0), Vector3(16.0, 0, 0.0),
	]
	var light_count := 8
	match quality:
		0: light_count = 4
		1: light_count = 6
		_: light_count = 8
	for i in range(spots.size()):
		var s := spots[i]
		var post := Node3D.new()
		post.position = Vector3(s.x, FLOOR_Y, s.z)
		add_child(post)
		_cylinder(post, Vector3(0, 0.15, 0), 0.4, 0.45, 0.3, post_mat, 10)
		_cylinder(post, Vector3(0, 1.8, 0), 0.07, 0.12, 3.4, post_mat, 8)
		_cylinder(post, Vector3(0, 3.5, 0), 0.3, 0.22, 0.12, gold, 10)
		var lamp := SphereMesh.new()
		lamp.radius = 0.28
		lamp.height = 0.56
		_add_mesh(post, lamp, glass, Vector3(0, 3.85, 0), false)
		_cylinder(post, Vector3(0, 4.25, 0), 0.02, 0.26, 0.3, gold, 10)
		if i < light_count:
			var light := OmniLight3D.new()
			light.position = Vector3(0, 3.85, 0)
			light.light_color = Color(1.0, 0.72, 0.42)
			light.light_energy = 1.1
			light.omni_range = 13.0
			light.omni_attenuation = 1.4
			light.shadow_enabled = quality >= 2 and i < 4
			post.add_child(light)
