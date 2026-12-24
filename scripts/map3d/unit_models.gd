# The 3D model of every card, built once and shared by all nations: the nation's
# colour is laid over the parts painted with `tint` (see MeshKit, unit.gdshader).
extends RefCounted
class_name UnitModels

static var _cache: Dictionary = {}

const OLIVE := "5f6b43"
const DARK := "2b2f33"
const STEEL := "8d959c"
const RUBBER := "1d1e20"
const SKIN := "d9a57c"
const GLASS := "9fd4ea"
const WALL_W := "e6e1d4"
const CONC := "a9a69c"
const WOOD := "7a5533"
const LAMP := "ffd98a"

# `lite`: the light version drawn when the map is zoomed out.
static func mesh_for(card_name: String, lite: bool = false) -> ArrayMesh:
	var key := card_name + ("|lite" if lite else "")
	if not _cache.has(key):
		var k := MeshKit.new()
		k.lite = lite
		match card_name:
			"Tank": _tank(k)
			"Infantry": _infantry(k)
			"Special Ops": _special_ops(k)
			"Artilery": _artillery(k)
			"Howitzer": _howitzer(k)
			"Rocket Launcher", "RocketLauncher": _rocket_launcher(k)
			"Anti Aircraft": _anti_aircraft(k)
			"Interceptor": _interceptor(k)
			"Drone": _drone(k)
			"Fighter Jet": _fighter(k)
			"Bomber Jet": _bomber(k)
			"Wall": _wall(k)
			"Barracks": _barracks(k)
			"Housing": _housing(k)
			"Factory": _factory(k)
			"Corporation": _corporation(k)
			"Airport": _airport(k)
			"Hospital": _hospital(k)
			"Missile": _missile_stand(k)
			"Nuke": _nuke_stand(k)
			"_flag": _flag_pole(k)
			"_boat": _boat(k)
			"_missile": _missile(k, false)
			"_nuke": _missile(k, true)
			_:
				k.paint(CONC, 0.5)
				k.box(Vector3(0, 0.25, 0), Vector3(0.5, 0.5, 0.5), 0.04)
		_cache[key] = k.mesh()
	return _cache[key]

const ALL := ["Tank", "Infantry", "Special Ops", "Artilery", "Howitzer", "Rocket Launcher", "Anti Aircraft", "Interceptor",
	"Drone", "Fighter Jet", "Bomber Jet", "Wall", "Barracks", "Housing", "Factory", "Corporation", "Airport", "Hospital"]

# ------------------------------------------------------------------ pieces
static func _wheel(k: MeshKit, p: Vector3, r: float, w: float) -> void:
	k.paint(RUBBER)
	k.cyl(p - Vector3(0, 0, w * 0.5), p + Vector3(0, 0, w * 0.5), r, r, 14)
	k.paint(STEEL, 0.0, 0.6)
	var s := signf(p.z) if p.z != 0.0 else 1.0
	k.cyl(p + Vector3(0, 0, s * w * 0.5), p + Vector3(0, 0, s * (w * 0.5 + 0.012)), r * 0.55, r * 0.42, 10)

static func _track(k: MeshKit, z: float, l: float, h: float, w: float) -> void:
	k.paint("26282a")
	var x := l * 0.5
	k.slab(PackedVector2Array([Vector2(-x, h * 0.55), Vector2(-x * 0.93, h * 0.95), Vector2(x * 0.90, h), Vector2(x, h * 0.62), Vector2(x * 0.76, 0.0), Vector2(-x * 0.78, 0.0)]), z - w * 0.5, z + w * 0.5)
	k.paint("16171a")
	for i in range(11 if not k.lite else 0): # the links
		var lx := lerpf(-x * 0.72, x * 0.70, i / 10.0)
		k.box(Vector3(lx, 0.004, z), Vector3(0.03, 0.022, w * 1.06), 0.0)
	var s := signf(z)
	for i in range(5):
		k.paint(OLIVE, 0.45, 0.3)
		var wx := lerpf(-x * 0.66, x * 0.62, i / 4.0)
		k.cyl(Vector3(wx, h * 0.40, z + s * w * 0.4), Vector3(wx, h * 0.40, z + s * w * 0.62), h * 0.30, h * 0.26, 12)

static func _soldier(k: MeshKit, pos: Vector3, yaw: float, ph: float, cloth: String, helmet: String, helmet_tint: float, gun_l: float = 0.26, masked: bool = false) -> void:
	k.at(pos, yaw, 1.30)
	k.move(5.0, Vector3.ZERO, ph)
	k.paint(cloth, 0.30)
	# legs astride, boots
	for s in [-1.0, 1.0]:
		k.cyl(Vector3(s * 0.035, 0.03, s * 0.042), Vector3(0.0, 0.205, s * 0.028), 0.030, 0.038, 7)
	k.paint("241f1b")
	for s in [-1.0, 1.0]:
		k.box(Vector3(s * 0.035 + 0.012, 0.018, s * 0.042), Vector3(0.078, 0.036, 0.045), 0.01)
	# body, webbing, pack
	k.paint(cloth, 0.42)
	k.cyl(Vector3(0, 0.19, 0), Vector3(0.012, 0.345, 0), 0.052, 0.066, 9)
	k.ball(Vector3(0.012, 0.345, 0), Vector3(0.060, 0.032, 0.072), 9, 4, 0.0, 1.0)
	k.paint("3a3c30")
	k.box(Vector3(0.034, 0.275, 0), Vector3(0.062, 0.085, 0.10), 0.012)
	k.box(Vector3(-0.070, 0.300, 0), Vector3(0.062, 0.115, 0.095), 0.016)
	# arms holding the rifle
	k.paint(cloth, 0.42)
	k.cyl(Vector3(0.01, 0.335, -0.070), Vector3(0.075, 0.262, -0.055), 0.024, 0.020, 6)
	k.cyl(Vector3(0.075, 0.262, -0.055), Vector3(0.125, 0.292, -0.012), 0.020, 0.016, 6)
	k.cyl(Vector3(0.01, 0.335, 0.070), Vector3(0.050, 0.258, 0.062), 0.024, 0.020, 6)
	k.cyl(Vector3(0.050, 0.258, 0.062), Vector3(0.072, 0.292, 0.012), 0.020, 0.016, 6)
	k.paint(DARK, 0.0, 0.6)
	k.box(Vector3(0.09, 0.305, 0.0), Vector3(gun_l * 0.72, 0.030, 0.018), 0.004)
	k.cyl(Vector3(0.12, 0.310, 0), Vector3(0.10 + gun_l * 0.78, 0.312, 0), 0.008, 0.007, 6)
	k.box(Vector3(0.085, 0.272, 0), Vector3(0.022, 0.050, 0.014), 0.003)
	# head
	k.paint("202124" if masked else SKIN)
	k.ball(Vector3(0.018, 0.412, 0), Vector3(0.038, 0.045, 0.036), 9, 6)
	k.paint(helmet, helmet_tint, 0.3)
	k.ball(Vector3(0.012, 0.420, 0), Vector3(0.050, 0.050, 0.048), 10, 4, 0.0, 1.0)
	k.cyl(Vector3(0.012, 0.414, 0), Vector3(0.012, 0.424, 0), 0.057, 0.050, 10)
	if masked: # goggles
		k.paint("7dfcb0", 0.0, 1.0)
		for s in [-1.0, 1.0]:
			k.cyl(Vector3(0.050, 0.420, s * 0.015), Vector3(0.066, 0.420, s * 0.015), 0.011, 0.012, 7)
	k.still()
	k.at(Vector3.ZERO)

static func _infantry(k: MeshKit) -> void:
	var spots := [[0.30, 0.02, 0.0], [-0.02, -0.29, 0.15], [-0.05, 0.29, -0.12], [-0.34, -0.02, 0.05]]
	for i in range(4 if not k.lite else 3):
		_soldier(k, Vector3(spots[i][0], 0, spots[i][1]), spots[i][2], i * 0.27, "6b7048", "59603c", 0.75)

static func _special_ops(k: MeshKit) -> void:
	var spots := [[0.24, 0.10, 0.1], [-0.08, -0.26, 0.45], [-0.20, 0.24, -0.35]]
	for i in range(3):
		_soldier(k, Vector3(spots[i][0], 0, spots[i][1]), spots[i][2], i * 0.31, "2c3036", "1f2226", 0.35, 0.36, true)

static func _tank(k: MeshKit) -> void:
	for z in [-0.265, 0.265]:
		_track(k, z, 1.10, 0.205, 0.15)
	k.paint(OLIVE, 0.62, 0.3)
	# hull with a sloped glacis, skirts over the tracks
	k.slab(PackedVector2Array([Vector2(-0.52, 0.10), Vector2(-0.55, 0.25), Vector2(-0.50, 0.30), Vector2(0.30, 0.30), Vector2(0.56, 0.20), Vector2(0.50, 0.09)]), -0.19, 0.19)
	for z in [-0.268, 0.268]:
		k.slab(PackedVector2Array([Vector2(-0.56, 0.21), Vector2(-0.55, 0.265), Vector2(0.36, 0.265), Vector2(0.56, 0.205)]), z - 0.095, z + 0.095)
	k.paint("3c4430", 0.35, 0.3)
	k.box(Vector3(-0.42, 0.315, 0), Vector3(0.18, 0.03, 0.26), 0.006) # engine deck
	for i in range(4):
		k.box(Vector3(-0.48 + i * 0.04, 0.335, 0), Vector3(0.012, 0.012, 0.22), 0.0)
	k.paint(LAMP, 0.0, 0.9)
	for z in [-0.15, 0.15]:
		k.cyl(Vector3(0.50, 0.225, z), Vector3(0.53, 0.222, z), 0.02, 0.022, 8)
	# turret
	k.move(3.0, Vector3(-0.03, 0, 0))
	k.paint(OLIVE, 0.70, 0.3)
	k.cyl(Vector3(-0.03, 0.295, 0), Vector3(-0.03, 0.325, 0), 0.20, 0.20, 16)
	var t := PackedVector2Array([Vector2(-0.33, -0.10), Vector2(-0.24, -0.175), Vector2(0.04, -0.185), Vector2(0.20, -0.09), Vector2(0.20, 0.09), Vector2(0.04, 0.185), Vector2(-0.24, 0.175), Vector2(-0.33, 0.10)])
	_frustum(k, t, 0.322, 0.455, 0.80)
	k.paint(OLIVE, 0.5, 0.3)
	k.box(Vector3(-0.35, 0.385, 0), Vector3(0.09, 0.08, 0.24), 0.012) # bustle rack
	k.cyl(Vector3(-0.10, 0.45, 0.07), Vector3(-0.10, 0.485, 0.07), 0.062, 0.055, 12)
	k.paint(DARK, 0.0, 0.6)
	k.cyl(Vector3(-0.10, 0.50, 0.07), Vector3(0.10, 0.515, 0.07), 0.010, 0.008, 6) # machine gun
	k.paint("3c4430", 0.45, 0.6)
	k.box(Vector3(0.195, 0.385, 0), Vector3(0.08, 0.10, 0.13), 0.015) # mantlet
	k.cyl(Vector3(0.20, 0.388, 0), Vector3(0.74, 0.400, 0), 0.030, 0.024, 12)
	k.cyl(Vector3(0.45, 0.394, 0), Vector3(0.53, 0.396, 0), 0.036, 0.036, 12)
	k.cyl(Vector3(0.70, 0.399, 0), Vector3(0.765, 0.4005, 0), 0.035, 0.035, 12)
	k.paint("111111")
	k.cyl(Vector3(0.766, 0.4005, 0), Vector3(0.768, 0.4005, 0), 0.022, 0.022, 10)
	k.paint(DARK)
	k.cyl(Vector3(-0.28, 0.45, -0.12), Vector3(-0.33, 0.78, -0.12), 0.005, 0.002, 4) # aerial
	k.still()

# A plan outline (x, z) rising from y0 to y1 while shrinking to `top`.
static func _frustum(k: MeshKit, pts: PackedVector2Array, y0: float, y1: float, top: float) -> void:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var up := PackedVector2Array()
	for p in pts:
		up.append(c + (p - c) * top)
	var n := pts.size()
	for i in range(n):
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var q := [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(up[(i + 1) % n].x, y1, up[(i + 1) % n].y), Vector3(up[i].x, y1, up[i].y)]
		var nn: Vector3 = (q[2] - q[0]).cross(q[1] - q[0])
		var m := (a + b) * 0.5 - c
		if nn.dot(Vector3(m.x, 0, m.y)) < 0.0:
			q.reverse()
		k.quad(q[0], q[1], q[2], q[3])
	for i in range(1, n - 1):
		var a := Vector3(up[0].x, y1, up[0].y)
		var b := Vector3(up[i].x, y1, up[i].y)
		var d := Vector3(up[i + 1].x, y1, up[i + 1].y)
		if (d - a).cross(b - a).y < 0.0:
			k.tri(a, d, b)
		else:
			k.tri(a, b, d)

static func _artillery(k: MeshKit) -> void:
	k.paint(OLIVE, 0.60, 0.3)
	for s in [-1.0, 1.0]: # split trail
		var a := Vector3(-0.02, 0.17, s * 0.06)
		var b := Vector3(-0.58, 0.05, s * 0.30)
		k.cyl(a, b, 0.030, 0.022, 8)
		k.box(b + Vector3(-0.02, 0.0, 0), Vector3(0.05, 0.13, 0.09), 0.01)
	k.box(Vector3(0.02, 0.185, 0), Vector3(0.22, 0.09, 0.22), 0.02)
	for z in [-0.215, 0.215]:
		_wheel(k, Vector3(0.05, 0.155, z), 0.155, 0.075)
	k.paint(OLIVE, 0.75, 0.3)
	# shield in two leaves, leaning back
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.115, 0.335, s * 0.125), Vector3(0.018, 0.27, 0.20), 0.004, Basis(Vector3(0, 0, 1), 0.28) * Basis(Vector3.UP, s * 0.22))
	k.paint("424a35", 0.35, 0.6)
	var up := Vector3(0.90, 0.436, 0).normalized()
	var br := Vector3(-0.14, 0.255, 0)
	k.box(br, Vector3(0.13, 0.095, 0.095), 0.01, Basis(Vector3(0, 0, 1), 0.45))
	k.cyl(br, br + up * 0.92, 0.036, 0.026, 12)
	k.cyl(br + up * 0.05 - Vector3(0, 0.05, 0), br + up * 0.44 - Vector3(0, 0.05, 0), 0.026, 0.026, 10) # recuperator
	k.cyl(br + up * 0.86, br + up * 0.97, 0.042, 0.042, 12)
	_soldier(k, Vector3(-0.40, 0, 0.06), 0.1, 0.4, "6b7048", "59603c", 0.75)
	k.paint("9a7b3c", 0.0, 0.6)
	for i in range(3): # shells
		k.cyl(Vector3(-0.26 - i * 0.055, 0.0, -0.36), Vector3(-0.26 - i * 0.055, 0.13, -0.36), 0.021, 0.021, 8)
		k.cyl(Vector3(-0.26 - i * 0.055, 0.13, -0.36), Vector3(-0.26 - i * 0.055, 0.19, -0.36), 0.021, 0.002, 8)

static func _howitzer(k: MeshKit) -> void: # self-propelled gun
	for z in [-0.25, 0.25]:
		_track(k, z, 1.05, 0.19, 0.14)
	k.paint(OLIVE, 0.62, 0.3)
	k.slab(PackedVector2Array([Vector2(-0.52, 0.09), Vector2(-0.52, 0.30), Vector2(0.20, 0.30), Vector2(0.54, 0.19), Vector2(0.48, 0.08)]), -0.30, 0.30)
	k.paint(OLIVE, 0.72, 0.3)
	_frustum(k, PackedVector2Array([Vector2(-0.52, -0.25), Vector2(0.06, -0.25), Vector2(0.17, -0.13), Vector2(0.17, 0.13), Vector2(0.06, 0.25), Vector2(-0.52, 0.25)]), 0.30, 0.56, 0.86)
	k.paint("424a35", 0.35, 0.6)
	var up := Vector3(0.86, 0.51, 0).normalized()
	var br := Vector3(0.08, 0.43, 0)
	k.ball(br + Vector3(0.05, 0, 0), Vector3(0.10, 0.10, 0.10), 12, 6)
	k.cyl(br, br + up * 0.80, 0.042, 0.032, 12)
	k.cyl(br + up * 0.72, br + up * 0.84, 0.052, 0.052, 12)

static func _truck(k: MeshKit, bed: String) -> void:
	for x in [0.36, -0.12, -0.38]:
		for z in [-0.20, 0.20]:
			_wheel(k, Vector3(x, 0.105, z), 0.105, 0.085)
	k.paint(DARK)
	k.box(Vector3(-0.02, 0.155, 0), Vector3(1.0, 0.05, 0.22), 0.01)
	k.paint(OLIVE, 0.68, 0.3)
	k.slab(PackedVector2Array([Vector2(0.17, 0.17), Vector2(0.17, 0.43), Vector2(0.36, 0.43), Vector2(0.44, 0.31), Vector2(0.545, 0.29), Vector2(0.555, 0.15)]), -0.215, 0.215)
	k.paint(GLASS, 0.0, 0.9)
	k.quad(Vector3(0.372, 0.415, -0.18), Vector3(0.372, 0.415, 0.18), Vector3(0.442, 0.318, 0.18), Vector3(0.442, 0.318, -0.18))
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.28, 0.355, s * 0.212), Vector3(0.12, 0.09, 0.012), 0.002)
	k.paint(LAMP, 0.0, 0.9)
	for z in [-0.16, 0.16]:
		k.box(Vector3(0.556, 0.225, z), Vector3(0.012, 0.035, 0.05), 0.0)
	k.paint(bed, 0.55, 0.3)
	k.box(Vector3(-0.18, 0.205, 0), Vector3(0.66, 0.05, 0.42), 0.01)

static func _rocket_launcher(k: MeshKit) -> void:
	_truck(k, OLIVE)
	k.paint("424a35", 0.3, 0.3)
	k.cyl(Vector3(-0.22, 0.22, 0), Vector3(-0.22, 0.30, 0), 0.13, 0.11, 12)
	var b := Basis(Vector3(0, 0, 1), 0.44)
	var c := Vector3(-0.20, 0.45, 0)
	k.paint(OLIVE, 0.72, 0.3)
	k.box(c, Vector3(0.56, 0.21, 0.36), 0.012, b)
	for i in range(4):
		for j in range(2):
			var o := Vector3(0.0, (j - 0.5) * 0.095, (i - 1.5) * 0.085)
			k.paint("15161a")
			k.cyl(c + b * (o + Vector3(0.27, 0, 0)), c + b * (o + Vector3(0.288, 0, 0)), 0.036, 0.036, 10)
			k.paint("c23a2a")
			k.cyl(c + b * (o + Vector3(0.28, 0, 0)), c + b * (o + Vector3(0.335, 0, 0)), 0.024, 0.002, 8)

static func _anti_aircraft(k: MeshKit) -> void:
	for z in [-0.23, 0.23]:
		_track(k, z, 0.92, 0.18, 0.13)
	k.paint(OLIVE, 0.62, 0.3)
	k.slab(PackedVector2Array([Vector2(-0.45, 0.08), Vector2(-0.47, 0.27), Vector2(0.28, 0.27), Vector2(0.48, 0.17), Vector2(0.43, 0.08)]), -0.27, 0.27)
	k.move(3.0, Vector3(-0.06, 0, 0))
	k.paint(OLIVE, 0.72, 0.3)
	k.cyl(Vector3(-0.06, 0.265, 0), Vector3(-0.06, 0.30, 0), 0.20, 0.19, 16)
	k.box(Vector3(-0.08, 0.375, 0), Vector3(0.30, 0.15, 0.22), 0.03)
	var up := Vector3(0.66, 0.75, 0).normalized()
	for s in [-1.0, 1.0]:
		k.paint(OLIVE, 0.6, 0.3)
		k.box(Vector3(-0.05, 0.41, s * 0.165), Vector3(0.20, 0.13, 0.085), 0.02, Basis(Vector3(0, 0, 1), 0.6))
		k.paint(DARK, 0.1, 0.6)
		for d in [-0.022, 0.022]:
			var a := Vector3(0.0, 0.44, s * 0.165 + d)
			k.cyl(a, a + up * 0.50, 0.015, 0.012, 8)
			k.cyl(a + up * 0.46, a + up * 0.52, 0.020, 0.020, 8)
	k.still()
	k.move(2.0, Vector3(-0.22, 0, 0)) # radar dish turning on its mast
	k.paint(STEEL, 0.25, 0.6)
	k.cyl(Vector3(-0.22, 0.44, 0), Vector3(-0.22, 0.58, 0), 0.016, 0.016, 8)
	k.box(Vector3(-0.22, 0.635, 0), Vector3(0.03, 0.10, 0.26), 0.01)
	k.still()

static func _interceptor(k: MeshKit) -> void:
	# a missile battery: revetment, slanted launch canisters, a radar
	k.paint(CONC)
	k.cyl(Vector3(0, 0, 0), Vector3(0, 0.05, 0), 0.62, 0.60, 6)
	k.paint("8b7a55")
	for i in range(16): # sandbags
		var a := TAU * i / 16.0 + 0.1
		if absf(wrapf(a, -PI, PI)) < 0.42:
			continue
		k.ball(Vector3(cos(a) * 0.55, 0.085, sin(a) * 0.55), Vector3(0.085, 0.045, 0.085), 7, 4)
	k.paint(OLIVE, 0.6, 0.3)
	k.box(Vector3(-0.02, 0.11, 0.08), Vector3(0.46, 0.11, 0.42), 0.02)
	var b := Basis(Vector3(0, 0, 1), 0.98)
	for i in range(2):
		for j in range(2):
			var o := Vector3(0.0, (j - 0.5) * 0.155, (i - 0.5) * 0.17)
			var c := Vector3(0.02, 0.42, 0.08)
			k.paint("dfe3e2", 0.12, 0.3)
			k.box(c + b * o, Vector3(0.62, 0.135, 0.15), 0.012, b)
			k.paint(OLIVE, 1.0, 0.3)
			k.box(c + b * (o + Vector3(0.20, 0, 0)), Vector3(0.05, 0.139, 0.154), 0.006, b)
			k.paint("202329")
			k.box(c + b * (o + Vector3(0.311, 0, 0)), Vector3(0.006, 0.105, 0.12), 0.0, b)
	k.paint(STEEL, 0.2, 0.6)
	k.cyl(Vector3(-0.18, 0.05, -0.34), Vector3(-0.18, 0.36, -0.34), 0.026, 0.020, 8)
	k.move(2.0, Vector3(-0.18, 0, -0.34))
	k.paint("dfe3e2", 0.15, 0.3)
	k.ball(Vector3(-0.15, 0.43, -0.34), Vector3(0.045, 0.13, 0.15), 12, 6)
	k.paint("6ff2ff", 0.0, 1.0)
	k.ball(Vector3(-0.095, 0.43, -0.34), Vector3(0.014, 0.018, 0.018), 6, 4)
	k.still()

static func _drone(k: MeshKit) -> void:
	k.move(6.0)
	var y := 0.62
	k.paint("3a4048", 0.45, 0.3)
	k.ball(Vector3(0, y, 0), Vector3(0.20, 0.075, 0.13), 14, 8)
	k.box(Vector3(-0.03, y + 0.055, 0), Vector3(0.18, 0.035, 0.12), 0.012)
	k.paint("14161a", 0.0, 0.9)
	k.ball(Vector3(0.14, y - 0.045, 0), Vector3(0.048, 0.048, 0.048), 10, 6)
	k.paint("ff4a3a", 0.0, 1.0)
	k.ball(Vector3(0.180, y - 0.045, 0), Vector3(0.014, 0.014, 0.014), 6, 4)
	k.paint(DARK, 0.0, 0.6) # two small missiles
	for s in [-1.0, 1.0]:
		k.cyl(Vector3(-0.10, y - 0.085, s * 0.075), Vector3(0.10, y - 0.085, s * 0.075), 0.018, 0.018, 8)
		k.cyl(Vector3(0.10, y - 0.085, s * 0.075), Vector3(0.14, y - 0.085, s * 0.075), 0.018, 0.003, 8)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var tip := Vector3(sx * 0.29, y + 0.03, sz * 0.29)
			k.move(6.0)
			k.paint("4a5058", 0.75, 0.3)
			k.cyl(Vector3(sx * 0.09, y, sz * 0.07), tip, 0.022, 0.016, 8)
			k.cyl(tip - Vector3(0, 0.03, 0), tip + Vector3(0, 0.045, 0), 0.034, 0.028, 10)
			k.move(1.0, tip, 10.0)
			k.paint("15171a", 0.0, 0.3)
			for a in [0.0, PI * 0.5]:
				k.box(tip + Vector3(0, 0.055, 0), Vector3(0.34, 0.006, 0.030), 0.0, Basis(Vector3.UP, a))
	k.still()

static func _fighter(k: MeshKit) -> void:
	k.move(6.0)
	var y := 0.72
	k.paint("9aa3ad", 0.22, 0.3)
	k.cyl(Vector3(-0.46, y, 0), Vector3(0.18, y, 0), 0.066, 0.080, 14)
	k.cyl(Vector3(0.18, y, 0), Vector3(0.66, y - 0.012, 0), 0.080, 0.004, 14)
	for s in [-1.0, 1.0]: # intakes along the body
		k.box(Vector3(-0.06, y - 0.012, s * 0.085), Vector3(0.40, 0.080, 0.070), 0.02)
	k.paint("8b949e", 0.70, 0.3)
	k.plate(PackedVector2Array([Vector2(0.16, 0.05), Vector2(-0.30, 0.52), Vector2(-0.42, 0.52), Vector2(-0.34, 0.05)]), y - 0.014, y + 0.008)
	k.plate(PackedVector2Array([Vector2(0.16, -0.05), Vector2(-0.34, -0.05), Vector2(-0.42, -0.52), Vector2(-0.30, -0.52)]), y - 0.014, y + 0.008)
	k.plate(PackedVector2Array([Vector2(-0.38, 0.05), Vector2(-0.54, 0.25), Vector2(-0.61, 0.25), Vector2(-0.52, 0.05)]), y - 0.008, y + 0.008)
	k.plate(PackedVector2Array([Vector2(-0.38, -0.05), Vector2(-0.52, -0.05), Vector2(-0.61, -0.25), Vector2(-0.54, -0.25)]), y - 0.008, y + 0.008)
	k.paint("8b949e", 0.95, 0.3)
	for s in [-1.0, 1.0]:
		k.slab(PackedVector2Array([Vector2(-0.30, y + 0.04), Vector2(-0.50, y + 0.24), Vector2(-0.58, y + 0.24), Vector2(-0.52, y + 0.04)]), s * 0.075 - 0.008, s * 0.075 + 0.008)
	k.paint("20313d", 0.0, 0.9)
	k.ball(Vector3(0.22, y + 0.048, 0), Vector3(0.16, 0.062, 0.046), 12, 7)
	k.paint("e9ecee")
	for s in [-1.0, 1.0]:
		for z in [0.24, 0.38]:
			var x: float = -0.14 - (z - 0.24) * 0.9
			k.cyl(Vector3(x - 0.12, y - 0.045, s * z), Vector3(x + 0.12, y - 0.045, s * z), 0.015, 0.015, 7)
			k.cyl(Vector3(x + 0.12, y - 0.045, s * z), Vector3(x + 0.16, y - 0.045, s * z), 0.015, 0.002, 7)
	k.paint("2a2c30", 0.0, 0.6)
	k.cyl(Vector3(-0.52, y, 0), Vector3(-0.46, y, 0), 0.050, 0.068, 14, false)
	k.paint("ff9a3c", 0.0, 1.0)
	k.cyl(Vector3(-0.60, y, 0), Vector3(-0.50, y, 0), 0.008, 0.044, 10)
	k.still()

static func _bomber(k: MeshKit) -> void: # a flying wing
	k.move(6.0)
	var y := 0.80
	k.paint("4b525b", 0.42, 0.3)
	k.plate(PackedVector2Array([Vector2(0.44, 0.0), Vector2(-0.22, 0.74), Vector2(-0.36, 0.70), Vector2(-0.22, 0.46), Vector2(-0.38, 0.24), Vector2(-0.24, 0.0),
		Vector2(-0.38, -0.24), Vector2(-0.22, -0.46), Vector2(-0.36, -0.70), Vector2(-0.22, -0.74)]), y - 0.018, y + 0.014)
	k.ball(Vector3(0.05, y + 0.012, 0), Vector3(0.34, 0.095, 0.15), 14, 7)
	for s in [-1.0, 1.0]:
		k.ball(Vector3(-0.04, y + 0.014, s * 0.19), Vector3(0.21, 0.060, 0.070), 10, 6)
		k.paint("15171a")
		k.box(Vector3(0.12, y + 0.036, s * 0.19), Vector3(0.05, 0.036, 0.08), 0.01)
		k.paint("ff8a3c", 0.0, 1.0)
		k.box(Vector3(-0.235, y + 0.012, s * 0.19), Vector3(0.02, 0.020, 0.09), 0.0)
		k.paint("4b525b", 0.42, 0.3)
	k.paint("4b525b", 1.0, 0.3)
	for s in [-1.0, 1.0]: # wingtip bands
		k.plate(PackedVector2Array([Vector2(-0.10, s * 0.60), Vector2(-0.16, s * 0.67), Vector2(-0.32, s * 0.645), Vector2(-0.28, s * 0.57)]), y - 0.021, y + 0.017)
	k.paint("f0b43c", 0.0, 0.9)
	k.ball(Vector3(0.255, y + 0.055, 0), Vector3(0.075, 0.040, 0.075), 10, 5)
	k.still()

# --------------------------------------------------------------- buildings
static func _wall(k: MeshKit) -> void:
	k.paint(CONC, 0.05)
	for i in range(5):
		var z := (i - 2) * 0.285
		var x := 0.12 - absf(i - 2) * 0.05
		k.slab(PackedVector2Array([Vector2(x - 0.16, 0.0), Vector2(x - 0.10, 0.08), Vector2(x - 0.065, 0.46), Vector2(x + 0.065, 0.46), Vector2(x + 0.10, 0.08), Vector2(x + 0.16, 0.0)]), z - 0.136, z + 0.136)
	k.paint(CONC, 1.0)
	for i in range(5):
		var z := (i - 2) * 0.285
		var x := 0.12 - absf(i - 2) * 0.05
		k.box(Vector3(x, 0.40, z), Vector3(0.146, 0.05, 0.276), 0.0)
	k.paint(STEEL, 0.0, 0.6)
	for i in range(26 if not k.lite else 0): # razor wire
		var z := lerpf(-0.70, 0.70, i / 25.0)
		var x := 0.12 - absf(z / 0.285) * 0.05
		var a := i * 1.9
		k.cyl(Vector3(x + cos(a) * 0.05, 0.50 + sin(a) * 0.05, z), Vector3(x + cos(a + 1.9) * 0.05, 0.50 + sin(a + 1.9) * 0.05, z + 0.056), 0.006, 0.006, 3, false)
	# a watchtower behind it
	k.paint(WOOD)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.cyl(Vector3(-0.34 + sx * 0.13, 0, sz * 0.13), Vector3(-0.34 + sx * 0.09, 0.56, sz * 0.09), 0.020, 0.018, 6)
	k.box(Vector3(-0.34, 0.57, 0), Vector3(0.30, 0.035, 0.30), 0.006)
	k.paint(OLIVE, 0.4)
	k.box(Vector3(-0.34, 0.64, 0), Vector3(0.28, 0.10, 0.28), 0.01)
	k.paint(WOOD)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.cyl(Vector3(-0.34 + sx * 0.12, 0.68, sz * 0.12), Vector3(-0.34 + sx * 0.12, 0.84, sz * 0.12), 0.012, 0.012, 5)
	k.paint(OLIVE, 0.9)
	_frustum(k, PackedVector2Array([Vector2(-0.53, -0.19), Vector2(-0.15, -0.19), Vector2(-0.15, 0.19), Vector2(-0.53, 0.19)]), 0.84, 0.96, 0.15)
	k.paint("fff3c4", 0.0, 1.0)
	k.ball(Vector3(-0.21, 0.73, 0.0), Vector3(0.03, 0.03, 0.03), 8, 5)

static func _pennant(k: MeshKit, base: Vector3, h: float, l: float, w: float) -> void:
	k.paint(STEEL, 0.0, 0.6)
	k.cyl(base, base + Vector3(0, h, 0), 0.013, 0.010, 7)
	k.paint("f2c14e", 0.0, 0.6)
	k.ball(base + Vector3(0, h + 0.012, 0), Vector3(0.022, 0.022, 0.022), 8, 5)
	k.paint("ffffff", 1.0)
	var n := 7
	for i in range(n):
		var a := l * i / n
		var b := l * (i + 1) / n
		var y1 := base.y + h - 0.01
		for tr in [[a, y1, b, y1, b, y1 - w], [a, y1, b, y1 - w, a, y1 - w]]:
			for q in range(3):
				k.move(4.0, Vector3.ZERO, tr[q * 2] / maxf(l, 0.01) * 0.9)
				k.vert(Vector3(base.x + tr[q * 2], tr[q * 2 + 1], base.z), Vector3(0, 0, 1))
	k.still()

static func _barracks(k: MeshKit) -> void:
	k.paint("8d7f62")
	k.box(Vector3(0, 0.02, 0), Vector3(1.10, 0.04, 0.98), 0.02)
	for z in [-0.23, 0.23]: # two Quonset huts
		k.paint("7d8a63", 0.42, 0.3)
		var seg := 12
		for i in range(seg):
			var a0 := PI * i / seg
			var a1 := PI * (i + 1) / seg
			var r := 0.20
			var p0 := Vector3(0, 0.04 + sin(a0) * r * 1.25, z + cos(a0) * r)
			var p1 := Vector3(0, 0.04 + sin(a1) * r * 1.25, z + cos(a1) * r)
			var n0 := Vector3(0, sin(a0), cos(a0))
			var n1 := Vector3(0, sin(a1), cos(a1))
			var L := Vector3(-0.44, 0, 0)
			var R := Vector3(0.40, 0, 0)
			k.vert(p0 + L, n0); k.vert(p1 + R, n1); k.vert(p1 + L, n1)
			k.vert(p0 + L, n0); k.vert(p0 + R, n0); k.vert(p1 + R, n1)
			k.tri(Vector3(0.40, 0.04, z), p1 + R, p0 + R)
			k.tri(Vector3(-0.44, 0.04, z), p0 + L, p1 + L)
		k.paint("5b6748", 0.55, 0.3)
		for x in [-0.44, -0.16, 0.12, 0.40]: # ribs
			for i in range(seg):
				var a0 := PI * i / seg
				var a1 := PI * (i + 1) / seg
				k.cyl(Vector3(x, 0.04 + sin(a0) * 0.258, z + cos(a0) * 0.206), Vector3(x, 0.04 + sin(a1) * 0.258, z + cos(a1) * 0.206), 0.011, 0.011, 4, false)
		k.paint(WOOD)
		k.box(Vector3(0.405, 0.115, z), Vector3(0.015, 0.15, 0.10), 0.003)
		k.paint(LAMP, 0.0, 1.0)
		k.box(Vector3(0.408, 0.225, z), Vector3(0.012, 0.035, 0.05), 0.0)
	k.paint("8b7a55")
	for i in range(5):
		k.ball(Vector3(0.50, 0.065, -0.20 + i * 0.10), Vector3(0.05, 0.038, 0.062), 7, 4)
	_pennant(k, Vector3(0.47, 0.04, 0.40), 0.62, 0.30, 0.17)

static func _house(k: MeshKit, c: Vector3, sz: Vector3, yaw: float, wall: String, roof_c: String, rt: float) -> void:
	k.at(c, yaw)
	k.paint(wall)
	k.box(Vector3(0, sz.y * 0.5, 0), sz, 0.008)
	k.paint(roof_c, rt)
	k.roof(Vector3(0, sz.y, 0), Vector3(sz.x, sz.x * 0.52, sz.z), 0.028)
	k.paint("9c5a3c")
	k.box(Vector3(sz.x * 0.22, sz.y + sz.x * 0.36, sz.z * 0.24), Vector3(0.05, 0.16, 0.05), 0.004)
	k.paint("5a3a24")
	k.box(Vector3(sz.x * 0.5, 0.06, 0.0), Vector3(0.012, 0.12, 0.065), 0.002)
	k.paint("ffd27a", 0.0, 1.0)
	for z in [-1.0, 1.0]:
		k.box(Vector3(sz.x * 0.5, sz.y * 0.60, z * sz.z * 0.31), Vector3(0.010, 0.055, 0.05), 0.0)
	for x in [-1.0, 1.0]:
		k.box(Vector3(x * sz.x * 0.22, sz.y * 0.60, sz.z * 0.5), Vector3(0.05, 0.055, 0.010), 0.0)
	k.at(Vector3.ZERO)

static func _housing(k: MeshKit) -> void:
	k.paint("8a7f69")
	k.cyl(Vector3(0, 0, 0), Vector3(0, 0.022, 0), 0.66, 0.64, 18)
	_house(k, Vector3(-0.24, 0.02, -0.20), Vector3(0.32, 0.22, 0.38), 0.25, "efe7d6", "b0553b", 0.55)
	_house(k, Vector3(0.20, 0.02, -0.26), Vector3(0.26, 0.18, 0.30), -0.35, "e2d3b5", "a34d36", 0.55)
	_house(k, Vector3(0.24, 0.02, 0.22), Vector3(0.30, 0.20, 0.34), 0.12, "f3eee2", "b0553b", 0.55)
	_house(k, Vector3(-0.22, 0.02, 0.28), Vector3(0.26, 0.17, 0.30), -0.15, "e8dcc6", "9c4a34", 0.55)
	k.paint("5a4027")
	k.cyl(Vector3(0.0, 0.02, 0.02), Vector3(0.0, 0.16, 0.02), 0.018, 0.012, 6)
	k.paint("4f7a2c")
	k.ball(Vector3(0.0, 0.24, 0.02), Vector3(0.10, 0.11, 0.10), 9, 6)
	k.paint("6b9438")
	for p in [Vector3(-0.50, 0.06, 0.04), Vector3(0.48, 0.05, -0.02), Vector3(0.02, 0.05, 0.50)]:
		k.ball(p, Vector3(0.065, 0.055, 0.065), 7, 5)

static func _factory(k: MeshKit) -> void:
	k.paint("77736a")
	k.box(Vector3(0, 0.015, 0), Vector3(1.14, 0.03, 0.94), 0.01)
	k.paint("9b5440", 0.12)
	k.box(Vector3(-0.08, 0.17, 0.0), Vector3(0.82, 0.30, 0.60), 0.01)
	k.paint("5f6368", 0.65, 0.3)
	for i in range(4): # saw-tooth roof
		var x := -0.49 + i * 0.205
		k.slab(PackedVector2Array([Vector2(x, 0.32), Vector2(x + 0.205, 0.32), Vector2(x + 0.205, 0.46)]), -0.30, 0.30)
	k.paint("bfe6f2", 0.0, 0.9)
	for i in range(4):
		var x := -0.49 + i * 0.205
		k.box(Vector3(x + 0.207, 0.39, 0), Vector3(0.006, 0.10, 0.54), 0.0)
	k.paint("ffcf70", 0.0, 1.0)
	for i in range(5):
		k.box(Vector3(-0.40 + i * 0.16, 0.20, 0.302), Vector3(0.09, 0.09, 0.008), 0.0)
	k.paint("3a3e43", 0.0, 0.3)
	k.box(Vector3(0.335, 0.12, 0.0), Vector3(0.012, 0.18, 0.22), 0.002)
	for i in range(2): # chimneys with a nation band
		var p := Vector3(-0.36 + i * 0.22, 0, -0.38)
		k.paint("a8604a")
		k.cyl(p, p + Vector3(0, 0.82, 0), 0.062, 0.046, 12)
		k.paint("ffffff", 1.0)
		k.cyl(p + Vector3(0, 0.68, 0), p + Vector3(0, 0.76, 0), 0.054, 0.052, 12)
		k.paint("2a2522")
		k.cyl(p + Vector3(0, 0.82, 0), p + Vector3(0, 0.835, 0), 0.050, 0.048, 12)
	k.paint("b9bec2", 0.25, 0.6)
	k.cyl(Vector3(0.44, 0.03, -0.22), Vector3(0.44, 0.30, -0.22), 0.11, 0.11, 14)
	k.ball(Vector3(0.44, 0.30, -0.22), Vector3(0.11, 0.05, 0.11), 14, 4, 0.0, 1.0)
	k.paint("b5803e")
	for p in [Vector3(0.46, 0.075, 0.18), Vector3(0.46, 0.075, 0.30), Vector3(0.46, 0.165, 0.24)]:
		k.box(p, Vector3(0.10, 0.09, 0.10), 0.006)

static func _tower(k: MeshKit, c: Vector3, w: float, d: float, h: float, glass: String) -> void:
	k.paint(glass, 0.20, 0.9)
	k.box(c + Vector3(0, h * 0.5, 0), Vector3(w, h, d), 0.012)
	k.paint("dfe6ea", 0.10, 0.6)
	var floors := int(h / 0.085)
	for i in range(1, floors if not k.lite else 0): # floor lines
		k.box(c + Vector3(0, h * i / floors, 0), Vector3(w + 0.008, 0.010, d + 0.008), 0.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box(c + Vector3(sx * w * 0.5, h * 0.5, sz * d * 0.5), Vector3(0.020, h, 0.020), 0.0)
	k.paint("ffe3a0", 0.0, 1.0)
	var r := RandomNumberGenerator.new()
	r.seed = int(c.x * 977.0 + c.z * 131.0 + h * 57.0)
	for i in range(floors if not k.lite else 0):
		for f in range(4):
			if r.randf() > 0.42:
				continue
			var y := h * (i + 0.5) / floors
			var o := r.randf_range(-0.32, 0.32)
			var p := Vector3(w * 0.5 + 0.002, y, o * d) if f == 0 else (Vector3(-w * 0.5 - 0.002, y, o * d) if f == 1 else (Vector3(o * w, y, d * 0.5 + 0.002) if f == 2 else Vector3(o * w, y, -d * 0.5 - 0.002)))
			k.box(c + p, Vector3(0.004, 0.042, 0.052) if f < 2 else Vector3(0.052, 0.042, 0.004), 0.0)

static func _corporation(k: MeshKit) -> void:
	k.paint("9aa0a4")
	k.box(Vector3(0, 0.02, 0), Vector3(1.02, 0.04, 0.96), 0.02)
	_tower(k, Vector3(-0.05, 0.04, -0.06), 0.34, 0.34, 1.12, "2f5a78")
	_tower(k, Vector3(0.29, 0.04, 0.16), 0.24, 0.26, 0.66, "35667f")
	_tower(k, Vector3(-0.32, 0.04, 0.22), 0.24, 0.24, 0.46, "2b5068")
	k.paint("ffffff", 1.0, 1.0)
	k.box(Vector3(-0.05, 1.185, -0.06), Vector3(0.36, 0.035, 0.36), 0.0) # glowing crown
	k.paint("dfe6ea", 0.0, 0.6)
	k.cyl(Vector3(-0.05, 1.20, -0.06), Vector3(-0.05, 1.50, -0.06), 0.014, 0.004, 6)
	k.paint("ff4a4a", 0.0, 1.0)
	k.ball(Vector3(-0.05, 1.51, -0.06), Vector3(0.016, 0.016, 0.016), 6, 4)
	k.paint("4f7a2c")
	for p in [Vector3(0.38, 0.09, -0.30), Vector3(0.24, 0.09, -0.36), Vector3(-0.40, 0.09, -0.30)]:
		k.ball(p, Vector3(0.062, 0.07, 0.062), 7, 5)

static func _airport(k: MeshKit) -> void:
	k.paint("4a4e52")
	k.box(Vector3(0, 0.018, 0.24), Vector3(1.46, 0.036, 0.30), 0.006) # runway
	k.paint("70757a")
	k.box(Vector3(-0.04, 0.014, -0.18), Vector3(1.20, 0.028, 0.56), 0.006)
	k.paint("f1f1ea")
	for i in range(7):
		k.box(Vector3(-0.60 + i * 0.20, 0.038, 0.24), Vector3(0.10, 0.004, 0.016), 0.0)
	for i in range(4):
		for s in [-1.0, 1.0]:
			k.box(Vector3(s * 0.68, 0.038, 0.15 + i * 0.058), Vector3(0.055, 0.004, 0.028), 0.0)
	k.paint("ffe07a", 0.0, 1.0)
	for i in range(9):
		for z in [0.10, 0.38]:
			k.ball(Vector3(-0.70 + i * 0.175, 0.045, z), Vector3(0.011, 0.011, 0.011), 5, 3)
	# terminal: a long glass hall under a curved roof
	k.paint("e4e7e8")
	k.box(Vector3(-0.20, 0.09, -0.26), Vector3(0.62, 0.14, 0.24), 0.008)
	k.paint("2f5a78", 0.0, 0.9)
	k.box(Vector3(-0.20, 0.10, -0.139), Vector3(0.58, 0.085, 0.008), 0.0)
	k.paint("b9c2c8", 0.65, 0.3)
	var pts := PackedVector2Array()
	for i in range(9):
		var a := PI * i / 8.0
		pts.append(Vector2(-0.20 - cos(a) * 0.35, 0.16 + sin(a) * 0.11))
	k.slab(pts, -0.40, -0.12)
	# control tower
	k.paint("e4e7e8")
	k.cyl(Vector3(0.34, 0.02, -0.28), Vector3(0.34, 0.58, -0.28), 0.062, 0.050, 12)
	k.paint("2f5a78", 0.0, 0.9)
	k.cyl(Vector3(0.34, 0.58, -0.28), Vector3(0.34, 0.70, -0.28), 0.088, 0.122, 12)
	k.paint("ffffff", 1.0, 0.3)
	k.cyl(Vector3(0.34, 0.70, -0.28), Vector3(0.34, 0.735, -0.28), 0.130, 0.110, 12)
	k.move(2.0, Vector3(0.34, 0, -0.28))
	k.paint(STEEL, 0.0, 0.6)
	k.box(Vector3(0.34, 0.785, -0.28), Vector3(0.03, 0.045, 0.17), 0.006)
	k.still()
	# a parked jet
	k.at(Vector3(0.10, -0.26, 0.02), 0.5, 0.42)
	k.paint("d8dde1", 0.0, 0.3)
	var y := 0.80
	k.cyl(Vector3(-0.46, y, 0), Vector3(0.30, y, 0), 0.06, 0.08, 10)
	k.cyl(Vector3(0.30, y, 0), Vector3(0.62, y, 0), 0.08, 0.01, 10)
	k.paint("d8dde1", 0.8, 0.3)
	k.plate(PackedVector2Array([Vector2(0.18, 0.0), Vector2(-0.25, 0.50), Vector2(-0.38, 0.50), Vector2(-0.26, 0.0), Vector2(-0.38, -0.50), Vector2(-0.25, -0.50)]), y - 0.01, y + 0.01)
	k.slab(PackedVector2Array([Vector2(-0.28, y + 0.04), Vector2(-0.48, y + 0.26), Vector2(-0.55, y + 0.26), Vector2(-0.48, y + 0.04)]), -0.01, 0.01)
	k.at(Vector3.ZERO)

static func _hospital(k: MeshKit) -> void:
	k.paint("a7aba6")
	k.box(Vector3(0, 0.018, 0), Vector3(1.04, 0.036, 0.94), 0.012)
	k.paint("f3f5f4")
	k.box(Vector3(-0.10, 0.30, -0.12), Vector3(0.52, 0.52, 0.42), 0.012)
	k.box(Vector3(0.22, 0.15, 0.16), Vector3(0.46, 0.23, 0.44), 0.012)
	k.box(Vector3(-0.34, 0.15, 0.24), Vector3(0.26, 0.23, 0.28), 0.012)
	k.paint("dfe3e2", 1.0)
	k.box(Vector3(-0.10, 0.572, -0.12), Vector3(0.55, 0.028, 0.45), 0.004)
	k.box(Vector3(0.22, 0.277, 0.16), Vector3(0.48, 0.022, 0.46), 0.004)
	k.paint("ffe9b8", 0.0, 1.0)
	for j in range(3):
		for i in range(4):
			k.box(Vector3(-0.29 + i * 0.125, 0.33 + j * 0.075 - 0.02, 0.092), Vector3(0.070, 0.040, 0.006), 0.0)
			k.box(Vector3(0.161, 0.33 + j * 0.075 - 0.02, -0.27 + i * 0.095), Vector3(0.006, 0.040, 0.055), 0.0)
	# red cross on the roof and over the door
	k.paint("f4f6f5")
	k.cyl(Vector3(-0.10, 0.585, -0.12), Vector3(-0.10, 0.598, -0.12), 0.17, 0.17, 24)
	k.paint("e0232f", 0.0, 1.0)
	k.box(Vector3(-0.10, 0.605, -0.12), Vector3(0.23, 0.016, 0.075), 0.0)
	k.box(Vector3(-0.10, 0.605, -0.12), Vector3(0.075, 0.016, 0.23), 0.0)
	k.box(Vector3(0.455, 0.20, 0.16), Vector3(0.012, 0.045, 0.13), 0.0)
	k.box(Vector3(0.455, 0.20, 0.16), Vector3(0.012, 0.13, 0.045), 0.0)
	# ambulance
	k.paint("f6f7f7", 0.0, 0.3)
	k.box(Vector3(0.36, 0.085, -0.30), Vector3(0.20, 0.085, 0.10), 0.012)
	k.box(Vector3(0.465, 0.070, -0.30), Vector3(0.05, 0.055, 0.09), 0.01)
	k.paint("e0232f")
	k.box(Vector3(0.36, 0.085, -0.30), Vector3(0.202, 0.016, 0.104), 0.0)
	k.paint("4aa8ff", 0.0, 1.0)
	k.box(Vector3(0.40, 0.135, -0.30), Vector3(0.03, 0.014, 0.07), 0.0)
	k.paint(RUBBER)
	for x in [0.30, 0.45]:
		for s in [-1.0, 1.0]:
			k.cyl(Vector3(x, 0.052, -0.30 + s * 0.045), Vector3(x, 0.052, -0.30 + s * 0.058), 0.022, 0.022, 8)

# ----------------------------------------------------------- items and props
static func _missile(k: MeshKit, nuke: bool) -> void: # lies along +x round the origin
	var r := 0.105 if nuke else 0.060
	k.paint("6d7748" if nuke else "eceff1", 0.0, 0.3)
	k.cyl(Vector3(-0.40, 0, 0), Vector3(0.22, 0, 0), r, r, 16)
	k.paint("f2c230" if nuke else "d8352a", 0.0, 0.3)
	k.cyl(Vector3(0.05, 0, 0), Vector3(0.13, 0, 0), r * 1.03, r * 1.03, 16)
	if nuke:
		k.ball(Vector3(0.22, 0, 0), Vector3(0.22, r, r), 16, 8)
	else:
		k.cyl(Vector3(0.22, 0, 0), Vector3(0.36, 0, 0), r, r * 0.55, 16)
		k.ball(Vector3(0.36, 0, 0), Vector3(0.07, r * 0.55, r * 0.55), 12, 6)
	k.paint("4c5440" if nuke else "4a5058", 0.0, 0.3)
	for i in range(4):
		var keep := k.xf
		k.xf = k.xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * i + PI * 0.25), Vector3.ZERO)
		k.slab(PackedVector2Array([Vector2(-0.24, r * 0.9), Vector2(-0.40, r * 0.9), Vector2(-0.46, r * 2.3), Vector2(-0.38, r * 2.3)]), -0.008, 0.008)
		k.xf = keep
	k.paint("24262a", 0.0, 0.6)
	k.cyl(Vector3(-0.45, 0, 0), Vector3(-0.40, 0, 0), r * 0.8, r * 0.6, 14, false)

static func _missile_stand(k: MeshKit) -> void:
	k.paint("5b6167", 0.35, 0.3)
	k.cyl(Vector3(0, 0, 0), Vector3(0, 0.07, 0), 0.34, 0.30, 8)
	k.paint(STEEL, 0.0, 0.6)
	k.box(Vector3(-0.15, 0.55, 0), Vector3(0.05, 1.0, 0.05), 0.006)
	for y in [0.35, 0.60, 0.85]:
		k.box(Vector3(-0.08, y, 0), Vector3(0.12, 0.025, 0.10), 0.004)
	k.xf = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5).scaled(Vector3(1.25, 1.25, 1.25)), Vector3(0, 0.66, 0))
	_missile(k, false)
	k.at(Vector3.ZERO)

static func _nuke_stand(k: MeshKit) -> void:
	k.paint("5b6167", 0.35, 0.3)
	k.box(Vector3(0, 0.05, 0), Vector3(0.80, 0.07, 0.36), 0.015)
	for x in [-0.22, 0.22]:
		k.box(Vector3(x, 0.14, 0), Vector3(0.06, 0.14, 0.26), 0.01)
	k.xf = Transform3D(Basis.from_scale(Vector3(1.35, 1.6, 1.6)), Vector3(0.02, 0.36, 0))
	_missile(k, true)
	k.at(Vector3.ZERO)

static func _flag_pole(k: MeshKit) -> void: # a capital: plinth and mast (the cloth is flag.gdshader)
	k.paint("d8d2c4")
	k.cyl(Vector3(0, 0, 0), Vector3(0, 0.05, 0), 0.46, 0.44, 24)
	k.cyl(Vector3(0, 0.05, 0), Vector3(0, 0.10, 0), 0.34, 0.32, 24)
	k.paint("ffffff", 1.0, 0.3)
	k.cyl(Vector3(0, 0.10, 0), Vector3(0, 0.115, 0), 0.325, 0.31, 24)
	k.paint("d8d2c4")
	k.cyl(Vector3(0, 0.115, 0), Vector3(0, 0.24, 0), 0.10, 0.075, 14)
	for i in range(6):
		var a := TAU * i / 6.0
		var p := Vector3(cos(a), 0, sin(a)) * 0.40
		k.paint("d8d2c4")
		k.cyl(p + Vector3(0, 0.04, 0), p + Vector3(0, 0.15, 0), 0.026, 0.020, 8)
		k.paint("ffdf8c", 0.0, 1.0)
		k.ball(p + Vector3(0, 0.17, 0), Vector3(0.026, 0.026, 0.026), 8, 5)
	k.paint("e9ecef", 0.0, 0.6)
	k.cyl(Vector3(0, 0.24, 0), Vector3(0, 1.70, 0), 0.030, 0.020, 10)
	k.paint("f2c14e", 0.0, 0.6)
	k.ball(Vector3(0, 1.73, 0), Vector3(0.050, 0.050, 0.050), 12, 8)

static func _boat(k: MeshKit) -> void: # a landing craft; the unit stands in it
	k.paint("5d666e", 0.35, 0.3)
	var hull := PackedVector2Array([Vector2(-0.72, -0.34), Vector2(0.50, -0.34), Vector2(0.80, -0.18), Vector2(0.80, 0.18), Vector2(0.50, 0.34), Vector2(-0.72, 0.34)])
	var inner := PackedVector2Array()
	for p in hull:
		inner.append(p * Vector2(0.94, 0.86))
	var y0 := -0.14
	var y1 := 0.17
	for i in range(hull.size()):
		var a := hull[i]
		var b := hull[(i + 1) % hull.size()]
		var ia := inner[i]
		var ib := inner[(i + 1) % hull.size()]
		var q := [Vector3(a.x * 0.88, y0, a.y * 0.80), Vector3(b.x * 0.88, y0, b.y * 0.80), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)]
		k.quad(q[0], q[1], q[2], q[3])
		k.quad(Vector3(ia.x, 0.02, ia.y), Vector3(ia.x, y1, ia.y), Vector3(ib.x, y1, ib.y), Vector3(ib.x, 0.02, ib.y))
	k.paint("ffffff", 1.0, 0.3)
	for i in range(hull.size()): # gunwale in the nation's colour
		var a := (hull[i] + inner[i]) * 0.5
		var b := (hull[(i + 1) % hull.size()] + inner[(i + 1) % hull.size()]) * 0.5
		k.cyl(Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y), 0.030, 0.030, 6)
	k.paint("4a4f55")
	k.plate(inner, 0.0, 0.02)
	k.paint("5d666e", 0.35, 0.3)
	k.box(Vector3(-0.62, 0.24, 0), Vector3(0.18, 0.20, 0.30), 0.02)
	k.paint(GLASS, 0.0, 0.9)
	k.box(Vector3(-0.525, 0.28, 0), Vector3(0.01, 0.07, 0.24), 0.0)
