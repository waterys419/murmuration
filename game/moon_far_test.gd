extends SceneTree
## godot --headless --path game --script res://moon_far_test.gd
const Far := preload("res://moon_far.gd")
const World := preload("res://moon_world.gd")
const Play := preload("res://moon_play.gd")
var failed := 0


class Visit extends Node:
	var m := {"cam": {"global_position": Vector3.ZERO}}
	var play = self
	var ear = self
	var calls := []
	var notes := []
	var listener := Vector3.ZERO
	var quiet := false
	func ears() -> Vector3: return listener
	func still() -> bool: return quiet
	func pitch(i: int) -> float: return Play.NOTES[i]
	func sing(f: float, loud: float, p: Vector3, stone: bool) -> void: calls.append([f,loud,p,stone])
	func note_up(p: Vector3, i: int, _power: float) -> void: notes.append([p,i])
	func note(_f: float, _power: float, _p: Vector3) -> void: calls.append(["memory"])


func check(ok: bool, msg: String) -> void:
	if not ok:
		if failed < 10: print("FAIL ",msg)
		failed += 1


func _initialize() -> void:
	var w := World.new()
	w.build()
	var side := Far.new()
	side.build(w)
	side.dress(null,null)
	_border(w,side)
	_atlas(w)
	_cost(w,side)
	var faces := w.land_tris.duplicate()
	var worst := 0.0
	var lo := 200.0
	var hi := 0.0
	for part in side._parts:
		if part[0] is MeshInstance3D:
			var tris: PackedVector3Array = part[0].mesh.get_faces()
			for i in range(0,tris.size(),3):
				var p := (tris[i]+tris[i+1]+tris[i+2])/3.0
				lo = minf(lo,p.length())
				hi = maxf(hi,p.length())
				worst = maxf(worst,absf(side.height(p.normalized())+Far.R-p.length()))
			for p in tris: faces.append(p+Far.CENTRE)
	check(worst < 0.003,"triangle centres %f" % worst)
	check(lo > 150 and hi < 185 and hi-lo > 15,"horizon bounds and relief")
	var mesh := TriangleMesh.new()
	mesh.create_from_faces(faces)
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	for i in 4000:
		var d := side._dir(acos(rng.randf_range(-1,1)),rng.randf()*TAU)
		var hit := mesh.intersect_ray(Far.CENTRE+d*210,-d)
		check(not hit.is_empty(),"hole in sphere")
		if not hit.is_empty():
			var r := Far.CENTRE.distance_to(hit.position)
			worst = maxf(worst,absf(side.height(d)+Far.R-r))
	check(worst < 0.004,"ray agreement %f" % worst)
	for i in Far.N:
		check(side._at(0,i)+Far.CENTRE == w.surface_grid.back()[i],"seam vertex")
		var above := side._dir(Far.SEAM-0.0001,Far.DA*i)
		var below := side._dir(Far.SEAM+0.0001,Far.DA*i)
		check(absf(side.height(above)-side.height(below))<0.01,"seam height")
	# Exercise exact diagonal edges in the cap's triangle fan. Random rays
	# almost never hit these, but a straight trip over the pole does.
	for i in range(-2000,2001):
		var d := Vector3(i*0.000005,1,i*0.000005).normalized()
		var near := (d+Vector3(0.00002,0,-0.00002)).normalized()
		check(absf(side.height(d)-side.height(near))<0.012,"top fan edge")
	check(absf(side.height(Vector3.DOWN)+4.0)<0.001,"polar floor")
	print("radius ",lo," to ",hi," worst ground error ",worst)
	_visits(side)
	side.free()
	print("FAR failures=",failed)
	quit(int(failed != 0))


func _visits(side: Far) -> void:
	var v := Visit.new()
	var roost := Far.CENTRE + Vector3.UP*166
	side.cull(roost)
	for part in side._parts: check(not part[0].visible,"occluded at roost")
	check(side.perches().size() >= 12,"places to rest")
	for item in side.perches():
		check(absf(side.height(item[0])-item[1])<0.001,"perch height")
		for s in side.solids():
			check(side.point(item).distance_to(side.point(s))>s[2]+1.6,"clear perch")
	check(side.crystals().size()==15 and side.solids().size()==45,"three choirs")
	check(side._glow(3.0)==0.0 and side._glow(2.9)<0.3 and side._glow(2.65)>0.99 and side._glow(0.0)==0.0,"soft light attack and release")
	for c in side.crystals():
		v.listener = side.point(c)
		v.m.cam.global_position = v.listener
		var before := v.calls.size()
		side.step(v,0.1)
		check(v.calls.size()==before+1,"sings")
		if v.calls.size()==before: continue
		var call: Array = v.calls.back()
		check(is_equal_approx(call[0],Play.NOTES[c[3]]*0.5) and call[1]<0.6 and call[2]==v.listener and not call[3],"pitch and volume")
		check(v.notes.back()[1]==c[3] and (v.notes.back()[0]-v.listener).normalized().dot(c[0])>0.999,"note rises outwards")
		side.step(v,1.0)
		check(v.calls.size()==before+1,"no repeat while inside")
		v.listener = roost
		side.step(v,1.0)
	for quiet in [false,true]:
		v.quiet = quiet
		v.listener = Far.CENTRE+Vector3.DOWN*159
		v.m.cam.global_position = v.listener
		side.step(v,0.5)
		check(not side._memory.visible,"quick flyby")
		var before := v.calls.size()
		for i in 300: side.step(v,1.0/60)
		check(side._memory.visible and v.calls.size()==before+1,"secret once per visit")
		side.reset()
		check(not side._memory.visible,"secret resets")
	v.free()


# Compare adjacent meridians on five rings. The shared shader mixes basalt
# using UV.x and brightens ejecta with UV.y. Measure the actual mesh inputs.
func _border(w: World,side: Far) -> void:
	var cap := w.moon_mesh.surface_get_arrays(0)
	var rows := w.surface_grid.size()
	var cap_uv: PackedVector2Array = cap[Mesh.ARRAY_TEX_UV]
	var cap_n: PackedVector3Array = cap[Mesh.ARRAY_NORMAL]
	var lee := []
	for k in 8:
		lee.append(side._parts[k][0].mesh.surface_get_arrays(0))
	var rough := []
	var tint := []
	for row in [-2,-1,0,2,4]:
		var heights := PackedFloat32Array()
		var sum := 0.0
		for i in Far.N:
			var a := (rows-1+mini(row,0))*(Far.N+1)+i
			var patch: Array = lee[i/26]
			var b := maxi(row,0)*27+i%26
			if row == 0:
				check(cap_n[a].distance_to(patch[Mesh.ARRAY_NORMAL][b])<0.001,"continuous normal")
				check(cap_uv[a].distance_to(patch[Mesh.ARRAY_TEX_UV][b])<0.001,"continuous colour")
				var middle := (side._at(0,i)+side._at(0,i+1))*0.5
				check(absf(side.height(middle.normalized())+Far.R-middle.length())<0.004,"edge midpoint")
			var p: Vector3 = cap[Mesh.ARRAY_VERTEX][a]-Far.CENTRE if row<=0 else patch[Mesh.ARRAY_VERTEX][b]
			var uv: Vector2 = cap_uv[a] if row<=0 else patch[Mesh.ARRAY_TEX_UV][b]
			heights.append(p.length())
			sum += uv.x
		var energy := 0.0
		for i in Far.N:
			energy += pow(heights[i]-heights[i-1],2)
		rough.append(sqrt(energy/Far.N))
		tint.append(sum/Far.N)
	print("border height RMS ",rough," basalt ",tint)
	var adjacent: float = (rough[1]+rough[3])*0.5
	check(rough[2]>0.35 and rough[2]>adjacent*0.65 and rough[2]<adjacent*1.55,"no smooth belt or ridge")
	check(absf(tint[2]-(tint[1]+tint[3])*0.5)<0.045,"no colour stripe")
	for i in 4:
		check(absf(tint[i+1]-tint[i])<0.13,"gradual transition")


# Count terrain surfaces offered to the renderer before frustum culling.
# Every hidden vertex must be behind the conservative 150 m inner sphere.
func _cost(w: World,side: Far) -> void:
	var cap := w.moon_mesh.get_faces().size()/3
	var crest := side.crest
	for p in w.land_tris: crest = maxf(crest,p.distance_to(Far.CENTRE))
	var total := cap
	for part in side._parts:
		if part[0] is MeshInstance3D: total += part[0].mesh.get_faces().size()/3
	print("terrain total ",total)
	check(total<=87984,"terrain triangle budget")
	for sample in 21:
		var d := [Vector3.UP, Vector3.RIGHT, Vector3.DOWN][sample%3] as Vector3
		if sample>=3: d = side._dir((sample-3)*PI/18.0,sample*2.39996)
		var eye: Vector3 = d*(195.0 if sample<3 else [168.0,210.0,340.0][sample%3])
		side.cull(Far.CENTRE+eye)
		var horizon := acos(145.0/eye.length())+acos(145.0/crest)
		var calls := int(d.y>=cos(minf(PI,horizon+Far.SEAM+0.01)))
		var triangles := cap*calls
		for part in side._parts:
			if not part[0] is MeshInstance3D: continue
			var mesh: ArrayMesh = part[0].mesh
			if part[0].visible:
				calls += 1
				triangles += mesh.get_faces().size()/3
			else:
				for p in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					if Geometry3D.get_closest_point_to_segment(Vector3.ZERO,eye,p).length()>150:
						check(false,"culled visible vertex")
						break
		if sample<3:
			print("terrain ",d," calls ",calls," triangles ",triangles)
			check(calls<=[2,15,24][sample],"terrain draw budget")


# Reproduce the shader's texture lookup without a graphics device. A rim
# must survive crossing any cube boundary, including at the date line.
func _atlas(w: World) -> void:
	var atlas := w.impacts._atlas_image()
	var strikes := w.impacts.strikes
	var glowing := 0
	var largest := 0
	for strike in strikes:
		var p := Vector3(strike.x,strike.y,strike.z)
		if strike.w<0: glowing += 1
		var tangent := p.cross(Vector3.UP).normalized()
		for j in 12:
			var dir := p.normalized()
			var turn := 2*asin(absf(strike.w)/(2*Far.R))
			var q := dir.rotated(tangent.rotated(dir,j*TAU/12),turn)*Far.R
			var cell := Vector3i((q/11.0).floor())+Vector3i(16,16,16)
			var key := cell.x+32*cell.y+1024*cell.z
			var entry := atlas.get_pixel(key%512,key/512)
			largest = maxi(largest,int(entry.g))
			var found := false
			for k in int(entry.g):
				var id := int(entry.r)+k
				var c := atlas.get_pixel(id%512,id/512)
				if Vector4(c.r,c.g,c.b,c.a)==strike: found = true
			check(found,"missing crater rim")
	var minimum := 999
	var fewest := Vector3.ZERO
	for i in 256:
		var p := w.impacts._dir(i*2.39996,lerpf(-1,0.7,i/255.0))*Far.R
		var count := 0
		for s in strikes:
			if p.distance_to(Vector3(s.x,s.y,s.z))<60: count += 1
		if count<minimum:
			minimum = count
			fewest = p
	print("shader bowls ",strikes.size()," glowing ",glowing," atlas bytes ",atlas.get_data_size()," max cell ",largest," minimum within 60 m ",minimum," at ",fewest)
	check(glowing>0 and glowing<strikes.size()/4,"selective glow")
	check(minimum>=8,"middle and far crater coverage")
