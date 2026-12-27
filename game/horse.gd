extends RefCounted
## The Horse With No Name, as one smooth skin over tapered bones: each bone is a soft shape, the
## shapes melt into each other, and a net is drawn over the result. How much each bone shapes a
## point is also how much it will move that point. Metres; he faces -Z and stands on y = 0.

const Toy := preload("res://toy.gd")
const STEP := 0.021
const SOFT := 30.0  # higher = the shapes melt less

const COAT := Color(0.38, 0.205, 0.12)
const BLACK := Color(0.045, 0.032, 0.028)
const STAR := Color(0.85, 0.78, 0.7)

var bones := []  # [a, b, radius a, radius b, squash sideways, colour a, colour b]
var tack := Toy.new()  # saddle, bridle, hooves, mane and tail
var body: ArrayMesh

var _f := PackedFloat32Array()
var _c := PackedVector3Array()
var _n := Vector3i.ZERO
var _lo := Vector3.ZERO


func _p(f: float, y: float, x := 0.0) -> Vector3:
	return Vector3(x, y, -f)


func _bone(a: Vector3, b: Vector3, ra: float, rb: float, flat := 1.0, ca := COAT, cb := COAT) -> void:
	bones.append([a, b, ra, rb, flat, ca, cb])


# Where the joints of one leg are: [f, y] from the top down to the hoof.
func _fore(side: float, elbow: Vector2, knee: Vector2, fetlock: Vector2, toe: Vector2) -> void:
	var x := side * 0.155
	_bone(_p(0.40, 1.28, side * 0.14), _p(elbow.x, elbow.y, x), 0.165, 0.112)
	_bone(_p(elbow.x, elbow.y, x), _p(knee.x, knee.y, x), 0.098, 0.052, 1.0, COAT, COAT.lerp(BLACK, 0.6))
	_bone(_p(knee.x, knee.y, x), _p(knee.x, knee.y, x), 0.06, 0.06, 1.0, BLACK, BLACK)
	_bone(_p(knee.x, knee.y, x), _p(fetlock.x, fetlock.y, x), 0.042, 0.036, 1.0, BLACK, BLACK)
	_bone(_p(fetlock.x, fetlock.y, x), _p(fetlock.x, fetlock.y, x), 0.05, 0.05, 1.0, BLACK, BLACK)
	_hoof(x, fetlock, toe)


func _hind(side: float, stifle: Vector2, hock: Vector2, fetlock: Vector2, toe: Vector2) -> void:
	var x := side * 0.15
	_bone(_p(-0.60, 1.24, side * 0.12), _p(stifle.x, stifle.y, side * 0.165), 0.225, 0.15)
	_bone(_p(stifle.x, stifle.y, side * 0.16), _p(hock.x, hock.y, x), 0.132, 0.056, 1.0, COAT, COAT.lerp(BLACK, 0.55))
	_bone(_p(hock.x, hock.y, x), _p(hock.x - 0.03, hock.y + 0.03, x), 0.06, 0.05, 1.0, BLACK, BLACK)
	_bone(_p(hock.x, hock.y, x), _p(fetlock.x, fetlock.y, x), 0.047, 0.039, 1.0, BLACK, BLACK)
	_bone(_p(fetlock.x, fetlock.y, x), _p(fetlock.x, fetlock.y, x), 0.052, 0.052, 1.0, BLACK, BLACK)
	_hoof(x, fetlock, toe)


func _hoof(x: float, fetlock: Vector2, toe: Vector2) -> void:
	var a := _p(fetlock.x, fetlock.y, x)
	var b := _p(toe.x, toe.y, x)
	var d := (b - a).normalized()
	_bone(a, b - d * 0.05, 0.043, 0.044, 1.0, BLACK, BLACK)
	tack.paint(Color(0.14, 0.11, 0.09), 9)
	tack.tube([b - d * 0.055, b - d * 0.03, b + d * 0.035], [0.05, 0.057, 0.07], 14, false)
	# the flat sole
	var out := d.cross(Vector3.RIGHT).normalized()
	var first: int = tack.point(b + d * 0.035, d)
	for k in 15:
		var turn := TAU * k / 14.0
		tack.point(b + d * 0.035 + (Vector3.RIGHT * cos(turn) + out * sin(turn)) * 0.07, d)
		if k > 0:
			tack.tri(first, first + k, first + k + 1)


func build() -> void:
	# trunk
	_bone(_p(-0.62, 1.30), _p(-0.18, 1.27), 0.285, 0.30, 0.93)
	_bone(_p(-0.18, 1.25), _p(0.30, 1.24), 0.315, 0.315, 0.86)
	_bone(_p(0.30, 1.22), _p(0.50, 1.24), 0.29, 0.235, 0.9)
	_bone(_p(-0.80, 1.36), _p(-0.86, 1.34), 0.17, 0.13)
	_bone(_p(0.32, 1.53), _p(0.08, 1.50), 0.09, 0.07)
	# neck, arched and held forward
	_bone(_p(0.42, 1.38), _p(0.72, 1.66), 0.235, 0.165, 0.68)
	_bone(_p(0.72, 1.66), _p(1.00, 1.93), 0.165, 0.115, 0.66)
	# head
	_bone(_p(1.03, 1.93), _p(1.15, 1.80), 0.108, 0.115, 0.82)
	_bone(_p(1.10, 1.78), _p(1.17, 1.70), 0.098, 0.082, 0.66)
	_bone(_p(1.16, 1.82), _p(1.42, 1.50), 0.088, 0.058, 0.78, COAT, COAT.lerp(BLACK, 0.55))
	_bone(_p(1.42, 1.50), _p(1.455, 1.445), 0.062, 0.056, 0.9, BLACK, BLACK)
	_bone(_p(1.22, 1.64), _p(1.40, 1.44), 0.05, 0.036, 0.8, COAT.lerp(BLACK, 0.3), BLACK)
	# a gallop: hind legs driving, one foreleg reaching, one folded
	_fore(-1.0, Vector2(0.50, 0.98), Vector2(0.86, 0.74), Vector2(1.17, 0.50), Vector2(1.27, 0.38))
	_fore(1.0, Vector2(0.44, 0.95), Vector2(0.70, 0.62), Vector2(0.40, 0.42), Vector2(0.27, 0.45))
	_hind(-1.0, Vector2(-0.46, 0.94), Vector2(-0.98, 0.70), Vector2(-1.24, 0.34), Vector2(-1.36, 0.25))
	_hind(1.0, Vector2(-0.38, 0.93), Vector2(-0.76, 0.58), Vector2(-0.90, 0.16), Vector2(-0.86, 0.045))
	_field()
	body = _net()
	_details()


func _field() -> void:
	_lo = Vector3(-0.42, -0.06, -1.62)
	var hi := Vector3(0.42, 2.12, 1.5)
	_n = Vector3i(((hi - _lo) / STEP).ceil())
	_f.resize(_n.x * _n.y * _n.z)
	_c.resize(_f.size())
	for b in bones:
		var a: Vector3 = b[0]
		var e: Vector3 = b[1]
		var ra: float = b[2]
		var rb: float = b[3]
		var flat: float = b[4]
		var ca := Vector3(b[5].r, b[5].g, b[5].b)
		var cb := Vector3(b[6].r, b[6].g, b[6].b)
		var pad := Vector3.ONE * (maxf(ra, rb) + 0.13)
		var from := Vector3i(((a.min(e) - pad - _lo) / STEP).floor()).clamp(Vector3i.ZERO, _n - Vector3i.ONE)
		var to := Vector3i(((a.max(e) + pad - _lo) / STEP).ceil()).clamp(Vector3i.ZERO, _n - Vector3i.ONE)
		var ab := e - a
		var len2 := maxf(ab.length_squared(), 1e-8)
		for k in range(from.z, to.z + 1):
			for j in range(from.y, to.y + 1):
				var row := (k * _n.y + j) * _n.x
				for i in range(from.x, to.x + 1):
					var p := _lo + Vector3(i, j, k) * STEP
					var h := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
					var q := p - a - ab * h
					q.x /= flat
					var d := q.length() - lerpf(ra, rb, h)
					if d > 0.13:
						continue
					var w := exp(-SOFT * d)
					_f[row + i] += w
					_c[row + i] += ca.lerp(cb, h) * w


# Surface nets: one point in every cell the surface passes through, four round every crossing.
func _net() -> ArrayMesh:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var idx := PackedInt32Array()
	var at := {}
	var sx := 1
	var sy := _n.x
	var sz := _n.x * _n.y
	var corner := [0, sx, sy, sx + sy, sz, sx + sz, sy + sz, sx + sy + sz]
	var place := [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(0, 1, 1), Vector3(1, 1, 1)]
	var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
	for k in _n.z - 1:
		for j in _n.y - 1:
			for i in _n.x - 1:
				var o := k * sz + j * sy + i
				var mask := 0
				for q in 8:
					if _f[o + corner[q]] > 1.0:
						mask |= 1 << q
				if mask == 0 or mask == 255:
					continue
				var sum := Vector3.ZERO
				var hits := 0
				for e in edges:
					var ia: int = e[0]
					var ib: int = e[1]
					if ((mask >> ia) & 1) == ((mask >> ib) & 1):
						continue
					var da := -log(maxf(_f[o + corner[ia]], 1e-3))
					var db := -log(maxf(_f[o + corner[ib]], 1e-3))
					sum += (place[ia] as Vector3).lerp(place[ib], clampf(da / (da - db), 0.0, 1.0))
					hits += 1
				var g := Vector3.ZERO
				var col := Vector3.ZERO
				var tot := 0.0
				for q in 8:
					var val := _f[o + corner[q]]
					var s: Vector3 = place[q] * 2.0 - Vector3.ONE
					g -= s * log(maxf(val, 1e-3))
					col += _c[o + corner[q]]
					tot += val
				at[o] = v.size()
				v.append(_lo + (Vector3(i, j, k) + sum / hits) * STEP)
				nn.append(g.normalized() if g.length_squared() > 1e-12 else Vector3.UP)
				col /= maxf(tot, 1e-6)
				cc.append(Color(col.x, col.y, col.z))
	for o: int in at:
		var here := _f[o] > 1.0
		for ax in 3:
			var d: int = [sx, sy, sz][ax]
			if (_f[o + d] > 1.0) == here:
				continue
			var d1: int = [sy, sz, sx][ax]
			var d2: int = [sz, sx, sy][ax]
			if not (at.has(o - d1) and at.has(o - d2) and at.has(o - d1 - d2)):
				continue
			var q := [at[o], at[o - d1], at[o - d1 - d2], at[o - d2]]
			if not here:
				q.reverse()
			idx.append_array(PackedInt32Array([q[0], q[2], q[1], q[0], q[3], q[2]]))
	# smooth the net a little
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = cc
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	print("horse points ", v.size(), " triangles ", idx.size() / 3)
	return m


func _details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var t := tack
	# ears
	t.paint(COAT, 9)
	for s in [-1.0, 1.0]:
		t.tube([_p(1.00, 1.99, s * 0.055), _p(1.00, 2.07, s * 0.072), _p(1.025, 2.13, s * 0.075), _p(1.045, 2.185, s * 0.066)], [0.03, 0.036, 0.026, 0.004], 8, false, 0.55)
	# eyes and nostrils
	t.paint(Color(0.02, 0.014, 0.012), 6)
	for s in [-1.0, 1.0]:
		t.ball(_p(1.165, 1.845, s * 0.083), Vector3(0.016, 0.021, 0.025), 10, 8)
		t.ball(_p(1.468, 1.47, s * 0.038), Vector3(0.012, 0.02, 0.014), 8, 6)
	t.paint(STAR, 9)
	t.ball(_p(1.245, 1.822), Vector3(0.024, 0.04, 0.03), 10, 8)
	# mane, streaming back
	var crest := [_p(1.08, 2.02), _p(0.98, 2.045), _p(0.86, 1.965), _p(0.72, 1.835), _p(0.60, 1.735), _p(0.46, 1.645), _p(0.36, 1.61)]
	for k in 210:
		var u := rng.randf() * (crest.size() - 1.001)
		var i := int(u)
		var root: Vector3 = (crest[i] as Vector3).lerp(crest[i + 1], u - i) + Vector3(rng.randf_range(-0.03, 0.03), -0.03, 0)
		var side := rng.randf_range(-1.0, 1.0)
		var long := rng.randf_range(0.24, 0.46)
		var lift := rng.randf_range(-0.05, 0.13)
		var tone := rng.randf_range(0.7, 1.9)
		t.paint(Color(BLACK.r * tone, BLACK.g * tone, BLACK.b * tone), 10)
		t.tube([root, root + Vector3(side * 0.04, 0.045 + lift * 0.5, long * 0.33), root + Vector3(side * 0.09, lift, long * 0.7), root + Vector3(side * 0.11, lift - 0.07, long)], [0.017, 0.02, 0.013, 0.002], 5, false, 0.5)
	# tail
	for k in 110:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var o := Vector3(cos(a) * r, sin(a) * r, 0)
		var long := lerpf(0.62, 1.25, pow(rng.randf(), 0.8)) * (1.0 - 0.22 * r)
		var root := _p(-0.93, 1.42) + o * 0.035
		var tone := rng.randf_range(0.7, 2.0)
		t.paint(Color(BLACK.r * tone, BLACK.g * tone, BLACK.b * tone), 10)
		t.tube([root, root + Vector3(o.x * 0.05, 0.06 + o.y * 0.03, 0.17), root + Vector3(o.x * 0.11, 0.0 + o.y * 0.09, long * 0.5), root + Vector3(o.x * 0.13, -0.18 + o.y * 0.13, long * 0.82), root + Vector3(o.x * 0.08, -0.33 + o.y * 0.12, long)], [0.018, 0.021, 0.022, 0.015, 0.002], 5, false, 0.6)
	# blanket and saddle
	var over := func(u: float, w: float, lift_: float, f0: float, f1: float, drop: float) -> Vector3:
		var a := lerpf(-drop, drop, u)
		var f := lerpf(f0, f1, w)
		var rx := 0.29 + lift_
		var ry := 0.325 + lift_
		return _p(f, 1.245 + cos(a) * ry + 0.02 * sin(w * PI), sin(a) * rx)
	t.paint(Color(0.55, 0.16, 0.1), 11)
	t.sheet(24, 8, func(u: float, w: float) -> Vector3: return over.call(u, w, 0.018, -0.34, 0.27, 1.45), false, Vector2(1, 1))
	t.sheet(24, 8, func(u: float, w: float) -> Vector3: return over.call(u, w, 0.012, -0.34, 0.27, 1.45), true, Vector2(1, 1))
	var tan_ := Color(0.36, 0.19, 0.09)
	t.paint(tan_, 9)
	t.sheet(24, 8, func(u: float, w: float) -> Vector3: return over.call(u, w, 0.04 + 0.012 * sin(u * PI), -0.24, 0.2, 1.05))
	t.tube([_p(-0.30, 1.655), _p(-0.26, 1.69), _p(-0.22, 1.68)], [0.13, 0.15, 0.10], 14, true, 0.35, Vector3.RIGHT)
	t.ball(_p(-0.03, 1.615), Vector3(0.16, 0.045, 0.22), 16, 8)
	t.tube([_p(0.15, 1.60), _p(0.175, 1.70), _p(0.19, 1.735)], [0.055, 0.032, 0.03], 10)
	t.ball(_p(0.195, 1.75), Vector3(0.042, 0.018, 0.042), 10, 6)
	for s in [-1.0, 1.0]:
		t.tube([_p(-0.0, 1.45, s * 0.32), _p(0.0, 1.2, s * 0.352), _p(0.0, 0.93, s * 0.365)], [0.055, 0.045, 0.03], 8, true, 0.2, Vector3(0, 0, 1))
		t.paint(Color(0.3, 0.2, 0.12), 9)
		t.tube([_p(-0.07, 0.94, s * 0.365), _p(-0.06, 0.83, s * 0.365), _p(0.06, 0.83, s * 0.365), _p(0.07, 0.94, s * 0.365)], [0.014, 0.02, 0.02, 0.014], 6, true)
		t.paint(tan_, 9)
	# girth
	var girth := []
	for k in 25:
		var a := TAU * k / 24.0
		girth.append(_p(0.12, 1.24 + cos(a) * 0.325, sin(a) * 0.288))
	t.tube(girth, _same(25, 0.02), 6, false)
	# bridle
	var loop := func(c: Vector3, along: Vector3, rx: float, ry: float) -> void:
		var up := along.cross(Vector3.RIGHT).normalized()
		var ring := []
		for k in 21:
			ring.append(c + Vector3.RIGHT * cos(TAU * k / 20.0) * rx + up * sin(TAU * k / 20.0) * ry)
		t.tube(ring, _same(21, 0.0085), 5, false)
	var down := (_p(1.42, 1.50) - _p(1.12, 1.85)).normalized()
	t.paint(Color(0.2, 0.1, 0.05), 9)
	loop.call(_p(1.315, 1.60), down, 0.074, 0.105)
	loop.call(_p(1.105, 1.865), down, 0.098, 0.135)
	for s in [-1.0, 1.0]:
		t.tube([_p(1.03, 1.98, s * 0.08), _p(1.12, 1.80, s * 0.1), _p(1.25, 1.64, s * 0.078), _p(1.36, 1.485, s * 0.056)], _same(4, 0.0085), 5, false)
		t.tube([_p(1.36, 1.485, s * 0.056), _p(1.1, 1.52, s * 0.15), _p(0.7, 1.6, s * 0.17), _p(0.35, 1.7, s * 0.09), _p(0.2, 1.72, 0.0)], _same(5, 0.0085), 5, false)


func _same(k: int, r: float) -> Array:
	var a := []
	a.resize(k)
	a.fill(r)
	return a
