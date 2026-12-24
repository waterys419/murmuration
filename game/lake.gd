extends RefCounted
## The mountain lake: a forested shore, a pine island, far ranges and a few small things.
## Everything is seeded and made here, so the lake and its reflection share the same meshes.

const ISLAND := Vector3(70, 0, -60)
const ISLAND_R := 30.0
const ROOST := Vector3(70, 15, -60)
const SNAG := Vector3(-186, 0, 108)
const PERCH := SNAG + Vector3(0, 31, 0)
const CABIN_TH := 4.22
# UV.x on the shore mesh says what a face is made of.
enum { GROUND, ROCK, WOOD, WINDOW, ROOF }
# Distance, ridge height range and base colour of each far range, near to far.
const RANGES := [
	[640.0, 46.0, 104.0, Color(0.05, 0.075, 0.06)],
	[960.0, 110.0, 230.0, Color(0.11, 0.13, 0.15)],
	[1380.0, 210.0, 410.0, Color(0.2, 0.21, 0.24)],
	[1820.0, 330.0, 640.0, Color(0.3, 0.31, 0.35)],
]

var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var shore_mesh: ArrayMesh
var mountain_mesh: ArrayMesh
var pine_near: Array[MultiMesh] = []
var pine_far: MultiMesh
var trees := []  # [foot, height] of every pine, kept for the self test and for flying
# what a bird you fly cannot pass through, besides the trees
var shore_grid := []
var island_grid := []
var range_grids := []
var solids := []  # [x, z, radius, top]


static func shore_radius(th: float) -> float:
	return 268.0 + sin(th * 2.0 + 0.7) * 30.0 + sin(th * 5.0 + 2.1) * 15.0 + sin(th * 11.0 + 0.3) * 7.0


# Height of the forest floor at angle th, d metres back from the water line.
func ground(th: float, d: float) -> float:
	var p := Vector2(cos(th), sin(th)) * (shore_radius(th) + d)
	var h := -1.6 + smoothstep(-8.0, 6.0, d) * 2.2
	h += smoothstep(0.0, 520.0, d) * 52.0
	h += noise.get_noise_2d(p.x * 0.9, p.y * 0.9) * 9.0 * smoothstep(10.0, 90.0, d)
	return h


func build() -> void:
	rng.seed = 5150
	noise.seed = 31
	noise.frequency = 0.006
	shore_mesh = _shore()
	mountain_mesh = _mountains()
	_forest()


# ---------------------------------------------------------------- shore, island and small things

func _shore() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 360
	var rings := [-10.0, -3.0, 0.0, 4.0, 12.0, 28.0, 55.0, 95.0, 150.0, 230.0, 330.0, 450.0, 600.0]
	var grid := []
	for d in rings:
		var row := []
		for si in seg + 1:
			var th := TAU * si / seg
			var r: float = shore_radius(th) + d
			var p := Vector3(cos(th) * r, ground(th, d), sin(th) * r)
			var stony := smoothstep(0.25, 0.6, noise.get_noise_2d(p.x * 4.0, p.z * 4.0))
			var col := Color(0.055, 0.06, 0.045).lerp(Color(0.12, 0.11, 0.1), stony * (1.0 - smoothstep(4.0, 30.0, d)))
			if d < 1.0:
				col = Color(0.1, 0.09, 0.075)
			row.append([p, col])
		grid.append(row)
	shore_grid = grid
	for ri in rings.size() - 1:
		for si in seg:
			var q := [grid[ri][si], grid[ri + 1][si], grid[ri][si + 1], grid[ri][si + 1], grid[ri + 1][si], grid[ri + 1][si + 1]]
			for v in q:
				st.set_uv(Vector2(GROUND, 0))
				st.set_color(v[1])
				st.add_vertex(v[0])
	# the island: a low hump of moss and stone
	var irings := [[ISLAND_R + 1.5, -1.8], [ISLAND_R, 0.7], [ISLAND_R * 0.86, 2.5], [ISLAND_R * 0.5, 3.8], [0.0, 4.5]]
	var iseg := 48
	for k in range(irings.size() - 1, -1, -1):
		var ring := []
		for si in iseg + 1:
			var th: float = TAU * si / iseg
			var wob := 1.0 + 0.13 * sin(th * 3.0 + 1.0) + 0.07 * sin(th * 7.0 + 2.0) + 0.04 * sin(th * 13.0)
			var rr: float = irings[k][0] * wob
			ring.append(ISLAND + Vector3(cos(th) * rr, irings[k][1], sin(th) * rr))
		island_grid.append(ring)
	for k in irings.size() - 1:
		for si in iseg:
			var pts := []
			for pair in [[k, si], [k + 1, si], [k, si + 1], [k, si + 1], [k + 1, si], [k + 1, si + 1]]:
				var th: float = TAU * pair[1] / iseg
				var wob := 1.0 + 0.13 * sin(th * 3.0 + 1.0) + 0.07 * sin(th * 7.0 + 2.0) + 0.04 * sin(th * 13.0)
				var rr: float = irings[pair[0]][0] * wob
				pts.append(ISLAND + Vector3(cos(th) * rr, irings[pair[0]][1], sin(th) * rr))
			for p in pts:
				st.set_uv(Vector2(GROUND, 0))
				st.set_color(Color(0.055, 0.06, 0.045) if p.y > 1.0 else Color(0.06, 0.055, 0.05))
				st.add_vertex(p)
	# rocks: a few on the island, a few at the water's edge, and the snag's little islet
	for k in 6:
		var a := rng.randf() * TAU
		_rock(st, ISLAND + Vector3(cos(a), 0, sin(a)) * ISLAND_R * rng.randf_range(0.85, 1.1), rng.randf_range(1.6, 3.4))
	_rock(st, SNAG, 6.5)
	_rock(st, SNAG + Vector3(5.5, 0, 3.0), 2.6)
	for th: float in [0.6, 1.35, 2.2, 2.25, 3.0, 4.6, 5.3, 5.35, 6.0]:
		var r := shore_radius(th) - rng.randf_range(1.0, 4.0)
		_rock(st, Vector3(cos(th) * r, 0, sin(th) * r), rng.randf_range(1.8, 4.2))
	# a fallen log on the island's shore, half in the water
	var a0 := Vector3(ISLAND.x - 24, 0.9, ISLAND.z + 20)
	_log(st, a0, a0 + Vector3(-13, -1.3, 7), 0.45)
	_log(st, Vector3(cos(1.36), 0, sin(1.36)) * (shore_radius(1.36) + 2.0) + Vector3(0, 1.3, 0),
		Vector3(cos(1.31), 0, sin(1.31)) * (shore_radius(1.31) - 9.0) + Vector3(0, -0.4, 0), 0.5)
	# the snag: a dead pine where the falcon waits
	_snag(st, SNAG + Vector3(0, 3.0, 0), 28.0)
	_cabin(st)
	st.generate_normals()
	return st.commit()


func _rock(st: SurfaceTool, at: Vector3, size: float) -> void:
	var sph := SphereMesh.new()
	sph.radial_segments = 9
	sph.rings = 5
	var arr: Array = sph.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var squash := Vector3(rng.randf_range(0.9, 1.4), rng.randf_range(0.55, 0.8), rng.randf_range(0.9, 1.3)) * size
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	var seed := rng.randf() * 100.0
	solids.append([at.x, at.z, size * 0.86, at.y + size * 0.6])
	var shade := Color(0.16, 0.15, 0.14) * rng.randf_range(0.75, 1.15)
	for i in idx:
		var v := verts[i]
		var bump := 1.0 + 0.22 * noise.get_noise_3d(v.x * 90.0 + seed, v.y * 90.0, v.z * 90.0)
		st.set_uv(Vector2(ROCK, 0))
		st.set_color(shade)
		st.add_vertex(at + turn * (v * squash * bump) + Vector3(0, size * 0.1, 0))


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


func _log(st: SurfaceTool, a: Vector3, b: Vector3, r: float) -> void:
	var bark := Color(0.12, 0.085, 0.06)
	_tube(st, a, b, r, r * 0.8, bark, WOOD, 7)
	# two broken branch stubs
	for k in 2:
		var p := a.lerp(b, 0.3 + k * 0.35)
		_tube(st, p, p + Vector3(rng.randf_range(-1, 1), 1.4, rng.randf_range(-1, 1)), r * 0.35, 0.05, bark, WOOD, 4)


func _snag(st: SurfaceTool, base: Vector3, h: float) -> void:
	var grey := Color(0.2, 0.18, 0.16)
	var top := base + Vector3(0.6, h, -0.4)
	_tube(st, base, top, 0.7, 0.12, grey, WOOD, 7)
	for k in 7:
		var y := rng.randf_range(0.35, 0.92)
		var p := base.lerp(top, y)
		var a := rng.randf() * TAU
		var reach := (1.0 - y) * 5.0 + 1.0
		_tube(st, p, p + Vector3(cos(a) * reach, -0.6 + rng.randf() * 0.4, sin(a) * reach), 0.12, 0.03, grey, WOOD, 4)


func _cabin(st: SurfaceTool) -> void:
	var th := CABIN_TH
	var r := shore_radius(th) + 16.0
	var c := Vector3(cos(th) * r, ground(th, 16.0) - 0.3, sin(th) * r)
	var face := Basis(Vector3.UP, atan2(-c.x, -c.z))  # local +z looks back over the water
	var w := 4.0
	var d := 3.2
	var h := 3.0
	var logs := Color(0.16, 0.1, 0.065)
	solids.append([c.x, c.z, Vector2(w + 0.5, d + 0.5).length(), c.y + h + 2.2])
	var corners := [Vector3(-w, 0, -d), Vector3(w, 0, -d), Vector3(w, 0, d), Vector3(-w, 0, d)]
	for i in 4:
		var p0: Vector3 = corners[i]
		var p1: Vector3 = corners[(i + 1) % 4]
		_quad(st, c + face * p0, c + face * (p0 + Vector3.UP * h), c + face * (p1 + Vector3.UP * h), c + face * p1, logs, WOOD)
	# gables and roof
	var ridge := Vector3.UP * (h + 2.2)
	var roof := Color(0.09, 0.08, 0.08)
	for s: float in [-1.0, 1.0]:
		_tri(st, c + face * Vector3(-w, h, d * s), c + face * (Vector3(-w, 0, 0) + ridge), c + face * Vector3(-w, h, -d * s), logs, WOOD)
		_tri(st, c + face * Vector3(w, h, d * s), c + face * (Vector3(w, 0, 0) + ridge), c + face * Vector3(w, h, -d * s), logs, WOOD)
		_quad(st, c + face * Vector3(-w - 0.5, h - 0.3, (d + 0.5) * s), c + face * (Vector3(-w - 0.5, 0, 0) + ridge),
			c + face * (Vector3(w + 0.5, 0, 0) + ridge), c + face * Vector3(w + 0.5, h - 0.3, (d + 0.5) * s), roof, ROOF)
	# one warm window toward the lake, a chimney, and a short jetty
	for wx: float in [-2.6, 0.9]:
		var win := Vector3(wx, 1.0, d + 0.04)
		_quad(st, c + face * win, c + face * (win + Vector3(0, 1.1, 0)), c + face * (win + Vector3(1.5, 1.1, 0)), c + face * (win + Vector3(1.5, 0, 0)), Color(0.02, 0.02, 0.02), WINDOW)
	_tube(st, c + face * Vector3(w * 0.55, h, -0.8), c + face * Vector3(w * 0.55, h + 3.4, -0.8), 0.4, 0.38, Color(0.2, 0.19, 0.18), ROCK, 4)
	var jetty := Color(0.13, 0.1, 0.075)
	var j0 := c + face * Vector3(0.0, 0.0, d + 1.0)
	var jdir := face * Vector3.BACK
	var jside := face * Vector3.RIGHT
	var start := j0 + Vector3(0, 0.6 - j0.y, 0)
	_quad(st, start - jside * 0.9, start + jdir * 22.0 - jside * 0.9, start + jdir * 22.0 + jside * 0.9, start + jside * 0.9, jetty, WOOD)
	for k in 4:
		var post := start + jdir * (4.0 + k * 6.0)
		_tube(st, post - jside * 0.9 + Vector3.DOWN * 2.0, post - jside * 0.9, 0.12, 0.12, jetty, WOOD, 4)
		_tube(st, post + jside * 0.9 + Vector3.DOWN * 2.0, post + jside * 0.9, 0.12, 0.12, jetty, WOOD, 4)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, kind: int) -> void:
	_tri(st, a, b, c, col, kind)
	_tri(st, a, c, d, col, kind)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, kind: int) -> void:
	for v in [a, b, c]:
		st.set_uv(Vector2(kind, 0))
		st.set_color(col)
		st.add_vertex(v)


# ---------------------------------------------------------------- far ranges

# Ridge height of one range at angle th: ridged noise on a circle, so it wraps without a seam.
func _ridge(layer: int, th: float, lo: float, hi: float) -> float:
	# Sampled on one circle size for every range, so near and far ranges get the same number of features.
	var p := Vector2(cos(th), sin(th)) * 1800.0
	# broad massifs, then shoulders, then peaks that only grow tall where the massif is high
	var big := noise.get_noise_2d(p.x * 0.05 + layer * 400.0, p.y * 0.05) * 0.5 + 0.5
	var mid := noise.get_noise_2d(p.x * 0.19 + layer * 700.0, p.y * 0.19) * 0.5 + 0.5
	var sharp := 1.0 - absf(noise.get_noise_2d(p.x * (0.2 + layer * 0.06) + layer * 900.0, p.y * (0.2 + layer * 0.06)))
	var fine := noise.get_noise_2d(p.x * 0.9 + layer * 1300.0, p.y * 0.9) * 0.5 + 0.5
	var peaks: float = [0.05, 0.25, 0.45, 0.6][layer]
	var hills: float = [0.5, 0.3, 0.22, 0.22][layer]
	var k: float = big * 0.62 + mid * hills + sharp * sharp * sharp * peaks * (0.4 + big) + fine * 0.04
	# soft at both ends, so no valley floor or summit is cut flat
	var x := log(1.0 + exp((k * 1.7 - 0.5) * 5.0)) / 5.0
	return lerpf(lo, hi, x / sqrt(1.0 + x * x * 1.4) * 1.18)


func _mountains() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in RANGES.size():
		var r0: float = RANGES[layer][0]
		var lo: float = RANGES[layer][1]
		var hi: float = RANGES[layer][2]
		var col: Color = RANGES[layer][3]
		var seg := int(r0 * TAU / 9.0)
		var depth := r0 * 0.24
		var cross := [-1.0, -0.72, -0.5, -0.33, -0.2, -0.09, 0.0, 0.18, 0.45, 1.0]
		var grid := []
		range_grids.append(grid)
		for c in cross:
			var row := []
			for si in seg + 1:
				var th := TAU * si / seg
				var crest := _ridge(layer, th, lo, hi)
				# a slightly winding crest, so the ranges never read as rings
				var rr: float = r0 + sin(th * 3.0 + layer) * r0 * 0.05 + c * depth * (0.4 if c > 0.0 else 1.0)
				var p := Vector2(cos(th), sin(th)) * rr
				var profile: float = 1.0 - pow(absf(c), 1.6) if c < 0.0 else 1.0 - c * c
				var gully := noise.get_noise_2d(p.x * 0.7 + layer * 77.0, p.y * 0.7) * 0.16 * (1.0 - absf(c))
				var y := crest * clampf(profile + gully * (1.0 if c != 0.0 else 0.0), 0.0, 1.0)
				if c == cross[0]:
					y = 0.0
				row.append(Vector3(p.x, y, p.y))
			grid.append(row)
		var crests := PackedFloat32Array()
		for si in seg + 1:
			crests.append(_ridge(layer, TAU * si / seg, lo, hi))
		for ci in cross.size() - 1:
			for si in seg:
				for pair in [[ci, si], [ci + 1, si], [ci, si + 1], [ci, si + 1], [ci + 1, si], [ci + 1, si + 1]]:
					st.set_uv(Vector2(layer, crests[pair[1] % seg]))
					st.set_color(col)
					st.add_vertex(grid[pair[0]][pair[1] % seg])
		if layer == 0:
			_treeline(st, grid[6], col)
	# shared corners give soft, rounded shading instead of thin bright facets
	st.index()
	st.generate_normals()
	return st.commit()


# Small uneven spikes along the nearest crest read as pines against the sky.
func _treeline(st: SurfaceTool, crest: Array, col: Color) -> void:
	var n := crest.size() - 1
	var u := 0.0
	while u < n:
		var i := int(u)
		var f := u - i
		var p: Vector3 = (crest[i] as Vector3).lerp(crest[mini(i + 1, n)], f)
		var tangent: Vector3 = ((crest[mini(i + 1, n)] as Vector3) - (crest[i] as Vector3)).normalized()
		var h := rng.randf_range(6.0, 16.0)
		var w := h * rng.randf_range(0.3, 0.4)
		solids.append([p.x, p.z, w, p.y + h, h])
		for v in [p - tangent * w - Vector3.UP * 3.0, p + Vector3.UP * h, p + tangent * w - Vector3.UP * 3.0]:
			st.set_uv(Vector2(0, p.y + h))
			st.set_color(col)
			st.add_vertex(v)
		u += rng.randf_range(0.15, 0.45) if rng.randf() > 0.03 else rng.randf_range(1.0, 2.5)


# ---------------------------------------------------------------- pines

# One pine, one unit tall: drooping skirts of uneven spikes on a thin trunk.
# COLOR: r = how open to the sky, g = height up the tree, b = branch tip.
func pine(tiers: int, spikes: int, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := Color(0.3, 0.0, 0.0)  # r = 0.3 marks bark for the shader
	var lean := Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03))
	for i in 5:
		var a0 := TAU * i / 5.0
		var a1 := TAU * (i + 1) / 5.0
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		for v in [[d0 * 0.018, 0.0], [d0 * 0.006 + Vector3.UP * 0.9 + lean, 0.9], [d1 * 0.006 + Vector3.UP * 0.9 + lean, 0.9],
				[d0 * 0.018, 0.0], [d1 * 0.006 + Vector3.UP * 0.9 + lean, 0.9], [d1 * 0.018, 0.0]]:
			st.set_color(Color(bark.r, v[1], 0.0))
			st.set_normal((v[0] * Vector3(1, 0, 1)).normalized())
			st.add_vertex(v[0])
	var turn := rng.randf() * TAU
	for k in tiers:
		var t := float(k) / tiers
		var attach := lerpf(0.2, 0.97, pow(t, 0.85)) + rng.randf_range(-0.015, 0.015)
		var rad := width * pow(1.0 - t, 0.95) * rng.randf_range(0.82, 1.12) + 0.025
		# enough droop that each skirt hides the trunk down to the next one
		var droop := maxf(rad * rng.randf_range(0.7, 1.0), 0.95 / tiers)
		var core := Vector3.UP * attach + lean * attach
		turn += 2.4
		var ring := []
		for j in spikes:
			var a := turn + TAU * (j + rng.randf_range(-0.2, 0.2)) / spikes
			var len := rad * (rng.randf_range(0.65, 1.15) if rng.randf() > 0.1 else 0.35)
			var dir := Vector3(cos(a), 0, sin(a))
			ring.append([core + dir * len - Vector3.UP * droop * len / rad, dir, 1.0])
			var b := a + PI / spikes
			var nd := Vector3(cos(b), 0, sin(b))
			ring.append([core + nd * len * 0.72 - Vector3.UP * droop * 0.7, nd, 0.0])
		for j in ring.size():
			var p: Array = ring[j]
			var q: Array = ring[(j + 1) % ring.size()]
			for v in [[core, Vector3.UP, 0.0, 0.35], [p[0], p[1], p[2], 0.75 + p[2] * 0.25], [q[0], q[1], q[2], 0.75 + q[2] * 0.25]]:
				var n: Vector3 = (v[1] as Vector3) * 0.75 + Vector3.UP * 0.8
				st.set_normal(n.normalized())
				st.set_color(Color(v[3], (v[0] as Vector3).y, v[2]))
				st.add_vertex(v[0])
	# the leader at the very top
	var top := Vector3.UP * 1.0 + lean
	var base := Vector3.UP * 0.9 + lean
	for i in 3:
		var a0 := TAU * i / 3.0
		var a1 := TAU * (i + 1) / 3.0
		var d0 := Vector3(cos(a0), 0, sin(a0)) * 0.03
		var d1 := Vector3(cos(a1), 0, sin(a1)) * 0.03
		for v in [base + d0, top, base + d1]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(0.9, v.y, 1.0))
			st.add_vertex(v)
	return st.commit()


func _forest() -> void:
	var near: Array = [[], []]
	var far: Array = []
	var clump := FastNoiseLite.new()
	clump.seed = 77
	clump.frequency = 0.02
	var tries := 0
	while tries < 60000:
		tries += 1
		var th := rng.randf() * TAU
		var d := pow(rng.randf(), 1.8) * 330.0 + 1.5
		var r := shore_radius(th) + d
		var p := Vector3(cos(th) * r, 0, sin(th) * r)
		var cl := clump.get_noise_2d(p.x, p.z)
		# groups and clearings: dense where the noise is high, gaps where it is low
		if cl < -0.25 or rng.randf() > smoothstep(-0.25, 0.35, cl):
			continue
		if absf(angle_difference(th, CABIN_TH)) < 0.05 and d < 40.0:
			continue
		p.y = maxf(ground(th, d) - 0.4, 0.0)
		var h := rng.randf_range(9.0, 18.0) * (1.0 + maxf(cl, 0.0) * 0.6)
		if rng.randf() < 0.12:
			h *= rng.randf_range(1.25, 1.5)
		if d < 90.0:
			if near[0].size() + near[1].size() < 2500:
				near[rng.randi() % 2].append([p, h])
		elif far.size() < 2600:
			far.append([p, h])
		if far.size() >= 2600 and near[0].size() + near[1].size() >= 2500:
			break
	# the island grove where the starlings sleep
	for i in 26:
		var a := i * 2.399
		var rr := sqrt(i + 0.5) / sqrt(26.0) * ISLAND_R * 0.85
		var p := ISLAND + Vector3(cos(a) * rr, 4.0 - rr / ISLAND_R * 3.4, sin(a) * rr)
		near[i % 2].append([p, rng.randf_range(14.0, 22.0) * (1.08 - rr / ISLAND_R * 0.3)])
	pine_near.append(_instances(near[0], pine(12, 10, 0.3)))
	pine_near.append(_instances(near[1], pine(10, 9, 0.36)))
	pine_far = _instances(far, pine(7, 7, 0.32))


func _instances(list: Array, mesh: ArrayMesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		var h: float = list[i][1]
		var squat := rng.randf_range(0.85, 1.2)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h * squat, h, h * squat))
		mm.set_instance_transform(i, Transform3D(b, list[i][0]))
		trees.append([list[i][0], h])
		mm.set_instance_custom_data(i, Color(rng.randf_range(0.7, 1.2), rng.randf() * TAU, rng.randf(), 0.0))
	return mm
