extends RefCounted
## Something lives in the mountain lake. By day it is hardly there; at dusk you may see it move.
## It likes birds: it drifts along under the flock, and it comes to anyone who flies low over the
## water and stays a while. Once it trusts you it swims ahead and waits. The rest is for you to find.
##
## One MultiMesh and one shader: the lights follow the path of the first one, so it costs almost nothing.

const COUNT := 340
const POINTS := 64
const STEP := 0.72      # metres between two points of the path
const REACH := 200.0    # it never comes nearer to the shore than this, seen from the middle
const ISLAND := Vector2(70, -60)
const ISLAND_R := 46.0
const LOW := 11.0       # you have to fly lower than this
const NEAR := 75.0      # and be about this close
const WARM := 16.0      # seconds at your side before it trusts you
const RING_R := 7.0
const WAIT := 50.0      # how long it waits for you
const SAY := "the lake has a flock of its own"
const TUNE := [293.66, 440.0, 493.88, 587.33, 739.99, 880.0]
const LakeBirds := preload("res://lake_birds.gd")

enum { WANDER, FOLLOW, RING, BLOOM }

var m: Node3D
var node := MultiMeshInstance3D.new()
var mat := ShaderMaterial.new()
var birds := LakeBirds.new()
var state := WANDER
var trail := PackedVector2Array()
var since := 0.0
var at := Vector2(-40, 60)
var heading := 0.6
var speed := 4.0
var trust := 0.0
var spread := 3.4
var level := 0.0
var bloom := 0.0
var heart := Vector2.ZERO
var t := 0.0       # time in this state
var rest := 0.0    # a pause before it will wait for you again
var found := 0     # how often you found it
var _tune_i := 0
var _clock := 0.0


func build(main: Node3D) -> void:
	m = main
	mat.shader = preload("res://shaders/lake_light.gdshader")
	mat.render_priority = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.9, 2.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = COUNT
	for i in COUNT:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(pow(rng.randf(), 1.15), clampf(rng.randfn() * 0.5, -1.3, 1.3), rng.randf(), rng.randf_range(0.5, 1.0)))
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-260, -1, -260), Vector3(520, 3, 520))
	node.visible = false
	m.add_child(node)
	birds.build(m)
	for i in POINTS:
		trail.append(at - Vector2(sin(heading), cos(heading)) * STEP * i)


func leave() -> void:
	node.visible = false
	birds.stop()
	state = WANDER
	trust = 0.0
	bloom = 0.0
	level = 0.0
	rest = 0.0
	t = 0.0


func _go(next: int) -> void:
	state = next
	t = 0.0


## Is someone flying low over the water, and how far away?
func _visitor() -> float:
	var p: RefCounted = m.pilot
	if p.mode == m.Pilot.NONE or p.pos.y > LOW or not _open(Vector2(p.pos.x, p.pos.z), 30.0):
		return INF
	return at.distance_to(Vector2(p.pos.x, p.pos.z))


func _open(q: Vector2, more := 0.0) -> bool:
	return q.length() < REACH + more and q.distance_to(ISLAND) > ISLAND_R - more * 0.3


## The nearest open water to a place.
func _inside(q: Vector2) -> Vector2:
	if q.distance_to(ISLAND) < ISLAND_R + 8.0:
		q = ISLAND + (q - ISLAND + Vector2(-0.01, 0.01)).normalized() * (ISLAND_R + 8.0)
	return q.limit_length(REACH - 12.0)


func step(dt: float) -> void:
	if m.place != m.LAKE:
		if node.visible:
			leave()
		return
	node.visible = true
	var calm: bool = m.calm.less_motion
	_clock += dt * (0.6 if calm else 1.0)
	t += dt
	rest = maxf(rest - dt, 0.0)
	var p: RefCounted = m.pilot
	var you := Vector2(p.pos.x, p.pos.z)
	var far := _visitor()
	trust = clampf(trust + (dt / WARM if far < 32.0 else -dt / 70.0), 0.0, 1.0)
	var goal := at
	var want := 4.0
	var turn := 0.9
	match state:
		WANDER:
			# under the flock, as if it were the flock's own reflection
			var c: Vector3 = m.flock.center
			goal = _inside(Vector2(c.x, c.z) + Vector2(sin(_clock * 0.11), cos(_clock * 0.083)) * 38.0)
			want = 4.5
			if far < NEAR:
				_go(FOLLOW)
		FOLLOW:
			var f: Vector3 = p.forward()
			goal = _inside(you + Vector2(f.x, f.z) * (16.0 + 5.0 * sin(_clock * 0.5)) + Vector2(-f.z, f.x) * 5.0 * sin(_clock * 0.37))
			want = clampf(at.distance_to(goal) * 0.9, 6.0, 30.0)
			turn = 2.0
			if far > NEAR * 1.5:
				if t > 4.0:
					_go(WANDER)
			elif trust >= 1.0 and rest <= 0.0:
				# far enough ahead that you see it happen, never behind an island or on land
				heart = _inside(you + Vector2(f.x, f.z) * 58.0)
				_tune_i = 0
				_go(RING)
		RING:
			# round and round one spot; each half turn rings one quiet note
			var a := (at - heart).angle() + 0.75
			goal = heart + Vector2.from_angle(a) * RING_R
			want = clampf(at.distance_to(heart) - RING_R, 7.5, 34.0)
			turn = 5.0
			if at.distance_to(heart) < RING_R * 1.5 and t > 2.6 * (_tune_i + 1) and _tune_i < 3:
				m.sound.note(TUNE[_tune_i], 0.5)
				_tune_i += 1
			if p.mode != m.Pilot.NONE and p.pos.y < LOW * 2.0 and you.distance_to(heart) < RING_R + 3.0 and at.distance_to(heart) < RING_R * 1.6:
				found += 1
				_tune_i = 0
				if found == 1 or found % 4 == 0:
					m._say(SAY, 2.0)
				_go(BLOOM)
				birds.start(heart, calm)
			elif t > WAIT:
				trust = 0.5
				rest = 30.0
				_go(WANDER)
		BLOOM:
			var a := (at - heart).angle() + 0.75
			goal = heart + Vector2.from_angle(a) * RING_R
			want = 7.5
			turn = 5.0
			if _tune_i < TUNE.size() and t > 0.1 + 0.42 * _tune_i:
				m.sound.note(TUNE[_tune_i], 0.9)
				_tune_i += 1
			if t > 9.0:
				rest = 75.0
				trust = 0.6
				_go(FOLLOW)
	var open := 0.0
	if state == BLOOM:
		open = smoothstep(0.0, 2.2, t) * (1.0 - smoothstep(4.5, 9.0, t)) * (0.45 if calm else 1.0)
	bloom = open
	birds.step(dt, calm)
	_swim(goal, want, turn, dt)
	var wide := 3.6
	if state == FOLLOW:
		wide = lerpf(3.2, 2.2, trust)
	elif state == RING or state == BLOOM:
		wide = 1.3
	spread = lerpf(spread, wide, 1.0 - exp(-dt * 0.8))
	# hardly there in the sun, clear at dusk and at night
	var dark: float = 0.0
	if m.shore_mat.get_shader_parameter("dusk") != null:
		dark = clampf(m.shore_mat.get_shader_parameter("dusk"), 0.0, 1.0)
	level = lerpf(level, lerpf(0.34, 1.0, dark) * lerpf(0.55, 1.15, maxf(trust, bloom)), 1.0 - exp(-dt * 0.7))
	mat.set_shader_parameter("trail", trail)
	mat.set_shader_parameter("since", clampf(since / STEP, 0.0, 1.0))
	mat.set_shader_parameter("clock", _clock)
	mat.set_shader_parameter("spread", spread)
	mat.set_shader_parameter("trust", maxf(trust, bloom))
	mat.set_shader_parameter("level", level)
	mat.set_shader_parameter("still", 1.0 if calm else 0.0)
	mat.set_shader_parameter("bloom", bloom)
	mat.set_shader_parameter("heart", heart)


func _swim(goal: Vector2, want: float, turn: float, dt: float) -> void:
	var to := goal - at
	if to.length() > 0.5:
		heading += clampf(wrapf(atan2(to.x, to.y) - heading, -PI, PI), -turn * dt, turn * dt)
	speed = lerpf(speed, want, 1.0 - exp(-dt * 1.2))
	var left := speed * minf(dt, 0.1)
	while left > 0.0:
		var go := minf(left, STEP - since)
		var next := at + Vector2(sin(heading), cos(heading)) * go
		at = next if _open(next, 4.0) else _inside(next).lerp(at, 0.9)
		since += go
		left -= go
		if since >= STEP - 0.0001:
			trail.insert(1, at)
			trail.resize(POINTS)
			since = 0.0
	trail[0] = at
