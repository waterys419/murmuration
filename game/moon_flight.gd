extends RefCounted
## Coordinates stay in the moon's rest frame. Local -Z is transported north,
## not geographic north. Only steering rotates the pilot relative to it.
const World := preload("res://moon_world.gd")
const CENTER := Vector3(0, World.MOON_Y, 0)
const R := World.MOON_R
const OUTER := 370.0
var cap: TriangleMesh
var far_side: Node3D
var frame := Basis.IDENTITY
var heading := 0.0
var elevation := 0.0
var distance := 0.0

func radius(n: Vector3) -> float:
	if n.y > 0.248:
		var hit := cap.intersect_ray(CENTER + n * 205.0, -n)
		if not hit.is_empty(): return (hit.position as Vector3).distance_to(CENTER)
	if far_side != null: return R + far_side.height(n)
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
	var ahead := (off + tangent * maxf(p.speed*0.65,5.0)).normalized()
	var floor_r := radius(frame.y) + body
	var rise := radius(ahead) + body + 1.4 - r
	if rise > 0.0: aim = maxf(aim, minf(0.65,atan2(rise,6.0)))
	aim = minf(aim, PI/2 * smoothstep(0,32,OUTER-r))
	p.pitch = lerpf(p.pitch,aim,1.0-exp(-dt*1.55))
	p.pitch = clampf(p.pitch,-PI/2*smoothstep(0,10,r-floor_r),PI/2*smoothstep(0,15,OUTER-r))
	p.flap = lerpf(p.flap,1.0 if up or p.speed > 16 or p.pitch > 0.25 else 0.0,minf(dt*4,1))
	var travel: float = p.speed * dt
	var arc := travel * cos(p.pitch) / r
	var n := (frame.y*cos(arc) + tangent*sin(arc)).normalized()
	var ground_r := radius(n) + body
	p.pos = CENTER + n * clampf(r + travel*sin(p.pitch),ground_r,OUTER)
	carry(n)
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
		var rate := 1.05 if absf(m.look_yaw) < 0.001 else 2.6
		heading = wrapf(heading + clampf(angle_difference(heading,yaw)*(1-exp(-dt*settings.turn*1.8)),-rate*dt,rate*dt),-PI,PI)
		elevation = move_toward(elevation,lerpf(elevation,angle,1-exp(-dt*settings.smooth)),dt*0.72)
		distance = lerpf(distance,d,1-exp(-dt*settings.smooth))
	var view := frame * Basis(Vector3.UP,heading) * Basis(Vector3.RIGHT,elevation)
	var eye: Vector3 = p.pos + view.z*distance
	var n := (eye-CENTER).normalized()
	var safe := radius(n)+lerpf(1.0,0.23,rest)
	if eye.distance_to(CENTER) < safe: eye = CENTER+n*safe
	m.cam.global_transform = Transform3D(view,eye)
	m.chase_fwd = -view.z
