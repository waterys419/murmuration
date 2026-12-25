extends RefCounted
## The winter wonderland: a small Christmas village in a snowy bowl among the mountains.
## This file knows the lie of the land and where everything stands.

const Toy := preload("res://toy.gd")
const Firs := preload("res://firs.gd")

const TREE := Vector3(0, 0, 0)  # the big tree, in the middle of everything
const TREE_H := 38.0
const TREE_R := 12.5
const ROOST := Vector3(0, 8.0, 0)
const ROOST_R := 23.0
const LIMIT := 470.0
const CEILING := 220.0
const POND := Vector3(-47, 0, 45)
const POND_R := 21.0
const WORKSHOP := Vector3(0, 0, -68)
const PLAN_HALF := 128.0
const PLAN_N := 512
# cottages: x, z, and which way the front door looks (towards the tree, more or less)
const HOMES := [
	Vector3(45, 0, -37), Vector3(59, 0, 7), Vector3(40, 0, 48),
	Vector3(-4, 0, 62), Vector3(-60, 0, -2), Vector3(-43, 0, -44),
]
const STRIP_A := Vector3(-78, 0, -102)  # the sleigh comes in over here...
const PARK := Vector3(34, 0, -76)  # ...stops here by the workshop...
const STRIP_B := Vector3(112, 0, -58)  # ...and leaves the snow here
const CLEAR_R := 132.0  # the woods begin out here

var rng := RandomNumberGenerator.new()
var soft := FastNoiseLite.new()
var crest := FastNoiseLite.new()
var ground_mesh: ArrayMesh
var pond_mesh: ArrayMesh
var land_tris := PackedVector3Array()  # firm ground inside the flying limit, for landing
var surface_grid := []
var plan: ImageTexture  # r the paths, g the shade close to things
var plan_path := PackedFloat32Array()
var plan_shade := PackedFloat32Array()
var firs_near: Array[MultiMesh] = []
var firs_far: MultiMesh
var trees := []  # [foot, height] of every fir
var paths := []  # [points, half width]


static func pond_radius(th: float) -> float:
	return POND_R + sin(th * 2.0 + 0.8) * 2.4 + sin(th * 3.0 + 2.0) * 1.3 + sin(th * 5.0) * 0.5


static func pond_edge(x: float, z: float) -> float:
	var dx := x - POND.x
	var dz := z - POND.z
	return sqrt(dx * dx + dz * dz) - pond_radius(atan2(dz, dx))


static func _to_line(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	return p.distance_to(a + ab * clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0))


# The land without the village: a gentle bowl, rolling hills, then the mountains.
func height(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	var h := 1.5 + soft.get_noise_2d(x * 1.6, z * 1.6) * 0.75 * smoothstep(20.0, 60.0, r)
	if r > 70.0:
		var k := smoothstep(82.0, 250.0, r)
		h += k * (15.0 + soft.get_noise_2d(x * 0.62 + 40.0, z * 0.62) * 26.0 + soft.get_noise_2d(x * 1.7, z * 1.7 + 90.0) * 5.0)
		h += smoothstep(74.0, 120.0, r) * soft.get_noise_2d(x * 2.6 + 9.0, z * 2.6) * 1.8
		if r < 180.0:
			# the sleigh's strip stays smooth
			var d := minf(_to_line(Vector2(x, z), Vector2(STRIP_A.x, STRIP_A.z), Vector2(PARK.x, PARK.z)),
				_to_line(Vector2(x, z), Vector2(PARK.x, PARK.z), Vector2(STRIP_B.x, STRIP_B.z)))
			h = lerpf(1.6, h, smoothstep(5.0, 26.0, d))
	if r > 280.0:
		var m := smoothstep(280.0, 760.0, r)
		var ridge := crest.get_noise_2d(x, z) * 0.5 + 0.5  # sharp crests, long gullies
		var tall := 0.55 + 0.45 * soft.get_noise_2d(x * 0.16 + 300.0, z * 0.16) * 1.6
		h += m * (30.0 + pow(ridge, 1.6) * 250.0 * tall * (1.0 + smoothstep(900.0, 2200.0, r) * 1.1))
		h -= smoothstep(1900.0, 3000.0, r) * 160.0
	return lerpf(-0.7, h, smoothstep(-0.6, 3.6, pond_edge(x, z)))


func build() -> void:
	rng.seed = 2412
	soft.seed = 5
	soft.frequency = 0.012
	soft.fractal_octaves = 3
	crest.seed = 11
	crest.frequency = 0.0021
	crest.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	crest.fractal_octaves = 5
	crest.fractal_gain = 0.46
	_lay_paths()
	_ground()
	_pond()
	_woods()


# ---------------------------------------------------------------- the land

func _ground() -> void:
	var rings := PackedFloat32Array([0.0])
	var r := 1.5
	while r <= 135.0:
		rings.append(r)
		r += 1.5
	while r < 3000.0:
		rings.append(r)
		r *= 1.042
	var seg := 340
	var w := seg + 1
	var rows := rings.size()
	var pts := PackedVector3Array()
	pts.resize(rows * w)
	var dirs := PackedVector2Array()
	for si in w:
		dirs.append(Vector2(cos(TAU * si / seg), sin(TAU * si / seg)))
	for ri in rows:
		var d := rings[ri]
		for si in seg:
			var x := dirs[si].x * d
			var z := dirs[si].y * d
			pts[ri * w + si] = Vector3(x, height(x, z), z)
		pts[ri * w + seg] = pts[ri * w]
	var nrm := PackedVector3Array()
	nrm.resize(rows * w)
	for ri in rows:
		for si in w:
			var a := pts[ri * w + (si - 1 if si > 0 else seg - 1)]
			var b := pts[ri * w + (si + 1 if si < seg else 1)]
			var c := pts[maxi(ri - 1, 0) * w + si]
			var e := pts[mini(ri + 1, rows - 1) * w + si]
			var nn := (e - c).cross(a - b)
			nrm[ri * w + si] = nn.normalized() if ri > 0 and nn.length_squared() > 0.0 else Vector3.UP
	var idx := PackedInt32Array()
	var inner := 0
	while inner < rows and rings[inner] < LIMIT + 40.0:
		inner += 1
	for ri in rows - 1:
		for si in seg:
			var a := ri * w + si
			for k in [a, a + w, a + 1, a + 1, a + w, a + w + 1]:
				idx.append(k)
				if ri < inner - 1:
					land_tris.append(pts[k])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_INDEX] = idx
	ground_mesh = ArrayMesh.new()
	ground_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	for ri in inner:
		surface_grid.append(Array(pts.slice(ri * w, (ri + 1) * w)))


func _pond() -> void:
	var t := Toy.new()
	var seg := 96
	var rows := 10
	for j in rows + 1:
		var s := float(j) / rows
		for i in seg + 1:
			var th := TAU * i / seg
			var r := (pond_radius(th) + 3.0) * s
			t.extra = 0.0
			t.point(Vector3(POND.x + cos(th) * r, 0.0, POND.z + sin(th) * r), Vector3.UP)
			t.u1[t.u1.size() - 1] = Vector2(s, 0.0)
	t._weave(0, rows + 1, seg + 1)
	pond_mesh = t.mesh()


# ---------------------------------------------------------------- paths and close shade

func _lay_paths() -> void:
	plan_path.resize(PLAN_N * PLAN_N)
	plan_shade.resize(PLAN_N * PLAN_N)
	var ring := []
	for i in 25:
		var a := TAU * i / 24.0
		ring.append(Vector2(cos(a), sin(a)) * (18.0 + sin(a * 3.0) * 0.8))
	paths.append([ring, 3.4])
	var doors: Array = HOMES + [WORKSHOP]
	for k in doors.size():
		var at := Vector2(doors[k].x, doors[k].z)
		var way := at.normalized()
		var side := way.orthogonal() * (4.0 if k % 2 == 0 else -4.0)
		var line := []
		for i in 9:
			var s := i / 8.0
			line.append(way * lerpf(18.0, at.length() - 5.0, s) + side * sin(s * PI) * (0.0 if k == 6 else 1.0))
		paths.append([line, 1.9 if k < 6 else 3.0])
	# down to the pond, along to the sleigh
	paths.append([[Vector2(-13, 12), Vector2(-20, 21), Vector2(-26, 27), Vector2(-31, 31)], 1.9])
	paths.append([[Vector2(5, -56), Vector2(15, -53), Vector2(24, -58), Vector2(30, -68), Vector2(PARK.x, PARK.z)], 2.2])
	for path in paths:
		_wear(path[0], path[1])


func _wear(points: Array, half: float) -> void:
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var reach := half + 1.6
		var c0 := _cell(minf(a.x, b.x) - reach, minf(a.y, b.y) - reach)
		var c1 := _cell(maxf(a.x, b.x) + reach, maxf(a.y, b.y) + reach)
		for j in range(c0.y, c1.y + 1):
			for k in range(c0.x, c1.x + 1):
				var d := _to_line(_at(k, j), a, b)
				var v := 1.0 - smoothstep(half - 0.9, half + 0.9, d)
				var q := j * PLAN_N + k
				plan_path[q] = maxf(plan_path[q], v)


func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(int((x + PLAN_HALF) / (2.0 * PLAN_HALF) * PLAN_N), 0, PLAN_N - 1), clampi(int((z + PLAN_HALF) / (2.0 * PLAN_HALF) * PLAN_N), 0, PLAN_N - 1))


func _at(i: int, j: int) -> Vector2:
	return Vector2((i + 0.5) / PLAN_N * 2.0 * PLAN_HALF - PLAN_HALF, (j + 0.5) / PLAN_N * 2.0 * PLAN_HALF - PLAN_HALF)


# The soft shade a thing leaves on the snow right beside it. half is its half size, turned by yaw.
func shade_box(x: float, z: float, half: Vector2, yaw: float, reach: float, strength := 1.0) -> void:
	var far := half.length() + reach
	var c0 := _cell(x - far, z - far)
	var c1 := _cell(x + far, z + far)
	var cs := cos(yaw)
	var sn := sin(yaw)
	for j in range(c0.y, c1.y + 1):
		for k in range(c0.x, c1.x + 1):
			var p := _at(k, j) - Vector2(x, z)
			var q := Vector2(absf(p.x * cs - p.y * sn), absf(p.x * sn + p.y * cs)) - half
			var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length()
			if d < reach:
				var s := pow(1.0 - d / reach, 1.7) * strength
				var i := j * PLAN_N + k
				plan_shade[i] = 1.0 - (1.0 - plan_shade[i]) * (1.0 - s)


func finish_plan() -> void:
	var bytes := PackedByteArray()
	bytes.resize(PLAN_N * PLAN_N * 2)
	for i in PLAN_N * PLAN_N:
		bytes[i * 2] = int(plan_path[i] * 255.0)
		bytes[i * 2 + 1] = int(minf(plan_shade[i], 1.0) * 255.0)
	var img := Image.create_from_data(PLAN_N, PLAN_N, false, Image.FORMAT_RG8, bytes)
	img.generate_mipmaps()
	plan = ImageTexture.create_from_image(img)
	plan_path = PackedFloat32Array()
	plan_shade = PackedFloat32Array()


# ---------------------------------------------------------------- the woods

func _woods() -> void:
	var maker := Firs.new()
	maker.rng.seed = 77
	var near: Array = [[], [], []]
	var far: Array = []
	var clump := FastNoiseLite.new()
	clump.seed = 6
	clump.frequency = 0.012
	var tries := 0
	var placed := {}
	while tries < 26000 and far.size() < 1500:
		tries += 1
		var th := rng.randf() * TAU
		var d := CLEAR_R + pow(rng.randf(), 1.25) * 330.0
		var p := Vector3(cos(th) * d, 0, sin(th) * d)
		var cl := clump.get_noise_2d(p.x, p.z)
		if rng.randf() > smoothstep(-0.05, 0.42, cl):
			continue
		if _near_strip(p.x, p.z) < 24.0:
			continue
		p.y = height(p.x, p.z)
		if p.y > 95.0:
			continue
		var cell := Vector2i(int(floorf(p.x / 5.0)), int(floorf(p.z / 5.0)))
		if placed.has(cell):
			continue
		placed[cell] = true
		p.y -= 0.35
		var h := rng.randf_range(10.0, 18.0) * (1.0 + maxf(cl, 0.0) * 0.5)
		if d < 215.0 and near[0].size() + near[1].size() + near[2].size() < 300:
			near[rng.randi() % 3].append([p, h])
		else:
			far.append([p, h])
	for k in 3:
		firs_near.append(maker.scatter(near[k], maker.tree(11 + k % 2, 9, 0.29 + k * 0.025, 6, 3)))
		trees.append_array(near[k])
	firs_far = maker.scatter(far, maker.tree(7, 7, 0.31, 4, 1, 0.024))
	trees.append_array(far)


func _near_strip(x: float, z: float) -> float:
	return minf(_to_line(Vector2(x, z), Vector2(STRIP_A.x, STRIP_A.z), Vector2(PARK.x, PARK.z)),
		_to_line(Vector2(x, z), Vector2(PARK.x, PARK.z), Vector2(STRIP_B.x, STRIP_B.z) * 1.6))
