## qajar_backdrop.gd
## Live 3D backdrop for the main menu: the Qajar courtyard at dusk with a few
## chess figures on the board and a slowly orbiting camera.

class_name QajarBackdrop
extends SubViewportContainer

const PIECE_DIR := "res://scenes/pieces_qajar/"
const KINDS := ["pawn", "rook", "knight", "bishop", "queen", "king"]

var orbit: bool = true
var _cam: Camera3D
var _t: float = 0.0
var _center := Vector3(0.0, 1.6, 0.0)

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.handle_input_locally = false
	add_child(vp)

	var root := Node3D.new()
	vp.add_child(root)
	var board := Board.new()
	root.add_child(board)
	var _courtyard := QajarEnvironment.new()
	root.add_child(_courtyard)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, 35.0, 0.0)
	sun.light_energy = 0.85
	sun.light_color = Color(1.0, 0.82, 0.62)
	sun.shadow_enabled = true
	root.add_child(sun)

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.05, 0.09, 0.24)
	sm.sky_horizon_color = Color(0.93, 0.52, 0.30)
	sm.ground_horizon_color = Color(0.60, 0.36, 0.26)
	sm.ground_bottom_color = Color(0.10, 0.07, 0.07)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.66, 0.50)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.46, 0.30, 0.26)
	env.fog_density = 0.006
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var _cc: Node = get_node_or_null("/root/CameraConfig")
	_courtyard.bind_lighting(sun, env, int(_cc.get("courtyard_time")) if _cc != null else 0)

	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.h_offset = 3.6
	_cam.far = 400.0
	root.add_child(_cam)
	_place_camera()

	# A staged position: the two armies in the middle of a game.
	var layout := [
		[2, 3, 0, 0], [2, 4, 5, 0], [3, 3, 4, 0], [4, 2, 1, 0], [5, 2, 2, 0], [1, 4, 0, 0], [3, 2, 0, 0],
		[4, 5, 0, 1], [4, 4, 5, 1], [3, 5, 4, 1], [5, 5, 2, 1], [2, 5, 1, 1], [5, 4, 0, 1], [3, 4, 0, 1],
	]
	for e in layout:
		var kind_idx: int = e[2]
		var path := "%s%s.tscn" % [PIECE_DIR, KINDS[kind_idx]]
		if not ResourceLoader.exists(path):
			continue
		var p := (load(path) as PackedScene).instantiate()
		p.piece_type = kind_idx + 1
		p.piece_color = e[3]
		p.scale = Vector3.ONE * 0.05
		p.position = board.sq_to_world(Vector2i(e[0], e[1]))
		root.add_child(p)
		if e[3] == 1:
			p.rotation.y = PI

func _place_camera() -> void:
	var a := _t * 0.05 + 0.5
	var r := 15.5
	_cam.position = Vector3(sin(a) * r, 5.2 + sin(_t * 0.11) * 0.6, cos(a) * r)
	_cam.look_at(_center, Vector3.UP)

func _process(delta: float) -> void:
	if orbit:
		_t += delta
		if _cam != null:
			_place_camera()

func set_time(t: float) -> void:
	_t = t
	if _cam != null:
		_place_camera()
