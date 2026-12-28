extends Node3D
## Visit-local, shallow impacts. Coordinates used for placement and shading are
## metres on the reference sphere. Crystal feet use the actual triangle below.
const C := Vector3(0,-142,0)
const R := 160.0
const LIMIT := 12
const RECOVERY := 2.0
var w: Node
var sites: Array[Dictionary] = []
var reserved := PackedVector4Array()
var batch := MultiMesh.new()
var marks := PackedVector4Array()
var states := PackedVector4Array()
var age := RECOVERY
var strength := 0.0
var armed := true
var gap := 0.0
var hits := 0
var played := 0
var skid := 0.0

func build(place: Node) -> void:
	w = place
	marks.resize(LIMIT+1)
	states.resize(LIMIT+1)
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = w.world._cluster([[Vector3.ZERO,Vector3.UP,1.0,0.18],
		[Vector3.ZERO,Vector3(0.45,1,0),0.6,0.12]])
	batch.instance_count = (LIMIT+1)*7
	batch.visible_instance_count = 0
	batch.custom_aabb = AABB(C-Vector3.ONE*205,Vector3.ONE*410)
	w._show_many(batch,w.crystal_mat,self)
	_reserve(Vector3.UP,18)
	_reserve(Vector3.DOWN,15)
	for at in [w.world.W1,w.world.W2,w.world.W3,w.world.ARCH]: _reserve(at-C,15)
	for n in w.world.far._sites: _reserve(n,7)
	for s in w.world.solids: _reserve(s[0]-C,s[1]+1)
	for c in w.world.crystals: _reserve(c[0]-C,c[1]*0.45+1)
	for c in w.world.far.crystals(): _reserve(c[0],c[2]+1)
	for at in w.world.perches: _reserve(at-C,3)
	for item in w.world.far.perches(): _reserve(item[0],3)

func _reserve(n: Vector3,r: float) -> void:
	var p := n.normalized()*R
	reserved.append(Vector4(p.x,p.y,p.z,r))

func reset() -> void:
	age = RECOVERY
	armed = true

func clear() -> void:
	reset()
	sites.clear()
	gap = 0
	batch.visible_instance_count = 0
	w.land_mat.set_shader_parameter("ice_count",0)

func free_at(point: Vector3,r: float) -> bool:
	for site in sites:
		if point.distance_to(site.point)<site.radius+r+0.5: return false
	for s in reserved:
		if point.distance_squared_to(Vector3(s.x,s.y,s.z))<(s.w+r)*(s.w+r): return false
	return true

func _plant(n: Vector3,side: Vector3) -> void:
	# Search outwards on a tangent spiral. Keep the full bowl if possible.
	var radius := 4.5+5.5*strength
	var point := n*R
	for i in 400:
		if i == 42 or i == 144: radius = maxf(3.6,radius*0.72)
		point = (n*R+side.rotated(n,i*2.39996)*sqrt(i)*2.8).normalized()*R
		if free_at(point,radius): break
		if i == 399: return
	if sites.size()>LIMIT: sites.pop_front()
	var site := {"point":point,"radius":radius,"time":0.0,"fade":1.0,"buds":[]}
	sites.append(site)
	var up := point.normalized()
	var axis := side.slide(up).normalized()
	var count := 3+roundi(4*strength)
	var root := hits%5
	for i in count:
		var way := axis.rotated(up,TAU*i/count)
		var dir := (point+way*radius*(0.55+0.11*sin(i*4))).normalized()
		var foot: Vector3 = C+dir*w.flight.radius(dir)
		var note: int = root+[0,2,4,5,7,2,5][i]
		var tall := minf(radius*0.49,1.7+0.7*strength+0.32*cos(i*4))
		site.buds.append({"foot":foot,"axes":Basis.looking_at(way,dir),"note":note,
			"tall":tall,"lit":0.0,"inside":false})
		if i<3: w.ear.pluck_later(w.play.pitch(note),0.23+i*0.17,0.58,foot)

func impact(p,n: Vector3,closing: float) -> void:
	age = 0
	armed = false
	hits += 1
	strength = smoothstep(1.5,23,closing)
	skid = minf(p.speed,13)*(1.0-smoothstep(0,0.32,strength))
	p.speed = skid
	var at: Vector3 = p.pos-n*1.8
	w.ear.deep(at,0.55+strength)
	w.ear.bump(at,3.5)
	_plant(n,w.flight.frame.x)
	for i in (12 if w.still() or w.m.moon_less_dust else 42):
		var way: Vector3 = w.flight.frame.x.rotated(n,2.39996*i)
		w.play.spark(at+n*0.3,way*(4+5*strength)+n*(1+sin(i)),Color("a4faff"),0.32,1.15,0.3)

# Steering still turns the transported frame. Skim along the local surface on
# glancing contact, then gather above it. Holding down cannot retrigger a hit.
func recover(p,dt: float,tangent: Vector3,body: float) -> void:
	age = minf(RECOVERY,age+dt)
	p.pitch = move_toward(p.pitch,0,dt*2.0)
	p.speed = skid*(1.0-smoothstep(0,0.85,age))
	var n: Vector3 = (p.pos-C+tangent*p.speed*dt).normalized()
	w.flight.carry(n)
	var lift := smoothstep(0.17,1.94,age)*(5+strength*3)
	p.pos = C+n*(w.flight.radius(n)+body+lift)
	p._update_vel()
	if p.speed>1 and not w.m.moon_less_dust:
		w.play.spark(p.pos-n*1.68,n*0.32,Color("bbfbff"),0.48,1.7,0.1)

func step(dt: float) -> void:
	if sites.is_empty(): return
	gap = maxf(0,gap-dt)
	if sites.size()>LIMIT:
		sites[0].fade = maxf(0,sites[0].fade-dt*0.65)
		if sites[0].fade<=0: sites.pop_front()
	var index := 0
	var listener: Vector3 = w.play.ears()
	for k in sites.size():
		var site := sites[k]
		var point: Vector3 = site.point
		site.time += dt
		marks[k] = Vector4(point.x,point.y,point.z,site.radius)
		states[k] = Vector4(minf(3,site.time),site.fade,0.22 if w.still() else 1.0,0)
		for i in site.buds.size():
			var b: Dictionary = site.buds[i]
			var size := smoothstep(0.12+i*0.07,1.68+i*0.06,site.time)*float(site.fade)*float(b.tall)
			var top: Vector3 = b.foot+b.axes.y*size
			var d := top.distance_to(listener)
			b.lit = maxf(0,b.lit-dt*0.8)
			if d>10: b.inside = false
			if w.m.pilot.mode!=0 and site.time>2.1 and d<6 and not b.inside and gap<=0:
				b.inside = true
				b.lit = 1.0
				gap = 0.21
				played += 1
				w.ear.sing(w.play.pitch(b.note),0.85,top,false)
				w.play.note_up(top,b.note)
			var tint: Color = Color("6fdcff").lerp(w.play.COLOURS[b.note%5],0.46)
			tint.a = b.lit*0.11
			batch.set_instance_transform(index,Transform3D(b.axes.scaled(Vector3.ONE*maxf(0.001,size)),b.foot))
			batch.set_instance_custom_data(index,tint)
			index += 1
	batch.visible_instance_count = index
	w.land_mat.set_shader_parameter("ice_marks",marks)
	w.land_mat.set_shader_parameter("ice_state",states)
	w.land_mat.set_shader_parameter("ice_count",sites.size())

# A soft landing must clear even the tips still growing into its glide path.
func clear_glide(a: Vector3,b: Vector3,body: float) -> bool:
	for site in sites:
		for bud in site.buds:
			var mid: Vector3 = bud.foot+bud.axes.y*bud.tall*0.5
			var near := b if a==b else Geometry3D.get_closest_point_to_segment(mid,a,b)
			if mid.distance_to(near)<body+bud.tall*0.54 and (a==b or near!=a):
				return false
	return true
