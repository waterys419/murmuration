extends RefCounted

const Pilot := preload("res://pilot.gd")
const Flight := preload("res://moon_flight.gd")
const C := Flight.CENTER
const ALL := [Pilot.BIRD,Pilot.STAR,Pilot.ASTEROID,Pilot.SURPRISE]
var t: Node
var m: Node
var w: Node
var p: RefCounted
var g: RefCounted
var worst := 0.0
var roll := 0.0
var jump := 0.0
var minimum := INF

func check(value: bool, text: String) -> void:
	if not value:
		t._p("FAIL round "+text)
		t.failures += 1

func start(kind: int, n: Vector3, heading: Vector3, r: float) -> void:
	p.start(kind,C+n*r,heading*Pilot.TUNE[kind].cruise)
	g.begin(p,heading)
	w.actors.select(kind)
	m.look_yaw = 0
	m.look_pitch = 0
	m._chase_camera(1)

func tick(dt: float, steer: Vector2, fast: bool) -> void:
	var before: Transform3D = m.cam.global_transform
	p.step(dt,steer,float(fast),float(not fast),false,false,w.ground)
	w.slide(dt)
	m._chase_camera(dt)
	var now: Transform3D = m.cam.global_transform
	var n: Vector3 = (p.pos-C).normalized()
	var delta := before.basis.transposed()*now.basis
	var v := Vector3(delta.y.z-delta.z.y,delta.z.x-delta.x.z,delta.x.y-delta.y.x)
	worst = maxf(worst,atan2(v.length(),delta.x.x+delta.y.y+delta.z.z-1))
	roll = maxf(roll,absf(now.basis.x.dot(n)))
	jump = maxf(jump,before.origin.distance_to(now.origin))
	minimum = minf(minimum,g.clearance(p.pos)-Pilot.TUNE[p.mode].radius)

func laps(kind: int, fps: int) -> void:
	worst = 0
	roll = 0
	jump = 0
	var dt := 1.0/fps
	var duration := 0.0
	for i in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP,i*PI/4)
		for fast in [false,true]:
			start(kind,Vector3.UP,way,185)
			var bottom := false
			for k in 340*fps:
				tick(dt,Vector2.ZERO,fast)
				if g.frame.y.y < -0.999: bottom = true
				if bottom and g.frame.y.y > 0.99999:
					duration = maxf(duration,k*dt)
					break
			check(bottom and g.frame.y.y > 0.9999,"lap %d/%d/%s" % [kind,i,fast])
			var left: Vector3 = -m.cam.global_basis.x
			for k in fps/2: tick(dt,Vector2.LEFT,fast)
			check(p.forward().dot(left)>0,"left stays left")
	start(kind,Vector3.DOWN,Vector3.FORWARD,200)
	for sign_y in [1,-1]:
		var vertical := false
		for k in 10*fps:
			tick(dt,Vector2(0,sign_y),true)
			if p.forward().dot(g.frame.y)*sign_y > 0.999: vertical = true
		check(vertical,"vertical %d" % sign_y)
	t._p("round %d @%d slow %.1fs max %.3f deg, step %.3fm, roll %.6f" % [kind,fps,duration,rad_to_deg(worst),jump,roll])
	check(worst < 1.5*dt and roll < 0.0005 and jump < 60*dt,"camera bounds")
	check(minimum > -0.005,"terrain clearance %.4f" % minimum)
	if kind == Pilot.BIRD: check(duration >= 60 and duration < 120,"slow lap duration")

func landings() -> void:
	for i in 20:
		var n := Vector3.UP.rotated(Vector3.RIGHT,PI*i/19).rotated(Vector3.UP,i*2.4)
		start(ALL[i%4],n,Vector3.RIGHT.rotated(Vector3.UP,i*2.4),190)
		m._land_button()
		for j in 480:
			p.step(1.0/60,Vector2.ZERO,0,0,false,false,w.ground)
			m._chase_camera(1.0/60)
			if p.landing.state == p.landing.REST: break
		check(p.landing.state == p.landing.REST and absf(g.clearance(p.pos)-g.feet(p))<0.03,"rest %d" % i)
		m._land_button()
		for j in 60: p.step(1.0/60,Vector2.ZERO,0,0,false,false,w.ground)
		check(p.landing.state == p.landing.AIR and g.clearance(p.pos)>3,"takeoff %d" % i)
	t._p("round landings: 20")

func run(test: Node) -> void:
	t = test
	m = t.m
	m.auto_evening = false
	if m.menu.visible: m.toggle_menu()
	m.set_place(m.MOON)
	w = m.moon
	g = w.flight
	p = m.pilot
	landings()
	if "--land" in OS.get_cmdline_user_args(): return
	for kind in ALL:
		for fps in [60,30]: laps(kind,fps)
