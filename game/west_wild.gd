extends RefCounted
## The desert round Dry Feather: plateaus and mountains far out, and nearer in red rocks, cactuses
## and sage. The far things are only ever looked at. The near big ones are solid, for hooves, boots
## and wings alike. The far things are in world units, the near ones in the town's own metres.

const West := preload("res://west.gd")
const Toy := preload("res://toy.gd")
const FAR_MESAS := [  # [angle in degrees (0 = behind you as you look down the street, 180 = past the church), how far, how wide, how high]
	[199.0, 900.0, 125.0, 108.0], [212.0, 1040.0, 95.0, 120.0], [236.0, 760.0, 62.0, 122.0], [246.0, 980.0, 150.0, 138.0],
	[272.0, 700.0, 92.0, 112.0], [283.0, 760.0, 30.0, 118.0], [309.0, 960.0, 165.0, 132.0], [340.0, 740.0, 78.0, 104.0], [351.0, 1010.0, 140.0, 142.0],
	[18.0, 820.0, 105.0, 118.0], [42.0, 720.0, 44.0, 128.0], [50.0, 800.0, 84.0, 104.0], [81.0, 930.0, 150.0, 126.0], [108.0, 1050.0, 110.0, 84.0]]
# red rocks near enough to ride round: [x, z, how wide, how high], in the town's metres
const NEAR_ROCKS := [[-118.0, -60.0, 15.0, 17.0], [-96.0, -196.0, 12.0, 12.0], [146.0, -96.0, 17.0, 20.0], [138.0, 24.0, 11.0, 9.0],
	[-104.0, 72.0, 13.0, 14.0], [44.0, 116.0, 12.0, 11.0], [66.0, -214.0, 14.0, 15.0], [-40.0, 138.0, 9.0, 7.0], [-168.0, 10.0, 14.0, 22.0], [-26.0, -222.0, 10.0, 8.0]]

var west: RefCounted
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var rock_mat := ShaderMaterial.new()
var plant_mat := ShaderMaterial.new()
var plants := 0  # how many there are, for the self test
var faces := PackedVector3Array()  # the near rocks, for wings and feet
var tops: Array[Vector3] = []  # where one big bird could sit


func build(town: RefCounted, out_there: Node3D, in_town: Node3D) -> void:
	west = town
	rng.seed = 1888
	noise.seed = 12
	noise.frequency = 1.0
	noise.fractal_octaves = 1
	rock_mat.shader = preload("res://shaders/west_rock.gdshader")
	plant_mat.shader = preload("res://shaders/west_plant.gdshader")
	_show(out_there, _mountains(), rock_mat, false)
	for k in FAR_MESAS.size():
		var q: Array = FAR_MESAS[k]
		var a := deg_to_rad(q[0])
		_show(out_there, _mesa(Vector3(sin(a), 0, cos(a)) * float(q[1]), q[2], q[3], k * 7.7, 110, 0.35), rock_mat, false)
	for k in NEAR_ROCKS.size():
		var q: Array = NEAR_ROCKS[k]
		var at := West.to_world(Vector3(q[0], 0, q[1]))
		var rock := _mesa(at, float(q[2]) * West.SCALE, float(q[3]) * West.SCALE, 300.0 + k * 9.1, 72, 0.12)
		_show(out_there, rock, rock_mat, true)
		faces.append_array(rock.get_faces())
		west.add_wild(q[0], q[1], float(q[2]) * 1.06, float(q[3]))
		tops.append(at + Vector3(0, float(q[3]) * West.SCALE, 0))
	_plants(in_town)


func _show(parent: Node3D, mesh: Mesh, mat: Material, shadow: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _n(x: float, y: float, z: float) -> float:
	return noise.get_noise_3d(x, y, z)


# Rings of points about a middle, joined into a skin. ring(j, angle) says where each point is.
# Every triangle goes round clockwise as you see it from outside: that is the side that is drawn.
func _rings(rows: int, seg: int, ring: Callable, near: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in rows:
		for k in seg + 1:
			var p: Vector3 = ring.call(j, TAU * (k % seg) / seg)
			v.append(p)
			uv.append(Vector2(near, float(j) / (rows - 1)))
	for j in rows - 1:
		for k in seg:
			var q := j * (seg + 1) + k
			idx.append_array(PackedInt32Array([q, q + 1, q + seg + 1, q + 1, q + seg + 2, q + seg + 1]))
	var st := SurfaceTool.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	st.create_from(m, 0)
	st.generate_normals()
	return st.commit()


# A plateau: a skirt of fallen rock, a cliff in two or three steps with gullies down it, a flat top.
func _mesa(at: Vector3, wide: float, high: float, own: float, seg: int, skirt: float) -> ArrayMesh:
	#        how far out, how high, how rough
	var line := [[1.0 + skirt * 2.4, -0.02, 0.4], [1.0 + skirt * 1.5, 0.09, 0.7], [1.0 + skirt * 0.7, 0.24, 0.9], [1.02 + skirt * 0.15, 0.38, 1.0], [1.0, 0.40, 1.1],
		[0.985, 0.56, 1.2], [0.97, 0.66, 1.2], [0.90, 0.675, 1.0], [0.885, 0.80, 1.2], [0.87, 0.965, 1.2], [0.85, 0.995, 1.0], [0.80, 1.0, 0.8], [0.45, 1.01, 0.3], [0.0, 1.015, 0.0]]
	var long := 1.0 + 0.45 * absf(_n(own, 3.0, 1.0))
	var turn := own
	return _rings(line.size(), seg, func(j: int, th: float) -> Vector3:
		var q: Array = line[j]
		var c := cos(th)
		var s := sin(th)
		var big := _n(c * 1.1 + own, s * 1.1, 0.0) * 0.55
		var gully := _n(c * 4.5 + own, s * 4.5, float(q[1]) * 0.6) * 0.20 + _n(c * 12.0 + own, s * 12.0, float(q[1]) * 1.2) * 0.075
		var r := wide * float(q[0]) * (1.0 + (big + gully * float(q[2])) * (1.0 if j < line.size() - 1 else 0.0))
		var p := Vector3(c * r * long, 0, s * r / long).rotated(Vector3.UP, turn)
		var y := high * float(q[1]) * (1.0 + 0.10 * _n(c * 1.6 + own, s * 1.6, 5.0) + (0.03 * _n(c * 9.0, s * 9.0, own) if j > 5 else 0.0))
		return at + p + Vector3(0, y, 0), skirt)


# A ring of mountains at the edge of everything, lower where the sun goes down.
func _mountains() -> ArrayMesh:
	var rows := 15
	return _rings(rows, 420, func(j: int, th: float) -> Vector3:
		var u := float(j) / (rows - 1)
		var r := lerpf(1240.0, 2250.0, u)
		var x := sin(th)
		var z := cos(th)
		var fold := 1.0 - absf(_n(x * 3.4, z * 3.4, u * 1.3)) * 2.0  # sharp ridges
		var fine := 1.0 - absf(_n(x * 11.0 + 7.0, z * 11.0, u * 2.4)) * 2.0
		var tall := 0.55 + 0.75 * _n(x * 1.7 + 3.0, z * 1.7, 0.0)
		var hump := sin(pow(u, 0.75) * PI)
		var sun_way := 1.0 - 0.72 * smoothstep(0.80, 0.97, x * sin(deg_to_rad(143.0)) + z * cos(deg_to_rad(143.0)))
		var h := hump * (0.25 + 0.75 * fold) * (0.8 + 0.28 * fine) * 330.0 * maxf(tall, 0.22) * sun_way
		return Vector3(x * r, h - 5.0, z * r), 1.0)


# ---------------------------------------------------------------- what grows

const GREEN := Color(0.27, 0.35, 0.22)
const SAGE := Color(0.45, 0.47, 0.37)

# A saguaro: a ribbed trunk and arms that bend up. The ribs are drawn by the shader.
func _saguaro(kind: int) -> ArrayMesh:
	var t := Toy.new()
	t.paint(GREEN, 0)
	var high: float = [4.6, 6.2, 3.4, 5.4][kind]
	var trunk := []
	var fat := []
	for k in 9:
		var u := k / 8.0
		trunk.append(Vector3(sin(u * 2.0 + kind) * 0.05, u * high, cos(u * 1.6 + kind) * 0.05))
		fat.append(0.235 * (0.86 + 0.24 * sin(u * 2.6 + 0.2)) * (1.0 if k < 8 else 0.72))
	t.tube(trunk, fat, 16)
	var arms: Array = [[[0.3, 0.40, 1.5], [3.3, 0.50, 1.1]], [[1.2, 0.36, 2.3], [4.1, 0.46, 1.9], [2.7, 0.60, 0.9]], [[2.0, 0.52, 0.8]], [[0.0, 0.42, 1.7], [2.9, 0.38, 2.2], [5.0, 0.62, 0.7], [1.5, 0.58, 1.0]]][kind]
	for q: Array in arms:
		var d := Vector3(cos(q[0]), 0, sin(q[0]))
		var y: float = high * float(q[1])
		var out := 0.62 + 0.1 * sin(float(q[0]) * 3.0)
		t.tube([Vector3(0, y, 0) + d * 0.12, Vector3(0, y - 0.03, 0) + d * out * 0.62, Vector3(0, y + 0.10, 0) + d * out * 0.93, Vector3(0, y + 0.36, 0) + d * out, Vector3(0, y + 0.36 + float(q[2]) * 0.5, 0) + d * out * 1.02, Vector3(0, y + 0.36 + float(q[2]), 0) + d * out], [0.13, 0.15, 0.165, 0.17, 0.165, 0.125], 12)
	return t.mesh()


# Flat pads, each growing from the edge of another, with red fruit on the top ones.
func _pear() -> ArrayMesh:
	var t := Toy.new()
	var r := RandomNumberGenerator.new()
	r.seed = 21
	for q in 7:
		var a := q * 0.9 + r.randf() * 0.4
		var foot := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.05, 0.42)
		var up := Vector3(cos(a) * r.randf_range(0.1, 0.5), 1.0, sin(a) * r.randf_range(0.1, 0.5)).normalized()
		var face := a + r.randf_range(-0.8, 0.8)
		for level in 3:
			var size := r.randf_range(0.17, 0.24) * (1.0 - level * 0.14)
			var keep: Transform3D = t.xf
			var y := up
			var x := Vector3(cos(face), 0, sin(face))
			x = (x - y * x.dot(y)).normalized()
			t.xf = Transform3D(Basis(x, y, x.cross(y)), foot + up * size)
			t.paint(GREEN.lerp(Color(0.38, 0.44, 0.24), r.randf() * 0.7), 1)
			t.ball(Vector3.ZERO, Vector3(size * 0.82, size * 1.08, 0.045), 14, 10)
			if level == 2 or r.randf() < 0.3:
				t.paint(Color(0.62, 0.12, 0.13), 3)
				for f in 3:
					t.ball(Vector3((f - 1) * size * 0.42, size * (1.08 - absf(f - 1.0) * 0.16), 0), Vector3(0.028, 0.05, 0.028), 6, 5)
			t.xf = keep
			foot += up * size * 1.85
			up = (up + Vector3(r.randf_range(-0.6, 0.6), 0.1, r.randf_range(-0.6, 0.6))).normalized()
			face += r.randf_range(-1.0, 1.0)
	return t.mesh()


func _barrel_cactus() -> ArrayMesh:
	var t := Toy.new()
	for q: Array in [[Vector3(0, 0, 0), 0.30], [Vector3(0.46, 0, 0.12), 0.20], [Vector3(-0.1, 0, 0.44), 0.16]]:
		var r: float = q[1]
		t.paint(GREEN.lerp(Color(0.36, 0.42, 0.2), 0.3), 0)
		t.ball((q[0] as Vector3) + Vector3(0, r * 1.0, 0), Vector3(r, r * 1.2, r), 20, 10)
		t.paint(Color(0.85, 0.5, 0.16), 3)
		for k in 6:
			t.ball((q[0] as Vector3) + Vector3(cos(k * 1.047) * r * 0.36, r * 2.12, sin(k * 1.047) * r * 0.36), Vector3(0.035, 0.05, 0.035), 6, 4)
	return t.mesh()


# Long stiff leaves from one middle, and on some a tall dry stalk of seed heads.
func _agave(stalk: bool) -> ArrayMesh:
	var t := Toy.new()
	t.paint(Color(0.38, 0.45, 0.36), 2)
	for k in 26:
		var a := k * 2.399
		var lean := lerpf(0.2, 1.3, k / 25.0)
		var d := Vector3(cos(a) * sin(lean), cos(lean) + 0.12, sin(a) * sin(lean)).normalized()
		var side := Vector3(-sin(a), 0, cos(a))
		var long := lerpf(0.75, 0.6, k / 25.0)
		t.tube([Vector3.ZERO, d * long * 0.45, d * long + Vector3(0, 0.05, 0)], [0.05, 0.055, 0.004], 5, false, 0.35, side)
	if stalk:
		t.paint(Color(0.5, 0.38, 0.24), 2)
		t.tube([Vector3(0, 0.2, 0), Vector3(0.05, 1.7, 0), Vector3(0.0, 3.1, 0.04)], [0.05, 0.04, 0.015], 7)
		for k in 9:
			var a := k * 2.4
			var y := 2.0 + k * 0.12
			t.ball(Vector3(cos(a) * 0.2, y + 0.1, sin(a) * 0.2) * Vector3(1.0 - k * 0.07, 1, 1.0 - k * 0.07), Vector3(0.1, 0.045, 0.1), 7, 4)
	return t.mesh()


# A round grey-green bush: a dome of little leaves in clumps.
func _sage() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for k in 150:
		var a := r.randf() * TAU
		var tilt := acos(r.randf())
		var d := Vector3(sin(tilt) * cos(a), cos(tilt), sin(tilt) * sin(a))
		var p := d * Vector3(0.5, 0.52, 0.5) * r.randf_range(0.45, 1.0)
		var side := d.cross(Vector3(r.randf(), 0.3, r.randf())).normalized() * r.randf_range(0.028, 0.05)
		var tip := p + (d + Vector3(0, 0.5, 0)).normalized() * r.randf_range(0.13, 0.24)
		var tone := SAGE.lerp(Color(0.36, 0.36, 0.24), r.randf())
		tone = tone.lightened(0.12) * (0.8 + 0.6 * p.length())
		for c: Vector3 in [p - side, p + side, tip]:
			st.set_normal((d + Vector3(0, 0.4, 0)).normalized())
			st.set_color(tone)
			st.set_uv(Vector2(4, 0))
			st.add_vertex(c)
	return st.commit()


func _boulder(own: float) -> ArrayMesh:
	return _rings(9, 14, func(j: int, th: float) -> Vector3:
		var ph := PI * j / 8.0
		var d := Vector3(sin(ph) * cos(th), -cos(ph), sin(ph) * sin(th))
		var r := 0.5 * (1.0 + 0.5 * _n(d.x * 1.3 + own, d.y * 1.3, d.z * 1.3) + 0.2 * _n(d.x * 4.0 + own, d.y * 4.0, d.z * 4.0))
		return Vector3(d.x * r, maxf(d.y, -0.4) * r * 0.75 + 0.14, d.z * r), 0.05)


# Is this a place where something may grow? Not in town, not on the road, not by the rails.
func _free(p: Vector3, r: float) -> bool:
	if p.z > -152.0 and p.z < 24.0 and absf(p.x) < 38.0:
		return false
	if absf(p.x + sin(p.z * 0.012) * 6.0) < 7.5 + r or absf(p.x) < 6.0 + r:
		return false
	if p.x > 8.0 and p.x < 62.0 and p.z < -138.0 and p.z > -170.0:
		return false
	if p.x > 30.0 and p.x < 62.0 and p.z > -37.0 and p.z < 0.0:
		return false
	if absf(west.rail_gap(p)) < 5.0 + r:
		return false
	return west.wild_at(p, r + 1.0) == false


func _plants(in_town: Node3D) -> void:
	var kinds := []  # [mesh, how many, smallest, biggest, solid radius (0 = none), height, nearest, seen how far, material]
	for k in 4:
		kinds.append([_saguaro(k), 34, 0.85, 1.45, 0.34, [4.6, 6.2, 3.4, 5.4][k], 46.0, 0.0, plant_mat])
	kinds.append([_pear(), 150, 0.9, 1.7, 0.0, 0.0, 34.0, 330.0, plant_mat])
	kinds.append([_barrel_cactus(), 110, 0.8, 1.5, 0.0, 0.0, 34.0, 260.0, plant_mat])
	kinds.append([_agave(false), 130, 0.9, 1.5, 0.0, 0.0, 34.0, 260.0, plant_mat])
	kinds.append([_agave(true), 46, 0.9, 1.3, 0.0, 0.0, 40.0, 420.0, plant_mat])
	kinds.append([_sage(), 1500, 0.9, 2.1, 0.0, 0.0, 30.0, 300.0, plant_mat])
	kinds.append([_boulder(2.0), 70, 0.7, 2.6, 0.5, 0.6, 38.0, 0.0, rock_mat])
	kinds.append([_boulder(8.0), 70, 0.6, 2.2, 0.5, 0.6, 38.0, 0.0, rock_mat])
	kinds.append([_boulder(5.0), 420, 0.12, 0.45, 0.0, 0.0, 30.0, 150.0, rock_mat])
	for q: Array in kinds:
		var tiles := {}
		var tile := 400.0 if q[7] == 0.0 else 70.0
		var made := 0
		var tries := 0
		while made < int(q[1]) and tries < int(q[1]) * 12:
			tries += 1
			var th := rng.randf() * TAU
			var r := lerpf(float(q[6]), 232.0, sqrt(rng.randf()))
			var p := Vector3(cos(th) * r, 0, sin(th) * r) + West.MIDDLE
			# they grow in company: more in some places than others
			if _n(p.x * 0.012, p.z * 0.012, float(q[2]) * 9.0) + rng.randf_range(-0.35, 0.35) < -0.05:
				continue
			var size := rng.randf_range(q[2], q[3])
			if not _free(p, float(q[4]) * size):
				continue
			var key := Vector2i(floori(p.x / tile), floori(p.z / tile))
			if not tiles.has(key):
				tiles[key] = []
			tiles[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.9, 1.1), size)), p))
			if q[4] > 0.0:
				west.add_wild(p.x, p.z, float(q[4]) * size, float(q[5]) * size)
			made += 1
		plants += made
		for key: Vector2i in tiles:
			var list: Array = tiles[key]
			var c := Vector3((key.x + 0.5) * tile, 0, (key.y + 0.5) * tile)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = q[0]
			mm.instance_count = list.size()
			for i in list.size():
				var tf: Transform3D = list[i]
				tf.origin -= c
				mm.set_instance_transform(i, tf)
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = q[8]
			mi.position = c
			if q[7] > 0.0:
				mi.visibility_range_end = q[7]
			if q[4] == 0.0:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			in_town.add_child(mi)


# The hour, from the sky: how the far rocks fade into the air.
func light(air: Color, fade: float, day: float, sun_dir: Vector3, sun: Color) -> void:
	rock_mat.set_shader_parameter("sun_dir", sun_dir)
	rock_mat.set_shader_parameter("sun_col", sun)
	rock_mat.set_shader_parameter("air", air)
	rock_mat.set_shader_parameter("fade", fade)
	plant_mat.set_shader_parameter("day", day)
