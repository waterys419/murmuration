extends Node3D
## How The Horse With No Name moves. He has weight: he takes time to gather speed, to turn and to
## stop. Every hoof that is on the ground stays exactly where it landed until it lifts again; the
## legs are bent to reach it. All of it is worked out here, in the town's own metres.

const Horse := preload("res://horse.gd")
const LEGS := Horse.LEGS

# how fast each gait is, in metres a second
const Edge := preload("res://edge.gd")
const WALK := 1.7
const TROT := 3.9
const GALLOP := 10.4
const BACK := 0.9
const GRAVITY := 9.8
# for speeds [stand, walk, trot, canter, gallop]: strides a second, how long a hoof stays down, how
# high it lifts, and when in the stride each leg lands (left hind, left fore, right hind, right fore)
const AT := [0.0, 1.7, 3.9, 6.6, 10.4]
const BEAT := [0.72, 0.93, 1.36, 1.66, 2.08]
const DOWN := [0.70, 0.63, 0.45, 0.35, 0.245]
const LIFT := [0.07, 0.10, 0.17, 0.22, 0.26]
const LAND := [[0.0, 0.25, 0.5, 0.75], [0.0, 0.25, 0.5, 0.75], [0.0, 0.5, 0.5, 1.0], [0.0, 0.36, 0.32, 0.64], [0.0, 0.43, 0.13, 0.57]]

var skel := Skeleton3D.new()
var skin_node := MeshInstance3D.new()
var town: RefCounted  # what he stands on and cannot walk through: floor_at(x, z), push_out(p, r, y)

# where he is
var pos := Vector3.ZERO
var yaw := 0.0
var speed := 0.0
var edge := Edge.new()
var fence := INF  # how far from the middle of the town he may go, in metres
var turn := 0.0  # how fast he is turning, radians a second, left is positive
var vy := 0.0
var in_air := false
var air_y := 0.0
var accel := 0.0

# what he is asked to do: go -1 (back) to 1, pace 0 walk, 1 trot, 2 gallop, steer -1 left to 1 right
var go := 0.0
var pace := 1
var steer := 0.0
var graze := 0.0  # 0 head up, 1 nose to the ground
var look := 0.0  # where he turns his head by himself

var stride := 0.0  # where in the stride he is
var landing_at := [0.0, 0.25, 0.5, 0.75]
var legs: Array[Dictionary] = []
var rear_t := -1.0
var rear_k := 0.0
var jump_t := -1.0
var jump_from := 0.0
var jump_up := 0.0
var free_k := 0.0  # 1 while his legs are his own, in the air or rearing
var steps: Array = []  # hooves that came down since last asked: [place, how hard, on wood]
var slip := 0.0  # the furthest a planted hoof ever moved, for the self test
var stretch := 0.0  # how far short of its hoof a leg ever came, for the self test

var _t := 0.0
var _base := 0.0
var _slope := 0.0
var _sink := 0.0
var _sink_v := 0.0
var _pitch := 0.0
var _bob := 0.0
var _lean := 0.0
var _neck := 0.0
var _bend := 0.0
var _flex := 0.0
var _tail_x := Vector4.ZERO
var _tail_y := Vector4.ZERO
var _ear := Vector2.ZERO
var _ear_goal := Vector2.ZERO
var _ear_wait := 1.0
var _swish := 0.0
var _blink_wait := 3.0
var _blink_t := 9.0
var _swish_wait := 3.0
var _speed_soft := 0.0
var _rest: Array[Transform3D] = []
var _legs_len := []
var rng := RandomNumberGenerator.new()


func build(mat: Material) -> void:
	rng.seed = 41
	var mesh: Mesh = load("res://horse.res")
	add_child(skel)
	for b in Horse.BONES:
		skel.add_bone("b%d" % b)
		var r := _leg_rest(b) if b >= LEGS and b < Horse.EAR_L else Transform3D(Basis.IDENTITY, Horse.joint(b))
		_rest.append(r)
		skel.set_bone_rest(b, r)
	skin_node.mesh = mesh
	skin_node.material_override = mat
	skel.add_child(skin_node)
	skin_node.skeleton = NodePath("..")
	skin_node.skin = skel.create_skin_from_rest_transforms()
	skin_node.custom_aabb = AABB(Vector3(-2.5, -1.0, -3.0), Vector3(5, 5, 6))
	for leg in 4:
		var line: Array = Horse.FORE if leg % 2 == 1 else Horse.HIND
		_legs_len.append([line[0].distance_to(line[1]), line[1].distance_to(line[2]), line[2].distance_to(line[3])])
		legs.append({"foot": Vector3.ZERO, "from": Vector3.ZERO, "down": true, "swing": 0.0, "stay": false, "load": 0.0, "toe": Vector3.ZERO, "roll": 0.0})
	put(Vector3.ZERO, 0.0)


func _leg_rest(b: int) -> Transform3D:
	var leg := (b - LEGS) / 4
	var k := (b - LEGS) % 4
	var line: Array = Horse.FORE if leg % 2 == 1 else Horse.HIND
	var a := Horse.at(line[k], Horse.leg_x(leg))
	return Transform3D(_along(Horse.at(line[k + 1], Horse.leg_x(leg)) - a, Vector3.RIGHT), a)


# A frame whose Y runs along a bone and whose X stays to his right.
func _along(d: Vector3, right: Vector3) -> Basis:
	var y := d.normalized()
	var x := (right - y * right.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


# Stand him square at a place.
func put(at: Vector3, heading: float) -> void:
	pos = Vector3(at.x, 0, at.z)
	yaw = heading
	speed = 0.0
	turn = 0.0
	in_air = false
	rear_t = -1.0
	rear_k = 0.0
	jump_t = -1.0
	free_k = 0.0
	accel = 0.0
	_speed_soft = 0.0
	_pitch = 0.0
	_lean = 0.0
	_sink = 0.0
	_sink_v = 0.0
	stride = 0.0
	_base = _floor(pos).x
	pos.y = _base
	for leg in 4:
		var l := legs[leg]
		l.foot = _home(leg, pos, yaw)
		l.toe = l.foot
		l.down = true
		l.stay = true
	_pose(0.0)


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func _floor(p: Vector3) -> Vector2:
	return town.floor_at(p.x, p.z) if town else Vector2.ZERO


# Where a hoof rests when he stands at p facing h.
func _home(leg: int, p: Vector3, h: float) -> Vector3:
	var line: Array = Horse.FORE if leg % 2 == 1 else Horse.HIND
	var o := Horse.at(Vector2(line[4].x, 0), Horse.leg_x(leg) * 0.9)
	var q := p + o.rotated(Vector3.UP, h)
	q.y = _floor(q).x
	return q


func can_rear() -> bool:
	return not in_air and rear_t < 0.0 and jump_t < 0.0


func rear() -> void:
	if can_rear():
		rear_t = 0.0


func jump() -> void:
	if can_rear():
		jump_t = 0.0


func _table(row: Array, v: float) -> float:
	for i in range(1, AT.size()):
		if v <= AT[i]:
			return lerpf(row[i - 1], row[i], (v - AT[i - 1]) / (AT[i] - AT[i - 1]))
	return row[-1]


# ---------------------------------------------------------------- one moment

func step(dt: float) -> void:
	_t += dt
	_drive(dt)
	_walk_on(dt)
	_pose(dt)


func _drive(dt: float) -> void:
	# speed: he leans into it, and he needs room to stop
	var want := 0.0
	if go > 0.05:
		want = [WALK, TROT, GALLOP][pace] * go
	elif go < -0.05:
		want = 0.0 if speed > 0.25 else go * BACK
	if rear_t >= 0.0:
		want = 0.0
	var rate := 0.0
	if go < -0.05 and speed > 0.0:
		rate = 5.2  # sitting back on his haunches
	elif want > speed:
		rate = lerpf(1.7, 3.4, smoothstep(0.5, 4.0, speed)) * (1.0 - 0.45 * smoothstep(7.0, GALLOP, speed))
	else:
		rate = 1.5 + 0.12 * speed
		if want <= 0.0 and speed < 1.2:
			rate = 1.0
	if in_air:
		rate = 0.0
	if rear_t >= 0.0:
		rate = 6.0
	accel = move_toward(accel, clampf((want - speed) * 4.0, -rate, rate), dt * 9.0)
	if rate == 0.0:
		accel = 0.0
	speed += accel * dt
	if absf(speed - want) < 0.02 and absf(accel) < 0.4:
		speed = want
		accel = 0.0
	_speed_soft = lerpf(_speed_soft, speed, minf(dt * 5.0, 1.0))
	# turning: tight when slow, wide when fast
	var v := absf(speed)
	var most := minf(lerpf(0.85, 1.55, smoothstep(0.0, 1.6, v)), 6.4 / maxf(v, 0.1))
	if in_air or rear_t >= 0.0:
		most *= 0.15
	var goal := -clampf(steer, -1.0, 1.0) * most * (-1.0 if speed < -0.1 else 1.0)
	if town:
		# at the edge of the prairie he comes round by himself, and slows if he is not round in time
		var c: Vector3 = pos - town.MIDDLE
		var way := yaw if speed >= 0.0 else yaw + PI
		goal = edge.turn(c.x, c.z, way, v, fence, goal, 1.0)
		var room := Edge.soften(c.x, c.z, forward() * speed, fence).length()
		if room < v * 0.999:
			speed = signf(speed) * maxf(room, 0.12)
	turn = lerpf(turn, goal, minf(dt * lerpf(3.2, 2.4, smoothstep(2.0, 9.0, v)), 1.0))
	yaw = wrapf(yaw + turn * dt, -PI, PI)
	var old := pos
	pos += forward() * speed * dt
	if town:
		# three round bodies: his chest, his haunches and his belly
		var y := air_y if in_air else 0.0
		for f: float in [0.62, -0.62, 0.0]:
			var c := pos + forward() * f
			var out: Vector3 = town.push_out(c, 0.46, y)
			pos += Vector3(out.x - c.x, 0, out.z - c.z)
		var moved := (pos - old) * Vector3(1, 0, 1)
		if dt > 0.0 and speed > 0.3:
			var real := moved.dot(forward()) / dt
			if real < speed * 0.8:
				speed = move_toward(speed, maxf(real, 0.0), dt * 14.0)


func _walk_on(dt: float) -> void:
	var v := absf(speed)
	var beat := _table(BEAT, v)
	var down := _table(DOWN, v)
	for i in 4:
		# the order of the hooves changes over a stride or so, never at once
		var row := []
		for k in AT.size():
			row.append(LAND[k][i])
		landing_at[i] = move_toward(landing_at[i], _table(row, v), dt * 0.55)
	if rear_t >= 0.0:
		_rear(dt)
	elif jump_t >= 0.0 or in_air:
		_leap(dt)
	free_k = move_toward(free_k, 0.0, dt * 3.0) if rear_t < 0.0 and not in_air else free_k
	if in_air:
		return
	stride = fposmod(stride + beat * dt * (-1.0 if speed < -0.05 else 1.0), 1.0)
	var vel := forward() * speed
	for i in 4:
		var l := legs[i]
		var fore := i % 2 == 1
		if fore and rear_k > 0.02:
			l.down = false
			l.stay = false
			continue
		var p := fposmod(stride - landing_at[i], 1.0)
		if speed < -0.05:
			p = fposmod(down - p, 1.0)  # walking back: the same dance, the other way round
		var hurt := false
		if l.down and v > 0.4:
			hurt = _overreach(i) > 0.0  # he would have to slide it, so he picks it up early
		if l.down:
			var early := hurt and p > down * 0.45
			if p >= down or early:
				# lift only if there is somewhere to go
				var home := _home(i, pos, yaw)
				var idle_ := v < 0.22 and absf(turn) < 0.12
				if idle_ and l.foot.distance_to(home) < 0.075:
					l.stay = true
				else:
					l.stay = false
					l.down = false
					l.from = l.toe
					l.begun = p
				if l.stay:
					l.load = lerpf(l.load, 0.4, minf(dt * 5.0, 1.0))
					continue
		if l.down:
			var s := p / down
			l.swing = 0.0
			l.phase = s
			l.load = lerpf(l.load, sin(clampf(s, 0.0, 1.0) * PI), minf(dt * 20.0, 1.0))
			continue
		var begun: float = l.get("begun", down)
		if p < down * 0.5 and begun > p:
			_set_down(i, v)
			continue
		var u := clampf((p - begun) / maxf(1.0 - begun, 0.05), 0.0, 1.0)
		l.swing = u
		l.phase = 0.0
		l.load = lerpf(l.load, 0.0, minf(dt * 20.0, 1.0))
		# where he will be when it lands, and half a step further
		var left := (1.0 - u) * (1.0 - begun) / maxf(beat, 0.1)
		var ahead := left + down / maxf(beat, 0.1) * (0.46 if fore else 0.5)
		var then_yaw := yaw + turn * ahead * 0.8
		var goal := _home(i, pos + vel.rotated(Vector3.UP, turn * ahead * 0.4) * ahead, then_yaw)
		l.goal = goal
		var e := u * u * (3.0 - 2.0 * u)
		e = lerpf(e, u, 0.35)
		var at: Vector3 = l.from.lerp(goal, e)
		var up := sin(pow(u, 0.82) * PI) * _table(LIFT, v) * (1.0 if fore else 0.8)
		at.y += up
		l.toe = at


func _set_down(i: int, v: float) -> void:
	var l := legs[i]
	l.down = true
	l.stay = false
	l.swing = 0.0
	l.phase = 0.0
	l.foot = l.toe
	var f := _floor(l.foot)
	l.foot.y = f.x
	l.toe = l.foot
	steps.append([l.foot, clampf(0.25 + v * 0.085, 0.0, 1.0), f.y > 0.5])


# How much further than its leg can reach a planted hoof is.
func _overreach(i: int) -> float:
	var hip := _hip(i)
	var n: Array = _legs_len[i]
	return hip.distance_to(legs[i].foot) - (n[0] + n[1] + n[2] + 0.13)


func _hip(i: int) -> Vector3:
	var bone := LEGS + i * 4
	return _now[bone].origin if _now.size() > bone else Horse.joint(bone)


# ---------------------------------------------------------------- rearing and jumping

func _rear(dt: float) -> void:
	rear_t += dt
	# up, a moment of pawing, and down again
	rear_k = smoothstep(0.12, 0.95, rear_t) * (1.0 - smoothstep(1.75, 2.5, rear_t))
	free_k = smoothstep(0.0, 0.25, rear_k)
	if rear_t > 2.5:
		rear_t = -1.0
		rear_k = 0.0
		for i in [LF, RF]:
			var l := legs[i]
			l.foot = _home(i, pos, yaw)
			l.toe = l.foot
			l.down = true
			steps.append([l.foot, 0.9, _floor(l.foot).y > 0.5])
		_sink_v -= 0.9


const LF := Horse.LF
const RF := Horse.RF


func _leap(dt: float) -> void:
	if not in_air:
		jump_t += dt
		if jump_t > 0.2:
			# off the ground: higher with more speed, but he can hop from standing too
			in_air = true
			jump_t = 0.0
			air_y = 0.0
			jump_from = _base
			jump_up = lerpf(3.3, 4.7, smoothstep(0.5, 6.0, speed))
			vy = jump_up
			speed = maxf(speed, 1.4)
			for l in legs:
				l.down = false
				l.stay = false
				l.from = l.toe
		return
	jump_t += dt
	vy -= GRAVITY * dt
	air_y += vy * dt
	free_k = 1.0
	var here := _floor(pos).x
	if vy < 0.0 and jump_from + air_y <= here:
		# down: the forelegs take it first
		in_air = false
		_base = here
		pos.y = here
		jump_t = -1.0
		_sink_v += vy * 0.42
		vy = 0.0
		stride = fposmod(landing_at[LF] + 0.02, 1.0)
		for i in 4:
			var l := legs[i]
			var at := _home(i, pos + forward() * (0.18 if i % 2 == 1 else 0.1) * minf(speed, 3.0) * 0.4, yaw)
			l.foot = at
			l.toe = at
			l.down = true
			l.stay = false
			l.begun = 0.5
			steps.append([at, 1.0 if i % 2 == 1 else 0.8, _floor(at).y > 0.5])


# Where a hoof hangs when it is not on the ground, as if he were standing at zero.
func _hang(i: int) -> Vector2:
	if rear_t >= 0.0:
		var s := 1.0 if i == LF else -1.0
		return Vector2(0.70 + 0.13 * sin(_t * 6.2 * s + s), 0.72 + 0.13 * cos(_t * 6.2 * s + s * 1.4))
	var up := clampf(jump_t / (2.0 * jump_up / GRAVITY), 0.0, 1.0)
	if i % 2 == 1:
		var side := 0.05 if i == LF else -0.03
		var tuck := smoothstep(0.0, 0.28, up) * (1.0 - smoothstep(0.55, 0.95, up))
		return Vector2(0.44, 0.0).lerp(Vector2(0.55, 0.05), smoothstep(0.55, 0.95, up)).lerp(Vector2(0.52 + side, 0.60 + side), tuck)
	var trail := smoothstep(0.0, 0.2, up) * (1.0 - smoothstep(0.35, 0.7, up))
	var gather := smoothstep(0.35, 0.7, up) * (1.0 - smoothstep(0.8, 1.0, up))
	return Vector2(-0.69, 0.02).lerp(Vector2(-1.18, 0.12), trail).lerp(Vector2(-0.60, 0.36), gather)


# ---------------------------------------------------------------- the bones

var _now: Array[Transform3D] = []


func _turn_at(joint: Vector3, b: Basis) -> Transform3D:
	return Transform3D(b, joint - b * joint)


func _pose(dt: float) -> void:
	var v := absf(_speed_soft)
	var ease := func(rate: float) -> float: return minf(dt * rate, 1.0) if dt > 0.0 else 1.0
	# the ground under his fore and hind feet; a step up is climbed, never jumped to
	var f_y := _floor(pos + forward() * 0.45).x
	var h_y := _floor(pos - forward() * 0.65).x
	_base = lerpf(_base, (f_y + h_y) * 0.5, ease.call(7.0))
	_slope = lerpf(_slope, atan2(f_y - h_y, 1.1), ease.call(6.0))
	var trot := smoothstep(2.2, 3.8, v) * (1.0 - smoothstep(4.6, 6.2, v))
	var run := smoothstep(4.6, 7.0, v)
	var amble := smoothstep(0.3, 1.4, v) * (1.0 - smoothstep(2.4, 3.6, v))
	var a := stride * TAU
	var bob := 0.013 * amble * cos(2.0 * a + 0.6) + 0.036 * trot * cos(2.0 * a - 2.7) + 0.062 * run * cos(a - 5.0)
	var rock := 0.012 * amble * sin(a + 0.4) + 0.065 * run * cos(a - 0.7)
	var flex := 0.085 * run * cos(a - 4.7)
	var nod := 0.055 * amble * sin(2.0 * a + 0.8) + 0.085 * run * cos(a - 3.6) + 0.02 * trot * cos(2.0 * a)
	if in_air:
		bob = 0.0
		rock = 0.0
		flex = 0.0
		nod = 0.0
	_bob = lerpf(_bob, bob, ease.call(16.0))
	_flex = lerpf(_flex, flex, ease.call(14.0))
	# a landing is taken up by the legs, then given back
	if dt > 0.0:
		var crouch := -0.10 * smoothstep(0.0, 0.16, jump_t) if jump_t >= 0.0 and not in_air else 0.0
		_sink_v += ((crouch - _sink) * 130.0 - _sink_v * 15.0) * dt
		_sink = clampf(_sink + _sink_v * dt, -0.24, 0.05)
	var tilt := rock + _slope - accel * 0.012 * smoothstep(0.2, 2.0, v)
	if in_air:
		tilt += clampf(vy * 0.062, -0.24, 0.27)
	elif jump_t >= 0.0:
		tilt += 0.13 * smoothstep(0.03, 0.2, jump_t)
	_pitch = lerpf(_pitch, tilt, ease.call(9.0))
	_lean = lerpf(_lean, clampf(turn * v * 0.034, -0.20, 0.20), ease.call(5.0))
	_bend = lerpf(_bend, clampf(turn * 0.16, -0.2, 0.2), ease.call(4.0))
	var breath := sin(_t * 1.7) * 0.0045 * (1.0 - smoothstep(0.0, 2.0, v))

	# his whole body, tipped about the middle; rearing, about his hocks
	var low := -0.035 * run - 0.012 * trot
	var y := (jump_from + air_y if in_air else _base) + _bob + _sink + low + breath
	pos.y = jump_from + air_y if in_air else _base
	var frame := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, _lean), Vector3(pos.x, y, pos.z))
	var body := frame * _turn_at(Vector3(0, 1.0, 0), Basis(Vector3.RIGHT, _pitch))
	if rear_k > 0.0:
		var sway := sin(rear_t * 5.0) * 0.03
		var up := Transform3D(Basis.IDENTITY, Vector3(0, -0.17, 0.16) * rear_k) * _turn_at(Horse.at(Vector2(-0.62, 1.2)), Basis(Vector3.RIGHT, (0.80 + sway) * rear_k))
		body = body * up
	var hips := body * _turn_at(Horse.at(Horse.SPINE), Basis(Vector3.UP, _bend * 0.35) * Basis(Vector3.RIGHT, _flex - 0.10 * rear_k))
	var chest := body * _turn_at(Horse.at(Horse.SPINE), Basis(Vector3.UP, -_bend * 0.35) * Basis(Vector3.RIGHT, -_flex * 0.5))
	_now.resize(Horse.BONES)
	_now[Horse.HIPS] = hips * _rest[Horse.HIPS]
	_now[Horse.CHEST] = chest * _rest[Horse.CHEST]

	# neck and head: long and low at speed, up when he rears, down to the grass when he grazes
	var reach := -0.23 * run - 0.05 * trot + 0.05 * amble + nod - _pitch * 0.55 + 0.12 * rear_k
	if in_air:
		reach -= 0.12
	_neck = lerpf(_neck, reach, ease.call(8.0))
	var g := graze * graze * (3.0 - 2.0 * graze)
	var side := clampf(_bend * 1.5 + look * (1.0 - g * 0.7), -0.9, 0.9)
	var munch := sin(_t * 5.0) * 0.015 * g
	var neck := chest * _turn_at(Horse.at(Horse.NECK_AT), Basis(Vector3.UP, side * 0.35) * Basis(Vector3.RIGHT, _neck * 0.75 - 1.13 * g))
	var crest := neck * _turn_at(Horse.at(Horse.CREST_AT), Basis(Vector3.UP, side * 0.35) * Basis(Vector3.RIGHT, _neck * 0.35 - 0.62 * g))
	var head := crest * _turn_at(Horse.at(Horse.POLL), Basis(Vector3.UP, side * 0.3) * Basis(Vector3.RIGHT, 0.21 * run - _neck * 0.35 + 0.42 * g + munch - 0.25 * rear_k))
	_now[Horse.NECK] = neck * _rest[Horse.NECK]
	_now[Horse.CREST] = crest * _rest[Horse.CREST]
	_now[Horse.HEAD] = head * _rest[Horse.HEAD]
	_ears(dt, head, run)
	_eyes(dt)
	_tail(dt, hips, run, trot)
	for i in 4:
		_leg(i, frame, hips if i % 2 == 0 else chest, dt)
	position = Vector3(pos.x, 0, pos.z)
	for b in Horse.BONES:
		var q := _now[b]
		skel.set_bone_pose_position(b, q.origin - position)
		skel.set_bone_pose_rotation(b, q.basis.get_rotation_quaternion())


# He blinks now and then, and lets his lids sink a little when he dozes with his head down.
func _eyes(dt: float) -> void:
	_blink_wait -= dt
	if _blink_wait <= 0.0:
		_blink_wait = rng.randf_range(2.2, 6.5)
		_blink_t = 0.0
	_blink_t += dt
	if skin_node.material_override is ShaderMaterial:
		(skin_node.material_override as ShaderMaterial).set_shader_parameter("blink", maxf(sin(clampf(_blink_t / 0.26, 0.0, 1.0) * PI), 0.25 * graze))


func _ears(dt: float, head: Transform3D, run: float) -> void:
	_ear_wait -= dt
	if _ear_wait <= 0.0:
		_ear_wait = rng.randf_range(0.8, 3.5)
		_ear_goal = Vector2(rng.randf_range(-0.5, 0.35), rng.randf_range(-0.5, 0.35))
	_ear = _ear.lerp(_ear_goal.lerp(Vector2(-0.75, -0.75), run * 0.7), minf(dt * 9.0, 1.0))
	for k in 2:
		var b := Horse.EAR_L + k
		var s := -1.0 if k == 0 else 1.0
		_now[b] = head * _turn_at(Horse.joint(b), Basis(Vector3.UP, s * _ear[k] * 0.9) * Basis(Vector3.RIGHT, -_ear[k] * 0.3)) * _rest[b]


# Four links, each a little behind the one before it.
func _tail(dt: float, hips: Transform3D, run: float, trot: float) -> void:
	_swish_wait -= dt
	if _swish_wait <= 0.0:
		_swish_wait = rng.randf_range(2.5, 7.0)
		_swish = 1.0
	_swish = move_toward(_swish, 0.0, dt * 0.8)
	var a := stride * TAU
	var still := 1.0 - smoothstep(0.5, 3.0, absf(speed))
	var sway := sin(_t * 1.1) * 0.05 + sin(_swish * PI * 3.0) * 0.42 * _swish * still + turn * 0.10
	# streaming out behind when he runs, held off his quarters when he rears
	var lift := -0.62 * run - 0.16 * trot - 0.06 * sin(a * (2.0 if run < 0.5 else 1.0)) * (run + trot) - 0.10 * rear_k
	if in_air:
		lift -= clampf(vy * 0.05, -0.25, 0.25)
	var chain := hips
	for k in 4:
		var follow := minf(dt * (9.0 - k * 1.7), 1.0)
		_tail_x[k] = lerpf(_tail_x[k], lift * [0.55, 0.62, 0.38, 0.2][k], follow)
		_tail_y[k] = lerpf(_tail_y[k], sway * [0.35, 0.5, 0.6, 0.6][k], follow)
		var b := Horse.TAIL_A + k
		var free := Basis(Vector3.BACK, _tail_y[k]) * Basis(Vector3.RIGHT, _tail_x[k] + (-0.55 * rear_k if k == 0 else 0.0))
		chain = chain * _turn_at(Horse.joint(b), free)
		_now[b] = chain * _rest[b]


# Bend one leg so that its hoof is exactly where it should be.
func _leg(i: int, frame: Transform3D, part: Transform3D, dt: float) -> void:
	var l := legs[i]
	var fore := i % 2 == 1
	var b := LEGS + i * 4
	var line: Array = Horse.FORE if fore else Horse.HIND
	var n: Array = _legs_len[i]
	var x := Horse.leg_x(i)
	var toe: Vector3 = l.foot if l.down else l.toe
	if free_k > 0.0 and not l.down and (in_air or fore):
		var h := _hang(i)
		var hung := (part if fore or in_air else frame) * Horse.at(h, x * 0.95)
		if in_air:
			hung = frame * Horse.at(h, x * 0.95)
		toe = hung if in_air and jump_t > 0.16 else (l.toe as Vector3).lerp(hung, free_k if not in_air else smoothstep(0.0, 0.16, jump_t))
		if not in_air:
			toe = (_home(i, pos, yaw)).lerp(hung, free_k)
	var hip := part * Horse.at(line[0], x)
	# his own up, forward and right at this leg
	var fwd := -frame.basis.z.normalized()
	var up := Vector3.UP
	var right := frame.basis.x.normalized()
	# the shoulder slides on the ribs: it goes some of the way with the hoof
	var reach: float = (toe - hip).dot(fwd) - (float(line[4].x) - float(line[0].x))
	var slide := clampf(reach * (0.24 if fore else 0.10), -0.13, 0.13)
	hip += fwd * slide - up * absf(slide) * 0.15
	# how the hoof is held: flat and loaded, heel up as it leaves, folded back as it swings
	var roll := 0.0
	if l.down:
		var s: float = l.get("phase", 0.5)
		if l.stay:
			s = 0.5
		var pace_k := smoothstep(0.3, 2.0, absf(speed))
		roll = 0.20 * l.load * lerpf(0.2, 1.0, smoothstep(2.0, 9.0, absf(speed))) - 0.85 * smoothstep(0.66, 1.0, s) * pace_k
	else:
		var u: float = l.swing
		roll = -1.35 * sin(pow(u, 0.6) * PI) - 0.75 * (1.0 - smoothstep(0.0, 0.25, u)) + 0.12 * smoothstep(0.8, 1.0, u)
		if in_air or (fore and rear_k > 0.02):
			roll = lerpf(-0.85, 0.1, smoothstep(0.7, 1.0, jump_t / (2.0 * jump_up / GRAVITY)) if in_air else 0.0)
	l.roll = lerpf(l.roll, roll, minf(dt * 26.0, 1.0) if dt > 0.0 else 1.0)
	var foot: Vector2 = line[4] - line[3]
	foot = foot.rotated(l.roll)
	# the hoof turns about its toe, so the toe never leaves its mark
	var fet: Vector3 = toe + up * line[4].y - (fwd * foot.x + up * foot.y)
	# work in the plane through the hip and the fetlock
	var d: Vector3 = fet - hip
	var tilt := atan2(d.dot(right), -d.dot(up))
	var down := (-up * cos(tilt) + right * sin(tilt)).normalized()
	var to := Vector2(d.dot(fwd), -d.dot(down))  # forward, up
	var most: float = (n[1] + n[2]) * 0.9985
	var least := 0.30
	# the top bone swings with the leg and folds as it lifts
	var bind_: Vector2 = line[1] - line[0]
	var angle := atan2(bind_.y, bind_.x)
	var fold := clampf((float(line[0].y) - float(line[3].y) - to.length()) * 1.5, -0.2, 0.9)
	angle += clampf(reach, -0.7, 0.7) * (0.62 if fore else 0.72) + fold * (0.55 if fore else 0.62)
	var elbow := Vector2.from_angle(angle) * float(n[0])
	if elbow.distance_to(to) > most:
		# straighten: turn the top bone toward the hoof until the rest can reach it
		var full := to.angle()
		var lo := 0.0
		var hi := 1.0
		for k in 12:
			var mid := (lo + hi) * 0.5
			if (Vector2.from_angle(lerp_angle(angle, full, mid)) * float(n[0])).distance_to(to) > most:
				lo = mid
			else:
				hi = mid
		elbow = Vector2.from_angle(lerp_angle(angle, full, hi)) * float(n[0])
	var span := elbow.distance_to(to)
	if l.down:
		stretch = maxf(stretch, span - (n[1] + n[2]))
	var e := clampf(span, least, most)
	var dir := (to - elbow).normalized()
	var along: float = (n[1] * n[1] - n[2] * n[2] + e * e) / (2.0 * e)
	var out := sqrt(maxf(n[1] * n[1] - along * along, 0.0))
	var knee := elbow + dir * along + dir.orthogonal() * out * (-1.0 if fore else 1.0)
	var end := elbow + dir * e
	var w := func(p: Vector2) -> Vector3: return hip + fwd * p.x - down * p.y
	var a3: Vector3 = w.call(elbow)
	var k3: Vector3 = w.call(knee)
	var f3: Vector3 = w.call(end)
	var t3 := f3 + (fwd * foot.x + up * foot.y)
	_now[b] = Transform3D(_along(a3 - hip, right), hip)
	_now[b + 1] = Transform3D(_along(k3 - a3, right), a3)
	_now[b + 2] = Transform3D(_along(f3 - k3, right), k3)
	_now[b + 3] = Transform3D(_along(t3 - f3, right), f3)
	if l.down and dt > 0.0 and l.has("was") and l.get("held", false):
		slip = maxf(slip, (t3 - (l.was as Vector3)).length())
	l.was = t3
	l.held = l.down
