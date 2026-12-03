## camera_config.gd
## Autoload singleton: stores camera sensitivity settings, persisted to disk.
## Pan and tilt use a 1–10 integer scale; helpers return actual float values.

extends Node

const CONFIG_PATH := "user://saves/camera_config.cfg"

# 1–10 scale; 5 = default
var pan_sensitivity:  int  = 5
var tilt_sensitivity: int  = 5
var kill_cam_enabled:       bool = true
var face_player_after_move: bool = true
# Combat / promotion / spawn impact effects. Disable on low-end devices.
var vfx_enabled: bool = true
# Courtyard time of day: 0 dusk, 1 day, 2 night, 3 auto cycle
var courtyard_time: int = 0
# Board notation (3D rank/file labels around the board).
var notation_visible:   bool = true
var notation_highlight: bool = true
# 0–100 %; default: music lower than SFX
# Duel (first-person shoot-out) settings
var duel_sensitivity: int = 5      # 1..10 (5 = default)
var duel_fov: int = 78             # 60..100
var duel_invert_y: bool = false
var duel_map: int = 0              # 0 chess board, 1 garden, 2 mirror hall, 3 bazaar, 4 palace courtyard, 5 random
var duel_difficulty: int = 1       # 0 easy, 1 normal, 2 hard (computer opponent)
var duels_enabled: bool = true     # false = plain chess, captures are decided without an FPS duel
var shah: int = 0                  # 0..6: which Qajar shah the player's king looks like (QajarShahs)

var music_volume: int = 50
var sfx_volume:   int = 100

func _ready() -> void:
	_load()

# ── Value helpers ──────────────────────────────────────────────────────────
func pan_speed() -> float:
	return pan_sensitivity * 0.0003        # 5 → 0.0015 (half of original 0.003)

# Horizontal rotation speed for touch (deg/pixel), uses pan_sensitivity scale.
func pan_rot_speed() -> float:
	return pan_sensitivity * 0.08          # 5 → 0.40

func tilt_speed() -> float:
	return tilt_sensitivity * 0.08         # 5 → 0.40

# ── Persistence ────────────────────────────────────────────────────────────
func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		pan_sensitivity  = cfg.get_value("camera", "pan_sensitivity",  5)
		tilt_sensitivity = cfg.get_value("camera", "tilt_sensitivity", 5)
		kill_cam_enabled       = cfg.get_value("camera", "kill_cam_enabled",       true)
		face_player_after_move = cfg.get_value("camera", "face_player_after_move", true)
		vfx_enabled  = cfg.get_value("effects", "vfx_enabled", true)
		courtyard_time = cfg.get_value("effects", "courtyard_time", 0)
		notation_visible   = cfg.get_value("board", "notation_visible",   true)
		notation_highlight = cfg.get_value("board", "notation_highlight", true)
		duel_sensitivity = cfg.get_value("duel", "sensitivity", 5)
		duel_fov         = cfg.get_value("duel", "fov", 78)
		duel_invert_y    = cfg.get_value("duel", "invert_y", false)
		duel_difficulty  = cfg.get_value("duel", "difficulty", 1)
		duels_enabled    = cfg.get_value("duel", "enabled", true)
		duel_map         = cfg.get_value("duel", "map", 0)
		shah             = cfg.get_value("appearance", "shah", 0)
		music_volume = cfg.get_value("audio",  "music_volume", 50)
		sfx_volume   = cfg.get_value("audio",  "sfx_volume",   100)

func save_config() -> void:
	DirAccess.make_dir_recursive_absolute("user://saves")
	var cfg := ConfigFile.new()
	cfg.set_value("camera", "pan_sensitivity",  pan_sensitivity)
	cfg.set_value("camera", "tilt_sensitivity", tilt_sensitivity)
	cfg.set_value("camera", "kill_cam_enabled",       kill_cam_enabled)
	cfg.set_value("camera", "face_player_after_move", face_player_after_move)
	cfg.set_value("effects", "vfx_enabled", vfx_enabled)
	cfg.set_value("effects", "courtyard_time", courtyard_time)
	cfg.set_value("board", "notation_visible",   notation_visible)
	cfg.set_value("board", "notation_highlight", notation_highlight)
	cfg.set_value("duel", "sensitivity", duel_sensitivity)
	cfg.set_value("duel", "fov", duel_fov)
	cfg.set_value("duel", "invert_y", duel_invert_y)
	cfg.set_value("duel", "difficulty", duel_difficulty)
	cfg.set_value("duel", "enabled", duels_enabled)
	cfg.set_value("duel", "map", duel_map)
	cfg.set_value("appearance", "shah", shah)
	cfg.set_value("audio",  "music_volume", music_volume)
	cfg.set_value("audio",  "sfx_volume",   sfx_volume)
	cfg.save(CONFIG_PATH)
