extends RefCounted
## The snowy forest: a quiet pine forest at night around a wide snowy clearing with a frozen pond,
## slow snowfall and the northern lights. The starlings roost in a grove of tall pines at its edge.

const Lake := preload("res://lake.gd")
const POND := Vector3(8, 0, -16)
const POND_R := 46.0
const CLEAR_R := 138.0  # where the open snow ends and the pines begin
const ROOST := Vector3(118, 13.0, -96)
const ROOST_R := 23.0
const LIMIT := 540.0
const CELL := 4.0
const HALF := 700.0

var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var ground_mesh: ArrayMesh
var landing_mesh: ArrayMesh  # the ground inside the flying limit, for landing
var surface_grid := []
var pine_near: Array[MultiMesh] = []
var pine_far: MultiMesh
var trees := []  # [foot, height] of every pine
var grid := PackedInt32Array()  # the nearest pine in each 4 m cell, or -1, for snow puffs
var _grid_n := 0


static func pond_radius(th: float) -> float:
	return POND_R + sin(th * 3.0 + 0.5) * 4.0 + sin(th * 7.0 + 1.9) * 1.5


static func pond_edge(x: float, z: float) -> float:
	var dx := x - POND.x
	var dz := z - POND.z
	return sqrt(dx * dx + dz * dz) - pond_radius(atan2(dz, dx))


static func clear_radius(th: float) -> float:
	return CLEAR_R + sin(th * 2.0 + 1.2) * 14.0 + sin(th * 5.0 + 0.4) * 7.0


func height(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	var h := 0.6 + noise.get_noise_2d(x * 0.7, z * 0.7) * 0.8 + noise.get_noise_2d(x * 2.5, z * 2.5) * 0.25
	h += smoothstep(200.0, 750.0, r) * 34.0 + noise.get_noise_2d(x * 0.25 + 77.0, z * 0.25) * 18.0 * smoothstep(160.0, 700.0, r)
	return lerpf(-0.9, h, smoothstep(-4.0, 6.0, pond_edge(x, z)))


func build() -> void:
	rng.seed = 1225
	noise.seed = 88
	noise.frequency = 0.008
	ground_mesh = _ground()
	_forest()


func _ground() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [0.0]
	var r := 3.0
	while r <= 180.0:
		rings.append(r)
		r += 3.0
	rings.append_array([195.0, 215.0, 240.0, 270.0, 310.0, 360.0, 420.0, 490.0, 570.0, 660.0, 760.0, 880.0])
	var seg := 300
	var g := []
	for d: float in rings:
		var row := []
		for si in seg + 1:
			var th := TAU * si / seg
			var p := Vector3(cos(th) * d, 0.0, sin(th) * d)
			p.y = height(p.x, p.z)
			row.append(p)
		g.append(row)
	surface_grid = g
	var land := PackedVector3Array()
	for ri in rings.size() - 1:
		for si in seg:
			for v in [g[ri][si], g[ri + 1][si], g[ri][si + 1], g[ri][si + 1], g[ri + 1][si], g[ri + 1][si + 1]]:
				st.set_color(Color(1, 1, 1))
				st.add_vertex(v)
				if rings[ri + 1] <= LIMIT + 60.0:
					land.append(v)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = land
	landing_mesh = ArrayMesh.new()
	landing_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	st.index()
	st.generate_normals()
	return st.commit()


func _forest() -> void:
	var maker := Lake.new()
	maker.rng.seed = 4401
	var near: Array = [[], []]
	var far: Array = []
	var clump := FastNoiseLite.new()
	clump.seed = 21
	clump.frequency = 0.02
	var tries := 0
	while tries < 70000:
		tries += 1
		var th := rng.randf() * TAU
		var edge := clear_radius(th)
		var d := pow(rng.randf(), 1.5) * 520.0 + edge
		var p := Vector3(cos(th) * d, 0, sin(th) * d)
		var cl := clump.get_noise_2d(p.x, p.z)
		if rng.randf() > smoothstep(-0.45, 0.25, cl) * (0.35 + 0.65 * smoothstep(edge, edge + 30.0, d)):
			continue
		p.y = height(p.x, p.z) - 0.3
		var h := rng.randf_range(10.0, 19.0) * (1.0 + maxf(cl, 0.0) * 0.4)
		if rng.randf() < 0.1:
			h *= rng.randf_range(1.2, 1.45)
		if d < edge + 120.0:
			if near[0].size() + near[1].size() < 2300:
				near[rng.randi() % 2].append([p, h])
		elif far.size() < 2600:
			far.append([p, h])
		if far.size() >= 2600 and near[0].size() + near[1].size() >= 2300:
			break
	# a few young pines out in the clearing, alone or in twos
	for k in 14:
		var th := rng.randf() * TAU
		var d := rng.randf_range(POND_R + 25.0, CLEAR_R - 15.0)
		var p := Vector3(cos(th) * d, 0, sin(th) * d)
		if pond_edge(p.x, p.z) < 12.0:
			continue
		p.y = height(p.x, p.z) - 0.2
		near[k % 2].append([p, rng.randf_range(4.0, 8.0)])
	# the roost grove: tall old pines close together
	for i in 22:
		var a := i * 2.399
		var rr := sqrt(i + 0.5) / sqrt(22.0) * ROOST_R * 0.85
		var p := Vector3(ROOST.x + cos(a) * rr, 0, ROOST.z + sin(a) * rr)
		p.y = height(p.x, p.z) - 0.3
		near[i % 2].append([p, rng.randf_range(17.0, 23.0)])
	pine_near.append(maker._instances(near[0], maker.pine(12, 10, 0.3)))
	pine_near.append(maker._instances(near[1], maker.pine(10, 9, 0.36)))
	pine_far = maker._instances(far, maker.pine(7, 7, 0.32))
	trees = maker.trees
	# a coarse map of which pine stands where
	_grid_n = int(HALF * 2.0 / CELL)
	grid.resize(_grid_n * _grid_n)
	grid.fill(-1)
	for i in trees.size():
		var foot: Vector3 = trees[i][0]
		var h: float = trees[i][1]
		var reach := h * 0.35
		var c0 := _cell(foot.x - reach, foot.z - reach)
		var c1 := _cell(foot.x + reach, foot.z + reach)
		for j in range(c0.y, c1.y + 1):
			for k in range(c0.x, c1.x + 1):
				var at := j * _grid_n + k
				if grid[at] < 0 or float(trees[grid[at]][1]) < h:
					grid[at] = i


func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(int((x + HALF) / CELL), 0, _grid_n - 1), clampi(int((z + HALF) / CELL), 0, _grid_n - 1))


# The pine whose snowy crown is near this point, or -1.
func tree_near(p: Vector3) -> int:
	if absf(p.x) >= HALF or absf(p.z) >= HALF:
		return -1
	var c := _cell(p.x, p.z)
	var i := grid[c.y * _grid_n + c.x]
	if i < 0:
		return -1
	var foot: Vector3 = trees[i][0]
	var top: float = foot.y + float(trees[i][1])
	if p.y > top + 5.0 or p.y < top - float(trees[i][1]) * 0.7:
		return -1
	return i
