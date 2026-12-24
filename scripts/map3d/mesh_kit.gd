# Builds meshes out of simple solids, for the 3D map's models (see unit_models.gd and
# scenery_models.gd). Set the paint and the moving part, then add shapes: each is
# written into one vertex buffer in the layout unit.gdshader and scenery.gdshader read.
# Units: hex size 1 (centre to corner), y up, models face +x.
extends RefCounted
class_name MeshKit

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _cu := PackedFloat32Array()

var xf := Transform3D.IDENTITY # applied to everything added
var color := Color.WHITE       # paint (linear)
var tint := 0.0                # share of the nation's colour
var finish := 0.0              # see unit.gdshader: 0 matt .. 0.6 metal, 0.9 glass, 1 glowing
var part := 0.0                # moving part id
var phase := 0.0
var pivot := Vector3.ZERO
var lite := false # a light version for seeing from afar: fewer sides, no bevels, no trinkets

func paint(hex: String, nation: float = 0.0, fin: float = 0.0) -> MeshKit:
	color = Color.html(hex).srgb_to_linear()
	tint = nation
	finish = fin
	return self

func move(id: float, at: Vector3 = Vector3.ZERO, ph: float = 0.0) -> MeshKit:
	part = id
	pivot = xf * at
	phase = ph
	return self

func still() -> MeshKit:
	return move(0.0)

func at(pos: Vector3, yaw: float = 0.0, k: float = 1.0) -> MeshKit:
	xf = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(k, k, k)), pos)
	return self

func vert(p: Vector3, nrm: Vector3) -> void:
	_v.append(xf * p)
	_n.append((xf.basis * nrm).normalized())
	_c.append(color)
	_uv.append(Vector2(tint, finish))
	_uv2.append(Vector2(part, phase))
	_cu.append_array([pivot.x, pivot.y, pivot.z, 0.0])

func tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	var nn := (c - a).cross(b - a)
	if nn.length_squared() < 1e-12:
		return
	nn = nn.normalized()
	vert(a, nn)
	vert(b, nn)
	vert(c, nn)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tri(a, b, c)
	tri(a, c, d)

# A box centred on `c`, its edges cut by `bev` so they catch the light.
func box(c: Vector3, size: Vector3, bev: float = 0.012, basis: Basis = Basis.IDENTITY) -> void:
	var h := size * 0.5
	if lite:
		if size[size.max_axis_index()] < 0.10:
			return
		bev = 0.0
	bev = minf(bev, minf(h.x, minf(h.y, h.z)) * 0.6)
	var P := func(sx: float, sy: float, sz: float, ax: int) -> Vector3:
		var p := Vector3(sx * h.x, sy * h.y, sz * h.z)
		if ax != 0: p.x -= sx * bev
		if ax != 1: p.y -= sy * bev
		if ax != 2: p.z -= sz * bev
		return c + basis * p
	# (every triangle is turned to face away from the centre)
	var out := func(pts: Array) -> void:
		var mid := Vector3.ZERO
		for q in pts:
			mid += q
		mid = mid / pts.size() - c
		var nn: Vector3 = (pts[2] - pts[0]).cross(pts[1] - pts[0])
		if nn.dot(mid) < 0.0:
			pts.reverse()
		tri(pts[0], pts[1], pts[2])
		if pts.size() == 4:
			tri(pts[0], pts[2], pts[3])
	for s in [-1.0, 1.0]:
		out.call([P.call(s, -1.0, -1.0, 0), P.call(s, 1.0, -1.0, 0), P.call(s, 1.0, 1.0, 0), P.call(s, -1.0, 1.0, 0)])
		out.call([P.call(-1.0, s, -1.0, 1), P.call(1.0, s, -1.0, 1), P.call(1.0, s, 1.0, 1), P.call(-1.0, s, 1.0, 1)])
		out.call([P.call(-1.0, -1.0, s, 2), P.call(1.0, -1.0, s, 2), P.call(1.0, 1.0, s, 2), P.call(-1.0, 1.0, s, 2)])
		if bev <= 0.0005:
			continue
		for t in [-1.0, 1.0]:
			out.call([P.call(s, t, -1.0, 0), P.call(s, t, 1.0, 0), P.call(s, t, 1.0, 1), P.call(s, t, -1.0, 1)])
			out.call([P.call(s, -1.0, t, 0), P.call(s, 1.0, t, 0), P.call(s, 1.0, t, 2), P.call(s, -1.0, t, 2)])
			out.call([P.call(-1.0, s, t, 1), P.call(1.0, s, t, 1), P.call(1.0, s, t, 2), P.call(-1.0, s, t, 2)])
			for u in [-1.0, 1.0]:
				out.call([P.call(s, t, u, 0), P.call(s, t, u, 1), P.call(s, t, u, 2)])

# A tapering tube from a to b (cone when a radius is 0).
func cyl(a: Vector3, b: Vector3, r0: float, r1: float, seg: int = 10, caps: bool = true) -> void:
	var ax := (b - a)
	var l := ax.length()
	if lite:
		if maxf(l, maxf(r0, r1) * 2.0) < 0.10:
			return
		seg = clampi(int(seg * 0.5), 4, 7)
	if l < 1e-6:
		return
	ax /= l
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := ax.cross(u)
	var slope := (r0 - r1) / l
	for i in range(seg):
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := u * cos(a0) + w * sin(a0)
		var d1 := u * cos(a1) + w * sin(a1)
		var n0 := (d0 + ax * slope).normalized()
		var n1 := (d1 + ax * slope).normalized()
		vert(a + d0 * r0, n0); vert(b + d1 * r1, n1); vert(b + d0 * r1, n0)
		vert(a + d0 * r0, n0); vert(a + d1 * r0, n1); vert(b + d1 * r1, n1)
		if caps:
			if r0 > 0.001:
				vert(a, -ax); vert(a + d1 * r0, -ax); vert(a + d0 * r0, -ax)
			if r1 > 0.001:
				vert(b, ax); vert(b + d0 * r1, ax); vert(b + d1 * r1, ax)

# An ellipsoid; `lo`..`hi` keeps only part of its height (-1 bottom .. 1 top).
func ball(c: Vector3, r: Vector3, seg: int = 10, rings: int = 6, lo: float = -1.0, hi: float = 1.0) -> void:
	if lite:
		if maxf(r.x, maxf(r.y, r.z)) < 0.05:
			return
		seg = clampi(int(seg * 0.6), 5, 7)
		rings = clampi(int(rings * 0.5), 2, 4)
	var t0 := asin(clampf(lo, -1.0, 1.0))
	var t1 := asin(clampf(hi, -1.0, 1.0))
	var pt := func(i: int, j: int) -> Array:
		var th := lerpf(t0, t1, float(j) / rings)
		var a := TAU * i / seg
		var d := Vector3(cos(th) * cos(a), sin(th), cos(th) * sin(a))
		return [c + d * r, (d / r).normalized()]
	for j in range(rings):
		for i in range(seg):
			var a: Array = pt.call(i, j)
			var b: Array = pt.call(i + 1, j)
			var e: Array = pt.call(i + 1, j + 1)
			var f: Array = pt.call(i, j + 1)
			if j > 0 or lo > -0.999:
				vert(a[0], a[1]); vert(b[0], b[1]); vert(e[0], e[1])
			if j < rings - 1 or hi < 0.999:
				vert(a[0], a[1]); vert(e[0], e[1]); vert(f[0], f[1])

# A flat outline (x, y pairs) pushed out along z from z0 to z1.
func slab(pts: PackedVector2Array, z0: float, z1: float) -> void:
	var tris := Geometry2D.triangulate_polygon(pts)
	for i in range(0, tris.size(), 3):
		var a := pts[tris[i]]
		var b := pts[tris[i + 1]]
		var c := pts[tris[i + 2]]
		if (b - a).cross(c - a) < 0.0:
			var tmp := b
			b = c
			c = tmp
		tri(Vector3(a.x, a.y, z1), Vector3(c.x, c.y, z1), Vector3(b.x, b.y, z1))
		tri(Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(c.x, c.y, z0))
	for i in range(pts.size()):
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var p := [Vector3(a.x, a.y, z0), Vector3(a.x, a.y, z1), Vector3(b.x, b.y, z1), Vector3(b.x, b.y, z0)]
		var nn: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
		var outw := Vector3(b.y - a.y, a.x - b.x, 0.0)
		if nn.dot(outw) < 0.0:
			p.reverse()
		quad(p[0], p[1], p[2], p[3])

# A plan-view outline (x, z pairs) with thickness y0..y1 (wings).
func plate(pts: PackedVector2Array, y0: float, y1: float) -> void:
	var keep := xf
	# slab() works in x/y: lay it down
	xf = xf * Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3.ZERO)
	slab(pts, y0, y1)
	xf = keep

func roof(c: Vector3, size: Vector3, over: float = 0.02) -> void: # gable, ridge along z
	var hx := size.x * 0.5 + over
	slab(PackedVector2Array([Vector2(c.x - hx, c.y), Vector2(c.x + hx, c.y), Vector2(c.x, c.y + size.y)]), c.z - size.z * 0.5 - over, c.z + size.z * 0.5 + over)

func tri_count() -> int:
	return _v.size() / 3

func mesh() -> ArrayMesh:
	# wind every triangle to face the way its normals point
	for i in range(0, _v.size(), 3):
		if (_v[i + 2] - _v[i]).cross(_v[i + 1] - _v[i]).dot(_n[i] + _n[i + 1] + _n[i + 2]) < 0.0:
			for a in [_v, _n, _c, _uv, _uv2]:
				var t = a[i + 1]
				a[i + 1] = a[i + 2]
				a[i + 2] = t
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_TEX_UV2] = _uv2
	arr[Mesh.ARRAY_CUSTOM0] = _cu
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out
