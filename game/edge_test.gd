extends RefCounted
## Self test of the soft edge: in every place, as everyone you can be, keep steering outward and see
## that you only slide along it, with no bump and no jerk of the camera. Run by selftest.gd.

const West := preload("res://west.gd")
const DT := 1.0 / 30.0
# 0 and 0 is hands off; the rest hold the stick over, and OUT always steers straight at the edge
const OUT := Vector2(9, 0)
const WAYS := [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0.4, 0.2), OUT]

var t: Node
var m: Node
var w: Node


func ok(yes: bool, label: String) -> void:
	if not yes:
		t._p("FAIL edge " + label)
		t.failures += 1


func run(from: Node) -> void:
	t = from
	m = t.m
	w = m.west
	var was_auto: bool = m.auto_evening
	m.auto_evening = false
	for where: String in m.grounds:
		m.set_place(where)
		for kind in ([m.Pilot.BIRD, m.Pilot.STAR, m.Pilot.ICE_COMET, m.Pilot.SURPRISE] if where == m.MOON else [m.Pilot.BIRD, m.Pilot.HAWK]):
			_fly(where, kind)
	m.set_place(m.MARSH)
	m.set_place(m.WEST)
	w.dust.storms = false
	_on_foot("the horse", w.start_ride, w.horse, 2)
	_on_foot("the sheriff", w.start_law, w.law.man, 1)
	m.set_place(m.MARSH)
	m.auto_evening = was_auto
	t._p("edge checks complete")


func _fly(where: String, kind: int) -> void:
	var g: RefCounted = m.grounds[where]
	m.stop_flying()
	m.start_flying(kind)
	var p: RefCounted = m.pilot
	ok(p.mode == kind, "nobody to fly as in " + where)
	var round_world: bool = where == m.MOON
	var limit: float = m.moon.flight.OUTER if round_world else g.limit
	var far := 0.0
	var bump := 0.0
	var spin := 0.0
	var lurch := 0.0
	var tilt := 0.0
	var along := 0.0
	var high: float = minf(g.ceiling - 45.0, 110.0)
	for k in WAYS.size():
		var way: Vector2 = WAYS[k]
		var a := k * 1.3 + 0.7
		p.pos = Vector3(cos(a), 0, sin(a)) * g.limit * 0.74 + Vector3.UP * high
		p.yaw = atan2(-cos(a), -sin(a))
		p.pitch = 0.0
		p.turn_vel = 0.0
		p.speed = p.TUNE[kind].fast
		if round_world:
			var n := Vector3.UP.rotated(Vector3.RIGHT,a)
			p.pos = m.moon.flight.CENTER + n*(m.moon.flight.OUTER-1.0)
			m.moon.flight.begin(p,Vector3.RIGHT)
		p._update_vel()
		m.look_yaw = 0.0
		m.look_pitch = 0.0
		m.chase_fwd = p.forward()
		m._chase_camera(1.0)
		var at: Vector3 = p.pos
		var v := Vector3.ZERO
		var cam: Transform3D = m.cam.global_transform
		var cam_v := Vector3.ZERO
		for i in 1050:
			var steer := way
			if way == OUT and round_world: steer = Vector2.UP * -1
			elif way == OUT:
				steer = Vector2(clampf(-angle_difference(p.yaw, atan2(-p.pos.x, -p.pos.z)) * 4.0, -1.0, 1.0), 0)
			m.fly_override = {"steer": steer, "faster": 1.0, "dive": kind == m.Pilot.HAWK and i % 300 < 40}
			var turned: float = p.yaw
			m._fly(DT)
			m._chase_camera(DT)
			var r := Vector2(p.pos.x, p.pos.z).length()
			if round_world: r = p.pos.distance_to(m.moon.flight.CENTER)
			far = maxf(far, r)
			var now: Vector3 = (p.pos - at) / DT
			var cam_now: Vector3 = (m.cam.global_position - cam.origin) / DT
			# clear of the hills and trees, which have a feel of their own
			var free: bool = p.pos.y > _roof(g, p.pos) + 5.0 and m.cam.global_position.y > _roof(g, m.cam.global_position) + 5.0
			if round_world: free = m.moon.flight.clearance(p.pos) > 10
			if i > 30 and r > g.limit * 0.8 and free:
				bump = maxf(bump, Vector2(now.x - v.x, now.z - v.z).length() / DT)
				lurch = maxf(lurch, cam_now.distance_to(cam_v) / DT)
				spin = maxf(spin, absf(angle_difference(turned, p.yaw)) / DT)
				tilt = maxf(tilt, absf(m.cam.global_basis.x.dot(m.moon.flight.frame.y if round_world else Vector3.UP)))
			if way == OUT and i > 600:
				along += (now.length() if round_world else Vector2(now.x, now.z).length()) / 450.0
			at = p.pos
			v = now
			cam = m.cam.global_transform
			cam_v = cam_now
	m.fly_override = {}
	m.stop_flying()
	t._p("edge of %s as %d: %.1f of %.0f, bump %.0f, camera %.0f, turns %.2f a second, still sliding at %.0f" % [where, kind, far, limit, bump, lurch, spin, along])
	ok(far <= limit + 0.1, "%s as %d holds (%.1f of %.0f)" % [where, kind, far, limit])
	ok(bump < 75.0 and lurch < 75.0, "%s as %d is soft (%.0f, %.0f)" % [where, kind, bump, lurch])
	ok(spin < 2.0 and tilt < 0.0005, "%s as %d turns gently (%.2f)" % [where, kind, spin])
	ok(along > p.TUNE[kind].slow, "%s as %d slides on (%.1f)" % [where, kind, along])


# The highest thing close by.
func _roof(g: RefCounted, at: Vector3) -> float:
	var top := -INF
	for o: Vector2 in [Vector2.ZERO, Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6)]:
		top = maxf(top, g.height(at.x + o.x, at.z + o.y))
	return top


func _on_foot(who: String, begin: Callable, body: Node3D, pace: int) -> void:
	begin.call()
	var most: float = w.LIMIT / West.SCALE
	var far := 0.0
	var skid := 0.0
	var spin := 0.0
	var hop := 0.0
	for k in 6:
		var a := k * 1.05 + 0.2
		var dir := Vector3(cos(a), 0, sin(a))
		var back := k == 5  # the last one goes at it backward
		body.put(w.west.push_out(West.MIDDLE + dir * (most * (0.97 if back else 0.8)), 0.9, 0.0), atan2(-dir.x, -dir.z) + (PI if back else 0.0))
		w.camera(1.0)
		var want := Vector2([0.0, 1.0, -1.0, 0.0, 0.3, 0.0][k], -1.0 if back else 1.0)
		w.ride = {"want": want, "pace": pace}
		w.law.control = {"want": want, "run": true, "spot": Vector2(0.5, 0.4)}
		var cam: Transform3D = m.cam.global_transform
		for i in 750:
			if k == 3:  # always straight at it
				var off := angle_difference(body.yaw, atan2(-(body.pos.x - West.MIDDLE.x), -(body.pos.z - West.MIDDLE.z)))
				w.ride.want.x = clampf(-off * 4.0, -1.0, 1.0)
				w.law.control.want.x = w.ride.want.x
			var was: Vector3 = body.pos
			w.step(DT)
			w.camera(DT)
			far = maxf(far, ((body.pos - West.MIDDLE) * Vector3(1, 0, 1)).length())
			var free: bool = w.west.push_out(body.pos, 1.2, 0.0).distance_to(body.pos) < 0.001
			if free and i > 5:
				skid = maxf(skid, absf(was.distance_to(body.pos) / DT - absf(body.speed)))
			spin = maxf(spin, cam.basis.z.angle_to(m.cam.global_basis.z) / DT)
			hop = maxf(hop, cam.origin.distance_to(m.cam.global_position) / DT)
			cam = m.cam.global_transform
	w.ride = {}
	w.law.control = {}
	w.stop_ride()
	t._p("edge of the prairie for %s: %.1f of %.1f m, feet off by %.2f m/s, camera turns %.2f, moves %.0f" % [who, far, most, skid, spin, hop])
	ok(far <= most + 0.05, who + " stays on the prairie (%.1f of %.1f)" % [far, most])
	ok(skid < 0.8, who + " never runs on the spot (%.2f)" % skid)
	ok(spin < 1.6 and hop < 34.0, who + " has a calm camera there (%.2f, %.0f)" % [spin, hop])
