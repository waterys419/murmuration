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
