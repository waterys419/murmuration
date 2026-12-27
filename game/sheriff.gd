extends "res://horse.gd"
## The sheriff of Dry Feather, made the same way as the horse: soft shapes over bones with a skin
## laid on. Each thing he wears is a skin of its own. Facing -Z, feet at y = 0, in metres.
## tools_horse.gd runs this and keeps the result in sheriff.res; sheriff_rig.gd moves the bones.

enum { PELVIS, TRUNK, FACE, ARM_L, FORE_L, HAND_L, ARM_R, FORE_R, HAND_R, THIGH_L, SHIN_L, FOOT_L, THIGH_R, SHIN_R, FOOT_R }
const MAN_BONES := 15
const SHOULDER := Vector3(0.187, 1.435, 0.012)  # his right side; the left is the same, turned over
const ELBOW := Vector3(0.236, 1.165, 0.022)
const WRIST := Vector3(0.246, 0.925, -0.03)
const HIP := Vector3(0.096, 0.945, 0.0)
const KNEE := Vector3(0.104, 0.505, -0.018)
const ANKLE := Vector3(0.108, 0.095, 0.018)
const TOE := Vector3(0.122, 0.03, -0.135)
const WAIST := Vector3(0, 1.06, 0)
const NAPE := Vector3(0, 1.525, 0.008)
const TAN := Color(0.79, 0.56, 0.43)
const SHIRT := Color(0.80, 0.73, 0.60)
const TROUSERS := Color(0.36, 0.30, 0.25)
const VEST := Color(0.20, 0.23, 0.25)
const BOOT := Color(0.24, 0.145, 0.09)
const RAG := Color(0.62, 0.14, 0.11)
const FELT := Color(0.66, 0.55, 0.40)
const GREY := Color(0.62, 0.58, 0.53)


static func man_joint(b: int) -> Vector3:
	match b:
		PELVIS: return Vector3(0, 0.98, 0)
		TRUNK: return WAIST
		FACE: return NAPE
	var side := -1.0 if b in [ARM_L, FORE_L, HAND_L, THIGH_L, SHIN_L, FOOT_L] else 1.0
	var p: Vector3 = {0: SHOULDER, 1: ELBOW, 2: WRIST}[(b - ARM_L) % 3] if b < THIGH_L else {0: HIP, 1: KNEE, 2: ANKLE}[(b - THIGH_L) % 3]
	return Vector3(p.x * side, p.y, p.z)


func _s(bone: int, a: Vector3, b: Vector3, ra: float, rb: float, c: Color, flat := 1.0, c2 := Color(-1, 0, 0)) -> void:
	_shape(bone, a, b, ra, rb, flat, c, c2 if c2.r >= 0.0 else c)


func _side(v: Vector3, s: float) -> Vector3:
	return Vector3(v.x * s, v.y, v.z)


func build() -> ArrayMesh:
	box_lo = Vector3(-0.42, -0.02, -0.30)
	box_hi = Vector3(0.42, 1.95, 0.24)
	STEP = 0.0145
	SOFT = 48.0
	LOOSE = 30.0
	var mesh := ArrayMesh.new()
	# trousers
	for s in [-1.0, 1.0]:
		var o: int = THIGH_L if s < 0.0 else THIGH_R
		_s(PELVIS, Vector3(s * 0.055, 1.02, 0.0), Vector3(s * 0.06, 0.93, 0.012), 0.105, 0.108, TROUSERS, 1.05)
		_s(o, _side(HIP, s), _side(KNEE, s), 0.094, 0.066, TROUSERS)
		_s(o + 1, _side(KNEE, s), _side(KNEE.lerp(ANKLE, 0.62), s), 0.066, 0.063, TROUSERS, 1.0, TROUSERS.darkened(0.12))
	_skin_of(mesh, 1)
	# boots
	for s in [-1.0, 1.0]:
		var o: int = THIGH_L if s < 0.0 else THIGH_R
		_s(o + 1, _side(KNEE.lerp(ANKLE, 0.40), s), _side(ANKLE + Vector3(0, 0.03, 0.002), s), 0.060, 0.050, BOOT)
		_s(o + 2, _side(ANKLE + Vector3(0, 0.02, 0.0), s), _side(ANKLE + Vector3(0, -0.035, 0.012), s), 0.050, 0.047, BOOT)
		_s(o + 2, _side(ANKLE + Vector3(0, -0.02, -0.01), s), _side(TOE + Vector3(0, 0.014, 0.0), s), 0.050, 0.033, BOOT, 0.98)
	_skin_of(mesh, 9)
	# shirt
	_s(TRUNK, Vector3(0, 1.06, 0.004), Vector3(0, 1.24, 0.002), 0.112, 0.126, SHIRT, 1.32)
	_s(TRUNK, Vector3(0, 1.24, 0.004), Vector3(0, 1.36, 0.008), 0.126, 0.120, SHIRT, 1.42)
	for s in [-1.0, 1.0]:
		_s(TRUNK, Vector3(s * 0.05, 1.46, 0.015), Vector3(s * 0.15, 1.435, 0.012), 0.052, 0.062, SHIRT)
	_skin_of(mesh, 1)
	# sleeves by themselves, so that a raised arm pulls nothing with it
	for s in [-1.0, 1.0]:
		var o: int = ARM_L if s < 0.0 else ARM_R
		_s(o, _side(SHOULDER, s), _side(ELBOW, s), 0.066, 0.050, SHIRT)
		_s(o + 1, _side(ELBOW, s), _side(WRIST + Vector3(0, 0.02, 0.0), s), 0.051, 0.039, SHIRT)
	_skin_of(mesh, 1)
	# vest: the same body a little bigger, open down the front (the shader cuts it)
	_s(TRUNK, Vector3(0, 1.04, 0.004), Vector3(0, 1.24, 0.004), 0.125, 0.139, VEST, 1.32)
	_s(TRUNK, Vector3(0, 1.24, 0.004), Vector3(0, 1.37, 0.010), 0.139, 0.130, VEST, 1.42)
	for s in [-1.0, 1.0]:
		_s(TRUNK, Vector3(s * 0.075, 1.475, 0.015), Vector3(s * 0.12, 1.455, 0.012), 0.050, 0.052, VEST)
	_skin_of(mesh, 2)
	# neckerchief
	for k in 9:
		var a := TAU * k / 9.0
		var b := TAU * (k + 1) / 9.0
		_s(TRUNK, Vector3(sin(a) * 0.066, 1.50 + 0.012 * cos(a), 0.012 + cos(a) * 0.062), Vector3(sin(b) * 0.066, 1.50 + 0.012 * cos(b), 0.012 + cos(b) * 0.062), 0.026, 0.026, RAG)
	_s(TRUNK, Vector3(0, 1.48, -0.075), Vector3(0, 1.40, -0.135), 0.036, 0.014, RAG, 1.7)
	_skin_of(mesh, 1)
	# head, neck and hands
	STEP = 0.0098
	SOFT = 85.0
	box_lo = Vector3(-0.34, 1.44, -0.16)
	box_hi = Vector3(0.34, 1.86, 0.16)
	_s(FACE, Vector3(0, 1.47, 0.012), Vector3(0, 1.58, 0.006), 0.056, 0.054, TAN)
	_s(FACE, Vector3(0, 1.725, 0.018), Vector3(0, 1.69, -0.008), 0.092, 0.088, TAN, 0.86)
	_s(FACE, Vector3(0, 1.655, -0.022), Vector3(0, 1.605, -0.036), 0.068, 0.052, TAN, 0.98)  # cheeks to jaw
	_s(FACE, Vector3(0, 1.585, -0.058), Vector3(0, 1.582, -0.054), 0.028, 0.028, TAN, 1.25)  # chin
	for s in [-1.0, 1.0]:
		_s(FACE, Vector3(s * 0.038, 1.655, -0.066), Vector3(s * 0.045, 1.65, -0.056), 0.026, 0.024, TAN.lerp(Color(0.80, 0.44, 0.35), 0.35))  # a warm cheek
		_s(FACE, Vector3(s * 0.030, 1.728, -0.082), Vector3(s * 0.048, 1.726, -0.072), 0.013, 0.012, TAN)  # brow
		_s(FACE, Vector3(s * 0.080, 1.695, 0.012), Vector3(s * 0.088, 1.665, 0.008), 0.017, 0.011, TAN.lerp(Color(0.8, 0.42, 0.33), 0.25), 0.7)  # ear
	_s(FACE, Vector3(0, 1.712, -0.088), Vector3(0, 1.668, -0.112), 0.011, 0.0185, TAN.lerp(Color(0.8, 0.42, 0.33), 0.22))  # nose
	_skin_of(mesh, 0)
	box_lo = Vector3(-0.36, 0.74, -0.16)
	box_hi = Vector3(0.36, 0.98, 0.10)
	for s in [-1.0, 1.0]:
		var o: int = HAND_L if s < 0.0 else HAND_R
		var w := _side(WRIST, s)
		_s(o, w + Vector3(0, 0.02, 0), w + Vector3(0, -0.025, -0.003), 0.027, 0.027, TAN)
		_s(o, w + Vector3(0, -0.045, -0.018), w + Vector3(0, -0.085, -0.012), 0.027, 0.027, TAN, 0.62)
		_s(o, w + Vector3(0, -0.045, 0.010), w + Vector3(0, -0.085, 0.008), 0.024, 0.024, TAN, 0.62)
		for k in 4:  # fingers, a little curled
			var z := -0.034 + k * 0.0185
			var q := w + Vector3(0, -0.100, z)
			_s(o, q, q + Vector3(-s * 0.012, -0.030, 0), 0.0098, 0.0094, TAN)
			_s(o, q + Vector3(-s * 0.012, -0.030, 0), q + Vector3(-s * 0.034, -0.046, 0), 0.0092, 0.0082, TAN)
		_s(o, w + Vector3(-s * 0.006, -0.045, -0.040), w + Vector3(-s * 0.018, -0.088, -0.056), 0.0125, 0.0095, TAN)
	_skin_of(mesh, 0)
	_things(mesh)
	return mesh


func _skin_of(mesh: ArrayMesh, kind: int) -> void:
	_field()
	_net(mesh, kind)
	if kind == 0 and shapes[0][7] == FACE:
		_head = shapes
	shapes = []


var _head := []


func _dusty(points: PackedVector3Array, colours: PackedColorArray) -> PackedColorArray:
	var out := colours.duplicate()
	for i in points.size():
		out[i].a = 1.0 - smoothstep(0.02, 0.55, points[i].y)
	return out


# ---------------------------------------------------------------- hat, moustache, belt, star and gun

func _things(mesh: ArrayMesh) -> void:
	shapes = _head
	var h := Toy.new()
	_hat(h)
	for s in [-1.0, 1.0]:
		_look(h, s)
	_moustache(h)
	# short grey hair under the hat, and sideburns
	h.paint(GREY.darkened(0.12), 10)
	for k in 90:
		var a := lerpf(-2.25, 2.25, k / 89.0)
		var d := Vector3(sin(a), 0, cos(a))
		var p := Vector3(d.x * 0.082, 1.745, 0.016 + d.z * 0.096)
		h.tube([p, p + d * 0.010 + Vector3(0, -0.035, 0), p + d * (0.004 if absf(a) < 1.6 else -0.001) + Vector3(0, -0.075 - 0.012 * (k % 3), 0)], [0.007, 0.0085, 0.003], 5, false)
	_hang(h, func(_q: Vector3) -> Dictionary: return {FACE: 1.0})
	var t := Toy.new()
	# the star on his vest, on his left
	t.paint(Color(0.86, 0.76, 0.50), 6)
	var c := Vector3(-0.088, 1.335, -0.128)
	var out := Vector3(-0.42, 0.10, -1.0).normalized()
	var x := Vector3.UP.cross(out).normalized()
	var y := out.cross(x)
	var mid: int = t.point(c + out * 0.009, out)
	for k in 13:
		var r := 0.031 if k % 2 == 0 else 0.0145
		var a := TAU * k / 12.0 + PI * 0.5
		t.point(c + x * cos(a) * r + y * sin(a) * r + out * 0.003, (out + (x * cos(a) + y * sin(a)) * 0.4).normalized())
		if k > 0:
			t.tri(mid, mid + k, mid + k + 1)
			t.tri(mid, mid + k + 1, mid + k)
	for k in 6:
		var a := TAU * k / 6.0 + PI * 0.5
		t.ball(c + (x * cos(a) + y * sin(a)) * 0.032 + out * 0.004, Vector3.ONE * 0.0042, 6, 4)
	# buttons down the shirt, a watch chain across the vest
	t.paint(Color(0.35, 0.25, 0.18), 9)
	for k in 5:
		var by := 1.15 + k * 0.058
		t.ball(Vector3(0, by, -0.120 - 0.012 * sin((by - 1.06) * 7.0)), Vector3(0.0065, 0.0065, 0.004), 7, 4)
	t.paint(Color(0.82, 0.66, 0.32), 6)
	var chain := []
	for k in 9:
		var u := k / 8.0
		chain.append(Vector3(lerpf(0.062, 0.135, u), 1.17 - 0.022 * sin(u * PI), -0.142 + 0.040 * u * u))
	t.tube(chain, _same(9, 0.0028), 5, false)
	_hang(t, func(_q: Vector3) -> Dictionary: return {TRUNK: 1.0})
	# gun belt, low on the right, with its holster tied down
	var b := Toy.new()
	b.paint(Color(0.30, 0.17, 0.09), 9)
	var belt := []
	for k in 33:
		var a := TAU * k / 32.0
		belt.append(Vector3(sin(a) * 0.172, 0.985 - 0.030 * sin(a), 0.006 + cos(a) * 0.122))
	b.tube(belt, _same(33, 0.024), 8, false, 0.30, Vector3.UP)
	b.paint(Color(0.80, 0.64, 0.32), 6)
	b.box(Vector3(0, 0.985, -0.128), Vector3(0.056, 0.044, 0.012), 0.004)
	for k in 14:
		var a := lerpf(0.5, 2.7, k / 13.0) - PI * 0.5 + PI
		b.tube([Vector3(sin(a) * 0.179, 0.968 - 0.030 * sin(a), 0.006 + cos(a) * 0.130), Vector3(sin(a) * 0.179, 1.0 - 0.030 * sin(a), 0.006 + cos(a) * 0.130)], [0.0052, 0.0052], 5)
	_hang(b, func(_q: Vector3) -> Dictionary: return {PELVIS: 1.0})
	var hol := Toy.new()
	hol.paint(Color(0.27, 0.15, 0.08), 9)
	hol.tube([Vector3(0.196, 0.965, 0.0), Vector3(0.204, 0.88, 0.0), Vector3(0.200, 0.775, 0.004)], [0.050, 0.044, 0.027], 12, true, 0.42, Vector3.BACK)
	hol.tube([Vector3(0.18, 0.80, 0.075), Vector3(0.196, 0.80, 0.0), Vector3(0.18, 0.80, -0.095)], [0.004, 0.004, 0.004], 5, false)
	_hang(hol, func(q: Vector3) -> Dictionary: return {THIGH_R: 0.75, PELVIS: 0.25 + maxf(q.y - 0.9, 0.0) * 4.0})
	for s in [-1.0, 1.0]:
		var f := Toy.new()
		var a := _side(ANKLE, s)
		f.paint(Color(0.10, 0.07, 0.05), 9)
		f.box(Vector3(a.x, 0.020, 0.044), Vector3(0.066, 0.040, 0.062), 0.008)  # heel
		f.box(Vector3(a.x + s * 0.008, 0.012, -0.088), Vector3(0.080, 0.014, 0.155), 0.007)
		f.paint(Color(0.62, 0.58, 0.50), 6)
		f.tube([a + Vector3(0.048, -0.022, -0.01), a + Vector3(0.045, -0.024, 0.040), a + Vector3(0, -0.026, 0.066), a + Vector3(-0.045, -0.024, 0.040), a + Vector3(-0.048, -0.022, -0.01)], _same(5, 0.0042), 5)
		f.tube([a + Vector3(0, -0.026, 0.066), a + Vector3(0, -0.030, 0.090)], [0.0045, 0.0045], 5)
		for k in 8:
			var d := Vector3(0, sin(TAU * k / 8.0), cos(TAU * k / 8.0))
			f.tube([a + Vector3(0, -0.030, 0.094), a + Vector3(0, -0.030, 0.094) + d * 0.017], [0.003, 0.001], 4, false)
		var bone: int = FOOT_L if s < 0.0 else FOOT_R
		_hang(f, func(_q: Vector3) -> Dictionary: return {bone: 1.0})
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
	print("sheriff's things: points ", pv.size())


func _hat(t: RefCounted) -> void:
	t.paint(FELT, 13)
	var base := 1.752
	# the crown, pinched in front and creased along the top
	var crown := func(u: float, w: float) -> Vector3:
		var a := u * TAU
		var d := Vector3(sin(a), 0, cos(a))
		var r := lerpf(1.0, 0.86, w)
		var y := base + 0.135 * w
		return Vector3(d.x * 0.094 * r * (1.0 - 0.22 * w * maxf(-d.z, 0.0)), y - 0.010 * w * absf(d.x), 0.012 + d.z * 0.112 * r)
	t.sheet(36, 8, crown, true)
	t.sheet(36, 6, func(u: float, w: float) -> Vector3:
		var e: Vector3 = crown.call(u, 1.0)
		var m := Vector3(0, base + 0.135, 0.012)
		var p := e.lerp(m, w)
		p.y += 0.018 * sin(w * PI * 0.5) - 0.040 * exp(-pow(p.x / 0.026, 2.0)) * smoothstep(0.0, 0.5, w)
		return p, true)
	# the brim, rolled up at the sides and dipped in front
	var brim := func(u: float, w: float) -> Vector3:
		var a := u * TAU
		var d := Vector3(sin(a), 0, cos(a))
		var r := lerpf(0.0, 0.092, w)
		var curl := pow(absf(d.x), 2.0) * 0.052 * w * w - 0.016 * w * d.z * d.z
		return Vector3(d.x * (0.095 + r * (1.0 - 0.16 * w * absf(d.x))), base + 0.002 + curl, 0.012 + d.z * (0.113 + r))
	t.sheet(44, 6, brim, true)
	t.sheet(44, 6, func(u: float, w: float) -> Vector3: return (brim.call(u, w) as Vector3) - Vector3(0, 0.006, 0))
	var edge := []
	for k in 45:
		edge.append((brim.call(k / 44.0, 1.0) as Vector3) - Vector3(0, 0.003, 0))
	t.tube(edge, _same(45, 0.0045), 6, false)
	t.paint(Color(0.30, 0.17, 0.10), 9)
	var band := []
	for k in 37:
		band.append((crown.call(k / 36.0, 0.10) as Vector3) * Vector3(1.02, 1, 1.0))
	t.tube(band, _same(37, 0.011), 6, false, 0.35, Vector3.UP)


# A kind eye: white, brown, a light in it, and lids. Drawn by sheriff.gdshader from UV2.
func _look(t: RefCounted, s: float) -> void:
	var on := _skin(Vector3(s * 0.034, 1.700, -0.03), Vector3(0, 0, -1))
	var out := Vector3(s * 0.20, 0.0, -1.0).normalized()
	var c := on - out * 0.0085
	var along := Vector3.UP.cross(out).normalized() * -s  # toward the outer corner
	along = along if along.x * s > 0.0 else -along
	var up := Vector3.UP
	t.paint(TAN, 12)
	var first: int = t.v.size()
	for j in 11:
		var ph := PI * 0.5 * j / 10.0
		for k in 25:
			var th := TAU * k / 24.0
			var a := sin(ph) * cos(th)
			var b := sin(ph) * sin(th)
			t.point(c + along * a * 0.0205 + up * b * 0.0165 + out * cos(ph) * 0.0145, along * a / 0.0205 + up * b / 0.0165 + out * cos(ph) / 0.0145, Vector2(a, b))
	for j in 10:
		for k in 24:
			var q := first + j * 25 + k
			t.tri(q, q + 1, q + 25)
			t.tri(q + 1, q + 26, q + 25)
			t.tri(q, q + 25, q + 1)
			t.tri(q + 1, q + 25, q + 26)
	# a bushy brow, raised a little on the outside so he looks friendly
	t.paint(GREY.darkened(0.2), 10)
	for k in 16:
		var u := k / 15.0
		var p := _skin(Vector3(s * lerpf(0.014, 0.058, u), 1.732 + 0.006 * sin(u * PI) - 0.004 * u, -0.02), Vector3(s * 0.25 * u, 0, -1))
		t.tube([p, p + Vector3(s * 0.006, 0.004, -0.005), p + Vector3(s * 0.015, 0.001, -0.002)], [0.0042, 0.0048, 0.0015], 5, false)


func _moustache(t: RefCounted) -> void:
	t.paint(GREY, 10)
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for s in [-1.0, 1.0]:
		for k in 46:
			var u := (k + r.randf()) / 46.0
			var row := r.randf()
			var p := _skin(Vector3(s * lerpf(0.003, 0.040, u), 1.645 - 0.004 * u - row * 0.008, -0.03), Vector3(s * 0.3 * u, 0, -1))
			var d := Vector3(s * lerpf(0.4, 0.95, u), lerpf(-1.0, -0.62, u), -0.12).normalized()
			t.tube([p - Vector3(0, 0, -0.002), p + d * 0.012 + Vector3(0, 0, -0.007), p + d * 0.027 + Vector3(0, 0.002 * u, -0.002 + 0.006 * u)], [0.0040, 0.0050, 0.0014], 5, false)
	# a small smile under it
	t.paint(Color(0.50, 0.24, 0.20), 9)
	var lip := []
	for k in 9:
		var u := k / 8.0 * 2.0 - 1.0
		lip.append(_skin(Vector3(u * 0.021, 1.614 + 0.006 * u * u, -0.03), Vector3(0.2 * u, 0, -1)) + Vector3(0, 0, 0.001))
	t.tube(lip, [0.001, 0.0028, 0.004, 0.0046, 0.0048, 0.0046, 0.004, 0.0028, 0.001], 6, false)


# His six-shooter, barrel along -Z, held at its middle.
static func gun() -> ArrayMesh:
	var t := Toy.new()
	t.paint(Color(0.20, 0.20, 0.22), 6)
	t.tube([Vector3(0, 0.040, -0.035), Vector3(0, 0.040, -0.185)], [0.0085, 0.0075], 10)
	t.tube([Vector3(0, 0.028, -0.045), Vector3(0, 0.028, -0.150)], [0.0045, 0.0045], 6)
	t.box(Vector3(0, 0.050, -0.180), Vector3(0.003, 0.009, 0.010), 0.001)
	t.tube([Vector3(0, 0.032, 0.010), Vector3(0, 0.032, -0.038)], [0.0185, 0.0185], 12)
	t.box(Vector3(0, 0.030, 0.012), Vector3(0.018, 0.046, 0.030), 0.004)
	t.tube([Vector3(0, 0.055, 0.028), Vector3(0, 0.068, 0.040)], [0.0045, 0.0038], 6)
	t.tube([Vector3(0, 0.010, -0.012), Vector3(0, -0.012, -0.016), Vector3(0, -0.016, 0.006), Vector3(0, 0.004, 0.018)], [0.003, 0.003, 0.003, 0.003], 5)
	t.paint(Color(0.38, 0.22, 0.12), 9)
	t.tube([Vector3(0, 0.024, 0.026), Vector3(0, -0.012, 0.040), Vector3(0, -0.054, 0.056)], [0.0145, 0.0150, 0.0190], 10, true, 0.72, Vector3.BACK)
	return t.mesh()
