extends RefCounted
## You, flying: one starling taken from the flock, or the falcon. Easy, forgiving flight:
## steer toward where you point, never stall, never crash. Land and walls are slid along.

enum { NONE, BIRD, HAWK, STAR, ICE_COMET, SURPRISE }

# cruise, fast, slow, dive speed, turn rate, how far it reaches out (body radius)
const TUNE := {
	BIRD: {"cruise": 13.0, "fast": 24.0, "slow": 7.0, "dive": 24.0, "turn": 1.05, "radius": 0.9},
	HAWK: {"cruise": 17.0, "fast": 30.0, "slow": 10.0, "dive": 46.0, "turn": 0.8, "radius": 1.9},
	# by the ringed moon: slower, gentler, with a vertical reach on full input
	STAR: {"cruise": 14.0, "fast": 24.0, "slow": 6.0, "dive": 14.0, "turn": 0.85, "radius": 1.4, "pitch": 0.42, "bank": 0.0},
	ICE_COMET: {"cruise": 10.5, "fast": 18.0, "slow": 4.5, "dive": 10.5, "turn": 0.55, "radius": 1.9, "pitch": 0.42, "bank": 0.08, "gather": 0.65, "swing": 1.3},
	SURPRISE: {"cruise": 11.0, "fast": 17.5, "slow": 5.5, "dive": 11.0, "turn": 0.5, "radius": 2.6, "pitch": 0.35, "bank": 0.34, "gather": 0.85, "swing": 1.5},
}
# The starling is a little calmer by the moon than over the marsh.
const MOON_BIRD := {"turn": 0.95, "pitch": 0.42, "bank": 0.55}
const MAX_PITCH := 0.436  # about 25 degrees of climb or descent from the keys
const CLIMB_PITCH := 0.38
const DIVE_PITCH := -0.95
const Edge := preload("res://edge.gd")

var globe: RefCounted
var edge := Edge.new()
var landing := preload("res://landing.gd").new()
var mode := NONE
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var speed := 13.0
var turn_vel := 0.0
var bank := 0.0
var flap := 0.0
var dive_t := 0.0
var lowest := INF  # how close to the ground it ever came, for the self test
var sense := 1.0  # steering sensitivity: scales how fast it turns
var gentle := {}  # tighter limits on turning, leaning and climbing; empty everywhere but by the moon
var push := 0.0  # a short push forward, on top of the speed you ask for


func start(kind: int, at: Vector3, v: Vector3) -> void:
	landing.reset()
	push = 0.0
	gentle = TUNE[kind] if kind >= STAR else {}
	mode = kind
	pos = at
	var flat := Vector2(v.x, v.z)
	if flat.length() < 0.5:
		flat = Vector2(0, -1)
	yaw = atan2(-flat.x, -flat.y)
	pitch = clampf(atan2(v.y, flat.length()), -0.4, 0.4)
	speed = clampf(v.length(), TUNE[kind].slow, TUNE[kind].fast)
	turn_vel = 0.0
	dive_t = 0.0
	edge.side = 0.0
	_update_vel()


func forward() -> Vector3:
	if globe: return -attitude().z
	return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))


func attitude() -> Basis:
	return globe.frame * Basis(Vector3.UP,yaw) * Basis(Vector3.RIGHT,pitch)


func _update_vel() -> void:
	vel = forward() * speed


# steer: x turns right, y climbs. faster and slower are 0 to 1. up flaps up; dive is the falcon's stoop.
func step(dt: float, steer: Vector2, faster: float, slower: float, up: bool, dive: bool, ground: RefCounted) -> void:
	if mode == NONE:
		return
	if landing.state == landing.APPROACH and (not steer.is_zero_approx() or faster > 0 or slower > 0 or up or dive):
		landing.cancel(self, ground)
	elif landing.state == landing.REST and (up or steer.y > 0.0):
		landing.launch(self, ground)
	if landing.state != landing.AIR:
		landing.step(self, dt, steer, ground)
		return
	var tune: Dictionary = TUNE[mode]
	if dive and mode == HAWK:
		dive_t = maxf(dive_t, 0.9)
	dive_t = maxf(dive_t - dt, 0.0)
	var diving := dive_t > 0.0
	var radius: float = tune.radius

	# how fast: cruise, or faster / slower, or a long stoop
	var want: float = tune.cruise
	want = lerpf(want, tune.fast, clampf(faster, 0.0, 1.0))
	want = lerpf(want, 10.8 if globe and mode == BIRD else tune.slow, clampf(slower, 0.0, 1.0) * (1.0 - clampf(faster, 0.0, 1.0)))
	if up:
		want += 2.0
	if diving:
		want = tune.dive
	if globe and mode == ICE_COMET:
		want += 10.0 * smoothstep(0.1,1.35,-pitch)
	want += push
	speed = lerpf(speed, want, minf(dt * (1.6 if diving else gentle.get("gather", 1.1)), 1.0))
	# a dive keeps its speed for a moment after you pull out
	speed = maxf(speed, 0.0)

	if globe:
		globe.fly(self,dt,steer,up,MOON_BIRD if mode == BIRD else tune)
		return

	# turning: gentle, with a soft lag so it feels like a bird; with no key it eases back to straight
	var turn_goal := -clampf(steer.x, -1.0, 1.0) * float(gentle.get("turn", tune.turn)) * sense
	var swing := float(gentle.get("swing", 2.0))
	var pitch_goal := clampf(steer.y, -1.0, 1.0) * MAX_PITCH
	if up:
		pitch_goal = maxf(pitch_goal, CLIMB_PITCH)
	if diving:
		# a stoop: steeper and much faster, but still aimed where you point
		pitch_goal = clampf(clampf(steer.y, -1.0, 1.0) * MAX_PITCH - 0.5, DIVE_PITCH, -0.25)

	# look a little ahead and lift over what is coming, so you skim slopes and roofs
	var ahead := pos + Vector3(-sin(yaw), 0, -cos(yaw)) * maxf(speed * 0.9, 6.0)
	var rise: float = ground.height(ahead.x, ahead.z) + radius + 2.0 - pos.y
	if rise > 0.0:
		pitch_goal = maxf(pitch_goal, atan2(rise, maxf(speed * 0.9, 6.0)) * (0.6 if diving else 1.0))
	# the edge of the world: with your hands off it turns gently for home, and however you steer you
	# only ever slide along it
	var r := Vector2(pos.x, pos.z).length()
	var soft: float = ground.limit * 0.86
	if r > soft:
		if absf(steer.x) < 0.05:
			var home := atan2(pos.x, pos.z)  # the yaw that faces the middle
			turn_goal = clampf(angle_difference(yaw, home) * 0.8, -0.5, 0.5) * smoothstep(soft, ground.limit, r)
		var brisk := maxf(float(gentle.get("turn", tune.turn)) * 1.25, 0.8)
		var held := edge.turn(pos.x, pos.z, yaw, speed * cos(pitch), ground.limit, turn_goal, brisk)
		if held != turn_goal:
			swing = 5.0
			turn_goal = held
	turn_vel = lerpf(turn_vel, turn_goal, minf(dt * swing, 1.0))
	if pos.y > ground.ceiling - 40.0:
		pitch_goal = minf(pitch_goal, -(pos.y - (ground.ceiling - 40.0)) / 60.0)
	pitch = lerpf(pitch, clampf(pitch_goal, DIVE_PITCH, 0.85), minf(dt * (2.5 if diving else 1.2), 1.0))
	if not gentle.is_empty():
		pitch = clampf(pitch, -gentle.pitch, gentle.pitch)
	yaw = wrapf(yaw + turn_vel * dt, -PI, PI)
	bank = lerpf(bank, clampf(-turn_vel * speed * 0.045, -1.1, 1.1), minf(dt * 5.0, 1.0))
	if not gentle.is_empty():
		bank = clampf(bank, -gentle.bank, gentle.bank)
	flap = lerpf(flap, 1.0 if (up or faster > 0.3 or pitch > 0.25) and not diving else 0.0, minf(dt * 4.0, 1.0))
	_update_vel()
	vel = Edge.soften(pos.x, pos.z, vel, ground.limit)
	move(dt, ground)


# Move by vel, then slide over or along whatever is solid. Never below ground, never through a wall.
func move(dt: float, ground: RefCounted) -> void:
	var radius: float = TUNE[mode].radius
	var old := pos
	var p := pos + vel * dt
	var r := Vector2(p.x, p.z).length()
	if r > ground.limit:
		p.x *= ground.limit / r
		p.z *= ground.limit / r
	p.y = minf(p.y, ground.ceiling)
	var floor_y: float = ground.height(p.x, p.z) + radius
	if p.y < floor_y:
		var step_up := floor_y - old.y
		if step_up <= maxf(3.0, Vector2(p.x - old.x, p.z - old.z).length() * 2.5):
			# a slope or a low edge: ride up it
			p.y = floor_y
		else:
			# a wall: keep the part of the move that runs along it
			var along_x := Vector3(p.x, p.y, old.z)
			var along_z := Vector3(old.x, p.y, p.z)
			if ground.height(along_x.x, along_x.z) + radius <= p.y:
				p = along_x
				vel.z = 0.0
			elif ground.height(along_z.x, along_z.z) + radius <= p.y:
				p = along_z
				vel.x = 0.0
			else:
				p = Vector3(old.x, maxf(p.y, old.y + 9.0 * dt), old.z)  # caught in a corner: up and over
				vel.x = 0.0
				vel.z = 0.0
			p.y = maxf(p.y, ground.height(p.x, p.z) + radius)
			# bring the heading round to run along the wall, quickly but never at a jerk
			var flat := Vector2(vel.x, vel.z)
			if flat.length() > 0.5:
				yaw = wrapf(rotate_toward(yaw, atan2(-flat.x, -flat.y), dt * 2.6), -PI, PI)
		if vel.y < 0.0 and p.y >= floor_y - 0.01:
			pitch = maxf(pitch, 0.0)
	r = Vector2(p.x, p.z).length()
	if r > ground.limit:  # going round a wall may have led past the edge again
		p.x *= ground.limit / r
		p.z *= ground.limit / r
	pos = p
	lowest = minf(lowest, pos.y - (ground.height(pos.x, pos.z) + radius))
