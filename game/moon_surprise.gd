extends Node3D
## 第四位角色。全部说明只用中文写在这里；未解锁前，任何英文界面、日志或测试输出都不得提到它是什么。
## 形状、动画公式、颜色与手感按设计文档实现。下面的位移公式与 moon_surprise.gdshader 中的完全一致，
## 这样翼尖光带、腹部星点与网格永远贴合。

const Pilot := preload("res://pilot.gd")
const SPAN := 7.0  # 单侧翼展
const NU := 22
const NV := 16
const RIBBONS := 4
const NODES := 24
const EVERY := 0.2  # 每隔多久留下一个光带节点
const LIFE := 4.8
const GLASS := 6  # 玻璃铃音的个数，见 tools/moon_sounds.py
# 光带的起点：展向（带左右号）、弦向、宽度
const TIPS := [[-0.985, 0.6, 1.35], [0.985, 0.6, 1.35], [-0.514, 0.97, 0.95], [0.514, 0.97, 0.95]]

var place: Node
var mat := ShaderMaterial.new()
var ribbon_mat := ShaderMaterial.new()
var star_mat := ShaderMaterial.new()
var stars: MultiMesh
var body: MeshInstance3D
var parts: MeshInstance3D
var ribbon: MeshInstance3D
var triangles := 0
var on := false
var phase := 0.0
var clock := 0.0
var lean := 0.0
var amp := 1.0
var arch := 0.0
var glow_up := 0.0  # 主动脉动时翼缘更亮
var _pulse_t := 99.0
var _call_in := 6.0
var _beat := 0.0
var _spots: Array[Vector3] = []  # 腹部星点：u, v, 离腹面的距离
var _points := PackedVector3Array()
var _guide := PackedVector3Array()
var _path := PackedVector4Array()
var _path_t := 0.0
var _go := Vector3.FORWARD
var beats := 0  # 供自测
var calls := 0
var _rng := RandomNumberGenerator.new()


# ---------------------------------------------------------------- 约定的接口

static func tune() -> Dictionary:
	return Pilot.TUNE[Pilot.SURPRISE]


static func camera_params() -> Dictionary:
	return {"dist": 22.0, "height": 5.2, "smooth": 2.2, "fwd_slerp": 1.0, "min_dist": 14.0, "max_dist": 46.0}


static func display_name(unlocked: bool) -> String:
	return "fly as the aurora manta" if unlocked else "???"


static func presence_state() -> String:
	return "drifting with the aurora manta"


func constellation_points() -> PackedVector3Array:
	return _points


func flock_guide() -> Dictionary:
	return {"points": _guide, "radius": 35.0 if _pulse_t < 5.0 else 16.0, "pull": 4.2, "way": _go}


func ring_effect_source() -> Dictionary:
	return {"active": on, "pos": position, "radius": 34.0, "col_a": Color("26f0c8"), "col_b": Color("e056fd"), "col_c": Color("ffd166")}


func sound_params() -> Dictionary:
	return {"a": clampf(1.0 - _call_in / 13.0, 0.0, 1.0), "b": glow_up}


# ---------------------------------------------------------------- 形状

static func _lead(a: float) -> float:
	return -4.2 + 5.6 * pow(a, 1.35) + 0.45 * sin(a * PI)


static func _trail(a: float) -> float:
	return 5.4 - 2.6 * pow(a, 0.85) - 0.9 * sin(a * PI)


# 静止时翼面上的一点。side：1 背面，-1 腹面，0 中间。
static func skin(u: float, v: float, side: float) -> Vector3:
	var a := absf(u)
	var z0 := _lead(a)
	var z1 := _trail(a)
	# 翼尖收成修长、微微后掠的尖端
	var tip := pow(smoothstep(0.42, 1.0, a), 1.5)
	z0 = lerpf(z0, 2.75, tip)
	z1 = lerpf(z1, 2.75, tip)
	var spine := sin(v * PI) * pow(maxf(1.0 - v, 0.0), 0.35)
	var h := 0.03 + 0.675 * spine * (0.18 + 0.82 * pow(maxf(1.0 - a, 0.0), 1.65))
	h *= smoothstep(0.0, 0.05, v) * smoothstep(1.0, 0.95, v) * smoothstep(1.0, 0.97, a)  # 边缘合拢成丝绸薄边
	return Vector3(u * SPAN, h * (1.15 if side > 0.0 else -0.85) if side != 0.0 else 0.0, lerpf(z0, z1, v))


# 波浪带来的位移，与着色器同一公式。
func wave(u: float, v: float) -> Vector3:
	var a := absf(u)
	var w := sin(phase - a * 1.85 - v * 1.15)
	return Vector3(-signf(u) * 0.28 * pow(a, 1.8) * w * w * amp,
		1.42 * pow(a, 1.45) * w * amp + arch * a * a,
		0.22 * pow(a, 1.6) * cos(phase - a * 1.85) * amp)


func build(moon: Node) -> void:
	place = moon
	_rng.seed = 4
	mat.shader = preload("res://shaders/moon_surprise.gdshader")
	mat.render_priority = 4
	body = place._show(_body(), mat, self)
	parts = place._show(_parts(), mat, self)
	var box := AABB(Vector3(-9, -5, -9), Vector3(18, 10, 24))
	body.custom_aabb = box
	parts.custom_aabb = box
	_stars()
	_ribbons()
	visible = false


func _mesh(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, c: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	triangles += idx.size() / 3
	return m


func _tri(idx: PackedInt32Array, v: PackedVector3Array, n: PackedVector3Array, a: int, b: int, c: int, face := 0.0) -> void:
	var q := (v[c] - v[a]).cross(v[b] - v[a])
	if (q.y * face if face != 0.0 else q.dot(n[a] + n[b] + n[c])) >= 0.0:
		idx.append_array([a, b, c])
	else:
		idx.append_array([a, c, b])


# 背面与腹面各一张网格，在边缘合拢。
func _body() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for side: float in [1.0, -1.0]:
		var first := v.size()
		for j in NV + 1:
			var vv := 0.5 - 0.5 * cos(PI * j / NV) if j > 0 and j < NV else float(j) / NV
			vv = lerpf(vv, float(j) / NV, 0.6)
			for i in NU + 1:
				var u := 2.0 * i / NU - 1.0
				u = signf(u) * lerpf(absf(u), pow(absf(u), 0.8), 0.5)
				var a := absf(u)
				v.append(skin(u, vv, side))
				var e := 0.006
				var du := skin(minf(u + e, 0.999), vv, side) - skin(maxf(u - e, -0.999), vv, side)
				var dv := skin(u, minf(vv + e, 0.999), side) - skin(u, maxf(vv - e, 0.001), side)
				var q := dv.cross(du).normalized()
				if q.y * side < 0.0:
					q = -q
				n.append(q if q.length() > 0.5 else Vector3.UP * side)
				uv.append(Vector2(u * 0.5 + 0.5, vv))
				uv2.append(Vector2(a, clampf(smoothstep(0.58, 1.0, a) + smoothstep(0.72, 1.0, vv) * 0.7 + smoothstep(0.18, 0.0, vv) * 0.35, 0.0, 1.0)))
				c.append(Color(a, vv, 1.0 if side > 0.0 else 0.0, 1.0))
		for j in NV:
			for i in NU:
				var a := first + j * (NU + 1) + i
				_tri(idx, v, n, a, a + 1, a + NU + 1, side)
				_tri(idx, v, n, a + 1, a + NU + 2, a + NU + 1, side)
	return _mesh(v, n, uv, uv2, c, idx)


# 双头鳍与尾鞭。COLOR.a：0.5 头鳍，0 尾鞭；UV.y 在尾鞭上为 1 + t。
func _parts() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var tube := func(path: Array, wide: Array, tall: Array, sides: int, kind: float) -> void:
		var first := v.size()
		var k := path.size()
		for i in k:
			var way: Vector3 = (path[mini(i + 1, k - 1)] - path[maxi(i - 1, 0)]).normalized()
			var x := way.cross(Vector3.UP).normalized()
			var y := x.cross(way)
			var t := float(i) / (k - 1)
			for s in sides + 1:
				var th := TAU * s / sides
				v.append(path[i] + x * cos(th) * wide[i] + y * sin(th) * tall[i])
				n.append((x * cos(th) / maxf(wide[i], 0.001) + y * sin(th) / maxf(tall[i], 0.001)).normalized())
				uv.append(Vector2(0.5, 1.0 + t if kind < 0.25 else 0.02 + 0.02 * t))
				uv2.append(Vector2(0.0, t))
				c.append(Color(0, 0, 1, kind))
		for i in k - 1:
			for s in sides:
				var a := first + i * (sides + 1) + s
				_tri(idx, v, n, a, a + 1, a + sides + 1)
				_tri(idx, v, n, a + 1, a + sides + 2, a + sides + 1)
	for side: float in [-1.0, 1.0]:
		var path := []
		var wide := []
		var tall := []
		for i in 8:
			var t := i / 7.0
			# 向前伸出，微微向内、向上卷
			path.append(Vector3(side * (lerpf(0.78, 0.60, t * t) + 0.10 * sin(t * PI)), lerpf(-0.02, -0.18, t) + 0.18 * t * t * t, lerpf(-3.55, -5.65, t)))
			wide.append(0.21 * pow(sin(PI * lerpf(0.30, 0.985, t)), 0.7))
			tall.append(0.075 * (1.0 - 0.6 * t))
		tube.call(path, wide, tall, 5, 0.5)
	var path := []
	var r := []
	for i in 15:
		var t := i / 14.0
		path.append(Vector3(0, 0.02, lerpf(5.0, 11.6, t)))
		r.append(lerpf(0.12, 0.015, pow(t, 0.8)))
	tube.call(path, r, r, 6, 0.0)
	return _mesh(v, n, uv, uv2, c, idx)


func _stars() -> void:
	star_mat.shader = preload("res://shaders/moon_points.gdshader")
	star_mat.render_priority = 5
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5)
	stars = MultiMesh.new()
	stars.transform_format = MultiMesh.TRANSFORM_3D
	stars.use_custom_data = true
	stars.mesh = q
	stars.instance_count = 16
	stars.custom_aabb = AABB(Vector3(-9, -5, -9), Vector3(18, 10, 24))
	triangles += 32
	# 对称的八对星点
	for p: Vector2 in [Vector2(0.9, -2.2), Vector2(1.9, -1.2), Vector2(3.1, -0.1), Vector2(4.2, 1.2), Vector2(0.7, 0.2), Vector2(1.7, 1.5), Vector2(2.7, 2.7), Vector2(0.8, 3.4)]:
		for side: float in [-1.0, 1.0]:
			var u := side * p.x / SPAN
			var a := absf(u)
			_spots.append(Vector3(u, clampf((p.y - _lead(a)) / (_trail(a) - _lead(a)), 0.04, 0.96), 0.08))
	_points.resize(16)
	for i in 16:
		var gold := i % 3 != 1
		stars.set_instance_custom_data(i, Color(1.0, 0.957, 0.839, i / 16.0) if gold else Color(0.62, 0.95, 1.0, i / 16.0))
	place._show_many(stars, star_mat, self)


func _ribbons() -> void:
	var steps := 56
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedVector2Array()
	var idx := PackedInt32Array()
	for k in RIBBONS:
		var first := v.size()
		for i in steps + 1:
			for e in 2:
				v.append(Vector3.ZERO)
				uv.append(Vector2(pow(float(i) / steps, 1.25), e))
				c.append(Vector2(k, TIPS[k][2]))
		for i in steps:
			var a := first + i * 2
			idx.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = c
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-550, -550, -550), Vector3(1100, 1100, 1100))
	triangles += idx.size() / 3
	ribbon_mat.shader = preload("res://shaders/moon_surprise_ribbon.gdshader")
	ribbon_mat.render_priority = 3
	ribbon = place._show(m, ribbon_mat, self)
	_path.resize(RIBBONS * NODES)


# ---------------------------------------------------------------- 出现、脉动、每一帧

func set_active(yes: bool) -> void:
	on = yes
	visible = yes
	if not yes:
		return
	var p: RefCounted = place.m.pilot
	_pulse_t = 99.0
	_call_in = 5.0
	lean = 0.0
	glow_up = 0.0
	_pose(p)
	for k in RIBBONS:
		var at := _tip(k)
		for i in NODES:
			_path[k * NODES + i] = Vector4(at.x, at.y, at.z, i * 0.001)
	_path_t = 0.0
	_guide.clear()
	for i in 10:
		_guide.append(p.pos)


func first_time() -> void:
	place.m._say("the aurora manta wakes", 0.4)
	place.ear.deep(position, 1.0)
	place.ear.glass(position, [0, 2, 4], 1.0)
	_call_in = 9.0
	_pulse_t = 0.0


# 温柔的极光脉动：翼缘亮起，三声玻璃铃，一声远处的呼唤，附近的鸟来到光带里。
func pulse() -> void:
	if _pulse_t < 4.0:
		return
	_pulse_t = 0.0
	place.ear.glass(position, [1, 3, 5], 0.9)
	place.ear.deep(position, 0.8)
	_call_in = _rng.randf_range(8.0, 13.0)


func _pose(p: RefCounted) -> void:
	transform = Transform3D(p.globe.frame * Basis(Vector3.UP, p.yaw) * Basis(Vector3.RIGHT, p.pitch * 0.85) * Basis(Vector3.BACK, lean), p.pos)


func _tip(k: int) -> Vector3:
	var u: float = TIPS[k][0]
	var v: float = TIPS[k][1]
	return transform * (skin(u, v, 0.0) + wave(u, v))


func step(dt: float, p: RefCounted, less_motion: bool, _less_glow: bool) -> void:
	clock += dt
	_pulse_t += dt
	amp = 0.55 if less_motion else 1.0
	var omega := lerpf(1.35, 2.15, clampf((p.speed - 5.5) / 12.0, 0.0, 1.0)) * (0.45 if less_motion else 1.0)
	phase = fmod(phase + dt * omega, TAU * 64.0)
	lean = lerpf(lean, clampf(p.turn_vel * 0.58, -0.34, 0.34), minf(dt * 2.4, 1.0))
	arch = -0.35 * sin(p.pitch)
	glow_up = smoothstep(0.0, 0.4, _pulse_t) * (1.0 - smoothstep(1.2, 2.2, _pulse_t))
	_go = p.vel
	_pose(p)
	for i in 16:
		var s := _spots[i]
		var q := skin(s.x, s.y, -1.0) + wave(s.x, s.y) + Vector3.DOWN * s.z
		stars.set_instance_transform(i, Transform3D(Basis.IDENTITY, q))
		_points[i] = transform * q
	_trail_on(dt)
	mat.set_shader_parameter("flap_phase", phase)
	mat.set_shader_parameter("amp_scale", amp)
	mat.set_shader_parameter("glide_arch", arch)
	mat.set_shader_parameter("lean", lean)
	mat.set_shader_parameter("boost", 1.0 + 0.5 * glow_up)
	ribbon_mat.set_shader_parameter("boost", 1.0 + 0.4 * glow_up)
	star_mat.set_shader_parameter("clock", clock)
	star_mat.set_shader_parameter("breathe", 0.3 if less_motion else 1.0)
	for q in [mat, ribbon_mat]:
		q.set_shader_parameter("clock", clock if not less_motion else clock * 0.4)
		q.set_shader_parameter("glow_scale", place.glow)
	star_mat.set_shader_parameter("strength", 0.95 * lerpf(0.55, 1.0, (place.glow - 0.45) / 0.55))
	place.mark(p.pos)
	# 翼面开始下压：一声玻璃铃，和一点点几乎感觉不到的震动
	var beat := sin(phase - 0.6)
	if _beat > 0.0 and beat <= 0.0:
		beats += 1
		place.ear.glass(position, [_rng.randi() % GLASS], 0.55)
		var m: Node = place.m
		if m.calm.rumble and m.pad_active and m.pad_id >= 0:
			Input.start_joy_vibration(m.pad_id, 0.04, 0.0, 0.08)
	_beat = beat
	_call_in -= dt
	if _call_in <= 0.0:
		_call_in = _rng.randf_range(7.5, 13.0) + 4.0
		calls += 1
		place.ear.deep(position, 0.7)


func _trail_on(dt: float) -> void:
	for i in _path.size():
		_path[i].w += dt
	_path_t += dt
	var fresh := _path_t >= EVERY
	if fresh:
		_path_t = fmod(_path_t, EVERY)
	for k in RIBBONS:
		var at := _tip(k)
		var first := k * NODES
		if fresh:
			for i in range(NODES - 1, 1, -1):
				_path[first + i] = _path[first + i - 1]
			_path[first + 1] = Vector4(at.x, at.y, at.z, _path_t)
		_path[first] = Vector4(at.x, at.y, at.z, 0.0)
	if fresh or _guide.is_empty():
		for i in 10:
			var a := _path[i * 2]
			var b := _path[NODES + i * 2]
			_guide[i] = Vector3(a.x + b.x, a.y + b.y, a.z + b.z) * 0.5
	ribbon_mat.set_shader_parameter("path", _path)
