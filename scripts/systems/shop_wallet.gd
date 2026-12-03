## shop_wallet.gd
## Points and unlocks. Points come from chess results and duel kills.
## One wallet per PC (shared by the players on it), stored in user://saves/wallet.json.
class_name ShopWallet
extends RefCounted

const PATH := "user://saves/wallet.json"

## Price in points for each shah. Shah 0 is free.
const SHAH_PRICES := [0, 150, 200, 250, 300, 350, 400]

## Price in points for each piece's own gun. The pawn's pistol is free and always owned.
const GUN_PRICES := {
	ChessEnums.PieceType.PAWN: 0,
	ChessEnums.PieceType.KNIGHT: 150,
	ChessEnums.PieceType.BISHOP: 200,
	ChessEnums.PieceType.ROOK: 300,
	ChessEnums.PieceType.QUEEN: 350,
	ChessEnums.PieceType.KING: 450,
}

## Points earned by a human player.
const POINTS_WIN := 10
const POINTS_DRAW := 5
const POINTS_LOSS := 2
const POINTS_KILL := 5

static var _loaded: bool = false
static var _points: int = 0
static var _unlocked: Array = [0]
static var _guns: Array = [ChessEnums.PieceType.PAWN]

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		_ensure_defaults()
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		_ensure_defaults()
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var d := parsed as Dictionary
		_points = int(d.get("points", 0))
		var u: Variant = d.get("unlocked", [0])
		if u is Array:
			_unlocked = []
			for x in (u as Array):
				_unlocked.append(int(x))
		var g: Variant = d.get("guns", [ChessEnums.PieceType.PAWN])
		if g is Array:
			_guns = []
			for x in (g as Array):
				_guns.append(int(x))
	_ensure_defaults()

static func _ensure_defaults() -> void:
	if not _unlocked.has(0):
		_unlocked.append(0)
	if not _guns.has(ChessEnums.PieceType.PAWN):
		_guns.append(ChessEnums.PieceType.PAWN)

static func _save() -> void:
	DirAccess.make_dir_recursive_absolute("user://saves")
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_error("ShopWallet: cannot write %s" % PATH)
		return
	f.store_string(JSON.stringify({"points": _points, "unlocked": _unlocked, "guns": _guns}, "\t"))
	f.close()

static func points() -> int:
	_load()
	return _points

static func add_points(amount: int) -> void:
	_load()
	_points += maxi(amount, 0)
	_save()

static func is_shah_unlocked(id: int) -> bool:
	_load()
	return _unlocked.has(id)

## Buys a shah if it is not owned yet and there are enough points.
static func buy_shah(id: int) -> bool:
	_load()
	if id < 0 or id >= SHAH_PRICES.size() or _unlocked.has(id):
		return false
	var cost: int = SHAH_PRICES[id]
	if _points < cost:
		return false
	_points -= cost
	_unlocked.append(id)
	_save()
	return true

## True when this piece type's own gun has been bought (or is the free pawn pistol).
static func is_gun_owned(piece_type: int) -> bool:
	_load()
	return _guns.has(piece_type)

## Buys the gun of one piece type with points.
static func buy_gun(piece_type: int) -> bool:
	_load()
	if not GUN_PRICES.has(piece_type) or _guns.has(piece_type):
		return false
	var cost: int = GUN_PRICES[piece_type]
	if _points < cost:
		return false
	_points -= cost
	_guns.append(piece_type)
	_save()
	return true
