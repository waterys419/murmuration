extends RefCounted
class_name Meshes
## Procedural meshes: birds, the falcon, reeds and the land around the marsh.


static func _bird_tris(verts: PackedVector3Array, cols: PackedColorArray, uvs: PackedVector2Array,
		uv2s: PackedVector2Array, off: Vector3, seed: float, span: float, falcon: bool) -> void:
	var s := span
	var tri := []
	if falcon:
		# long pointed swept wings, slim body, long tail
		tri = [
			[Vector3(0, 0, 0.42), 0.0], [Vector3(-0.07, 0, 0.0), 0.0], [Vector3(0, 0, -0.35), 0.0],
			[Vector3(0, 0, 0.42), 0.0], [Vector3(0, 0, -0.35), 0.0], [Vector3(0.07, 0, 0.0), 0.0],
			[Vector3(-0.07, 0, -0.3), 0.0], [Vector3(0.07, 0, -0.3), 0.0], [Vector3(0, 0, -0.62), 0.0],
			[Vector3(0, 0, 0.2), 0.0], [Vector3(-0.28, 0, 0.02), 0.45], [Vector3(0, 0, -0.12), 0.0],
			[Vector3(-0.28, 0, 0.02), 0.45], [Vector3(-0.62, 0, -0.32), 1.0], [Vector3(0, 0, -0.12), 0.0],
			[Vector3(0, 0, 0.2), 0.0], [Vector3(0, 0, -0.12), 0.0], [Vector3(0.28, 0, 0.02), 0.45],
			[Vector3(0.28, 0, 0.02), 0.45], [Vector3(0, 0, -0.12), 0.0], [Vector3(0.62, 0, -0.32), 1.0],
			[Vector3(0, 0.07, 0.15), 0.0], [Vector3(0, -0.05, 0.3), 0.0], [Vector3(0, 0, -0.3), 0.0],
		]
	else:
		# starling: short body, triangular pointed wings, short tail
		tri = [
			[Vector3(0, 0, 0.34), 0.0], [Vector3(-0.07, 0, 0.04), 0.0], [Vector3(0, 0, -0.24), 0.0],
			[Vector3(0, 0, 0.34), 0.0], [Vector3(0, 0, -0.24), 0.0], [Vector3(0.07, 0, 0.04), 0.0],
			[Vector3(-0.1, 0, -0.36), 0.0], [Vector3(0.1, 0, -0.36), 0.0], [Vector3(0, 0, -0.14), 0.0],
			[Vector3(0, 0, 0.14), 0.0], [Vector3(-0.52, 0, -0.12), 1.0], [Vector3(0, 0, -0.1), 0.0],
			[Vector3(0, 0, 0.14), 0.0], [Vector3(0, 0, -0.1), 0.0], [Vector3(0.52, 0, -0.12), 1.0],
			[Vector3(0, 0.06, 0.1), 0.0], [Vector3(0, -0.05, 0.26), 0.0], [Vector3(0, 0, -0.24), 0.0],
		]
	for e in tri:
		verts.append(e[0] * s)
		cols.append(Color(e[1], 0, 0, 1))
		uvs.append(Vector2(off.x, off.z))
		uv2s.append(Vector2(off.y, seed))


static func _arr(verts: PackedVector3Array, cols: PackedColorArray, uvs: PackedVector2Array, uv2s: PackedVector2Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	norms.fill(Vector3.UP)
	a[Mesh.ARRAY_NORMAL] = norms
	a[Mesh.ARRAY_COLOR] = cols
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_TEX_UV2] = uv2s
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func bird_cluster(k: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	for b in k:
		var off := Vector3.ZERO
		if b > 0:
			off = Vector3(rng.randf_range(-1.7, 1.7), rng.randf_range(-0.7, 0.7), rng.randf_range(-1.7, 1.7))
		_bird_tris(v, c, u, u2, off, rng.randf(), rng.randf_range(0.85, 1.1), false)
	return _arr(v, c, u, u2)


# Where each bird of a cluster sits, and its own number, read back from the mesh itself.
static func beside(cluster: ArrayMesh, k: int) -> Array[Vector4]:
	var a := cluster.surface_get_arrays(0)
	var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var u2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var out: Array[Vector4] = []
	for b in k:
		var i := b * u.size() / k
		out.append(Vector4(u[i].x, u2[i].x, u[i].y, u2[i].y))
	return out


static func falcon() -> ArrayMesh:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	_bird_tris(v, c, u, u2, Vector3.ZERO, 0.3, 2.6, true)
	return _arr(v, c, u, u2)


static func reed_clump(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades := 7
	for b in blades:
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.5)
		var h := rng.randf_range(1.6, 3.0)
		var lean := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
		var w := rng.randf_range(0.03, 0.06)
		var side := Vector3(cos(a + 1.57), 0, sin(a + 1.57)) * w
		var top := base + Vector3(0, h, 0) + lean
		var n := side.cross(Vector3.UP).normalized()
		st.set_normal(n)
		st.set_color(Color(0, 0, 0)); st.add_vertex(base - side)
		st.set_color(Color(0, 0, 0)); st.add_vertex(base + side)
		st.set_color(Color(1, 0, 0)); st.add_vertex(top)
		if b % 2 == 0:
			# feathery seed head
			var hd := top + lean.normalized() * 0.05
			var p1 := hd + Vector3(0, -0.45, 0) + side * 2.5
			var p2 := hd + Vector3(0, -0.45, 0) - side * 2.5
			var p3 := hd + Vector3(0, 0.12, 0)
			st.set_color(Color(1, 0, 0)); st.add_vertex(p1)
			st.set_color(Color(1, 0, 0)); st.add_vertex(p2)
			st.set_color(Color(1, 0, 0)); st.add_vertex(p3)
	return st.commit()


static func shore_radius(theta: float) -> float:
	return 250.0 + sin(theta * 3.0 + 0.4) * 30.0 + sin(theta * 7.0 + 1.3) * 14.0 + sin(theta * 13.0) * 6.0


## surface and solids, when given, get the land's vertex rings and each tree's parts for flying.
static func land(rng: RandomNumberGenerator, surface: Array = [], solids: Array = []) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 220
	var rings := [0.0, 6.0, 18.0, 40.0, 80.0, 150.0, 260.0, 420.0, 600.0, 820.0, 1100.0, 1500.0, 2000.0]
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.004
	var grid := []
	for ri in rings.size():
		var row := []
		for si in seg + 1:
			var th := TAU * si / seg
			var r: float = shore_radius(th) + rings[ri]
			var p := Vector3(cos(th) * r, 0, sin(th) * r)
			var h := smoothstep(0.0, 30.0, rings[ri]) * 2.2
			h += maxf(noise.get_noise_2d(p.x, p.z), 0.0) * 6.0 * smoothstep(20.0, 120.0, rings[ri])
			var hill := (noise.get_noise_2d(p.x * 0.4 + 500.0, p.z * 0.4) * 0.5 + 0.5)
			h += hill * hill * 110.0 * smoothstep(400.0, 1100.0, rings[ri])
			p.y = h
			var far := clampf(rings[ri] / 1100.0, 0.0, 1.0)
			var col := Color(0.06, 0.07, 0.04).lerp(Color(0.09, 0.1, 0.12), far)
			row.append([p, col])
		grid.append(row)
	for ri in rings.size() - 1:
		for si in seg:
			var a: Array = grid[ri][si]
			var b: Array = grid[ri][si + 1]
			var c: Array = grid[ri + 1][si]
			var d: Array = grid[ri + 1][si + 1]
			for q in [a, c, b, b, c, d]:
				st.set_color(q[1])
				st.add_vertex(q[0])
	surface.append_array(grid)
	# trees on the banks
	var sph := SphereMesh.new()
	sph.radial_segments = 8
	sph.rings = 4
	var sa: Array = sph.get_mesh_arrays()
	var sv: PackedVector3Array = sa[Mesh.ARRAY_VERTEX]
	var si_: PackedInt32Array = sa[Mesh.ARRAY_INDEX]
	var trees := 0
	var tries := 0
	while trees < 420 and tries < 5000:
		tries += 1
		var th := rng.randf() * TAU
		var dist := rng.randf_range(35.0, 520.0)
		if dist > 140.0 and rng.randf() < 0.5:
			continue
		# groves: thin out between clumps
		if noise.get_noise_2d(cos(th) * 900.0, sin(th) * 900.0) < -0.15:
			continue
		var r := shore_radius(th) + dist
		var base := Vector3(cos(th) * r, 0, sin(th) * r)
		base.y = smoothstep(0.0, 30.0, dist) * 2.2 - 0.3
		var tall := rng.randf() < 0.35
		var hgt := rng.randf_range(9.0, 16.0) if not tall else rng.randf_range(16.0, 26.0)
		var tc := Color(0.035, 0.035, 0.03)
		_box(st, base, Vector3(0.35, hgt * 0.55, 0.35), tc)
		solids.append([base.x, base.z, 0.5, base.y + hgt * 1.1])
		var blobs := rng.randi_range(4, 7)
		for bI in blobs:
			var rad := (hgt * (0.16 if tall else 0.3)) * rng.randf_range(0.7, 1.2)
			var bp := base + Vector3(rng.randf_range(-1, 1) * rad * 0.8, hgt * rng.randf_range(0.5, 0.95), rng.randf_range(-1, 1) * rad * 0.8)
			var scl := Vector3(rad, rad * (1.6 if tall else 0.85), rad)
			solids.append([bp.x, bp.z, rad, bp.y + scl.y])
			for idx in si_:
				st.set_color(tc)
				st.add_vertex(bp + sv[idx] * scl * 2.0)
		trees += 1
	st.generate_normals()
	return st.commit()


static func _box(st: SurfaceTool, base: Vector3, half: Vector3, col: Color) -> void:
	var c := base + Vector3(0, half.y, 0)
	var p := []
	for z in [-1, 1]:
		for y in [-1, 1]:
			for x in [-1, 1]:
				p.append(c + Vector3(x * half.x, y * half.y, z * half.z))
	var faces := [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
	for f in faces:
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.add_vertex(p[f[k]])
