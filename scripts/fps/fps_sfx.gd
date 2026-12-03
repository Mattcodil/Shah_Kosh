## fps_sfx.gd
## Synthesised placeholder sound effects (no audio assets needed).
## Streams are generated once and cached.

class_name FpsSfx
extends RefCounted

const RATE := 22050

static var _cache: Dictionary = {}

static func shot(kind: String) -> AudioStreamWAV:
	var key := "shot_" + kind
	if _cache.has(key):
		return _cache[key]
	# Layered gunshot. Each kind sets how loud each layer is:
	#   crack  : supersonic bullet crack (sharp, bright, very short)
	#   boom   : muzzle blast (low, sub-bass heavy, longer)
	#   body   : mid-range "bark" of the barrel
	#   mech   : action / bolt click right after the shot
	#   room   : how much echo comes back off walls (open courtyard = small)
	#   dur    : total length of the sample (seconds)
	var p := {"dur": 0.9, "crack": 1.0, "boom": 0.8, "body": 0.5, "mech": 0.25, "room": 0.25,
			"boom_hz": 80.0, "crack_hz": 3400.0}
	match kind:
		"smg":     p = {"dur": 0.5, "crack": 1.4, "boom": 0.55, "body": 0.45, "mech": 0.35, "room": 0.2, "boom_hz": 110.0, "crack_hz": 4200.0}
		"shotgun": p = {"dur": 1.2, "crack": 0.9, "boom": 1.3, "body": 0.8, "mech": 0.5, "room": 0.35, "boom_hz": 62.0, "crack_hz": 2600.0}
		"g3":      p = {"dur": 1.0, "crack": 2.0, "boom": 0.9, "body": 0.55, "mech": 0.3, "room": 0.3, "boom_hz": 75.0, "crack_hz": 3000.0}
		"ak":      p = {"dur": 0.8, "crack": 1.8, "boom": 0.8, "body": 0.6, "mech": 0.3, "room": 0.25, "boom_hz": 85.0, "crack_hz": 3300.0}
		"deagle":  p = {"dur": 1.0, "crack": 1.3, "boom": 1.2, "body": 0.6, "mech": 0.4, "room": 0.3, "boom_hz": 58.0, "crack_hz": 2800.0}
		"pistol":  p = {"dur": 0.7, "crack": 1.4, "boom": 0.7, "body": 0.5, "mech": 0.45, "room": 0.25, "boom_hz": 95.0, "crack_hz": 3600.0}
	var s := _gunshot_layers(p)
	_cache[key] = s
	return s

static func reload_click() -> AudioStreamWAV:
	if _cache.has("reload"):
		return _cache["reload"]
	var n := int(RATE * 0.8)
	var data := PackedFloat32Array()
	data.resize(n)
	for click_t: float in [0.12, 0.55]:
		var start := int(click_t * RATE)
		for i in range(int(RATE * 0.05)):
			if start + i >= n:
				break
			data[start + i] += (randf() * 2.0 - 1.0) * exp(-float(i) / (RATE * 0.008)) * 0.6
	var s := _to_stream(data)
	_cache["reload"] = s
	return s

static func empty_click() -> AudioStreamWAV:
	if _cache.has("empty"):
		return _cache["empty"]
	var n := int(RATE * 0.05)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in range(n):
		data[i] = (randf() * 2.0 - 1.0) * exp(-float(i) / (RATE * 0.006)) * 0.4
	var s := _to_stream(data)
	_cache["empty"] = s
	return s

static func hit_marker() -> AudioStreamWAV:
	if _cache.has("hit"):
		return _cache["hit"]
	var n := int(RATE * 0.07)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in range(n):
		var t := float(i) / RATE
		data[i] = sin(TAU * 1500.0 * t) * exp(-t * 55.0) * 0.5
	var s := _to_stream(data)
	_cache["hit"] = s
	return s

static func hurt() -> AudioStreamWAV:
	if _cache.has("hurt"):
		return _cache["hurt"]
	var n := int(RATE * 0.22)
	var data := PackedFloat32Array()
	data.resize(n)
	var y := 0.0
	for i in range(n):
		var t := float(i) / RATE
		y += 0.15 * ((randf() * 2.0 - 1.0) - y)
		data[i] = (sin(TAU * 70.0 * t) * 0.6 + y * 0.8) * exp(-t * 14.0)
	var s := _to_stream(data)
	_cache["hurt"] = s
	return s

static func _gunshot_layers(p: Dictionary) -> AudioStreamWAV:
	var dur: float = p["dur"]
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)

	# 1. Crack: a few-millisecond burst of bandpassed noise.
	var crack := _noise_filtered(n, "bp", float(p["crack_hz"]), 0.9, 0.0)
	# 2. Muzzle boom: sub-bass with a fast attack and a pitch drop.
	var boom := PackedFloat32Array()
	boom.resize(n)
	var boom_noise := _noise_filtered(n, "lp", 260.0, 0.7, 0.0)
	var f0: float = float(p["boom_hz"])
	var ph := 0.0
	for i in range(n):
		var t := float(i) / RATE
		var env_b := minf(t / 0.002, 1.0) * exp(-t * 9.0)
		var f := f0 * (1.0 + 1.6 * exp(-t * 30.0))   # quick pitch drop
		ph += TAU * f / RATE
		boom[i] = (sin(ph) * 0.9 + boom_noise[i] * 0.6) * env_b
	# 3. Body bark: mid band, short decay.
	var body := _noise_filtered(n, "bp", 900.0, 0.7, 0.0)
	# 4. Action click: short bright tick after ~35 ms.
	var click := PackedFloat32Array()
	click.resize(n)
	var c0 := int(RATE * 0.035)
	for i in range(mini(int(RATE * 0.02), n - c0)):
		var t2 := float(i) / RATE
		click[c0 + i] = (randf() * 2.0 - 1.0) * exp(-t2 * 320.0)

	for i in range(n):
		var t := float(i) / RATE
		var env_c := exp(-t * 420.0)            # ~2.5 ms crack
		var env_k := exp(-t * 28.0)             # body decay
		out[i] = crack[i] * env_c * float(p["crack"]) \
			+ boom[i] * float(p["boom"]) \
			+ body[i] * env_k * float(p["body"]) * 0.8 \
			+ click[i] * float(p["mech"])

	# 5. Room: echoes off walls, each darker and quieter (filtered by a one-pole lowpass).
	var room := PackedFloat32Array()
	room.resize(n)
	var echoes := [[0.045, 0.6], [0.11, 0.38], [0.22, 0.22], [0.38, 0.12]]
	var src := out.duplicate()
	for e in echoes:
		var d := int(RATE * float(e[0]))
		var g: float = float(e[1]) * float(p["room"]) * 2.0
		var lp := 0.0
		for i in range(n - d):
			lp += 0.35 * (src[i] - lp)
			room[i + d] += lp * g
	for i in range(n):
		out[i] += room[i]

	# Normalise to a comfortable peak and fade the very end to avoid clicks.
	var peak := 0.0001
	for v in out:
		peak = maxf(peak, absf(v))
	var fade := int(RATE * 0.03)
	for i in range(n):
		var g2 := 0.92 / peak
		if i > n - fade:
			g2 *= float(n - i) / float(fade)
		out[i] *= g2
	return _to_stream(out)

## Biquad filter over freshly generated white noise. kind: "lp", "bp".
static func _noise_filtered(n: int, kind: String, freq: float, q: float, _unused: float) -> PackedFloat32Array:
	var w0 := TAU * freq / RATE
	var alpha := sin(w0) / (2.0 * q)
	var cw := cos(w0)
	var b0: float
	var b1: float
	var b2: float
	if kind == "lp":
		b0 = (1.0 - cw) * 0.5
		b1 = 1.0 - cw
		b2 = (1.0 - cw) * 0.5
	else:
		b0 = alpha
		b1 = 0.0
		b2 = -alpha
	var a0 := 1.0 + alpha
	var a1 := -2.0 * cw
	var a2 := 1.0 - alpha
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var x := randf() * 2.0 - 1.0
		var y := (b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		out[i] = y * 3.0   # the filters remove a lot of level; bring it back
	return out

static func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w
