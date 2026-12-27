extends RefCounted
## The Horse With No Name, drawn once as one smooth skin over soft bones. Each bone is a tapered
## shape, the shapes melt into each other, and a net is laid over the result. How much each shape
## makes a point is also how much its bone moves that point. Standing square, facing -Z, feet at
## y = 0, in metres. tools_horse.gd runs this and keeps the result in horse.res; the game only
## loads that, and horse_rig.gd moves the bones.

const Toy := preload("res://toy.gd")
const STEP := 0.0185
const SOFT := 31.0  # higher = the shapes melt less

const COAT := Color(0.38, 0.205, 0.12)
const BLACK := Color(0.045, 0.032, 0.028)
const STAR := Color(0.85, 0.78, 0.7)

enum { HIPS, CHEST, NECK, CREST, HEAD, TAIL_A, TAIL_B, TAIL_C, TAIL_D, LEGS }
const EAR_L := LEGS + 16
const EAR_R := LEGS + 17
const BONES := LEGS + 18
# the four legs: left hind, left fore, right hind, right fore. Each has four bones, top to toe.
enum { LH, LF, RH, RF }
const FORE := [Vector2(0.46, 1.22), Vector2(0.30, 0.98), Vector2(0.335, 0.55), Vector2(0.33, 0.18), Vector2(0.395, 0.03)]
const HIND := [Vector2(-0.62, 1.22), Vector2(-0.46, 0.90), Vector2(-0.80, 0.56), Vector2(-0.76, 0.18), Vector2(-0.69, 0.03)]
const FORE_X := 0.15
const HIND_X := 0.15
const SPINE := Vector2(-0.16, 1.30)
const NECK_AT := Vector2(0.42, 1.38)
const CREST_AT := Vector2(0.72, 1.66)
const POLL := Vector2(1.02, 1.93)
const TAIL := [Vector2(-0.90, 1.41), Vector2(-1.01, 1.33), Vector2(-1.07, 1.10), Vector2(-1.09, 0.84), Vector2(-1.08, 0.56)]

var shapes := []  # [a, b, radius a, radius b, squash, colour a, colour b, bone]
var _f := PackedFloat32Array()
var _c := PackedVector3Array()
var _n := Vector3i.ZERO
var _lo := Vector3.ZERO

# the parts that are not skin: arrays filled bone by bone
var pv := PackedVector3Array()
var pn := PackedVector3Array()
var pc := PackedColorArray()
var p1 := PackedVector2Array()
var p2 := PackedVector2Array()
var pi_ := PackedInt32Array()
var pb := PackedInt32Array()
var pw := PackedFloat32Array()


static func at(p: Vector2, x := 0.0) -> Vector3:
	return Vector3(x, p.y, -p.x)


static func leg_x(leg: int) -> float:
	return (-1.0 if leg < 2 else 1.0) * (FORE_X if leg % 2 == 1 else HIND_X)


# Where each bone turns, as it stands. Leg bones also have a direction; see horse_rig.gd.
static func joint(bone: int) -> Vector3:
	if bone >= EAR_L:
		return at(Vector2(1.0, 1.99), -0.055 if bone == EAR_L else 0.055)
	if bone >= LEGS:
		var leg := (bone - LEGS) / 4
		var line: Array = FORE if leg % 2 == 1 else HIND
		return at(line[(bone - LEGS) % 4], leg_x(leg))
	match bone:
		HIPS, CHEST: return at(SPINE)
		NECK: return at(NECK_AT)
		CREST: return at(CREST_AT)
		HEAD: return at(POLL)
	return at(TAIL[bone - TAIL_A])


func _p(f: float, y: float, x := 0.0) -> Vector3:
	return Vector3(x, y, -f)


func _shape(bone: int, a: Vector3, b: Vector3, ra: float, rb: float, flat := 1.0, ca := COAT, cb := COAT) -> void:
	shapes.append([a, b, ra, rb, flat, ca, cb, bone])


func build() -> ArrayMesh:
	# trunk: the haunches and loins, then the barrel, the chest and the withers
	_shape(HIPS, _p(-0.64, 1.30), _p(-0.30, 1.285), 0.268, 0.262, 0.95)
	_shape(HIPS, _p(-0.74, 1.40), _p(-0.40, 1.44), 0.13, 0.115)
	_shape(HIPS, _p(-0.80, 1.35), _p(-0.88, 1.35), 0.15, 0.085)
	_shape(CHEST, _p(-0.22, 1.245), _p(0.28, 1.225), 0.292, 0.302, 0.86)
	_shape(CHEST, _p(0.28, 1.21), _p(0.47, 1.235), 0.272, 0.21, 0.92)
	_shape(CHEST, _p(0.33, 1.52), _p(0.05, 1.485), 0.082, 0.07)
	for s in [-1.0, 1.0]:
		_shape(CHEST, _p(0.24, 1.43, s * 0.10), _p(0.45, 1.20, s * 0.155), 0.10, 0.115)  # shoulder blade
		_shape(CHEST, _p(0.52, 1.13, s * 0.075), _p(0.44, 1.05, s * 0.085), 0.10, 0.085)  # breast
		_shape(HIPS, _p(-0.60, 1.33, s * 0.13), _p(-0.74, 1.16, s * 0.145), 0.15, 0.135)  # quarter
	# neck, deep at the shoulder and fine at the throat
	_shape(NECK, _p(0.40, 1.36), _p(0.73, 1.655), 0.212, 0.145, 0.66)
	_shape(NECK, _p(0.36, 1.55), _p(0.68, 1.775), 0.055, 0.05, 0.8)
	_shape(CREST, _p(0.72, 1.655), _p(1.0, 1.915), 0.146, 0.102, 0.64)
	_shape(CREST, _p(0.68, 1.775), _p(0.97, 1.99), 0.05, 0.04, 0.8)
	# head: brow, cheek, the long nose, muzzle, chin and jaw
	_shape(HEAD, _p(1.03, 1.935), _p(1.135, 1.835), 0.090, 0.098, 0.84)
	for s in [-1.0, 1.0]:
		_shape(HEAD, _p(1.10, 1.79, s * 0.025), _p(1.16, 1.715, s * 0.022), 0.088, 0.074, 0.62)
		_shape(HEAD, _p(1.14, 1.875, s * 0.058), _p(1.155, 1.86, s * 0.060), 0.034, 0.032)
		_shape(HEAD, _p(1.455, 1.475, s * 0.026), _p(1.475, 1.45, s * 0.024), 0.040, 0.034, 0.9, BLACK, BLACK)
	_shape(HEAD, _p(1.15, 1.835), _p(1.42, 1.515), 0.077, 0.051, 0.78, COAT, COAT.lerp(BLACK, 0.55))
	_shape(HEAD, _p(1.42, 1.50), _p(1.462, 1.445), 0.054, 0.047, 0.92, BLACK, BLACK)
	_shape(HEAD, _p(1.20, 1.65), _p(1.385, 1.435), 0.043, 0.030, 0.8, COAT.lerp(BLACK, 0.3), BLACK)
	for bone in [EAR_L, EAR_R]:
		var s := -1.0 if bone == EAR_L else 1.0
		_shape(bone, _p(0.998, 1.985, s * 0.055), _p(1.0, 2.05, s * 0.068), 0.026, 0.03, 0.8)
		_shape(bone, _p(1.0, 2.05, s * 0.068), _p(1.035, 2.15, s * 0.062), 0.030, 0.007, 0.8, COAT, COAT.lerp(BLACK, 0.8))
	# the root of the tail
	_shape(TAIL_A, _p(-0.88, 1.40), _p(-0.99, 1.33), 0.052, 0.036, 1.0, COAT, BLACK)
	for leg in 4:
		_leg(leg)
	_field()
	var mesh := ArrayMesh.new()
	_net(mesh)
	_parts(mesh)
	return mesh


func _leg(leg: int) -> void:
	var x := leg_x(leg)
	var b := LEGS + leg * 4
	if leg % 2 == 1:
		var q := []
		for p: Vector2 in FORE:
			q.append(at(p, x))
		_shape(b, q[0] + Vector3(0, 0.02, 0), q[1], 0.13, 0.108)
		_shape(b + 1, q[1] + Vector3(0, 0.02, 0.012), q[1].lerp(q[2], 0.45), 0.094, 0.068)
		_shape(b + 1, q[1].lerp(q[2], 0.4), q[2], 0.068, 0.047, 1.0, COAT, COAT.lerp(BLACK, 0.7))
		_shape(b + 1, q[2] + Vector3(0, 0.022, -0.006), q[2] + Vector3(0, -0.018, -0.008), 0.051, 0.048, 1.0, BLACK, BLACK)
		_shape(b + 2, q[2], q[3], 0.038, 0.031, 0.86, BLACK, BLACK)
		_shape(b + 2, q[2] + Vector3(0, -0.06, 0.028), q[3] + Vector3(0, 0.02, 0.022), 0.019, 0.02, 1.0, BLACK, BLACK)  # tendon
		_foot(b + 3, q[3], q[4])
	else:
		var q := []
		for p: Vector2 in HIND:
			q.append(at(p, x))
		_shape(b, q[0] + Vector3(-0.01 * signf(x), 0.0, 0), q[1] + Vector3(0.01 * signf(x), 0, 0), 0.19, 0.122)
		_shape(b, q[0] + Vector3(0, -0.06, 0.09), q[1] + Vector3(0, -0.07, 0.14), 0.13, 0.095)  # back of the thigh
		_shape(b + 1, q[1] + Vector3(0, 0.0, 0.0), q[1].lerp(q[2], 0.45), 0.112, 0.078)
		_shape(b + 1, q[1].lerp(q[2], 0.4), q[2], 0.078, 0.047, 0.95, COAT, COAT.lerp(BLACK, 0.6))
		_shape(b + 2, q[2] + Vector3(0, 0.055, 0.040), q[2] + Vector3(0, -0.03, 0.012), 0.029, 0.044, 1.0, BLACK, BLACK)  # point of the hock
		_shape(b + 2, q[2], q[3], 0.045, 0.034, 0.86, BLACK, BLACK)
		_foot(b + 3, q[3], q[4])


func _foot(bone: int, a: Vector3, b: Vector3) -> void:
	_shape(bone, a + Vector3(0, 0.006, 0.006), a, 0.045, 0.045, 1.0, BLACK, BLACK)
	_shape(bone, a, a.lerp(b, 0.62), 0.035, 0.041, 1.0, BLACK, BLACK)


func _field() -> void:
	_lo = Vector3(-0.44, 0.0, -1.62)
	var hi := Vector3(0.44, 2.24, 1.16)
	_n = Vector3i(((hi - _lo) / STEP).ceil())
	_f.resize(_n.x * _n.y * _n.z)
	_c.resize(_f.size())
	for b in shapes:
		var a: Vector3 = b[0]
		var e: Vector3 = b[1]
		var ca := Vector3(b[5].r, b[5].g, b[5].b)
		var cb := Vector3(b[6].r, b[6].g, b[6].b)
		var pad := Vector3.ONE * (maxf(b[2], b[3]) + 0.13)
		var from := Vector3i(((a.min(e) - pad - _lo) / STEP).floor()).clamp(Vector3i.ZERO, _n - Vector3i.ONE)
		var to := Vector3i(((a.max(e) + pad - _lo) / STEP).ceil()).clamp(Vector3i.ZERO, _n - Vector3i.ONE)
		for k in range(from.z, to.z + 1):
			for j in range(from.y, to.y + 1):
				var row := (k * _n.y + j) * _n.x
				for i in range(from.x, to.x + 1):
					var dh := _reach(b, _lo + Vector3(i, j, k) * STEP)
					if dh.x > 0.13:
						continue
					var w := exp(-SOFT * dh.x)
					_f[row + i] += w
					_c[row + i] += ca.lerp(cb, dh.y) * w


# How far outside one shape a point is, and how far along it.
func _reach(b: Array, p: Vector3) -> Vector2:
	var a: Vector3 = b[0]
	var ab: Vector3 = b[1] - a
	var h := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-8), 0.0, 1.0)
	var q := p - a - ab * h
	q.x /= float(b[4])
	return Vector2(q.length() - lerpf(b[2], b[3], h), h)


# Surface nets: one point in every cell the surface passes through, four round every crossing.
func _net(mesh: ArrayMesh) -> void:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var idx := PackedInt32Array()
	var cell := {}
	var sy := _n.x
	var sz := _n.x * _n.y
	var corner := [0, 1, sy, 1 + sy, sz, 1 + sz, sy + sz, 1 + sy + sz]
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
				var col := Vector3.ZERO
				var tot := 0.0
				for q in 8:
					col += _c[o + corner[q]]
					tot += _f[o + corner[q]]
				cell[o] = v.size()
				v.append(_lo + (Vector3(i, j, k) + sum / hits) * STEP)
				col /= maxf(tot, 1e-6)
				cc.append(Color(col.x, col.y, col.z))
	for o: int in cell:
		var here := _f[o] > 1.0
		for ax in 3:
			var d: int = [1, sy, sz][ax]
			if (_f[o + d] > 1.0) == here:
				continue
			var d1: int = [sy, sz, 1][ax]
			var d2: int = [sz, 1, sy][ax]
			if not (cell.has(o - d1) and cell.has(o - d2) and cell.has(o - d1 - d2)):
				continue
			var q := [cell[o], cell[o - d1], cell[o - d1 - d2], cell[o - d2]]
			if not here:
				q.reverse()
			idx.append_array(PackedInt32Array([q[0], q[2], q[1], q[0], q[3], q[2]]))
	var kinds := PackedVector2Array()
	kinds.resize(v.size())
	var rest := PackedVector2Array()
	for p in v:
		rest.append(Vector2(p.z, p.y))
	# true normals and the pull of each bone, from the shapes themselves
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for p in v:
		var g := Vector3.ZERO
		var pull := {}
		for b in shapes:
			var dh := _reach(b, p)
			if dh.x > 0.16:
				continue
			var w := exp(-SOFT * dh.x)
			var a: Vector3 = b[0]
			var tip: Vector3 = b[1]
			var out := p - (a + (tip - a) * dh.y)
			out.x /= float(b[4]) * float(b[4])
			g += out.normalized() * w
			pull[b[7]] = pull.get(b[7], 0.0) + exp(-19.0 * dh.x)  # softer than the shape, so bends stay round
		nn.append(g.normalized() if g.length_squared() > 1e-12 else Vector3.UP)
		_weigh(pull, bones, weights)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = _dusty(v, cc)
	arr[Mesh.ARRAY_TEX_UV] = kinds
	arr[Mesh.ARRAY_TEX_UV2] = rest
	arr[Mesh.ARRAY_INDEX] = idx
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	print("horse skin: points ", v.size(), " triangles ", idx.size() / 3)


# How dusty each point is, in the colour's alpha: his legs have walked in it all day.
func _dusty(points: PackedVector3Array, colours: PackedColorArray) -> PackedColorArray:
	var out := colours.duplicate()
	for i in points.size():
		out[i].a = 1.0 - smoothstep(0.05, 1.0, points[i].y)
	return out


# The four strongest pulls, adding up to one.
func _weigh(pull: Dictionary, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	var keys := pull.keys()
	keys.sort_custom(func(x, y): return pull[x] > pull[y])
	var tot := 0.0
	for k in mini(4, keys.size()):
		tot += pull[keys[k]]
	for k in 4:
		bones.append(keys[k] if k < keys.size() else 0)
		weights.append(pull[keys[k]] / tot if k < keys.size() else 0.0)


# ---------------------------------------------------------------- hooves, hair and tack

# Take what a toy kit has made and hang it on the bones: who(p) gives {bone: pull}.
func _hang(t: RefCounted, who: Callable) -> void:
	var first := pv.size()
	pv.append_array(t.v)
	pn.append_array(t.n)
	pc.append_array(t.c)
	p1.append_array(t.u1)
	p2.append_array(t.u2)
	for i: int in t.idx:
		pi_.append(first + i)
	for p: Vector3 in t.v:
		_weigh(who.call(p), pb, pw)


func _parts(mesh: ArrayMesh) -> void:
	for leg in 4:
		var t := Toy.new()
		var line: Array = FORE if leg % 2 == 1 else HIND
		_hoof(t, at(line[3], leg_x(leg)), at(line[4], leg_x(leg)))
		var bone := LEGS + leg * 4 + 3
		_hang(t, func(_q: Vector3) -> Dictionary: return {bone: 1.0})
	var head := Toy.new()
	head.paint(Color(0.02, 0.014, 0.012), 6)
	for s in [-1.0, 1.0]:
		head.ball(_p(1.158, 1.862, s * 0.079), Vector3(0.016, 0.019, 0.024), 12, 8)
		head.ball(_p(1.488, 1.47, s * 0.036), Vector3(0.010, 0.020, 0.013), 8, 6)
	head.paint(STAR, 9)
	head.tube([_p(1.196, 1.905), _p(1.215, 1.885), _p(1.245, 1.85)], [0.012, 0.021, 0.006], 10, true, 0.45, Vector3.RIGHT)
	_bridle(head)
	_hang(head, func(_q: Vector3) -> Dictionary: return {HEAD: 1.0})
	_mane()
	_tail()
	_saddle()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_NORMAL] = pn
	arr[Mesh.ARRAY_COLOR] = _dusty(pv, pc)
	arr[Mesh.ARRAY_TEX_UV] = p1
	arr[Mesh.ARRAY_TEX_UV2] = p2
	arr[Mesh.ARRAY_INDEX] = pi_
	arr[Mesh.ARRAY_BONES] = pb
	arr[Mesh.ARRAY_WEIGHTS] = pw
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	print("horse hair and tack: points ", pv.size(), " triangles ", pi_.size() / 3)


func _hoof(t: RefCounted, a: Vector3, b: Vector3) -> void:
	# b is the middle of the hoof, a little above the ground; the wall slopes, the sole is flat
	t.paint(Color(0.15, 0.12, 0.1), 9)
	var rings := 6
	var first: int = t.v.size()
	for j in rings:
		var u := float(j) / (rings - 1)
		var c := Vector3(b.x, lerpf(0.0, 0.082, u), lerpf(b.z, lerpf(b.z, a.z, 0.55), u))
		var r := lerpf(0.069, 0.047, u) * (1.0 if j > 0 else 0.97)
		for k in 19:
			var d := Vector3(sin(TAU * k / 18.0), 0, -cos(TAU * k / 18.0))
			var long := 1.12 if d.z < 0.0 else 0.92
			t.point(c + Vector3(d.x * r, 0, d.z * r * long), (d + Vector3(0, 0.35, 0)).normalized(), Vector2(k / 18.0, u))
	for j in rings - 1:
		for k in 18:
			var q := first + j * 19 + k
			t.tri(q, q + 1, q + 19)
			t.tri(q + 1, q + 20, q + 19)
	var mid: int = t.point(Vector3(b.x, 0, b.z), Vector3.DOWN)
	for k in 19:
		var d := Vector3(sin(TAU * k / 18.0), 0, -cos(TAU * k / 18.0))
		t.point(Vector3(b.x, 0, b.z) + Vector3(d.x * 0.067, 0, d.z * 0.067 * (1.12 if d.z < 0.0 else 0.92)), Vector3.DOWN)
		if k > 0:
			t.tri(mid, mid + k, mid + k + 1)


# One lock of hair as a flat, tapering ribbon with some thickness. UV.y holds how free each point is.
func _lock(t: RefCounted, path: Array, width: float, side: Vector3) -> void:
	var k := path.size()
	var first: int = t.v.size()
	for i in k:
		var u := float(i) / (k - 1)
		var dir: Vector3 = ((path[mini(i + 1, k - 1)] as Vector3) - path[maxi(i - 1, 0)]).normalized()
		var across := (side - dir * side.dot(dir)).normalized()
		var out := dir.cross(across).normalized()
		var w := width * (0.6 + 0.8 * sin(minf(u * 1.5, 1.0) * PI * 0.5)) * (1.0 - pow(u, 3.0) * 0.93)
		t.extra = u
		for q in 5:
			var a := TAU * q / 4.0
			var off := across * cos(a) * w + out * sin(a) * w * 0.35
			t.point((path[i] as Vector3) + off, (across * cos(a) * 0.35 + out * sin(a)).normalized(), Vector2(q * 0.25, u))
	for i in k - 1:
		for q in 4:
			var o := first + i * 5 + q
			t.tri(o, o + 1, o + 5)
			t.tri(o + 1, o + 6, o + 5)


func _mane() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var t := Toy.new()
	var crest := [_p(1.10, 2.0), _p(1.0, 2.03), _p(0.88, 1.965), _p(0.74, 1.85), _p(0.60, 1.755), _p(0.47, 1.655), _p(0.37, 1.61)]
	for k in 230:
		var u := (k + rng.randf()) / 230.0 * (crest.size() - 1.001)
		var i := int(u)
		var root: Vector3 = (crest[i] as Vector3).lerp(crest[i + 1], u - i) + Vector3(rng.randf_range(-0.014, 0.014), -0.022, 0)
		var forelock := u < 0.55
		var side := 1.0 if rng.randf() < 0.86 else -1.0  # it falls mostly to his right
		var long := rng.randf_range(0.17, 0.33) * (0.75 if forelock else 1.0)
		var tone := rng.randf_range(0.7, 2.0)
		t.paint(Color(BLACK.r * tone, BLACK.g * tone, BLACK.b * tone), 10)
		var out := rng.randf_range(0.055, 0.10)
		var back := rng.randf_range(-0.02, 0.09)
		var path := []
		if forelock:
			var x := rng.randf_range(-0.03, 0.03)
			path = [root, root + _p(0.05, 0.02, x * 0.4), root + _p(0.10, -0.05, x), root + _p(0.135, -0.05 - long * 0.5, x * 1.3), root + _p(0.17, -0.05 - long * 0.85, x * 1.2)]
		else:
			path = [root, root + Vector3(side * out * 0.45, 0.028, back * 0.2), root + Vector3(side * out, -0.02, back * 0.5), root + Vector3(side * (out + 0.022), -long * 0.55, back * 0.8), root + Vector3(side * (out + 0.02), -long, back)]
		_lock(t, path, rng.randf_range(0.012, 0.02), Vector3(0, 0.3, 1))
	var stops := [[CHEST, 0.30], [NECK, 0.56], [CREST, 0.86], [HEAD, 1.08]]
	_hang(t, func(q: Vector3) -> Dictionary:
		var pull := {}
		for s in stops:
			pull[s[0]] = exp(-pow((-q.z - float(s[1])) / 0.115, 2.0))
		return pull)


func _tail() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var t := Toy.new()
	for k in 150:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var o := Vector3(cos(a) * r, 0, sin(a) * r)
		var long := lerpf(0.72, 1.12, pow(rng.randf(), 0.8)) * (1.0 - 0.15 * r)
		var tone := rng.randf_range(0.7, 2.0)
		t.paint(Color(BLACK.r * tone, BLACK.g * tone, BLACK.b * tone), 10)
		var path := []
		var start := rng.randf() * 0.55
		for i in 8:
			var u := i / 7.0
			var w := start + u * (4.0 - start) * long
			var j := mini(int(w), 3)
			var mid := at(TAIL[j]).lerp(at(TAIL[j + 1]), w - j) if w <= 4.0 else at(TAIL[4]) + Vector3(0, -(w - 4.0) * 0.27, 0)
			var fat := 0.022 + 0.062 * sin(clampf(w / 4.3, 0.0, 1.0) * PI * 0.72)
			path.append(mid + o * fat)
		_lock(t, path, rng.randf_range(0.013, 0.021), Vector3(1, 0, 0.3))
	_hang(t, func(q: Vector3) -> Dictionary:
		var pull := {}
		for j in 4:
			var m := at(TAIL[j]).lerp(at(TAIL[j + 1]), 0.5)
			pull[TAIL_A + j] = exp(-pow((q.y - m.y) / 0.13, 2.0)) + (1e-5 if j == 3 else 1e-9)
		return pull)


func _over(u: float, w: float, lift: float, f0: float, f1: float, drop: float) -> Vector3:
	# a sheet laid over his back: the barrel is an egg shape there
	var a := lerpf(-drop, drop, u)
	var f := lerpf(f0, f1, w)
	return _p(f, 1.232 + cos(a) * (0.302 + lift) + 0.012 * smoothstep(0.0, 0.3, f), sin(a) * (0.262 + lift))


func _saddle() -> void:
	var t := Toy.new()
	t.paint(Color(0.55, 0.16, 0.1), 11)
	t.sheet(28, 10, func(u: float, w: float) -> Vector3: return _over(u, w, 0.024, -0.36, 0.25, 1.42))
	t.sheet(28, 10, func(u: float, w: float) -> Vector3: return _over(u, w, 0.014, -0.36, 0.25, 1.42), true)
	var hide := Color(0.33, 0.18, 0.09)
	t.paint(hide, 9)
	t.sheet(28, 10, func(u: float, w: float) -> Vector3: return _over(u, w, 0.043 + 0.014 * sin(u * PI), -0.27, 0.17, 1.12 - 0.22 * absf(w * 2.0 - 1.0)))
	# cantle, seat, swell and horn
	t.sheet(18, 5, func(u: float, w: float) -> Vector3:
		var a := lerpf(-1.25, 1.25, u)
		return _p(-0.215 - 0.075 * w - 0.05 * cos(a), 1.545 + cos(a) * (0.03 + 0.115 * w), sin(a) * (0.165 + 0.012 * w)))
	t.sheet(18, 5, func(u: float, w: float) -> Vector3:
		var a := lerpf(-1.25, 1.25, u)
		return _p(-0.235 - 0.085 * w - 0.05 * cos(a), 1.545 + cos(a) * (0.03 + 0.115 * w), sin(a) * (0.165 + 0.012 * w)), true)
	var rim := []
	for k in 13:
		var a := lerpf(-1.25, 1.25, k / 12.0)
		rim.append(_p(-0.305 - 0.05 * cos(a), 1.547 + cos(a) * 0.145, sin(a) * 0.177))
	t.tube(rim, _same(13, 0.016), 8)
	t.ball(_p(-0.06, 1.585), Vector3(0.155, 0.04, 0.19), 18, 8)
	t.tube([_p(0.13, 1.56), _p(0.15, 1.62), _p(0.165, 1.665)], [0.12, 0.10, 0.055], 16, true, 0.5, Vector3.RIGHT)
	t.tube([_p(0.165, 1.66), _p(0.18, 1.73)], [0.021, 0.019], 10)
	t.ball(_p(0.185, 1.745), Vector3(0.036, 0.014, 0.036), 12, 6)
	for s in [-1.0, 1.0]:
		t.tube([_p(-0.03, 1.40, s * 0.295), _p(-0.03, 1.18, s * 0.318), _p(-0.03, 0.93, s * 0.330)], [0.075, 0.066, 0.034], 10, true, 0.12, Vector3(0, 0, 1))
		t.paint(Color(0.26, 0.17, 0.1), 9)
		t.tube([_p(-0.095, 0.93, s * 0.33), _p(-0.085, 0.82, s * 0.33), _p(0.025, 0.82, s * 0.33), _p(0.035, 0.93, s * 0.33)], [0.012, 0.018, 0.018, 0.012], 8)
		t.paint(hide, 9)
	var girth := []
	for k in 33:
		var a := TAU * k / 32.0
		girth.append(_p(0.10, 1.228 + cos(a) * 0.309, sin(a) * 0.268))
	t.tube(girth, _same(33, 0.017), 6, false)
	_hang(t, func(_q: Vector3) -> Dictionary: return {CHEST: 1.0})
	# the reins, slack from the bit to the horn
	var r := Toy.new()
	r.paint(Color(0.2, 0.1, 0.05), 9)
	for s in [-1.0, 1.0]:
		r.tube([_p(1.375, 1.475, s * 0.052), _p(1.18, 1.50, s * 0.10), _p(0.95, 1.55, s * 0.145), _p(0.70, 1.60, s * 0.16), _p(0.42, 1.66, s * 0.115), _p(0.19, 1.71, s * 0.022)], _same(6, 0.0075), 6, false)
	_hang(r, func(q: Vector3) -> Dictionary:
		var f := -q.z
		return {HEAD: smoothstep(0.85, 1.3, f), CREST: exp(-pow((f - 0.95) / 0.16, 2.0)) * 0.8, NECK: exp(-pow((f - 0.62) / 0.18, 2.0)), CHEST: 1.0 - smoothstep(0.2, 0.6, f)})


func _bridle(t: RefCounted) -> void:
	t.paint(Color(0.2, 0.1, 0.05), 9)
	var down := (_p(1.42, 1.50) - _p(1.12, 1.85)).normalized()
	var up := down.cross(Vector3.RIGHT).normalized()
	for ring in [[_p(1.30, 1.617), 0.060, 0.088], [_p(1.115, 1.845), 0.090, 0.121]]:
		var path := []
		for k in 25:
			path.append((ring[0] as Vector3) + Vector3.RIGHT * cos(TAU * k / 24.0) * float(ring[1]) + up * sin(TAU * k / 24.0) * float(ring[2]))
		t.tube(path, _same(25, 0.008), 6, false)
	for s in [-1.0, 1.0]:
		t.tube([_p(1.045, 1.99, s * 0.055), _p(1.085, 1.86, s * 0.091), _p(1.20, 1.69, s * 0.075), _p(1.375, 1.475, s * 0.052)], _same(4, 0.008), 6, false)
		t.paint(Color(0.5, 0.45, 0.38), 6)
		t.ball(_p(1.375, 1.475, s * 0.055), Vector3(0.008, 0.021, 0.021), 10, 6)
		t.paint(Color(0.2, 0.1, 0.05), 9)


func _same(k: int, r: float) -> Array:
	var a := []
	a.resize(k)
	a.fill(r)
	return a
