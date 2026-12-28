extends Node3D
## Moves the sheriff: he walks and runs on planted feet, swings his arms, looks about, tips his hat,
## draws his six-shooter and points it. Like horse_rig.gd, all in the town's metres.

const Man := preload("res://sheriff.gd")
const Edge := preload("res://edge.gd")
const WALK := 1.45
const RUN := 4.3
const BACK := 0.95
# when he is you: brisker on his feet, and he never turns faster than the camera can follow
const YOUR_WALK := 2.2
const YOUR_RUN := 5.0
const YOUR_BACK := 1.3
const YOUR_TURN := 1.05
var yours := false
const ROUND := 0.30  # how much room he takes up

var town: RefCounted
var skel := Skeleton3D.new()
var skin_node := MeshInstance3D.new()
var gun_node := MeshInstance3D.new()
var mat: ShaderMaterial

var pos := Vector3.ZERO
var yaw := 0.0
var speed := 0.0
var edge := Edge.new()
var fence := INF  # how far from the middle of the town he may go, in metres
var turn := 0.0
var go := 0.0
var run := false
var steer := 0.0
var look := Vector2.ZERO  # where he turns his head by himself: round, and up
var tip := 0.0  # 1 = his hand is at the brim of his hat
var thumbs := 0.0  # 1 = his thumbs are in his belt
var aim := Vector3.ZERO  # which way he points; nothing = not at all
var kick := 0.0  # the gun lifting in his hand, no more than that

var stride := 0.0
var feet: Array[Dictionary] = []
var steps: Array = []
var slip := 0.0
var stretch := 0.0  # how far short of its place a boot on the ground ever came, for the self test
var _t := 0.0
var _draw := 0.0
var _aim := Vector3.FORWARD
var _twist := 0.0
var _y := 0.0
var _soft := 0.0
var _low := 0.0
var _head := Vector2.ZERO
var _blink_wait := 2.0
var _blink_t := 9.0
var _now: Array[Transform3D] = []
var _rest: Array[Transform3D] = []
var rng := RandomNumberGenerator.new()


func build(m: ShaderMaterial, metal: Material) -> void:
	mat = m
	rng.seed = 17
	add_child(skel)
	for b in Man.MAN_BONES:
		skel.add_bone("m%d" % b)
		var r := Transform3D(Basis.IDENTITY, Man.man_joint(b))
		_rest.append(r)
		skel.set_bone_rest(b, r)
	skin_node.mesh = load("res://sheriff.res")
	skin_node.material_override = mat
	skel.add_child(skin_node)
	skin_node.skeleton = NodePath("..")
	skin_node.skin = skel.create_skin_from_rest_transforms()
	skin_node.custom_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 3.5, 3))
	gun_node.mesh = Man.gun()
	gun_node.material_override = metal
	add_child(gun_node)
	for k in 2:
		feet.append({"foot": Vector3.ZERO, "toe": Vector3.ZERO, "from": Vector3.ZERO, "down": true, "stay": true, "phase": 0.5, "swing": 0.0, "roll": 0.0, "begun": 0.6})
	put(Vector3.ZERO, 0.0)


func put(at: Vector3, heading: float) -> void:
	pos = Vector3(at.x, 0, at.z)
	yaw = heading
	speed = 0.0
	turn = 0.0
	_soft = 0.0
	_y = _floor(pos).x
	pos.y = _y
	for k in 2:
		var f := feet[k]
		f.foot = _home(k, pos, yaw)
		f.toe = f.foot
		f.down = true
		f.stay = true
	_pose(0.0)


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func _floor(p: Vector3) -> Vector2:
	return town.floor_at(p.x, p.z) if town else Vector2.ZERO


# Where a foot stands when he stands at p: the ankle's place on the ground.
func _home(k: int, p: Vector3, h: float) -> Vector3:
	var q := p + Vector3((-1.0 if k == 0 else 1.0) * 0.105, 0, 0.018).rotated(Vector3.UP, h)
	q.y = _floor(q).x
	return q


func step(dt: float) -> void:
	_t += dt
	var want := 0.0
	if go > 0.05:
		want = ((YOUR_RUN if run else YOUR_WALK) if yours else (RUN if run else WALK)) * go
	elif go < -0.05:
		want = (YOUR_BACK if yours else BACK) * go
	speed = move_toward(speed, want, dt * (4.2 if absf(want) > absf(speed) else 6.0))
	var v := absf(speed)
	var goal := -clampf(steer, -1.0, 1.0) * (YOUR_TURN if yours else lerpf(2.1, 1.7, smoothstep(1.5, 4.0, v)))
	if town:
		# at the edge of the prairie he comes round by himself
		var c: Vector3 = pos - town.MIDDLE
		goal = edge.turn(c.x, c.z, yaw if speed >= 0.0 else yaw + PI, v, fence, goal, 1.4)
		var room := Edge.soften(c.x, c.z, forward() * speed, fence).length()
		if room < v * 0.999:
			speed = signf(speed) * maxf(room, 0.12)
	turn = lerpf(turn, goal, minf(dt * (16.0 if yours and absf(goal) < absf(turn) else 6.0), 1.0))
	yaw = wrapf(yaw + turn * dt, -PI, PI)
	var old := pos
	pos += forward() * speed * dt
	if town:
		pos = town.push_out(pos, ROUND, 0.0)
		var moved := ((pos - old) * Vector3(1, 0, 1)).dot(forward())
		if dt > 0.0 and speed > 0.3 and moved / dt < speed * 0.7:
			speed = move_toward(speed, maxf(moved / dt, 0.0), dt * 12.0)
	pos.y = 0.0
	_walk_on(dt)
	_pose(dt)


func _walk_on(dt: float) -> void:
	var v := absf(speed)
	var fast := smoothstep(1.8, 3.8, v)
	var down := lerpf(0.59, 0.30, smoothstep(1.5, 3.3, v))
	var beat := maxf(lerpf(lerpf(0.72, 1.05, smoothstep(0.3, 1.5, v)), 1.6, fast), v * down / (2.0 * 0.35))  # never a longer step than his legs
	var moving := v > 0.12 or absf(turn) > 0.25
	if moving or not (feet[0].stay and feet[1].stay):
		stride = fposmod(stride + beat * dt, 1.0)
	var vel := forward() * speed
	for k in 2:
		var f := feet[k]
		var p := fposmod(stride - k * 0.5, 1.0)
		if f.down:
			f.phase = clampf(p / down, 0.0, 1.0)
			f.swing = 0.0
			var home := _home(k, pos, yaw)
			var far: float = (f.foot as Vector3).distance_to(home)
			if p >= down or f.get("short", 0.0) > 0.012 or (far > 0.62 and p > down * 0.4):
				if not moving and far < 0.06 and f.get("short", 0.0) < 0.03:
					f.stay = true
					continue
				f.stay = false
				f.down = false
				f.from = f.toe
				f.begun = p
			continue
		var begun: float = f.begun
		if p < down * 0.5 and begun > p:
			f.down = true
			f.phase = 0.0
			f.foot = f.toe
			var g := _floor(f.foot)
			f.foot.y = g.x
			f.toe = f.foot
			steps.append([f.foot, clampf(0.3 + v * 0.16, 0.0, 1.0), g.y > 0.5])
			continue
		var u := clampf((p - begun) / maxf(1.0 - begun, 0.05), 0.0, 1.0)
		f.swing = u
		var left := (1.0 - u) * (1.0 - begun) / beat
		var ahead := left + down / beat * 0.5
		var to := _home(k, pos + vel.rotated(Vector3.UP, turn * ahead * 0.4) * ahead, yaw + turn * ahead * 0.8)
		var e := lerpf(u * u * (3.0 - 2.0 * u), u, 0.3)
		var at: Vector3 = (f.from as Vector3).lerp(to, e)
		at.y += sin(pow(u, 0.8) * PI) * lerpf(0.055, 0.20, fast)
		f.toe = at


func _turn_at(joint: Vector3, b: Basis) -> Transform3D:
	return Transform3D(b, joint - b * joint)


func _pose(dt: float) -> void:
	var ease := func(rate: float) -> float: return minf(dt * rate, 1.0) if dt > 0.0 else 1.0
	_soft = lerpf(_soft, absf(speed), ease.call(6.0))
	var v := _soft
	var fast := smoothstep(1.8, 3.8, v)
	var amble := smoothstep(0.1, 1.0, v)
	var a := stride * TAU
	# between two heights he sinks a little toward the lower boot
	var lowest := INF
	for f in feet:
		if f.down:
			lowest = minf(lowest, (f.foot as Vector3).y)
	var level := _floor(pos).x
	_y = lerpf(_y, minf(level, lowest + 0.10) if lowest < INF else level, ease.call(18.0))
	_y = minf(_y, lowest + 0.2)
	pos.y = _y
	var bob := amble * lerpf(0.016 * cos(2.0 * a - 1.6), 0.042 * cos(2.0 * a - 2.2), fast) - 0.014 * amble - 0.045 * fast
	var breath := sin(_t * 1.6) * 0.004
	var sway := sin(a - 0.5) * 0.020 * amble * (1.0 - fast * 0.6)
	# pointing: his chest comes round some of the way, and his head all of it
	var armed := aim != Vector3.ZERO
	_draw = move_toward(_draw, 1.0 if armed else 0.0, dt * (5.0 if armed else 2.2)) if dt > 0.0 else _draw
	if armed:
		_aim = _aim.slerp(aim.normalized(), ease.call(18.0)).normalized() if _aim.dot(aim) > -0.95 else aim.normalized()
	var here := _aim.rotated(Vector3.UP, -yaw)
	var off := atan2(-here.x, -here.z)
	var high := asin(clampf(here.y, -1.0, 1.0))
	var d := _draw * _draw * (3.0 - 2.0 * _draw)
	_twist = lerpf(_twist, clampf(off + 0.35, -1.1, 1.1) * d, ease.call(10.0))
	kick = move_toward(kick, 0.0, dt * 4.5)
	# his hips sink as far as his longest reach needs
	var cap := 0.0
	var leg_ := Man.HIP.distance_to(Man.KNEE) + Man.KNEE.distance_to(Man.ANKLE) - 0.004
	for k in 2:
		var f := feet[k]
		var at: Vector3 = f.foot if f.down else f.toe
		var hip := pos + Vector3((-1.0 if k == 0 else 1.0) * Man.HIP.x, 0, 0).rotated(Vector3.UP, yaw)
		var flat := Vector2(at.x - hip.x, at.z - hip.z).length()
		var w := 1.0 if f.down else smoothstep(0.7, 1.0, float(f.swing))
		cap = minf(cap, (at.y + Man.ANKLE.y + sqrt(maxf(leg_ * leg_ - flat * flat, 0.0)) - Man.HIP.y - _y) * w)
	_low = lerpf(_low, clampf(cap, -0.2, 0.0), ease.call(45.0 if cap < _low else 9.0))
	bob = minf(bob, _low)
	var lean := 0.030 * amble * signf(speed) + 0.16 * fast
	var frame := Transform3D(Basis(Vector3.UP, yaw), Vector3(pos.x, _y + bob, pos.z))
	var pelvis := frame * Transform3D(Basis.IDENTITY, Vector3(sway, 0, 0)) * _turn_at(Man.man_joint(Man.PELVIS), Basis(Vector3.UP, sin(a) * 0.09 * amble + _twist * 0.2) * Basis(Vector3.BACK, sin(a - 0.4) * 0.035 * amble) * Basis(Vector3.RIGHT, -lean * 0.4))
	var trunk := pelvis * _turn_at(Man.WAIST, Basis(Vector3.UP, -sin(a) * 0.19 * amble * (1.0 - d) + _twist * 0.8) * Basis(Vector3.RIGHT, -lean * 0.7 + high * 0.18 * d) * Basis(Vector3.BACK, -sin(a - 0.4) * 0.03 * amble))
	trunk.origin.y += breath
	_now.resize(Man.MAN_BONES)
	_now[Man.PELVIS] = pelvis * _rest[Man.PELVIS]
	_now[Man.TRUNK] = trunk * _rest[Man.TRUNK]
	_head = _head.lerp(look.lerp(Vector2(clampf(off - _twist, -0.9, 0.9), clampf(high * 0.75, -0.5, 0.75)), d), ease.call(7.0))
	var head := trunk * _turn_at(Man.NAPE, Basis(Vector3.UP, _head.x + sin(a) * 0.10 * amble * (1.0 - d)) * Basis(Vector3.RIGHT, _head.y + lean * 0.6 + 0.10 * tip))
	_now[Man.FACE] = head * _rest[Man.FACE]
	_eyes(dt)
	for k in 2:
		_leg(k, frame, pelvis, dt)
		_arm(k, frame, trunk, head, a, amble, fast, d, off, high)
	_carry(d)
	position = Vector3(pos.x, 0, pos.z)
	for b in Man.MAN_BONES:
		var q := _now[b]
		skel.set_bone_pose_position(b, q.origin - position)
		skel.set_bone_pose_rotation(b, q.basis.get_rotation_quaternion())


func _eyes(dt: float) -> void:
	_blink_wait -= dt
	if _blink_wait <= 0.0:
		_blink_wait = rng.randf_range(2.0, 5.5)
		_blink_t = 0.0
	_blink_t += dt
	if mat:
		mat.set_shader_parameter("blink", sin(clampf(_blink_t / 0.2, 0.0, 1.0) * PI))


# A bone from a to b as it is now, from how it stood: turned the short way, with its bend plane kept.
func _bone(b: int, from: Vector3, to: Vector3, tip_rest: Vector3, front: Vector3) -> void:
	var y0 := (tip_rest - Man.man_joint(b)).normalized()
	var z0 := Vector3.BACK
	var x0 := y0.cross(z0).normalized()
	var r0 := Basis(x0, y0, x0.cross(y0))
	var y := (to - from).normalized()
	var x := y.cross(-front).normalized()
	_now[b] = Transform3D(Basis(x, y, x.cross(y)) * r0.inverse(), from)


# Two bones that reach from a to b, bending toward `bend`. Returns where they meet and the far end.
func _reach(a: Vector3, b: Vector3, l0: float, l1: float, bend: Vector3) -> Array:
	var d := b - a
	var far := clampf(d.length(), absf(l0 - l1) + 0.02, l0 + l1 - 0.002)
	var u := d.normalized()
	var along := (l0 * l0 - l1 * l1 + far * far) / (2.0 * far)
	var side := (bend - u * bend.dot(u)).normalized()
	return [a + u * along + side * sqrt(maxf(l0 * l0 - along * along, 0.0)), a + u * far]


func _leg(k: int, frame: Transform3D, pelvis: Transform3D, dt: float) -> void:
	var f := feet[k]
	var s := -1.0 if k == 0 else 1.0
	var o: int = Man.THIGH_L if k == 0 else Man.THIGH_R
	var fwd := -frame.basis.z
	var ground: Vector3 = f.foot if f.down else f.toe
	var go_k := smoothstep(0.25, 1.2, _soft) * (1.0 if speed > -0.1 else -0.4)
	var roll := 0.0  # heel first as it lands, up on the toe as it leaves
	if f.down:
		if not f.stay:
			roll = 0.30 * (1.0 - smoothstep(0.0, 0.18, float(f.phase))) - 0.62 * smoothstep(0.58, 1.0, float(f.phase))
	else:
		roll = lerpf(-0.75, 0.30, smoothstep(0.1, 0.85, float(f.swing)))
	f.roll = lerpf(f.roll, roll * go_k, minf(dt * 22.0, 1.0) if dt > 0.0 else 1.0)
	var lift := Man.ANKLE.y
	# he turns about his heel or the ball of his foot, whichever is on the ground
	var pivot := (Man.TOE.z - Man.ANKLE.z) * -0.72 if f.roll < 0.0 else -0.045
	var r: float = f.roll
	var up_ := Vector3(0, lift * cos(r) + (pivot * sin(-r) if r < 0.0 else 0.045 * sin(r)), 0)
	var ankle := ground + up_ + fwd * (pivot * (1.0 - cos(r)) + lift * sin(-r) * 0.9)
	var hip := pelvis * Vector3(Man.HIP.x * s, Man.HIP.y, Man.HIP.z)
	var l0 := Man.HIP.distance_to(Man.KNEE)
	var l1 := Man.KNEE.distance_to(Man.ANKLE)
	var bent := _reach(hip, ankle, l0, l1, fwd + frame.basis.x * s * 0.10)
	var knee: Vector3 = bent[0]
	f.short = ankle.distance_to(bent[1])
	if f.down and dt > 0.0:
		stretch = maxf(stretch, f.short)
	ankle = bent[1]
	if f.down and dt > 0.0 and f.has("was"):
		slip = maxf(slip, (f.foot as Vector3).distance_to(f.was))
	if f.down:
		f.was = f.foot
	else:
		f.erase("was")
	_bone(o, hip, knee, Vector3(Man.KNEE.x * s, Man.KNEE.y, Man.KNEE.z), fwd)
	_bone(o + 1, knee, ankle, Vector3(Man.ANKLE.x * s, Man.ANKLE.y, Man.ANKLE.z), fwd)
	_now[o + 2] = Transform3D(frame.basis * Basis(Vector3.RIGHT, r) * Basis(Vector3.UP, -s * 0.10), ankle)


func _arm(k: int, frame: Transform3D, trunk: Transform3D, head: Transform3D, a: float, amble: float, fast: float, d: float, off: float, high: float) -> void:
	var s := -1.0 if k == 0 else 1.0
	var o: int = Man.ARM_L if k == 0 else Man.ARM_R
	var shoulder := trunk * Vector3(Man.SHOULDER.x * s, Man.SHOULDER.y, Man.SHOULDER.z)
	var l0 := Man.SHOULDER.distance_to(Man.ELBOW)
	var l1 := Man.ELBOW.distance_to(Man.WRIST)
	# swinging against the legs
	var w := sin(a + (PI if k == 1 else 0.0) + 0.35) * lerpf(0.36, 0.62, fast) * amble
	var bend := lerpf(0.10 + 0.10 * amble, 1.25, fast)
	var out := 0.13 + 0.05 * fast
	var upper := trunk.basis * Vector3(s * sin(out), -cos(out) * cos(w), -cos(out) * sin(w))
	var elbow := shoulder + upper * l0
	var lower := trunk.basis * (Basis(Vector3.RIGHT, 0.0) * Vector3(s * 0.02, -cos(w + bend), -sin(w + bend)))
	var wrist := elbow + lower.normalized() * l1
	var hand := trunk.basis * Basis(Vector3.RIGHT, w + bend * 0.9)
	if thumbs > 0.0:
		# thumbs hooked in the belt, elbows out
		var t := thumbs * thumbs * (3.0 - 2.0 * thumbs)
		var goal := trunk * Vector3(s * 0.195, 1.050, -0.080)
		var q := _reach(shoulder, goal, l0, l1, trunk.basis * Vector3(s, -0.25, 0.55))
		elbow = elbow.lerp(q[0], t)
		wrist = wrist.lerp(q[1], t)
		hand = Basis(hand.get_rotation_quaternion().slerp((trunk.basis * Basis(Vector3.BACK, -s * 0.45) * Basis(Vector3.RIGHT, 0.35)).get_rotation_quaternion(), t))
	if k == 1 and tip > 0.0:
		var t := tip * tip * (3.0 - 2.0 * tip)
		var goal := head * Vector3(0.175, 1.735, -0.10)
		var q := _reach(shoulder, goal, l0, l1, frame.basis * Vector3(0.9, -0.5, -0.1))
		elbow = elbow.lerp(q[0], t)
		wrist = wrist.lerp(q[1], t)
		hand = Basis(hand.get_rotation_quaternion().slerp((frame.basis * Basis(Vector3.BACK, 2.35) * Basis(Vector3.UP, 0.5)).get_rotation_quaternion(), t))
	if k == 1 and d > 0.0:
		# arm out along the way he points
		var way := (frame.basis * (Basis(Vector3.UP, off) * Basis(Vector3.RIGHT, high + kick * 0.22) * Vector3.FORWARD)).normalized()
		var eye := frame * Vector3(0.05, 1.50, 0.0)
		var goal := eye + way * lerpf(0.56, 0.52, kick) + Vector3(0, 0.03 * kick, 0) + frame.basis.x * 0.06
		# up out of the holster in a small round, not through his hip
		var mid := trunk * Vector3(0.24, 1.16, -0.26)
		var from := wrist
		var p := from.lerp(mid, d).lerp(mid.lerp(goal, d), d)
		var q := _reach(shoulder, p, l0, l1, frame.basis * Vector3(0.55, -1.0, 0.25))
		elbow = elbow.lerp(q[0], minf(d * 1.6, 1.0))
		wrist = wrist.lerp(q[1], minf(d * 1.6, 1.0))
		# his hand turned so that the barrel runs along `way`
		var x := way.cross(Vector3.UP).normalized()
		var grip := Basis(x, x.cross(way).normalized(), -way) * Basis(Vector3.RIGHT, kick * 0.32) * Basis(Vector3.RIGHT, PI * 0.5 - 0.12)
		hand = Basis(hand.get_rotation_quaternion().slerp(grip.get_rotation_quaternion(), smoothstep(0.25, 0.9, d)))
	var back := frame.basis.z
	_bone(o, shoulder, elbow, Vector3(Man.ELBOW.x * s, Man.ELBOW.y, Man.ELBOW.z), -back)
	_bone(o + 1, elbow, wrist, Vector3(Man.WRIST.x * s, Man.WRIST.y, Man.WRIST.z), -back)
	_now[o + 2] = Transform3D(hand.orthonormalized(), wrist)


# The gun sits in its holster until his hand has it.
func _carry(d: float) -> void:
	var tf: Transform3D
	if d < 0.12:
		var th := _now[Man.THIGH_R] * Transform3D(Basis.IDENTITY, -Man.man_joint(Man.THIGH_R))
		tf = th * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.200, 0.965, 0.034))
	else:
		# along the hand: the palm is under the wrist, the barrel goes where the fingers would point
		tf = _now[Man.HAND_R] * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.12) , Vector3(-0.014, -0.106, -0.012))
	gun_node.transform = Transform3D(tf.basis, tf.origin - Vector3(pos.x, 0, pos.z))


# Where the shot comes out, in the town's metres.
func muzzle() -> Vector3:
	return Vector3(pos.x, 0, pos.z) + gun_node.transform * Vector3(0, 0.040, -0.19)


func ready() -> bool:
	return _draw > 0.85
