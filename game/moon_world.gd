extends RefCounted
## The shapes of the ringed moon: the round moon with its craters and one ridge, the three rings
## of ice, rock and dust, the crystals, the glowing clouds, the lights and the three old wrecks.
## Everything is made here, once, from the same seed. Nothing in this file moves.

const Toy := preload("res://toy.gd")
const Ground := preload("res://ground.gd")

const MOON_Y := -142.0  # the middle of the moon; its top is at 18
const MOON_R := 160.0
const CAP_R := 155.0  # how far out the sculpted top reaches before the plain underside takes over
const RING_Y := 46.0
const LIMIT := 232.0
const CEILING := 145.0
const HALF := 280.0
const EARTH := Vector3(0, 195, -1350)
const EARTH_R := 260.0
const SUN_DIR := Vector3(0.840, 0.309, -0.446)
const ROOST := Vector3(0, 20.0, 0)

# The heights are drawn into a grid of one metre squares. The mesh, the light and the ground all read it.
const GN := 320
const GH := 160.0

# x, z, radius, depth, rim
const CRATERS := [
	[0.0, 0.0, 32.0, 4.2, 3.6],
	[62.0, -14.0, 20.0, 3.6, 2.4],
	[38.0, 58.0, 24.0, 4.0, 2.6],
	[-14.0, 76.0, 14.0, 2.6, 1.7],
	[-60.0, 36.0, 26.0, 5.5, 2.8],
	[-34.0, -66.0, 16.0, 3.0, 1.9],
	[20.0, -76.0, 22.0, 4.4, 2.4],
	[96.0, 38.0, 18.0, 3.2, 2.0],
	[-104.0, -2.0, 18.0, 3.0, 2.0],
]
const W1 := Vector3(-72.0, 11.5, -48.0)
const W2 := Vector3(156.0, 48.0, -132.0)
const W3 := Vector3(18.0, 44.0, 205.0)
const ARCH := Vector3(168.0, 46.0, 24.0)
const PINK := Color("ff7ed4")
const TEAL := Color("3df2d6")
const GOLD := Color("ffd36e")
const NEBULA := [Color("ff6bb5"), Color("2ee6c8"), Color("ffbe55")]

var rng := RandomNumberGenerator.new()
var relief := PackedFloat32Array()  # how much higher than the plain round moon, on the grid
var relief_tex: ImageTexture
var moon_mesh: ArrayMesh
var far: Node3D
var impacts := preload("res://moon_impacts.gd").new()
# The cap is no longer a height grid with monotonically increasing xz
# radii. Legacy vertical queries use the same triangles as radial flight.
class CapGround extends Ground:
	func height(x: float,z: float) -> float:
		var y := support(Vector3(x,0,z))
		return y if is_finite(y) else water

var cap_ground: CapGround
var surface_grid := []
var land_tris := PackedVector3Array()
var sheet_mesh: ArrayMesh
var ice_mm: Array[MultiMesh] = []
var rock_mm: Array[MultiMesh] = []
var crystal_mm: Array[MultiMesh] = []
var nebula_mm: MultiMesh
var star_mm: MultiMesh
var aurora_mesh: ArrayMesh
var wreck_mesh: ArrayMesh
var rock_shape: ArrayMesh
var boulders := []  # each: home place, radius, spin axis
var solids := []  # each: middle, radius. Round things in the rings that you slide around.
var crystals := []  # each: place, height, which of the seven it is (0 for none), and its shape, number and colour
var arch_first := 0  # the first of the twelve that make the arch
var singers := []  # the seven round the middle crater, clockwise
var lanterns := []  # where a wreck's lamp hangs
var perches: Array[Vector3] = []
var triangles := 0


func build() -> void:
	rng.seed = 20261227
	_relief()
	impacts.finish()
	_moon()
	_sheet()
	_wrecks()
	_crystals()
	_ice()
	_rocks()
	_nebula()
	_stars()
	_aurora()


# ---------------------------------------------------------------- the moon

static func round_height(r2: float) -> float:
	return sqrt(maxf(MOON_R * MOON_R - r2, 0.0)) + MOON_Y


func _relief() -> void:
	relief.resize(GN * GN)
	var noise := FastNoiseLite.new()
	noise.seed = 27
	noise.frequency = 0.021
	noise.fractal_octaves = 3
	for j in GN:
		var z := j + 0.5 - GH
		for i in GN:
			var x := i + 0.5 - GH
			var r2 := x * x + z * z
			if r2 > 24600.0:
				continue
			relief[j * GN + i] = noise.get_noise_2d(x, z) * 1.5
	_ridge(noise)
	var list := []
	# a scatter of small craters first, then the old big ones on top, so their rims stay whole
	for k in 46:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 104.0 + 34.0
		var big := lerpf(2.6, 7.5, pow(rng.randf(), 2.0))
		list.append([cos(a) * r, sin(a) * r, big, big * 0.17, big * 0.085])
	list.append_array(CRATERS)
	for c in list:
		_crater(c[0], c[1], c[2], c[3], c[4])
	# Fill the open ground between the original craters. Use a private
	# seed so the crystals, ice, wrecks and stars retain their old places.
	var scatter := RandomNumberGenerator.new()
	scatter.seed = 312
	var placed := 0
	for attempt in 500:
		var spot := Vector2.RIGHT.rotated(scatter.randf()*TAU)*scatter.randf_range(43,120)
		var r := scatter.randf_range(3.2,8.5)
		if spot.distance_to(Vector2(W1.x,W1.z)) < 34+r: continue
		var clear := true
		for c in CRATERS:
			if spot.distance_to(Vector2(c[0],c[1])) < c[2]+1.6*r+4: clear = false
		if clear:
			impacts.detail(Vector3(spot.x,sqrt(MOON_R*MOON_R-spot.length_squared()),spot.y)/MOON_R,r)
			placed += 1
			if placed == 39: break
	# a level bed on the hill for the first wreck
	for j in range(80, 144):
		var z := j + 0.5 - GH
		for i in range(56, 120):
			var x := i + 0.5 - GH
			var d := Vector2(x - W1.x, z - W1.z)
			var e := Vector2(d.dot(Vector2(0.62, -0.78)) / 14.0, d.dot(Vector2(0.78, 0.62)) / 6.5).length()
			if e < 1.9:
				relief[j * GN + i] = lerpf(relief[j * GN + i], 9.2 + 0.5 * noise.get_noise_2d(x * 5.0, z * 5.0) - round_height(x * x + z * z), 1.0 - smoothstep(0.7, 1.9, e))
	for j in GN:
		var z := j + 0.5 - GH
		for i in GN:
			var x := i + 0.5 - GH
			var r := sqrt(x * x + z * z)
			if r > 128.0:
				relief[j * GN + i] *= 1.0 - smoothstep(130.0, 152.0, r)
	var img := Image.create_from_data(GN, GN, false, Image.FORMAT_RF, relief.to_byte_array())
	relief_tex = ImageTexture.create_from_image(img)


func _crater(cx: float, cz: float, big: float, depth: float, rim: float) -> void:
	var reach := big * 2.1
	for j in range(maxi(int(cz - reach + GH), 0), mini(int(cz + reach + GH) + 1, GN)):
		var dz := j + 0.5 - GH - cz
		for i in range(maxi(int(cx - reach + GH), 0), mini(int(cx + reach + GH) + 1, GN)):
			var dx := i + 0.5 - GH - cx
			var d := sqrt(dx * dx + dz * dz) / big
			if d > 2.1:
				continue
			var k := j * GN + i
			var h := relief[k]
			# inside, the old ground is smoothed away
			h *= smoothstep(0.55, 1.1, d)
			var q := (d - 1.0) / (0.2 if d < 1.0 else 0.34)
			h += rim * exp(-q * q)
			h -= depth * (1.0 - smoothstep(0.28, 0.97, d))
			relief[k] = h


# One long hill in the north-west, where the first wreck came to rest.
func _ridge(noise: FastNoiseLite) -> void:
	var along := Vector2(0.62, -0.78)
	var across := Vector2(0.78, 0.62)
	for j in range(10, 220):
		var z := j + 0.5 - GH
		for i in range(5, 200):
			var x := i + 0.5 - GH
			var d := Vector2(x - W1.x, z - W1.z)
			var u := d.dot(along) / 37.0
			var v := d.dot(across) / (17.0 + 4.0 * sin(d.dot(along) * 0.11))
			var e := u * u + v * v
			if e < 6.0:
				relief[j * GN + i] += 17.5 * exp(-e) * (1.0 + 0.32 * noise.get_noise_2d(x * 3.0, z * 3.0))


func relief_at(x: float, z: float) -> float:
	var fx := clampf(x + GH - 0.5, 0.0, GN - 1.001)
	var fz := clampf(z + GH - 0.5, 0.0, GN - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var k := j * GN + i
	return lerpf(lerpf(relief[k], relief[k + 1], u), lerpf(relief[k + GN], relief[k + GN + 1], u), v)


func height_at(x: float, z: float) -> float:
	if cap_ground != null: return cap_ground.height(x,z)
	return round_height(x * x + z * z) + relief_at(x, z)


func _moon() -> void:
	var rings := 100
	var centre := Vector3(0,MOON_Y,0)
	var tint := PackedVector2Array()
	var seg := 208
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for q in rings + 1:
		var r := CAP_R * pow(float(q) / rings, 0.92)
		var row := []
		for s in seg + 1:
			var th := TAU * (s % seg) / seg
			var x := cos(th) * r
			var z := sin(th) * r
			var p := Vector3(x, height_at(x, z), z)
			var dir := (p-centre).normalized()
			var relief_sample := impacts.sample_at(dir)
			p += dir*relief_sample.x
			tint.append(Vector2(relief_sample.y,relief_sample.z))
			row.append(p)
			v.append(p)
			n.append(Vector3(x, p.y - MOON_Y, z).normalized())
		surface_grid.append(row)
	var w := seg + 1
	for q in rings:
		for s in seg:
			var a := q * w + s
			# split from the next one round to the next one out, the way the ground reads it
			for t in [a, a + w, a + 1, a + 1, a + w, a + w + 1]:
				idx.append(t)
	# A neighbouring row from the lee side supplies the shared normal.
	for q in range(1,rings+1):
		for s in seg+1:
			var a := q*w+s
			var east := v[q*w+(s+1)%seg]-v[q*w+posmod(s-1,seg)]
			var south: Vector3
			if q < rings:
				south = v[a+w]
			else:
				var th := TAU*(s%seg)/seg
				var ph: float = impacts.SEAM+impacts.DP
				var d := Vector3(sin(ph)*cos(th),cos(ph),sin(ph)*sin(th))
				south = centre+d*(MOON_R+impacts.sample_at(d).x)
			n[a] = east.cross(south-v[a-w]).normalized()
			if q == rings: impacts.rim_normals.append(n[a])
	moon_mesh = _mesh(v, n, idx,tint)
	land_tris.resize(idx.size())
	for i in idx.size():
		land_tris[i] = v[idx[i]]


func _mesh(v: PackedVector3Array, n: PackedVector3Array, idx := PackedInt32Array(), uv := PackedVector2Array(), col := PackedColorArray(), uv2 := PackedVector2Array()) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	if not idx.is_empty():
		a[Mesh.ARRAY_INDEX] = idx
	if not uv.is_empty():
		a[Mesh.ARRAY_TEX_UV] = uv
	if not col.is_empty():
		a[Mesh.ARRAY_COLOR] = col
	if not uv2.is_empty():
		a[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	triangles += (idx.size() if not idx.is_empty() else v.size()) / 3
	return m


# ---------------------------------------------------------------- the rings

# A faint flat veil of the finest dust, so that from above the rings read as rings.
func _sheet() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var seg := 160
	for s in seg + 1:
		var th := TAU * s / seg
		for r in [140.0, 280.0]:
			v.append(Vector3(cos(th) * r, RING_Y, sin(th) * r))
			n.append(Vector3.UP)
	for s in seg:
		var a := s * 2
		for t in [a, a + 2, a + 1, a + 2, a + 3, a + 1]:
			idx.append(t)
	sheet_mesh = _mesh(v, n, idx)


# How thick with pieces a ring is at this angle: they gather in long loose arcs.
func _clump(a: float, seed_: float) -> float:
	return clampf(0.55 + 0.3 * sin(a * 3.0 + seed_) + 0.22 * sin(a * 7.0 - seed_ * 2.0) + 0.16 * sin(a * 13.0 + seed_ * 5.0), 0.08, 1.0)


func _ring_angle(seed_: float) -> float:
	for k in 24:
		var a := rng.randf() * TAU
		if rng.randf() < _clump(a, seed_):
			return a
	return rng.randf() * TAU


func _turned() -> Basis:
	return Basis(Quaternion(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf() * TAU))


# Is this spot free of the wrecks, the arch and whatever is there already?
func _free(p: Vector3, r: float, gap := 0.6) -> bool:
	for w in [[W1, 15.0], [W2, 14.0], [W3, 14.0], [ARCH, 15.0]]:
		if p.distance_to(w[0]) < float(w[1]) + r:
			return false
	for s in solids:
		if (s[0] as Vector3).distance_squared_to(p) < pow(float(s[1]) + r + gap, 2.0):
			return false
	return true


func _many(mesh: Mesh, list: Array, box := AABB()) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_custom_data(i, list[i][1])
	if box.size != Vector3.ZERO:
		mm.custom_aabb = box
	triangles += list.size() * mesh.get_faces().size() / 3
	return mm


# A long sharp splinter of ice: a few flat sides, pointed or broken off at the ends.
func _splinter(sides: int, bands: Array) -> ArrayMesh:
	var loops := []
	for b in bands:  # each: how far along, how thick
		var loop := []
		var lean := Vector2(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.1, 0.1))
		for s in sides:
			var a := TAU * (s + rng.randf_range(-0.22, 0.22)) / sides
			var r: float = b[1] * rng.randf_range(0.78, 1.15)
			loop.append(Vector3(cos(a) * r + lean.x, b[0] + rng.randf_range(-0.05, 0.05), sin(a) * r + lean.y))
		loops.append(loop)
	var v := PackedVector3Array()
	for q in loops.size() - 1:
		for s in sides:
			var a: Vector3 = loops[q][s]
			var b: Vector3 = loops[q][(s + 1) % sides]
			var c: Vector3 = loops[q + 1][s]
			var d: Vector3 = loops[q + 1][(s + 1) % sides]
			v.append_array([a, c, b, b, c, d])
	for e in [0, loops.size() - 1]:
		var tip := Vector3.ZERO
		for p: Vector3 in loops[e]:
			tip += p / sides
		tip.y += (-0.09 if e == 0 else 0.09)
		for s in sides:
			var a: Vector3 = loops[e][s]
			var b: Vector3 = loops[e][(s + 1) % sides]
			v.append_array([a, b, tip] if e == 0 else [b, a, tip])
	return _flat(v)


# Flat, sharp faces: every triangle keeps a normal of its own, and they all face outward.
func _flat(v: PackedVector3Array) -> ArrayMesh:
	var n := PackedVector3Array()
	for i in range(0, v.size(), 3):
		var q := (v[i + 2] - v[i]).cross(v[i + 1] - v[i]).normalized()
		if q.dot(v[i] + v[i + 1] + v[i + 2]) < 0.0:
			var keep := v[i + 1]
			v[i + 1] = v[i + 2]
			v[i + 2] = keep
			q = -q
		for k in 3:
			n.append(q)
	return _mesh(v, n)


func _ice() -> void:
	var shapes := [
		_splinter(6, [[-0.46, 0.05], [-0.3, 0.17], [0.22, 0.2], [0.47, 0.04]]),
		_splinter(5, [[-0.45, 0.1], [0.05, 0.22], [0.42, 0.07]]),
		_splinter(7, [[-0.4, 0.2], [-0.12, 0.32], [0.18, 0.28], [0.42, 0.1]]),
	]
	var lists := [[], [], []]
	for k in 320:
		var a := _ring_angle(1.0)
		var r := 155.0 + 40.0 * clampf(0.5 + rng.randfn() * 0.24, 0.0, 1.0)
		var long := lerpf(1.4, 5.8, pow(rng.randf(), 2.2))
		var p := Vector3(cos(a) * r, 46.0 + clampf(rng.randfn() * 5.4, -14.0, 14.0), sin(a) * r)
		var kind := k % 3
		var wide := long * rng.randf_range(0.8, 1.25)
		if not _free(p, long * 0.4):
			p.y += 7.0 * signf(p.y - 46.0 + 0.01)
		if long > 3.0:
			solids.append([p, long * 0.34])
		lists[kind].append([Transform3D(_turned().scaled_local(Vector3(wide, long, wide)), p), Color(1.0, rng.randf(), rng.randf(), 0.0)])
	for k in 3:
		ice_mm.append(_many(shapes[k], lists[k]))


# A lump of stone: a ball of triangles pushed in and out, with a few flat broken faces.
func rock(fine: int, seed_: int, rough := 0.34) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = 0.75
	noise.fractal_octaves = 3
	var cuts := []
	for k in 9:
		cuts.append([Vector3(r.randfn(), r.randfn(), r.randfn()).normalized(), r.randf_range(0.68, 0.92)])
	var squash := Vector3(r.randf_range(0.85, 1.1), r.randf_range(0.75, 0.95), r.randf_range(0.9, 1.15))
	var shape := func(d: Vector3) -> Vector3:
		var out := 1.0 + noise.get_noise_3dv(d * 1.4) * rough
		for c in cuts:
			var along: float = d.dot(c[0])
			if along > 0.0:
				out = minf(out, float(c[1]) / along)
		return d * out * squash
	var g := (1.0 + sqrt(5.0)) / 2.0
	var p := [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g),
		Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]
	var tris := []
	for t in [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
			[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]:
		tris.append([p[t[0]].normalized(), p[t[1]].normalized(), p[t[2]].normalized()])
	for k in fine:
		var more := []
		for t in tris:
			var a: Vector3 = (t[0] + t[1]).normalized()
			var b: Vector3 = (t[1] + t[2]).normalized()
			var c: Vector3 = (t[2] + t[0]).normalized()
			more.append_array([[t[0], a, c], [t[1], b, a], [t[2], c, b], [a, b, c]])
		tris = more
	var v := PackedVector3Array()
	for t in tris:
		for q: Vector3 in t:
			v.append(shape.call(q))
	# half way between flat faces and a smooth ball, so it is craggy but not cut glass
	var sum := {}
	for i in range(0, v.size(), 3):
		var q := (v[i + 2] - v[i]).cross(v[i + 1] - v[i])
		if q.dot(v[i]) < 0.0:
			var keep := v[i + 1]
			v[i + 1] = v[i + 2]
			v[i + 2] = keep
			q = -q
		for j in 3:
			var key := (v[i + j] * 500.0).round()
			sum[key] = sum.get(key, Vector3.ZERO) + q
	var n := PackedVector3Array()
	for i in range(0, v.size(), 3):
		var q := (v[i + 2] - v[i]).cross(v[i + 1] - v[i]).normalized()
		for j in 3:
			n.append((q * 0.55 + (sum[(v[i + j] * 500.0).round()] as Vector3).normalized() * 0.45).normalized())
	return _mesh(v, n)


func _rocks() -> void:
	var shapes := [rock(2, 3), rock(2, 11), rock(2, 23)]
	rock_shape = shapes[1]
	# the ones that can be pushed come first, so they get room of their own
	for k in 36:
		var a := TAU * (k + rng.randf_range(-0.25, 0.25)) / 36.0
		for tries in 30:
			var r := rng.randf_range(184.0, 216.0)
			var p := Vector3(cos(a) * r, rng.randf_range(36.0, 56.0), sin(a) * r)
			var big := rng.randf_range(1.4, 3.2)
			if _free(p, big, 2.5):
				boulders.append([p, big, Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()])
				solids.append([p, big + 1.6])
				break
			a += rng.randf_range(-0.05, 0.05)
	var lists := [[], [], []]
	for k in 260:
		for tries in 20:
			var a := _ring_angle(2.6)
			var r := 188.0 + 42.0 * clampf(0.5 + rng.randfn() * 0.25, 0.0, 1.0)
			var size := lerpf(1.8, 7.5, pow(rng.randf(), 2.6)) * 0.5
			var p := Vector3(cos(a) * r, 47.0 + clampf(rng.randfn() * 7.0, -19.0, 19.0), sin(a) * r)
			if not _free(p, size):
				continue
			solids.append([p, size * 0.92])
			lists[k % 3].append([Transform3D(_turned().scaled(Vector3.ONE * size), p), Color(0.0, rng.randf(), rng.randf(), 0.0)])
			break
	for k in 3:
		rock_mm.append(_many(shapes[k], lists[k]))
	# the room kept round the loose boulders is not solid
	solids = solids.filter(func(s): return not boulders.any(func(b): return b[0] == s[0]))


# ---------------------------------------------------------------- crystals

# Three or four six-sided crystals with pointed ends, growing from one foot.
func _cluster(stems: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	for st in stems:  # each: foot, direction, length, thickness
		var up: Vector3 = (st[1] as Vector3).normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized()
		var other := up.cross(side)
		var foot: Vector3 = st[0]
		var long: float = st[2]
		var thick: float = st[3]
		var ring := func(at: float, k: float) -> Array:
			var out := []
			for s in 6:
				var a := TAU * s / 6.0
				out.append(foot + up * long * at + (side * cos(a) + other * sin(a)) * thick * k)
			return out
		var low: Array = ring.call(0.0, 0.72)
		var high: Array = ring.call(0.76, 1.0)
		var tip := foot + up * long + side * thick * 0.18
		var bottom := foot - up * long * 0.12
		for s in 6:
			var t := (s + 1) % 6
			for tri in [[low[s], low[t], high[s]], [low[t], high[t], high[s]], [high[s], high[t], tip], [low[t], low[s], bottom]]:
				var q: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
				var out: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0 - foot
				out -= up * out.dot(up) * 0.85
				if q.dot(out) < 0.0:
					q = -q
					tri = [tri[0], tri[2], tri[1]]
				for p: Vector3 in tri:
					v.append(p)
					n.append(q)
					uv.append(Vector2(clampf((p - foot).dot(up) / long, 0.0, 1.0), thick))
	return _mesh(v, n, PackedInt32Array(), uv)


func _crystals() -> void:
	# both shapes are one metre tall
	var spire := _cluster([[Vector3.ZERO, Vector3(0.05, 1, 0.02), 1.0, 0.13], [Vector3(0.12, 0, 0.05), Vector3(0.42, 1, 0.1), 0.62, 0.09],
		[Vector3(-0.1, 0, 0.09), Vector3(-0.35, 1, 0.3), 0.5, 0.08], [Vector3(-0.02, 0, -0.12), Vector3(-0.08, 1, -0.5), 0.42, 0.07]])
	var fan := _cluster([[Vector3.ZERO, Vector3(-0.08, 1, 0), 0.92, 0.11], [Vector3(0.12, 0, 0), Vector3(0.55, 1, 0.12), 0.8, 0.1],
		[Vector3(-0.12, 0, 0), Vector3(-0.75, 1, -0.1), 0.72, 0.09], [Vector3(0.02, 0, 0.1), Vector3(0.1, 0.8, 0.7), 0.5, 0.075]])
	var lists := [[], []]
	var cols := [PINK, TEAL, GOLD]
	var put := func(kind: int, at: Vector3, basis: Basis, tall: float, col: Color, note: int) -> void:
		lists[kind].append([Transform3D(basis.scaled_local(Vector3.ONE * tall), at), Color(col.r, col.g, col.b, note / 8.0)])
		crystals.append([at + basis.y * tall * 0.45, tall, note, kind, lists[kind].size() - 1, col])
		solids.append([at + basis.y * tall * 0.3, tall * 0.16])
	# seven round the middle crater, clockwise as seen from above, each with its own note
	for k in 7:
		var a := -PI * 0.5 + TAU * k / 7.0
		var r := 34.0
		var at := Vector3(cos(a) * r, 0, sin(a) * r)
		at.y = height_at(at.x, at.z) - 0.5
		var tall := 8.0 + 3.4 * sin(PI * (k + 0.5) / 7.0)
		var lean := Vector3(cos(a) * 0.12, 1, sin(a) * 0.12)
		put.call(0, at, _stand(lean, rng.randf() * TAU), tall, cols[k % 3], k + 1)
		singers.append([at + Vector3.UP * tall * 0.5, tall])
	# eleven more on the rims of the other craters
	for k in 11:
		var c: Array = CRATERS[1 + k % 8]
		var a := rng.randf() * TAU
		var at := Vector3(c[0] + cos(a) * c[2] * 1.02, 0, c[1] + sin(a) * c[2] * 1.02)
		if Vector2(at.x, at.z).length() > 108.0 or Vector2(at.x - W1.x, at.z - W1.z).length() < 24.0:
			at = Vector3(c[0] * (1.0 - c[2] / Vector2(c[0], c[1]).length()), 0, c[1] * (1.0 - c[2] / Vector2(c[0], c[1]).length()))
		at.y = height_at(at.x, at.z) - 0.4
		put.call(k % 2, at, _stand(Vector3(at.x, 160.0, at.z), rng.randf() * TAU), rng.randf_range(3.0, 7.0), cols[(k + 1) % 3], 0)
	# eighteen adrift in the ice
	for k in 18:
		for tries in 30:
			var a := TAU * (k + rng.randf_range(-0.4, 0.4)) / 18.0
			var r := rng.randf_range(160.0, 190.0)
			var p := Vector3(cos(a) * r, 46.0 + rng.randf_range(-10.0, 11.0), sin(a) * r)
			if _free(p, 5.0):
				put.call((k + 1) % 2, p, _turned(), rng.randf_range(4.0, 9.5), cols[k % 3], 0)
				break
	# twelve make an arch in the east that you can fly through
	arch_first = crystals.size()
	var out := Vector3(ARCH.x, 0, ARCH.z).normalized()
	var way := Vector3(-out.z, 0, out.x)  # you fly along the ring, through the arch
	for k in 12:
		var a := lerpf(-0.18, PI + 0.18, k / 11.0)
		var dir := out * cos(a) + Vector3.UP * sin(a)
		var p := ARCH + Vector3.DOWN * 3.0 + dir * 11.5
		var tall := rng.randf_range(4.0, 6.5)
		put.call(k % 2, p + way * rng.randf_range(-1.0, 1.0), _stand(dir + way * rng.randf_range(-0.35, 0.35), rng.randf() * TAU), tall, cols[k % 3], 0)
	for k in 2:
		crystal_mm.append(_many([spire, fan][k], lists[k]))


func _stand(up: Vector3, spin: float) -> Basis:
	return Basis(Quaternion(Vector3.UP, up.normalized())) * Basis(Vector3.UP, spin)


# ---------------------------------------------------------------- light and cloud

func _nebula() -> void:
	var list := []
	for k in 110:
		var inner := k < 24
		var a := TAU * (k + rng.randf_range(-0.6, 0.6)) / (24.0 if inner else 86.0)
		var r := rng.randf_range(196.0, 224.0) if inner else rng.randf_range(238.0, 266.0)
		var wide := rng.randf_range(28.0, 50.0) if inner else rng.randf_range(44.0, 74.0)
		var tall := wide * rng.randf_range(0.5, 0.72)
		var y := 47.0 + rng.randfn() * (6.0 if inner else 9.0)
		# long stretches of one colour, melting into the next
		var c := fposmod(a / TAU * 6.0 + sin(a * 2.0) * 0.7 + rng.randf_range(-0.25, 0.25), 3.0)
		var i := int(c)
		var col: Color = (NEBULA[i] as Color).lerp(NEBULA[(i + 1) % 3], smoothstep(0.55, 1.0, c - i))
		var tf := Transform3D(Basis.IDENTITY.scaled(Vector3(wide, tall, 1.0)), Vector3(cos(a) * r, clampf(y, 26.0, 72.0), sin(a) * r))
		list.append([tf, Color(col.r, col.g, col.b, rng.randf() * 0.98 + (0.0 if inner else 1.0))])
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	nebula_mm = _many(quad, list, AABB(Vector3(-320, -20, -320), Vector3(640, 160, 640)))


func _stars() -> void:
	var list := []
	var cols := [Color("b8e6ff"), Color("ffe3a8"), Color("ffc4e8")]
	for k in 18:
		var a := TAU * (k + rng.randf_range(-0.3, 0.3)) / 18.0
		var r := rng.randf_range(135.0, 220.0)
		var c := Vector3(cos(a) * r, rng.randf_range(44.0, 84.0), sin(a) * r)
		var big := rng.randf_range(8.0, 16.0)
		for i in 16:
			var d := Vector3(rng.randfn(), rng.randfn() * 0.7, rng.randfn()) * 0.5
			var col: Color = cols[(k + (0 if rng.randf() < 0.7 else 1)) % 3]
			var size := rng.randf_range(0.45, 1.3)
			list.append([Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), c + d * big), Color(col.r, col.g, col.b, rng.randf())])
	var quad := QuadMesh.new()
	quad.size = Vector2(3.2, 3.2)  # the glow reaches a little past the point itself
	star_mm = _many(quad, list, AABB(Vector3(-260, 0, -260), Vector3(520, 140, 520)))


# Six long curtains of light round the outside, with a gap in the north so the Earth stays clear.
func _aurora() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	# where each one starts, in degrees clockwise from north, how long it is, how tall
	var list := [[-34.0, 172.0, 58.0, Color("26f0c8"), Color("b35cff")], [-82.0, 190.0, 52.0, Color("b35cff"), Color("ff70c2")],
		[-126.0, 168.0, 44.0, Color("26f0c8"), Color("ff70c2")], [176.0, 130.0, 36.0, Color("ff70c2"), Color("ffd166")],
		[126.0, 140.0, 40.0, Color("26f0c8"), Color("b35cff")], [56.0, 118.0, 36.0, Color("26f0c8"), Color("ffd166")]]
	for k in list.size():
		var q: Array = list[k]
		var r := 238.0 + 9.0 * sin(k * 2.4)
		var span: float = q[1] / r
		var base := v.size()
		for i in 49:
			var u := i / 48.0
			var a := deg_to_rad(q[0]) - span * u
			var fold := sin(u * 15.0 + k) * 4.5 + sin(u * 37.0 + k * 2.0) * 1.8
			var dir := Vector3(sin(a), 0, -cos(a))
			for j in 7:
				var h := j / 6.0
				v.append(dir * (r + fold * (1.0 - h * 0.3)) + Vector3.UP * (50.0 + 4.0 * sin(u * 9.0 + k * 3.0) + float(q[2]) * h))
				n.append(-dir)
				uv.append(Vector2(u, h))
				var c: Color = (q[3] as Color).lerp(q[4], smoothstep(0.12, 0.85, h))
				col.append(Color(c.r, c.g, c.b, k / 6.0))
		for i in 48:
			for j in 6:
				var a := base + i * 7 + j
				for t in [a, a + 1, a + 7, a + 1, a + 8, a + 7]:
					idx.append(t)
	aurora_mesh = _mesh(v, n, idx, uv, col)


# ---------------------------------------------------------------- the wrecks

const HULL := Color("4b5366")
const COPPER := Color("9e6b4f")
const FROST := Color("9fc9e0")
const LAMP := Color("ffb86c")
enum { M_WOOD, M_COPPER, M_FROST, M_LAMP }


# Three old ships that sailed between the stars: wooden hulls on copper ribs, long since broken.
func _wrecks() -> void:
	var t := Toy.new()
	var lay := func(at: Vector3, heading: float, tilt: float, dip: float) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, heading) * Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, dip), at)
	t.xf = lay.call(W1 + Vector3(0, 0.2, 0), 2.47, deg_to_rad(14.0), 0.05)
	_ship(t, 20.0, 4.0, 0.0, 1.0, 0.56, 1)
	t.xf = lay.call(W2, 0.7, deg_to_rad(-24.0), -0.18)
	_ship(t, 22.0, 4.4, 0.0, 0.62, 2.0, 2)
	t.xf = lay.call(W3, -1.25, deg_to_rad(18.0), 0.22)
	_ship(t, 21.0, 4.2, 0.36, 1.0, 2.0, 3)
	wreck_mesh = t.mesh()
	triangles += t.idx.size() / 3


# How wide and how deep a ship is along its length: u from the bow (0) to the stern (1).
func _beam(u: float) -> float:
	return pow(clampf(sin(PI * clampf(0.06 + u * 0.82, 0.0, 1.0)), 0.0, 1.0), 0.62)


func _skin(u: float, q: float, long: float, half: float) -> Vector3:
	# q from the keel (0) up to the rail (1), on the right-hand side
	var a := q * 1.72
	var b := _beam(u) * half
	var lift := pow(absf(u - 0.5) * 2.0, 2.4) * half * 0.55
	return Vector3(sin(a) * b, -cos(a) * half * 0.82 * (0.55 + 0.45 * _beam(u)) + lift, (u - 0.5) * long)


# from and to: which part of the hull is left. broken: where the back is split.
func _ship(t: RefCounted, long: float, half: float, from: float, to: float, broken: float, seed_: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_ * 17
	var whole: Transform3D = t.xf
	var parts := [[from, to]] if broken > 1.0 else [[from, broken - 0.03], [broken + 0.05, to]]
	for i in parts.size():
		if i == 1:
			# the back half has slipped down and turned a little
			t.xf = whole * Transform3D(Basis(Vector3.UP, 0.2) * Basis(Vector3.RIGHT, 0.13), Vector3(0.9, -0.9, 0.7))
		var a: float = parts[i][0]
		var b: float = parts[i][1]
		# the keel
		t.paint(COPPER, M_COPPER)
		var keel := []
		var thick := []
		for k in 9:
			var u := lerpf(a, b, k / 8.0)
			keel.append(_skin(u, 0.0, long, half) + Vector3.DOWN * 0.12)
			thick.append(0.24)
		t.tube(keel, thick, 6, true)
		# copper ribs, some snapped off short
		var ribs := int((b - a) * 13.0) + 1
		for k in ribs:
			var u := lerpf(a, b, float(k) / maxi(ribs - 1, 1))
			for side in [-1.0, 1.0]:
				var top := 1.0 if r.randf() < 0.55 else r.randf_range(0.45, 0.9)
				var path := []
				var rad := []
				for j in 6:
					var p := _skin(u, top * j / 5.0, long, half) * Vector3(side, 1, 1)
					path.append(p)
					rad.append(0.13 - 0.05 * j / 5.0)
				t.plain = true
				t.tube(path, rad, 5, true)
				t.plain = false
		# planks: long strips over the ribs, many of them gone
		for side in [-1.0, 1.0]:
			for row in 9:
				var u := a
				while u < b - 0.03:
					var run := minf(r.randf_range(0.12, 0.34), b - u)
					var gone := 0.1 + 0.075 * row + (0.35 if minf(absf(u - broken), absf(u + run - broken)) < 0.09 else 0.0)
					if r.randf() > gone:
						var shade := r.randf_range(-0.12, 0.12)
						var col := HULL.lightened(shade) if shade > 0.0 else HULL.darkened(-shade)
						if row >= 7:
							col = col.lerp(COPPER, 0.35)
						t.paint(col, M_WOOD, r.randf())
						var q0 := (row + 0.04) / 9.0
						var q1 := (row + 0.95) / 9.0
						var u0 := u
						var bow_out := 1.0 + 0.02 * r.randf()
						var tip := r.randf_range(-0.015, 0.03)
						var fn := func(s: float, w: float) -> Vector3:
							var p := _skin(u0 + s * run + tip * w * (1.0 if s > 0.5 else 0.0), lerpf(q0, q1, w), long, half) * bow_out
							return p * Vector3(side, 1, 1)
						t.sheet(4, 1, fn, side > 0.0, Vector2(run * long, 0.5))
					u += run + 0.004
		# a rail of copper along what is left of the top
		t.paint(COPPER, M_COPPER)
		for side in [-1.0, 1.0]:
			var path := []
			var rad := []
			var stop := b if r.randf() < 0.5 else lerpf(a, b, 0.72)
			for k in 8:
				path.append(_skin(lerpf(a, stop, k / 7.0), 1.0, long, half) * Vector3(side, 1, 1) + Vector3.UP * 0.1)
				rad.append(0.11)
			t.tube(path, rad, 5, true)
	t.xf = whole
	# the deck beams, and what is left of the mast
	var at := lerpf(from, minf(to, broken), 0.55)
	t.paint(HULL.darkened(0.15), M_WOOD, 0.4)
	for k in 5:
		var u := lerpf(from + 0.1, minf(to, broken) - 0.05, k / 4.0)
		var w := _skin(u, 0.86, long, half)
		if r.randf() < 0.8:
			t.box(Vector3(0, w.y, w.z), Vector3(w.x * 2.0, 0.22, 0.34), 0.05)
	var foot := Vector3(0, -half * 0.7, (at - 0.5) * long)
	var mast_top := foot + Vector3(0.7, half * 2.5, -1.1)
	t.tube([foot, foot + Vector3(0.05, half * 1.2, -0.1), foot + Vector3(0.35, half * 1.95, -0.5), mast_top], [0.34, 0.3, 0.24, 0.2], 8, true)
	var yard := foot + Vector3(0.12, half * 1.55, -0.25)
	t.tube([yard + Vector3(-half * 0.95, 0.35, 0.3), yard, yard + Vector3(half * 0.7, -0.5, -0.3)], [0.1, 0.17, 0.12], 6, true)
	perches.append(t.xf * mast_top + Vector3.UP * 0.02)
	# copper bands and two stay ropes
	t.paint(COPPER, M_COPPER)
	for k in 3:
		var p := foot.lerp(foot + Vector3(0.05, half * 1.2, -0.1), 0.35 + 0.28 * k)
		t.lathe_at(p, [Vector2(0.36, -0.12), Vector2(0.4, -0.08), Vector2(0.4, 0.08), Vector2(0.36, 0.12)], 10)
	t.plain = true
	for side in [-1.0, 1.0]:
		var low := _skin(clampf(at + 0.12, from, to), 1.0, long, half) * Vector3(side, 1, 1)
		var high := yard + Vector3(0, 1.0, 0)
		t.tube([low, low.lerp(high, 0.5) + Vector3.DOWN * 0.5, high], [0.05, 0.045, 0.045], 4, false)
	t.plain = false
	# the wheel, or the great copper ring that once held its sail of light
	if seed_ != 1:
		var c := _skin(from + 0.02 if seed_ == 2 else to - 0.03, 0.75, long, half) * Vector3(0, 1, 1) + Vector3.UP * 0.6
		var loop := []
		var rad := []
		for k in 22:
			var a := TAU * k / 24.0 + 0.4
			loop.append(c + Vector3(cos(a) * half * 0.95, sin(a) * half * 0.95, sin(a * 3.0) * 0.12))
			rad.append(0.17)
		t.tube(loop, rad, 6, true)
		for k in 4:
			var a := TAU * k / 4.0 + 0.7
			t.tube([c, c + Vector3(cos(a), sin(a), 0) * half * 0.93], [0.09, 0.07], 5, false)
	# frost along the upper edges
	t.paint(FROST, M_FROST)
	for k in 9:
		var u := lerpf(from + 0.04, minf(to, broken) - 0.04, r.randf())
		var side := -1.0 if r.randf() < 0.5 else 1.0
		var p := _skin(u, r.randf_range(0.8, 0.98), long, half) * Vector3(side, 1, 1)
		t.ball(p + Vector3.UP * 0.08, Vector3(0.2, 0.1, r.randf_range(0.5, 1.1)), 8, 4)
	# a lantern hanging from the yard
	var hang := yard + Vector3(half * 0.62, -0.5, -0.28)
	t.paint(COPPER, M_COPPER)
	t.plain = true
	t.tube([hang, hang + Vector3.DOWN * 0.45], [0.03, 0.03], 4, false)
	t.plain = false
	var lamp := hang + Vector3.DOWN * 0.95
	t.lathe_at(lamp + Vector3.UP * 0.34, [Vector2(0.34, 0.0), Vector2(0.3, 0.1), Vector2(0.08, 0.26), Vector2(0.02, 0.3)], 8)
	t.lathe_at(lamp + Vector3.DOWN * 0.42, [Vector2(0.02, -0.08), Vector2(0.3, -0.04), Vector2(0.34, 0.06)], 8)
	for k in 4:
		var a := TAU * (k + 0.5) / 4.0
		var d := Vector3(cos(a), 0, sin(a)) * 0.3
		t.tube([lamp + d + Vector3.DOWN * 0.4, lamp + d + Vector3.UP * 0.38], [0.035, 0.035], 4, false)
	t.paint(LAMP, M_LAMP, seed_ / 4.0)
	t.ball(lamp, Vector3(0.24, 0.36, 0.24), 10, 6)
	lanterns.append(whole * lamp)
	# round things to slide along: the hull as a row of balls
	for i in 5:
		var u := lerpf(from + 0.08, to - 0.08, i / 4.0)
		solids.append([whole * (_skin(u, 0.0, long, half) * Vector3(0, 0, 1) + Vector3(0, -half * 0.25, 0)), half * lerpf(0.45, 0.86, _beam(u))])


# ---------------------------------------------------------------- what you can bump into and land on

func build_ground() -> Ground:
	var g := CapGround.new(HALF, LIMIT, CEILING)
	g.water = -40.0
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = land_tris
	var firm := ArrayMesh.new()
	firm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	g.set_landing_mesh(firm)
	cap_ground = g
	# the crater rims are good places to sit
	for c in CRATERS:
		for k in 10:
			var a := TAU * k / 10.0
			for d in [1.0, 1.05, 0.95]:
				var at := Vector3(c[0] + cos(a) * c[2] * d, 0, c[1] + sin(a) * c[2] * d)
				if Vector2(at.x, at.z).length() > 104.0:
					continue
				var h := g.perch_height(at, 1.0)
				if is_finite(h) and not solids.any(func(s): return (s[0] as Vector3).distance_to(Vector3(at.x, h, at.z)) < float(s[1]) + 1.6):
					perches.append(Vector3(at.x, h, at.z))
					break
	g.perches = perches
	land_tris = PackedVector3Array()
	surface_grid = []
	return g
