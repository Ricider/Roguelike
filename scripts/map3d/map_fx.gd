# The 3D map's particles: every frame WorldMapView's effects (shots, blasts, smoke)
# are written as camera-facing puffs into one MultiMesh (puff.gdshader), so a whole
# battle is one draw call and an effect looks the same at any frame rate.
extends RefCounted
class_name MapFX

const MAX := 3000
var mm: MultiMesh = null
var _buf := PackedFloat32Array()
var count := 0
var lights: Array = [] # [[pos, colour, energy, range], ...] wanted this frame

func _init() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	_buf.resize(MAX * 20)

func begin() -> void:
	count = 0
	lights.clear()

func end() -> void:
	mm.visible_instance_count = count
	if count > 0:
		mm.buffer = _buf

func puff(p: Vector3, size: float, col: Color, kind: float = 0.0, seed_f: float = 0.0, heat: float = 0.0) -> void:
	if count >= MAX or col.a <= 0.003:
		return
	var o := count * 20
	_buf[o] = size; _buf[o + 1] = 0.0; _buf[o + 2] = 0.0; _buf[o + 3] = p.x
	_buf[o + 4] = 0.0; _buf[o + 5] = size; _buf[o + 6] = 0.0; _buf[o + 7] = p.y
	_buf[o + 8] = 0.0; _buf[o + 9] = 0.0; _buf[o + 10] = size; _buf[o + 11] = p.z
	_buf[o + 12] = col.r; _buf[o + 13] = col.g; _buf[o + 14] = col.b; _buf[o + 15] = col.a
	_buf[o + 16] = kind; _buf[o + 17] = seed_f; _buf[o + 18] = heat; _buf[o + 19] = 0.0
	count += 1

func glow(p: Vector3, size: float, col: Color) -> void:
	puff(p, size, col, 0.0)

func smoke(p: Vector3, size: float, col: Color, seed_f: float, heat: float = 0.0) -> void:
	puff(p, size, col, 1.0, seed_f, heat)

func streak(a: Vector3, b: Vector3, width: float, col: Color) -> void:
	if count >= MAX or col.a <= 0.003:
		return
	var h := (b - a) * 0.5
	var p := (a + b) * 0.5
	var o := count * 20
	_buf[o] = h.x; _buf[o + 1] = 0.0; _buf[o + 2] = 0.0; _buf[o + 3] = p.x
	_buf[o + 4] = h.y; _buf[o + 5] = width; _buf[o + 6] = 0.0; _buf[o + 7] = p.y
	_buf[o + 8] = h.z; _buf[o + 9] = 0.0; _buf[o + 10] = width; _buf[o + 11] = p.z
	_buf[o + 12] = col.r; _buf[o + 13] = col.g; _buf[o + 14] = col.b; _buf[o + 15] = col.a
	_buf[o + 16] = 2.0; _buf[o + 17] = 0.0; _buf[o + 18] = 0.0; _buf[o + 19] = 0.0
	count += 1

func light(p: Vector3, col: Color, energy: float, reach: float) -> void:
	lights.append([p, col, energy, reach])

static func rnd(i: int, salt: int) -> float: # a steady 0..1 per (particle, use)
	return fposmod(sin(float(i) * 12.9898 + float(salt) * 78.233) * 43758.5453, 1.0)

static func dir(i: int, salt: int, lift: float = 0.25) -> Vector3: # a steady direction, upwards by at least `lift`
	var a := rnd(i, salt) * TAU
	var y := lerpf(lift, 1.0, rnd(i, salt + 1))
	var h := sqrt(maxf(0.0, 1.0 - y * y))
	return Vector3(cos(a) * h, y, sin(a) * h)

# ------------------------------------------------------------ set pieces
# An explosion `t` seconds old, `r` hexes across.
func explosion(p: Vector3, t: float, r: float, salt: int, smoky: bool = true) -> void:
	if t < 0.0:
		return
	if t < 0.20:
		var f := 1.0 - t / 0.20
		glow(p + Vector3(0, 0.15 * r, 0), r * (1.9 + t * 4.0), Color(1.0, 0.60, 0.24, f * 0.9))
		glow(p + Vector3(0, 0.15 * r, 0), r * 0.8, Color(1.0, 0.92, 0.75, f))
	if t < 0.5:
		light(p + Vector3(0, 0.6, 0), Color(1.0, 0.58, 0.24), 9.0 * r * (1.0 - t / 0.5), 3.5 * r + 1.5)
	for i in range(16): # fireball
		var l := 0.50 + 0.45 * rnd(i, salt)
		if t < l:
			var k := t / l
			var d := dir(i, salt + 3, 0.0)
			var out := 1.0 - pow(1.0 - k, 3.0)
			smoke(p + d * r * 0.78 * out + Vector3(0, 0.10 + 0.25 * r * k, 0), r * (0.30 + 0.42 * k), Color(0.16, 0.07, 0.035, 1.0 - k * k), rnd(i, salt + 5), 1.25 * pow(1.0 - k, 1.3))
	for i in range(20): # sparks and bits
		var l := 0.40 + 0.45 * rnd(i, salt + 11)
		if t < l:
			var v := dir(i, salt + 7, 0.15) * r * (2.6 + 2.8 * rnd(i, salt + 9))
			var tb := maxf(0.0, t - 0.07)
			streak(p + v * tb + Vector3(0, -3.6 * tb * tb, 0), p + v * t + Vector3(0, -3.6 * t * t, 0), 0.026 * r + 0.012, Color(1.0, 0.60, 0.16, 1.0 - t / l))
	if smoky:
		for i in range(12): # smoke climbing away
			var l := 0.95 + 0.8 * rnd(i, salt + 21)
			var tt := t - 0.12
			if tt > 0.0 and tt < l:
				var k := tt / l
				var d := dir(i, salt + 23, 0.35)
				smoke(p + d * r * 0.62 * sqrt(k) + Vector3(0.20 * k, r * 1.05 * k, 0), r * (0.30 + 0.55 * k), Color(0.075, 0.070, 0.066, 0.82 * (1.0 - k)), rnd(i, salt + 25))

func trail(path: Callable, k: float, puffs: int, size: float, col: Color) -> void:
	for i in range(puffs):
		var u := k - (i + 0.5) * 0.013
		if u <= 0.0:
			break
		var f := float(i) / puffs
		smoke(path.call(u), size * (0.5 + 1.7 * f), Color(col.r, col.g, col.b, 0.80 * (1.0 - f)), rnd(int(u * 320.0), 3), 0.35 * maxf(0.0, 1.0 - f * 6.0))

func nuke(p: Vector3, t: float, reach: float) -> void: # t seconds of about 4
	if t < 0.6:
		var k := t / 0.6
		glow(p + Vector3(0, 0.8, 0), reach * (0.8 + 0.7 * k), Color(1.0, 0.95, 0.82, 1.1 * (1.0 - k)))
	light(p + Vector3(0, 2.6, 0), Color(1.0, 0.62, 0.30), 30.0 * maxf(0.0, 1.0 - t / 2.8), reach * 2.6)
	# shock front: a low wall of dust racing out to the edge of the blast
	if t < 1.6:
		var k := t / 1.6
		var rr := reach * (1.0 - pow(1.0 - k, 2.2))
		for i in range(110):
			var a := TAU * (i + 0.5 * rnd(i, 1)) / 110.0
			smoke(p + Vector3(cos(a) * rr, 0.16 + 0.25 * rnd(i, 2), sin(a) * rr), 0.42 + 0.62 * k, Color(0.50, 0.40, 0.30, 0.85 * (1.0 - k)), rnd(i, 4), 0.7 * maxf(0.0, 0.5 - k))
	# the cloud: a stem rising into a rolling cap
	var rise := 1.0 - pow(1.0 - clampf(t / 3.0, 0.0, 1.0), 2.2)
	var fade := (1.0 - smoothstep(3.0, 4.2, t)) * minf(t * 5.0, 1.0)
	var top := 7.6 * rise
	var hot := maxf(0.0, 1.0 - t / 3.0)
	for i in range(34): # skirt round its foot
		var a := rnd(i, 61) * TAU
		var d := (0.6 + 1.3 * rise) * (0.6 + 0.6 * rnd(i, 63))
		smoke(p + Vector3(cos(a) * d, 0.25 + 0.3 * rnd(i, 65), sin(a) * d), 0.55 + 0.35 * rise, Color(0.34, 0.26, 0.20, 0.85 * fade), rnd(i, 67), hot * 0.7)
	for i in range(64):
		var f := (i + rnd(i, 31)) / 64.0
		var w := 0.26 + 0.75 * pow(1.0 - f, 5.0) + 0.35 * pow(f, 4.0)
		var a := rnd(i, 33) * TAU + t * 0.9
		smoke(p + Vector3(cos(a) * w * 0.55, top * f + 0.1, sin(a) * w * 0.55), 0.34 + 0.24 * rnd(i, 35), Color(0.36, 0.27, 0.21, 0.92 * fade), rnd(i, 37), hot * (1.3 - 0.4 * f))
	var ringr := 0.45 + 1.15 * rise
	var tube := 0.30 + 0.62 * rise
	for i in range(120):
		var a := rnd(i, 41) * TAU
		var roll := rnd(i, 43) * TAU - t * 1.8
		var under := clampf(0.5 - sin(roll) * 0.5, 0.0, 1.0)
		smoke(p + Vector3(cos(a) * (ringr + cos(roll) * tube), top + sin(roll) * tube * 0.80, sin(a) * (ringr + cos(roll) * tube)),
			0.40 + 0.42 * rise, Color(0.46, 0.36, 0.29, 0.92 * fade), rnd(i, 45), hot * (0.35 + 1.5 * under))
	for i in range(34): # the crown
		var a := rnd(i, 51) * TAU
		var d := sqrt(rnd(i, 53)) * (0.4 + 0.95 * rise)
		smoke(p + Vector3(cos(a) * d, top + (0.75 - 0.35 * d) * rise + 0.15, sin(a) * d), 0.52 * (0.5 + rise), Color(0.55, 0.45, 0.37, 0.92 * fade), rnd(i, 55), hot * 0.55)
