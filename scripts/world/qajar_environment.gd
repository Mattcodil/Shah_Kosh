## qajar_environment.gd
## Procedurally built Qajar-era courtyard (hayat) that surrounds the chess board:
## tiled floor, a Persian rug on a stepped dais, two reflecting pools, an arcade of
## pointed arches along all four sides, a grand iwan at each end, corner minarets
## with turquoise domes, cypress trees and oil lamps. No external assets needed
## except the star-tile texture used for the walls.
##
## Usage: add_child(QajarEnvironment.new())  (GameController does this in _ready)

class_name QajarEnvironment
extends Node3D

const FLOOR_Y := -0.5
const HALF := 30.0               # courtyard half size (square)
const ARCADE := 24.0             # arcade distance from the centre
const WALL_H := 10.0

const CREAM := Color(0.86, 0.78, 0.62)
const PLASTER := Color(0.80, 0.68, 0.50)
const TURQ := Color(0.07, 0.52, 0.56)
const TURQ_DEEP := Color(0.03, 0.22, 0.30)
const GOLD := Color(0.92, 0.70, 0.22)
const BRICK := Color(0.52, 0.30, 0.20)
const WOOD := Color(0.24, 0.12, 0.07)

const TILE_TEX_PATH := "res://assets/textures/qajar/qajar_bg.png"

var _mats: Dictionary = {}
var _tile_tex: Texture2D = null
var _lights: Array = []              # [OmniLight3D, base_energy] — brighter at night
var _sun: DirectionalLight3D = null
var _env: Environment = null
var _time_mode: int = 0              # 0 dusk, 1 day, 2 night, 3 auto cycle
var _phase: float = 0.5              # 0 dawn · .25 day · .5 dusk · .75 night
const CYCLE_SECONDS := 480.0
const PEDESTAL_H := 1.0
const DUEL_LIMIT := 23.0            # half-size of the playable duel area (inside the arcade)

func _ready() -> void:
	name = "QajarEnvironment"
	if ResourceLoader.exists(TILE_TEX_PATH):
		_tile_tex = load(TILE_TEX_PATH) as Texture2D
	_build_floor()
	_build_dais_and_rug()
	_build_pools()
	_build_arcades()
	_build_iwans()
	_build_towers()
	_build_trees()
	_build_lamps()
	_build_life()

# ── Material / mesh helpers ───────────────────────────────────────────────
func _mat(key: String, color: Color, rough: float = 0.85, metal: float = 0.0,
		tex: Texture2D = null, uv: Vector3 = Vector3.ONE, emit: float = 0.0) -> StandardMaterial3D:
	var k := "%s_%s" % [key, str(uv)]
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = uv
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit
	_mats[k] = m
	return m

func _box(pos: Vector3, size: Vector3, m: Material, parent: Node = self, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _cyl(pos: Vector3, r_top: float, r_bot: float, h: float, m: Material, parent: Node = self,
		segs: int = 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func _sphere(pos: Vector3, r: float, sy: float, m: Material, parent: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 24
	sm.rings = 12
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.scale = Vector3(1.0, sy, 1.0)
	parent.add_child(mi)
	return mi

# ── Procedural textures ───────────────────────────────────────────────────
static func make_floor_texture() -> Texture2D:
	# Cream and turquoise square tiles with a thin gold grout line and a small
	# eight-point star in each turquoise tile.
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var cream := Color(0.82, 0.74, 0.58)
	var turq := Color(0.06, 0.40, 0.46)
	var gold := Color(0.70, 0.52, 0.18)
	var half := n / 2
	for y in range(n):
		for x in range(n):
			var tx := x / half
			var ty := y / half
			var base := cream if (tx + ty) % 2 == 0 else turq
			var lx := float(x % half) / float(half) - 0.5
			var ly := float(y % half) / float(half) - 0.5
			var edge := maxf(absf(lx), absf(ly))
			var c := base
			if edge > 0.465:
				c = gold
			elif edge > 0.43:
				c = base.darkened(0.25)
			else:
				var r := sqrt(lx * lx + ly * ly)
				var a := atan2(ly, lx)
				var star := 0.20 + 0.10 * absf(cos(a * 4.0))
				if r < star and r > star - 0.035:
					c = gold if base == turq else turq
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func make_rug_texture() -> Texture2D:
	# Persian rug: deep red field, ivory medallion, turquoise and gold border bands.
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var red := Color(0.46, 0.07, 0.09)
	var red2 := Color(0.60, 0.12, 0.12)
	var ivory := Color(0.90, 0.82, 0.62)
	var blue := Color(0.06, 0.18, 0.34)
	var turq := Color(0.08, 0.50, 0.54)
	var gold := Color(0.86, 0.66, 0.22)
	for y in range(n):
		for x in range(n):
			var u := (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var e := maxf(absf(u), absf(v))
			var r := sqrt(u * u + v * v)
			var c := red
			if e > 0.94:
				c = blue
			elif e > 0.90:
				c = gold
			elif e > 0.74:
				# main border: blue with a repeating turquoise lozenge
				c = blue
				var t := (u if absf(v) > absf(u) else v) * 14.0
				var lz := absf(fmod(absf(t), 1.0) - 0.5)
				var mid := (e - 0.74) / 0.16
				if absf(mid - 0.5) + lz < 0.42:
					c = turq if int(floorf(absf(t))) % 2 == 0 else ivory
			elif e > 0.70:
				c = gold
			else:
				# field with a lattice of small diamonds
				var d1 := fmod(absf(u * 9.0) + absf(v * 9.0), 1.0)
				c = red2 if d1 < 0.25 else red
				# central medallion: concentric star
				var a := atan2(v, u)
				var star := 0.34 + 0.07 * cos(a * 8.0)
				if r < star:
					c = ivory
					if r < star - 0.04:
						c = blue
					if r < star - 0.10:
						c = turq
					if r < star - 0.17:
						c = gold
					if r < 0.05:
						c = red
				elif r < star + 0.025:
					c = gold
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ── Ground, dais, rug, pools ─────────────────────────────────────────────
func _build_floor() -> void:
	var tex := make_floor_texture()
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HALF * 2.0, HALF * 2.0)
	plane.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_scale = Vector3(HALF * 2.0 / 2.0, HALF * 2.0 / 2.0, 1.0)
	m.roughness = 0.55
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	plane.material_override = m
	plane.position = Vector3(0, FLOOR_Y, 0)
	add_child(plane)
	# Ground beyond the walls so the horizon is never empty
	var ground := MeshInstance3D.new()
	var gm := PlaneMesh.new()
	gm.size = Vector2(400, 400)
	ground.mesh = gm
	ground.material_override = _mat("ground", Color(0.30, 0.22, 0.14), 1.0)
	ground.position = Vector3(0, FLOOR_Y - 0.05, 0)
	add_child(ground)

func _build_dais_and_rug() -> void:
	# Two low steps under the board, topped by a rug.
	_box(Vector3(0, FLOOR_Y + 0.095, 0), Vector3(17.0, 0.19, 17.0), _mat("step", Color(0.62, 0.50, 0.34), 0.6))
	_box(Vector3(0, FLOOR_Y + 0.19, 0), Vector3(15.4, 0.19, 15.4), _mat("step2", Color(0.50, 0.38, 0.26), 0.6))
	var rug := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(14.6, 14.6)
	rug.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = make_rug_texture()
	m.roughness = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	rug.material_override = m
	rug.position = Vector3(0, FLOOR_Y + 0.383, 0)
	add_child(rug)

func _build_pools() -> void:
	for sx in [-1.0, 1.0]:
		var cx: float = sx * 14.5
		_box(Vector3(cx, FLOOR_Y + 0.06, 0), Vector3(5.0, 0.12, 30.0), _mat("poolrim", Color(0.66, 0.56, 0.40), 0.5))
		var water := _box(Vector3(cx, FLOOR_Y + 0.125, 0), Vector3(3.8, 0.02, 28.8),
				_mat("water", Color(0.03, 0.30, 0.42), 0.08, 0.35), self, false)
		water.name = "Water"
		# gold edge line
		_box(Vector3(cx, FLOOR_Y + 0.13, 0), Vector3(4.1, 0.01, 29.1), _mat("goldline", GOLD, 0.4, 0.3), self, false)
		water.position.y += 0.012

# ── Arcades (pointed arches on columns) ──────────────────────────────────
## Two-centred pointed arch ring as a real mesh. `w` = clear width, `spring` = height of
## the springing line, `rise` = extra height of the apex, `t` = ring thickness, `d` = depth.
func _arch_mesh(w: float, rise: float, t: float, d: float) -> ArrayMesh:
	var hw := w * 0.5
	var steps := 14
	# Pointed arch: centres on the springing line at +/- offset
	var off := hw * 0.35
	var R := hw + off
	# explicit construction: left arc centred at (+off, 0), right arc centred at (-off, 0)
	var left: Array[Vector2] = []
	var right: Array[Vector2] = []
	var apex_ang := acos(clampf(off / R, -1.0, 1.0))      # angle of apex from the x axis (left arc)
	for i in range(steps + 1):
		var k := float(i) / float(steps)
		var ang := lerpf(PI, apex_ang, k)
		left.append(Vector2(off + R * cos(ang), R * sin(ang)))
	for i in range(steps + 1):
		var k := float(i) / float(steps)
		var ang := lerpf(0.0, PI - apex_ang, k)
		right.append(Vector2(-off + R * cos(ang), R * sin(ang)))
	# scale heights so that the apex rises exactly `rise`
	var apex_h := left[steps].y
	var sy := rise / maxf(apex_h, 0.001)
	var pts_outer: Array[Vector2] = []
	var pts_inner: Array[Vector2] = []
	var path: Array[Vector2] = []
	for p in left:
		path.append(Vector2(p.x, p.y * sy))
	for i in range(right.size() - 2, -1, -1):
		var p2 := right[i]
		path.append(Vector2(p2.x, p2.y * sy))
	# build offset ring
	for i in range(path.size()):
		var p := path[i]
		var prev := path[maxi(i - 1, 0)]
		var next := path[mini(i + 1, path.size() - 1)]
		var tan := (next - prev).normalized()
		var nor := Vector2(-tan.y, tan.x)
		if nor.y < 0.0 and p.y > 0.3:
			nor = -nor
		pts_inner.append(p)
		pts_outer.append(p + nor * t)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zf := d * 0.5
	var zb := -d * 0.5
	for i in range(path.size() - 1):
		var i0 := pts_inner[i]
		var i1 := pts_inner[i + 1]
		var o0 := pts_outer[i]
		var o1 := pts_outer[i + 1]
		# front
		_tri(st, Vector3(i0.x, i0.y, zf), Vector3(o0.x, o0.y, zf), Vector3(o1.x, o1.y, zf))
		_tri(st, Vector3(i0.x, i0.y, zf), Vector3(o1.x, o1.y, zf), Vector3(i1.x, i1.y, zf))
		# back
		_tri(st, Vector3(i0.x, i0.y, zb), Vector3(o1.x, o1.y, zb), Vector3(o0.x, o0.y, zb))
		_tri(st, Vector3(i0.x, i0.y, zb), Vector3(i1.x, i1.y, zb), Vector3(o1.x, o1.y, zb))
		# inner soffit
		_tri(st, Vector3(i0.x, i0.y, zb), Vector3(i1.x, i1.y, zb), Vector3(i1.x, i1.y, zf))
		_tri(st, Vector3(i0.x, i0.y, zb), Vector3(i1.x, i1.y, zf), Vector3(i0.x, i0.y, zf))
		# outer
		_tri(st, Vector3(o0.x, o0.y, zb), Vector3(o1.x, o1.y, zf), Vector3(o1.x, o1.y, zb))
		_tri(st, Vector3(o0.x, o0.y, zb), Vector3(o0.x, o0.y, zf), Vector3(o1.x, o1.y, zf))
	st.generate_normals()
	return st.commit()

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

## Builds one side of the courtyard (facing the centre). The side is built along +X at
## z = -distance and then rotated by `rot` degrees about Y.
func _build_side(rot_deg: float, with_iwan: bool) -> void:
	var side := Node3D.new()
	side.rotation_degrees.y = rot_deg
	add_child(side)
	var tile_mat := _mat("walltile", Color(1, 1, 1), 0.7, 0.0, _tile_tex, Vector3(9, 2, 1))
	# Back wall (tile-covered)
	_box(Vector3(0, FLOOR_Y + WALL_H * 0.5, -HALF), Vector3(HALF * 2.0 + 2.0, WALL_H, 1.2), tile_mat, side)
	# Plinth + cornice
	_box(Vector3(0, FLOOR_Y + 0.5, -HALF + 0.7), Vector3(HALF * 2.0, 1.0, 0.4), _mat("plinth", CREAM, 0.6), side)
	_box(Vector3(0, FLOOR_Y + WALL_H + 0.2, -HALF), Vector3(HALF * 2.0 + 2.4, 0.5, 1.8), _mat("cornice", PLASTER, 0.7), side)
	_box(Vector3(0, FLOOR_Y + WALL_H + 0.6, -HALF), Vector3(HALF * 2.0 + 2.4, 0.3, 1.2),
			_mat("gold_cornice", GOLD, 0.35, 0.35), side)
	# Front arcade of columns + arches
	var col_mat := _mat("col", CREAM, 0.55)
	var arch_mat := _mat("arch", PLASTER, 0.65)
	var bay := 6.0
	var count := int(floor((HALF * 2.0 - 6.0) / bay))
	var x0 := -float(count) * bay * 0.5
	var col_h := 4.6
	var arch_mesh := _arch_mesh(bay - 1.0, 2.6, 0.55, 1.1)
	for i in range(count + 1):
		var cx := x0 + float(i) * bay
		_cyl(Vector3(cx, FLOOR_Y + col_h * 0.5, -ARCADE), 0.38, 0.46, col_h, col_mat, side)
		_cyl(Vector3(cx, FLOOR_Y + 0.15, -ARCADE), 0.62, 0.62, 0.3, col_mat, side)
		_cyl(Vector3(cx, FLOOR_Y + col_h + 0.15, -ARCADE), 0.55, 0.40, 0.3, _mat("capital", GOLD, 0.4, 0.3), side)
	for i in range(count):
		var cx := x0 + (float(i) + 0.5) * bay
		var mi := MeshInstance3D.new()
		mi.mesh = arch_mesh
		mi.material_override = arch_mat
		mi.position = Vector3(cx, FLOOR_Y + col_h + 0.3, -ARCADE)
		side.add_child(mi)
		# Dark turquoise recess behind each arch, with tile
		var recess := _box(Vector3(cx, FLOOR_Y + 3.4, -HALF + 1.0), Vector3(bay - 1.2, 6.2, 0.2),
				_mat("recess", TURQ_DEEP, 0.7, 0.0, _tile_tex, Vector3(3, 3, 1)), side, false)
		recess.name = "Recess"
	# Roof slab on top of the arcade
	_box(Vector3(0, FLOOR_Y + col_h + 3.2, -ARCADE - 0.4), Vector3(float(count) * bay + 1.6, 0.5, 2.0),
			_mat("roof", BRICK, 0.9), side)
	# Walkway deck between arcade and wall
	_box(Vector3(0, FLOOR_Y + 0.12, -(ARCADE + HALF) * 0.5), Vector3(float(count) * bay + 1.0, 0.24, HALF - ARCADE),
			_mat("deck", Color(0.74, 0.66, 0.50), 0.6), side)

func _build_arcades() -> void:
	for rot in [0.0, 90.0, 180.0, 270.0]:
		_build_side(rot, false)

# ── Iwans (grand pointed portals) at the two ends of the board ───────────
func _build_iwans() -> void:
	for rot in [0.0, 180.0]:
		var side := Node3D.new()
		side.rotation_degrees.y = rot
		add_child(side)
		var z := -ARCADE + 0.3
		var w := 10.0
		var gold_mat := _mat("iwan_gold", GOLD, 0.35, 0.35)
		var turq_mat := _mat("iwan_turq", TURQ, 0.5, 0.0, _tile_tex, Vector3(4, 4, 1))
		# Flanking piers
		for sx in [-1.0, 1.0]:
			_box(Vector3(sx * (w * 0.5 + 1.4), FLOOR_Y + 5.5, z), Vector3(2.8, 11.0, 2.4), turq_mat, side)
			_box(Vector3(sx * (w * 0.5 + 2.9), FLOOR_Y + 5.5, z), Vector3(0.3, 11.0, 2.6), gold_mat, side)
		# Pointed arch crown
		var crown := _arch_mesh(w, 5.0, 1.0, 2.4)
		var mi := MeshInstance3D.new()
		mi.mesh = crown
		mi.material_override = turq_mat
		mi.position = Vector3(0, FLOOR_Y + 6.0, z)
		side.add_child(mi)
		var crown2 := _arch_mesh(w - 1.4, 4.4, 0.25, 2.5)
		var mi2 := MeshInstance3D.new()
		mi2.mesh = crown2
		mi2.material_override = gold_mat
		mi2.position = Vector3(0, FLOOR_Y + 6.0, z)
		side.add_child(mi2)
		# Above-arch block + gold calligraphic band (bar)
		_box(Vector3(0, FLOOR_Y + 11.6, z), Vector3(w + 6.4, 1.2, 2.4), turq_mat, side)
		_box(Vector3(0, FLOOR_Y + 12.3, z), Vector3(w + 6.6, 0.25, 2.6), gold_mat, side)
		# Glowing deep recess + warm light
		var glow := _box(Vector3(0, FLOOR_Y + 4.5, -HALF + 0.7), Vector3(w - 0.4, 9.0, 0.2),
				_mat("iwan_glow", Color(0.95, 0.62, 0.28), 0.9, 0.0, null, Vector3.ONE, 0.6), side, false)
		glow.name = "IwanGlow"
		# Raised platform with steps at the iwan mouth
		_box(Vector3(0, FLOOR_Y + 0.15, -ARCADE + 2.4), Vector3(w + 2.0, 0.3, 3.0), _mat("step", CREAM, 0.6), side)
		var l := OmniLight3D.new()
		l.position = Vector3(0, FLOOR_Y + 5.0, -ARCADE + 3.0)
		l.light_color = Color(1.0, 0.72, 0.4)
		l.light_energy = 1.4
		l.omni_range = 18.0
		side.add_child(l)

# ── Corner minarets with turquoise domes ─────────────────────────────────
func _build_towers() -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * (HALF + 1.0), 0.0, sz * (HALF + 1.0))
			var body := _cyl(p + Vector3(0, FLOOR_Y + 8.0, 0), 1.5, 1.8, 16.0, _mat("tower", PLASTER, 0.7))
			body.name = "Minaret"
			_cyl(p + Vector3(0, FLOOR_Y + 12.5, 0), 1.9, 1.9, 0.5, _mat("tower_gold", GOLD, 0.35, 0.35))
			_cyl(p + Vector3(0, FLOOR_Y + 14.0, 0), 1.45, 1.45, 3.0,
					_mat("tower_tile", TURQ, 0.5, 0.0, _tile_tex, Vector3(4, 1, 1)))
			_sphere(p + Vector3(0, FLOOR_Y + 15.5, 0), 1.7, 1.1, _mat("dome", TURQ, 0.35, 0.3))
			_cyl(p + Vector3(0, FLOOR_Y + 18.0, 0), 0.0, 0.12, 2.2, _mat("finial", GOLD, 0.3, 0.4))
	# Distant domed hall silhouettes beyond the walls (give the skyline depth)
	var far_mat := _mat("far", Color(0.55, 0.40, 0.30), 1.0)
	var dome_mat := _mat("fardome", Color(0.10, 0.36, 0.42), 0.6)
	for ang in [20.0, 70.0, 115.0, 160.0, 205.0, 250.0, 295.0, 340.0]:
		var a := deg_to_rad(ang)
		var r := 58.0 + 6.0 * sin(ang)
		var c := Vector3(cos(a) * r, FLOOR_Y, sin(a) * r)
		_box(c + Vector3(0, 6.0, 0), Vector3(12.0, 12.0, 12.0), far_mat)
		_cyl(c + Vector3(0, 12.0, 0), 5.2, 5.2, 2.0, far_mat)
		_sphere(c + Vector3(0, 15.0, 0), 5.0, 1.0, dome_mat)

# ── Cypress trees and planters ───────────────────────────────────────────
func _build_trees() -> void:
	var trunk := _mat("trunk", WOOD, 1.0)
	var leaf := _mat("cypress", Color(0.07, 0.24, 0.12), 0.95)
	var pot := _mat("pot", BRICK, 0.8)
	var spots: Array[Vector3] = []
	for sx in [-1.0, 1.0]:
		for z in [-17.0, -8.5, 0.0, 8.5, 17.0]:
			spots.append(Vector3(sx * 19.5, 0.0, z))
	for p in spots:
		_cyl(p + Vector3(0, FLOOR_Y + 0.3, 0), 0.65, 0.8, 0.6, pot)
		_cyl(p + Vector3(0, FLOOR_Y + 1.1, 0), 0.12, 0.16, 1.0, trunk)
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.9
		cm.height = 5.2
		cm.radial_segments = 10
		cone.mesh = cm
		cone.material_override = leaf
		cone.position = p + Vector3(0, FLOOR_Y + 3.9, 0)
		add_child(cone)

# ── Oil lamps on tall posts ──────────────────────────────────────────────
func _build_lamps() -> void:
	var post := _mat("lamppost", Color(0.16, 0.12, 0.08), 0.5, 0.4)
	var glass := _mat("lampglass", Color(1.0, 0.78, 0.42), 0.3, 0.0, null, Vector3.ONE, 3.0)
	var spots: Array[Vector3] = [
		Vector3(-9.0, 0, -9.0), Vector3(9.0, 0, -9.0), Vector3(-9.0, 0, 9.0), Vector3(9.0, 0, 9.0),
		Vector3(-9.0, 0, 0.0), Vector3(9.0, 0, 0.0),
	]
	for p in spots:
		_cyl(p + Vector3(0, FLOOR_Y + 0.25, 0), 0.30, 0.38, 0.5, post)
		_cyl(p + Vector3(0, FLOOR_Y + 1.6, 0), 0.07, 0.10, 2.2, post)
		var lamp := _sphere(p + Vector3(0, FLOOR_Y + 3.0, 0), 0.28, 1.4, glass)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cyl(p + Vector3(0, FLOOR_Y + 3.4, 0), 0.0, 0.36, 0.28, post)
		var l := OmniLight3D.new()
		l.position = p + Vector3(0, FLOOR_Y + 2.9, 0)
		l.light_color = Color(1.0, 0.72, 0.38)
		l.light_energy = 0.9
		l.omni_range = 11.0
		add_child(l)
		_lights.append([l, l.light_energy])


# ══ Courtyard life: fountains, braziers, pigeons ═══════════════════════════
func _build_life() -> void:
	_build_fountains()
	_build_benches()
	_build_braziers()
	_build_pigeons()

func _build_fountains() -> void:
	var gold := _mat("goldline", GOLD, 0.4, 0.3)
	var drop_mesh := QuadMesh.new()
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.vertex_color_use_as_albedo = true
	dm.albedo_texture = GunpowderSmoke._soft()
	dm.albedo_color = Color(0.85, 0.95, 1.0, 0.5)
	drop_mesh.material = dm
	for sx in [-1.0, 1.0]:
		for z in [-9.0, 0.0, 9.0]:
			var base := Vector3(sx * 14.5, FLOOR_Y + 0.14, z)
			_cyl(base + Vector3(0, 0.5, 0), 0.8, 1.0, 1.0, _mat("pedestal", Color(0.70, 0.62, 0.46), 0.55))
			_cyl(base + Vector3(0, 1.02, 0), 0.62, 0.62, 0.06, gold)
			base.y += PEDESTAL_H
			var jet := CPUParticles3D.new()
			jet.mesh = drop_mesh
			jet.position = base + Vector3(0, 0.12, 0)
			jet.amount = 90
			jet.lifetime = 1.5
			jet.direction = Vector3.UP
			jet.spread = 5.0
			jet.initial_velocity_min = 6.0
			jet.initial_velocity_max = 7.0
			jet.gravity = Vector3(0, -9.8, 0)
			jet.scale_amount_min = 0.05
			jet.scale_amount_max = 0.09
			jet.emitting = true
			add_child(jet)

func _flame_mesh() -> QuadMesh:
	return GunpowderSmoke._quad(Color(1.0, 0.62, 0.22, 0.9), true)

func _build_braziers() -> void:
	var iron := _mat("lamppost", Color(0.16, 0.12, 0.08), 0.5, 0.4)
	var spots: Array[Vector3] = [Vector3(-11.0, 0, -11.0), Vector3(11.0, 0, -11.0),
			Vector3(-11.0, 0, 11.0), Vector3(11.0, 0, 11.0)]
	for p in spots:
		_cyl(p + Vector3(0, FLOOR_Y + 0.8, 0), 0.07, 0.12, 1.6, iron)
		_cyl(p + Vector3(0, FLOOR_Y + 1.7, 0), 0.38, 0.20, 0.30, iron)
		var fire := CPUParticles3D.new()
		fire.mesh = _flame_mesh()
		fire.position = p + Vector3(0, FLOOR_Y + 1.9, 0)
		fire.amount = 18
		fire.lifetime = 0.9
		fire.direction = Vector3.UP
		fire.spread = 14.0
		fire.initial_velocity_min = 0.5
		fire.initial_velocity_max = 1.0
		fire.gravity = Vector3(0, 0.6, 0)
		fire.scale_amount_min = 0.35
		fire.scale_amount_max = 0.6
		var sc := Curve.new()
		sc.add_point(Vector2(0, 1.0))
		sc.add_point(Vector2(1, 0.1))
		fire.scale_amount_curve = sc
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1.0, 0.85, 0.4, 1.0))
		ramp.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
		fire.color_ramp = ramp
		fire.emitting = true
		add_child(fire)
		var l := OmniLight3D.new()
		l.position = p + Vector3(0, FLOOR_Y + 2.2, 0)
		l.light_color = Color(1.0, 0.62, 0.28)
		l.light_energy = 1.0
		l.omni_range = 9.0
		l.set_meta("flicker", randf() * 10.0)
		add_child(l)
		_lights.append([l, 1.0])

func _build_pigeons() -> void:
	var zone := func() -> Vector3:
		if randf() < 0.5:
			var sx := -1.0 if randf() < 0.5 else 1.0
			return Vector3(sx * randf_range(18.5, 22.0), FLOOR_Y, randf_range(-20.0, 20.0))
		var sz := -1.0 if randf() < 0.5 else 1.0
		return Vector3(randf_range(-10.0, 10.0), FLOOR_Y, sz * randf_range(11.0, 21.0))
	for i in range(8):
		var b := QajarPigeon.new()
		add_child(b)
		b.setup(zone, 2.2)

# ══ Time of day ════════════════════════════════════════════════════════════
# keyframes: sun energy, sun colour, sun pitch, sky top, sky horizon, ground horizon,
#            ambient colour, ambient energy, fog colour, night-light multiplier
const _KEYS: Array = [
	# 0.00 dawn
	[0.55, Color(1.0, 0.78, 0.60), -30.0, Color(0.10, 0.16, 0.36), Color(0.95, 0.60, 0.42), Color(0.55, 0.38, 0.30),
		Color(0.80, 0.64, 0.54), 0.50, Color(0.50, 0.34, 0.30), 1.0],
	# 0.25 day
	[1.10, Color(1.0, 0.97, 0.88), -58.0, Color(0.18, 0.42, 0.80), Color(0.76, 0.86, 0.96), Color(0.55, 0.50, 0.42),
		Color(0.85, 0.88, 0.92), 0.78, Color(0.70, 0.75, 0.80), 0.30],
	# 0.50 dusk
	[0.65, Color(1.0, 0.82, 0.62), -38.0, Color(0.05, 0.09, 0.24), Color(0.93, 0.52, 0.30), Color(0.60, 0.36, 0.26),
		Color(0.86, 0.66, 0.50), 0.55, Color(0.46, 0.30, 0.26), 1.0],
	# 0.75 night
	[0.10, Color(0.55, 0.65, 1.0), -32.0, Color(0.01, 0.02, 0.07), Color(0.06, 0.09, 0.20), Color(0.05, 0.06, 0.11),
		Color(0.25, 0.30, 0.50), 0.38, Color(0.05, 0.07, 0.14), 1.7],
	# 1.00 dawn again
	[0.55, Color(1.0, 0.78, 0.60), -30.0, Color(0.10, 0.16, 0.36), Color(0.95, 0.60, 0.42), Color(0.55, 0.38, 0.30),
		Color(0.80, 0.64, 0.54), 0.50, Color(0.50, 0.34, 0.30), 1.0],
]

## Hooks this courtyard to a scene's sun + Environment. mode: 0 dusk, 1 day, 2 night, 3 auto.
func bind_lighting(sun: DirectionalLight3D, env: Environment, mode: int) -> void:
	_sun = sun
	_env = env
	set_time_mode(mode)

func set_time_mode(mode: int) -> void:
	_time_mode = mode
	match mode:
		0: _phase = 0.5
		1: _phase = 0.25
		2: _phase = 0.75
		3: _phase = randf()
	_apply_phase()

func _process(delta: float) -> void:
	if _time_mode == 3:
		_phase = fposmod(_phase + delta / CYCLE_SECONDS, 1.0)
		_apply_phase()
	# braziers flicker
	for e in _lights:
		var l: OmniLight3D = e[0]
		if is_instance_valid(l) and l.has_meta("flicker"):
			var k: float = float(l.get_meta("flicker")) + delta * 9.0
			l.set_meta("flicker", k)
			l.light_energy = float(e[1]) * _night_mul * (0.85 + 0.15 * sin(k) * sin(k * 2.3 + 1.0))

var _night_mul: float = 1.0

func _apply_phase() -> void:
	var f := _phase * 4.0
	var i := clampi(int(floor(f)), 0, 3)
	var t := f - float(i)
	var a: Array = _KEYS[i]
	var b: Array = _KEYS[i + 1]
	_night_mul = lerpf(float(a[9]), float(b[9]), t)
	for e in _lights:
		var l: OmniLight3D = e[0]
		if is_instance_valid(l) and not l.has_meta("flicker"):
			l.light_energy = float(e[1]) * _night_mul
	if _sun != null and is_instance_valid(_sun):
		_sun.light_energy = lerpf(float(a[0]), float(b[0]), t)
		_sun.light_color = (a[1] as Color).lerp(b[1], t)
		var r := _sun.rotation_degrees
		r.x = lerpf(float(a[2]), float(b[2]), t)
		_sun.rotation_degrees = r
	if _env != null:
		_env.ambient_light_color = (a[6] as Color).lerp(b[6], t)
		_env.ambient_light_energy = lerpf(float(a[7]), float(b[7]), t)
		_env.fog_light_color = (a[8] as Color).lerp(b[8], t)
		if _env.sky != null and _env.sky.sky_material is ProceduralSkyMaterial:
			var sm := _env.sky.sky_material as ProceduralSkyMaterial
			sm.sky_top_color = (a[3] as Color).lerp(b[3], t)
			sm.sky_horizon_color = (a[4] as Color).lerp(b[4], t)
			sm.ground_horizon_color = (a[5] as Color).lerp(b[5], t)
			sm.ground_bottom_color = (a[4] as Color).lerp(b[4], t) * 0.2


# ══ Duel colliders (built only while a first-person duel runs) ════════════
const BENCH_SPOTS: Array = [Vector3(-5.0, 0, -14.5), Vector3(5.0, 0, -14.5), Vector3(-5.0, 0, 14.5),
		Vector3(5.0, 0, 14.5), Vector3(-9.5, 0, 6.0), Vector3(9.5, 0, -6.0)]

func _build_benches() -> void:
	var stone := _mat("bench", Color(0.78, 0.70, 0.54), 0.6)
	for p in BENCH_SPOTS:
		_box(p + Vector3(0, FLOOR_Y + 0.45, 0), Vector3(3.2, 0.9, 0.9), stone)
		_box(p + Vector3(0, FLOOR_Y + 0.95, 0), Vector3(3.4, 0.12, 1.1), _mat("goldline", GOLD, 0.4, 0.3))

func _static_box(parent: Node3D, c: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = c
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)

func _static_cyl(parent: Node3D, c: Vector3, r: float, h: float) -> void:
	var body := StaticBody3D.new()
	body.position = c
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)

## Creates floor, boundary walls and cover colliders under `parent` (world space = this
## node's position + local coordinates). Everything the duelists can hide behind is solid.
func build_duel_colliders(parent: Node3D) -> void:
	var o := position
	var L := DUEL_LIMIT
	# Courtyard floor (top at FLOOR_Y) and the dais as a gentle slope up to the board (top at 0).
	_static_box(parent, o + Vector3(0, FLOOR_Y - 0.5, 0), Vector3(L * 2.0 + 4.0, 1.0, L * 2.0 + 4.0))
	var body := StaticBody3D.new()
	body.position = o
	var hull := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			pts.append(Vector3(sx * 7.0, 0.0, sz * 7.0))
			pts.append(Vector3(sx * 10.0, FLOOR_Y, sz * 10.0))
			pts.append(Vector3(sx * 10.0, FLOOR_Y - 1.0, sz * 10.0))
			pts.append(Vector3(sx * 7.0, -1.0, sz * 7.0))
	hull.points = pts
	var hcs := CollisionShape3D.new()
	hcs.shape = hull
	body.add_child(hcs)
	parent.add_child(body)
	# Boundary walls just inside the arcade columns
	var h := 10.0
	_static_box(parent, o + Vector3(0, h * 0.5, -L - 0.5), Vector3(L * 2.0 + 2.0, h, 1.0))
	_static_box(parent, o + Vector3(0, h * 0.5, L + 0.5), Vector3(L * 2.0 + 2.0, h, 1.0))
	_static_box(parent, o + Vector3(-L - 0.5, h * 0.5, 0), Vector3(1.0, h, L * 2.0))
	_static_box(parent, o + Vector3(L + 0.5, h * 0.5, 0), Vector3(1.0, h, L * 2.0))
	# Cypress trees in their planters
	for sx in [-1.0, 1.0]:
		for z in [-17.0, -8.5, 0.0, 8.5, 17.0]:
			_static_cyl(parent, o + Vector3(sx * 19.5, FLOOR_Y + 2.6, z), 0.85, 5.2)
	# Lamp posts
	for p in [Vector3(-9, 0, -9), Vector3(9, 0, -9), Vector3(-9, 0, 9), Vector3(9, 0, 9),
			Vector3(-9, 0, 0), Vector3(9, 0, 0)]:
		_static_cyl(parent, o + p + Vector3(0, FLOOR_Y + 1.7, 0), 0.32, 3.4)
	# Braziers
	for p in [Vector3(-11, 0, -11), Vector3(11, 0, -11), Vector3(-11, 0, 11), Vector3(11, 0, 11)]:
		_static_cyl(parent, o + p + Vector3(0, FLOOR_Y + 1.0, 0), 0.3, 2.0)
	# Fountain pedestals (the pools themselves are shallow and can be waded through)
	for sx in [-1.0, 1.0]:
		for z in [-9.0, 0.0, 9.0]:
			_static_cyl(parent, o + Vector3(sx * 14.5, FLOOR_Y + 0.64, z), 1.0, 1.1)
	# Stone benches
	for p in BENCH_SPOTS:
		_static_box(parent, o + p + Vector3(0, FLOOR_Y + 0.55, 0), Vector3(3.4, 1.1, 1.1))
	# Iwan platforms + piers at both ends
	for sz in [-1.0, 1.0]:
		_static_box(parent, o + Vector3(0, FLOOR_Y + 0.15, sz * (ARCADE - 2.4)), Vector3(12.0, 0.3, 3.0))
		for sx in [-1.0, 1.0]:
			_static_box(parent, o + Vector3(sx * 6.4, FLOOR_Y + 5.5, sz * (ARCADE - 0.3)), Vector3(2.8, 11.0, 2.4))
