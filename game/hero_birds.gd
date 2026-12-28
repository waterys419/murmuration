extends Node3D
## Close flight models. Local -Z is the bill, +Z the tail. One surface per rigid
## joint, shared by the bird and its reflection. No geometry changes during flight.

const SHOULDER := Vector3(0.095, 0.053, -0.148)
const WRIST := Vector3(0.54, 0.035, -0.105)
const NECK := Vector3(0, 0.055, -0.272)
const RUMP := Vector3(0, 0.0, 0.262)
const SIDES := [-1, 1]
const INK := Color("101427")
const PEARL := Color("ede1c5")
const GOLD := Color("edac37")

var hawk: bool
var triangles := 0
var reflection := Node3D.new()
var arm: Array[MeshInstance3D] = []
var hand: Array[MeshInstance3D] = []
var tail: Array[MeshInstance3D] = []
var head: MeshInstance3D
var legs: MeshInstance3D
var tucked: MeshInstance3D
var _phase := 0.0
var _fold := 0.0
var _parts: Array[MeshInstance3D] = []
var _copies: Array[MeshInstance3D] = []
var _paint := ShaderMaterial.new()
var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func build(is_hawk: bool, mirror: Node3D) -> void:
	hawk = is_hawk
	name = "Peregrine" if hawk else "Starling"
	reflection.name = name
	mirror.add_child(reflection)
	visible = false
	reflection.visible = false
	var shader := Shader.new()
	# Vertex alpha marks iridescent plumage. Keep a little sky fill under
	# overcast skies without turning the whole silhouette luminous at night.
	shader.code = """
shader_type spatial;
// Lit here instead of by the engine: a low sun and a bright sky reflecting off flat feathers
// at a grazing angle went far past white, and the scene's glow lit the whole bird up.
render_mode unshaded, cull_disabled;
uniform vec3 sun_dir = vec3(0.0, 0.1, -1.0);
uniform vec3 sun_col = vec3(1.0, 0.8, 0.6);
uniform vec3 sky_col = vec3(0.5, 0.5, 0.6);
uniform vec3 ground_col = vec3(0.3, 0.27, 0.27);
varying vec3 world_n;
void vertex() {
	world_n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
	vec3 n = world_n / max(length(world_n), 0.0001);
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float facing = abs(dot(n, view));
	vec4 paint = clamp(COLOR, vec4(0.0), vec4(1.0));
	vec3 plumage = pow(paint.rgb + vec3(0.0001), vec3(2.2));
	vec3 oil = mix(vec3(0.009, 0.095, 0.074), vec3(0.090, 0.021, 0.13), smoothstep(0.12, 0.72, 1.0 - facing));
	vec3 albedo = plumage + paint.a * oil;
	vec3 fill = mix(ground_col, sky_col, n.y * 0.5 + 0.5);
	float wrap = clamp(dot(n, sun_dir) * 0.65 + 0.35, 0.0, 1.0);
	vec3 lit = albedo * (fill + sun_col * wrap);
	float sheen = pow(1.0 - facing, 4.0) * (0.03 + 0.09 * paint.a);
	lit += sheen * fill;
	ALBEDO = clamp(lit, vec3(0.0), vec3(0.72));
}
"""
	_paint.shader = shader
	_body()
	_part("Mantle", Vector3.ZERO)
	if hawk:
		_talons()
		tucked = _part("Tucked", Vector3.ZERO)
	_feet()
	legs = _part("Feet", Vector3.ZERO)
	_face()
	head = _part("Head", NECK)
	for side: int in SIDES:
		_wing(side, false)
		arm.append(_part("Arm", SHOULDER * Vector3(side, 1, 1)))
		_wing(side, true)
		hand.append(_part("Hand", (SHOULDER + WRIST) * Vector3(side, 1, 1)))
	for index in range(-4, 5):
		_tail_feather(index)
		tail.append(_part("Tail", RUMP))


func _part(label: String, pivot: Vector3) -> MeshInstance3D:
	for i in _verts.size():
		_verts[i] -= pivot
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _paint)
	triangles += _indices.size() / 3
	_verts.clear()
	_normals.clear()
	_colors.clear()
	_indices.clear()
	var part := MeshInstance3D.new()
	part.name = label + str(_parts.size())
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(part)
	_parts.append(part)
	var copy := MeshInstance3D.new()
	copy.mesh = mesh
	copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reflection.add_child(copy)
	_copies.append(copy)
	return part


func _v(p: Vector3, n: Vector3, c: Color, sheen := 0.0) -> void:
	_verts.append(p)
	_normals.append(n.normalized())
	_colors.append(Color(c, sheen))


func _quad(a: int, b: int, c: int, d: int) -> void:
	_indices.append_array(PackedInt32Array([a, b, c, a, c, d]))


# A loft of elliptical sections (z, centre height, half width, half depth).
# Angle zero is the spine. The derivative follows the taper of the section.
func _loft(rings: Array, base: Color, kind := "", sides := 24) -> void:
	for i in rings.size():
		var r: Vector4 = rings[i]
		var d: Vector4 = rings[mini(i + 1, rings.size() - 1)] - rings[maxi(i - 1, 0)]
		var start := _verts.size()
		for j in sides:
			var a := TAU * j / sides
			var x := sin(a)
			var y := cos(a)
			var p := Vector3(x * r.z, r.y + y * r.w, r.x)
			var n := Vector3(x / r.z, y / r.w, 0)
			n.z = -(n.x * x * d.z + n.y * (d.y + y * d.w)) / d.x
			var color := base
			var oil := 0.0
			if kind == "body":
				if hawk:
					color = Color("455875").lerp(Color("8896a3"), smoothstep(0.16, 0.46, r.x))
					var breast := 1.0 - smoothstep(-0.11, 0.15, y + 0.25 * r.x)
					color = color.lerp(PEARL, breast)
				else:
					color = INK.lerp(Color("423261"), 0.5 + 0.45 * y)
					oil = 0.42 + 0.36 * cos(11 * r.x)
			elif kind == "head":
				if hawk:
					var cheek := 1.0 - smoothstep(-0.45, 0.08, y)
					var mask := 1.0 - smoothstep(0.028, 0.06, absf(r.x + 0.435 + y * 0.034))
					color = INK.lerp(PEARL, cheek * (1.0 - mask * smoothstep(-0.9, -0.64, y)))
				else:
					oil = 0.78
			_v(p, n, color, oil)
			if i:
				var k := start + (j + 1) % sides
				_quad(start + j - sides, k - sides, k, start + j)


func _oval(center: Vector3, radii: Vector3, color: Color, sides := 10, bands := 6) -> void:
	for i in bands + 1:
		var a := PI * i / bands
		var start := _verts.size()
		for j in sides:
			var b := TAU * j / sides
			var u := Vector3(sin(a) * sin(b), sin(a) * cos(b), -cos(a))
			_v(center + radii * u, u / radii, color)
			if i:
				var k := start + (j + 1) % sides
				_quad(start + j - sides, k - sides, k, start + j)


func _body() -> void:
	var rings := [Vector4(-0.397, 0.065, 0.008, 0.008), Vector4(-0.34, 0.035, 0.11, 0.122),
		Vector4(-0.265, 0.005, 0.148, 0.168), Vector4(-0.162, -0.012, 0.171, 0.17),
		Vector4(-0.045, -0.021, 0.174, 0.17), Vector4(0.092, -0.017, 0.156, 0.148),
		Vector4(0.22, -0.006, 0.118, 0.122), Vector4(0.337, 0.009, 0.082, 0.074),
		Vector4(0.43, 0.016, 0.046, 0.036), Vector4(0.47, 0.02, 0.004, 0.004)]
	_loft(rings, INK, "body", 32)
	# Lay breast bars and mantle flecks directly on the loft.
	for row in 17:
		var u := 1.06 + row * 0.37
		var ring: Vector4 = rings[int(u)].lerp(rings[int(u) + 1], fmod(u, 1.0))
		for j in 18:
			var variation := sin(row * 8.6 + j * 21.57)
			var a := (j + 0.5 * (row % 2) + (0.0 if hawk else variation * 0.21)) * TAU / 18.0
			var pale := cos(a) > -0.1
			if hawk and not pale and row < 4:
				continue
			var n := Vector3(sin(a), cos(a), 0)
			var p := Vector3(n.x * ring.z, ring.y + n.y * ring.w, ring.x) + n * 0.002
			var w := Vector3(n.y, -n.x, 0) * ring.z * (0.162 if hawk else 0.039 + 0.017 * variation)
			var length := 0.011 if hawk else 0.013 + 0.006 * variation
			var col := Color("27384f") if hawk else Color("d9c796").darkened(0.14 + 0.13 * variation)
			if hawk and pale:
				col = Color("627893")
			var idx := _verts.size()
			_v(p - w, n, col)
			_v(p + Vector3.BACK * length, n, col)
			_v(p + w, n, col)
			_v(p + Vector3.FORWARD * 0.004, n, col)
			_quad(idx, idx + 3, idx + 2, idx + 1)
	# Scapulars cover the seam between mantle and moving shoulder.
	for side: int in SIDES:
		for j in 8:
			var t := j / 7.0
			var root := Vector3(side * (0.049 + 0.065 * t), 0.128 - 0.022 * t, -0.21)
			var tip := Vector3(side * (0.088 + 0.12 * t), 0.105 - 0.027 * t, 0.204 - 0.129 * t)
			var mantle := Color("4b607e") if hawk else Color("2e2246")
			_feather(root, tip, 0.029, mantle.lightened(0.023 * (j % 3)), 0.035, true)


func _talons() -> void:
	for side: int in SIDES:
		_oval(Vector3(side * 0.067, -0.118, 0.154), Vector3(0.046, 0.045, 0.095), PEARL)
		_oval(Vector3(side * 0.067, -0.13, 0.24), Vector3(0.029, 0.025, 0.066), GOLD)
		for toe in range(-1, 2):
			var foot := Vector3(side * 0.069 + toe * 0.021, -0.14, 0.296 - absf(toe) * 0.014)
			_oval(foot, Vector3(0.011, 0.013, 0.034), GOLD, 7, 4)
			_oval(foot + Vector3(0, -0.01, 0.027), Vector3(0.007, 0.011, 0.018), INK, 6, 4)


func _feet() -> void:
	var color := GOLD if hawk else Color("ab7150")
	var y := -0.435 if hawk else -0.337
	var r := 0.022 if hawk else 0.013
	for side: int in SIDES:
		var x := side * 0.071
		# The heel angles back, with three forward toes and a short rear claw.
		_oval(Vector3(x, -0.153, 0.016), Vector3(0.046, 0.092, 0.05), PEARL if hawk else INK)
		var ankle := Vector3(x, y + r, -0.016)
		_link(Vector3(x, -0.2, 0.045), ankle, r, color)
		for i in range(-1, 3):
			var tip := ankle + Vector3(i * 0.048, 0, -0.114 + absf(i) * 0.035)
			if i == 2:
				tip = ankle + Vector3(0, 0, 0.073)
			_link(ankle, tip, r * 0.79, color)
			_oval(tip + (tip - ankle).normalized() * 0.01, Vector3(r * 0.55, r * 0.65, r), INK, 6, 4)


func _link(a: Vector3, b: Vector3, r: float, color: Color) -> void:
	var center := a.lerp(b, 0.5)
	var start := _verts.size()
	_oval(center, Vector3(r, r, a.distance_to(b) * 0.61), color, 7, 5)
	var basis := Basis(Quaternion(Vector3.BACK, (b - a).normalized()))
	for i in range(start, _verts.size()):
		_verts[i] = center + basis * (_verts[i] - center)
		_normals[i] = basis * _normals[i]


func _face() -> void:
	var s := 1.0 if hawk else 0.87
	var rings := []
	for i in 17:
		var a := PI * i / 16.0
		var r := maxf(0.002, sin(a) * s)
		rings.append(Vector4(-0.389 - 0.176 * cos(a), 0.088 - 0.013 * sin(a), 0.141 * r, 0.138 * r))
	_loft(rings, INK, "head", 32)
	for side: int in SIDES:
		var eye := Vector3(side * 0.119 * s, 0.108, -0.464)
		_oval(eye, Vector3(0.012, 0.032, 0.035), GOLD if hawk else Color("665045"), 14)
		_oval(eye + Vector3.RIGHT * side * 0.006, Vector3(0.012, 0.025, 0.028), Color("080914"), 14)
		_oval(eye + Vector3(side * 0.016, 0.009, -0.009), Vector3.ONE * 0.006, Color.WHITE, 8, 4)
	if hawk:
		_loft([Vector4(-0.63, 0.049, 0.003, 0.005), Vector4(-0.619, 0.066, 0.023, 0.034),
			Vector4(-0.594, 0.085, 0.039, 0.039), Vector4(-0.55, 0.082, 0.05, 0.05),
			Vector4(-0.505, 0.076, 0.034, 0.032)], Color("394258"), "", 12)
		_oval(Vector3(0, 0.09, -0.547), Vector3(0.055, 0.049, 0.035), GOLD, 14)
		for side: int in SIDES:
			_oval(Vector3(side * 0.05, 0.101, -0.558), Vector3(0.006, 0.009, 0.009), INK, 8, 4)
	else:
		_loft([Vector4(-0.742, 0.061, 0.001, 0.001), Vector4(-0.576, 0.071, 0.035, 0.023),
			Vector4(-0.502, 0.067, 0.051, 0.04)], GOLD, "", 10)


# A cambered vane with a raised shaft and a narrow contrasting fringe.
# The sections bow along the shaft and narrow to a rounded, asymmetric point.
func _feather(root: Vector3, tip: Vector3, width: float, color: Color, arch: float, covert := false, band := false) -> void:
	var axis := tip - root
	var across := Vector3(axis.z, 0, -axis.x).normalized()
	var normal := axis.cross(across).normalized()
	var offsets := [-1.0, -0.86, 0.0, 0.86, 1.0] if covert else [-1.0, -0.89, -0.064, 0.0, 0.064, 0.89, 1.0]
	var sections := [0.0, 0.48, 0.8, 0.94, 1.0] if covert else [0.0, 0.26, 0.53, 0.71, 0.84, 0.967, 1.0]
	var widths := [0.55, 1.0, 0.87, 0.49, 0.02] if covert else [0.51, 0.89, 1.0, 0.91, 0.78, 0.54, 0.02]
	for i in sections.size():
		var t: float = sections[i]
		var center := root.lerp(tip, t) + Vector3.UP * arch * 4.0 * t * (1.0 - t)
		var n := (normal - axis.normalized() * (arch * 4.0 * (1.0 - 2.0 * t) / axis.length())).normalized()
		var tone := color.lightened(0.035 * t).darkened(0.3 * (1.0 - t))
		if band and i in [1, 3, 5]:
			tone = tone.darkened(0.48)
		var border := Color("a3afbc") if hawk else Color("b69c78")
		if i == sections.size() - 1:
			tone = tone.lerp(border, 0.78 if band else 0.57)
		var start := _verts.size()
		for k in offsets.size():
			var f: float = offsets[k]
			var p: Vector3 = center + across * (f * width * widths[i])
			p.y += width * (1.0 - absf(f)) * 0.14 * widths[i]
			var col := tone
			if absf(f) == 1.0:
				col = tone.lerp(border, 0.42 if covert else 0.26)
			elif f == 0.0:
				col = tone.lightened(0.068 if covert else 0.29 * (1.0 - t * 0.72))
			_v(p, n + across * f * 0.22, col, 0.29 if covert and not hawk else 0.0)
			if i and k:
				var prev := start + k - offsets.size()
				_quad(prev - 1, prev, start + k, start + k - 1)


func _wing(side: int, outer: bool) -> void:
	var slate := Color("536884") if hawk else Color("29263f")
	var quill := Color("293348") if hawk else Color("19192e")
	var reach := 1.0 if hawk else 0.85
	# Primaries radiate from the wrist. The longest two form the pointed leading tip.
	if outer:
		for i in 10:
			var t := i / 9.0
			var x := 0.652 + reach * (0.96 * pow(1.0 - t, 0.84) - 0.106 * exp(-t * 31.0))
			var z := 0.300 - (0.182 if hawk else 0.306) * pow(1.0 - t, 2.2)
			var root := Vector3(side * (0.584 + 0.09 * (1 - t)), 0.079 - t * 0.027, -0.253 + 0.16 * t)
			_feather(root, Vector3(side * x, -0.015 + 0.032 * t, z), 0.052 + 0.011 * t, quill.lightened(0.012 * (i % 3)), 0.035, false, hawk)
	else:
		for i in 10:
			var t := i / 9.0
			var root := Vector3(side * (0.074 + 0.523 * t), 0.066 + 0.016 * t, -0.19 - 0.054 * t)
			var end := Vector3(side * (0.165 + 0.45 * t), 0.017 + 0.006 * t, 0.29 + 0.051 * sin(PI * t) + 0.018 * t)
			_feather(root, end, 0.05, quill.lightened(0.028 + 0.012 * (i % 3)), 0.047, false, hawk)
	# Three overlapping rows, each hiding the roots of the longer row below.
	for row in 3:
		var count := 9 if outer else 11
		for i in count:
			var t := i / float(count - 1)
			var root: Vector3
			var end: Vector3
			if outer:
				root = Vector3(side * (0.589 + 0.056 * t), 0.096, -0.252 + 0.035 * t)
				end = Vector3(side * (0.62 + reach * (0.58 - 0.143 * row) * t), 0.076 + 0.015 * row,
					0.197 - 0.125 * row - (0.165 if hawk else 0.221) * t + 0.039 * t * row)
			else:
				root = Vector3(side * (0.057 + 0.54 * t), 0.086 + 0.01 * t, -0.236 - 0.066 * t)
				end = Vector3(side * (0.102 + 0.52 * t), 0.082 + 0.013 * row, 0.183 - 0.12 * row + 0.038 * sin(PI * t))
			root.y += 0.014 * row
			var tint := slate.darkened(0.21 - 0.09 * row).lightened(0.025 * ((i + row) % 3))
			_feather(root, end, 0.051 if outer else 0.048, tint, 0.023, true)
	# Rounded leading edge from shoulder to wrist and halfway down the hand.
	var from := Vector3(side * 0.61, 0.10, -0.258) if outer else Vector3(side * 0.055, 0.077, -0.17)
	var to := Vector3(side * (0.62 + reach * 0.74), 0.052, 0.034 if hawk else -0.046) if outer else Vector3(side * 0.625, 0.103, -0.25)
	for i in 11:
		var t := i / 10.0
		var mid := from.lerp(to, t)
		var r := (0.078 * (1.0 - t) + 0.003) if outer else (0.069 + 0.023 * sin(PI * t))
		var start := _verts.size()
		for j in 12:
			var a := j * TAU / 12.0
			var n := Vector3(0, cos(a), sin(a))
			_v(mid + n * Vector3(0, r * 0.56, r), n, slate.lerp(quill, 0.4 - 0.34 * n.y), 0.31 if not hawk else 0.0)
			if i:
				var k := start + (j + 1) % 12
				if side < 0:
					_quad(start + j - 12, k - 12, k, start + j)
				else:
					_quad(k - 12, start + j - 12, start + j, k)


func _tail_feather(index: int) -> void:
	var t := index / 4.0
	var length := 0.84 - 0.048 * t * t if hawk else 0.606
	var root := RUMP + Vector3(t * 0.044, -0.026, 0)
	var tip := Vector3(t * (0.164 if hawk else 0.146), -0.015 - 0.028 * t * t, length)
	_feather(root, tip, 0.055 if hawk else 0.048, Color("46566c") if hawk else Color("201c38"), 0.012, false, hawk)


func select(active: bool) -> void:
	visible = active
	reflection.visible = active
	if not active:
		_fold = 0.0


func fly(p: RefCounted, dt: float) -> void:
	var cruise: float = p.TUNE[p.mode].cruise
	var brake := clampf((cruise - p.speed) / (cruise * 0.4), 0.0, 1.0)
	var landing: RefCounted = p.landing
	var perch: float = landing.folded
	var flare: float = landing.flare
	var idle: float = landing.idle
	var breath := sin(idle * 2.7) * perch
	var ruffle := pow(maxf(0, cos(idle * 0.87 - 2.9)), 48) * sin(idle * 32) * perch
	var dive: bool = hawk and p.dive_t > 0.0
	_fold = move_toward(_fold, 1.0 if dive else 0.0, dt * 4.2)
	_phase = fmod(_phase + dt * (13.0 if hawk else 26.0) * (0.87 + 0.24 * p.flap), TAU)
	var flap: float = p.flap * (1.0 - _fold) * (1.0 - perch) * (1.0 - 0.52 * flare)
	var forward: Vector3 = p.vel.normalized()
	if landing.state != landing.AIR or forward.is_zero_approx() or absf(forward.y) > 0.995:
		# Sliding along a wall can leave only vertical velocity for a frame.
		forward = p.forward()
	var frame: Basis = (p.attitude() if p.globe else Basis.looking_at(forward, Vector3.UP)) * Basis(Vector3.BACK, p.bank)
	var lift := lerpf(0.49 * flare, 0.86 if hawk else 0.57, perch) + 0.016 * breath
	var upright := Basis(Vector3.RIGHT, lift)
	var size := 2.22 if hawk else 1.0
	var bob := 0.006 * breath
	transform = Transform3D((frame * upright).scaled(Vector3.ONE * size), p.pos + (p.globe.frame.y if p.globe else Vector3.UP) * bob * size)
	var extend := smoothstep(0.34, 0.94, flare)
	legs.visible = extend > 0.01
	if hawk:
		tucked.visible = extend < 0.52
	if legs.visible:
		legs.transform = Transform3D(upright.inverse() * Basis(Vector3.RIGHT, -1.28 * (1.0 - extend)),
			upright.inverse() * Vector3.DOWN * bob)
	var head_frame := Basis(Vector3.BACK, -0.65 * p.bank) * Basis(Vector3.RIGHT, -lerpf(0.28, 1.0, flare) * (sin(p.pitch) if p.globe else forward.y))
	var glance := sin(1.26 * idle) * smoothstep(0.1, 0.88, cos(0.87 * idle)) * perch
	head_frame = upright.inverse() * Basis(Vector3.UP, glance * 0.83) * head_frame
	head.transform = Transform3D(head_frame, NECK + Vector3(0, 0.09 if hawk else 0.05, -0.043 if hawk else -0.015) * perch)
	for i in 2:
		var side := i * 2 - 1
		var root := SHOULDER * Vector3(side, 1, 1) + Vector3(side * 0.048, -0.022, 0.016) * perch
		var fold := maxf(_fold, perch)
		var stroke := 0.095 + 0.62 * flap * sin(_phase) - 0.075 * fold + 0.56 * flare * (1.0 - perch) + ruffle * 0.045
		var elbow := Basis(Vector3.UP, -side * 1.33 * fold) * Basis(Vector3.BACK, side * stroke)
		# Rotate the trailing vanes against the flank as the forearm retracts.
		var tuck := Basis(Vector3.RIGHT, 0.71 * fold + 0.48 * perch) * Basis.from_scale(Vector3(1.0 - 0.47 * fold - 0.076 * perch, 1, 1.0 - 0.58 * fold + 0.10 * perch))
		var sweep_back := Basis(Vector3.RIGHT, -0.22 * perch)
		arm[i].transform = Transform3D(sweep_back * elbow * tuck, root)
		var wrist := root + arm[i].basis * (WRIST * Vector3(side, 1, 1))
		var lag := 0.69 * flap * sin(_phase - 0.81) - stroke + 0.043
		var sweep := 0.1 * flap * (1.0 + cos(_phase)) + 0.19 * fold
		var bend := Basis(Vector3.UP, -side * sweep) * Basis(Vector3.BACK, side * lag)
		hand[i].transform = Transform3D(sweep_back * elbow * bend * tuck, wrist)
	for i in tail.size():
		var fan := (i - 4) * 0.25 * (0.25 * maxf(brake, flare) * (1.0 - perch) + 0.085 * absf(p.bank) - 0.18 * maxf(_fold, perch))
		var rudder := Basis(Vector3.RIGHT, 0.18 * brake * (1.0 - perch) - 0.70 * lift + 0.04 * ruffle) * Basis(Vector3.UP, fan + 0.16 * p.bank)
		tail[i].transform = Transform3D(rudder, RUMP)
	reflection.transform = transform
	for i in _parts.size():
		_copies[i].transform = _parts[i].transform
		_copies[i].visible = _parts[i].visible


# The light of the moment, kept low enough that the bird can never reach the glow threshold.
func light(dir: Vector3, sun_c: Color, sky_c: Color, energy: float, night: float) -> void:
	var sky := sky_c * lerpf(1.15, 0.55, night)
	_paint.set_shader_parameter("sun_dir", dir)
	_paint.set_shader_parameter("sun_col", Vector3(sun_c.r, sun_c.g, sun_c.b) * clampf(energy, 0.0, 1.2) * 0.9)
	_paint.set_shader_parameter("sky_col", Vector3(sky.r, sky.g, sky.b))
	_paint.set_shader_parameter("ground_col", Vector3(sky.r, sky.g, sky.b) * 0.55)
