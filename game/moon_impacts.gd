extends RefCounted
## Both meshes sample the same three-dimensional field. Distances are chords
## in metres, so a bowl can straddle either edge of a patch or the cap.
const R := 160.0
const SEAM := asin(155.0/R)
const DP := (PI-SEAM)/112
const SITES := [Vector3(1,-0.52,0.3),Vector3(-0.35,-0.72,-1),Vector3(-1,-0.42,0.85)]
var noise := FastNoiseLite.new()
var bands := {}
# Signed radius selects the few phosphorescent rims. Positions and radii
# are in metres on the reference sphere, independent of patch tessellation.
var strikes := PackedVector4Array()
var atlas: ImageTexture
var rim_normals := PackedVector3Array()
var sites := PackedVector3Array()

func _init() -> void:
	noise.seed = 613
	noise.frequency = 0.026
	noise.fractal_octaves = 3
	for site: Vector3 in SITES: sites.append(site.normalized())
	var rng := RandomNumberGenerator.new()
	rng.seed = 2771
	# Old softened basins. The following strikes cut into their rims.
	for i in 34:
		_add(_dir(rng.randf()*TAU,rng.randf_range(-0.91,0.56)),rng.randf_range(13,32),true)
	# Cross the old join at different angles, leaving some broad uplands.
	for c in [[0.13,0.25,22.0],[0.72,0.31,15.0],[1.08,0.18,21.0],
			[1.92,0.26,29.0],[2.66,0.21,12.0],[3.12,0.29,22.0],
			[3.55,0.17,18.0],[4.38,0.23,25.0],[4.91,0.32,16.0],
			[5.37,0.20,19.0],[5.87,0.29,11.0],[0.53,0.49,24.0],
			[2.72,0.51,27.0],[5.8,-0.5,32.0],[1.28,-0.54,26.0],
			[3.5,-0.68,25.0],[4.01,0.47,17.0],[2.18,-0.09,19.0]]:
		_add(_dir(c[0],c[1]),c[2],false)
	# Small secondary impacts in uneven fields and tapering chains.
	for i in 124:
		var d := _dir(rng.randf()*TAU,rng.randf_range(-0.96,0.63))
		if noise.get_noise_3dv(d*70) < -0.23: continue
		_add(d,lerpf(5,14,pow(rng.randf(),1.8)),false)
	for chain in [[0.27,0.05,0.65],[1.43,0.53,-0.4],[3.05,-0.22,0.27],
			[4.84,0.03,-0.6],[5.5,-0.68,0.76],[2.42,-0.68,-0.83]]:
		var d := _dir(chain[0],chain[1])
		var way := d.cross(Vector3.UP).normalized().rotated(d,chain[2])
		for i in 6:
			_add((d*R+way*(i*12-33)+way.cross(d)*rng.randf_range(-2,2)).normalized(),10.0-i,false)

func _dir(angle: float,y: float) -> Vector3:
	var xz := sqrt(1-y*y)
	return Vector3(xz*cos(angle),y,xz*sin(angle))

# Bin at build time so mesh generation only visits nearby strikes.
func _add(d: Vector3,r: float,old: bool) -> void:
	if not old:
		detail(d,r)
	if r < 17: return
	var reach := r*(3.1 if r>=23 and not old else 1.7)
	var p := d*R
	var east := d.cross(Vector3.UP).normalized()
	for k in range(floori((p.y-reach)/12),floori((p.y+reach)/12)+1):
		if not bands.has(k): bands[k] = []
		bands[k].append([p,r,old,reach*reach,east,d.cross(east)])

# Height, basalt blend and ejecta brightness.
func sample_at(d: Vector3) -> Vector3:
	var value := _field(d)
	# Bound the grade where the meridian spacing changes from 5 to 2.6 m.
	if absf(d.y-cos(SEAM)) < 0.052:
		var arc := R*absf(acos(d.y)-SEAM)
		var at := Vector3(d.x,0,d.z).normalized()*sin(SEAM)+Vector3.UP*cos(SEAM)
		var h := _field(at).x
		var step := arc*0.265
		value.x = clampf(value.x,h-step,h+step)
	return value

func _field(d: Vector3) -> Vector3:
	var p := d*R
	var drift := noise.get_noise_3dv(p*0.42)
	var rock := noise.get_noise_3dv(p)
	var mix_in := smoothstep(-0.14,0.15,d.y+0.08*drift)*(1.0-smoothstep(0.41,0.65,d.y+0.08*drift))
	var h := (rock*3.5+drift*3.2+noise.get_noise_3dv(p*2.7)*0.32)*mix_in
	var paint := 0.0
	var free := (1.0-smoothstep(0.55,0.66,d.y))*smoothstep(34,48,d.distance_to(Vector3.DOWN)*R)
	for site in sites:
		free *= smoothstep(61,84,d.distance_to(site)*R)
	var base := h
	if free > 0:
		for c in bands.get(floori(p.y/12),[]):
			var off: Vector3 = p-c[0]
			if off.length_squared()>c[3]: continue
			var r: float = c[1]
			var t := off.length()/r + rock*0.029
			var old: bool = c[2]
			if t<1.7:
				var wall := (t-1.0)/(0.42 if old else 0.32)
				var bowl := 1.0-smoothstep(0.33,0.98,t)
				h *= 1.0-0.75*bowl
				h += r*(0.047*exp(-wall*wall)-0.118*bowl)*(0.47 if old else 1.0)
				paint *= 1.0-bowl
				if not old: paint += exp(-wall*wall)*0.28
			if not old and r>=23:
				h += 0.105*r*(1.0-smoothstep(0.0,0.40,t))
				if t>0.85:
					var a := atan2(off.dot(c[4]),off.dot(c[5]))
					var ray := pow(absf(sin(9*a+sin(5*a)+0.36*rock)),5.0)
					paint += ray*smoothstep(0.85,1.1,t)*(1.0-smoothstep(1.1,3.05,t))
	var colour := 1.0-smoothstep(-0.19,0.50,d.y+drift*0.42+rock*0.18)
	return Vector3(lerpf(base,maxf(h,-6.0),free),colour,minf(paint*free,1.0))


func detail(d: Vector3,r: float) -> void:
	var p := d*R
	var glow := d.y<0.05 and strikes.size()%5==2
	strikes.append(Vector4(p.x,p.y,p.z,-r if glow else r))


# Index strikes by 11 m cubes around the sphere. The first 32³ pixels
# are (start,count) pairs. The rest are just the intersecting strikes.
# A fragment never scans the full list, even when the camera is very close.
func finish() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2702
	for i in 1190:
		var d := _dir(rng.randf()*TAU,rng.randf_range(-1,1))
		if d.y>0.72 or d.y< -0.994: continue
		var r := lerpf(2.2,10.3,pow(rng.randf(),2.3))
		if _clear(d*R,r): detail(d,r)
	atlas = ImageTexture.create_from_image(_atlas_image())


func _atlas_image() -> Image:
	var cells := {}
	var size := 32768
	for strike in strikes:
		var p := Vector3(strike.x,strike.y,strike.z)
		var reach := absf(strike.w)*1.25
		var lo := _cell(p-Vector3.ONE*reach)
		var hi := _cell(p+Vector3.ONE*reach)
		for z in range(lo.z,hi.z+1):
			for y in range(lo.y,hi.y+1):
				for x in range(lo.x,hi.x+1):
					var mid := (Vector3(x,y,z)-Vector3.ONE*15.5)*11.0
					var edge := ((p-mid).abs()-Vector3.ONE*5.5).max(Vector3.ZERO)
					if edge.length_squared()>reach*reach: continue
					var key := x+32*y+1024*z
					if not cells.has(key): cells[key]=[]
					cells[key].append(strike)
					size += 1
	var img := Image.create(512,ceili(size/512.0),false,Image.FORMAT_RGBAF)
	var at := 32768
	for key: int in cells:
		img.set_pixel(key%512,key/512,Color(at,cells[key].size(),0))
		for strike: Vector4 in cells[key]:
			img.set_pixel(at%512,at/512,Color(strike.x,strike.y,strike.z,strike.w))
			at += 1
	return img


func _clear(p: Vector3,r: float) -> bool:
	for s in strikes:
		if p.distance_squared_to(Vector3(s.x,s.y,s.z)) < pow(absf(s.w)*0.98+r*1.16,2):
			return false
	return true


func _cell(p: Vector3) -> Vector3i:
	return Vector3i((p/11.0).floor()+Vector3.ONE*16).clampi(0,31)
