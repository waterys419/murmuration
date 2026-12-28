extends Node3D
## The lee of the moon. Positions here are [unit direction, metres above the
## reference sphere]. Only the handoff to the flight and sound code adds the centre.
const R := 160.0
const CENTRE := Vector3(0, -142, 0)
const SEAM := asin(155.0 / R)
const N := 208 # one vertex for each vertex of the old cap's last row
const ROWS := 112
const DA := TAU / N
const DP := (PI - SEAM) / ROWS
const WELL := Vector3.DOWN
var _sites := [Vector3(1,-0.52,0.3).normalized(), Vector3(-0.35,-0.72,-1).normalized(), Vector3(-1,-0.42,0.85).normalized()]
var _cap: RefCounted
var cap_mesh: TriangleMesh
var _grid := PackedVector3Array()
var crest := R
var _tint := PackedVector2Array()
var _parts := []
var _solids := []
var _crystals := []
var _perches := []


func solids() -> Array:
	return _solids


func crystals() -> Array:
	return _crystals


func perches() -> Array:
	return _perches


func point(item: Array) -> Vector3:
	return position + item[0] * (R + item[1])


func build(world: RefCounted) -> void:
	name = "FarSide"
	position = CENTRE
	_cap = world
	var noise := FastNoiseLite.new()
	noise.seed = 412
	noise.frequency = 0.034
	noise.fractal_octaves = 3
	var axes := []
	for d in _sites:
		axes.append(_frame(d))
	for j in ROWS + 1:
		for i in N:
			var d := _dir(SEAM+DP*j,i*DA)
			var detail: Vector3 = world.impacts.sample_at(d)
			_tint.append(Vector2(detail.y,detail.z))
			if j == 0:
				_grid.append(world.surface_grid.back()[i] - CENTRE)
			elif j == ROWS:
				_grid.append(WELL * (R - 4.0))
			else:
				_grid.append(d * (R + _relief(d, axes, noise)+detail.x))
	for row in 4:
		for sector in 8:
			_patch(row * 28, sector * 26)


func _dir(ph: float, a: float) -> Vector3:
	return Vector3(sin(ph) * cos(a), cos(ph), sin(ph) * sin(a))


func _frame(d: Vector3) -> Basis:
	var x := d.cross(Vector3.UP).normalized()
	return Basis(x, d, x.cross(d))


func _bowl(r: float) -> float:
	return -smoothstep(1.0, 0.38, r) + 0.56 * smoothstep(0.28, 0.0, absf(r - 1.05))


func _relief(d: Vector3, axes: Array, noise: FastNoiseLite) -> float:
	var p := R * d
	var h := 2.0 * noise.get_noise_3dv(p)
	# A scalloped ring with a breach facing the little central island.
	for k in 3:
		if d.dot(_sites[k]) < 0.84: continue
		var local: Vector3 = p * axes[k]
		var x := local.x
		var z := local.z
		match k:
			0:
				var r := Vector2(x,z).length()
				h += 7.0 * _bowl((r + 1.7 * sin(0.21 * z)) / 38.0) * smoothstep(-40.0,-26.0,x)
				h += 10.0 * smoothstep(14.0, 2.0, r)
			1:
				# Two curling ridges. The floor of the pass winds between them.
				var side := absf(x - 9.0 * sin(z * 0.065))
				h += (12.0 * smoothstep(15.0, 0.0, absf(side - 21.0)) - 2.5 * smoothstep(12.0,0.0,side)) * smoothstep(68.0, 33.0, absf(z))
			2:
				# A skipping impact, each basin shallower and smaller.
				for i in 3:
					var r := Vector2(x - (i-1)*39.0, z - 6.0 * cos(i*PI)).length()
					h += (6.0 - i) * _bowl(r / (21.0 - 3.0*i))
	var pole := p.distance_to(WELL * R)
	h = lerpf(-4.0, h, smoothstep(12.0,22.0,pole)) + 3.0 * smoothstep(7.0,0.0,absf(pole-23.0))
	return h * smoothstep(0.22, -0.15, d.y)


func _at(j: int, i: int) -> Vector3:
	return _grid[j * N + posmod(i, N)]


# Intersect the actual triangle. Between meridians the row is a chord,
# so undo its foreshortening before selecting the row. No pole singularity.
func height(dir: Vector3) -> float:
	var a := atan2(dir.z,dir.x)
	var i := floori(a / DA)
	var flat := Vector2(dir.x,dir.z).length() * cos(a - (i+0.5)*DA) / cos(0.5*DA)
	# Project against the polygonal boundary, not its circumscribed circle.
	if flat < tan(SEAM)*dir.y-0.000001:
		if cap_mesh == null:
			cap_mesh = TriangleMesh.new()
			cap_mesh.create_from_faces(_cap.land_tris)
		var hit := cap_mesh.intersect_ray(CENTRE + dir * 205.0, -dir)
		# A ray exactly down a shared edge may miss both faces (especially
		# near the pole). Retry a millimetre across it. Never extrapolate
		# the equatorial triangles onto the upper cap.
		if hit.is_empty():
			var across := Vector3(-dir.z,0,dir.x).normalized() if absf(dir.y) < 1.0 else Vector3.RIGHT
			hit = cap_mesh.intersect_ray(CENTRE + dir * 205.0 + across * 0.001, -dir)
		if not hit.is_empty(): return (hit.position as Vector3).distance_to(CENTRE) - R
		return _cap.relief_at(dir.x*R,dir.z*R) * dir.y + _cap.impacts.sample_at(dir).x
	if dir.y <= -1.0 and dir.x == 0.0 and dir.z == 0.0: return -4.0
	var j := clampi(floori((atan2(flat,dir.y)-SEAM)/DP),0,ROWS-1)
	var p := _at(j,i)
	var b := _at(j+1,i)
	var c := _at(j,i+1)
	if j < ROWS-1 and b.cross(c).dot(dir) > 0.0:
		p = _at(j+1,i+1)
	var n := (b-p).cross(c-p)
	return n.dot(p) / n.dot(dir) - R


func _patch(row: int, col: int) -> void:
	var v := PackedVector3Array()
	var normals := PackedVector3Array()
	var tint := PackedVector2Array()
	var idx := PackedInt32Array()
	var centre := _dir(SEAM + (row+14)*DP, (col+13)*DA)
	var edge := 1.0
	var outer := R
	var zone := Vector2(PI,0)
	for y in 29:
		for x in 27:
			var j := row + y
			var i := col + x
			var p := _at(j,i)
			v.append(p)
			outer = maxf(outer,p.length())
			# Bound latitude separately. A peak near the opposite edge of a
			# patch need not bring the entire patch into view from the pole.
			var ph := SEAM+j*DP
			var horizon := acos(150.0/p.length())+0.01
			zone.x = minf(zone.x,ph-horizon)
			zone.y = maxf(zone.y,ph+horizon)
			edge = minf(edge,centre.dot(p.normalized()))
			var n := p.normalized()
			if j > 0 and j < ROWS:
				n = (_at(j,i+1)-_at(j,i-1)).cross(_at(j+1,i)-_at(j-1,i)).normalized()
			if j == 0: n = _cap.impacts.rim_normals[i%N]
			tint.append(_tint[j*N+i%N])
			normals.append(n)
			if x == 26 or y == 28: continue
			var a := y*27+x
			idx.append_array([a,a+27,a+1])
			if j < ROWS-1: idx.append_array([a+1,a+27,a+28])
	crest = maxf(crest,outer)
	var mesh: ArrayMesh = _cap._mesh(v,normals,idx,tint)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	_track(part,centre,acos(edge),outer,zone)


# The inner sphere fits under every crater. Hide a whole patch only when
# even its tallest point would be behind that sphere for the current camera.
func _track(part: GeometryInstance3D, dir: Vector3, span: float, outer: float,zone := Vector2(0,PI)) -> void:
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	_parts.append([part,dir,span + acos(150.0/outer),zone])
	part.visible = false


func cull(eye: Vector3) -> void:
	var p := eye - position
	var reach := acos(150.0/maxf(150.0,p.length()))
	var d := p.normalized()
	var ph := acos(clampf(d.y,-1,1))
	for part in _parts:
		var zone: Vector2 = part[3]
		part[0].visible = ph+reach>=zone.x and ph-reach<=zone.y and d.dot(part[1])>=cos(minf(PI,reach+part[2]))


# Five differently voiced fans per landmark, in walking order along each rim.
# Batch each group independently so a hidden valley costs no draw calls.
# Crystal rows hold direction, centre height, singing radius, pitch index,
# tint, glow time left, inside flag and batch number. Solid rows end at radius.
var _fans := []
var _memory: MultiMeshInstance3D
var _wake := 0.0
var _hold := 0.0
var _gap := 0.0
var _awake := false


func dress(land: Material, glass: Material) -> void:
	for part in _parts:
		part[0].material_override = land
	var fan: ArrayMesh = _cap._cluster([
		[Vector3.ZERO, Vector3.UP, 1.0, 0.12],
		[Vector3.ZERO, Vector3(0.32,1,0), 0.78, 0.079],
		[Vector3.ZERO, Vector3(-0.4,1,0), 0.68, 0.085],
		[Vector3.ZERO, Vector3(0.12,1,0.35), 0.52, 0.07]])
	for k in 3:
		var batch := []
		var axes := _frame(_sites[k])
		for i in 5:
			var a := (i-2)*0.97
			var x := 39.0*cos(a)
			var z := 39.0*sin(a)
			if k == 1:
				z = (i-2)*22.0
				x = 9.0*sin(z*0.065) + (13.0 if i%2 else -13.0)
			elif k == 2:
				x = (i-2)*19.0
				z = 8.0 if i%2 else -12.0
			var d := (axes * Vector3(x,R,z)).normalized()
			var foot := height(d)
			var tall := 6.5 + 4.5*cos(a*0.7)
			var colour: Color = preload("res://moon_play.gd").COLOURS[i]
			colour.a = 0.0
			var basis := _frame(d).scaled_local(Vector3.ONE*tall)
			batch.append([Transform3D(basis,d*(R+foot-0.65)),colour])
			_crystals.append([d,foot+tall*0.45,tall*0.5,i,colour,0.0,false,k])
			# Overlapping shoulders and crown leave room to skim over the tip.
			for section in [[0.17,0.22],[0.48,0.26],[0.79,0.17]]:
				_solids.append([d,foot + tall*section[0]-0.5,tall*section[1]])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = _cap._many(fan,batch)
		inst.material_override = glass
		_fans.append(inst.multimesh)
		_track(inst,_sites[k],0.34,186.0)
		# Stable, clear landing spots in the basin or along the valley floor.
		for i in 8:
			var a := i*TAU/8
			var d := (axes*Vector3(8*cos(a),R,8*sin(a))).normalized()
			if _solids.all(func(s): return d.distance_to(s[0])*R > s[2]+3.0):
				_perches.append([d,height(d)])
	_build_memory()


# A fossil of the flock. Rest in the small polar bowl and the stars lift
# out of the dust together in the outline of a bird with swept wings.
func _build_memory() -> void:
	var stars := []
	for side in [-1,1]:
		for p in [Vector2(0.5,-3),Vector2(1.2,-1.4),Vector2(3,-2),Vector2(6,-1),Vector2(9,1),
				Vector2(6,0.4),Vector2(4,0.6),Vector2(2,1.4),Vector2(0.8,2),Vector2(1.4,5)]:
			var d := Vector3(side*p.x,-R,p.y).normalized()
			stars.append([Transform3D(Basis.IDENTITY,d*(R+height(d)+0.24)),Color.WHITE])
	var bead := SphereMesh.new()
	bead.radius = 0.16
	bead.height = 0.32
	bead.radial_segments = 8
	bead.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0,0.84,0.58)
	mat.emission_enabled = true
	mat.emission = Color(1.0,0.68,0.22)
	bead.material = mat
	_memory = MultiMeshInstance3D.new()
	_memory.multimesh = _cap._many(bead,stars)
	_memory.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_memory.visible = false
	add_child(_memory)


func reset() -> void:
	_awake = false
	_hold = 0.0
	_wake = 0.0
	_memory.hide()
	_gap = 0.0
	for c in _crystals:
		c[6] = false
		_light(c,0.0)


func _glow(left: float) -> float:
	return smoothstep(0.0,0.35,3.0-left) * smoothstep(0.0,2.65,left)


func _light(c: Array, left: float) -> void:
	c[5] = left
	var col: Color = c[4]
	col.a = _glow(left) * 0.9 / 8.0
	_fans[c[7]].set_instance_custom_data(c[3],col)


func step(place: Node, dt: float) -> void:
	cull(place.m.cam.global_position)
	var at: Vector3 = place.play.ears()
	# No proximity work on the familiar cap.
	if at.y > position.y:
		if _awake: reset()
		return
	_awake = true
	_gap = maxf(0.0, _gap-dt)
	for c in _crystals:
		if c[5] > 0.0: _light(c,maxf(0.0,c[5]-dt))
		var p := point(c)
		var gap := at.distance_to(p) - float(c[2])
		if gap > 18.0: c[6] = false
		if gap < 14.0 and not c[6] and _gap == 0.0:
			c[6] = true
			_gap = 0.32
			_light(c,3.0)
			place.ear.sing(place.play.pitch(c[3])*0.5,0.46,p,false)
			place.play.note_up(p+c[0]*c[2],c[3],0.52)
	var near := at.distance_to(position+WELL*(R-4.0)) < 15.0
	_hold = _hold+dt if near else 0.0
	if _hold >= 1.6 and _wake == 0.0:
		place.ear.note(place.play.pitch(0)*0.5,0.58,position+WELL*(R-4.0))
	_wake = move_toward(_wake,1.0 if _hold >= 1.6 else 0.0,dt*0.45)
	_memory.visible = _wake > 0.0
	if _memory.visible:
		var k := smoothstep(0.0,1.0,_wake)
		_memory.position = WELL * (-0.55 + k * (0.6 if place.still() else 3.5))
