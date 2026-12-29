class_name MeshKit
extends RefCounted


class Surface:
	var v: = PackedVector3Array()
	var n: = PackedVector3Array()
	var c: = PackedColorArray()
	var i: = PackedInt32Array()

var surfaces: Dictionary = { }

var wear: = 0.0

var _s: Surface
var _color: = Color.WHITE
var _xf: = Transform3D.IDENTITY
var _stack: Array[Transform3D] = []


func use(key: String, color: Color = Color.WHITE) -> MeshKit:
	if not surfaces.has(key):
		surfaces[key] = Surface.new()
	_s = surfaces[key]
	_color = color
	return self


func push() -> void:
	_stack.append(_xf)


func pop() -> void:
	_xf = _stack.pop_back()


func move(offset: Vector3) -> void:
	_xf = _xf.translated_local(offset)


func rot_x(a: float) -> void:
	_xf = _xf.rotated_local(Vector3.RIGHT, a)


func rot_y(a: float) -> void:
	_xf = _xf.rotated_local(Vector3.UP, a)


func rot_z(a: float) -> void:
	_xf = _xf.rotated_local(Vector3.BACK, a)


func vertex(p: Vector3, n: Vector3, lighten: = 0.0) -> int:
	_s.v.append(_xf * p)
	_s.n.append((_xf.basis * n).normalized())
	if lighten != 0.0:
		_s.c.append(Color(_color.r + lighten, _color.g + lighten, _color.b + lighten))
	else:
		_s.c.append(_color)
	return _s.v.size() - 1



func add_tri(a: int, b: int, c: int) -> void:
	var pa: Vector3 = _s.v[a]
	var face: Vector3 = (_s.v[b] - pa).cross(_s.v[c] - pa)
	var outward: Vector3 = _s.n[a] + _s.n[b] + _s.n[c]
	_s.i.append(a)
	if face.dot(outward) > 0.0:
		_s.i.append(c)
		_s.i.append(b)
	else:
		_s.i.append(b)
		_s.i.append(c)


func tri_flat(a: Vector3, b: Vector3, c: Vector3, n: Vector3, lighten: = 0.0) -> void:
	var i0: = vertex(a, n, lighten)
	var i1: = vertex(b, n, lighten)
	var i2: = vertex(c, n, lighten)
	add_tri(i0, i1, i2)



func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, lighten: = 0.0) -> void:
	var i0: = vertex(a, n, lighten)
	var i1: = vertex(b, n, lighten)
	var i2: = vertex(c, n, lighten)
	var i3: = vertex(d, n, lighten)
	add_tri(i0, i1, i2)
	add_tri(i0, i2, i3)


func box(center: Vector3, size: Vector3) -> void:
	chamfer_box(center, size, 0.0)


func chamfer_box(center: Vector3, size: Vector3, ch: float) -> void:
	var h: = size * 0.5
	ch = minf(ch, minf(h.x, minf(h.y, h.z)) * 0.9)
	for axis in 3:
		var u: int = (axis + 1) % 3
		var w: int = (axis + 2) % 3
		for s in [-1.0, 1.0]:
			var p: Array[Vector3] = []
			for corner in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var q: = Vector3.ZERO
				q[axis] = center[axis] + s * h[axis]
				q[u] = center[u] + corner[0] * (h[u] - ch)
				q[w] = center[w] + corner[1] * (h[w] - ch)
				p.append(q)
			var n: = Vector3.ZERO
			n[axis] = s
			quad(p[0], p[1], p[2], p[3], n)
	if ch <= 0.0:
		return
	for axis in 3:
		var u: int = (axis + 1) % 3
		var w: int = (axis + 2) % 3
		for su in [-1.0, 1.0]:
			for sw in [-1.0, 1.0]:
				var p: Array[Vector3] = []
				for k in 4:
					var along: float = - (h[axis] - ch) if (k == 0 or k == 3) else (h[axis] - ch)
					var on_u: bool = k < 2
					var q: = Vector3.ZERO
					q[axis] = center[axis] + along
					q[u] = center[u] + su * (h[u] if on_u else h[u] - ch)
					q[w] = center[w] + sw * (h[w] - ch if on_u else h[w])
					p.append(q)
				var n: = Vector3.ZERO
				n[u] = su
				n[w] = sw
				quad(p[0], p[1], p[2], p[3], n.normalized(), wear)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var a: = center + Vector3(sx * h.x, sy * (h.y - ch), sz * (h.z - ch))
				var b: = center + Vector3(sx * (h.x - ch), sy * h.y, sz * (h.z - ch))
				var c: = center + Vector3(sx * (h.x - ch), sy * (h.y - ch), sz * h.z)
				tri_flat(a, b, c, Vector3(sx, sy, sz).normalized(), wear)


func _frame(axis: Vector3) -> Array:
	var ref: = Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT
	var u: = ref.cross(axis).normalized()
	return [u, axis.cross(u).normalized()]



func cylinder(p0: Vector3, p1: Vector3, r0: float, r1: float, seg: int, cap0: = true, cap1: = true) -> void:
	var axis: = p1 - p0
	var length: = axis.length()
	axis = axis.normalized()
	var f: = _frame(axis)
	var u: Vector3 = f[0]
	var w: Vector3 = f[1]
	var slope: = (r0 - r1) / maxf(length, 1e-06)
	var ring0: = PackedInt32Array()
	var ring1: = PackedInt32Array()
	for i in seg + 1:
		var a: = TAU * i / seg
		var d: = u * cos(a) + w * sin(a)
		var n: = (d + axis * slope).normalized()
		ring0.append(vertex(p0 + d * r0, n))
		ring1.append(vertex(p1 + d * r1, n))
	for i in seg:
		add_tri(ring0[i], ring0[i + 1], ring1[i + 1])
		add_tri(ring0[i], ring1[i + 1], ring1[i])
	if cap0:
		disc(p0, - axis, 0.0, r0, seg)
	if cap1:
		disc(p1, axis, 0.0, r1, seg)



func disc(center: Vector3, n: Vector3, inner: float, outer: float, seg: int) -> void:
	var f: = _frame(n)
	var u: Vector3 = f[0]
	var w: Vector3 = f[1]
	for i in seg:
		var a: = TAU * i / seg
		var b: = TAU * (i + 1) / seg
		var da: = u * cos(a) + w * sin(a)
		var db: = u * cos(b) + w * sin(b)
		if inner <= 0.0:
			tri_flat(center, center + da * outer, center + db * outer, n)
		else:
			quad(center + da * inner, center + da * outer, center + db * outer, center + db * inner, n)



func tube(p0: Vector3, p1: Vector3, r_out: float, r_in: float, seg: int) -> void:
	var axis: = (p1 - p0).normalized()
	var f: = _frame(axis)
	var u: Vector3 = f[0]
	var w: Vector3 = f[1]
	cylinder(p0, p1, r_out, r_out, seg, false, false)
	var a: = PackedInt32Array()
	var b: = PackedInt32Array()
	for i in seg + 1:
		var t: = TAU * i / seg
		var d: = u * cos(t) + w * sin(t)
		a.append(vertex(p0 + d * r_in, - d))
		b.append(vertex(p1 + d * r_in, - d))
	for i in seg:
		add_tri(a[i], b[i + 1], a[i + 1])
		add_tri(a[i], b[i], b[i + 1])
	disc(p0, - axis, r_in, r_out, seg)
	disc(p1, axis, r_in, r_out, seg)


func ellipsoid(center: Vector3, radii: Vector3, stacks: int, slices: int) -> void:
	var rows: Array = []
	for j in stacks + 1:
		var phi: = PI * j / stacks - PI / 2.0
		var row: = PackedInt32Array()
		for i in slices + 1:
			var th: = TAU * i / slices
			var d: = Vector3(cos(phi) * cos(th), sin(phi), cos(phi) * sin(th))
			row.append(vertex(center + d * radii, (d / radii).normalized()))
		rows.append(row)
	for j in stacks:
		for i in slices:
			add_tri(rows[j][i], rows[j + 1][i], rows[j + 1][i + 1])
			add_tri(rows[j][i], rows[j + 1][i + 1], rows[j][i + 1])



func capsule(p0: Vector3, p1: Vector3, r0: float, r1: float, seg: int) -> void:
	cylinder(p0, p1, r0, r1, seg, false, false)
	ellipsoid(p0, Vector3(r0, r0, r0), maxi(4, seg / 2), seg)
	ellipsoid(p1, Vector3(r1, r1, r1), maxi(4, seg / 2), seg)


func torus(center: Vector3, axis: Vector3, major: float, minor: float, seg: int, sides: int) -> void:
	var n: = axis.normalized()
	var f: = _frame(n)
	var u: Vector3 = f[0]
	var w: Vector3 = f[1]
	var rows: Array = []
	for i in seg + 1:
		var a: = TAU * i / seg
		var d: = u * cos(a) + w * sin(a)
		var row: = PackedInt32Array()
		for j in sides + 1:
			var b: = TAU * j / sides
			var nn: = d * cos(b) + n * sin(b)
			row.append(vertex(center + d * major + nn * minor, nn))
		rows.append(row)
	for i in seg:
		for j in sides:
			add_tri(rows[i][j], rows[i + 1][j], rows[i + 1][j + 1])
			add_tri(rows[i][j], rows[i + 1][j + 1], rows[i][j + 1])


static func _inset(p: PackedVector2Array, d: float) -> PackedVector2Array:
	var count: = p.size()
	var out: = PackedVector2Array()
	for i in count:
		var e1: = (p[i] - p[(i + count - 1) % count]).normalized()
		var e2: = (p[(i + 1) % count] - p[i]).normalized()
		var n1: = Vector2(- e1.y, e1.x)
		var n2: = Vector2(- e2.y, e2.x)
		var k: = d / maxf(1.0 + n1.dot(n2), 0.35)
		out.append(p[i] + (n1 + n2) * k)
	return out




func extrude(profile: Array, half_width: float, ch: = 0.0) -> void:
	var p: = PackedVector2Array()
	for i in range(0, profile.size(), 2):
		p.append(Vector2(profile[i], profile[i + 1]))
	if Geometry2D.is_polygon_clockwise(p):
		p.reverse()
	ch = minf(ch, half_width * 0.8)
	var inner: = _inset(p, ch)
	var tris: = Geometry2D.triangulate_polygon(inner)
	if tris.is_empty():
		inner = p
		tris = Geometry2D.triangulate_polygon(inner)
	for side in [-1.0, 1.0]:
		var nrm: = Vector3(side, 0.0, 0.0)
		var x: float = side * half_width
		for t in range(0, tris.size(), 3):
			var a: = inner[tris[t]]
			var b: = inner[tris[t + 1]]
			var c: = inner[tris[t + 2]]
			tri_flat(Vector3(x, a.y, - a.x), Vector3(x, b.y, - b.x), Vector3(x, c.y, - c.x), nrm)
	var count: = p.size()
	var xi: = half_width - ch
	for i in count:
		var j: = (i + 1) % count
		var edge: = p[j] - p[i]
		if edge.length() < 1e-06:
			continue
		var nu: = edge.normalized().y
		var nv: = - edge.normalized().x
		quad(Vector3(- xi, p[i].y, - p[i].x), Vector3(xi, p[i].y, - p[i].x),
				Vector3(xi, p[j].y, - p[j].x), Vector3(- xi, p[j].y, - p[j].x), Vector3(0.0, nv, - nu))
		if ch > 0.0:
			for side in [-1.0, 1.0]:
				quad(Vector3(side * xi, p[i].y, - p[i].x), Vector3(side * xi, p[j].y, - p[j].x),
						Vector3(side * half_width, inner[j].y, - inner[j].x), Vector3(side * half_width, inner[i].y, - inner[i].x),
						Vector3(side, nv, - nu).normalized(), wear)



func plate(xy: Array, half_thickness: float, ch: = 0.0) -> void:
	var p: Array = []
	for i in range(0, xy.size(), 2):
		p.append(- xy[i])
		p.append(xy[i + 1])
	push()
	rot_y(PI / 2.0)
	extrude(p, half_thickness, ch)
	pop()



func ridge(x: float, profile: Array, half_width: float) -> void:
	push()
	move(Vector3(x, 0.0, 0.0))
	extrude(profile, half_width, 0.0)
	pop()


func build(lib: MaterialLibrary, viewmodel: = false) -> ArrayMesh:
	var mesh: = ArrayMesh.new()
	for key in surfaces:
		var s: Surface = surfaces[key]
		if s.i.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s.v
		arrays[Mesh.ARRAY_NORMAL] = s.n
		arrays[Mesh.ARRAY_COLOR] = s.c
		arrays[Mesh.ARRAY_INDEX] = s.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, lib.get_material(key, viewmodel))
	return mesh
