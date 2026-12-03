## lan_session.gd
## Two-player LAN / cable / router connection for Shah-Kosh, built on Godot's ENet
## high-level multiplayer. The host plays White and the guest plays Black.
##
## The node lives at /root/LanSession on both machines (same path = RPCs match).
## Chess itself is simulated on both sides from the same moves; only moves and
## duel events travel over the network:
##   r_move(uci)               the mover's chosen move
##   r_duel_ready()            "my arena is built, I am ready to count down"
##   r_state(pos,yaw,pitch)    20 Hz position stream during a duel (unreliable)
##   r_shot(from,to)           tracer of a shot (unreliable)
##   r_hit(damage)             shooter -> victim: apply this damage to your player
##   r_died()                  guest -> host: my duelist died
##   r_result(attacker_won)    host -> guest: the authoritative duel result
##   r_surrender()

class_name LanSession
extends Node

const DEFAULT_PORT := 24680

signal peer_joined(peer_name: String)     # host: the guest connected (and said hello)
signal connected_to_host()                # guest: connection established
signal connection_failed(reason: String)
signal peer_left()
signal game_started(white_name: String, black_name: String, my_color: int)
signal ping_updated(ms: int)
signal rematch_status_changed()       # either side asked for a rematch
signal rematch_go(white_name: String, black_name: String, my_color: int)
signal move_received(uci: String)
signal surrender_received()
signal duel_ready_received()
signal duel_state_received(pos: Vector3, yaw: float, pitch: float)
signal duel_shot_received(from_pos: Vector3, to_pos: Vector3)
signal duel_hit_received(damage: float)
signal duel_died_received()
signal duel_result_received(attacker_won: bool)

var is_host: bool = false
var my_name: String = ""
var peer_name: String = ""
var remote_duel_ready: bool = false
var port: int = DEFAULT_PORT
var host_color: int = 0               # colour the host plays in the current game
var ping_ms: int = -1
var local_wants_rematch: bool = false
var remote_wants_rematch: bool = false
var _ping_timer: float = 0.0

var _peer: ENetMultiplayerPeer = null
var _active: bool = false

func _exit_tree() -> void:
	close()

func _process(delta: float) -> void:
	if not is_connected_to_peer():
		return
	_ping_timer -= delta
	if _ping_timer <= 0.0:
		_ping_timer = 2.0
		r_ping.rpc(Time.get_ticks_msec())

@rpc("any_peer", "unreliable")
func r_ping(t: int) -> void:
	r_pong.rpc_id(multiplayer.get_remote_sender_id(), t)

@rpc("any_peer", "unreliable")
func r_pong(t: int) -> void:
	ping_ms = maxi(Time.get_ticks_msec() - t, 0)
	ping_updated.emit(ping_ms)

func _ready() -> void:
	name = "LanSession"
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

## Private IPv4 addresses of this machine (what the other player has to type).
static func local_ips() -> Array[String]:
	var out: Array[String] = []
	for a in IP.get_local_addresses():
		var s := String(a)
		if s.contains(":") or s.begins_with("127.") or s.begins_with("169.254."):
			continue
		if s.split(".").size() == 4:
			out.append(s)
	# Prefer typical LAN ranges first
	out.sort_custom(func(x: String, y: String) -> bool:
		return _rank(x) < _rank(y))
	return out

static func _rank(ip: String) -> int:
	if ip.begins_with("192.168."): return 0
	if ip.begins_with("10."): return 1
	if ip.begins_with("172."): return 2
	return 3

func host_game(player_name: String, p: int = DEFAULT_PORT) -> int:
	close()
	my_name = player_name
	port = p
	is_host = true
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, 1)
	if err != OK:
		_peer = null
		return err
	multiplayer.multiplayer_peer = _peer
	_active = true
	return OK

func join_game(ip: String, player_name: String, p: int = DEFAULT_PORT) -> int:
	close()
	my_name = player_name
	port = p
	is_host = false
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(ip.strip_edges(), port)
	if err != OK:
		_peer = null
		return err
	multiplayer.multiplayer_peer = _peer
	_active = true
	return OK

func close() -> void:
	_active = false
	peer_name = ""
	remote_duel_ready = false
	if _peer != null:
		_peer.close()
	_peer = null
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = null

func is_connected_to_peer() -> bool:
	return _active and _peer != null and multiplayer.get_peers().size() > 0

# ── Connection events ─────────────────────────────────────────────────────
func _on_peer_connected(_id: int) -> void:
	# Host side: a guest arrived. Guest side: the server peer (id 1) is visible.
	if not is_host:
		return

func _on_connected_to_server() -> void:
	connected_to_host.emit()
	r_hello.rpc_id(1, my_name)

func _on_connection_failed() -> void:
	_active = false
	connection_failed.emit("اتصال برقرار نشد. آدرس IP و فایروال را بررسی کنید.")

func _on_peer_disconnected(_id: int) -> void:
	if _active:
		peer_left.emit()

func _on_server_disconnected() -> void:
	if _active:
		_active = false
		peer_left.emit()

# ── Host starts the game ──────────────────────────────────────────────────
## `p_host_color`: 0 = host plays White, 1 = host plays Black, -1 = random.
func start_game(p_host_color: int = 0) -> void:
	if not is_host or peer_name == "":
		return
	host_color = p_host_color if p_host_color >= 0 else randi() % 2
	reset_rematch()
	r_start.rpc(_white_name(), _black_name(), host_color)

func _white_name() -> String:
	return my_name if host_color == 0 else peer_name

func _black_name() -> String:
	return peer_name if host_color == 0 else my_name

func reset_rematch() -> void:
	local_wants_rematch = false
	remote_wants_rematch = false

# ── RPCs ──────────────────────────────────────────────────────────────────
@rpc("any_peer", "reliable")
func r_hello(player_name: String) -> void:
	if not is_host:
		return
	peer_name = player_name
	r_welcome.rpc(my_name)
	peer_joined.emit(player_name)

@rpc("authority", "reliable")
func r_welcome(host_name: String) -> void:
	peer_name = host_name

@rpc("authority", "call_local", "reliable")
func r_start(white: String, black: String, p_host_color: int) -> void:
	host_color = p_host_color
	var my_color := p_host_color if is_host else 1 - p_host_color
	game_started.emit(white, black, my_color)

# ── Rematch (colours swap; the host starts it once both sides asked) ──────
func request_rematch() -> void:
	if not _active:
		return
	local_wants_rematch = true
	r_rematch_request.rpc()
	rematch_status_changed.emit()
	_check_rematch()

@rpc("any_peer", "reliable")
func r_rematch_request() -> void:
	remote_wants_rematch = true
	rematch_status_changed.emit()
	_check_rematch()

func _check_rematch() -> void:
	if not is_host or not (local_wants_rematch and remote_wants_rematch):
		return
	host_color = 1 - host_color
	reset_rematch()
	r_rematch_go.rpc(_white_name(), _black_name(), host_color)

@rpc("authority", "call_local", "reliable")
func r_rematch_go(white: String, black: String, p_host_color: int) -> void:
	host_color = p_host_color
	reset_rematch()
	var my_color := p_host_color if is_host else 1 - p_host_color
	rematch_go.emit(white, black, my_color)

func send_move(uci: String) -> void:
	if _active:
		r_move.rpc(uci)

@rpc("any_peer", "reliable")
func r_move(uci: String) -> void:
	move_received.emit(uci)

func send_surrender() -> void:
	if _active:
		r_surrender.rpc()

@rpc("any_peer", "reliable")
func r_surrender() -> void:
	surrender_received.emit()

func reset_duel() -> void:
	remote_duel_ready = false

func send_duel_ready() -> void:
	if _active:
		r_duel_ready.rpc()

@rpc("any_peer", "reliable")
func r_duel_ready() -> void:
	remote_duel_ready = true
	duel_ready_received.emit()

func send_state(pos: Vector3, yaw: float, pitch: float) -> void:
	if _active:
		r_state.rpc(pos, yaw, pitch)

@rpc("any_peer", "unreliable_ordered")
func r_state(pos: Vector3, yaw: float, pitch: float) -> void:
	duel_state_received.emit(pos, yaw, pitch)

func send_shot(from_pos: Vector3, to_pos: Vector3) -> void:
	if _active:
		r_shot.rpc(from_pos, to_pos)

@rpc("any_peer", "unreliable")
func r_shot(from_pos: Vector3, to_pos: Vector3) -> void:
	duel_shot_received.emit(from_pos, to_pos)

func send_hit(damage: float) -> void:
	if _active:
		r_hit.rpc(damage)

@rpc("any_peer", "reliable")
func r_hit(damage: float) -> void:
	duel_hit_received.emit(damage)

func send_died() -> void:
	if _active:
		r_died.rpc()

@rpc("any_peer", "reliable")
func r_died() -> void:
	duel_died_received.emit()

func send_result(attacker_won: bool) -> void:
	if _active and is_host:
		r_result.rpc(attacker_won)

@rpc("any_peer", "reliable")
func r_result(attacker_won: bool) -> void:
	duel_result_received.emit(attacker_won)
