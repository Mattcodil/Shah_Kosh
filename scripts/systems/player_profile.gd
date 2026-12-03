## player_profile.gd
## The profile this PC plays as: a player name (kept in SaveManager) and a shah look.
## Stored in user://saves/profile.json. One per PC, like the points wallet.
## Used through a preload (no class_name), so it cannot clash with another global name.
extends RefCounted

const PATH := "user://saves/profile.json"

static var _loaded: bool = false
static var _name: String = ""
static var _shah: int = 0

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var d := parsed as Dictionary
		_name = str(d.get("name", ""))
		_shah = int(d.get("shah", 0))

static func _save() -> void:
	DirAccess.make_dir_recursive_absolute("user://saves")
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_error("PlayerProfile: cannot write %s" % PATH)
		return
	f.store_string(JSON.stringify({"name": _name, "shah": _shah}, "\t"))
	f.close()

## Portrait for a shah index: assets/textures/shahs/<index>.png, or the duke icon if that file is missing.
const AVATAR_DIR := "res://assets/textures/shahs/"
const FALLBACK_AVATAR := "res://assets/textures/ui/duke.png"

static func avatar_for(shah: int) -> Texture2D:
	for ext in ["png", "jpg", "jpeg", "webp"]:
		var p := "%s%d.%s" % [AVATAR_DIR, shah, ext]
		if ResourceLoader.exists(p):
			return load(p) as Texture2D
	if ResourceLoader.exists(FALLBACK_AVATAR):
		return load(FALLBACK_AVATAR) as Texture2D
	return null

static func has_profile() -> bool:
	_load()
	return _name != ""

static func current_name() -> String:
	_load()
	return _name

static func current_shah() -> int:
	_load()
	return _shah

static func set_profile(player_name: String, shah: int) -> void:
	_load()
	_name = player_name
	_shah = shah
	_save()

static func clear() -> void:
	_load()
	_name = ""
	_shah = 0
	_save()
