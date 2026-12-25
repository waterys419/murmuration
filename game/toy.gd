extends RefCounted
## A small kit for building storybook things in code: rounded boxes, turned shapes, bent tubes and
## soft pillows of snow. Everything has smooth, rounded edges and true normals, so it holds up close.
## Each point carries a colour, a material number for the shader (UV.x), one extra number (UV.y),
## pattern coordinates in metres (UV2) and, for figures, the joint it turns about (CUSTOM0).

enum { PAINT, SNOW, PLASTER, WOOD, STONE, SHINGLE, WINDOW, GLOSS, CANDY, BULB, CLOTH, ICE }

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var u1 := PackedVector2Array()
var u2 := PackedVector2Array()
var joint := PackedFloat32Array()
var idx := PackedInt32Array()

var xf := Transform3D.IDENTITY  # where the next shape goes
var col := Color.WHITE
var mat := PAINT
var extra := 0.0
var pivot := Vector4.ZERO  # joint (x, y, z) and which limb it belongs to
var jointed := false
var plain := false  # fewer points at the ends of tubes, for very small things


func paint(color: Color, material := PAINT, ex := 0.0) -> void:
	col = color
	mat = material
	extra = ex


func point(p: Vector3, nn: Vector3, uv := Vector2.ZERO) -> int:
	v.append(xf * p)
	n.append((xf.basis * nn).normalized())
	c.append(col)
	u1.append(Vector2(mat, extra))
	u2.append(uv)
	if jointed:
		joint.append(pivot.x)
		joint.append(pivot.y)
		joint.append(pivot.z)
		joint.append(pivot.w)
	return v.size() - 1


# Always faces the way its normals point, whichever order the corners come in.
func tri(a: int, b: int, d: int) -> void:
	var va := v[a]
	var x := (v[b] - va).cross(v[d] - va)
	if x.length_squared() < 1e-12:
		return
	idx.append(a)
	if x.dot(n[a] + n[b] + n[d]) > 0.0:
		idx.append(d)
		idx.append(b)
	else:
		idx.append(b)
		idx.append(d)


func _weave(first: int, rows: int, cols: int) -> void:
	for j in rows - 1:
		for i in cols - 1:
			var a := first + j * cols + i
			tri(a, a + 1, a + cols)
			tri(a + 1, a + cols + 1, a + cols)


# Any smooth sheet: fn(u, v) gives the point, with u and v from 0 to 1. Normals come from the sheet
# itself and point away from the given inside point's side (flip turns them round).
func sheet(nu: int, nv: int, fn: Callable, flip := false, uv_scale := Vector2.ONE) -> void:
	var pts := PackedVector3Array()
	pts.resize((nu + 1) * (nv + 1))
	for j in nv + 1:
		for i in nu + 1:
			pts[j * (nu + 1) + i] = fn.call(float(i) / nu, float(j) / nv)
	grid(nu, nv, pts, flip, uv_scale)


func grid(nu: int, nv: int, pts: PackedVector3Array, flip := false, uv_scale := Vector2.ONE) -> void:
	var w := nu + 1
	var first := v.size()
	var s := -1.0 if flip else 1.0
	for j in nv + 1:
		for i in nu + 1:
			var a := pts[j * w + maxi(i - 1, 0)]
			var b := pts[j * w + mini(i + 1, nu)]
			var d := pts[maxi(j - 1, 0) * w + i]
			var e := pts[mini(j + 1, nv) * w + i]
			var nn := (b - a).cross(e - d) * s
			if nn.length_squared() < 1e-14:
				nn = Vector3.UP
			point(pts[j * w + i], nn.normalized(), Vector2(float(i) / nu, float(j) / nv) * uv_scale)
	_weave(first, nv + 1, w)


# A box with rounded edges, centred at c0. size is the whole size.
func box(c0: Vector3, size: Vector3, bevel := 0.1, fine := false) -> void:
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.98)
	var core := h - Vector3.ONE * b
	for axis in 3:
		var ua := (axis + 1) % 3
		var va := (axis + 2) % 3
		var su := _stops(h[ua], b, fine)
		var sv := _stops(h[va], b, fine)
		for side in [-1.0, 1.0]:
			var first := v.size()
			for q: float in sv:
				for p: float in su:
					var at := Vector3.ZERO
					at[axis] = h[axis] * side
					at[ua] = p
					at[va] = q
					var inner := at.clamp(-core, core)
					var nn := (at - inner).normalized()
					var uv := Vector2(p, q) if size[ua] >= size[va] else Vector2(q, p)
					point(c0 + inner + nn * b, nn, uv + Vector2(c0[ua], c0[va]) * 0.37)
			_weave(first, sv.size(), su.size())


func _stops(h: float, b: float, fine: bool) -> PackedFloat32Array:
	if fine:
		return PackedFloat32Array([-h, -h + b * 0.5858, -h + b, h - b, h - b * 0.5858, h])
	return PackedFloat32Array([-h, -h + b, h - b, h])


# Turn a profile round the upright axis. profile: Vector2(radius, height) from bottom to top.
# Two equal points in a row make a crisp edge. wobble(angle, t) can push the radius in and out.
func lathe(profile: Array, seg := 20, wobble := Callable()) -> void:
	var k := profile.size()
	var nrm: Array[Vector2] = []
	for i in k:
		var a: Vector2 = profile[maxi(i - 1, 0)]
		var b: Vector2 = profile[mini(i + 1, k - 1)]
		var here: Vector2 = profile[i]
		if i > 0 and here.is_equal_approx(profile[i - 1]):
			a = here
		elif i < k - 1 and here.is_equal_approx(profile[i + 1]):
			b = here
		var d := b - a
		nrm.append(Vector2(d.y, -d.x).normalized())
	var first := v.size()
	var run := 0.0
	for i in k:
		if i > 0:
			run += (profile[i] as Vector2).distance_to(profile[i - 1])
		for j in seg + 1:
			var th := TAU * j / seg
			var r: float = profile[i].x
			if wobble.is_valid():
				r *= wobble.call(th, float(i) / (k - 1))
			var dir := Vector3(cos(th), 0, sin(th))
			point(dir * r + Vector3.UP * profile[i].y, (dir * nrm[i].x + Vector3.UP * nrm[i].y).normalized(),
				Vector2(th * maxf(profile[i].x, 0.05), run))
	_weave(first, k, seg + 1)


func lathe_at(at: Vector3, profile: Array, seg := 20) -> void:
	var keep := xf
	xf = keep * Transform3D(Basis.IDENTITY, at)
	lathe(profile, seg)
	xf = keep


func ball(c0: Vector3, r: Vector3, seg := 16, rings := 10) -> void:
	var first := v.size()
	for j in rings + 1:
		var ph := PI * j / rings
		for i in seg + 1:
			var th := TAU * i / seg
			var d := Vector3(sin(ph) * cos(th), -cos(ph), sin(ph) * sin(th))
			point(c0 + d * r, (d / r).normalized(), Vector2(th * r.x, ph * r.y))
	_weave(first, rings + 1, seg + 1)


# A bent tube through the points with a radius at each, rounded at both ends. flat squashes it sideways.
func tube(path: Array, radii: Array, seg := 10, caps := true, flat := 1.0, side := Vector3.ZERO) -> void:
	var pts: Array[Vector3] = []
	var rad: Array[float] = []
	var k := path.size()
	var steps: Array = ([0.0, 0.7] if plain else [0.0, 0.38, 0.71, 0.92]) if caps else []
	var t0: Vector3 = (path[1] - path[0]).normalized()
	var t1: Vector3 = (path[k - 1] - path[k - 2]).normalized()
	for s: float in steps:
		pts.append(path[0] - t0 * radii[0] * sqrt(1.0 - s * s))
		rad.append(maxf(radii[0] * s, 0.0001))
	for i in k:
		pts.append(path[i])
		rad.append(radii[i])
	for q in steps.size():
		var s: float = steps[steps.size() - 1 - q]
		pts.append(path[k - 1] + t1 * radii[k - 1] * sqrt(1.0 - s * s))
		rad.append(maxf(radii[k - 1] * s, 0.0001))
	var first := v.size()
	var m := pts.size()
	var frame_x := side
	var run := 0.0
	for i in m:
		var t: Vector3
		if caps and i < steps.size():
			t = t0
		elif caps and i >= m - steps.size():
			t = t1
		else:
			t = (pts[mini(i + 1, m - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if frame_x == Vector3.ZERO:
			frame_x = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		frame_x = (frame_x - t * frame_x.dot(t)).normalized()
		var frame_y := t.cross(frame_x)
		if i > 0:
			run += pts[i].distance_to(pts[i - 1])
		var slope := 0.0
		if i > 0 and i < m - 1:
			slope = (rad[i - 1] - rad[i + 1]) / maxf(pts[i + 1].distance_to(pts[i - 1]), 0.0001)
		elif i == 0:
			slope = -50.0
		else:
			slope = 50.0
		if not caps and (i == 0 or i == m - 1):
			slope = 0.0
		for j in seg + 1:
			var th := TAU * j / seg
			var d := frame_x * cos(th) + frame_y * sin(th) * flat
			var nn := (frame_x * cos(th) * flat + frame_y * sin(th)).normalized()
			point(pts[i] + d * rad[i], (nn + t * slope).normalized(), Vector2(run, th / TAU))
	_weave(first, m, seg + 1)


# A soft cushion of snow over a sheet: fn(u, v) is the surface below it, up(u, v) the way it swells.
# It bulges over its own edges, like snow that has settled.
func pillow(nu: int, nv: int, fn: Callable, up: Vector3, thick: float, lip := 0.12, lump := Callable()) -> void:
	var au := _axis(nu)
	var av := _axis(nv)
	var w := au.size()
	var pts := PackedVector3Array()
	for q: Vector2 in av:
		for p: Vector2 in au:
			var base: Vector3 = fn.call(clampf(p.x, 0.0, 1.0), clampf(q.x, 0.0, 1.0))
			# past the edge: bulge outward a little
			var du: Vector3 = (fn.call(1.0, clampf(q.x, 0, 1)) - fn.call(0.98, clampf(q.x, 0, 1))).normalized() if p.x > 1.0 else ((fn.call(0.0, clampf(q.x, 0, 1)) - fn.call(0.02, clampf(q.x, 0, 1))).normalized() if p.x < 0.0 else Vector3.ZERO)
			var dv: Vector3 = (fn.call(clampf(p.x, 0, 1), 1.0) - fn.call(clampf(p.x, 0, 1), 0.98)).normalized() if q.x > 1.0 else ((fn.call(clampf(p.x, 0, 1), 0.0) - fn.call(clampf(p.x, 0, 1), 0.02)).normalized() if q.x < 0.0 else Vector3.ZERO)
			var over_u := (p.x - 1.0 if p.x > 1.0 else (-p.x if p.x < 0.0 else 0.0)) * lip / OVER
			var over_v := (q.x - 1.0 if q.x > 1.0 else (-q.x if q.x < 0.0 else 0.0)) * lip / OVER
			var h := thick * minf(p.y, q.y)
			if minf(p.y, q.y) > 0.6:
				h = thick * (1.0 - sqrt(pow(1.0 - p.y, 2.0) + pow(1.0 - q.y, 2.0)))
			if lump.is_valid():
				h *= lump.call(p.x, q.x)
			pts.append(base + up * h + du * over_u + dv * over_v)
	# the top of the cushion must face up, whichever way round the sheet was laid
	var mid := (av.size() / 2) * w + w / 2
	var face := (pts[mid + 1] - pts[mid - 1]).cross(pts[mid + w] - pts[mid - w])
	grid(w - 1, av.size() - 1, pts, face.dot(up) < 0.0)


const OVER := 0.04

# Stops along one side of a cushion: (where, how high), starting under the lip.
func _axis(k: int) -> Array[Vector2]:
	var a: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(-0.028, 0.08), Vector2(-OVER, 0.3), Vector2(-0.034, 0.55), Vector2(-0.012, 0.8), Vector2(0.03, 0.94)]
	for i in range(1, k):
		var t := lerpf(0.03, 0.97, float(i) / k)
		a.append(Vector2(t, 1.0))
	a.append_array([Vector2(0.97, 0.94), Vector2(1.012, 0.8), Vector2(1.034, 0.55), Vector2(1.0 + OVER, 0.3), Vector2(1.028, 0.08), Vector2(1.0, 0.0)] as Array[Vector2])
	return a


func mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u1
	a[Mesh.ARRAY_TEX_UV2] = u2
	a[Mesh.ARRAY_INDEX] = idx
	var flags := 0
	if jointed:
		a[Mesh.ARRAY_CUSTOM0] = joint
		flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	return m
