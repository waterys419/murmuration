extends RefCounted
## Coordinates stay in the moon's rest frame. Local -Z is transported north,
## not geographic north. Only steering rotates the pilot relative to it.
const World := preload("res://moon_world.gd")
const CENTER := Vector3(0, World.MOON_Y, 0)
const R := World.MOON_R
const OUTER := 370.0
var garden: Node
var shattered := {}
var cap: TriangleMesh
var far_side: Node3D
var frame := Basis.IDENTITY
var heading := 0.0
var elevation := 0.0
var distance := 0.0

func radius(n: Vector3) -> float:
	if far_side != null: return R + far_side.height(n)
	if n.y > 0.248:
		var origin := CENTER+n*205
		var hit := cap.intersect_ray(origin,-n)
		# On an exact triangle edge the two tests can both round outwards.
		if hit.is_empty():
			hit = cap.intersect_ray(origin+Vector3(0.001,0,0.001),-n)
		if not hit.is_empty(): return (hit.position as Vector3).distance_to(CENTER)
	return R

func clearance(at: Vector3) -> float:
	var off := at - CENTER
	return off.length() - radius(off.normalized())

func carry(n: Vector3) -> void:
	var axis := frame.y.cross(n)
	var sine := axis.length()
	if sine > 0.0000001:
		frame = frame.rotated(axis / sine, atan2(sine, frame.y.dot(n))).orthonormalized()
	elif frame.y.dot(n) < 0.0: # only possible on a teleport
		frame = frame.rotated(frame.x, PI)

func begin(p, v: Vector3) -> void:
	if garden: garden.reset()
	var n: Vector3 = (p.pos - CENTER).normalized()
	carry(n)
	var flat := v.slide(n)
	if flat.length_squared() > 0.001:
		frame = Basis.looking_at(flat.normalized(), n)
	p.yaw = 0.0
	p.pitch = clampf(atan2(v.dot(n),flat.length()),-0.4,0.4)
	p._update_vel()
	distance = 0.0

func lift(p, margin: float) -> void:
	var off: Vector3 = p.pos - CENTER
	var n := off.normalized()
	p.pos = CENTER + n * clampf(off.length(),radius(n) + margin,OUTER)
	carry(n)

func fly(p, dt: float, steer: Vector2, up: bool, tune: Dictionary) -> void:
	carry((p.pos - CENTER).normalized())
	var turn := -clampf(steer.x,-1,1) * float(tune.turn) * float(p.sense)
	p.turn_vel = lerpf(p.turn_vel,turn,1.0-exp(-dt*float(tune.get("swing",2.0))))
	p.yaw = wrapf(p.yaw + p.turn_vel * dt,-PI,PI)
	var bank := float(tune.bank)
	p.bank = lerpf(p.bank,clampf(-p.turn_vel*p.speed*0.045,-bank,bank),1.0-exp(-dt*5.0))
	var climb := clampf(steer.y,-1,1)
	var aim := climb * lerpf(float(tune.pitch),PI/2,smoothstep(0.68,1.0,absf(climb)))
	if up: aim = maxf(aim,0.38)
	var off: Vector3 = p.pos - CENTER
	var r := off.length()
	var body: float = p.TUNE[p.mode].radius
	var tangent := -frame.rotated(frame.y,p.yaw).z
	var comet: bool = p.mode == p.ICE_COMET and garden != null
	if comet and garden.age < garden.RECOVERY:
		garden.recover(p,dt,tangent,body)
		return
	if comet and climb > -0.1 and p.pitch >= -0.07: garden.armed = true
	var strike: bool = comet and garden.armed and (climb < -0.1 or p.pitch < -0.07)
	var ahead := (off + tangent * maxf(p.speed*0.65,5.0)).normalized()
	var floor_r := radius(frame.y) + body
	var rise := radius(ahead) + body + 1.4 - r
	if not strike and rise > 0.0: aim = maxf(aim, minf(0.65,atan2(rise,6.0)))
	aim = minf(aim, PI/2 * smoothstep(0,32,OUTER-r))
	p.pitch = lerpf(p.pitch,aim,1.0-exp(-dt*1.55))
	p.pitch = clampf(p.pitch,-PI/2*(1.0 if strike else smoothstep(0,10,r-floor_r)),PI/2*smoothstep(0,15,OUTER-r))
	p.flap = lerpf(p.flap,1.0 if up or p.speed > 16 or p.pitch > 0.25 else 0.0,minf(dt*4,1))
	var travel: float = p.speed * dt
	var arc := travel * cos(p.pitch) / r
	var n := (frame.y*cos(arc) + tangent*sin(arc)).normalized()
	var ground_r := radius(n) + body
	p.pos = CENTER + n * clampf(r + travel*sin(p.pitch),ground_r,OUTER)
	carry(n)
	if strike and r+travel*sin(p.pitch)<=ground_r:
		garden.impact(p,n,(ground_r-floor_r)/maxf(dt,0.001)-p.speed*sin(p.pitch))
	p._update_vel()
	p.lowest = minf(p.lowest,p.pos.distance_to(CENTER)-ground_r)

# Heading and elevation are filtered in the transported frame, independently
# of vertical velocity. No projection of a vertical forward vector onto a pole.
func camera(m, dt: float, settings: Dictionary) -> void:
	var p = m.pilot
	carry((p.pos-CENTER).normalized())
	m._ease_look(dt)
	var rest: float = p.landing.folded
	var d := lerpf(settings.dist,1.75*p.landing.scale,rest)
	var h := lerpf(settings.height,0.32*p.landing.scale,rest)
	var yaw: float = p.yaw + m.look_yaw
	var angle := clampf(p.pitch*0.72 - atan2(h,d) - m.look_pitch,-1.28,1.2)
	var available := clearance(p.pos)
	if angle > 0: angle = minf(angle,atan2(maxf(0,available-1.2),d))
	if dt >= 1 or distance == 0:
		heading = yaw
		elevation = angle
		distance = d
	else:
		var rate := maxf(1.05,absf(p.turn_vel)+0.05) if absf(m.look_yaw) < 0.001 else 2.6
		var delta := angle_difference(heading,yaw)
		# At exactly half a turn either direction is shortest. Honour the
		# drag direction even when one mouse event reached the end stop.
		if is_equal_approx(absf(delta),PI) and absf(m.look_yaw)>0.01:
			delta = signf(m.look_yaw)*PI
		heading = wrapf(heading + clampf(delta*(1-exp(-dt*settings.turn*1.8)),-rate*dt,rate*dt),-PI,PI)
		elevation = move_toward(elevation,lerpf(elevation,angle,1-exp(-dt*settings.smooth)),dt*0.72)
		distance = lerpf(distance,d,1-exp(-dt*settings.smooth))
	var view := frame * Basis(Vector3.UP,heading) * Basis(Vector3.RIGHT,elevation)
	var eye: Vector3 = p.pos + view.z*distance
	var n := (eye-CENTER).normalized()
	var safe := radius(n)+lerpf(1.0,0.23,rest)
	if eye.distance_to(CENTER) < safe: eye = CENTER+n*safe
	m.cam.global_transform = Transform3D(view,eye)
	m.chase_fwd = -view.z

var obstacles: Array
var loose: PackedVector3Array
var sizes: Array
var duration := 0.0

func feet(p) -> float:
	return 0.34 if p.mode == p.BIRD else float(p.TUNE[p.mode].radius)

func open(at: Vector3, margin: float) -> bool:
	if garden and not garden.clear_glide(at,at,margin): return false
	for s in obstacles:
		if at.distance_squared_to(s[0]) < pow(float(s[1])+margin,2): return false
	for i in loose.size():
		if shattered.has(i): continue
		if at.distance_squared_to(loose[i]) < pow(float(sizes[i][1])+margin,2): return false
	return true

func clear_path(a: Vector3,b: Vector3,body: float) -> bool:
	if garden and not garden.clear_glide(a,b,body): return false
	for s in obstacles:
		var near := Geometry3D.get_closest_point_to_segment(s[0],a,b)
		if near.distance_to(s[0]) < body+float(s[1])-0.02: return false
	for i in loose.size():
		if shattered.has(i): continue
		var near := Geometry3D.get_closest_point_to_segment(loose[i],a,b)
		if near.distance_to(loose[i]) < body+float(sizes[i][1])*0.95-0.02: return false
	return true

func approach(p) -> void:
	var l = p.landing
	carry((p.pos-CENTER).normalized())
	var forward := -frame.rotated(frame.y,p.yaw).z
	var body: float = p.TUNE[p.mode].radius
	# Prefer a short glide in front. Move around a crystal, never onto it.
	for k in 160:
		var ahead := 10.0 if k == 0 else 2.4 * sqrt(k)
		var n := (frame.y*R + forward.rotated(frame.y,k*2.399963)*ahead).normalized()
		var at := CENTER + n * (radius(n)+feet(p))
		if not open(at,body+1.0) or not clear_path(p.pos,at,body): continue
		var safe := true
		for side in [frame.x, -frame.x, frame.z, -frame.z]:
			if clearance(at+side*body) < feet(p)*0.6: safe = false
		if not safe and k < 100: continue
		l.target = at
		l._from = p.pos
		l._elapsed = 0
		l.scale = maxf(1.0,body)
		l.state = l.APPROACH
		duration = 1.7+at.distance_to(p.pos)/18.0
		return

func land_step(p,dt: float,steer: Vector2) -> void:
	var l = p.landing
	l._elapsed += dt
	p.turn_vel = 0
	p.bank = move_toward(p.bank,0,dt*2)
	p.pitch = move_toward(p.pitch,0,dt*1.6)
	var was: Vector3 = p.pos
	match l.state:
		l.APPROACH:
			var u := minf(1,l._elapsed/duration)
			var t := smoothstep(0,1,u)
			p.pos = l._from.lerp(l.target,t)
			l.flare = smoothstep(0.5,0.95,u)
			l.folded = smoothstep(0.75,1,u)
			lift(p,feet(p)+(1-t)*0.55+sin(PI*u)*1.2)
			p.speed = was.distance_to(p.pos)/dt
			if u >= 1:
				l.state = l.REST
				p.speed = 0
				p.flap = 0
		l.REST:
			l.idle += dt
			p.yaw -= steer.x*dt*1.2
		l.LAUNCH:
			var u := minf(1,l._elapsed/0.95)
			l.folded = move_toward(l.folded,0,dt*3.6)
			l.flare = move_toward(l.flare,0,dt*2.6)
			p.speed = lerpf(0,p.TUNE[p.mode].cruise,smoothstep(0,1,u))
			p.flap = 1
			p.pos += (frame.y*5.5 + p.forward()*p.speed)*dt
			lift(p,lerpf(feet(p),p.TUNE[p.mode].radius,u))
			if u >= 1: l.state = l.AIR
	p.vel = (p.pos-was)/dt

# Simulate in a tangent frame so the flock keeps its spatial grid, flocking
# forces and gliding animation. Rotate the drawing as a whole every frame.
var sky := Transform3D.IDENTITY
var rise := 0.0
var crest := 175.0

func reset_sky(m) -> void:
	sky = Transform3D.IDENTITY
	rise = 0
	m.flock_inst.transform = sky
	m.moon.actors.streak_node.transform = sky
	m.flock.sky_floor = -INF

func escort(m,dt: float) -> void:
	var f = m.flock
	var p = m.pilot
	var follow: bool = p.mode != p.NONE and not f.roosting and m.phase != m.NIGHT
	var b := sky.basis
	var height := 0.0
	if follow:
		var n: Vector3 = (p.pos-CENTER).normalized()
		# Leave room to wheel around the player. During a call close the gap
		# from the actual centre of the flock, even when it is far off-axis.
		var calling: bool = p.mode == p.STAR and m.moon.actors._call_t > 0
		var middle: Vector3 = (sky*f.center-CENTER).normalized()
		var angle := middle.angle_to(n)
		var lag := 0.0 if calling else 0.16
		if angle > lag+0.000001:
			var axis := middle.cross(n)
			var step := minf((angle-lag)*(1-exp(-dt*2)),dt*0.32)
			b = b.rotated(axis.normalized() if axis.length_squared()>1e-12 else b.x,step).orthonormalized()
		height = maxf(0,(p.pos-CENTER).dot(b.y)+CENTER.y-(f.center.y if calling else 56.0))
	elif b != Basis.IDENTITY:
		var angle := b.get_rotation_quaternion().get_angle()
		angle = minf(angle,TAU-angle)
		b = Basis.IDENTITY if angle <= dt*0.36 else b.slerp(Basis.IDENTITY,dt*0.36/angle).orthonormalized()
	rise = move_toward(rise,height,dt*38)
	sky = Transform3D(b,CENTER+b.y*(rise-CENTER.y))
	m.flock_inst.transform = sky
	m.moon.actors.streak_node.transform = sky
	# The tangent plane clears even the highest peak, including wing offsets.
	f.sky_floor = -INF if f.roosting and sky == Transform3D.IDENTITY else crest+4+CENTER.y
	if p.mode == p.BIRD:
		f.ctrl_pos = sky.inverse()*p.pos
		f.ctrl_vel = p.vel*b
