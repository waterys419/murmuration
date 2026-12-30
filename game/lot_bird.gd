extends Node3D
## The two birds of Backlot 9, made of fire: the firehawk, sharp and orange, and the Phoenix, long and
## soft and golden. Real birds first: shoulder and wrist, ten or twelve long feathers on each hand, rows of
## smaller ones over their roots, a fan for a tail and a head that looks where it is going. Every feather
## is a strip of its own, and lot_plume.gdshader lets it burn.
##
## The bill points along -Z, the right wing along +X. Half the span is one. Nothing of the shape is
## changed while it flies: beating, folding and looking happen in lot_bird.gdshaderinc.
##
## UV: across the feather from -1 to 1, and along it. UV2: what it is, and a number of its own.
## COLOR: how dark it lies under the others, bars, how close to the wing tip, how long its flame is.
## CUSTOM0: where it is rooted and which way it points. CUSTOM1: which joint moves it, side, how soft
## it is, and how far out it sits.

enum { HAWK, PHOENIX }
enum { BODY, ARM, HAND, TAIL, HEAD, LEG }  # joints
enum { SCALES, QUILL, COVERT, HORN, EYE }  # what a point is made of

var kind := HAWK
var shoulder := Vector3(0.065, 0.035, -0.115)
var wrist := Vector3(0.47, 0.05, -0.205)
var neck := Vector3(0, 0.025, -0.20)
var rump := Vector3(0, 0.005, 0.185)
var mat := ShaderMaterial.new()
var wisp_mat := ShaderMaterial.new()
var points := PackedVector3Array()  # places all over it, for the sparks that become its feathers
var triangles := 0

# how it holds itself; whoever flies it sets these
var beat := 0.0
var amp := 0.0
var fold := 0.0
var spread := 0.5
var tail_pitch := 0.0
var claw := 0.0
var gaze := Vector2.ZERO
var bank := 0.0
var form := 1.0  # 0 not there yet, 1 all of it
var glow := 1.0

var _v := PackedVector3Array()
var _uv := PackedVector2Array()
var _u2 := PackedVector2Array()
var _c := PackedColorArray()
var _a := PackedFloat32Array()
var _b := PackedFloat32Array()
var _i := PackedInt32Array()
var _wisps: Array = []  # [place, root, how]: where flames come off it
var _rng := RandomNumberGenerator.new()


func build(which: int) -> void:
	kind = which
	name = "Phoenix" if kind == PHOENIX else "Firehawk"
	_rng.seed = 70 + kind
	if kind == PHOENIX:
		shoulder = Vector3(0.055, 0.03, -0.09)
		wrist = Vector3(0.43, 0.05, -0.185)
		neck = Vector3(0, 0.03, -0.17)
		rump = Vector3(0, 0.0, 0.18)
	_body()
	_head()
	_legs()
	for side: float in [-1.0, 1.0]:
		_wing(side)
	_tail()
	mat.shader = preload("res://shaders/lot_plume.gdshader")
	wisp_mat.shader = preload("res://shaders/lot_wisp.gdshader")
	wisp_mat.render_priority = 6
	for m in [mat, wisp_mat]:
		m.set_shader_parameter("shoulder", shoulder)
		m.set_shader_parameter("wrist", wrist)
		m.set_shader_parameter("neck", neck)
		m.set_shader_parameter("rump", rump)
		m.set_shader_parameter("phoenix", float(kind))
	var body := MeshInstance3D.new()
	body.mesh = _mesh()
	body.material_override = mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	add_child(body)
	_flames()
	var air := MeshInstance3D.new()
	air.mesh = _mesh()
	air.material_override = wisp_mat
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	air.custom_aabb = body.custom_aabb
	add_child(air)


func _mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _u2
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_CUSTOM0] = _a
	a[Mesh.ARRAY_CUSTOM1] = _b
	a[Mesh.ARRAY_INDEX] = _i
	triangles += _i.size() / 3
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	_v = PackedVector3Array(); _uv = PackedVector2Array(); _u2 = PackedVector2Array(); _c = PackedColorArray()
	_a = PackedFloat32Array(); _b = PackedFloat32Array(); _i = PackedInt32Array()
	return m


func _point(p: Vector3, uv: Vector2, u2: Vector2, c: Color, root: Vector3, turn: float, joint: int, side: float, soft: float, out: float) -> void:
	_v.append(p)
	_uv.append(uv)
	_u2.append(u2)
	_c.append(c)
	_a.append_array([root.x, root.y, root.z, turn])
	_b.append_array([joint, side, soft, out])


# One feather. turn: which way it points, from the wing tip (0) back to the tail (a right angle).
# The last fifth of it is flame. Wings are built on the right side only and mirrored by the joint.
func _feather(root: Vector3, turn: float, long: float, wide: float, joint: int, side: float, what: int, shade: float, bars: float, out: float, soft: float, flame := 0.25, curve := 0.0, rise := 0.0) -> void:
	var dir := Vector3(cos(turn), 0, sin(turn))
	var across := Vector3(-sin(turn), 0, cos(turn))
	if joint == TAIL:
		dir = Vector3.BACK
		across = Vector3.LEFT
	var seed_ := _rng.randf()
	var rows := 9 if what == QUILL else 5
	var first := _v.size()
	for i in rows:
		var v := float(i) / (rows - 1)
		var w := wide * lerpf(0.50, 1.0, smoothstep(0.0, 0.35, v)) * (1.0 - 0.35 * smoothstep(0.62, 1.0, v))
		var mid := root + dir * long * v + across * curve * v * v + Vector3.UP * (rise * v + 0.10 * long * v * (1.0 - v))
		for q in 3:
			var u := q - 1.0
			# the edge that cuts the air is narrower
			var lean := (0.62 if u < 0.0 else 1.12) if what == QUILL and joint != TAIL else 1.0
			var p := mid + across * u * w * lean + Vector3.DOWN * absf(u) * w * 0.16
			_point(p * Vector3(side if joint != TAIL else 1.0, 1, 1), Vector2(u, v), Vector2(what, seed_), Color(shade, bars, out, flame), root, turn, joint, side, soft, out)
		if i > 0:
			for q in 2:
				var a := first + i * 3 + q
				_i.append_array([a - 3, a - 2, a + 1, a - 3, a + 1, a])
	if what == QUILL:
		for q in (2 if joint == HAND else 1):
			_wisps.append([root + dir * long * _rng.randf_range(0.55, 1.0) + across * curve * 0.7, root, turn, joint, side, soft, out])


func _wing(side: float) -> void:
	var big := kind == PHOENIX
	var hands := 12 if big else 10
	for i in hands:
		var t := float(i) / (hands - 1)
		var root := wrist + Vector3(0.12 * (1.0 - t) + 0.01, 0.0010 * i, 0.012 + 0.03 * t)
		if big:
			_feather(root, lerpf(0.16, 1.32, pow(t, 0.92)), lerpf(0.60, 0.46, t) + 0.05 * sin(t * PI), lerpf(0.040, 0.056, t), HAND, side, QUILL, 0.25, 0.0, 1.0 - 0.5 * t, 1.25, 0.34, lerpf(0.13, 0.03, t))
		else:
			_feather(root, lerpf(0.24, 1.36, pow(t, 0.86)), lerpf(0.50, 0.33, t) + 0.05 * sin(minf(t * 2.2, 1.0) * PI), lerpf(0.034, 0.050, t), HAND, side, QUILL, 0.25, 1.0, 1.0 - 0.5 * t, 0.8, 0.22, lerpf(0.05, 0.0, t))
	var arms := 13 if big else 11
	for i in arms:
		var t := (i + 0.4) / arms
		var root := wrist.lerp(shoulder, t) + Vector3(0, 0.0006 * i, 0.03)
		var long := (lerpf(0.47, 0.40, t) if big else lerpf(0.32, 0.27, t)) * (1.0 + 0.05 * sin(i * 2.3))
		_feather(root, lerpf(1.38, 1.66, t), long, 0.052 if big else 0.045, ARM, side, QUILL, 0.3, 0.0 if big else 0.9, 0.5 * (1.0 - t), 0.9 if big else 0.5, 0.30 if big else 0.20)
	# three rows of smaller ones over their roots, above, and two below
	for row in 5:
		var under := row >= 3
		var r := row - 3 if under else row
		var y := -0.012 - 0.004 * r if under else 0.014 + 0.008 * r
		var part: float = [0.60, 0.40, 0.24][r]
		for i in 9:
			var t := i / 8.0
			var root := wrist + Vector3(0.11 * (1.0 - t) + 0.005, y, 0.0 + 0.02 * t - 0.012 * r)
			_feather(root, lerpf(0.30, 1.42, pow(t, 0.9)), lerpf(0.46, 0.47 if big else 0.36, t) * part, 0.032 + 0.004 * r, HAND, side, COVERT, 0.5 + 0.2 * r, 0.3, 0.85 - 0.4 * t, 0.4, 0.12)
		for i in 12:
			var t := (i - 0.4) / 11.5
			var root := wrist.lerp(shoulder, t) + Vector3(0, y + 0.006 * sin(t * PI), 0.012 - 0.018 * r)
			_feather(root, lerpf(1.40, 1.64, t), (0.47 if big else 0.36) * part * lerpf(1.0, 0.86, t), 0.040, ARM, side, COVERT, 0.5 + 0.2 * r, 0.3, 0.45 * (1.0 - t), 0.3, 0.12)
	# the front of the wing: short close feathers round the bone
	for i in 26:
		var t := i / 25.0
		var on_hand := t > 0.72
		var root := shoulder.lerp(wrist, t / 0.72) if not on_hand else wrist + Vector3(0.13 * (t - 0.72) / 0.28, 0.0, 0.02 * (t - 0.72) / 0.28)
		for s in 2:
			_feather(root + Vector3(0, 0.030 * (1.0 - 0.5 * t) if s == 0 else -0.014, -0.022 + 0.012 * s), 1.35 - 0.7 * smoothstep(0.6, 1.0, t), 0.085, 0.024, HAND if on_hand else ARM, side, COVERT, 0.95, 0.0, t * 0.8, 0.0, 0.10, 0.0, -0.006)
	# and those that cover the shoulder
	for i in 9:
		var t := i / 8.0
		_feather(Vector3(0.020 + 0.055 * t, 0.082 - 0.030 * t, -0.13 + 0.02 * t), 1.52, 0.23 - 0.06 * t, 0.030, BODY, side, COVERT, 0.8, 0.2, 0.0, 0.0, 0.12, 0.0, -0.03)


func _tail() -> void:
	var n := 10 if kind == PHOENIX else 12
	for i in n:
		var t := (i + 0.5) / n * 2.0 - 1.0
		# the hawk's is long and a little forked, hers short: the long feathers come after it
		var long := 0.34 - 0.08 * absf(t) if kind == PHOENIX else 0.40 + 0.075 * absf(t)
		_feather(rump + Vector3(0.028 * t, 0.012 - 0.010 * absf(t) + 0.0006 * i, -0.02), t, long, 0.040 if kind == PHOENIX else 0.043, TAIL, 1.0, QUILL, 0.3, 0.0 if kind == PHOENIX else 1.0, 0.35, 0.8, 0.30 if kind == PHOENIX else 0.16)
	for i in 7:
		var t := i / 6.0 * 2.0 - 1.0
		for s in 2:
			_feather(rump + Vector3(0.030 * t, 0.026 - 0.012 * absf(t) - 0.044 * s, -0.09), t * 0.7, 0.21, 0.034, TAIL, 1.0, COVERT, 0.75, 0.2, 0.2, 0.2, 0.12)


# A body of round sections: [z, y, half as wide, half as high]
func _loft(rings: Array, joint: int, what: int, sides := 18, shade := 1.0) -> void:
	var first := _v.size()
	var n := rings.size()
	for i in n:
		var r: Vector4 = rings[i]
		for j in sides + 1:
			var a := TAU * j / sides
			var p := Vector3(sin(a) * r.z, r.y + cos(a) * r.w, r.x)
			var far := 0.0
			if joint == HEAD:
				far = smoothstep(neck.z + 0.05, neck.z - (0.24 if kind == PHOENIX else 0.10), p.z)
			_point(p, Vector2(float(j) / sides, float(i) / (n - 1)), Vector2(what, r.x), Color(shade, 0.0, 0.0, 0.0), Vector3.ZERO, 0.0, joint, 1.0, 0.0, far)
			if i > 0 and j < sides:
				var k := first + i * (sides + 1) + j
				_i.append_array([k - sides - 1, k + 1, k - sides, k - sides - 1, k, k + 1])


func _body() -> void:
	if kind == PHOENIX:
		_loft([Vector4(-0.20, 0.030, 0.052, 0.058), Vector4(-0.15, 0.014, 0.076, 0.082), Vector4(-0.08, 0.002, 0.092, 0.096), Vector4(0.0, 0.0, 0.088, 0.090),
			Vector4(0.08, 0.002, 0.068, 0.070), Vector4(0.15, 0.004, 0.046, 0.046), Vector4(0.21, 0.004, 0.026, 0.024), Vector4(0.25, 0.004, 0.004, 0.004)], BODY, SCALES)
	else:
		_loft([Vector4(-0.235, 0.034, 0.060, 0.062), Vector4(-0.185, 0.018, 0.085, 0.088), Vector4(-0.11, 0.004, 0.102, 0.104), Vector4(-0.02, 0.0, 0.098, 0.098),
			Vector4(0.07, 0.002, 0.074, 0.072), Vector4(0.15, 0.004, 0.050, 0.046), Vector4(0.215, 0.004, 0.028, 0.022), Vector4(0.25, 0.004, 0.004, 0.004)], BODY, SCALES)
	# loose feathers all over back and breast, so that the outline is soft
	var rows := 9
	for i in rows:
		var z := lerpf(-0.17, 0.12, i / (rows - 1.0))
		var r := 0.096 * sqrt(maxf(1.0 - pow((z + 0.05) / 0.26, 2.0), 0.05)) * (0.92 if kind == PHOENIX else 1.04)
		for j in 12:
			var a := TAU * (j + 0.5 * (i % 2)) / 12.0
			var at := Vector3(sin(a) * r * 0.98, cos(a) * r * 0.98 + 0.002, z)
			var first := _v.size()
			_feather(at, PI * 0.5, 0.105, 0.030, BODY, 1.0, COVERT, 0.9, 0.0, 0.0, 0.0, 0.10, 0.0, -cos(a) * 0.012)
			# lay it round the body
			for k in range(first, _v.size()):
				_v[k] = at + (_v[k] - at).rotated(Vector3.BACK, -a)


func _head() -> void:
	if kind == PHOENIX:
		# a long neck in a soft bow, a small fine head
		var rings := []
		for i in 9:
			var t := i / 8.0
			var fat := lerpf(0.054, 0.024, smoothstep(0.0, 0.75, t))
			rings.append(Vector4(-0.17 - 0.27 * t, 0.030 + 0.085 * sin(t * PI * 0.62), fat, fat * 1.08))
		_loft(rings, HEAD, SCALES, 14)
		var c := Vector3(0, 0.109, -0.462)
		_ball(c, Vector3(0.032, 0.034, 0.047), HEAD, SCALES)
		_loft([Vector4(-0.492, 0.106, 0.017, 0.016), Vector4(-0.522, 0.101, 0.011, 0.011), Vector4(-0.552, 0.093, 0.005, 0.006), Vector4(-0.566, 0.084, 0.001, 0.001)], HEAD, HORN, 8)
		for s: float in [-1.0, 1.0]:
			_ball(c + Vector3(0.0275 * s, 0.009, -0.015), Vector3(0.0055, 0.0085, 0.010), HEAD, EYE)
		# her crown: five thin plumes that lie back over the neck
		for i in 5:
			_plume(c + Vector3(0, 0.028, 0.004 + 0.006 * i), Vector3(0.020 * (i - 2), 0.135 + 0.014 * i, 0.16 + 0.020 * i), 0.013)
		# long loose feathers down the neck
		for i in 7:
			var t := i / 6.0
			for j in 7:
				var a := TAU * (j + 0.5 * (i % 2)) / 7.0
				var fat := lerpf(0.022, 0.052, t)
				var at := Vector3(sin(a) * fat, lerpf(0.100, 0.036, t * t) + cos(a) * fat, lerpf(-0.405, -0.185, t))
				_scale(at, a, 0.075 + 0.03 * t, 0.017 + 0.006 * t)
	else:
		_loft([Vector4(-0.195, 0.024, 0.074, 0.076), Vector4(-0.240, 0.036, 0.062, 0.062), Vector4(-0.275, 0.046, 0.054, 0.053)], HEAD, SCALES, 14)
		var c := Vector3(0, 0.054, -0.300)
		_ball(c, Vector3(0.054, 0.053, 0.070), HEAD, SCALES)
		# the hooked bill
		_loft([Vector4(-0.350, 0.050, 0.024, 0.021), Vector4(-0.372, 0.049, 0.018, 0.018), Vector4(-0.392, 0.043, 0.010, 0.013), Vector4(-0.402, 0.031, 0.004, 0.008), Vector4(-0.402, 0.020, 0.001, 0.002)], HEAD, HORN, 8)
		for s: float in [-1.0, 1.0]:
			_ball(c + Vector3(0.0415 * s, 0.010, -0.026), Vector3(0.0085, 0.0125, 0.0145), HEAD, EYE)
			# the brow that makes a hawk look like one
			_plume(c + Vector3(0.036 * s, 0.017, -0.056), Vector3(0.022 * s, 0.014, 0.066), 0.016)
		for i in 4:
			var t := i / 3.0
			for j in 10:
				var a := TAU * (j + 0.5 * (i % 2)) / 10.0
				var fat := lerpf(0.046, 0.078, t)
				_scale(Vector3(sin(a) * fat, lerpf(0.054, 0.020, t) + cos(a) * fat, lerpf(-0.288, -0.185, t)), a, 0.070, 0.022)


func _ball(c: Vector3, r: Vector3, joint: int, what: int, sides := 12, bands := 8) -> void:
	var rings := []
	for i in bands + 1:
		var a := PI * i / bands
		rings.append(Vector4(c.z - cos(a) * r.z, c.y, maxf(sin(a), 0.01) * r.x, maxf(sin(a), 0.01) * r.y))
	var first := _v.size()
	_loft(rings, joint, what, sides)
	for k in range(first, _v.size()):
		_v[k].x += c.x


# A feather that lies on the head or the neck.
func _scale(at: Vector3, a: float, long: float, wide: float) -> void:
	var first := _v.size()
	_feather(at, PI * 0.5, long, wide, HEAD, 1.0, COVERT, 0.9, 0.0, 0.0, 0.0, 0.12, 0.0, 0.004)
	var far := smoothstep(neck.z + 0.05, neck.z - (0.24 if kind == PHOENIX else 0.10), at.z)
	for k in range(first, _v.size()):
		_v[k] = at + (_v[k] - at).rotated(Vector3.BACK, -a)
		_b[k * 4 + 3] = far


# A single thin plume from a to a + way, on the head.
func _plume(a: Vector3, way: Vector3, wide: float) -> void:
	var first := _v.size()
	_feather(a, PI * 0.5, way.length(), wide, HEAD, 1.0, QUILL, 0.8, 0.0, 0.8, 0.0, 0.25)
	_wisps.pop_back()
	var b := Basis(Quaternion(Vector3.BACK, way.normalized()))
	for k in range(first, _v.size()):
		var v := _uv[k].y
		_v[k] = a + b * (_v[k] - a) + Vector3(0, 0.25, 0) * way.length() * v * (1.0 - v) * (0.6 if kind == PHOENIX else 0.0)
		_b[k * 4 + 3] = 1.0


func _legs() -> void:
	for s: float in [-1.0, 1.0]:
		var hip := Vector3(0.042 * s, -0.062, 0.050)
		var first := _v.size()
		_loft([Vector4(0.030, -0.066, 0.026, 0.026), Vector4(0.080, -0.072, 0.022, 0.022), Vector4(0.125, -0.076, 0.010, 0.010), Vector4(0.170, -0.078, 0.007, 0.007), Vector4(0.200, -0.078, 0.008, 0.007)], LEG, SCALES, 8)
		for toe in 4:
			var a := [-0.45, 0.0, 0.45, PI][toe] as float
			var foot := Vector3(0, -0.078, 0.200)
			for part in 3:
				var u := part / 2.0
				var p := foot + Vector3(sin(a) * 0.050 * u, -0.004 - 0.030 * u * u, cos(a) * 0.050 * u)
				var r := lerpf(0.0065, 0.0015, u)
				for j in 5:
					var b := TAU * j / 4.0
					_point(p + Vector3(cos(b) * r, sin(b) * r, 0), Vector2(j / 4.0, u), Vector2(HORN, 0), Color(1, 0, 0, 0), Vector3.ZERO, 0.0, LEG, 1.0, 0.0, 0.0)
				if part > 0:
					var k := _v.size() - 5
					for j in 4:
						_i.append_array([k + j - 5, k + j + 1, k + j - 4, k + j - 5, k + j, k + j + 1])
		for k in range(first, _v.size()):
			_v[k].x += hip.x
			_a[k * 4] = hip.x
			_a[k * 4 + 1] = hip.y
			_a[k * 4 + 2] = hip.z


# The flames that come off it: small soft tongues, most of them along the ends of the long feathers.
func _flames() -> void:
	for i in 34:
		var a := _rng.randf() * TAU
		_wisps.append([Vector3(sin(a) * 0.07, cos(a) * 0.07, _rng.randf_range(-0.18, 0.2)), Vector3.ZERO, 0.0, BODY, 1.0, 0.0, 0.0])
	for w: Array in _wisps:
		var p: Vector3 = w[0]
		var side: float = w[4] if w[3] != TAIL else 1.0
		points.append(p * Vector3(side, 1, 1))
		var seed_ := _rng.randf()
		var first := _v.size()
		for q: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			_point(p * Vector3(side, 1, 1), q, Vector2(0, seed_), Color(1, 0, w[6], 0), w[1], w[2], w[3], w[4], w[5], w[6])
		_i.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


# Hand everything to the picture. air: which way the flames blow off it. clock: of the flames.
func show_it(clock: float, air: Vector3, quiet: float) -> void:
	visible = form > 0.003
	if not visible:
		return
	for m in [mat, wisp_mat]:
		m.set_shader_parameter("beat", beat)
		m.set_shader_parameter("amp", amp)
		m.set_shader_parameter("fold", fold)
		m.set_shader_parameter("spread", spread)
		m.set_shader_parameter("tail_pitch", tail_pitch)
		m.set_shader_parameter("claw", claw)
		m.set_shader_parameter("gaze", gaze)
		m.set_shader_parameter("bank", bank)
		m.set_shader_parameter("form", form)
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("clock", clock)
		m.set_shader_parameter("quiet", quiet)
	wisp_mat.set_shader_parameter("air", air)
