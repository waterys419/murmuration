extends "res://flock.gd"
## A murmuration of fire. These are the same birds with the same rules as over the marsh: each one only
## watches a handful of neighbours. Only their gathering place is different. It follows the way you
## flew, so the swarm streams after you through the streets, and turns and folds when you stay.
## The birds think in bigger metres than ours: SHRINK of theirs make one of ours.

const SHRINK := 0.5
const SPARKS := 5  # drawn for each bird
const EYE := 45.0  # how high in their own metres you always are

const CARRY := 0.62  # how much of your own flying they get for nothing, like leaves in the same wind

var base := Vector3.ZERO  # where their nought is in our metres. y is the height that EYE stands for
var _k := 0
var node: MultiMeshInstance3D
var mat := ShaderMaterial.new()
var way := PackedVector3Array()  # where you were, every so often, the newest last
var want := 0  # how many there should be
var most := 2600
var head := Vector3.ZERO  # in our metres
var head_v := Vector3.ZERO
var tight := 0.0  # the big breath in, 0 to 1
var tail := 0.0  # 1: they fly behind the firehawk as a long tail
var mold := 0.0  # 1: they pull together into his shape
var shape := PackedVector3Array()  # and here is that shape, in our metres
var _turn_t := 4.0
var _born := 0


func _init() -> void:
	super()
	rng.seed = 90909
	mm.mesh = _spark_mesh()
	n = 0
	mm.visible_instance_count = 0
	restless = 1.25


func _spark_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var u2 := PackedVector2Array()
	for k in SPARKS:
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(Vector3(q.x - 0.5, q.y - 0.5, 0))
			uv.append(q)
			u2.append(Vector2(fmod(k * 0.377 + 0.13, 1.0), k))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = u2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func build(parent: Node3D) -> void:
	mat.shader = preload("res://shaders/lot_spark.gdshader")
	mat.render_priority = 5
	mat.set_shader_parameter("shrink", SHRINK)
	node = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


func inside(p: Vector3) -> Vector3:
	return Vector3((p.x - base.x) / SHRINK, (p.y - base.y) / SHRINK + EYE, (p.z - base.z) / SHRINK)


func outside(p: Vector3) -> Vector3:
	return Vector3(p.x * SHRINK + base.x, (p.y - EYE) * SHRINK + base.y, p.z * SHRINK + base.z)


func bird(i: int) -> Vector3:
	return outside(Vector3(px[i], py[i], pz[i]))


# Begin again with a single spark here.
func place(p: Vector3, v: Vector3) -> void:
	n = 0
	want = 0
	base = p
	head = p
	head_v = v
	way = PackedVector3Array()
	for k in 30:
		way.append(p)
	for k in NB:
		btx[k] = 0.0; bty[k] = EYE; btz[k] = 0.0
	waves.clear()
	org = Vector3.ZERO
	center = inside(p)
	_apply()


# New sparks come out of the fire, wherever it is, and fly in to join the others.
func grow(count: int, from: Array[Vector3]) -> void:
	want = clampi(count, 0, most)
	if want > n:
		var add := mini(want - n, 46)
		for k in add:
			var i := n + k
			var p := head + Vector3(rng.randfn(), rng.randfn() * 0.5, rng.randfn()) * 0.8
			if not from.is_empty():
				p = from[rng.randi() % from.size()] + Vector3(rng.randf() - 0.5, rng.randf(), rng.randf() - 0.5) * 2.0
			var q := inside(p)
			px[i] = q.x; py[i] = q.y; pz[i] = q.z
			vx[i] = rng.randfn() * 5.0; vy[i] = rng.randf_range(8.0, 16.0); vz[i] = rng.randfn() * 5.0
			landed[i] = 0
			bank[i] = 0.0
			_born += 1
		n += add
	elif want < n:
		n = maxi(want, n - 60)
	mm.visible_instance_count = n


func set_count(_m: int) -> void:
	pass  # how many there are is up to the fire


func fly(dt: float) -> void:
	# the whole swarm is carried along when you rise or sink, as if in a rising air
	base.y = lerpf(base.y, head.y, minf(dt * 5.0, 1.0))
	base += Vector3(head_v.x, 0, head_v.z) * dt * CARRY
	ctrl = -1
	ctrl_pos = inside(head)
	ctrl_vel = Vector3(head_v.x * (1.0 - CARRY), head_v.y, head_v.z * (1.0 - CARRY)) / SHRINK
	org = Vector3(ctrl_pos.x, 0, ctrl_pos.z)
	if way.is_empty() or way[-1].distance_to(head) > 1.2:
		way.append(head)
		if way.size() > 60:
			way = way.slice(way.size() - 40)
	roost_c = Vector3(0, inside(Vector3(0, ground_y, 0)).y - 1.0, 0)
	floor_h = 0.5
	breath = tight * 9.0
	var speed := ctrl_vel.length()
	# whoever has fallen behind hurries
	var behind := maxf(center.distance_to(ctrl_pos) * SHRINK - 5.0, 0.0)
	hurry = clampf(speed * 1.12 / lerpf(10.5, 15.5, restless), 1.10, 3.6) + minf(behind * 0.10, 2.2)
	if n > 0:
		step(dt)
		_keep(dt)
	if tight > 0.0:
		_pull(dt)
	if mold > 0.0 and not shape.is_empty():
		_mold(dt)
	if tail > 0.0 and mold < 0.5:
		_string(dt)
	_apply()


var ground_y := 0.0

func _apply() -> void:
	if node:
		node.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * SHRINK), base - Vector3(0, EYE * SHRINK, 0))


# Nobody strays far. A fifth of them look round for you at a time, and those too far out turn back.
func _keep(dt: float) -> void:
	var c := inside(head)
	var r := reach() / SHRINK
	_k = (_k + 1) % 5
	for i in range(_k, n, 5):
		var dx := c.x - px[i]
		var dy := c.y - py[i]
		var dz := c.z - pz[i]
		var d := sqrt(dx * dx + dy * dy * 1.7 + dz * dz)
		if d > r:
			var f := minf((d - r) * 2.4, 90.0) * dt * 5.0 / d
			vx[i] += dx * f
			vy[i] += dy * f
			vz[i] += dz * f


# How wide the swarm likes to be, in our metres.
func reach() -> float:
	return lerpf(2.5 + 7.5 * sqrt(float(n) / most) + head_v.length() * 0.12, 5.0 + head_v.length() * 1.15, tail)


# Everyone in, close round you.
func _pull(dt: float) -> void:
	var c := inside(head)
	var k := minf(dt * 9.0 * tight, 1.0)
	for i in n:
		var dx := c.x - px[i]
		var dy := c.y - py[i]
		var dz := c.z - pz[i]
		# round and round, closer and closer
		vx[i] = lerpf(vx[i], dx * 4.5 - dz * 2.4 + ctrl_vel.x, k)
		vy[i] = lerpf(vy[i], dy * 4.5 + ctrl_vel.y, k)
		vz[i] = lerpf(vz[i], dz * 4.5 + dx * 2.4 + ctrl_vel.z, k)


# Each one to its own feather.
func _mold(dt: float) -> void:
	var k := minf(dt * 8.0 * mold, 1.0)
	var m := shape.size()
	for i in n:
		var c := inside(shape[i % m])
		vx[i] = lerpf(vx[i], (c.x - px[i]) * 6.0 + ctrl_vel.x, k)
		vy[i] = lerpf(vy[i], (c.y - py[i]) * 6.0 + ctrl_vel.y, k)
		vz[i] = lerpf(vz[i], (c.z - pz[i]) * 6.0 + ctrl_vel.z, k)


# Behind the hawk: one after the other along the way he came, the last ones wide and loose. They still
# fly by their own rules; this only keeps the row.
func _string(dt: float) -> void:
	var far := clampf(head_v.length() * 1.15, 9.0, 36.0)
	var line := PackedVector3Array()
	var k := way.size() - 1
	var p := head
	var run := 0.0
	for b in 25:
		var goal := 2.0 + far * b / 24.0
		while k >= 0 and run + p.distance_to(way[k]) < goal:
			run += p.distance_to(way[k])
			p = way[k]
			k -= 1
		line.append(inside(p.move_toward(way[k], goal - run) if k >= 0 else p))
	var f := minf(dt * 5.5 * tail, 1.0)
	var vel := ctrl_vel
	for i in n:
		var u := fmod(i * 0.6180339, 1.0)
		u *= u * 0.4 + 0.6
		var x := u * 23.99
		var j := int(x)
		var c := line[j].lerp(line[j + 1], x - j)
		var loose := 0.6 + 6.0 * u
		var a := i * 2.39996 + t * (1.1 + u)
		var r := loose * sqrt(fmod(i * 0.7548777, 1.0))
		vx[i] = lerpf(vx[i], (c.x + cos(a) * r - px[i]) * 5.0 + vel.x, f)
		vy[i] = lerpf(vy[i], (c.y + sin(a) * r * 0.8 - py[i]) * 5.0 + vel.y, f)
		vz[i] = lerpf(vz[i], (c.z + sin(a * 0.7) * r - pz[i]) * 5.0 + vel.z, f)


# And out again, in a ring.
func burst(speed: float) -> void:
	var c := inside(head)
	for i in n:
		var a := rng.randf() * TAU
		var d := Vector2(px[i] - c.x, pz[i] - c.z)
		if d.length() > 0.5:
			a = d.angle()
		var s := speed / SHRINK * rng.randf_range(0.75, 1.1)
		vx[i] = cos(a) * s
		vz[i] = sin(a) * s
		vy[i] = rng.randf_range(-1.5, 5.0)
	add_wave(c)


# The gathering places lie along the way you came: the first birds fly with you, the last ones where
# you were a moment ago.
func _update_target(dt: float) -> void:
	_turn_t -= dt
	if _turn_t <= 0.0:
		_turn_t = rng.randf_range(3.0, 7.0)
		swirl_goal = rng.randf_range(5.0, 11.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	swirl = lerpf(swirl, swirl_goal, minf(dt * 0.9, 1.0))
	lag = 1.0  # keeps them closer together than over the marsh
	var speed := head_v.length()
	var far := clampf(speed * 0.6, 1.0, 11.0) * pow(float(n) / most, 0.4) * (1.0 - tight)
	far = lerpf(far, clampf(speed * 1.25, 5.0, 38.0), tail)
	# the first of them are ahead of you, the last a little behind
	var ahead := head + (head_v.normalized() * lerpf(far * 0.7, -2.0, tail) if speed > 0.5 else Vector3.ZERO)
	var k := way.size() - 1
	var p := ahead
	var run := 0.0
	for b in NB:
		var goal := far * b / (NB - 1.0)
		while k >= 0 and run + p.distance_to(way[k]) < goal:
			run += p.distance_to(way[k])
			p = way[k]
			k -= 1
		var at := p
		if k >= 0 and goal > run:
			at = p.move_toward(way[k], goal - run)
		# when you stay, they turn over your head
		at.y += (1.0 - clampf(speed / 8.0, 0.0, 1.0)) * 1.5 * b / NB
		var q := inside(at)
		var f := minf(dt * 9.0, 1.0)
		btx[b] = lerpf(btx[b], q.x, f)
		bty[b] = lerpf(bty[b], q.y, f)
		btz[b] = lerpf(btz[b], q.z, f)
	target = Vector3(btx[0], bty[0], btz[0])
	imp_t -= dt
	imp_next -= dt
	if imp_next <= 0.0 and n > 0:
		imp_next = rng.randf_range(0.8, 2.6)
		var j := rng.randi_range(0, n - 1)
		imp_pos = Vector3(px[j], py[j], pz[j])
		imp_t = 0.7
		imp_sign = 1.0 if rng.randf() < 0.5 else -1.0
