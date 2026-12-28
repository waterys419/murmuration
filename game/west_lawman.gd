extends Node
## The sheriff about his work. By himself he walks his rounds, stands on the boards with his thumbs
## in his belt and tips his hat to a rider. When you are him: you walk him, point with the cursor or
## the right stick, and shoot at birds. A bird that is hit goes off in a puff of feathers, the rest
## scatter, and one by one new ones fly in until the flock is whole again.
## The gun never shakes, tilts or flashes the picture.

const West := preload("res://west.gd")
const Rig := preload("res://sheriff_rig.gd")
const S := West.SCALE
const SHOTS := 6
const LOAD := 1.5
const RANGE := 330.0  # world units
const FEATHERS := 260
const BACK_IN := 1.7  # seconds between new birds
const HINT := "W and S walk, A and D turn, Shift runs.   Point with the mouse, click to shoot.   R loads.   G stops being the sheriff."
const PAD := "Left stick walks and turns, LT runs.   Right stick points, RT shoots.   X loads.   Up on the D-pad stops being the sheriff."
# his rounds, in the town's metres: where he stands a while, and which way he faces there
const ROUNDS := [[Vector3(-10.6, 0, -22.4), -1.571], [Vector3(-10.6, 0, -12.8), -1.571], [Vector3(-3.0, 0, -31.0), 0.4], [Vector3(-10.4, 0, -35.2), -1.571],
	[Vector3(2.5, 0, -14.0), -2.2], [Vector3(10.6, 0, -34.6), 1.571], [Vector3(-10.6, 0, -47.0), -1.571], [Vector3(0.5, 0, -56.0), 0.2], [Vector3(-10.5, 0, 3.0), -1.571], [Vector3(-1.0, 0, 6.0), 2.9]]

var hub: Node
var m: Node3D
var west: RefCounted
var man: Node3D
var on := false  # you are him
var control := {}  # the self test can work him with this
var spot := Vector2(0.5, 0.40)  # where he points, as a part of the screen
var left := SHOTS
var loading := 0.0
var shots := 0
var hits := 0  # since you became him; the corner of the picture shows it
var best := 0  # the most there ever were, kept with the settings
var owed := 0  # simulation agents still to come back
const BEAT := 0.095
const FLOAT_TIME := 0.68
var hit_spot := Vector2.ZERO
var hit_age := FLOAT_TIME
var _birds := PackedVector3Array()
var _flight := Vector3.ZERO
var _beat := 0
var _falls: Array[Tumble] = []
var _next_fall := 0


class Tumble extends MeshInstance3D:
	var age := 0.0
	var velocity := Vector3.ZERO
	var spin := 0.0
	var span := 1.0

	func advance(dt: float) -> void:
		age += dt
		if age >= 0.63:
			hide()
			return
		position += velocity * dt
		velocity.y -= 33.0 * dt
		rotate_object_local(Vector3.RIGHT, 11.0 * dt)
		rotate_object_local(Vector3.UP, spin * dt)
		scale = Vector3.ONE * span * (1.0 - smoothstep(0.40, 0.64, age))



var feather_mat := ShaderMaterial.new()

var cam_yaw := 0.0
var cam_at := Vector3.ZERO
var cam_y := 0.0
var cam_near := 1.0
var cam_turn := 0.0
var dist := 6.6
var tilt := 0.0  # how far up he looks, eased
var _steer := 0.0
var _pan := Vector2.ZERO
var _cool := 0.0
var _up := 0.0  # how long the gun stays up after a shot
var _next_bird := 0.0
var _count := -1  # how many birds there should be just now
var _feathers := MultiMesh.new()
var _f := 0
var _goal := 0
var _rest := 4.0
var _going := false
var _stuck := 0.0
var _closest := INF
var _greet := 0.0
var _greet_wait := 6.0
var _path: Array[Vector3] = []
var rng := RandomNumberGenerator.new()


func build(from: Node, metal: ShaderMaterial, coat: ShaderMaterial) -> void:
	hub = from
	m = from.m
	west = from.west
	rng.seed = 45
	man = Rig.new()
	man.build(coat, metal)
	man.town = west
	from.town.add_child(man)
	man.put(ROUNDS[0][0], ROUNDS[0][1] + PI)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	feather_mat.shader = preload("res://shaders/west_feather.gdshader")
	_feathers.transform_format = MultiMesh.TRANSFORM_3D
	_feathers.mesh = quad
	_feathers.instance_count = FEATHERS
	for i in FEATHERS:
		_feathers.set_instance_transform(i, Transform3D(Basis(Vector3(1, -1000, 1), Vector3.ZERO, Vector3.ZERO), Vector3.ZERO))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _feathers
	mi.material_override = feather_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 300, 1400))
	from.out_there.add_child(mi)
	# Enough for three volleys at the fastest trigger rate.
	var bird := Meshes.bird_cluster(1)
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.albedo_color = Color(0.09, 0.06, 0.08)
	for i in Flock.CLUSTER * 3:
		var fall := Tumble.new()
		fall.mesh = bird
		fall.material_override = ink
		fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fall.hide()
		from.out_there.add_child(fall)
		_falls.append(fall)


# ---------------------------------------------------------------- every frame

func step(dt: float) -> void:
	feather_mat.set_shader_parameter("clock", hub.dust.clock)
	feather_mat.set_shader_parameter("wind", hub.dust.WIND * (0.6 + 1.6 * hub.dust.gust))
	_cool = maxf(_cool - dt, 0.0)
	if loading > 0.0:
		loading -= dt
		if loading <= 0.0:
			left = SHOTS
	if on:
		for fall in _falls:
			if fall.visible:
				fall.advance(dt)
		hit_age += dt
		_tally()
		_play(dt)
	else:
		_round(dt)
	man.step(dt)
	_make_way()
	for s in man.steps:
		hub.ear.boot(West.to_world(s[0]), s[1], s[2])
		if not s[2] and absf(man.speed) > 0.5:
			hub.dust.puff(West.to_world(s[0]) + Vector3(0, 0.12, 0), Vector3(rng.randfn(), 0.8, rng.randfn()) * 0.4, 0.22 + 0.10 * float(s[1]), 0.10 + 0.16 * float(s[1]), 1.6, 1.6)
	man.steps.clear()
	_fly_back(dt)


# He and the horse never stand in one another: it is he who steps aside.
func _make_way() -> void:
	var h: Node3D = hub.horse
	for f: float in [0.95, 0.4, -0.2, -0.75]:
		var c: Vector3 = h.pos + h.forward() * f
		var d: Vector3 = (man.pos - c) * Vector3(1, 0, 1)
		var need := Rig.ROUND + 0.42
		if d.length() < need:
			var out := d.normalized() if d.length() > 0.01 else Vector3(1, 0, 0).rotated(Vector3.UP, h.yaw)
			var p: Vector3 = c + out * need
			man.pos.x = p.x
			man.pos.z = p.z


# ---------------------------------------------------------------- his rounds

func _round(dt: float) -> void:
	man.go = 0.0
	man.steer = 0.0
	man.run = false
	man.aim = Vector3.ZERO
	_greet_wait -= dt
	var h: Node3D = hub.horse
	var to_h: Vector3 = (h.pos - man.pos) * Vector3(1, 0, 1)
	var near := to_h.length()
	var side := angle_difference(man.yaw, atan2(-to_h.x, -to_h.z))
	if hub.riding and near < 9.0 and absf(side) < 1.5 and _greet_wait <= 0.0:
		_greet = 2.4  # good day, rider
		_greet_wait = 26.0
	_greet = maxf(_greet - dt, 0.0)
	man.tip = move_toward(man.tip, 1.0 if _greet > 0.7 else 0.0, dt * 2.4)
	var watch := _greet > 0.0 or (near < 6.0 and not _going)
	var idle := Vector2(sin(hub.clock * 0.31) * sin(hub.clock * 0.77 + 2.0) * 0.75, 0.12 * sin(hub.clock * 0.43))
	man.look = man.look.lerp(Vector2(clampf(side, -1.0, 1.0), 0.05) if watch and absf(side) < 1.7 else (idle if not _going else idle * 0.35), minf(dt * 2.5, 1.0))
	man.thumbs = move_toward(man.thumbs, 1.0 if not _going and _rest > 1.2 and _greet <= 0.0 and _goal % 3 != 1 else 0.0, dt * 1.3)
	if not _going:
		var face: float = ROUNDS[_goal][1]
		var off := angle_difference(man.yaw, face + PI)
		if absf(off) > 0.08:
			man.steer = clampf(-off * 1.4, -0.7, 0.7)
		_rest -= dt
		if _rest <= 0.0:
			_go_to(_other())
		return
	if _greet > 0.4:
		return  # he stops for it
	var to: Vector3 = (_path[0] - man.pos) * Vector3(1, 0, 1)
	var d := to.length()
	if d < _closest - 0.1:
		_closest = d
		_stuck = 0.0
	else:
		_stuck += dt
	if d < 0.45 or (_path.size() > 1 and d < 0.8) or _stuck > 5.0:
		_closest = INF
		var lost := _stuck > 5.0
		_stuck = 0.0
		_path.pop_front()
		if _path.is_empty() or lost:
			_going = false
			_path.clear()
			_rest = 0.6 if lost else rng.randf_range(8.0, 20.0)
		return
	var off := angle_difference(man.yaw, atan2(-to.x, -to.z))
	man.steer = clampf(-off * 2.2, -1.0, 1.0)
	man.go = lerpf(1.0, 0.0, smoothstep(0.5, 1.3, absf(off)))


func _other() -> int:
	var k := rng.randi() % ROUNDS.size()
	return (k + 1) % ROUNDS.size() if k == _goal else k


# Off the boards by the step in front of a door, along the street, and up by another step.
func _go_to(k: int) -> void:
	_goal = k
	_going = true
	_closest = INF
	_stuck = 0.0
	_path.clear()
	var to: Vector3 = ROUNDS[k][0]
	for p: Vector3 in [man.pos, to]:
		if absf(p.x) > 8.5:
			var steps := [-59.5, -49.5, -35.2, -25.0, -10.5, 5.0] if p.x < 0.0 else [-59.5, -33.0]
			var best: float = steps[0]
			for z: float in steps:
				if absf(z - p.z) < absf(best - p.z):
					best = z
			var up := [Vector3(signf(p.x) * 10.7, 0, best), Vector3(signf(p.x) * 7.4, 0, best)]
			if p == to:
				up.reverse()
			_path.append_array(up)
	_path.append(to)


# ---------------------------------------------------------------- being him

func start() -> void:
	on = true
	man.yours = true
	_going = false
	_path.clear()
	left = SHOTS
	loading = 0.0
	shots = 0
	hits = 0
	_steer = 0.0
	_up = 0.0
	_pan = Vector2.ZERO
	man.tip = 0.0
	man.thumbs = 0.0
	man.look = Vector2.ZERO
	cam_yaw = man.yaw
	cam_near = 1.0
	tilt = 0.0
	spot = Vector2(0.5, 0.40)
	camera(1.0)


func stop() -> void:
	on = false
	_birds.clear()
	_beat = 0
	hit_age = FLOAT_TIME
	for fall in _falls:
		fall.hide()
	man.yours = false
	man.go = 0.0
	man.steer = 0.0
	man.aim = Vector3.ZERO
	_rest = 4.0
	_going = false
	for k in ROUNDS.size():  # the nearest of his places is where he is now
		if man.pos.distance_to(ROUNDS[k][0]) < man.pos.distance_to(ROUNDS[_goal][0]):
			_goal = k


func _play(dt: float) -> void:
	var want := Vector2.ZERO
	var fast := false
	var view := m.get_viewport().get_visible_rect().size
	man.thumbs = move_toward(man.thumbs, 0.0, dt * 3.0)
	if not control.is_empty():
		want = control.get("want", Vector2.ZERO)
		fast = control.get("run", false)
		spot = control.get("spot", spot)
	elif not m.menu.visible:
		if m.pad_active:
			var st: Vector2 = m._stick(m.pad_walk)
			want = Vector2(st.x, -st.y)
			fast = m.pad_lt_v > 0.35
			var r: Vector2 = m._stick(m.pad_look)
			spot += Vector2(r.x * 0.62, r.y * 0.85) * dt * (0.35 + 0.65 * r.length())
			spot = spot.clamp(Vector2(0.06, 0.06), Vector2(0.94, 0.9))
		else:
			want.x = m._key_axis(KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT)
			want.y = m._key_axis(KEY_S, KEY_DOWN, KEY_W, KEY_UP)
			fast = Input.is_physical_key_pressed(KEY_SHIFT)
			spot = m.mouse / view
	_steer = move_toward(_steer, want.x, dt * (4.0 if absf(want.x) > 0.05 else 14.0))
	man.steer = _steer
	man.go = want.y
	man.run = fast
	# point at the edge of the picture and it slowly comes round; not when you like less motion
	var edge := Vector2.ZERO
	if not m.menu.visible and not m.rdrag and not (m.calm.less_motion and not m.pad_active):
		edge.x = smoothstep(0.86, 0.98, spot.x) - smoothstep(0.14, 0.02, spot.x)
		edge.y = smoothstep(0.16, 0.03, spot.y) - smoothstep(0.86, 0.97, spot.y)
	_pan = _pan.lerp(edge, minf(dt * 2.5, 1.0))
	m.look_yaw -= _pan.x * 0.55 * dt
	m.look_pitch = clampf(m.look_pitch - _pan.y * 0.35 * dt, -0.85, 0.35)
	if absf(want.y) > 0.3 and absf(_pan.x) < 0.05 and not m.rdrag:
		m.look_yaw = lerpf(m.look_yaw, 0.0, minf(dt * 0.9, 1.0))
	# a shot behind his back: he turns round for it
	_up = maxf(_up - dt, 0.0)
	var ray := _ray()
	var far: Vector3 = ray[0] + (ray[1] as Vector3) * 90.0
	var at: Vector3 = West.to_town(far) - (man.pos + Vector3(0, 1.5, 0))
	man.aim = at.normalized() if _up > 0.0 or loading > 0.0 or fast == false and absf(man.speed) < 2.5 else Vector3.ZERO
	if man.aim != Vector3.ZERO and absf(want.x) < 0.05:
		var off := angle_difference(man.yaw, atan2(-at.x, -at.z))
		if absf(off) > 0.95:
			man.steer = clampf(-(off - signf(off) * 0.6) * 1.3, -1.0, 1.0)


# The mouse points here, right now: a click counts where it is made, not where the pointer was a frame ago.
func point(at: Vector2) -> void:
	if control.is_empty() and not m.pad_active:
		spot = at / m.get_viewport().get_visible_rect().size


# From the eye through the place he points at.
func _ray() -> Array:
	var p: Vector2 = spot * m.get_viewport().get_visible_rect().size
	return [m.cam.project_ray_origin(p), m.cam.project_ray_normal(p)]


func reload() -> void:
	if on and loading <= 0.0 and left < SHOTS:
		loading = LOAD
		hub.ear.reload(West.to_world(man.pos) + Vector3(0, 2, 0))


# One shot. Returns true if a bird was hit.
func shoot() -> bool:
	if not on or _cool > 0.0 or m.menu.visible:
		return false
	if loading > 0.0:
		_cool = 0.30
		hub.ear.empty(West.to_world(man.muzzle()))
		return false
	if left <= 0:
		reload()
		return false
	_cool = 0.30
	_up = 2.6
	left -= 1
	shots += 1
	man.kick = 1.0
	var ray := _ray()
	var o: Vector3 = ray[0]
	var d: Vector3 = ray[1]
	var from: Vector3 = West.to_world(man.muzzle())
	hub.dust.puff(from, d * 3.0, 0.16, 0.5, 1.3, 2.4)
	hub.ear.shot(from)
	# what is in the way: a wall, a rock, the train
	var reach := RANGE
	var wall := false
	var hit: Dictionary = hub.ground.landing_mesh.intersect_ray(o, d)
	if not hit.is_empty():
		reach = minf(o.distance_to(hit.position), RANGE)
		wall = reach < RANGE
	var hit_bird := _bird_on(o, d, reach)
	if left <= 0:
		reload()
	var f: Flock = m.flock
	if hit_bird < 0:
		if wall:
			var p := o + d * reach
			hub.dust.puff(p, (hit.normal as Vector3) * 2.2 + Vector3(0, 0.8, 0), 0.34, 0.5, 1.7, 2.0)
			if hit.position.y > 0.4:
				hub.ear.thud(p)
		_scare(o + d * minf(reach, _near_flock(o, d)), 26.0, 7.0)
		return false
	var at := Vector3(f.px[hit_bird], f.py[hit_bird], f.pz[hit_bird])
	var v := Vector3(f.vx[hit_bird], f.vy[hit_bird], f.vz[hit_bird])
	_birds = f.drawn(hit_bird, m.clock, m.sim_acc)
	_flight = v
	hit_spot = spot
	hit_age = 0.0
	_beat = 0
	_score(_birds.size())
	_take(hit_bird)
	_tally()
	_scare(at, 34.0, 13.0)
	f.add_wave(at)
	return true


# Score the whole mesh before removing its one simulation agent.
func _score(birds: int) -> void:
	hits += birds
	if hits > best:
		best = hits
		m.save_settings()
	Presence.update_activity(m.place + " · " + m.sky_name(), m._presence_state())


# Save immediately. Only the little count in the corner waits for the sounds.
func shown_hits() -> int:
	return hits - (_birds.size() - _beat)


func _tally() -> void:
	while _beat < _birds.size() and hit_age >= BEAT * _beat:
		var at := _birds[_beat]
		var fall := _falls[_next_fall]
		_next_fall = (_next_fall + 1) % _falls.size()
		var side := float(_beat) - (_birds.size() - 1) * 0.5
		fall.age = 0.0
		fall.span = clampf(at.distance_to(m.cam.global_position) / 32.0, 1.0, 3.0)
		fall.spin = 5.0 * side
		fall.transform = Transform3D(m.cam.global_basis.rotated(m.cam.global_basis.x, 1.2).scaled(Vector3.ONE * fall.span), at)
		fall.velocity = _flight * 0.22 + Vector3.UP * 2.0 + m.cam.global_basis.x * side * 5.0
		fall.show()
		_burst(at, _flight)
		hub.ear.pof(at, 0.9 + 0.18 * _beat)
		_beat += 1


func _near_flock(o: Vector3, d: Vector3) -> float:
	return clampf((m.flock.center - o).dot(d), 10.0, RANGE)


# The bird nearest the line, as they are drawn. A little kindness for far ones: they are small.
func _bird_on(o: Vector3, d: Vector3, reach: float) -> int:
	var f: Flock = m.flock
	var best := -1
	var least := 1.0
	for i in f.n:
		var x := f.px[i] - o.x
		var y := f.py[i] - o.y
		var z := f.pz[i] - o.z
		var along := x * d.x + y * d.y + z * d.z
		if along < 3.0 or along > reach:
			continue
		var off := x * x + y * y + z * z - along * along
		var room := 1.25 + along * 0.011
		if off > (room + 3.2) * (room + 3.2):
			continue
		for p in f.drawn(i, m.clock, m.sim_acc):
			var q := p - o
			along = q.dot(d)
			var k := (q.length_squared() - along * along) / (room * room) + along * 0.0006
			if k < least:
				least = k
				best = i
	return best


func _burst(at: Vector3, v: Vector3) -> void:
	# far off they are drawn larger, or you would not see them
	var big := clampf(at.distance_to(m.cam.global_position) / 26.0, 1.0, 2.4)
	for k in 9:
		var out := Vector3(rng.randfn(), rng.randfn() + 0.25, rng.randfn()) * rng.randf_range(1.4, 4.6) + v * 0.35
		var tone := pow(rng.randf(), 1.6)
		_feathers.set_instance_transform(_f, Transform3D(Basis(Vector3(rng.randf_range(0.22, 0.55) * big, hub.dust.clock, rng.randf_range(2.6, 5.4)), out, Vector3(tone, rng.randf() * TAU, rng.randf())), at + out * 0.05))
		_f = (_f + 1) % FEATHERS
	hub.dust.puff(at, v * 0.3 + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 1.5, rng.randf_range(0.7, 1.2), 0.5, rng.randf_range(1.0, 1.8), 1.9)


# Out of the flock: the last one takes its place in the list.
func _take(i: int) -> void:
	var f: Flock = m.flock
	if _count < 0 or f.n != _count:
		owed = 0  # you moved the slider meanwhile
	var j := f.n - 1
	f.px[i] = f.px[j]; f.py[i] = f.py[j]; f.pz[i] = f.pz[j]
	f.vx[i] = f.vx[j]; f.vy[i] = f.vy[j]; f.vz[i] = f.vz[j]
	f.bank[i] = f.bank[j]; f.landed[i] = f.landed[j]
	f.n = j
	f.mm.visible_instance_count = f.n
	f._recount_landed()
	_count = f.n
	owed += 1
	_next_bird = maxf(_next_bird, 5.0)


# Those close by fly apart, away from it.
func _scare(at: Vector3, wide: float, hard: float) -> void:
	var f: Flock = m.flock
	for i in f.n:
		var x := f.px[i] - at.x
		var y := f.py[i] - at.y
		var z := f.pz[i] - at.z
		var d := sqrt(x * x + y * y + z * z)
		if d > wide or f.landed[i] == 1:
			continue
		var k := hard * (1.0 - d / wide) / maxf(d, 1.0)
		f.vx[i] += x * k
		f.vy[i] += absf(y) * k * 0.6 + hard * 0.12 * (1.0 - d / wide)
		f.vz[i] += z * k


# New birds come in from far off, one at a time.
func _fly_back(dt: float) -> void:
	if owed <= 0:
		return
	var f: Flock = m.flock
	if f.n != _count:
		owed = 0
		return
	if f.roosting:
		return
	_next_bird -= dt
	if _next_bird > 0.0 or f.n >= Flock.MAXN:
		return
	_next_bird = BACK_IN
	var a := rng.randf() * TAU
	var i := f.n
	f.px[i] = clampf(f.center.x + cos(a) * 130.0, -230.0 + f.org.x, 230.0 + f.org.x)
	f.py[i] = 52.0
	f.pz[i] = clampf(f.center.z + sin(a) * 130.0, -230.0 + f.org.z, 230.0 + f.org.z)
	f.vx[i] = -cos(a) * 15.0
	f.vy[i] = 0.0
	f.vz[i] = -sin(a) * 15.0
	f.bank[i] = 0.0
	f.landed[i] = 0
	f.n = i + 1
	f.mm.visible_instance_count = f.n
	_count = f.n
	owed -= 1


# Leaving the town: the flock is whole again at once.
func settle() -> void:
	if on:
		stop()
	if owed > 0 and m.flock.n == _count:
		m.flock.set_count(m.flock.n + owed)
	owed = 0
	_count = -1


# ---------------------------------------------------------------- the picture

# Just behind his right shoulder, level, and slow to turn. It keeps still when he shoots.
func camera(dt: float) -> void:
	var snap := dt >= 1.0
	if snap:
		cam_yaw = man.yaw
		cam_turn = 0.0
	else:
		if m.rdrag or m.recentre:
			m._ease_look(dt)
		var off := angle_difference(cam_yaw, man.yaw)
		# it turns with him, so it stops when he stops; what is left over is made up softly
		cam_turn = lerpf(cam_turn, clampf(man.turn + off * 2.6, -1.15, 1.15), minf(dt * 14.0, 1.0))
		cam_yaw = wrapf(cam_yaw + cam_turn * dt, -PI, PI)
	var base: float = west.floor_at(man.pos.x, man.pos.z).x * S
	cam_y = base if snap else lerpf(cam_y, base, minf(dt * 2.2, 1.0))
	var w3 := West.to_world(man.pos)
	var at := Vector3(w3.x, cam_y + 3.05, w3.z)
	cam_at = at if snap else Vector3(lerpf(cam_at.x, at.x, minf(dt * 9.0, 1.0)), at.y, lerpf(cam_at.z, at.z, minf(dt * 9.0, 1.0)))
	var a: float = cam_yaw + m.look_yaw
	var pitch: float = clampf(0.13 - m.look_pitch, -0.35, 0.95)
	tilt = pitch if snap else lerpf(tilt, pitch, minf(dt * 5.0, 1.0))
	var right := Vector3(cos(a), 0, -sin(a))
	var low := clampf(0.10 - tilt * 0.35, -0.16, 0.30)  # it sinks a little as he looks up
	var back := Vector3(sin(a) * cos(low), sin(low), cos(a) * cos(low))
	var goal := cam_at + right * 1.15 + back * dist
	var k: float = maxf(west.clear(West.to_town(cam_at), West.to_town(goal), 0.24), 0.16)
	if snap:
		cam_near = k
	else:
		cam_near += clampf((k - cam_near) * (6.0 if k < cam_near else 1.1), -1.3, 0.8) * dt
	var p := cam_at.lerp(goal, cam_near)
	p.y = maxf(p.y, 0.7)
	m.cam.global_position = p
	m.cam.global_basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, tilt)
