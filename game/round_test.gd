extends RefCounted

const Pilot := preload("res://pilot.gd")
const Flight := preload("res://moon_flight.gd")
const C := Flight.CENTER
const ALL := [Pilot.BIRD,Pilot.STAR,Pilot.ICE_COMET,Pilot.SURPRISE]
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

func horizon() -> void:
	# Track the centre of Earth for a north/south circuit, then test the
	# line from below the ring plane out past the limb.
	var seen := true
	var crossings := 0
	for j in 361:
		var eye := C+Vector3.UP.rotated(Vector3.RIGHT,deg_to_rad(j))*190
		var near := Geometry3D.get_closest_point_to_segment(C,eye,w.earth.position)
		var clear: bool = near.distance_to(C)>g.radius((near-C).normalized())
		if clear != seen: crossings += 1
		seen = clear
	check(crossings==2 and seen,"Earth sets and rises")
	var ring := Vector3(210,w.World.RING_Y,0)
	var below := C+Vector3(305,-115,0)
	check(below.distance_to(C)<g.OUTER and Geometry3D.get_closest_point_to_segment(C,below,ring).distance_to(C)>g.crest,"outer orbit sees underside of rings")

func encounters() -> void:
	var i: int = w.stone_at.size()-1
	var at: Vector3 = w.stone_at[i]
	var n := (at-C).normalized()
	var way := n.cross(Vector3.UP).normalized()
	start(Pilot.ICE_COMET,n,way,at.distance_to(C))
	var before: int = w.bumps
	p.pos = at-way*2.0
	w._move_stones(1.0/60)
	check(w.bumps>before and w.stone_vel[i].dot(way)>0,"underside stone")
	var wishes: int = w.wishes
	p.pos = w.comet_spot(3,w.comet_a[3])
	w._move_comets(1.0/60)
	check(w.wishes>wishes,"underside comet")
	p.pos = C+Vector3.DOWN*166
	p.speed = 0
	for j in 220: w._secrets(1.0/60)
	check(w._hover==0,"distant crater stays quiet")

func lee() -> void:
	if not g.far_side: return
	var solids: Array = g.far_side.solids()
	for k in range(2,solids.size(),3):
		var s: Array = solids[k]
		var n: Vector3 = s[0]
		var crown: Vector3 = g.far_side.point(s)
		start(Pilot.BIRD,n,n.cross(Vector3.UP).normalized(),crown.distance_to(C)+s[2]+0.5)
		w.slide(1.0/60)
		check(p.pos.distance_to(crown)>=s[2]+0.899,"crystal crown %d" % k)
	for spot in g.far_side.perches():
		check(absf(g.clearance(g.far_side.point(spot)))<0.02,"far ground matches perch")
	t._p("round lee: %d crowns, %d perches" % [solids.size()/3,g.far_side.perches().size()])

func controls() -> void:
	m.fly_override = {}
	var dt := 1.0/60
	for n in [Vector3.UP,Vector3.RIGHT,Vector3.DOWN]:
		for device in 5:
			start(Pilot.BIRD,n,Vector3.FORWARD,191)
			m.fly_steer = Vector2.ZERO
			var left: Vector3 = -m.cam.global_basis.x
			var at: Vector2 = t.get_viewport().get_visible_rect().size*0.5
			match device:
				0: t._hold(KEY_A,true)
				1: t._axis(JOY_AXIS_LEFT_X,-1)
				2: t._axis(JOY_AXIS_RIGHT_X,-1)
				3,4:
					t._mouse_button(true,at,false,MOUSE_BUTTON_RIGHT)
					var e := InputEventMouseMotion.new()
					e.position = at
					e.relative = Vector2(-90 if device==3 else -900,0)
					e.button_mask = MOUSE_BUTTON_MASK_RIGHT
					t.get_viewport().push_input(e,true)
			for k in 30:
				m._fly(dt)
				m._chase_camera(dt)
			check((-m.cam.global_basis.z).dot(left)>0.01,"left view device %d" % device)
			check((p.forward().dot(left)>0.01)==(device<2),"turn vs look %d" % device)
			match device:
				0: t._hold(KEY_A,false)
				1: t._axis(JOY_AXIS_LEFT_X,0)
				2: t._axis(JOY_AXIS_RIGHT_X,0)
				3,4: t._mouse_button(false,at,false,MOUSE_BUTTON_RIGHT)
	start(Pilot.BIRD,Vector3.DOWN,Vector3.LEFT,190)
	for k in 240: tick(dt,Vector2(0,1),true)
	for kind in [Pilot.STAR,Pilot.ICE_COMET,Pilot.SURPRISE,Pilot.BIRD]:
		var before: Transform3D = m.cam.global_transform
		m.start_flying(kind)
		m._chase_camera(dt)
		check(before.basis.z.angle_to(m.cam.global_basis.z)<0.03 and before.origin.distance_to(m.cam.global_position)<1,"switch in climb")
	m.stop_flying()
	g.reset_sky(m)

func run(test: Node) -> void:
	t = test
	m = t.m
	m.auto_evening = false
	if m.menu.visible: m.toggle_menu()
	m.set_place(m.MOON)
	w = m.moon
	g = w.flight
	p = m.pilot
	if "--flock" in OS.get_cmdline_user_args():
		endurance()
		return
	landings()
	encounters()
	horizon()
	lee()
	controls()
	if "--land" in OS.get_cmdline_user_args(): return
	for kind in ALL:
		for fps in [60,30]: laps(kind,fps)
	if "--flight" not in OS.get_cmdline_user_args(): endurance()

func endurance() -> void:
	var f: RefCounted = m.flock
	f.lift_off()
	f.set_count(3120)
	var count: int = f.n
	var dt := 1.0/30
	start(Pilot.BIRD,Vector3.UP,Vector3.FORWARD,195)
	var last := PackedVector3Array()
	last.resize(count)
	var low := INF
	var farthest := 0.0
	var separation := 0.0
	var stuck := 0
	var seconds := 3600 if "--hour" in OS.get_cmdline_user_args() else 600
	for j in 30*seconds:
		p.step(dt,Vector2.ZERO,(j/900)%2,0,false,false,w.ground)
		g.escort(m,dt)
		f.step(dt)
		var x: PackedFloat32Array = f.px
		var y: PackedFloat32Array = f.py
		var z: PackedFloat32Array = f.pz
		var sky: Transform3D = m.flock_inst.transform
		var offset := (sky.origin-C).dot(sky.basis.y)
		separation = maxf(separation,(sky*f.center).distance_to(p.pos))
		var sample := j%90 == 0
		for i in count:
			low = minf(low,y[i]+offset)
			var at := Vector3(x[i],y[i],z[i])
			if not at.is_finite() or at.length_squared()>100000:
				check(false,"lost bird %d at %d" % [i,j])
				return
			if sample:
				farthest = maxf(farthest,at.distance_to(Vector3(0,56,0)))
				if j>0 and at.distance_squared_to(last[i])<0.0001: stuck += 1
				last[i] = at
		if j%1800==0: t._p("flock %ds low %.2f crest %.2f spread %.1f stuck %d" % [j/30,low,g.crest,farthest,stuck])
	t._p("maximum distance to flock centre %.1f m" % separation)
	check(separation<135,"flock follows the flyer")
	check(f.n==count and low>g.crest+3 and stuck==0 and farthest<230,"flock bounds")
	t._p("flock %ds %d groups complete" % [seconds,count])
