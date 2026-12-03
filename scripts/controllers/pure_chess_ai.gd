## pure_chess_ai.gd
## Strong chess engine written in plain GDScript — no native library needed, so it
## works in every export (Windows/Linux/macOS/Web/Android).
##
## Search : iterative deepening, PVS negamax, transposition table, null-move pruning,
##          late-move reductions, futility / reverse-futility pruning, check extensions,
##          quiescence search, killer + history + MVV-LVA move ordering.
## Eval   : PeSTO tapered piece-square tables (public domain) + bishop pair + tempo.
##
## Internally the board is standard chess (a1 = 0). The game's board is mirrored on the
## file axis (col = 7 - file); conversion happens only in set_from_payload()/result.
class_name PureChessAI
extends RefCounted

const MATE := 30000
const INF := 32000
const MAX_PLY := 64
const TT_BITS := 19
const TT_SIZE := 1 << TT_BITS
const TT_MASK := TT_SIZE - 1

# move flags
const F_CAP := 1
const F_EP := 2
const F_CK := 4
const F_CQ := 8
const F_DP := 16
const F_PROMO := 32

# piece types (internal): 1 P, 2 N, 3 B, 4 R, 5 Q, 6 K ; code = color*8 + type
const _MG_VALUE := [0, 82, 337, 365, 477, 1025, 0]
const _EG_VALUE := [0, 94, 281, 297, 512, 936, 0]
const _PHASE_W := [0, 0, 1, 1, 2, 4, 0]
const _ORD_VAL := [0, 1, 3, 3, 5, 9, 20]
const _CAP_VAL := [0, 100, 320, 330, 500, 900, 0]

# game enum <-> internal type
const _GAME_TO_INT := [0, 1, 4, 2, 3, 5, 6]   # NONE,PAWN,ROOK,KNIGHT,BISHOP,QUEEN,KING
const _INT_TO_GAME := [0, 1, 3, 4, 2, 5, 6]

const _MG_P := [0, 0, 0, 0, 0, 0, 0, 0, 98, 134, 61, 95, 68, 126, 34, -11, -6, 7, 26, 31, 65, 56, 25, -20, -14, 13, 6, 21, 23, 12, 17, -23, -27, -2, -5, 12, 17, 6, 10, -25, -26, -4, -4, -10, 3, 3, 33, -12, -35, -1, -20, -23, -15, 24, 38, -22, 0, 0, 0, 0, 0, 0, 0, 0]
const _MG_N := [-167, -89, -34, -49, 61, -97, -15, -107, -73, -41, 72, 36, 23, 62, 7, -17, -47, 60, 37, 65, 84, 129, 73, 44, -9, 17, 19, 53, 37, 69, 18, 22, -13, 4, 16, 13, 28, 19, 21, -8, -23, -9, 12, 10, 19, 17, 25, -16, -29, -53, -12, -3, -1, 18, -14, -19, -105, -21, -58, -33, -17, -28, -19, -23]
const _MG_B := [-29, 4, -82, -37, -25, -42, 7, -8, -26, 16, -18, -13, 30, 59, 18, -47, -16, 37, 43, 40, 35, 50, 37, -2, -4, 5, 19, 50, 37, 37, 7, -2, -6, 13, 13, 26, 34, 12, 10, 4, 0, 15, 15, 15, 14, 27, 18, 10, 4, 15, 16, 0, 7, 21, 33, 1, -33, -3, -14, -21, -13, -12, -39, -21]
const _MG_R := [32, 42, 32, 51, 63, 9, 31, 43, 27, 32, 58, 62, 80, 67, 26, 44, -5, 19, 26, 36, 17, 45, 61, 16, -24, -11, 7, 26, 24, 35, -8, -20, -36, -26, -12, -1, 9, -7, 6, -23, -45, -25, -16, -17, 3, 0, -5, -33, -44, -16, -20, -9, -1, 11, -6, -71, -19, -13, 1, 17, 16, 7, -37, -26]
const _MG_Q := [-28, 0, 29, 12, 59, 44, 43, 45, -24, -39, -5, 1, -16, 57, 28, 54, -13, -17, 7, 8, 29, 56, 47, 57, -27, -27, -16, -16, -1, 17, -2, 1, -9, -26, -9, -10, -2, -4, 3, -3, -14, 2, -11, -2, -5, 2, 14, 5, -35, -8, 11, 2, 8, 15, -3, 1, -1, -18, -9, 10, -15, -25, -31, -50]
const _MG_K := [-65, 23, 16, -15, -56, -34, 2, 13, 29, -1, -20, -7, -8, -4, -38, -29, -9, 24, 2, -16, -20, 6, 22, -22, -17, -20, -12, -27, -30, -25, -14, -36, -49, -1, -27, -39, -46, -44, -33, -51, -14, -14, -22, -46, -44, -30, -15, -27, 1, 7, -8, -64, -43, -16, 9, 8, -15, 36, 12, -54, 8, -28, 24, 14]
const _EG_P := [0, 0, 0, 0, 0, 0, 0, 0, 178, 173, 158, 134, 147, 132, 165, 187, 94, 100, 85, 67, 56, 53, 82, 84, 32, 24, 13, 5, -2, 4, 17, 17, 13, 9, -3, -7, -7, -8, 3, -1, 4, 7, -6, 1, 0, -5, -1, -8, 13, 8, 8, 10, 13, 0, 2, -7, 0, 0, 0, 0, 0, 0, 0, 0]
const _EG_N := [-58, -38, -13, -28, -31, -27, -63, -99, -25, -8, -25, -2, -9, -25, -24, -52, -24, -20, 10, 9, -1, -9, -19, -41, -17, 3, 22, 22, 22, 11, 8, -18, -18, -6, 16, 25, 16, 17, 4, -18, -23, -3, -1, 15, 10, -3, -20, -22, -42, -20, -10, -5, -2, -20, -23, -44, -29, -51, -23, -15, -22, -18, -50, -64]
const _EG_B := [-14, -21, -11, -8, -7, -9, -17, -24, -8, -4, 7, -12, -3, -13, -4, -14, 2, -8, 0, -1, -2, 6, 0, 4, -3, 9, 12, 9, 14, 10, 3, 2, -6, 3, 13, 19, 7, 10, -3, -9, -12, -3, 8, 10, 13, 3, -7, -15, -14, -18, -7, -1, 4, -9, -15, -27, -23, -9, -23, -5, -9, -16, -5, -17]
const _EG_R := [13, 10, 18, 15, 12, 12, 8, 5, 11, 13, 13, 11, -3, 3, 8, 3, 7, 7, 7, 5, 4, -3, -5, -3, 4, 3, 13, 1, 2, 1, -1, 2, 3, 5, 8, 4, -5, -6, -8, -11, -4, 0, -5, -1, -7, -12, -8, -16, -6, -6, 0, 2, -9, -9, -11, -3, -9, 2, 3, -1, -5, -13, 4, -20]
const _EG_Q := [-9, 22, 22, 27, 27, 19, 10, 20, -17, 20, 32, 41, 58, 25, 30, 0, -20, 6, 9, 49, 47, 35, 19, 9, 3, 22, 24, 45, 57, 40, 57, 36, -18, 28, 19, 47, 31, 34, 39, 23, -16, -27, 15, 6, 9, 17, 10, 5, -22, -23, -30, -16, -16, -23, -36, -32, -33, -28, -22, -43, -5, -32, -20, -41]
const _EG_K := [-74, -35, -18, -18, -11, 15, 4, -17, -12, 17, 14, 17, 17, 38, 23, 11, 10, 17, 23, 15, 20, 45, 44, 13, -8, 22, 24, 27, 26, 33, 26, 3, -18, -4, 21, 24, 27, 23, 9, -11, -19, -3, 11, 21, 23, 16, 7, -9, -27, -11, 4, 13, 14, 4, -5, -17, -53, -34, -21, -11, -28, -14, -24, -43]

# ── Static tables (built once; read-only afterwards) ───────────────────────
static var _tables_ready := false
static var _KN: Array = []
static var _KG: Array = []
static var _RAY: Array = []
static var _PATT: Array = []
static var _PST_MG := PackedInt32Array()
static var _PST_EG := PackedInt32Array()
static var _ZOB := PackedInt64Array()      # [code*64+sq], castle(16), ep(8), side
static var _CMASK := PackedInt32Array()

const _ZOB_CASTLE := 16 * 64
const _ZOB_EP := 16 * 64 + 16
const _ZOB_SIDE := 16 * 64 + 24

const _DIRS := [[0, 1], [0, -1], [1, 0], [-1, 0], [1, 1], [1, -1], [-1, 1], [-1, -1]]  # [dfile, drank]

static func ensure_tables() -> void:
	if _tables_ready:
		return
	_KN = []
	_KG = []
	_RAY = []
	_PATT = [[], []]
	for sq in 64:
		var f := sq & 7
		var r := sq >> 3
		var kn := PackedInt32Array()
		for o in [[1, 2], [2, 1], [2, -1], [1, -2], [-1, -2], [-2, -1], [-2, 1], [-1, 2]]:
			var nf: int = f + o[0]
			var nr: int = r + o[1]
			if nf >= 0 and nf < 8 and nr >= 0 and nr < 8:
				kn.append(nr * 8 + nf)
		_KN.append(kn)
		var kg := PackedInt32Array()
		for d in _DIRS:
			var nf2: int = f + d[0]
			var nr2: int = r + d[1]
			if nf2 >= 0 and nf2 < 8 and nr2 >= 0 and nr2 < 8:
				kg.append(nr2 * 8 + nf2)
		_KG.append(kg)
		for d in _DIRS:
			var ray := PackedInt32Array()
			var cf: int = f + d[0]
			var cr: int = r + d[1]
			while cf >= 0 and cf < 8 and cr >= 0 and cr < 8:
				ray.append(cr * 8 + cf)
				cf += d[0]
				cr += d[1]
			_RAY.append(ray)
		# squares from which a pawn of colour c attacks sq
		for c in 2:
			var src := PackedInt32Array()
			var pr: int = r - 1 if c == 0 else r + 1
			if pr >= 0 and pr < 8:
				if f > 0:
					src.append(pr * 8 + f - 1)
				if f < 7:
					src.append(pr * 8 + f + 1)
			_PATT[c].append(src)

	# piece-square tables (material included), white positive / black negative
	var mg_raw := [_MG_P, _MG_N, _MG_B, _MG_R, _MG_Q, _MG_K]
	var eg_raw := [_EG_P, _EG_N, _EG_B, _EG_R, _EG_Q, _EG_K]
	_PST_MG = PackedInt32Array()
	_PST_MG.resize(16 * 64)
	_PST_EG = PackedInt32Array()
	_PST_EG.resize(16 * 64)
	for t in range(1, 7):
		for sq in 64:
			var raw: int = (7 - (sq >> 3)) * 8 + (sq & 7)
			var mgv: int = _MG_VALUE[t] + mg_raw[t - 1][raw]
			var egv: int = _EG_VALUE[t] + eg_raw[t - 1][raw]
			_PST_MG[t * 64 + sq] = mgv
			_PST_EG[t * 64 + sq] = egv
			var bsq: int = sq ^ 56
			var braw: int = (7 - (bsq >> 3)) * 8 + (bsq & 7)
			_PST_MG[(8 + t) * 64 + sq] = -(_MG_VALUE[t] + mg_raw[t - 1][braw])
			_PST_EG[(8 + t) * 64 + sq] = -(_EG_VALUE[t] + eg_raw[t - 1][braw])

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5EED1234
	_ZOB = PackedInt64Array()
	_ZOB.resize(16 * 64 + 16 + 8 + 1)
	for i in _ZOB.size():
		_ZOB[i] = (rng.randi() << 32) ^ rng.randi()

	_CMASK = PackedInt32Array()
	_CMASK.resize(64)
	for i in 64:
		_CMASK[i] = 15
	_CMASK[4] = 15 & ~3     # e1: white king moved
	_CMASK[60] = 15 & ~12   # e8
	_CMASK[7] = 15 & ~1     # h1 rook (kingside)
	_CMASK[0] = 15 & ~2     # a1 rook
	_CMASK[63] = 15 & ~4    # h8
	_CMASK[56] = 15 & ~8    # a8
	_tables_ready = true

# ── Instance state ─────────────────────────────────────────────────────────
var bd := PackedInt32Array()
var side := 0
var castle := 0
var ep := -1
var halfmove := 0
var hash := 0
var mg := 0
var eg := 0
var phase := 0
var cnt := PackedInt32Array()
var ksq := PackedInt32Array([4, 60])

var _sp := 0
var _u_cap := PackedInt32Array()
var _u_castle := PackedInt32Array()
var _u_ep := PackedInt32Array()
var _u_half := PackedInt32Array()
var _u_hash := PackedInt64Array()
var _u_mg := PackedInt32Array()
var _u_eg := PackedInt32Array()
var _u_phase := PackedInt32Array()

var _mvs := PackedInt32Array()
var _scs := PackedInt32Array()
var _path := PackedInt64Array()
var _killers := PackedInt32Array()
var _history := PackedInt32Array()
var _tt_key := PackedInt64Array()
var _tt_data := PackedInt64Array()

var _KNl: Array
var _KGl: Array
var _RAYl: Array
var _PATTl: Array
var _PMG: PackedInt32Array
var _PEG: PackedInt32Array
var _Z: PackedInt64Array
var _CM: PackedInt32Array

var _nodes := 0
var _deadline := 0
var _stop := false
var _seldepth := 0

func _init() -> void:
	ensure_tables()
	_KNl = _KN
	_KGl = _KG
	_RAYl = _RAY
	_PATTl = _PATT
	_PMG = _PST_MG
	_PEG = _PST_EG
	_Z = _ZOB
	_CM = _CMASK
	bd.resize(64)
	cnt.resize(16)
	for a in [_u_cap, _u_castle, _u_ep, _u_half, _u_mg, _u_eg, _u_phase]:
		pass
	_u_cap.resize(1024)
	_u_castle.resize(1024)
	_u_ep.resize(1024)
	_u_half.resize(1024)
	_u_hash.resize(1024)
	_u_mg.resize(1024)
	_u_eg.resize(1024)
	_u_phase.resize(1024)
	_mvs.resize((MAX_PLY + 2) * 256)
	_scs.resize((MAX_PLY + 2) * 256)
	_path.resize(MAX_PLY + 4)
	_killers.resize((MAX_PLY + 2) * 2)
	_history.resize(16 * 64)
	_tt_key.resize(TT_SIZE)
	_tt_data.resize(TT_SIZE)

func clear_tt() -> void:
	_tt_key.fill(0)
	_tt_data.fill(0)

# ── Position setup ─────────────────────────────────────────────────────────
func _recompute() -> void:
	hash = 0
	mg = 0
	eg = 0
	phase = 0
	cnt.fill(0)
	for sq in 64:
		var pc := bd[sq]
		if pc == 0:
			continue
		hash ^= _Z[pc * 64 + sq]
		mg += _PMG[pc * 64 + sq]
		eg += _PEG[pc * 64 + sq]
		phase += _PHASE_W[pc & 7]
		cnt[pc] += 1
		if (pc & 7) == 6:
			ksq[pc >> 3] = sq
	if side == 1:
		hash ^= _Z[_ZOB_SIDE]
	hash ^= _Z[_ZOB_CASTLE + castle]
	if ep >= 0:
		hash ^= _Z[_ZOB_EP + (ep & 7)]
	_sp = 0

## Standard FEN (internal coordinates). Used by tests.
func set_fen(fen: String) -> void:
	var parts := fen.split(" ")
	bd.fill(0)
	var rank := 7
	var file := 0
	for ch in parts[0]:
		if ch == "/":
			rank -= 1
			file = 0
		elif ch >= "1" and ch <= "8":
			file += int(ch)
		else:
			var t := "pnbrqk".find(ch.to_lower()) + 1
			var color := 0 if ch == ch.to_upper() else 1
			bd[rank * 8 + file] = color * 8 + t
			file += 1
	side = 0 if parts[1] == "w" else 1
	castle = 0
	if parts.size() > 2:
		if parts[2].contains("K"): castle |= 1
		if parts[2].contains("Q"): castle |= 2
		if parts[2].contains("k"): castle |= 4
		if parts[2].contains("q"): castle |= 8
	ep = -1
	if parts.size() > 3 and parts[3] != "-":
		ep = (int(parts[3][1]) - 1) * 8 + (parts[3].unicode_at(0) - 97)
	halfmove = int(parts[4]) if parts.size() > 4 else 0
	_recompute()

## Position dictionary built by AIController._build_native_position().
func set_from_payload(p: Dictionary) -> void:
	bd.fill(0)
	var packed: PackedInt32Array = p.get("board", PackedInt32Array())
	for i in 64:
		var code: int = packed[i] if i < packed.size() else 0
		if code == 0:
			continue
		var color := 0
		var t := code
		if code > 6:
			color = 1
			t = code - 6
		var row := i >> 3
		var col := i & 7
		bd[row * 8 + (7 - col)] = color * 8 + _GAME_TO_INT[t]
	side = int(p.get("active_color", 0))
	castle = int(p.get("castling_rights", 0)) & 15
	var epi := int(p.get("en_passant_index", -1))
	ep = -1
	if epi >= 0:
		ep = (epi >> 3) * 8 + (7 - (epi & 7))
	halfmove = int(p.get("halfmove_clock", 0))
	_recompute()

# ── Attacks ────────────────────────────────────────────────────────────────
func attacked(sq: int, by: int) -> bool:
	var base := by * 8
	for s in _PATTl[by][sq]:
		if bd[s] == base + 1:
			return true
	for s in _KNl[sq]:
		if bd[s] == base + 2:
			return true
	for s in _KGl[sq]:
		if bd[s] == base + 6:
			return true
	var bq := base + 3
	var rq := base + 4
	var qn := base + 5
	for d in 4:
		for s in _RAYl[sq * 8 + d]:
			var pc := bd[s]
			if pc != 0:
				if pc == rq or pc == qn:
					return true
				break
	for d in range(4, 8):
		for s in _RAYl[sq * 8 + d]:
			var pc2 := bd[s]
			if pc2 != 0:
				if pc2 == bq or pc2 == qn:
					return true
				break
	return false

func in_check() -> bool:
	return attacked(ksq[side], side ^ 1)

# ── Make / unmake ──────────────────────────────────────────────────────────
func _add(pc: int, sq: int) -> void:
	bd[sq] = pc
	hash ^= _Z[pc * 64 + sq]
	mg += _PMG[pc * 64 + sq]
	eg += _PEG[pc * 64 + sq]
	phase += _PHASE_W[pc & 7]
	cnt[pc] += 1

func _rem(pc: int, sq: int) -> void:
	bd[sq] = 0
	hash ^= _Z[pc * 64 + sq]
	mg -= _PMG[pc * 64 + sq]
	eg -= _PEG[pc * 64 + sq]
	phase -= _PHASE_W[pc & 7]
	cnt[pc] -= 1

func make(m: int) -> void:
	var from := m & 63
	var to := (m >> 6) & 63
	var promo := (m >> 12) & 7
	var fl := m >> 16
	var pc := bd[from]
	var us := side
	var d := _sp
	_u_cap[d] = bd[to]
	_u_castle[d] = castle
	_u_ep[d] = ep
	_u_half[d] = halfmove
	_u_hash[d] = hash
	_u_mg[d] = mg
	_u_eg[d] = eg
	_u_phase[d] = phase
	_sp = d + 1

	hash ^= _Z[_ZOB_CASTLE + castle]
	if ep >= 0:
		hash ^= _Z[_ZOB_EP + (ep & 7)]
	halfmove += 1
	if (pc & 7) == 1:
		halfmove = 0
	if fl & F_EP:
		var csq := to - 8 if us == 0 else to + 8
		_rem(bd[csq], csq)
		halfmove = 0
	elif bd[to] != 0:
		_rem(bd[to], to)
		halfmove = 0
	_rem(pc, from)
	if promo != 0:
		_add(us * 8 + promo, to)
	else:
		_add(pc, to)
	if fl & F_CK:
		var rb := 0 if us == 0 else 56
		_rem(bd[rb + 7], rb + 7)
		_add(us * 8 + 4, rb + 5)
	elif fl & F_CQ:
		var rb2 := 0 if us == 0 else 56
		_rem(bd[rb2], rb2)
		_add(us * 8 + 4, rb2 + 3)
	if (pc & 7) == 6:
		ksq[us] = to
	castle &= _CM[from] & _CM[to]
	hash ^= _Z[_ZOB_CASTLE + castle]
	ep = -1
	if fl & F_DP:
		ep = (from + to) >> 1
		hash ^= _Z[_ZOB_EP + (ep & 7)]
	side = us ^ 1
	hash ^= _Z[_ZOB_SIDE]

func unmake(m: int) -> void:
	var from := m & 63
	var to := (m >> 6) & 63
	var promo := (m >> 12) & 7
	var fl := m >> 16
	var us := side ^ 1
	side = us
	_sp -= 1
	var d := _sp
	var cap := _u_cap[d]
	# restore board pieces directly (hash/eval restored from stack)
	var moved := bd[to]
	if promo != 0:
		cnt[moved] -= 1
		moved = us * 8 + 1
		cnt[moved] += 1
	else:
		pass
	bd[from] = moved
	bd[to] = 0
	if fl & F_EP:
		var csq := to - 8 if us == 0 else to + 8
		var pawn := (us ^ 1) * 8 + 1
		bd[csq] = pawn
		cnt[pawn] += 1
	elif cap != 0:
		bd[to] = cap
		cnt[cap] += 1
	if fl & F_CK:
		var rb := 0 if us == 0 else 56
		bd[rb + 7] = us * 8 + 4
		bd[rb + 5] = 0
	elif fl & F_CQ:
		var rb2 := 0 if us == 0 else 56
		bd[rb2] = us * 8 + 4
		bd[rb2 + 3] = 0
	if (moved & 7) == 6:
		ksq[us] = from
	castle = _u_castle[d]
	ep = _u_ep[d]
	halfmove = _u_half[d]
	hash = _u_hash[d]
	mg = _u_mg[d]
	eg = _u_eg[d]
	phase = _u_phase[d]

func _make_null() -> void:
	var d := _sp
	_u_ep[d] = ep
	_u_hash[d] = hash
	_u_half[d] = halfmove
	_sp = d + 1
	if ep >= 0:
		hash ^= _Z[_ZOB_EP + (ep & 7)]
	ep = -1
	halfmove += 1
	side ^= 1
	hash ^= _Z[_ZOB_SIDE]

func _unmake_null() -> void:
	_sp -= 1
	side ^= 1
	ep = _u_ep[_sp]
	hash = _u_hash[_sp]
	halfmove = _u_half[_sp]

# ── Move generation (pseudo-legal) ─────────────────────────────────────────
func gen(base: int, caps_only: bool) -> int:
	var n := 0
	var us := side
	var them := us ^ 1
	for sq in 64:
		var pc := bd[sq]
		if pc == 0 or (pc >> 3) != us:
			continue
		var t := pc & 7
		if t == 1:
			var dir := 8 if us == 0 else -8
			var f := sq & 7
			var fwd := sq + dir
			var promo_next := (fwd >= 56) if us == 0 else (fwd < 8)
			if bd[fwd] == 0:
				if promo_next:
					_mvs[base + n] = sq | (fwd << 6) | (5 << 12) | (F_PROMO << 16)
					n += 1
					if not caps_only:
						_mvs[base + n] = sq | (fwd << 6) | (4 << 12) | (F_PROMO << 16)
						n += 1
						_mvs[base + n] = sq | (fwd << 6) | (3 << 12) | (F_PROMO << 16)
						n += 1
						_mvs[base + n] = sq | (fwd << 6) | (2 << 12) | (F_PROMO << 16)
						n += 1
				elif not caps_only:
					_mvs[base + n] = sq | (fwd << 6)
					n += 1
					var srank := 1 if us == 0 else 6
					if (sq >> 3) == srank and bd[fwd + dir] == 0:
						_mvs[base + n] = sq | ((fwd + dir) << 6) | (F_DP << 16)
						n += 1
			for df in [-1, 1]:
				var nf: int = f + df
				if nf < 0 or nf > 7:
					continue
				var to: int = fwd + df
				var tp := bd[to]
				if tp != 0 and (tp >> 3) == them:
					if promo_next:
						_mvs[base + n] = sq | (to << 6) | (5 << 12) | ((F_PROMO | F_CAP) << 16)
						n += 1
						if not caps_only:
							_mvs[base + n] = sq | (to << 6) | (4 << 12) | ((F_PROMO | F_CAP) << 16)
							n += 1
							_mvs[base + n] = sq | (to << 6) | (3 << 12) | ((F_PROMO | F_CAP) << 16)
							n += 1
							_mvs[base + n] = sq | (to << 6) | (2 << 12) | ((F_PROMO | F_CAP) << 16)
							n += 1
					else:
						_mvs[base + n] = sq | (to << 6) | (F_CAP << 16)
						n += 1
				elif tp == 0 and to == ep:
					_mvs[base + n] = sq | (to << 6) | ((F_CAP | F_EP) << 16)
					n += 1
		elif t == 2 or t == 6:
			var tl: PackedInt32Array = _KNl[sq] if t == 2 else _KGl[sq]
			for to in tl:
				var tp2 := bd[to]
				if tp2 == 0:
					if not caps_only:
						_mvs[base + n] = sq | (to << 6)
						n += 1
				elif (tp2 >> 3) == them:
					_mvs[base + n] = sq | (to << 6) | (F_CAP << 16)
					n += 1
			if t == 6 and not caps_only:
				var rb := 0 if us == 0 else 56
				if sq == rb + 4:
					if (castle & (1 if us == 0 else 4)) != 0 and bd[rb + 5] == 0 and bd[rb + 6] == 0 \
							and not attacked(rb + 4, them) and not attacked(rb + 5, them) and not attacked(rb + 6, them):
						_mvs[base + n] = sq | ((rb + 6) << 6) | (F_CK << 16)
						n += 1
					if (castle & (2 if us == 0 else 8)) != 0 and bd[rb + 3] == 0 and bd[rb + 2] == 0 and bd[rb + 1] == 0 \
							and not attacked(rb + 4, them) and not attacked(rb + 3, them) and not attacked(rb + 2, them):
						_mvs[base + n] = sq | ((rb + 2) << 6) | (F_CQ << 16)
						n += 1
		else:
			var d0 := 4 if t == 3 else 0
			var d1 := 4 if t == 4 else 8
			for d in range(d0, d1):
				for to in _RAYl[sq * 8 + d]:
					var tp3 := bd[to]
					if tp3 == 0:
						if not caps_only:
							_mvs[base + n] = sq | (to << 6)
							n += 1
					else:
						if (tp3 >> 3) == them:
							_mvs[base + n] = sq | (to << 6) | (F_CAP << 16)
							n += 1
						break
	return n

# ── Move ordering ──────────────────────────────────────────────────────────
func _score_moves(base: int, n: int, ttm: int, ply: int) -> void:
	var k1 := _killers[ply * 2]
	var k2 := _killers[ply * 2 + 1]
	for i in n:
		var m := _mvs[base + i]
		var s := 0
		if m == ttm:
			s = 10000000
		else:
			var fl := m >> 16
			var from := m & 63
			var to := (m >> 6) & 63
			if fl & F_CAP:
				var victim := 1 if (fl & F_EP) else (bd[to] & 7)
				s = 2000000 + _ORD_VAL[victim] * 16 - (bd[from] & 7)
			elif fl & F_PROMO:
				s = 1900000 + ((m >> 12) & 7)
			elif m == k1:
				s = 1500000
			elif m == k2:
				s = 1400000
			else:
				s = _history[bd[from] * 64 + to]
		_scs[base + i] = s

func _pick(base: int, n: int, i: int) -> int:
	var best := i
	var bs := _scs[base + i]
	for j in range(i + 1, n):
		if _scs[base + j] > bs:
			bs = _scs[base + j]
			best = j
	if best != i:
		var tm := _mvs[base + i]
		_mvs[base + i] = _mvs[base + best]
		_mvs[base + best] = tm
		var ts := _scs[base + i]
		_scs[base + i] = _scs[base + best]
		_scs[base + best] = ts
	return _mvs[base + i]

# ── Evaluation (side-to-move perspective) ──────────────────────────────────
func evaluate() -> int:
	var p := phase
	if p > 24:
		p = 24
	var sc := (mg * p + eg * (24 - p)) / 24
	if cnt[3] >= 2:
		sc += 28
	if cnt[11] >= 2:
		sc -= 28
	if p >= 8:
		# King safety (middlegame only): pawn shield and enemy pieces near the king.
		sc += (_king_safety(0) - _king_safety(1)) * p / 24
	return (sc if side == 0 else -sc) + 10

const _KUNIT := [0, 0, 2, 2, 3, 5, 0, 0]   # attack weight by piece type (P N B R Q K)

func _king_safety(c: int) -> int:
	var ks := ksq[c]
	var kf := ks & 7
	var kr := ks >> 3
	var pawn := c * 8 + 1
	var dr1 := 1 if c == 0 else -1
	var sc := 0
	for df in range(-1, 2):
		var f := kf + df
		if f < 0 or f > 7:
			continue
		var r1 := kr + dr1
		var r2 := kr + 2 * dr1
		if r1 >= 0 and r1 < 8 and bd[r1 * 8 + f] == pawn:
			sc += 10
		elif r2 >= 0 and r2 < 8 and bd[r2 * 8 + f] == pawn:
			sc += 5
		else:
			sc -= 10
	var units := 0
	var foe := c ^ 1
	for dr in range(-2, 3):
		var r := kr + dr
		if r < 0 or r > 7:
			continue
		for df2 in range(-2, 3):
			var f2 := kf + df2
			if f2 < 0 or f2 > 7:
				continue
			var pc := bd[r * 8 + f2]
			if pc != 0 and (pc >> 3) == foe:
				units += _KUNIT[pc & 7]
	sc -= mini(units * units * 2, 120)
	return sc

func _has_pieces(color: int) -> bool:
	var b := color * 8
	return cnt[b + 2] + cnt[b + 3] + cnt[b + 4] + cnt[b + 5] > 0

# ── Transposition table ────────────────────────────────────────────────────
func _tt_store(depth: int, flag: int, score: int, m: int, ply: int) -> void:
	var idx := hash & TT_MASK
	if score > MATE - 200:
		score += ply
	elif score < -MATE + 200:
		score -= ply
	_tt_key[idx] = hash
	_tt_data[idx] = (m & 0x3FFFFF) | (depth << 22) | (flag << 30) | ((score + 131072) << 32)

# ── Search ─────────────────────────────────────────────────────────────────
func _time_up() -> bool:
	if _stop:
		return true
	if (_nodes & 2047) == 0 and Time.get_ticks_msec() >= _deadline:
		_stop = true
	return _stop

func qsearch(alpha: int, beta: int, ply: int) -> int:
	_nodes += 1
	if _time_up():
		return 0
	var stand := evaluate()
	if ply >= MAX_PLY - 1:
		return stand
	if stand >= beta:
		return stand
	if stand > alpha:
		alpha = stand
	var base := ply * 256
	var n := gen(base, true)
	_score_moves(base, n, 0, ply)
	for i in n:
		var m := _pick(base, n, i)
		var fl := m >> 16
		if not (fl & F_PROMO):
			var victim := 1 if (fl & F_EP) else (bd[(m >> 6) & 63] & 7)
			if stand + _CAP_VAL[victim] + 200 < alpha:
				continue
		make(m)
		if attacked(ksq[side ^ 1], side):
			unmake(m)
			continue
		var score := -qsearch(-beta, -alpha, ply + 1)
		unmake(m)
		if _stop:
			return 0
		if score > alpha:
			alpha = score
			if alpha >= beta:
				return alpha
	return alpha

func search(depth: int, alpha: int, beta: int, ply: int, can_null: bool) -> int:
	_nodes += 1
	if _time_up():
		return 0
	_path[ply] = hash
	if ply > 0:
		if halfmove >= 100:
			return 0
		var lim := mini(halfmove, ply)
		var k := 2
		while k <= lim:
			if _path[ply - k] == hash:
				return 0
			k += 2
		alpha = maxi(alpha, -MATE + ply)
		beta = mini(beta, MATE - ply - 1)
		if alpha >= beta:
			return alpha
	if ply >= MAX_PLY - 1:
		return evaluate()
	var chk := attacked(ksq[side], side ^ 1)
	if chk and ply < MAX_PLY - 8:
		depth += 1
	if depth <= 0:
		return qsearch(alpha, beta, ply)

	var is_pv := beta - alpha > 1
	var ttm := 0
	var idx := hash & TT_MASK
	if _tt_key[idx] == hash:
		var data := _tt_data[idx]
		ttm = int(data & 0x3FFFFF)
		var td := int((data >> 22) & 0xFF)
		var tf := int((data >> 30) & 3)
		var ts := int((data >> 32) & 0x3FFFF) - 131072
		if ts > MATE - 200:
			ts -= ply
		elif ts < -MATE + 200:
			ts += ply
		if td >= depth and ply > 0 and not is_pv:
			if tf == 0:
				return ts
			if tf == 1 and ts >= beta:
				return ts
			if tf == 2 and ts <= alpha:
				return ts

	var static_eval := 0
	if not chk:
		static_eval = evaluate()
		# reverse futility
		if not is_pv and depth <= 3 and static_eval - 110 * depth >= beta and absi(beta) < MATE - 200:
			return static_eval
		# null move
		if can_null and not is_pv and depth >= 3 and static_eval >= beta and _has_pieces(side):
			var r := 2 + depth / 6
			_make_null()
			var ns := -search(depth - 1 - r, -beta, -beta + 1, ply + 1, false)
			_unmake_null()
			if _stop:
				return 0
			if ns >= beta:
				return beta if ns >= MATE - 200 else ns

	var base := ply * 256
	var n := gen(base, false)
	_score_moves(base, n, ttm, ply)
	var best := -INF
	var best_m := 0
	var orig_alpha := alpha
	var legal := 0
	for i in n:
		var m := _pick(base, n, i)
		var fl := m >> 16
		var quiet := (fl & (F_CAP | F_PROMO)) == 0
		make(m)
		if attacked(ksq[side ^ 1], side):
			unmake(m)
			continue
		legal += 1
		# futility pruning of late quiet moves
		if quiet and not chk and depth <= 2 and legal > 1 and not is_pv \
				and static_eval + 130 * depth <= alpha and absi(alpha) < MATE - 200:
			unmake(m)
			continue
		var score := 0
		if legal == 1:
			score = -search(depth - 1, -beta, -alpha, ply + 1, true)
		else:
			var red := 0
			if depth >= 3 and legal > 3 and quiet and not chk:
				red = 1 + (1 if legal > 8 else 0) + (1 if depth > 6 else 0)
				if is_pv:
					red = maxi(red - 1, 0)
			score = -search(depth - 1 - red, -alpha - 1, -alpha, ply + 1, true)
			if score > alpha and red > 0:
				score = -search(depth - 1, -alpha - 1, -alpha, ply + 1, true)
			if score > alpha and score < beta:
				score = -search(depth - 1, -beta, -alpha, ply + 1, true)
		unmake(m)
		if _stop:
			return 0
		if score > best:
			best = score
			best_m = m
			if score > alpha:
				alpha = score
				if alpha >= beta:
					if quiet:
						if _killers[ply * 2] != m:
							_killers[ply * 2 + 1] = _killers[ply * 2]
							_killers[ply * 2] = m
						var hi := bd[m & 63] * 64 + ((m >> 6) & 63)
						# piece already moved back by unmake -> bd[from] is the mover
						_history[hi] = mini(_history[hi] + depth * depth, 900000)
					break
	if legal == 0:
		return -MATE + ply if chk else 0
	var flag := 0
	if best >= beta:
		flag = 1
	elif best <= orig_alpha:
		flag = 2
	_tt_store(depth, flag, best, best_m, ply)
	return best

# ── Root ───────────────────────────────────────────────────────────────────
func _root_moves() -> PackedInt32Array:
	var out := PackedInt32Array()
	var n := gen(0, false)
	for i in n:
		var m := _mvs[i]
		make(m)
		var ok := not attacked(ksq[side ^ 1], side)
		unmake(m)
		if ok:
			out.append(m)
	return out

func perft(depth: int, ply: int = 0) -> int:
	if depth == 0:
		return 1
	var base := ply * 256
	var n := gen(base, false)
	var total := 0
	for i in n:
		var m := _mvs[base + i]
		make(m)
		if not attacked(ksq[side ^ 1], side):
			total += perft(depth - 1, ply + 1)
		unmake(m)
	return total

## difficulty: 1 casual, 2 challenger, 3 master. Returns a payload dictionary
## in the same shape the native extension returned.
func find_best_move(position: Dictionary, max_depth: int, time_ms: int) -> Dictionary:
	set_from_payload(position)
	var difficulty := int(position.get("difficulty", 3))
	return _think(max_depth, time_ms, difficulty, float(position.get("duel_p", 1.0)))

func _think(max_depth: int, time_ms: int, difficulty: int, duel_p: float = 1.0) -> Dictionary:
	var start := Time.get_ticks_msec()
	if difficulty <= 1:
		max_depth = mini(max_depth, 3)
		time_ms = mini(time_ms, 900)
	elif difficulty == 2:
		max_depth = mini(max_depth, 6)
		time_ms = mini(time_ms, 2500)
	else:
		time_ms = mini(time_ms, 9000)
	max_depth = clampi(max_depth, 1, MAX_PLY - 8)
	_deadline = start + maxi(time_ms, 50)
	_stop = false
	_nodes = 0
	for i in _history.size():
		_history[i] = _history[i] >> 1
	_killers.fill(0)

	var roots := _root_moves()
	if roots.is_empty():
		return {"ok": false}
	if roots.size() == 1:
		return _payload(roots[0], 0, 0)

	var best_m := roots[0]
	var best_score := -INF
	var reached := 0
	var idx0 := hash & TT_MASK
	if _tt_key[idx0] == hash:
		var tm := int(_tt_data[idx0] & 0x3FFFFF)
		var at := roots.find(tm)
		if at > 0:
			roots[at] = roots[0]
			roots[0] = tm
		best_m = roots[0]

	for depth in range(1, max_depth + 1):
		var alpha := -INF
		var beta := INF
		var iter_best := 0
		var iter_score := -INF
		for i in roots.size():
			var m := roots[i]
			make(m)
			var score := 0
			if i == 0:
				score = -search(depth - 1, -beta, -alpha, 1, true)
			else:
				score = -search(depth - 1, -alpha - 1, -alpha, 1, true)
				if score > alpha and not _stop:
					score = -search(depth - 1, -beta, -alpha, 1, true)
			unmake(m)
			if _stop:
				break
			if score > iter_score:
				iter_score = score
				iter_best = m
				if score > alpha:
					alpha = score
		if iter_best != 0 and (not _stop or iter_score > best_score - 0):
			# a completed iteration, or a partial one that found a move at least as good
			if not _stop or iter_score >= best_score:
				best_m = iter_best
				best_score = iter_score
		if _stop:
			break
		reached = depth
		# move the best move to the front for the next iteration
		var at2 := roots.find(best_m)
		if at2 > 0:
			roots[at2] = roots[0]
			roots[0] = best_m
		var elapsed := Time.get_ticks_msec() - start
		if best_score > MATE - 100 or best_score < -MATE + 100:
			if depth >= 4:
				break
		if elapsed * 2 > time_ms:
			break

	# FPS duels: a capture only succeeds if the attacker wins the shoot-out; when it
	# fails the turn is simply lost. Re-rank captures with that in mind.
	if duel_p < 1.0 and reached >= 2 and roots.size() > 1:
		best_m = _duel_adjust(roots, best_m, reached, duel_p, time_ms)

	# Casual: choose among near-best moves so the opponent is beatable.
	if difficulty <= 1 and roots.size() > 1:
		best_m = _casual_pick(roots, maxi(reached, 2), best_m, best_score)
	return _payload(best_m, best_score, reached)

## Expected value of the best move and every capture, where a capture succeeds
## with probability duel_p and otherwise burns the turn (a null move; if the side
## to move is in check, failing is as bad as being mated).
func _duel_adjust(roots: PackedInt32Array, best_m: int, reached: int, duel_p: float, time_ms: int) -> int:
	var cands: Array = [best_m]
	var has_capture := false
	for m in roots:
		if (m >> 16) & F_CAP:
			has_capture = true
			if m != best_m:
				cands.append(m)
	if not has_capture:
		return best_m
	_stop = false
	_deadline = Time.get_ticks_msec() + maxi(300, time_ms / 2)
	var d := maxi(reached - 1, 1)
	var chk := attacked(ksq[side], side ^ 1)
	var best_v := -INF * 4
	var pick := best_m
	for m in cands:
		make(m)
		var s_ok := -search(d - 1, -INF, INF, 1, true)
		unmake(m)
		if _stop:
			return best_m
		var v := s_ok
		if (m >> 16) & F_CAP:
			var s_fail := 0
			if chk:
				s_fail = -MATE + 1
			else:
				_make_null()
				s_fail = -search(d - 1, -INF, INF, 1, true)
				_unmake_null()
				if _stop:
					return best_m
			v = int(duel_p * s_ok + (1.0 - duel_p) * s_fail)
		if v > best_v:
			best_v = v
			pick = m
	return pick

func _casual_pick(roots: PackedInt32Array, depth: int, best_m: int, best_score: int) -> int:
	_stop = false
	_deadline = Time.get_ticks_msec() + 800
	var scored: Array = []
	for m in roots:
		make(m)
		var s := -search(depth - 1, -INF, INF, 1, true)
		unmake(m)
		if _stop:
			return best_m
		scored.append([s, m])
	var top := -INF
	for e in scored:
		top = maxi(top, e[0])
	var margin := 100 if randf() < 0.25 else 40
	var pool: Array = []
	for e in scored:
		if e[0] >= top - margin:
			pool.append(e[1])
	if pool.is_empty():
		return best_m
	return pool[randi() % pool.size()]

func _payload(m: int, score: int, depth: int) -> Dictionary:
	var from := m & 63
	var to := (m >> 6) & 63
	var promo := (m >> 12) & 7
	var fl := m >> 16
	var pc := bd[from]
	var mt := 0
	if fl & F_CK:
		mt = 3
	elif fl & F_CQ:
		mt = 4
	elif fl & F_EP:
		mt = 2
	elif fl & F_PROMO:
		mt = 6 if (fl & F_CAP) else 5
	elif fl & F_CAP:
		mt = 1
	return {
		"ok": true,
		"from_col": 7 - (from & 7),
		"from_row": from >> 3,
		"to_col": 7 - (to & 7),
		"to_row": to >> 3,
		"move_type": mt,
		"piece_type": _INT_TO_GAME[pc & 7],
		"piece_color": pc >> 3,
		"promotion_type": _INT_TO_GAME[promo] if promo != 0 else 5,
		"score": score,
		"reached_depth": depth,
		"nodes": _nodes,
	}
