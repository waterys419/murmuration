extends RefCounted
## Above the clouds at sunrise: an endless soft sea of cloud, a few tall cloud towers and two
## mountain tips. The tips are the only firm ground; the starlings roost on the near one's shoulder.

const TOP := 0.0  # the mean height of the cloud tops
const FLOOR := -40.0  # how deep into the cloud you can dip
const PEAK := Vector3(162, 0, -158)
const PEAK_R := 105.0
const ROOST := Vector3(112, 3.5, -110)  # a broad stone shoulder just clear of the cloud tops
const ROOST_R := 23.0
const FAR_PEAK := Vector3(-330, 0, 300)
const FAR_PEAK_R := 120.0
const LIMIT := 520.0
const SEA := 600.0  # half the size of the fine cloud grid
# cloud towers: x, z, radius, height
const TOWERS := [
	[-260.0, -330.0, 62.0, 150.0],
	[390.0, 180.0, 80.0, 210.0],
	[-520.0, -40.0, 70.0, 120.0],
	[60.0, 560.0, 90.0, 190.0],
	[620.0, -420.0, 110.0, 260.0],
]

var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var sea_mesh: ArrayMesh
var far_sea_mesh: ArrayMesh
var tower_mesh: ArrayMesh
var peaks_mesh: ArrayMesh  # the two tips you can reach and land on
var far_peaks_mesh: ArrayMesh  # far summits, for the horizon only
var peak_grids := []  # [grid, centre] for flying


func build() -> void:
	rng.seed = 909
	noise.seed = 4
	noise.frequency = 0.01
	sea_mesh = _sea()
	far_sea_mesh = _far_sea()
	tower_mesh = _towers()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_peak(st, PEAK, PEAK_R, 128.0, true)
	_peak(st, FAR_PEAK, FAR_PEAK_R, 168.0, false)
	st.index()
	st.generate_normals()
	peaks_mesh = st.commit()
	far_peaks_mesh = _far_peaks()


# Height of a tip's rock at x, z. The near tip has a broad shoulder facing the middle.
func rock(c: Vector3, r_max: float, top: float, shoulder: bool, x: float, z: float) -> float:
	var d := Vector2(x - c.x, z - c.z).length()
	var u := d / r_max
	# ridges and gullies run down the slopes, so a tip never reads as a plain cone
	var ridged := 1.0 - absf(noise.get_noise_2d(x * 1.1 + c.x, z * 1.1))
	var h := top * pow(maxf(1.0 - u, 0.0), 1.7) * (0.7 + 0.42 * ridged) + FLOOR * smoothstep(0.55, 1.0, u)
	h += noise.get_noise_2d(x * 1.6, z * 1.6) * 12.0 * (1.0 - u) + noise.get_noise_2d(x * 5.0, z * 5.0) * 2.5
	if shoulder:
		var s := Vector2(x - ROOST.x, z - ROOST.z).length()
		var ledge := ROOST.y - 0.5 + noise.get_noise_2d(x * 3.0, z * 3.0) * 0.6
		var k := 1.0 - smoothstep(ROOST_R + 2.0, ROOST_R + 16.0, s)
		h = lerpf(h, ledge, k)
	return h


func _peak(st: SurfaceTool, c: Vector3, r_max: float, top: float, shoulder: bool) -> void:
	var seg := 120
	var rings := [0.0]
	var r := 1.5
	while r < r_max * 1.45:
		rings.append(r)
		r += maxf(1.5, r * 0.06)
	var grid := []
	for d: float in rings:
		var row := []
		for si in seg + 1:
			var th := TAU * si / seg
			var x := c.x + cos(th) * d
			var z := c.z + sin(th) * d
			row.append(Vector3(x, rock(c, r_max, top, shoulder, x, z), z))
		grid.append(row)
	peak_grids.append([grid, Vector2(c.x, c.z)])
	for ri in rings.size() - 1:
		for si in seg:
			for v in [grid[ri][si], grid[ri + 1][si], grid[ri][si + 1], grid[ri][si + 1], grid[ri + 1][si], grid[ri + 1][si + 1]]:
				st.set_color(Color(1, 1, 1))
				st.add_vertex(v)


# Far summits in a ring, so the sea of cloud has an edge to rest the eye on. Each is a few
# ridged cones run together, so no two read the same.
func _far_peaks() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 9:
		var a := k * TAU / 9.0 + rng.randf_range(-0.2, 0.2)
		var dist := rng.randf_range(1600.0, 2600.0)
		var c := Vector3(cos(a) * dist, 0, sin(a) * dist)
		var top := rng.randf_range(180.0, 520.0)
		var rad := top * rng.randf_range(1.3, 1.8)
		var cones := []
		for j in rng.randi_range(2, 4):
			var off := Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)) * rad
			cones.append([off, top * (1.0 if j == 0 else rng.randf_range(0.45, 0.8)), rad * rng.randf_range(0.55, 0.9)])
		var seg := 56
		var rows := 14
		var grid := []
		for ri in rows + 1:
			var row := []
			for si in seg + 1:
				var th := TAU * si / seg
				var dd := float(ri) / rows * rad * 1.4
				var x := cos(th) * dd
				var z := sin(th) * dd
				var h := -30.0
				for cone in cones:
					var u: float = Vector2(x, z).distance_to(cone[0]) / cone[2]
					var ridged := 1.0 - absf(noise.get_noise_2d((x + c.x) * 0.25, (z + c.z) * 0.25))
					h = maxf(h, float(cone[1]) * pow(maxf(1.0 - u, 0.0), 1.4) * (0.75 + 0.35 * ridged) - 30.0)
				row.append(Vector3(c.x + x, h, c.z + z))
			grid.append(row)
		for ri in rows:
			for si in seg:
				for v in [grid[ri][si], grid[ri + 1][si], grid[ri][si + 1], grid[ri][si + 1], grid[ri + 1][si], grid[ri + 1][si + 1]]:
					st.set_color(Color(1, 1, 1, 0))
					st.add_vertex(v)
	st.generate_normals()
	return st.commit()


# A square grid, 4 m apart, that never moves: the cloud tops are shaped on it in the shader.
func _sea() -> ArrayMesh:
	var n := int(SEA * 2.0 / 4.0)
	var verts := PackedVector3Array()
	verts.resize((n + 1) * (n + 1))
	for j in n + 1:
		for i in n + 1:
			verts[j * (n + 1) + i] = Vector3(-SEA + i * 4.0, TOP, -SEA + j * 4.0)
	var idx := PackedInt32Array()
	idx.resize(n * n * 6)
	var k := 0
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			var b := a + 1
			var c := a + n + 1
			var d := c + 1
			idx[k] = a; idx[k + 1] = b; idx[k + 2] = c
			idx[k + 3] = b; idx[k + 4] = d; idx[k + 5] = c
			k += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.custom_aabb = AABB(Vector3(-SEA, -30, -SEA), Vector3(SEA * 2.0, 60, SEA * 2.0))
	return mesh


# Out to the horizon the sea goes on in wide rings, a little lower where the fine grid lies over it.
func _far_sea() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [520.0, 600.0, 700.0, 850.0, 1050.0, 1350.0, 1800.0, 2400.0, 3200.0, 4300.0, 5800.0]
	var seg := 240
	for ri in rings.size() - 1:
		for si in seg:
			for pair in [[ri, si], [ri + 1, si], [ri, si + 1], [ri, si + 1], [ri + 1, si], [ri + 1, si + 1]]:
				var th: float = TAU * pair[1] / seg
				var d: float = rings[pair[0]]
				st.add_vertex(Vector3(cos(th) * d, TOP, sin(th) * d))
	var mesh := st.commit()
	mesh.custom_aabb = AABB(Vector3(-6000, -30, -6000), Vector3(12000, 60, 12000))
	return mesh


# Tall cloud towers: lumpy stacks of round puffs.
func _towers() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sph := SphereMesh.new()
	sph.radial_segments = 12
	sph.rings = 7
	var arr: Array = sph.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for t in TOWERS:
		var c := Vector3(t[0], TOP, t[1])
		var r: float = t[2]
		var h: float = t[3]
		var puffs := 28 + int(h / 6.0)
		for k in puffs:
			# many round puffs crowding round a rising column, smaller toward the top
			var u := pow(rng.randf(), 0.8) if k > 2 else 0.0
			var wide := r * lerpf(0.5, 0.18, u)
			var a := rng.randf() * TAU
			var pr := r * lerpf(0.72, 0.3, u) * rng.randf_range(0.65, 1.1)
			var at := c + Vector3(cos(a) * wide * rng.randf(), u * h, sin(a) * wide * rng.randf())
			var seed := rng.randf() * 100.0
			for i in idx:
				var v := verts[i] * 2.0
				var lump := 1.0 + 0.22 * noise.get_noise_3d(v.x * 110.0 + seed, v.y * 110.0, v.z * 110.0) + 0.08 * noise.get_noise_3d(v.x * 300.0, v.y * 300.0 + seed, v.z * 300.0)
				var p := at + v * pr * lump * Vector3(1.0, 0.8, 1.0)
				st.set_color(Color(u, 1, 1, 1))
				st.add_vertex(p)
	st.generate_normals()
	return st.commit()


# Inside a cloud tower, and how deep (0 to 1).
static func in_tower(p: Vector3) -> float:
	var best := 0.0
	for t in TOWERS:
		var d := Vector2(p.x - t[0], p.z - t[1]).length()
		var u: float = clampf((p.y - TOP) / t[3], 0.0, 1.0)
		var r: float = t[2] * lerpf(1.0, 0.45, u) * 0.85
		if p.y < TOP + t[3] * 1.05:
			best = maxf(best, 1.0 - smoothstep(r * 0.7, r, d))
	return best
