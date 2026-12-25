extends RefCounted
## The winter wonderland: a small Christmas village in a snowy bowl among the mountains.
## This file knows the lie of the land and where everything stands.

const Toy := preload("res://toy.gd")
const Firs := preload("res://firs.gd")
const Village := preload("res://village.gd")

const TREE := Vector3(0, 0, 0)  # the big tree, in the middle of everything
const TREE_H := 38.0
const TREE_R := 12.5
const ROOST := Vector3(0, 8.0, 0)
const ROOST_R := 23.0
const LIMIT := 470.0
const CEILING := 220.0
const POND := Vector3(-45, 0, 42)
const POND_R := 21.0
const WORKSHOP := Vector3(0, 0, -62)
const PLAN_HALF := 128.0
const PLAN_N := 512
# cottages: x, z, and which way the front door looks (towards the tree, more or less)
const HOMES := [
	Vector3(39, 0, -31), Vector3(52, 0, 7), Vector3(35, 0, 42),
	Vector3(-3, 0, 55), Vector3(-53, 0, -5), Vector3(-38, 0, -38),
]
const STRIP_A := Vector3(-78, 0, -102)  # the sleigh comes in over here...
const PARK := Vector3(34, 0, -72)  # ...stops here by the workshop...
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
var firs_own: Array[MultiMesh] = []  # the fuller ones among the houses
var trees := []  # [foot, height] of every fir
var paths := []  # [points, half width]
var village: RefCounted
var village_mesh: ArrayMesh
var tree_mesh: ArrayMesh
var tree_plain: ArrayMesh  # the same tree, for further off and for its shadow
var own_plain: Array[ArrayMesh] = []
var shade_fir: ArrayMesh  # the simple fir that throws the shadows of the woods
var bauble_mesh: ArrayMesh  # everything that hangs on the big tree, and its star
var star_at := Vector3.ZERO
var tree_points := PackedVector3Array()  # where the starlings settle on the big tree
const LAMPS := [
	Vector2(24, 7), Vector2(-24, 6), Vector2(12, 22), Vector2(-9, 23), Vector2(23, -13), Vector2(-23, -13),
	Vector2(6.5, -33), Vector2(-6.5, -33), Vector2(-27, 24), Vector2(19, -52),
]
const HALF_MAN := Vector2(-31, 11)  # the snowman the elves are still building
const FIRE := Vector2(20, 33)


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
	_village()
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
	paths.append([[Vector2(5, -50), Vector2(15, -48), Vector2(24, -53), Vector2(30, -63), Vector2(PARK.x, PARK.z)], 2.2])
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


# ---------------------------------------------------------------- the village

func _village() -> void:
	village = Village.new()
	village.build(height, HOMES, WORKSHOP)
	for l: Vector2 in LAMPS:
		village.lamp(l.x, l.y, atan2(-l.x, -l.y))
	# candy canes along the way to the workshop and by the pond
	for k in 4:
		for side in [-1.0, 1.0]:
			village.cane(side * 5.0, -24.0 - k * 7.0 if k > 0 else -26.0, PI if side > 0.0 else 0.0)
	for q in [Vector3(-34, 27, 0.6), Vector3(-29, 33.5, 2.4), Vector3(16, -51.5, 0.3), Vector3(26.5, -56, 2.8)]:
		village.cane(q.x, q.y, q.z, 3.0)
	village.snowman(14.5, -23.5, -0.5, 1.15, Color(0.16, 0.17, 0.22), Color(0.2, 0.45, 0.62))
	village.snowman(-24.5, -21.5, 0.75, 1.0, Color(0.45, 0.16, 0.2), Color(0.85, 0.6, 0.22))
	village.snowman(-25, 52, 1.9, 1.05, Color(0.2, 0.32, 0.28), Color(0.78, 0.2, 0.2))
	village.snowman(HALF_MAN.x, HALF_MAN.y, 1.2, 1.0, Color.BLACK, Color.RED, false)
	village.campfire(FIRE.x, FIRE.y)
	village.fence([Vector2(-68, 28), Vector2(-60, 22), Vector2(-50, 19.5)])
	village.fence([Vector2(48, 25), Vector2(55, 23), Vector2(62, 24)])
	_presents()
	_big_tree()
	_strings()
	village_mesh = village.t.mesh()
	for q in village.shades:
		shade_box(q[0], q[1], q[2], q[3], q[4], q[5])


# The big tree: long layered boughs, baubles at their tips, a spiral of lights and a star.
func _big_tree() -> void:
	var maker := Firs.new()
	maker.rng.seed = 24
	var pair := maker.lush_pair(TREE_H, TREE_R, 1.25, 1.9, 0.4)
	tree_mesh = pair[0]
	tree_plain = pair[1]
	var foot := Vector3(TREE.x, height(TREE.x, TREE.z) - 0.6, TREE.z)
	var t := Toy.new()
	var colours := [Color(0.76, 0.1, 0.12), Color(0.95, 0.72, 0.3), Color(0.86, 0.87, 0.92), Color(0.2, 0.42, 0.66), Color(0.7, 0.16, 0.3)]
	for k in maker.tips.size():
		var tip: Vector3 = foot + maker.tips[k][0]
		var dir: Vector3 = maker.tips[k][1]
		tree_points.append(tip - dir * 0.7 + Vector3.UP * 0.35)
		if k % 5 != 0 or tip.y < foot.y + 2.5:
			continue
		var r := rng.randf_range(0.34, 0.56) * lerpf(1.0, 0.62, (tip.y - foot.y) / TREE_H)
		var at := tip - Vector3.UP * (r + 0.2) - dir * 0.25
		t.paint(colours[(k / 5) % colours.size()], Toy.GLOSS)
		if k % 35 == 0:
			_bell(t, at, r * 1.25)
		else:
			t.ball(at, Vector3.ONE * r, 18, 12)
		t.paint(Color(0.96, 0.74, 0.32), Toy.GLOSS)
		t.lathe_at(at + Vector3.UP * r * 0.94, [Vector2(r * 0.26, 0.0), Vector2(r * 0.26, r * 0.2), Vector2(0.0, r * 0.22)], 8)
	# lights wind round and round, sitting just out on the boughs
	var turns := 9.5
	var a := 0.0
	var count := 0
	while a < TAU * turns:
		var q := a / (TAU * turns)
		var y := lerpf(0.075, 0.93, q)
		var r := TREE_R * (pow(maxf(1.0 - (y - 0.004), 0.0), 0.86) * 0.96 + 0.015)
		var wave := 0.35 * sin(a * 7.0)
		village.bulbs.append([foot + Vector3(cos(a) * r, y * TREE_H + wave, sin(a) * r), count % 5, 1.0, 1.35])
		count += 1
		a += 1.0 / maxf(r, 1.6)
	# the star
	star_at = foot + Vector3.UP * (TREE_H + 1.1)
	t.paint(Color(1.0, 0.78, 0.34), Toy.BULB, 0.25)
	_star(t, star_at, 1.9, 0.55)
	t.paint(Color(0.96, 0.74, 0.32), Toy.GLOSS)
	t.lathe_at(star_at - Vector3.UP * 2.1, [Vector2(0.3, 0.0), Vector2(0.16, 0.5), Vector2(0.22, 0.75), Vector2(0.1, 0.95)], 12)
	bauble_mesh = t.mesh()
	village.halos.append([star_at, 11.0, Color(1.0, 0.74, 0.36, 0.8)])
	village.lanterns.append([star_at + Vector3(0, -1.0, 0), Color(1.0, 0.75, 0.42), 20.0, 1.6])
	for k in 4:
		var b := TAU * k / 4.0 + 0.5
		village.lanterns.append([foot + Vector3(cos(b) * 13.5, 6.0, sin(b) * 13.5), [Color(1.0, 0.45, 0.3), Color(1.0, 0.7, 0.35), Color(0.6, 0.75, 1.0), Color(1.0, 0.5, 0.6)][k], 17.0, 1.1])
	for k in range(4, maker.tips.size(), 9):
		var tip: Vector3 = foot + maker.tips[k][0] - maker.tips[k][1] * 0.25 + Vector3.UP * 0.12 * float(maker.tips[k][2])
		if tip.y > foot.y + 5.0:
			village.perches.append(tip)
	village.perches.append(star_at + Vector3.UP * 1.9)
	village.shades.append([TREE.x, TREE.z, Vector2.ONE * TREE_R * 0.55, 0.0, 8.0, 0.95])


func _bell(t: RefCounted, at: Vector3, r: float) -> void:
	t.lathe_at(at, [Vector2(0.0, -r * 0.9), Vector2(r * 0.18, -r * 0.82), Vector2(r * 0.16, -r * 0.62), Vector2(r * 0.9, -r * 0.62), Vector2(r * 0.94, -r * 0.5), Vector2(r * 0.7, -r * 0.1), Vector2(r * 0.6, r * 0.4), Vector2(r * 0.36, r * 0.8), Vector2(0.0, r * 0.9)], 18)


# A plump five-pointed star with folded faces, seen from every side: two stars, one across the other.
func _star(t: RefCounted, at: Vector3, r: float, fat: float) -> void:
	village.star(Transform3D(Basis(Vector3.UP, 0.4), at), r, fat, t)


# How far the big tree's boughs reach at height y above the snow.
static func tree_reach(y: float) -> float:
	return TREE_R * pow(clampf(1.0 - y / TREE_H, 0.0, 1.0), 0.86)


# What you cannot fly through in the village.
func solid_village(g: RefCounted) -> void:
	for s in village.solids:
		var h: RefCounted = s[4]
		var back := Transform3D(Basis(Vector3.UP, s[1]), s[0]).affine_inverse()
		g.add_shape(s[0].x, s[0].z, 16.0, func(x: float, z: float) -> float:
			var q: Vector3 = back * Vector3(x, 0, z)
			var across := absf(q.z if h.turned else q.x)
			var along := absf(q.x if h.turned else q.z)
			if across > h.half_span() + 0.5 or along > h.half_run() + 0.5:
				return -INF
			return s[0].y + h.roof(maxf(across - 0.8, 0.0), minf(along, h.half_run())) + 0.95)
	for r in village.rounds:
		g.add_round(r[0], r[1], r[2] * 0.1, r[3])
	var foot := height(TREE.x, TREE.z)
	for k in 18:
		var y := (k + 1) * TREE_H / 18.0
		g.add_round(TREE.x, TREE.z, maxf(tree_reach(y - TREE_H / 18.0) - 2.2, 0.1), foot + y)
	g.add_round(TREE.x, TREE.z, 0.1, star_at.y + 1.9)
	g.perches = village.perches


func _strings() -> void:
	# hooks: three a house (front of the ridge, both eaves), in the order they were built
	var h: Array = village.hooks
	var ridge := []
	for k in 6:
		ridge.append(h[k * 3])
	var shop: Vector3 = h[18]
	village.string(ridge[0], ridge[1], 3.2)
	village.string(ridge[1], ridge[2], 3.2)
	village.string(ridge[2], ridge[3], 3.4)
	village.string(ridge[4], ridge[5], 3.2)
	village.string(ridge[5], shop, 3.6)
	village.string(shop, ridge[0], 3.6)
	# round the square, from lamp to lamp
	for pair in [[0, 2], [2, 3], [3, 1], [1, 5], [4, 0], [5, 7], [7, 6], [6, 4], [3, 8]]:
		var a: Vector2 = LAMPS[pair[0]]
		var b: Vector2 = LAMPS[pair[1]]
		village.string(Vector3(a.x, height(a.x, a.y) + 5.75, a.y), Vector3(b.x, height(b.x, b.y) + 5.75, b.y), 1.3, 1.15)
	village.eaves()


# A heap of presents under the tree.
func _presents() -> void:
	var papers := [Color(0.78, 0.16, 0.18), Color(0.18, 0.4, 0.32), Color(0.93, 0.88, 0.78), Color(0.24, 0.42, 0.64), Color(0.62, 0.36, 0.56), Color(0.92, 0.66, 0.28)]
	for k in 26:
		var a := TAU * k / 26.0 + rng.randf_range(-0.1, 0.1)
		var r := TREE_R * rng.randf_range(0.78, 1.0)
		var size := Vector3(rng.randf_range(0.9, 1.9), rng.randf_range(0.7, 1.7), rng.randf_range(0.9, 1.8))
		var x := cos(a) * r
		var z := sin(a) * r
		var p := k % papers.size()
		village.gift(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(x, height(x, z) - 0.05, z)), size, papers[p], papers[(p + 2 + k % 2) % papers.size()] if k % 3 else Color(0.96, 0.78, 0.36))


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
	# a few firs of the village's own, behind and between the houses
	var own: Array = [[], []]
	for q in [Vector3(50, 13, -43), Vector3(56, 9, -36), Vector3(27, 11, -46), Vector3(66, 14, 14), Vector3(65, 9, 21), Vector3(48, 12, 54), Vector3(20, 10, 56),
			Vector3(12, 14, 68), Vector3(-15, 9, 66), Vector3(-67, 14, -12), Vector3(-65, 9, 6), Vector3(-50, 13, -50), Vector3(-26, 11, -50), Vector3(-20, 15, -74),
			Vector3(-32, 8, -55), Vector3(-72, 12, 50), Vector3(-66, 16, 62), Vector3(-74, 9, 40)]:
		own[int(q.y) % 2].append([Vector3(q.x, height(q.x, q.z) - 0.2, q.z), q.y])
		shade_box(q.x, q.z, Vector2.ONE * q.y * 0.12, 0.0, q.y * 0.25, 0.7)
	for k in 2:
		var pair := maker.lush_pair(12.0, 3.9 + k * 0.5, 1.0, 1.35, 0.55)
		firs_own.append(maker.scatter(own[k], pair[0], 1.0 / 12.0))
		own_plain.append(pair[1])
		trees.append_array(own[k])
	for k in 3:
		firs_near.append(maker.scatter(near[k], maker.tree(11 + k % 2, 9, 0.29 + k * 0.025, 6, 3)))
		trees.append_array(near[k])
	firs_far = maker.scatter(far, maker.tree(7, 7, 0.31, 4, 1, 0.024))
	shade_fir = maker.tree(9, 7, 0.32, 4, 1, 0.024)
	trees.append_array(far)


func _near_strip(x: float, z: float) -> float:
	return minf(_to_line(Vector2(x, z), Vector2(STRIP_A.x, STRIP_A.z), Vector2(PARK.x, PARK.z)),
		_to_line(Vector2(x, z), Vector2(PARK.x, PARK.z), Vector2(STRIP_B.x, STRIP_B.z) * 1.6))
