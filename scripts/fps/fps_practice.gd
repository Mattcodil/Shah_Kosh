## fps_practice.gd
## Practice duel from the main menu: one FPS duel with no chess board.
## The player attacks with the chosen piece; the computer defends with the other.
## Started by QajarMenuTheme from the vs-computer page.
class_name FpsPractice
extends RefCounted

const PIECE_SCENE_NAMES := {
	ChessEnums.PieceType.PAWN: "pawn",
	ChessEnums.PieceType.KNIGHT: "knight",
	ChessEnums.PieceType.BISHOP: "bishop",
	ChessEnums.PieceType.ROOK: "rook",
	ChessEnums.PieceType.QUEEN: "queen",
	ChessEnums.PieceType.KING: "king",
}

## on_done is called (no arguments) when the duel is over and the arena has been removed.
static func start(host: Node, attacker_type: int, defender_type: int, on_done: Callable) -> void:
	var arena := FpsArena.new()
	host.get_tree().root.add_child(arena)
	# Same origin the game uses for the arena maps (1-4), so nothing sits on the menu scene.
	arena.global_position = Vector3(4000.0, 0.0, 4000.0)
	var map_id := 1
	var cc: Node = host.get_node_or_null("/root/CameraConfig")
	if cc != null:
		var m := int(cc.get("duel_map"))
		if m == 5:
			m = randi_range(1, 4)
		if m >= 1 and m <= 4:
			map_id = m
	arena.begin({
		"attacker_type": attacker_type,
		"attacker_color": ChessEnums.PieceColor.WHITE,
		"defender_type": defender_type,
		"defender_color": ChessEnums.PieceColor.BLACK,
		"player_is_attacker": true,
		"piece_scenes": _piece_scenes(),
		"in_place": false,
		"map": map_id,
		"bystanders": [],
		"attacker_hp_mult": 1.0,
		"defender_hp_mult": 1.0,
		"two_human": false,
		"lan": false,
	})
	arena.duel_finished.connect(func(_won: bool) -> void:
		arena.queue_free()
		on_done.call(), CONNECT_ONE_SHOT)

static func _piece_scenes() -> Dictionary:
	var dir := "res://scenes/pieces_qajar/" if ResourceLoader.exists("res://scenes/pieces_qajar/knight.tscn") else "res://scenes/pieces/"
	var out := {}
	for t in PIECE_SCENE_NAMES:
		var p: String = dir + String(PIECE_SCENE_NAMES[t]) + ".tscn"
		if ResourceLoader.exists(p):
			out[t] = load(p)
	return out
