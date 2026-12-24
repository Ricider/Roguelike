# Trees, rocks and mountains for the 3D map (drawn by scenery.gdshader).
extends RefCounted
class_name SceneryModels

static var _cache: Dictionary = {}

static func mesh_for(id: String, lite: bool = false) -> ArrayMesh:
	var key := id + ("|lite" if lite else "")
	if not _cache.has(key):
		var k := MeshKit.new()
		k.lite = lite
		var r := RandomNumberGenerator.new()
		r.seed = id.hash()
		match id.rstrip("0123456789"):
			"broadleaf": _broadleaf(k, r)
			"pine": _pine(k, false)
			"snowpine": _pine(k, true)
			"palm": _palm(k)
			"cactus": _cactus(k)
			"rock": _rock(k, r, "8b857a")
			"icerock": _rock(k, r, "b9c9d8")
			"bush": _bush(k, r)
			"mountain": _mountain(k, r)
		_cache[key] = k.mesh()
	return _cache[key]

# (UV.x = `tint` is the sway here)
static func _broadleaf(k: MeshKit, r: RandomNumberGenerator) -> void:
	k.paint("4d3822", 0.0)
	k.cyl(Vector3.ZERO, Vector3(0.01, 0.17, 0.0), 0.024, 0.015, 5, false)
	for b in [[Vector3(0, 0.27, 0), 0.135, "3f6b22"], [Vector3(0.07, 0.22, 0.05), 0.095, "35601f"], [Vector3(-0.06, 0.235, -0.05), 0.10, "4a7a29"], [Vector3(0.0, 0.345, 0.01), 0.090, "5a8a32"]]:
		k.paint(b[2], 1.0)
		if not k.lite:
			_lump(k, b[0], b[1], r, 7, 5, 0.16)
	if k.lite:
		k.paint("426f24", 1.0)
		_lump(k, Vector3(0, 0.27, 0), 0.165, r, 6, 3, 0.12)

static func _lump(k: MeshKit, c: Vector3, rad: float, r: RandomNumberGenerator, seg: int, rings: int, rough: float) -> void:
	var pts: Array = []
	for j in range(rings + 1):
		var row: Array = []
		var th := lerpf(-PI * 0.5, PI * 0.5, float(j) / rings)
		for i in range(seg):
			var a := TAU * i / seg + j * 0.3
			var d := Vector3(cos(th) * cos(a), sin(th) * 0.85, cos(th) * sin(a))
			row.append(c + d * rad * (1.0 + r.randf_range(-rough, rough)))
		pts.append(row)
	for j in range(rings):
		for i in range(seg):
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][(i + 1) % seg]
			var d: Vector3 = pts[j + 1][(i + 1) % seg]
			var e: Vector3 = pts[j + 1][i]
			# soft normals from the centre: foliage, not stone
			for t in [[a, b, d], [a, d, e]]:
				var fn: Vector3 = (t[2] - t[0]).cross(t[1] - t[0]).normalized()
				if fn.dot(t[0] - c) < 0.0:
					fn = -fn
				for v in t:
					k.vert(v, ((v - c).normalized() * 0.65 + fn * 0.5).normalized())

static func _pine(k: MeshKit, snowy: bool) -> void:
	k.paint("46331f", 0.0)
	k.cyl(Vector3.ZERO, Vector3(0, 0.11, 0), 0.020, 0.016, 5, false)
	for i in range(4):
		var y := 0.08 + i * 0.095
		var rad := 0.135 - i * 0.029
		k.paint(["24491f", "2b5524", "32612a", "3a6d31"][i], 0.35 + i * 0.2)
		k.cyl(Vector3(0, y, 0), Vector3(0, y + 0.155, 0), rad, 0.0, 8, false)
		if snowy:
			k.paint("e9f1f7", 0.35 + i * 0.2)
			k.cyl(Vector3(0, y + 0.055, 0), Vector3(0, y + 0.165, 0), rad * 0.68, 0.0, 8, false)

static func _palm(k: MeshKit) -> void:
	k.paint("80633f", 0.0)
	var prev := Vector3.ZERO
	for i in range(4):
		var n := Vector3(0.018 * (i + 1) * (i + 1) * 0.35, 0.095 * (i + 1), 0)
		k.cyl(prev, n, 0.018 - i * 0.002, 0.016 - i * 0.002, 5, false)
		prev = n
	for i in range(7):
		var a := TAU * i / 7.0
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * 0.030
		var m := prev + d * 0.10 + Vector3(0, 0.035, 0)
		var e := prev + d * 0.20 - Vector3(0, 0.055, 0)
		k.paint("5e8a30" if i % 2 == 0 else "4c7626", 1.0)
		k.tri(prev, m + s, m - s)
		k.tri(m + s, e, m - s)

static func _cactus(k: MeshKit) -> void:
	k.paint("4f7a45", 0.1)
	k.cyl(Vector3.ZERO, Vector3(0, 0.22, 0), 0.026, 0.024, 7)
	k.ball(Vector3(0, 0.22, 0), Vector3(0.024, 0.022, 0.024), 7, 3, 0.0, 1.0)
	for s in [-1.0, 1.0]:
		var y: float = 0.10 + s * 0.02
		k.cyl(Vector3(0, y, 0), Vector3(s * 0.065, y, 0), 0.016, 0.016, 6)
		k.cyl(Vector3(s * 0.065, y, 0), Vector3(s * 0.065, y + 0.085, 0), 0.016, 0.013, 6)

static func _rock(k: MeshKit, r: RandomNumberGenerator, col: String) -> void:
	for i in range(3):
		k.paint(col, 0.0)
		var c := Vector3(r.randf_range(-0.07, 0.07), 0.02, r.randf_range(-0.07, 0.07))
		var pts: Array = []
		var rad := r.randf_range(0.035, 0.080)
		var h := r.randf_range(0.6, 1.2)
		for j in range(6):
			var a := TAU * j / 6.0
			pts.append(c + Vector3(cos(a), 0, sin(a)) * rad * r.randf_range(0.8, 1.25))
		var top := c + Vector3(r.randf_range(-0.02, 0.02), rad * h, r.randf_range(-0.02, 0.02))
		for j in range(6):
			var a: Vector3 = pts[j]
			var b: Vector3 = pts[(j + 1) % 6]
			var a2 := a.lerp(top, 0.45) + Vector3(0, rad * 0.35, 0)
			var b2 := b.lerp(top, 0.45) + Vector3(0, rad * 0.35, 0)
			for t in [[a, b, b2], [a, b2, a2], [a2, b2, top]]:
				var fn: Vector3 = (t[2] - t[0]).cross(t[1] - t[0]).normalized()
				if fn.dot((t[0] + t[1] + t[2]) / 3.0 - c) < 0.0:
					fn = -fn
				for v in t:
					k.vert(v, fn)

static func _bush(k: MeshKit, r: RandomNumberGenerator) -> void:
	k.paint("5c7d2e", 0.4)
	_lump(k, Vector3(0, 0.03, 0), 0.055, r, 6, 4, 0.2)
	k.paint("6f8f38", 0.4)
	_lump(k, Vector3(0.05, 0.02, 0.03), 0.040, r, 6, 4, 0.2)

# A massif about 2.8 across, so neighbours grow into one range: a sharp main summit,
# side peaks, and ridges with gullies running down between them.
static func _mountain(k: MeshKit, r: RandomNumberGenerator) -> void:
	k.paint("ffffff", 0.0)
	var noise := FastNoiseLite.new()
	noise.seed = r.randi()
	noise.frequency = 1.1
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 3
	var peaks: Array = [[Vector2(r.randf_range(-0.10, 0.10), r.randf_range(-0.18, 0.02)), r.randf_range(1.45, 1.85), 1.05, r.randf() * TAU]]
	for i in range(3):
		var a := TAU * (i + r.randf_range(-0.25, 0.25)) / 3.0
		peaks.append([Vector2(cos(a), sin(a)) * r.randf_range(0.42, 0.66), r.randf_range(0.62, 1.10), 0.68, r.randf() * TAU])
	var height := func(p: Vector2) -> float:
		var y := 0.0
		for pk in peaks:
			var v: Vector2 = p - (pk[0] as Vector2)
			# spurs: the slope reaches further along a few directions
			var spur := 1.0 + 0.24 * cos(v.angle() * 4.0 + float(pk[3])) + 0.10 * cos(v.angle() * 7.0 + float(pk[3]) * 2.0)
			var d: float = v.length() / (float(pk[2]) * spur)
			y = maxf(y, float(pk[1]) * pow(maxf(0.0, 1.0 - d), 1.45))
		var ridge := noise.get_noise_2d(p.x, p.y) * 0.5 + 0.5
		return y * (0.70 + 0.45 * ridge) - 0.13 + 0.10 * clampf(1.5 - p.length(), 0.0, 1.0)
	var n := 26
	var g: Array = []
	for j in range(n + 1):
		var row: Array = []
		for i in range(n + 1):
			var p := Vector2(float(i) / n - 0.5, float(j) / n - 0.5) * 2.9
			if i > 0 and i < n and j > 0 and j < n:
				p += Vector2(r.randf_range(-0.035, 0.035), r.randf_range(-0.035, 0.035))
			row.append(Vector3(p.x, height.call(p), p.y))
		g.append(row)
	for j in range(n):
		for i in range(n):
			var a: Vector3 = g[j][i]
			var b: Vector3 = g[j][i + 1]
			var c: Vector3 = g[j + 1][i + 1]
			var d: Vector3 = g[j + 1][i]
			if maxf(maxf(a.y, b.y), maxf(c.y, d.y)) < -0.03:
				continue
			if absf(a.y - c.y) < absf(b.y - d.y):
				k.tri(a, b, c); k.tri(a, c, d)
			else:
				k.tri(a, b, d); k.tri(b, c, d)
