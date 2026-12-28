extends RefCounted
## Plan once on a landing request. Follow the curved approach by distance,
## then brake, perch or launch. Normal flight remains in Pilot.

enum { AIR, APPROACH, REST, LAUNCH }
var state := AIR
var flare := 0.0
var folded := 0.0
var idle := 0.0
var scale := 1.0
var target := Vector3.ZERO
var _path := PackedVector3Array()
var _index := 0
var _remaining := 0.0
var _elapsed := 0.0
var _exit_yaw := 0.0
var seat := Callable()  # something moving to sit on: gives the place and heading, as a Transform3D
var _from := Vector3.ZERO


func reset() -> void:
	state = AIR
	flare = 0.0
	folded = 0.0
	idle = 0.0
	seat = Callable()
	_path.clear()


func toggle(p: RefCounted, g: RefCounted) -> void:
	match state:
		AIR:
			if p.globe:
				p.globe.approach(p)
				return
			scale = 2.22 if p.mode == p.HAWK else 1.0
			var spot := _choose(p, g)
			if spot.is_finite():
				target = spot
				target.y += scale * (0.44 if p.mode == p.HAWK else 0.34)
				_route(p, g)
				state = APPROACH
				p.dive_t = 0.0
		APPROACH: cancel(p, g)
		REST: launch(p, g)


# Glide over to a seat that moves, and ride there until you take off again.
func board(p: RefCounted, where: Callable) -> void:
	scale = 2.22 if p.mode == p.HAWK else 1.0
	seat = where
	_from = p.pos
	_elapsed = 0.0
	state = APPROACH


func _ride(p: RefCounted, dt: float) -> void:
	var there: Transform3D = seat.call()
	var at := there.origin + Vector3.UP * scale * (0.44 if p.mode == p.HAWK else 0.34)
	var heading := atan2(-there.basis.z.x, -there.basis.z.z)
	if state == APPROACH:
		_elapsed += dt
		var t := smoothstep(0.0, 1.0, _elapsed / 2.0)
		var old: Vector3 = p.pos
		p.pos = _from.lerp(at, t) + Vector3.UP * sin(t * PI) * 1.6
		p.vel = (p.pos - old) / maxf(dt, 0.0001)
		p.yaw = lerp_angle(p.yaw, heading, minf(dt * 3.0, 1.0))
		p.pitch = lerpf(p.pitch, 0.0, minf(dt * 4.0, 1.0))
		p.bank = lerpf(p.bank, 0.0, minf(dt * 4.0, 1.0))
		p.flap = 1.0 - t
		flare = smoothstep(0.7, 1.0, t)
		if _elapsed >= 2.0:
			state = REST
			p.speed = 0.0
			p.flap = 0.0
			p.turn_vel = 0.0
	else:
		p.pos = at
		p.vel = Vector3.ZERO
		p.yaw = heading


func cancel(p: RefCounted, g: RefCounted) -> void:
	if state != APPROACH:
		return
	if p.globe:
		if flare > 0.4 or p.globe.clearance(p.pos) < p.TUNE[p.mode].radius: launch(p,g)
		else: reset()
		return
	if seat.is_valid():
		reset()
		return
	if flare > 0.4 or p.pos.y < g.height(p.pos.x, p.pos.z) + p.TUNE[p.mode].radius:
		launch(p, g)
	else:
		reset()


func _heading(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func _choose(p: RefCounted, g: RefCounted) -> Vector3:
	var best := Vector3.INF
	var cost := INF
	var origin: Vector3 = p.pos
	var f := _heading(p.yaw)
	# Prefer a glide ahead. Over open water expand the search in all
	# directions until we find dry ground, including islands behind us.
	for r in range(12, 701, 5):
		if r > cost:
			break
		for j in 32:
			var angle := (j if j <= 16 else j - 32) * TAU / 32.0
			var spot := origin + f.rotated(Vector3.UP, angle) * r
			if Vector2(spot.x, spot.z).length() > g.limit - 6.0:
				continue
			var score := r + absf(angle) * (5.0 if r > 65 else 13.0)
			if score >= cost:
				continue
			var h: float = g.perch_height(spot, scale)
			if not is_finite(h):
				continue
			var drop := origin.y - h
			# Allow a climb out of a canal when everything nearby is higher.
			score += maxf(0, -drop + 1.0) * 3.0 + maxf(0, drop - r * 0.53) * 2.6
			# Avoid a steep drop immediately behind a wall.
			for d in [4, 8, 12]:
				var q := spot.move_toward(origin, d)
				score += 3.0 * maxf(0, g.height(q.x, q.z) - h - d * 0.42)
			if score < cost:
				cost = score
				best = Vector3(spot.x, h, spot.z)
	# A roof, a lamp or a bough made for sitting on is nicer than plain ground, if one is near.
	for spot: Vector3 in g.perches:
		var to := (spot - origin) * Vector3(1, 0, 1)
		var r := to.length()
		if r < 7.0 or r > 80.0:
			continue
		var drop := origin.y - spot.y
		var score := r * 0.6 + absf(f.angle_to(to)) * 9.0 - 14.0 + maxf(0, -drop + 1.0) * 3.0 + maxf(0, drop - r * 0.53) * 2.6
		if score < cost:
			cost = score
			best = spot
	return best


func _route(p: RefCounted, g: RefCounted) -> void:
	var start: Vector3 = p.pos
	var f := _heading(p.yaw)
	var flat := (target - start) * Vector3(1, 0, 1)
	var distance := flat.length()
	var lead := minf(distance * 0.4, 20.0)
	var side := f.cross(Vector3.UP)
	# Bow the path out for a U-turn so it never doubles back on itself.
	var bow := side * signf(1.0 if side.dot(flat) >= 0 else -1.0) * lead * maxf(0, -f.dot(flat.normalized())) * 1.8
	var c1 := start + f * lead
	var c2 := start + flat * 0.66 + bow
	var count := ceili((distance + lead * 2) * 1.6)
	_path.clear()
	_path.append(start)
	for i in range(1, count):
		var t := i / float(count)
		var v := start.bezier_interpolate(c1, c2, target, t)
		var xz := Vector2(v.x, v.z).limit_length(g.limit - 0.5)
		v.x = xz.x
		v.z = xz.y
		var left := Vector2(v.x - target.x, v.z - target.z).length()
		var out := Vector2(v.x - start.x, v.z - start.z).length()
		var clear := smoothstep(0, 5 * scale, left)
		var floor_y: float = g.height(v.x, v.z)
		var normal := (v - _path[-1]).cross(Vector3.UP).normalized()
		for k in [-1.0, -0.5, 0.5, 1.0]:
			var q: Vector3 = v + normal * (k * 1.52 * scale)
			floor_y = maxf(floor_y, g.height(q.x, q.z))
		v.y = maxf(lerpf(start.y, target.y, t), lerpf(target.y, floor_y + scale * lerpf(0.82, 1.45, smoothstep(0, 5 * scale, out)), clear))
		# Ease the last few metres to a level touchdown.
		v.y = lerpf(target.y, v.y, smoothstep(0, 2.5 * scale, left))
		v.y = maxf(v.y, g.height(v.x, v.z) + 0.22 * scale)
		if out > 0.01:
			_path.append(v)
	_path.append(target)
	# Carry clearance backwards before a tall obstacle and forwards beyond it.
	for pass_id in 2:
		var step := 1 if pass_id else -1
		var first := 1 if pass_id else _path.size() - 2
		var stop := _path.size() - 1 if pass_id else 0
		for i in range(first, stop, step):
			var q := _path[i - step]
			var d := Vector2(q.x - _path[i].x, q.z - _path[i].z).length()
			_path[i].y = maxf(_path[i].y, q.y - d * 0.70)
	_index = 1
	_remaining = 0.0
	for i in range(1, _path.size()):
		_remaining += _path[i].distance_to(_path[i-1])


func _approach(p: RefCounted, dt: float) -> void:
	var cruise: float = p.TUNE[p.mode].cruise
	var goal := minf(cruise + 7 * smoothstep(45, 120, _remaining), sqrt(15 * _remaining))
	# Ease into steep segments, especially near touchdown.
	for i in range(_index, mini(_path.size(), _index + 8)):
		var slope := absf(_path[i-1].direction_to(_path[i]).y)
		var climb_limit := lerpf(1.35, 7.5, smoothstep(0, 9 * scale, _remaining))
		goal = minf(goal, climb_limit / maxf(0.01, slope) + (i - _index) * 0.5)
	p.speed = minf(move_toward(p.speed, goal, dt * 16), goal + 1.0)
	var step := minf(_remaining, dt * p.speed)
	_remaining -= step
	var old: Vector3 = p.pos
	while _index < _path.size():
		var d: float = p.pos.distance_to(_path[_index])
		if d > step:
			p.pos = p.pos.move_toward(_path[_index], step)
			break
		p.pos = _path[_index]
		step -= d
		_index += 1
	flare = 1.0 - smoothstep(0, 5.0 * scale, _remaining)
	p.vel = (p.pos - old) / maxf(dt, 0.0001)
	var dir: Vector3 = p.vel.normalized()
	var turn := 0.0
	if Vector2(dir.x, dir.z).length() > 0.05:
		turn = angle_difference(p.yaw, atan2(-dir.x, -dir.z))
	p.yaw += clampf(turn, -dt * 1.8, dt * 1.8)
	p.bank = lerpf(p.bank, -clampf(turn * 3, -0.55, 0.55) * (1-flare), minf(1, dt * 6))
	p.pitch = lerpf(p.pitch, asin(clampf(dir.y, -0.75, 0.75)) * (1-flare), minf(1, dt * 7))
	p.flap = maxf(smoothstep(0.03, 0.4, dir.y), sin(PI * flare) * 0.85)
	if _remaining < 0.002:
		state = REST
		p.pos = target
		p.vel = Vector3.ZERO
		p.speed = 0.0
		p.pitch = 0.0
		p.bank = 0.0
		p.turn_vel = 0.0
		p.flap = 0.0
		flare = 1.0
		idle = 0.0


func launch(p: RefCounted, g: RefCounted) -> void:
	if p.globe:
		state = LAUNCH
		_elapsed = 0
		return
	# Prefer the bird's heading unless a wall or the edge of the world blocks it.
	var best := INF
	for j in range(-8, 8):
		var yaw: float = p.yaw + j * PI / 8.0
		var cost := absf(j) * 0.6
		for d in [2, 4, 7, 10, 14]:
			var q: Vector3 = p.pos + _heading(yaw) * d
			if Vector2(q.x, q.z).length() > g.limit - 1:
				cost += 100
			cost += maxf(0, g.height(q.x, q.z) + scale - p.pos.y - d * 0.42)
		if cost < best:
			best = cost
			_exit_yaw = yaw
	state = LAUNCH
	seat = Callable()
	_elapsed = 0.0


func step(p: RefCounted, dt: float, steer: Vector2, g: RefCounted) -> void:
	if p.globe:
		p.globe.land_step(p,dt,steer)
		return
	match state:
		APPROACH:
			if seat.is_valid():
				_ride(p, dt)
			else:
				_approach(p, dt)
		REST:
			if seat.is_valid():
				_ride(p, dt)
			else:
				p.yaw -= steer.x * dt * 1.2
			folded = move_toward(folded, 1.0, dt * 2.8)
			idle += dt
		LAUNCH:
			_elapsed += dt
			var t := minf(1, _elapsed / 0.92)
			folded = move_toward(folded, 0.0, dt * 3.6)
			flare = move_toward(flare, 0.0, dt * 2.6)
			var turn := angle_difference(p.yaw, _exit_yaw)
			p.yaw += clampf(turn, -dt * 4, dt * 4)
			p.flap = 1.0
			p.pitch = (0.62 - 0.23 * t) * smoothstep(0, 0.38, t)
			p.speed = p.TUNE[p.mode].cruise * smoothstep(0.0, 1.0, t)
			p.vel = _heading(p.yaw) * p.speed * maxf(0, cos(turn)) + Vector3.UP * (4.5 + 2.0 * t)
			var ahead: Vector3 = p.pos + _heading(p.yaw) * (scale + p.speed * dt)
			if g.height(ahead.x, ahead.z) > p.pos.y - 0.20 * scale or Vector2(ahead.x, ahead.z).length() > g.limit:
				p.vel = Vector3.UP * p.vel.y
			p.pos += p.vel * dt
			if t >= 1.0:
				reset()
