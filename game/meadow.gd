extends RefCounted
## The firefly meadow: a warm night, tall grass, round bushes, a small still pond and a big soft moon.
## Everything is seeded and made here, so the meadow and its reflection in the pond share the same meshes.

const POND := Vector3(-34, 0, 46)
const POND_R := 24.0
const ROOST := Vector3(92, 1.6, -58)  # a thicket of round bushes where the starlings sleep
const ROOST_R := 23.0
const LIMIT := 560.0
# UV.x on the ground mesh says what a face is made of.
enum { GROUND, ROCK, WOOD, FAR }

var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var ground_mesh: ArrayMesh
var hills_mesh: ArrayMesh
var landing_mesh: ArrayMesh
var surface_grid := []  # polar rows, for flying
var bush_mm: Array[MultiMesh] = []
var far_mm: MultiMesh
var grass: Array[MultiMesh] = []
var bushes := []  # [foot, radius, height] of every bush, kept for flying and the self test
var far_trees := []
var solids := []  # [x, z, radius, top, drop]
var stones := []  # flat stones at the water's edge: good places to land
var grass_count := 0
var _landing := PackedVector3Array()  # every triangle a bird could stand on, inside the limit


static func pond_radius(th: float) -> float:
	return POND_R + sin(th * 2.0 + 0.4) * 3.5 + sin(th * 5.0 + 1.3) * 1.6 + sin(th * 9.0 + 2.2) * 0.7


# How far a point is from the water's edge: below zero in the pond.
static func pond_edge(x: float, z: float) -> float:
	var dx := x - POND.x
	var dz := z - POND.z
	return sqrt(dx * dx + dz * dz) - pond_radius(atan2(dz, dx))


func height(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	var h := 0.55 + noise.get_noise_2d(x * 0.8, z * 0.8) * 0.9 + noise.get_noise_2d(x * 3.0 + 50.0, z * 3.0) * 0.22
	# low rolling hills close in the far side, so the meadow feels held
	h += smoothstep(260.0, 720.0, r) * 30.0 + noise.get_noise_2d(x * 0.3 + 300.0, z * 0.3) * 14.0 * smoothstep(200.0, 700.0, r)
	var bank := smoothstep(-5.0, 7.0, pond_edge(x, z))
	return lerpf(-1.4, h, bank)


func build() -> void:
	rng.seed = 2412
	noise.seed = 57
	noise.frequency = 0.008
	ground_mesh = _ground()
	hills_mesh = _hills()
	_bushes()
	_grass()
	_flowers()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _landing
	landing_mesh = ArrayMesh.new()
	landing_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_landing = PackedVector3Array()


# ---------------------------------------------------------------- ground, stones and a log

func _ground() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [0.0]
	var r := 2.5
	while r <= 140.0:
		rings.append(r)
		r += 2.5
	rings.append_array([152.0, 168.0, 188.0, 212.0, 242.0, 280.0, 325.0, 380.0, 445.0, 520.0, 605.0, 700.0, 810.0, 940.0])
	var seg := 360
	var grid := []
	for d: float in rings:
		var row := []
		for si in seg + 1:
			var th := TAU * si / seg
			var p := Vector3(cos(th) * d, 0.0, sin(th) * d)
			p.y = height(p.x, p.z)
			var edge := pond_edge(p.x, p.z)
			var lush := noise.get_noise_2d(p.x * 2.0 + 9.0, p.z * 2.0) * 0.5 + 0.5
			var col := Color(0.03, 0.045, 0.022).lerp(Color(0.05, 0.062, 0.03), lush)
			col = col.lerp(Color(0.07, 0.058, 0.042), 1.0 - smoothstep(-1.0, 4.0, edge))
			col = col.lerp(Color(0.03, 0.045, 0.035), smoothstep(250.0, 600.0, d))
			row.append([p, col])
		grid.append(row)
	surface_grid = grid
	for ri in rings.size() - 1:
		for si in seg:
			var q := [grid[ri][si], grid[ri + 1][si], grid[ri][si + 1], grid[ri][si + 1], grid[ri + 1][si], grid[ri + 1][si + 1]]
			for v in q:
				st.set_uv(Vector2(GROUND, 0))
				st.set_color(v[1])
				st.add_vertex(v[0])
				# only what lies inside the flying limit is needed for landing
				if rings[ri + 1] <= LIMIT + 60.0:
					_landing.append(v[0])
	# flat stones at the edge of the pond, and an old log half in the water
	for th: float in [0.35, 1.9, 2.05, 3.6, 4.4, 5.6]:
		var rr := pond_radius(th) + rng.randf_range(-0.5, 1.8)
		var at := POND + Vector3(cos(th) * rr, 0.0, sin(th) * rr)
		at.y = maxf(height(at.x, at.z), -0.2)
		_stone(st, at, rng.randf_range(1.3, 2.1))
	var la := POND + Vector3(cos(2.8), 0, sin(2.8)) * (pond_radius(2.8) + 4.0)
	la.y = height(la.x, la.z) + 0.45
	var lb := POND + Vector3(cos(2.95), 0, sin(2.95)) * (pond_radius(2.95) - 3.5)
	lb.y = -0.25
	_tube(st, la, lb, 0.42, 0.34, Color(0.045, 0.035, 0.025), WOOD, 7)
	st.index()
	st.generate_normals()
	return st.commit()


# A low flat-topped stone, the kind a bird can stand on.
func _stone(st: SurfaceTool, at: Vector3, size: float) -> void:
	var sph := SphereMesh.new()
	sph.radial_segments = 10
	sph.rings = 5
	var arr: Array = sph.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var squash := Vector3(rng.randf_range(1.0, 1.3), 0.9, rng.randf_range(0.9, 1.2)) * size
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	var seed := rng.randf() * 100.0
	var top := 0.34 * size
	solids.append([at.x, at.z, size * 1.05, at.y + top + 0.05])
	stones.append(at + Vector3(0, top, 0))
	var shade := Color(0.13, 0.125, 0.12) * rng.randf_range(0.8, 1.15)
	for i in idx:
		var v := verts[i]
		var bump := 1.0 + 0.12 * noise.get_noise_3d(v.x * 90.0 + seed, v.y * 90.0, v.z * 90.0)
		var p := turn * (v * squash * bump)
		p.y = minf(p.y, top)  # worn flat on top
		var w := at + p
		st.set_uv(Vector2(ROCK, 0))
		st.set_color(shade)
		st.add_vertex(w)
		_landing.append(w)


func _tube(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, col: Color, kind: int, n := 6) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(axis)
	var r := maxf(ra, rb)
	solids.append([(a.x + b.x) * 0.5, (a.z + b.z) * 0.5, r + Vector2(b.x - a.x, b.z - a.z).length() * 0.5, maxf(a.y, b.y) + r])
	for i in n:
		var t0 := TAU * i / n
		var t1 := TAU * (i + 1) / n
		var d0 := side * cos(t0) + up * sin(t0)
		var d1 := side * cos(t1) + up * sin(t1)
		for v in [a + d0 * ra, b + d0 * rb, b + d1 * rb, a + d0 * ra, b + d1 * rb, a + d1 * ra]:
			st.set_uv(Vector2(kind, 0))
			st.set_color(col)
			st.add_vertex(v)


# Two low, far ridges beyond the hills, so the edge of the world is a soft line, not an end.
func _hills() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in 2:
		var r0 := 1150.0 + layer * 420.0
		var seg := 320
		var row_lo := []
		var row_hi := []
		for si in seg + 1:
			var th := TAU * si / seg
			var p := Vector2(cos(th), sin(th))
			var hgt := 45.0 + layer * 35.0 + (noise.get_noise_2d(p.x * 260.0 + layer * 500.0, p.y * 260.0) * 0.5 + 0.5) * (60.0 + layer * 50.0)
			row_lo.append(Vector3(p.x * (r0 - 180.0), 0.0, p.y * (r0 - 180.0)))
			row_hi.append(Vector3(p.x * r0, hgt, p.y * r0))
		var col := Color(0.025, 0.035, 0.04) if layer == 0 else Color(0.04, 0.05, 0.065)
		for si in seg:
			for v in [row_lo[si], row_hi[si], row_lo[si + 1], row_lo[si + 1], row_hi[si], row_hi[si + 1]]:
				st.set_uv(Vector2(FAR, layer))
				st.set_color(col)
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------- bushes and far trees

# One round bush, about one unit wide: a lumpy ball sitting a little into the ground.
# COLOR: r = how open to the sky, g = height up the bush.
func bush(seed: float) -> ArrayMesh:
	var sph := SphereMesh.new()
	sph.radial_segments = 14
	sph.rings = 8
	var arr: Array = sph.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in idx:
		var v := verts[i] * 2.0  # the sphere mesh is half a unit in radius
		var lump := 1.0 + 0.2 * noise.get_noise_3d(v.x * 70.0 + seed, v.y * 70.0, v.z * 70.0) + 0.08 * noise.get_noise_3d(v.x * 220.0, v.y * 220.0 + seed, v.z * 220.0)
		var p := v * lump
		p.y = maxf(p.y, -0.3)
		p.y += 0.3
		st.set_color(Color(clampf(0.5 + v.y * 0.5, 0.0, 1.0), clampf(p.y / 1.3, 0.0, 1.0), 0.0))
		st.add_vertex(p)
	st.index()
	st.generate_normals()
	return st.commit()


func _bushes() -> void:
	var meshes: Array[ArrayMesh] = [bush(1.0), bush(37.0), bush(81.0)]
	var lists: Array = [[], [], []]
	var clump := FastNoiseLite.new()
	clump.seed = 12
	clump.frequency = 0.012
	# the roost thicket: a tight ring of large bushes
	for i in 15:
		var a := i * 2.399
		var rr := sqrt(i + 0.5) / sqrt(15.0) * ROOST_R * 0.8
		var foot := Vector3(ROOST.x + cos(a) * rr, 0, ROOST.z + sin(a) * rr)
		_add_bush(lists, foot, rng.randf_range(2.4, 3.2), rng.randf_range(0.8, 0.95))
	var tries := 0
	while bushes.size() < 190 and tries < 20000:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 300.0 + 12.0
		var foot := Vector3(cos(a) * r, 0, sin(a) * r)
		if pond_edge(foot.x, foot.z) < 6.0 or foot.distance_to(Vector3(ROOST.x, 0, ROOST.z)) < ROOST_R + 4.0:
			continue
		if rng.randf() > smoothstep(-0.15, 0.45, clump.get_noise_2d(foot.x, foot.z)):
			continue
		_add_bush(lists, foot, rng.randf_range(0.9, 2.6), rng.randf_range(0.65, 0.9))
	for v in 3:
		bush_mm.append(_instances(lists[v], meshes[v], false))
	# far trees on the hills: big round crowns, black against the sky
	var crowns := []
	tries = 0
	while crowns.size() < 760 and tries < 40000:
		tries += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(380.0, 820.0)
		var foot := Vector3(cos(a) * r, 0, sin(a) * r)
		if rng.randf() > smoothstep(-0.3, 0.3, clump.get_noise_2d(foot.x * 0.6, foot.z * 0.6)):
			continue
		foot.y = height(foot.x, foot.z)
		var w := rng.randf_range(4.5, 8.5)
		var tall := w * rng.randf_range(1.0, 1.4)
		# lift the crown onto a trunk the darkness hides
		var at := foot + Vector3(0, tall * 0.55, 0)
		crowns.append([at, w, tall])
		far_trees.append([foot, w, tall * 0.55 + tall * 1.3])
	far_mm = _instances(crowns, meshes[0], false)


func _add_bush(lists: Array, foot: Vector3, r: float, squat: float) -> void:
	foot.y = height(foot.x, foot.z) - 0.15
	var h := r * squat
	bushes.append([foot, r, h * 1.3])
	solids.append([foot.x, foot.z, r * 0.95, foot.y + h * 1.3, h * 0.8])
	lists[rng.randi() % 3].append([foot, r, h])


func _instances(list: Array, mesh: ArrayMesh, landable: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	var verts := mesh.get_faces()
	for i in list.size():
		var r: float = list[i][1]
		var h: float = list[i][2]
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, h, r))
		var tf := Transform3D(b, list[i][0])
		mm.set_instance_transform(i, tf)
		mm.set_instance_custom_data(i, Color(rng.randf_range(0.75, 1.2), rng.randf() * TAU, rng.randf(), 0.0))
		if landable:
			for v in verts:
				_landing.append(tf * v)
	return mm


# ---------------------------------------------------------------- tall grass

# One clump of tall grass blades, one unit tall. COLOR.g = height up the blade.
func grass_clump() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 9:
		var a := rng.randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.32)
		var face := rng.randf() * TAU
		var side := Vector3(cos(face), 0, sin(face))
		var lean := Vector3(-side.z, 0, side.x) * rng.randf_range(0.08, 0.3)
		var w := rng.randf_range(0.022, 0.04)
		var tall := rng.randf_range(0.7, 1.0)
		var b0 := off - side * w
		var b1 := off + side * w
		var m0 := off + lean * 0.35 + Vector3.UP * tall * 0.55 - side * w * 0.7
		var m1 := off + lean * 0.35 + Vector3.UP * tall * 0.55 + side * w * 0.7
		var tip := off + lean + Vector3.UP * tall
		var n := (lean + Vector3.UP * 0.3).normalized()
		for v in [[b0, 0.0], [b1, 0.0], [m1, 0.55], [b0, 0.0], [m1, 0.55], [m0, 0.55], [m0, 0.55], [m1, 0.55], [tip, 1.0]]:
			st.set_normal(n)
			st.set_color(Color(rng.randf_range(0.8, 1.0), v[1], 0.0))
			st.add_vertex(v[0])
	return st.commit()


## Three thin stems, each with one small open flower that looks up.
func flower_clump() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := TAU * (k / 3.0) + rng.randf_range(-0.5, 0.5)
		var off := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.08, 0.3)
		var face := rng.randf() * TAU
		var side := Vector3(cos(face), 0, sin(face)) * 0.012
		var head := off * 1.5 + Vector3.UP * rng.randf_range(0.72, 1.0)
		for v in [[off - side, 0.0], [off + side, 0.0], [head, 0.8]]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(1.0, v[1], 0.0))
			st.add_vertex(v[0])
		var up := (off * 0.9 + Vector3.UP).normalized()
		var px := up.cross(Vector3.FORWARD).normalized()
		var pz := up.cross(px)
		var big := rng.randf_range(0.065, 0.09)
		for p in 5:
			var b := TAU * p / 5.0
			var l := b - 0.6
			var r := b + 0.6
			for v: Vector3 in [Vector3.ZERO, (px * cos(l) + pz * sin(l)) * big * 0.72 + up * 0.03, (px * cos(r) + pz * sin(r)) * big * 0.72 + up * 0.03,
					(px * cos(l) + pz * sin(l)) * big * 0.72 + up * 0.03, (px * cos(b) + pz * sin(b)) * big * 1.15 + up * 0.035, (px * cos(r) + pz * sin(r)) * big * 0.72 + up * 0.03]:
				st.set_normal(up)
				st.set_color(Color(1.0, 0.9, 1.0))
				st.add_vertex(head + v)
	return st.commit()


## Night flowers, in loose drifts: most of them near the pond and around the old wall and the log.
func _flowers() -> void:
	var clump := flower_clump()
	var cells := {}
	for drift in 46:
		var a := rng.randf() * TAU
		var far := 14.0 + 120.0 * pow(rng.randf(), 1.4)
		var mid := Vector2(cos(a), sin(a)) * far
		var wide := rng.randf_range(3.0, 9.0)
		var tint := 0.0 if rng.randf() < 0.62 else 1.0
		for k in rng.randi_range(22, 64):
			var q := mid + Vector2(rng.randfn(), rng.randfn()) * wide * 0.5
			if pond_edge(q.x, q.y) < 0.8:
				continue
			var key := Vector2i(floori(q.x / 60.0), floori(q.y / 60.0))
			if not cells.has(key):
				cells[key] = []
			cells[key].append([Vector3(q.x, height(q.x, q.y) - 0.03, q.y), clampf(tint + rng.randf_range(-0.2, 0.2), 0.0, 1.0)])
	for key in cells:
		var list: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = clump
		mm.instance_count = list.size()
		for i in list.size():
			var s := rng.randf_range(0.8, 1.25)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), list[i][0]))
			mm.set_instance_custom_data(i, Color(rng.randf_range(0.9, 1.1), rng.randf() * TAU, list[i][1], 0.0))
		grass.append(mm)


func _grass() -> void:
	var clumps: Array[ArrayMesh] = [grass_clump(), grass_clump()]
	# chunks of 60 m, so the grass out of view is never drawn
	var cells := {}
	var reach := 175.0
	var tries := 0
	while grass_count < 44000 and tries < 140000:
		tries += 1
		var p := Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
		var r := Vector2(p.x, p.z).length()
		if r > reach or rng.randf() > 1.0 - smoothstep(80.0, reach, r) * 0.8:
			continue
		var edge := pond_edge(p.x, p.z)
		if edge < 0.6:
			continue
		p.y = height(p.x, p.z) - 0.05
		var key := Vector2i(floori(p.x / 60.0), floori(p.z / 60.0))
		if not cells.has(key):
			cells[key] = []
		# taller at the water's edge, shorter where it is trodden near the middle
		var tall := rng.randf_range(0.45, 0.95) * (1.0 + 0.5 * (1.0 - smoothstep(0.6, 6.0, edge)))
		cells[key].append([p, tall])
		grass_count += 1
	var v := 0
	for key in cells:
		var list: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = clumps[v % 2]
		v += 1
		mm.instance_count = list.size()
		for i in list.size():
			var tall: float = list[i][1]
			var w := rng.randf_range(0.8, 1.3)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, tall, w))
			mm.set_instance_transform(i, Transform3D(b, list[i][0]))
			mm.set_instance_custom_data(i, Color(rng.randf_range(0.8, 1.15), rng.randf() * TAU, 0.0, 0.0))
		grass.append(mm)
