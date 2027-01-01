extends RefCounted
## Dry Feather, an old western town: one wide dirt street with false fronts and boardwalks, and the
## prairie all round. Everything is built here from the toy kit; nothing is loaded.
## Metres as in life. The street runs along Z; the church closes its far end.

const Toy := preload("res://toy.gd")
# materials for west.gdshader
const PAINT: int = 0
const SIDING: int = 1
const PLANK: int = 2
const BEAM: int = 3
const ROOF: int = 4
const GLASS: int = 5
const METAL: int = 6
const HAY: int = 7
const LAMP: int = 8
const LEATHER: int = 9
const LEFT := -1
const RIGHT := 1
const HALF := 12.6  # from the middle of the street to the house fronts
const WALK := 3.0  # how deep a boardwalk is
const DECK := 0.34
const RAW := Color(0.52, 0.44, 0.36)
const DARK := Color(0.31, 0.24, 0.18)
const SHAKE := Color(0.45, 0.385, 0.33)  # old grey roof shingles
const IRON := Color(0.16, 0.15, 0.15)

const SCALE := 1.8  # the birds are drawn big, so the town is too
const MIDDLE := Vector3(0, 0, -62)  # this point of the town stands in the middle of the world
const TRACK := -160.0  # the railway passes the depot here
# and goes on round the whole town: the two corners of its loop, and how round the bends are
const LOOP := Rect2(-70.0, TRACK, 170.0, 222.0)
const BEND := 42.0
const GAUGE := 0.74  # from the middle of the track to a rail
const CROSSINGS := [[Vector3(-4.0, 0, 62.0), 0.0], [Vector3(5.6, 0, TRACK), 0.0]]  # where the road goes over it

var t: RefCounted = Toy.new()
var pieces: Array[Mesh] = []  # one for each building, so what is out of sight is not drawn
var movers := []  # what swings in the wind: [kind, transform, mesh]
var fires := []  # where lamps and the forge burn: [place, colour, reach]
var doors := []  # each swing door of the saloon: [transform, side, mesh]
var boxes: Array[PackedFloat32Array] = []  # solid: [min x, min z, max x, max z, top, from]
var posts: Array[PackedFloat32Array] = []  # solid and round: [x, z, radius, top]
var floors: Array[PackedFloat32Array] = []  # boards to walk on: [min x, min z, max x, max z, height]
var roofs: Array[PackedFloat32Array] = []  # what only a bird can reach: [min x, min z, max x, max z, top]
var wild := {}  # solid and round, out in the desert, kept by squares of ten metres: [x, z, radius, top]
var beds: Array[Mesh] = []  # gravel and sand under the railway, in the colours of the land itself
var stones: Array[Mesh] = []  # loose ones along it, only worth drawing from near by
var extras: Array[Mesh] = []  # looked at, never bumped into: the telegraph wires
var perches := PackedVector3Array()  # where the flock may sit for the night
var perch_free: Array[Vector3] = []  # good places for one big bird
var train: Node3D  # it moves, so it is asked each time
var rng := RandomNumberGenerator.new()
var _letters := {}


static func to_world(p: Vector3) -> Vector3:
	return (p - MIDDLE) * SCALE


static func to_town(p: Vector3) -> Vector3:
	return p / SCALE + MIDDLE


func build() -> void:
	rng.seed = 1873
	_load_letters()
	_street()
	_church(Transform3D(Basis.IDENTITY, Vector3(-3.5, 0, -128)))
	_done()
	_water_tower(Vector3(17.5, 0, -47))
	_done()
	_depot(Transform3D(Basis(Vector3.UP, PI), Vector3(33, 0, TRACK + 5.9)))
	_done()
	_railway()
	_done()
	_corral()
	_done()


# Close one building: everything made since the last one becomes a mesh of its own.
func _done() -> void:
	if t.v.size() > 0:
		pieces.append(t.mesh())
	t = Toy.new()


# ---------------------------------------------------------------- what is solid

func _rect(a: Vector3, b: Vector3) -> PackedFloat32Array:
	var p: Vector3 = t.xf * a
	var q: Vector3 = t.xf * b
	return PackedFloat32Array([minf(p.x, q.x), minf(p.z, q.z), maxf(p.x, q.x), maxf(p.z, q.z)])


func _wall(a: Vector3, b: Vector3, top: float, from := 0.0) -> void:
	var r := _rect(a, b)
	r.append(top)
	r.append(from)
	boxes.append(r)


func _post(at: Vector3, r: float, top: float) -> void:
	var p: Vector3 = t.xf * at
	posts.append(PackedFloat32Array([p.x, p.z, r, top]))


func _boards(a: Vector3, b: Vector3, y: float) -> void:
	var r := _rect(a, b)
	r.append(y)
	floors.append(r)


func _roof(a: Vector3, b: Vector3, y: float) -> void:
	var r := _rect(a, b)
	r.append(y)
	roofs.append(r)


# A line of little places to sit, close together.
func _sit(a: Vector3, b: Vector3, one := false) -> void:
	var p: Vector3 = t.xf * a
	var q: Vector3 = t.xf * b
	var n := maxi(int(p.distance_to(q) / 0.17), 1)
	for k in n + 1:
		perches.append(p.lerp(q, float(k) / n) + Vector3(rng.randf_range(-0.05, 0.05), 0.0, rng.randf_range(-0.05, 0.05)))
	if one:
		perch_free.append((p + q) * 0.5)


# The floor at a place: how high it is, and 1 where it is wood.
func floor_at(x: float, z: float) -> Vector2:
	var best := Vector2.ZERO
	for f in floors:
		if x > f[0] and x < f[2] and z > f[1] and z < f[3] and f[4] > best.x:
			best = Vector2(f[4], 1.0)
	return best


# Push a round body out of anything solid. y is how high its feet are, so he can jump low things.
func push_out(p: Vector3, r: float, y: float) -> Vector3:
	for pass_ in 2:
		for b in boxes:
			if p.x < b[0] - r or p.x > b[2] + r or p.z < b[1] - r or p.z > b[3] + r or y > b[4] - 0.1 or b[5] > 2.2:
				continue
			var near := Vector2(clampf(p.x, b[0], b[2]), clampf(p.z, b[1], b[3]))
			var d := Vector2(p.x, p.z) - near
			var len_ := d.length()
			if len_ >= r:
				continue
			if len_ > 0.001:
				d *= r / len_
				p.x = near.x + d.x
				p.z = near.y + d.y
			else:
				# inside: out by the nearest side
				var out := [p.x - b[0], b[2] - p.x, p.z - b[1], b[3] - p.z]
				var k := out.find(out.min())
				if k == 0: p.x = b[0] - r
				elif k == 1: p.x = b[2] + r
				elif k == 2: p.z = b[1] - r
				else: p.z = b[3] + r
		for list: Array in [posts, wild.get(Vector2i(floori(p.x / PATCH), floori(p.z / PATCH)), [])]:
			for q: PackedFloat32Array in list:
				if y > q[3] - 0.1:
					continue
				var dx := p.x - q[0]
				var dz := p.z - q[1]
				var reach := r + q[2]
				var d2 := dx * dx + dz * dz
				if d2 < reach * reach and d2 > 1e-6:
					var k := reach / sqrt(d2)
					p.x = q[0] + dx * k
					p.z = q[1] + dz * k
	if train:
		p = train.push_out(p, r, y)
	return p


# Is there a clear line between two points? Gives how far along it is clear, 0 to 1.
func clear(a: Vector3, b: Vector3, fat: float) -> float:
	var best := 1.0
	var d := b - a
	for r in boxes:
		best = minf(best, _slab_hit(a, d, r[0] - fat, r[5] - fat, r[1] - fat, r[2] + fat, r[4] + fat, r[3] + fat))
	for i in range(floori(minf(a.x, b.x) / PATCH), floori(maxf(a.x, b.x) / PATCH) + 1):
		for j in range(floori(minf(a.z, b.z) / PATCH), floori(maxf(a.z, b.z) / PATCH) + 1):
			for q: PackedFloat32Array in wild.get(Vector2i(i, j), []):
				if q[2] > 1.0:  # big rocks only
					best = minf(best, _slab_hit(a, d, q[0] - q[2] * 0.9, 0.0, q[1] - q[2] * 0.9, q[0] + q[2] * 0.9, q[3], q[1] + q[2] * 0.9))
	for r in roofs:
		best = minf(best, _slab_hit(a, d, r[0] - fat, r[4] - 0.9 - fat, r[1] - fat, r[2] + fat, r[4] + fat, r[3] + fat))
	return best


func _slab_hit(a: Vector3, d: Vector3, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> float:
	var t0 := 0.0
	var t1 := 1.0
	for k in 3:
		var lo: float = [x0, y0, z0][k]
		var hi: float = [x1, y1, z1][k]
		if absf(d[k]) < 1e-6:
			if a[k] < lo or a[k] > hi:
				return 1.0
			continue
		var u := (lo - a[k]) / d[k]
		var v := (hi - a[k]) / d[k]
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
		if t0 > t1:
			return 1.0
	return t0 if t0 > 0.0 else 1.0


# ---------------------------------------------------------------- painted words

# The words were drawn once by tools_signs.gd and are kept as shapes, so no font is needed.
func _load_letters() -> void:
	var kept: ArrayMesh = load("res://west_signs.res")
	for i in kept.get_surface_count():
		_letters[kept.surface_get_name(i)] = kept.surface_get_arrays(i)


func _words(at: Transform3D, words: String, tall: float, wide: float, ink: Color) -> void:
	if not _letters.has(words):
		push_error("no painted words for " + words)
		return
	var a: Array = _letters[words]
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var w := 0.0
	for p in pts:
		w = maxf(w, p.x)
	var k := minf(tall, wide / (w * 2.0))
	t.paint(ink, PAINT)
	var keep: Transform3D = _put(at)
	var first: int = t.v.size()
	for p in pts:
		t.point(Vector3(p.x * k, p.y * k, 0), Vector3.BACK, Vector2(p.x, p.y) * k)
	for i: int in a[Mesh.ARRAY_INDEX]:
		t.idx.append(first + i)
	t.xf = keep


func _front(side: int, z: float) -> Transform3D:
	var b := Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)) if side == LEFT else Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0))
	return Transform3D(b, Vector3(HALF * side, 0, z))


func _street() -> void:
	# left, where the late sun falls on the fronts
	_store(_front(LEFT, 5.0), 11.0)
	_done()
	_saloon(_front(LEFT, -10.5))
	_done()
	_house(_front(LEFT, -25.0), 8.4, 4.1, 6.6, 11.0, Color(0.55, 0.6, 0.55), Color(0.78, 0.7, 0.55), "peak", "MARSHAL", 0.5, 1)
	_done()
	_house(_front(LEFT, -35.2), 7.0, 3.9, 6.0, 10.0, Color(0.68, 0.42, 0.3), Color(0.82, 0.73, 0.58), "flat", "BARBER", 0.55, 1)
	_done()
	_house(_front(LEFT, -49.5), 13.0, 7.2, 9.6, 12.0, Color(0.74, 0.66, 0.48), Color(0.42, 0.24, 0.17), "step", "HOTEL", 0.45, 2)
	_done()
	_house(_front(LEFT, -62.5), 8.6, 4.0, 6.4, 11.0, Color(0.5, 0.5, 0.44), Color(0.74, 0.68, 0.55), "round", "ASSAY", 0.6, 1)
	_done()
	_house(_front(LEFT, -78.0), 10.0, 4.2, 7.2, 11.0, Color(0.7, 0.55, 0.36), Color(0.35, 0.24, 0.18), "step", "FEED", 0.6, 1)
	_done()
	_house(_front(LEFT, -90.5), 8.0, 3.8, 5.8, 10.0, Color(0.6, 0.35, 0.28), Color(0.8, 0.72, 0.58), "flat", "LAUNDRY", 0.5, 1)
	_done()
	# right, dark against the sun, with gaps for the light to come through
	_smithy(_front(RIGHT, 1.0))
	_done()
	_livery(_front(RIGHT, -19.0))
	_done()
	_house(_front(RIGHT, -33.0), 8.2, 4.0, 6.8, 11.0, Color(0.56, 0.42, 0.32), Color(0.75, 0.66, 0.5), "round", "BANK", 0.45, 1)
	_done()
	_house(_front(RIGHT, -59.5), 11.0, 7.0, 9.3, 12.0, Color(0.6, 0.52, 0.42), Color(0.4, 0.25, 0.18), "peak", "LAND OFFICE", 0.5, 2)
	_done()
	_house(_front(RIGHT, -71.0), 8.0, 4.0, 6.3, 11.0, Color(0.52, 0.55, 0.5), Color(0.75, 0.68, 0.54), "flat", "TAILOR", 0.55, 1)
	_done()
	_house(_front(RIGHT, -88.0), 9.0, 4.1, 6.9, 11.0, Color(0.68, 0.5, 0.36), Color(0.36, 0.24, 0.18), "step", "DOCTOR", 0.55, 1)
	_done()
	for side in [LEFT, RIGHT]:
		for z: float in ([-3.5, -17.6, -31.0, -45.0, -57.0, -73.0] if side == LEFT else [-29.0, -37.0, -55.0, -66.5, -84.0]):
			_rail(side, z)
	_trough(LEFT, -7.0)
	_trough(RIGHT, -25.5)
	_trough(LEFT, -28.0)
	_wagon(Transform3D(Basis(Vector3.UP, 0.12), Vector3(7.2, 0, -37)))
	_barrels(LEFT, -0.9, 3)
	_barrels(LEFT, -20.0, 2)
	_barrels(LEFT, -41.0, 3)
	_barrels(RIGHT, -9.6, 3)
	_done()


# ---------------------------------------------------------------- small pieces

func _put(at: Transform3D) -> Transform3D:
	var keep: Transform3D = t.xf
	t.xf = keep * at
	return keep


func _beam(a: Vector3, b: Vector3, w: float, h := 0.0) -> void:
	var d := b - a
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	var keep: Transform3D = _put(Transform3D(Basis.looking_at(d.normalized(), up), (a + b) * 0.5))
	t.box(Vector3.ZERO, Vector3(w, h if h > 0.0 else w, d.length()), minf(w * 0.14, 0.02))
	t.xf = keep


func _shade(color: Color, k: float) -> Color:
	return Color(color.r * k, color.g * k, color.b * k)


func _window(x: float, y: float, w: float, h: float, trim: Color, lit: float, z := 0.0) -> void:
	var keep: Transform3D = _put(Transform3D(Basis.IDENTITY, Vector3(x, y, z)))
	t.paint(Color.WHITE, GLASS, lit)
	var k: int = t.v.size()
	for p: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		t.point(Vector3(p.x * w * 0.5, p.y * h * 0.5, 0.03), Vector3.BACK, p)
	t.tri(k, k + 1, k + 2)
	t.tri(k, k + 2, k + 3)
	t.paint(trim, BEAM)
	for s in [-1.0, 1.0]:
		_beam(Vector3(s * (w * 0.5 + 0.06), -h * 0.5, 0.06), Vector3(s * (w * 0.5 + 0.06), h * 0.5, 0.06), 0.13, 0.12)
	_beam(Vector3(-w * 0.5 - 0.18, h * 0.5 + 0.08, 0.09), Vector3(w * 0.5 + 0.18, h * 0.5 + 0.08, 0.09), 0.2, 0.17)
	_beam(Vector3(-w * 0.5 - 0.16, -h * 0.5 - 0.05, 0.11), Vector3(w * 0.5 + 0.16, -h * 0.5 - 0.05, 0.11), 0.24, 0.09)
	_beam(Vector3(-w * 0.5, 0.05, 0.05), Vector3(w * 0.5, 0.05, 0.05), 0.05)
	_beam(Vector3(0, -h * 0.5, 0.05), Vector3(0, h * 0.5, 0.05), 0.045)
	t.xf = keep


func _door(x: float, y: float, w: float, h: float, color: Color, trim: Color, lit := 0.4) -> void:
	t.paint(color, BEAM)
	t.box(Vector3(x, y + h * 0.5, 0.03), Vector3(w, h, 0.08), 0.02)
	t.paint(_shade(color, 0.75), BEAM)
	t.box(Vector3(x, y + h * 0.24, 0.075), Vector3(w * 0.66, h * 0.32, 0.03), 0.012)
	_window(x, y + h * 0.7, w * 0.62, h * 0.4, _shade(color, 0.85), lit, 0.05)
	t.paint(trim, BEAM)
	for s in [-1.0, 1.0]:
		_beam(Vector3(x + s * (w * 0.5 + 0.07), y, 0.07), Vector3(x + s * (w * 0.5 + 0.07), y + h, 0.07), 0.15, 0.13)
	_beam(Vector3(x - w * 0.5 - 0.18, y + h + 0.07, 0.1), Vector3(x + w * 0.5 + 0.18, y + h + 0.07, 0.1), 0.22, 0.16)


func _slab(a: Vector3, b: Vector3, c: Vector3, thick: float, color: Color, mat: int = ROOF) -> void:
	# a flat sheet with thickness: a is one corner, b along the eaves from it, c up the slope from it
	var x := (b - a).normalized()
	var y := (c - a).normalized()
	var n := x.cross(y).normalized()
	if n.y < 0.0:
		n = -n
	var basis := Basis(x, n, x.cross(n))
	var keep: Transform3D = _put(Transform3D(basis, (b + c) * 0.5))
	t.paint(color, mat)
	t.box(Vector3.ZERO, Vector3(a.distance_to(b), thick, a.distance_to(c)), 0.02)
	t.xf = keep


func _porch(w: float, y: float, color: Color, trim: Color, posts: int, flat_top := false, deep := WALK) -> void:
	var out := deep - 0.18
	var low := y - (0.0 if flat_top else 0.55)
	_roof(Vector3(-w * 0.5, 0, 0), Vector3(w * 0.5, 0, deep), y + 0.1)
	_sit(Vector3(-w * 0.5, low + 0.12, deep + 0.05), Vector3(w * 0.5, low + 0.12, deep + 0.05))
	_sit(Vector3(-w * 0.5, (low + y) * 0.5 + 0.14, deep * 0.5), Vector3(w * 0.5, (low + y) * 0.5 + 0.14, deep * 0.5))
	if flat_top:
		t.paint(RAW, PLANK, 0.6)
		t.box(Vector3(0, y, deep * 0.5), Vector3(w, 0.12, deep + 0.1), 0.02)
	else:
		_slab(Vector3(-w * 0.5 - 0.12, low, deep + 0.22), Vector3(w * 0.5 + 0.12, low, deep + 0.22), Vector3(-w * 0.5 - 0.12, y + 0.1, 0.0), 0.09, SHAKE)
	t.paint(trim, BEAM)
	_beam(Vector3(-w * 0.5, low - 0.14, out), Vector3(w * 0.5, low - 0.14, out), 0.16, 0.22)
	for k in posts:
		var x := lerpf(-w * 0.5 + 0.15, w * 0.5 - 0.15, float(k) / (posts - 1))
		t.paint(color, BEAM)
		_post(Vector3(x, 0, out), 0.1, 9.0)
		_beam(Vector3(x, 0, out), Vector3(x, low - 0.2, out), 0.17)
		t.box(Vector3(x, DECK + 0.55, out), Vector3(0.24, 0.05, 0.24), 0.015)
		t.box(Vector3(x, low - 0.42, out), Vector3(0.25, 0.06, 0.25), 0.015)
		for s in [-1.0, 1.0]:
			var ex: float = x + s * 0.55
			if absf(ex) < w * 0.5:
				_beam(Vector3(x, low - 0.85, out), Vector3(ex, low - 0.27, out), 0.08, 0.1)


func _deck(w: float, deep := WALK) -> void:
	_boards(Vector3(-w * 0.5 - 0.15, 0, 0), Vector3(w * 0.5 + 0.15, 0, deep + 0.02), DECK)
	_boards(Vector3(-1.2, 0, deep), Vector3(1.2, 0, deep + 0.41), 0.18)
	t.paint(RAW, PLANK, 0.5)
	t.box(Vector3(0, DECK - 0.04, deep * 0.5), Vector3(w + 0.3, 0.09, deep), 0.02)
	t.paint(_shade(RAW, 0.62), BEAM)
	t.box(Vector3(0, DECK * 0.5 - 0.05, deep - 0.09), Vector3(w + 0.2, DECK - 0.06, 0.1), 0.02)
	t.box(Vector3(0, 0.1, deep + 0.2), Vector3(2.4, 0.16, 0.42), 0.02)


# The tall false front with its ledge on top. Returns where its top is.
func _false_front(w: float, h: float, color: Color, trim: Color, shape: String, wear: float) -> void:
	var z := 0.0
	_wall(Vector3(-w * 0.5 - 0.1, 0, -0.2), Vector3(w * 0.5 + 0.1, 0, 0.02), h)
	perch_free.append(t.xf * Vector3(w * 0.38, h + 0.08, 0.1))
	t.paint(color, SIDING, wear)
	t.box(Vector3(0, h * 0.5, -0.1), Vector3(w + 0.24, h, 0.2), 0.02)
	var tops := []  # [x from, x to, y]
	match shape:
		"step":
			tops = [[-w * 0.5, -w * 0.25, h], [-w * 0.25, w * 0.25, h + 1.05], [w * 0.25, w * 0.5, h]]
		"peak":
			tops = [[-w * 0.5, -w * 0.22, h], [w * 0.22, w * 0.5, h]]
		"round":
			tops = [[-w * 0.5, -w * 0.26, h], [w * 0.26, w * 0.5, h]]
		_:
			tops = [[-w * 0.5, w * 0.5, h]]
	for s in tops:
		var x0: float = s[0]
		var x1: float = s[1]
		var y: float = s[2]
		if y > h:
			t.paint(color, SIDING, wear)
			t.box(Vector3((x0 + x1) * 0.5, (h + y) * 0.5, -0.1), Vector3(x1 - x0, y - h, 0.2), 0.02)
		_ledge(x0 - (0.22 if x0 <= -w * 0.49 else 0.0), x1 + (0.22 if x1 >= w * 0.49 else 0.0), y, trim)
	if shape == "peak" or shape == "round":
		var half := w * (0.22 if shape == "peak" else 0.26)
		var n := 1 if shape == "peak" else 8
		var prev := Vector3(-half, h, 0)
		for k in range(1, 2 * n + 1):
			var u := float(k) / n - 1.0
			var rise := (1.0 - absf(u)) * 1.5 if shape == "peak" else sqrt(maxf(1.0 - u * u, 0.0)) * 1.25
			var p := Vector3(u * half, h + rise, 0)
			# the wall under this bit of the curve
			var i: int = t.v.size()
			t.paint(color, SIDING, wear)
			for q: Vector3 in [Vector3(prev.x, h - 0.02, z), Vector3(p.x, h - 0.02, z), p, prev]:
				t.point(q, Vector3.BACK)
			t.tri(i, i + 1, i + 2)
			t.tri(i, i + 2, i + 3)
			t.paint(trim, BEAM)
			_beam(prev + Vector3(0, 0.05, -0.02), p + Vector3(0, 0.05, -0.02), 0.42, 0.16)
			prev = p
	t.paint(trim, BEAM)
	for s in [-1.0, 1.0]:
		_beam(Vector3(s * (w * 0.5 + 0.02), DECK, 0.03), Vector3(s * (w * 0.5 + 0.02), h - 0.1, 0.03), 0.24, 0.1)


func _ledge(x0: float, x1: float, y: float, trim: Color) -> void:
	_sit(Vector3(x0, y + 0.1, 0.14), Vector3(x1, y + 0.1, 0.14))
	t.paint(trim, BEAM)
	_beam(Vector3(x0, y + 0.02, 0.14), Vector3(x1, y + 0.02, 0.14), 0.6, 0.1)
	_beam(Vector3(x0, y - 0.1, 0.09), Vector3(x1, y - 0.1, 0.09), 0.36, 0.15)
	_beam(Vector3(x0, y - 0.62, 0.03), Vector3(x1, y - 0.62, 0.03), 0.12, 0.1)
	var n := maxi(int((x1 - x0) / 0.62), 2)
	for k in n:
		var x := lerpf(x0 + 0.24, x1 - 0.24, float(k) / (n - 1))
		t.box(Vector3(x, y - 0.33, 0.12), Vector3(0.12, 0.34, 0.24), 0.02)


func _body(w: float, h: float, deep: float, color: Color, wear: float, behind := 0.2) -> void:
	t.paint(_shade(color, 0.9), SIDING, minf(wear + 0.1, 0.95))
	t.box(Vector3(0, h * 0.5, -deep * 0.5 - behind * 0.5), Vector3(w, h, deep), 0.02)
	var rise := w * 0.2
	_wall(Vector3(-w * 0.5, 0, -deep - behind * 0.5), Vector3(w * 0.5, 0, -behind * 0.5), h + rise * 0.6)
	_sit(Vector3(0, h + rise + 0.1, -deep), Vector3(0, h + rise + 0.1, -0.6), true)
	for s in [-1.0, 1.0]:
		_slab(Vector3(s * (w * 0.5 + 0.35), h - 0.14, -deep - 0.5), Vector3(s * (w * 0.5 + 0.35), h - 0.14, -0.15), Vector3(0, h + rise, -deep - 0.5), 0.1, SHAKE)
	# the back gable
	var i: int = t.v.size()
	t.paint(_shade(color, 0.9), SIDING, minf(wear + 0.1, 0.95))
	for p: Vector3 in [Vector3(-w * 0.5, h, -deep - 0.1), Vector3(w * 0.5, h, -deep - 0.1), Vector3(0, h + rise, -deep - 0.1)]:
		t.point(p, Vector3.FORWARD)
	t.tri(i, i + 1, i + 2)
	_back(w, h, deep + behind * 0.5, color)
	# a stovepipe
	t.paint(IRON, METAL, 0.7)
	t.tube([Vector3(w * 0.2, h, -deep * 0.6), Vector3(w * 0.2, h + rise + 1.3, -deep * 0.6)], [0.13, 0.13], 8, false)
	t.tube([Vector3(w * 0.2, h + rise + 1.3, -deep * 0.6), Vector3(w * 0.2, h + rise + 1.42, -deep * 0.6)], [0.24, 0.05], 8, false)


# The plain side of a house: a back door with a step and a little roof, a window or two, and one or
# two things left out there. Not much, as nobody was meant to look.
func _back(w: float, h: float, deep: float, color: Color) -> void:
	_backs += 1
	var k := _backs
	var trim := _shade(Color(0.72, 0.65, 0.54), 0.9 + 0.05 * (k % 3))
	var keep: Transform3D = _put(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -deep - 0.02)))
	var side := 1.0 if k % 2 == 0 else -1.0
	var x := side * w * 0.2
	_door(x, 0.24, 0.95, 2.0, _shade(color.lerp(RAW, 0.5), 0.75), trim, 0.35)
	t.paint(RAW, PLANK, 0.6)
	t.box(Vector3(x, 0.12, 0.5), Vector3(1.5, 0.24, 0.9), 0.02)
	_boards(Vector3(x - 0.75, 0, 0.05), Vector3(x + 0.75, 0, 0.95), 0.24)
	if k % 3 != 0:
		_slab(Vector3(x - 0.95, 2.5, 1.15), Vector3(x + 0.95, 2.5, 1.15), Vector3(x - 0.95, 2.95, 0.0), 0.07, SHAKE)
		t.paint(trim, BEAM)
		for s in [-0.8, 0.8]:
			_beam(Vector3(x + s, 2.0, 0.05), Vector3(x + s, 2.52, 0.95), 0.08)
	_window(-side * w * 0.24, 1.75, 0.95, 1.25, trim, 0.25 + 0.2 * (k % 3))
	if h > 6.0:
		for s in [-1.0, 1.0]:
			_window(s * w * 0.24, 5.2, 0.9, 1.4, trim, 0.2 + 0.3 * (k % 2))
	match k % 4:
		0:  # a stack of split logs
			t.paint(Color(0.42, 0.29, 0.19), BEAM)
			for q in 15:
				var row := q / 5
				t.tube([Vector3(-side * w * 0.1 + (q % 5 - 2) * 0.24 + (row % 2) * 0.1, 0.13 + row * 0.21, 0.1), Vector3(-side * w * 0.1 + (q % 5 - 2) * 0.24 + (row % 2) * 0.1, 0.13 + row * 0.21, 0.75)], [0.115, 0.115], 7)
			_wall(Vector3(-side * w * 0.1 - 0.65, 0, 0.05), Vector3(-side * w * 0.1 + 0.65, 0, 0.8), 0.75)
		1:
			_barrel(Vector3(-side * w * 0.42, 0, 0.45))
		2:  # boxes
			t.paint(RAW, PLANK, 0.5)
			t.box(Vector3(-side * w * 0.08, 0.35, 0.5), Vector3(0.8, 0.7, 0.7), 0.02)
			t.box(Vector3(-side * w * 0.08 + 0.1, 0.92, 0.48), Vector3(0.55, 0.44, 0.5), 0.02)
			_wall(Vector3(-side * w * 0.08 - 0.42, 0, 0.12), Vector3(-side * w * 0.08 + 0.42, 0, 0.87), 1.1)
	# one window far down each side, for the gaps between the houses
	t.xf = keep
	for s: float in [-1.0, 1.0]:
		var wing: Transform3D = _put(Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * (w * 0.5 + 0.02), 0, -deep * 0.72)))
		_window(0.0, 1.8, 0.95, 1.25, trim, 0.3)
		if h > 6.0:
			_window(0.0, 5.2, 0.9, 1.4, trim, 0.3)
		t.xf = wing


var _backs := 0


func _board(where: Vector3, w: float, h: float, words: String, back: Color, ink: Color, trim: Color, size := 0.0) -> void:
	t.paint(back, SIDING, 0.36)
	t.box(where, Vector3(w, h, 0.08), 0.02)
	t.paint(trim, BEAM)
	for s in [-1.0, 1.0]:
		_beam(where + Vector3(-w * 0.5, s * h * 0.5, 0.04), where + Vector3(w * 0.5, s * h * 0.5, 0.04), 0.09, 0.09)
		_beam(where + Vector3(s * w * 0.5, -h * 0.5, 0.04), where + Vector3(s * w * 0.5, h * 0.5, 0.04), 0.09, 0.09)
	_words(Transform3D(Basis.IDENTITY, where + Vector3(0, 0, 0.056)), words, size if size > 0.0 else h * 0.66, w * 0.9, ink)


# A board that hangs under the porch roof, turned to face along the street. It swings by itself.
func _hanging(x: float, y: float, words: String) -> void:
	var at: Transform3D = t.xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, y, WALK * 0.5))
	var keep := t
	t = Toy.new()
	t.paint(IRON, METAL, 0.5)
	for s in [-0.7, 0.7]:
		t.tube([Vector3(s, 0, 0), Vector3(s, -0.32, 0)], [0.018, 0.018], 5, false)
	_board(Vector3(0, -0.56, 0), 1.9, 0.46, words, Color(0.82, 0.74, 0.58), Color(0.2, 0.1, 0.07), DARK)
	_words(Transform3D(Basis(Vector3.UP, PI), Vector3(0, -0.56, -0.056)), words, 0.3, 1.7, Color(0.2, 0.1, 0.07))
	movers.append(["sign", at, t.mesh()])
	t = keep


func _house(at: Transform3D, w: float, wall: float, h: float, deep: float, color: Color, trim: Color, shape: String, words: String, wear: float, floors: int) -> void:
	var keep: Transform3D = _put(at)
	_body(w, wall, deep, color, wear)
	_false_front(w, h, color, trim, shape, wear)
	_deck(w)
	_porch(w, 3.35, _shade(trim, 0.9), trim, 3 if w < 10.0 else 4)
	var off := w * 0.27
	_door(0.0, DECK, 1.05, 2.25, _shade(trim, 0.7), trim)
	_window(-off, 1.75, 1.5, 1.6, trim, rng.randf_range(0.2, 0.9))
	_window(off, 1.75, 1.5, 1.6, trim, rng.randf_range(0.2, 0.9))
	if floors > 1:
		for k in 4:
			_window(lerpf(-w * 0.36, w * 0.36, k / 3.0), 5.4, 0.95, 1.7, trim, rng.randf_range(0.0, 0.8))
	if words != "":
		var y := (h + (3.6 if floors == 1 else 6.6)) * 0.5 - 0.15
		_board(Vector3(0, y, 0.07), minf(w * 0.78, words.length() * 1.05 + 0.6), 0.98, words, _shade(color, 1.18), Color(0.17, 0.1, 0.08), trim)
	_bench(w * 0.27)
	t.xf = keep


func _store(at: Transform3D, w: float) -> void:
	var color := Color(0.45, 0.52, 0.47)
	var trim := Color(0.83, 0.75, 0.6)
	var keep: Transform3D = _put(at)
	_body(w, 4.4, 13.0, color, 0.5)
	_false_front(w, 7.4, color, trim, "step", 0.5)
	_deck(w)
	_porch(w, 3.45, trim, trim, 4)
	_door(0, DECK, 1.7, 2.35, Color(0.4, 0.2, 0.13), trim, 0.6)
	for s in [-1.0, 1.0]:
		_window(s * 3.3, 1.75, 2.5, 1.8, trim, 0.8)
	_board(Vector3(0, 5.3, 0.07), 9.0, 1.1, "GENERAL STORE", Color(0.84, 0.77, 0.62), Color(0.28, 0.12, 0.08), Color(0.4, 0.2, 0.13), 0.74)
	_hanging(-3.6, 2.85, "DRY GOODS")
	# goods out on the boards
	_wall(Vector3(-3.7, 0, 0.1), Vector3(-1.7, 0, 0.85), DECK + 1.0)
	_wall(Vector3(2.0, 0, 0.3), Vector3(4.3, 0, 0.9), DECK + 0.6)
	for k in 5:
		_sack(Vector3(2.3 + k * 0.42, DECK, 0.55 + (k % 2) * 0.1), rng.randf())
	_barrel(Vector3(4.6, DECK, 1.0))
	_barrel(Vector3(4.7, DECK, 1.8))
	t.paint(RAW, PLANK, 0.5)
	t.box(Vector3(-2.2, DECK + 0.3, 0.5), Vector3(0.9, 0.6, 0.6), 0.02)
	t.box(Vector3(-3.2, DECK + 0.27, 0.5), Vector3(0.8, 0.54, 0.6), 0.02)
	t.box(Vector3(-2.6, DECK + 0.84, 0.5), Vector3(0.8, 0.48, 0.55), 0.02)
	t.xf = keep


func _saloon(at: Transform3D) -> void:
	var w := 14.0
	var color := Color(0.66, 0.27, 0.19)
	var trim := Color(0.87, 0.78, 0.6)
	var keep: Transform3D = _put(at)
	_body(w, 7.2, 15.0, color, 0.42)
	_false_front(w, 9.4, color, trim, "round", 0.42)
	_deck(w)
	_porch(w, 3.75, trim, trim, 5, true)
	# the balcony rail
	t.paint(trim, BEAM)
	var out := WALK - 0.12
	_sit(Vector3(-w * 0.5, 4.86, out), Vector3(w * 0.5, 4.86, out), true)
	_beam(Vector3(-w * 0.5, 4.78, out), Vector3(w * 0.5, 4.78, out), 0.1, 0.09)
	_beam(Vector3(-w * 0.5, 3.98, out), Vector3(w * 0.5, 3.98, out), 0.07, 0.07)
	for s in [-1.0, 1.0]:
		_beam(Vector3(s * w * 0.5, 4.78, 0), Vector3(s * w * 0.5, 4.78, out), 0.1, 0.09)
		_beam(Vector3(s * w * 0.5, 3.98, 0), Vector3(s * w * 0.5, 3.98, out), 0.07, 0.07)
	for k in 5:
		var x := lerpf(-w * 0.5, w * 0.5, k / 4.0)
		_beam(Vector3(x, 3.8, out), Vector3(x, 4.95, out), 0.14)
		t.ball(Vector3(x, 5.03, out), Vector3.ONE * 0.09, 8, 6)
	for k in 57:
		var x := lerpf(-w * 0.5, w * 0.5, k / 56.0)
		t.tube([Vector3(x, 3.98, out), Vector3(x, 4.2, out), Vector3(x, 4.36, out), Vector3(x, 4.55, out), Vector3(x, 4.76, out)], [0.022, 0.026, 0.045, 0.026, 0.022], 6, false)
	# swinging doors, with the light of the room between them
	t.paint(Color(0.75, 0.33, 0.1), LAMP, 0.0)
	t.box(Vector3(0, DECK + 1.2, 0.01), Vector3(1.9, 2.4, 0.05), 0.01)
	for s: float in [-1.0, 1.0]:
		var hinge: Transform3D = t.xf * Transform3D(Basis.IDENTITY, Vector3(s * 0.94, DECK + 1.15, 0.12))
		var outside := t
		t = Toy.new()
		t.paint(Color(0.42, 0.22, 0.13), BEAM)
		t.box(Vector3(-s * 0.06, 0, 0), Vector3(0.12, 1.25, 0.06), 0.015)
		t.box(Vector3(-s * 0.8, -0.06, 0), Vector3(0.12, 1.13, 0.06), 0.015)
		for y in [-0.56, 0.02, 0.5]:
			t.box(Vector3(-s * 0.43, y, 0), Vector3(0.7, 0.13, 0.055), 0.015)
		for k in 6:
			for y in [-0.44, 0.13]:
				t.box(Vector3(-s * 0.43, y + k * 0.068, 0), Vector3(0.64, 0.03, 0.05), 0.008)
		movers.append(["door" if s > 0.0 else "door left", hinge, t.mesh()])
		t = outside
	t.paint(trim, BEAM)
	for s in [-1.0, 1.0]:
		_beam(Vector3(s * 1.04, DECK, 0.1), Vector3(s * 1.04, DECK + 2.5, 0.1), 0.2, 0.16)
	_beam(Vector3(-1.25, DECK + 2.58, 0.13), Vector3(1.25, DECK + 2.58, 0.13), 0.26, 0.2)
	for s in [-1.0, 1.0]:
		_window(s * 2.9, 1.8, 1.8, 1.9, trim, 1.0)
		_window(s * 5.4, 1.8, 1.8, 1.9, trim, 0.9)
	for k in 5:
		if k == 2:
			_door(0, 3.8, 0.95, 2.1, Color(0.42, 0.22, 0.13), trim, 0.5)
		else:
			_window(lerpf(-5.6, 5.6, k / 4.0), 5.05, 1.0, 1.75, trim, 0.7 if k % 2 else 0.3)
	_board(Vector3(0, 7.75, 0.07), 9.4, 1.5, "SALOON", Color(0.87, 0.78, 0.6), Color(0.45, 0.09, 0.06), Color(0.72, 0.52, 0.24), 1.28)
	_hanging(4.3, 3.6, "WHISKEY")
	_bench(4.2)
	for s in [-1.0, 1.0]:
		_lantern(Vector3(s * 1.7, 3.1, 0.35))
	t.xf = keep


func _lantern(at: Vector3) -> void:
	t.paint(IRON, METAL, 0.3)
	t.tube([at + Vector3(0, 0.3, -0.3), at + Vector3(0, 0.34, 0), at + Vector3(0, 0.2, 0)], [0.018, 0.018, 0.018], 5, false)
	t.lathe_at(at, [Vector2(0.0, 0.24), Vector2(0.11, 0.16), Vector2(0.11, 0.15), Vector2(0.0, 0.15)], 8)
	t.lathe_at(at, [Vector2(0.0, -0.2), Vector2(0.09, -0.2), Vector2(0.09, -0.15), Vector2(0.0, -0.15)], 8)
	t.paint(Color(1.0, 0.62, 0.25), LAMP, 1.4)
	t.ball(at, Vector3(0.075, 0.13, 0.075), 8, 6)
	fires.append([t.xf * at, Color(1.0, 0.6, 0.28), 5.0])


func _smithy(at: Transform3D) -> void:
	var keep: Transform3D = _put(at)
	var w := 11.0
	_body(w, 3.6, 8.0, SHAKE, 0.9, 6.0)
	# an open shed in front, with the forge inside
	_slab(Vector3(-w * 0.5 - 0.4, 3.0, 2.6), Vector3(w * 0.5 + 0.4, 3.0, 2.6), Vector3(-w * 0.5 - 0.4, 4.5, -3.4), 0.12, SHAKE)
	_roof(Vector3(-w * 0.5, 0, -3.4), Vector3(w * 0.5, 0, 2.6), 3.7)
	_sit(Vector3(-w * 0.5, 3.12, 2.7), Vector3(w * 0.5, 3.12, 2.7))
	_wall(Vector3(-3.4, 0, -2.4), Vector3(-1.4, 0, -0.7), 1.2)
	_post(Vector3(0.2, 0, -0.2), 0.42, 0.98)
	_wall(Vector3(3.5, 0, 2.3), Vector3(5.8, 0, 2.85), 1.45)
	t.paint(RAW, BEAM)
	for k in 4:
		var x := lerpf(-w * 0.5, w * 0.5, k / 3.0)
		_post(Vector3(x, 0, 2.3), 0.12, 9.0)
		_beam(Vector3(x, 0, 2.3), Vector3(x, 3.0, 2.3), 0.22)
		_beam(Vector3(x, 2.2, 2.3), Vector3(x + 0.6 * (1 if k < 3 else -1), 2.95, 2.3), 0.1)
	_beam(Vector3(-w * 0.5, 2.95, 2.3), Vector3(w * 0.5, 2.95, 2.3), 0.2, 0.24)
	t.paint(Color(0.35, 0.3, 0.28))
	t.box(Vector3(-2.4, 0.5, -1.4), Vector3(1.8, 1.0, 1.3), 0.06)
	t.box(Vector3(-2.4, 2.9, -2.0), Vector3(1.0, 3.8, 0.8), 0.06)
	t.paint(Color(0.9, 0.2, 0.04), LAMP, 0.9)
	t.box(Vector3(-2.4, 1.02, -1.3), Vector3(0.9, 0.12, 0.6), 0.05)
	fires.append([t.xf * Vector3(-2.4, 1.7, -0.8), Color(1.0, 0.42, 0.14), 9.0])
	t.paint(DARK, BEAM)
	t.lathe_at(Vector3(0.2, 0, -0.2), [Vector2(0.34, 0), Vector2(0.31, 0.62), Vector2(0.0, 0.62)], 12)
	t.paint(IRON, METAL, 0.2)
	t.box(Vector3(0.2, 0.72, -0.2), Vector3(0.36, 0.18, 0.26), 0.03)
	t.box(Vector3(0.2, 0.9, -0.2), Vector3(0.75, 0.17, 0.24), 0.04)
	_wheel(Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(4.3, 0.72, 2.6)), 0.72)
	_wheel(Transform3D(Basis(Vector3.RIGHT, -0.24), Vector3(5.2, 0.6, 2.62)), 0.6)
	_board(Vector3(0, 3.55, 2.5), 5.6, 0.72, "BLACKSMITH", Color(0.5, 0.4, 0.3), Color(0.12, 0.08, 0.06), DARK, 0.5)
	t.xf = keep


func _livery(at: Transform3D) -> void:
	# a big barn: tall doors, a hay door over them and a beam to lift bales
	var keep: Transform3D = _put(at)
	var w := 13.0
	var h := 5.0
	var deep := 17.0
	var color := Color(0.5, 0.33, 0.24)
	t.paint(color, PLANK, 0.8)
	t.box(Vector3(0, h * 0.5, -deep * 0.5), Vector3(w, h, deep), 0.02)
	var knee := Vector2(w * 0.32, h + 2.7)
	var ridge := h + 4.1
	_wall(Vector3(-w * 0.5, 0, -deep), Vector3(w * 0.5, 0, 0.15), h + 1.6)
	_roof(Vector3(-w * 0.32, 0, -deep), Vector3(w * 0.32, 0, 0.4), ridge)
	_wall(Vector3(4.3, 0, 0.4), Vector3(5.6, 0, 2.4), 1.0)
	_sit(Vector3(0, ridge + 0.22, -deep), Vector3(0, ridge + 0.22, 0.4), true)
	for s in [-1.0, 1.0]:
		_sit(Vector3(s * knee.x, knee.y + 0.22, -deep), Vector3(s * knee.x, knee.y + 0.22, 0.4))
	for z: float in [0.0, -deep]:
		var i: int = t.v.size()
		t.paint(color, PLANK, 0.8)
		for p: Vector2 in [Vector2(-w * 0.5, h), Vector2(w * 0.5, h), knee, Vector2(0, ridge), Vector2(-knee.x, knee.y)]:
			t.point(Vector3(p.x, p.y, z), Vector3.BACK if z == 0.0 else Vector3.FORWARD)
		for k in 3:
			t.tri(i, i + 1 + k, i + 2 + k)
	for s in [-1.0, 1.0]:
		_slab(Vector3(s * (w * 0.5 + 0.35), h - 0.35, 0.6), Vector3(s * (w * 0.5 + 0.35), h - 0.35, -deep - 0.4), Vector3(s * knee.x, knee.y + 0.08, 0.6), 0.13, SHAKE)
		_slab(Vector3(s * (knee.x + 0.05), knee.y, 0.6), Vector3(s * (knee.x + 0.05), knee.y, -deep - 0.4), Vector3(0, ridge + 0.1, 0.6), 0.13, SHAKE)
	var trim := Color(0.74, 0.65, 0.5)
	t.paint(Color(0.05, 0.035, 0.03))
	t.box(Vector3(0, 1.9, 0.0), Vector3(3.8, 3.8, 0.05), 0.01)
	t.box(Vector3(0, h + 1.9, 0.0), Vector3(1.7, 1.8, 0.05), 0.01)
	for s in [-1.0, 1.0]:
		var open: Transform3D = _put(Transform3D(Basis.IDENTITY, Vector3(s * 2.95, 1.95, 0.12)))
		t.paint(_shade(color, 1.15), PLANK, 0.7)
		t.box(Vector3.ZERO, Vector3(2.0, 3.8, 0.08), 0.02)
		t.paint(trim, BEAM)
		for y in [-1.8, 0.0, 1.8]:
			_beam(Vector3(-1, y, 0.09), Vector3(1, y, 0.09), 0.09, 0.2)
		for y in [-1.7, 0.1]:
			_beam(Vector3(-0.9, y, 0.085), Vector3(0.9, y + 1.6, 0.085), 0.15, 0.06)
			_beam(Vector3(-0.9, y + 1.6, 0.085), Vector3(0.9, y, 0.085), 0.15, 0.06)
		t.xf = open
	# the back: one more pair of doors, shut, and a small hay door
	var rear: Transform3D = _put(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -deep - 0.02)))
	for s in [-1.0, 1.0]:
		t.paint(_shade(color, 0.85), PLANK, 0.7)
		t.box(Vector3(s * 1.03, 1.8, 0.05), Vector3(2.0, 3.6, 0.08), 0.02)
		t.paint(trim, BEAM)
		for y in [0.15, 1.8, 3.45]:
			_beam(Vector3(s * 1.03 - 1.0, y, 0.12), Vector3(s * 1.03 + 1.0, y, 0.12), 0.07, 0.18)
		_beam(Vector3(s * 1.03 - 0.9, 0.2, 0.115), Vector3(s * 1.03 + 0.9, 1.75, 0.115), 0.06, 0.15)
	t.paint(_shade(color, 0.8), PLANK, 0.7)
	t.box(Vector3(0, h + 1.8, 0.05), Vector3(1.4, 1.5, 0.08), 0.02)
	for s in [-1.0, 1.0]:
		_window(s * 4.6, 2.2, 1.0, 1.0, trim, 0.15)
	t.xf = rear
	for s: float in [-1.0, 1.0]:
		for z in [-5.0, -12.0]:
			var wing: Transform3D = _put(Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * (w * 0.5 + 0.02), 0, z)))
			_window(0.0, 2.6, 1.0, 1.0, trim, 0.15)
			t.xf = wing
	t.paint(DARK, BEAM)
	_beam(Vector3(0, ridge - 0.3, -0.5), Vector3(0, ridge - 0.3, 1.9), 0.2, 0.26)
	t.tube([Vector3(0, ridge - 0.4, 1.7), Vector3(0, h + 2.2, 1.7)], [0.025, 0.025], 5, false)
	_board(Vector3(0, h - 0.55, 0.1), 7.4, 1.0, "LIVERY STABLE", Color(0.8, 0.72, 0.56), Color(0.2, 0.12, 0.08), DARK, 0.66)
	for k in 6:
		t.paint(Color(0.74, 0.58, 0.28), HAY)
		t.box(Vector3(4.9 + (k % 2) * 0.15, 0.24 + (k / 3) * 0.48, 0.7 + (k % 3) * 0.55 + (k / 3) * 0.2), Vector3(1.05, 0.47, 0.52), 0.08)
	t.xf = keep


# ---------------------------------------------------------------- the end of the street

func _church(at: Transform3D) -> void:
	var keep: Transform3D = _put(at)
	var color := Color(0.88, 0.84, 0.76)
	var w := 9.0
	var deep := 17.0
	var h := 5.4
	_wall(Vector3(-w * 0.5, 0, -deep), Vector3(w * 0.5, 0, 0), h + 1.8)
	_roof(Vector3(-1.4, 0, -deep), Vector3(1.4, 0, 0), h + 4.4)
	_wall(Vector3(-1.6, 0, -0.6), Vector3(1.6, 0, 2.6), 13.1)
	_roof(Vector3(-0.8, 0, 0.2), Vector3(0.8, 0, 1.8), 19.0)
	_boards(Vector3(-1.7, 0, 2.6), Vector3(1.7, 0, 4.4), 0.44)
	_boards(Vector3(-1.4, 0, 4.4), Vector3(1.4, 0, 5.0), 0.22)
	_sit(Vector3(0, h + 4.82, -deep), Vector3(0, h + 4.82, -0.8), true)
	for s in [-1.0, 1.0]:
		for q in [0.3, 0.62]:
			_sit(Vector3(s * (w * 0.5 + 0.4) * (1.0 - q), lerpf(h - 0.4, h + 4.68, q) + 0.14, -deep), Vector3(s * (w * 0.5 + 0.4) * (1.0 - q), lerpf(h - 0.4, h + 4.68, q) + 0.14, 0.2))
	for q in 4:
		var turned: Transform3D = _put(Transform3D(Basis(Vector3.UP, q * PI * 0.5), Vector3(0, 0, 1.0)))
		_sit(Vector3(-1.85, 13.16, 1.85), Vector3(1.85, 13.16, 1.85))
		_sit(Vector3(-1.85, 10.6, 1.8), Vector3(1.85, 10.6, 1.8))
		t.xf = turned
	t.paint(color, SIDING, 0.3)
	t.box(Vector3(0, h * 0.5, -deep * 0.5), Vector3(w, h, deep), 0.02)
	var rise := 4.6
	for z: float in [0.0, -deep]:
		var i: int = t.v.size()
		for p: Vector2 in [Vector2(-w * 0.5, h), Vector2(w * 0.5, h), Vector2(0, h + rise)]:
			t.point(Vector3(p.x, p.y, z), Vector3.BACK if z == 0.0 else Vector3.FORWARD)
		t.tri(i, i + 1, i + 2)
	for s in [-1.0, 1.0]:
		_slab(Vector3(s * (w * 0.5 + 0.4), h - 0.4, 0.4), Vector3(s * (w * 0.5 + 0.4), h - 0.4, -deep - 0.4), Vector3(0, h + rise + 0.08, 0.4), 0.14, SHAKE)
	# the tower stands in front, with an open belfry
	t.paint(color, SIDING, 0.3)
	t.box(Vector3(0, 5.2, 1.0), Vector3(3.2, 10.4, 3.2), 0.02)
	t.paint(Color(0.93, 0.89, 0.8), BEAM)
	t.box(Vector3(0, 10.45, 1.0), Vector3(3.8, 0.24, 3.8), 0.04)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_beam(Vector3(sx * 1.35, 10.5, 1.0 + sz * 1.35), Vector3(sx * 1.35, 12.9, 1.0 + sz * 1.35), 0.34)
	t.box(Vector3(0, 13.0, 1.0), Vector3(3.7, 0.26, 3.7), 0.04)
	var hung: Transform3D = t.xf * Transform3D(Basis.IDENTITY, Vector3(0, 12.3, 1.0))
	var outside := t
	t = Toy.new()
	t.paint(Color(0.75, 0.52, 0.2), METAL, 0.2)
	t.lathe_at(Vector3(0, -1.0, 0), [Vector2(0.62, 0.0), Vector2(0.5, 0.2), Vector2(0.4, 0.62), Vector2(0.26, 0.85), Vector2(0.0, 0.92)], 16)
	t.tube([Vector3(0, -0.1, 0), Vector3(0, 0.02, 0)], [0.05, 0.05], 6)
	movers.append(["bell", hung, t.mesh()])
	t = outside
	t.paint(DARK, BEAM)
	_beam(Vector3(-1.3, 12.35, 1.0), Vector3(1.3, 12.35, 1.0), 0.14)
	t.paint(SHAKE, ROOF)
	var keep2: Transform3D = _put(Transform3D(Basis(Vector3.UP, PI / 4), Vector3(0, 13.1, 1.0)))
	t.lathe([Vector2(2.75, 0.0), Vector2(2.0, 0.7), Vector2(0.08, 6.6)], 4)
	t.xf = keep2
	t.paint(Color(0.93, 0.89, 0.8), BEAM)
	_beam(Vector3(0, 19.4, 1.0), Vector3(0, 21.4, 1.0), 0.13)
	_beam(Vector3(-0.55, 20.8, 1.0), Vector3(0.55, 20.8, 1.0), 0.13)
	t.xf = keep * at * Transform3D(Basis.IDENTITY, Vector3(0, 0, 2.62))
	_door(0, 0.5, 1.7, 2.8, Color(0.4, 0.2, 0.13), Color(0.93, 0.89, 0.8), 0.5)
	_window(0, 6.6, 1.1, 2.0, Color(0.93, 0.89, 0.8), 0.7)
	t.xf = keep * at
	for s: float in [-1.0, 1.0]:
		for z in [-3.4, -8.2, -13.0]:
			var wing: Transform3D = _put(Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * (w * 0.5 + 0.02), 0, z)))
			_window(0.0, 2.9, 1.0, 2.6, Color(0.93, 0.89, 0.8), 0.7)
			t.xf = wing
	var rear: Transform3D = _put(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -deep - 0.02)))
	_window(0.0, 5.6, 1.3, 1.9, Color(0.93, 0.89, 0.8), 0.8)
	_door(-2.6, 0.2, 1.0, 2.1, Color(0.4, 0.2, 0.13), Color(0.93, 0.89, 0.8), 0.4)
	t.box(Vector3(-2.6, 0.1, 0.5), Vector3(1.5, 0.2, 0.9), 0.02)
	t.xf = rear
	t.xf = keep * at * Transform3D(Basis.IDENTITY, Vector3(0, 0, 2.62))
	t.paint(RAW, PLANK, 0.5)
	t.box(Vector3(0, 0.22, 0.9), Vector3(3.4, 0.44, 1.8), 0.03)
	t.box(Vector3(0, 0.11, 2.0), Vector3(2.8, 0.22, 0.6), 0.03)
	t.xf = keep


func _water_tower(at: Vector3) -> void:
	var keep: Transform3D = _put(Transform3D(Basis(Vector3.UP, 0.3), at))
	t.paint(_shade(RAW, 0.8), BEAM)
	var top := 11.0
	_roof(Vector3(-2.6, 0, -2.6), Vector3(2.6, 0, 2.6), top + 6.2)
	for k in 8:
		var a0 := TAU * k / 8.0
		var a1 := TAU * (k + 1) / 8.0
		_sit(Vector3(cos(a0) * 3.35, top + 4.62, sin(a0) * 3.35), Vector3(cos(a1) * 3.35, top + 4.62, sin(a1) * 3.35))
		_sit(Vector3(cos(a0) * 1.9, top + 5.5, sin(a0) * 1.9), Vector3(cos(a1) * 1.9, top + 5.5, sin(a1) * 1.9), k == 0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_post(Vector3(sx * 2.95, 0, sz * 2.95), 0.3, 9.0)
			_beam(Vector3(sx * 3.1, 0, sz * 3.1), Vector3(sx * 2.0, top, sz * 2.0), 0.34)
	for level in 3:
		var y0 := 0.4 + level * 3.5
		var y1 := y0 + 3.4
		var r0 := lerpf(3.1, 2.0, y0 / top)
		var r1 := lerpf(3.1, 2.0, y1 / top)
		for k in 4:
			var b := _put(Transform3D(Basis(Vector3.UP, k * PI * 0.5), Vector3.ZERO))
			_beam(Vector3(-r0, y0, r0), Vector3(r1, y1, r1), 0.12, 0.18)
			_beam(Vector3(r0, y0, r0), Vector3(-r1, y1, r1), 0.12, 0.18)
			_beam(Vector3(-r1, y1, r1), Vector3(r1, y1, r1), 0.18, 0.24)
			t.xf = b
	t.paint(RAW, PLANK, 0.5)
	t.box(Vector3(0, top + 0.1, 0), Vector3(6.6, 0.24, 6.6), 0.04)
	t.paint(Color(0.55, 0.4, 0.29), PLANK, 0.7)
	t.lathe_at(Vector3(0, top + 0.2, 0), [Vector2(0.0, 0.0), Vector2(3.0, 0.0), Vector2(3.0, 0.0), Vector2(2.85, 4.4)], 28)
	t.paint(IRON, METAL, 0.9)
	for y: float in [0.5, 1.3, 2.3, 3.5]:
		t.lathe_at(Vector3(0, top + 0.2 + y, 0), [Vector2(3.0 - y * 0.034, -0.06), Vector2(3.05 - y * 0.034, -0.05), Vector2(3.05 - y * 0.034, 0.05), Vector2(3.0 - y * 0.034, 0.06)], 28)
	t.paint(SHAKE, ROOF)
	t.lathe_at(Vector3(0, top + 4.5, 0), [Vector2(3.35, -0.1), Vector2(3.4, 0.0), Vector2(0.1, 2.1), Vector2(0.0, 2.15)], 28)
	t.paint(IRON, METAL, 0.8)
	t.tube([Vector3(0, top + 0.3, 3.0), Vector3(0, top - 0.6, 3.9), Vector3(0, top - 3.0, 4.2)], [0.16, 0.16, 0.2], 8, false)
	t.xf = keep


func _depot(at: Transform3D) -> void:
	# it faces the rails; the town sees its back, with the name on that side too
	var keep: Transform3D = _put(at)
	var color := Color(0.72, 0.56, 0.33)
	var trim := Color(0.4, 0.2, 0.14)
	var w := 18.0
	var high := 0.42
	_wall(Vector3(-w * 0.5, 0, -6.0), Vector3(w * 0.5, 0, 0), 5.4)
	_roof(Vector3(-w * 0.5 - 1.4, 0, -8.0), Vector3(w * 0.5 + 1.4, 0, 2.2), 5.3)
	_boards(Vector3(-w * 0.5 - 4.0, 0, -0.3), Vector3(w * 0.5 + 4.0, 0, 4.3), high)
	for s in [-1.0, 1.0]:
		_boards(Vector3(s * (w * 0.5 + 4.0), 0, -0.3), Vector3(s * (w * 0.5 + 4.8), 0, 4.3), high * 0.5)
		t.paint(RAW, PLANK, 0.5)
		t.box(Vector3(s * (w * 0.5 + 4.4), high * 0.25, 2.0), Vector3(0.8, high * 0.5, 4.6), 0.03)
	t.paint(color, SIDING, 0.4)
	t.box(Vector3(0, 2.2, -3.0), Vector3(w, 4.4, 6.0), 0.02)
	for x: float in [-w * 0.5, w * 0.5]:
		var i: int = t.v.size()
		for p: Vector2 in [Vector2(0.0, 4.4), Vector2(-6.0, 4.4), Vector2(-3.0, 6.2)]:
			t.point(Vector3(x, p.y, p.x), Vector3(signf(x), 0, 0))
		t.tri(i, i + 1, i + 2)
	for s in [-1.0, 1.0]:
		_slab(Vector3(-w * 0.5 - 1.6, 3.65, -3.0 + s * 5.4), Vector3(w * 0.5 + 1.6, 3.65, -3.0 + s * 5.4), Vector3(-w * 0.5 - 1.6, 6.6, -3.0), 0.16, SHAKE)
		_sit(Vector3(-w * 0.5 - 1.5, 3.82, -3.0 + s * 5.3), Vector3(w * 0.5 + 1.5, 3.82, -3.0 + s * 5.3))
		_sit(Vector3(-w * 0.5 - 1.5, 5.25, -3.0 + s * 2.7), Vector3(w * 0.5 + 1.5, 5.25, -3.0 + s * 2.7))
		t.paint(trim, BEAM)
		for k in 7:
			var x := lerpf(-w * 0.5 + 0.2, w * 0.5 - 0.2, k / 6.0)
			_beam(Vector3(x, 2.8, -3.0 + s * 3.0), Vector3(x, 3.95, -3.0 + s * 4.7), 0.12)
	_sit(Vector3(-w * 0.5 - 1.5, 6.8, -3.0), Vector3(w * 0.5 + 1.5, 6.8, -3.0), true)
	t.paint(RAW, PLANK, 0.5)
	t.box(Vector3(0, high * 0.5, 2.0), Vector3(w + 8.0, high, 4.6), 0.03)
	_door(0, high, 1.3, 2.3, trim, trim)
	for x in [-6.0, -3.2, 3.2, 6.0]:
		_window(x, 2.1, 1.2, 1.6, trim, 0.7)
	_board(Vector3(0, 3.42, 0.09), 6.4, 0.72, "DRY FEATHER", Color(0.86, 0.79, 0.64), Color(0.18, 0.1, 0.08), trim, 0.5)
	_bench_at(Vector3(-4.6, high, 0.0))
	_bench_at(Vector3(4.6, high, 0.0))
	# barrels and a trunk or two waiting for the train
	_barrel(Vector3(8.2, high, 0.7))
	_barrel(Vector3(8.9, high, 0.9))
	t.paint(Color(0.4, 0.26, 0.17), BEAM)
	t.box(Vector3(-8.0, high + 0.32, 0.8), Vector3(1.2, 0.62, 0.7), 0.06)
	_wall(Vector3(-8.6, 0, 0.4), Vector3(-7.4, 0, 1.2), high + 0.65)
	var back: Transform3D = _put(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -6.0)))
	for x in [-6.0, -2.4, 2.4, 6.0]:
		_window(x, 2.1, 1.2, 1.6, trim, 0.7)
	_door(0, 0.1, 1.2, 2.3, trim, trim)
	_board(Vector3(0, 3.42, 0.09), 6.4, 0.72, "DRY FEATHER", Color(0.86, 0.79, 0.64), Color(0.18, 0.1, 0.08), trim, 0.5)
	t.xf = back
	t.xf = keep


func _bench_at(at: Vector3) -> void:
	var keep: Transform3D = _put(Transform3D(Basis.IDENTITY, at - Vector3(0, DECK, 0)))
	_bench(0.0)
	t.xf = keep


# How long the loop is.
static func rail_length() -> float:
	return 2.0 * (LOOP.size.x + LOOP.size.y) - 8.0 * BEND + TAU * BEND


# Where the track is, so far along it, and which way it goes there. It starts at the left end of the
# straight past the depot and runs toward the depot first.
static func rail_at(s: float) -> Array:
	s = fposmod(s, rail_length())
	var arc := PI * 0.5 * BEND
	var at := Vector2(LOOP.position.x + BEND, LOOP.position.y)
	var way := Vector2(1, 0)
	for k in 4:
		var line := (LOOP.size.x if k % 2 == 0 else LOOP.size.y) - 2.0 * BEND
		if s < line:
			at += way * s
			return [Vector3(at.x, 0, at.y), Vector3(way.x, 0, way.y)]
		s -= line
		at += way * line
		var turn := Vector2(-way.y, way.x)
		if s < arc:
			var a := s / BEND
			var p := at + way * sin(a) * BEND + turn * (1.0 - cos(a)) * BEND
			var d := way * cos(a) + turn * sin(a)
			return [Vector3(p.x, 0, p.y), Vector3(d.x, 0, d.y)]
		s -= arc
		at += (way + turn) * BEND
		way = turn
	return [Vector3(at.x, 0, at.y), Vector3(way.x, 0, way.y)]


# How far a place is from the middle of the track: less than nothing inside the loop.
static func rail_gap(p: Vector3) -> float:
	var q := (Vector2(p.x, p.z) - LOOP.get_center()).abs() - LOOP.size * 0.5 + Vector2.ONE * BEND
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - BEND


# The bed of the track, across it: so far from the middle, so high, how much gravel, how much sand.
# It is low between the rails, where the top of the wood shows, comes up to the rails, lies over the
# ends of the ties and runs out into the prairie.
const BED := [[0.0, 0.030, 0.9, 0.35], [0.36, 0.032, 0.9, 0.35], [0.62, 0.044, 1.0, 0.25], [GAUGE, 0.072, 1.0, 0.2], [0.87, 0.084, 1.0, 0.2],
	[1.04, 0.106, 1.0, 0.3], [1.25, 0.116, 1.0, 0.45], [1.5, 0.084, 0.85, 0.7], [1.82, 0.034, 0.5, 0.9], [2.3, 0.003, 0.0, 1.0]]


# One stretch of it, a row on either side of every tie. ties: how deep in sand each tie lies.
func _bed(from: float, to: float, ties: PackedFloat32Array, lumps: FastNoiseLite, r: RandomNumberGenerator) -> void:
	var b := Toy.new()
	var loose := Toy.new()
	var rows := ties.size() * 2 + 2
	var cols := BED.size() * 2 - 1
	var at := PackedVector3Array()
	var kind := PackedVector2Array()
	for j in rows:
		var tie := (j - 1) / 2
		var ends := j == 0 or j == rows - 1
		var q := rail_at(lerpf(from, to, j / (rows - 1) if ends else (tie + (0.31 if j % 2 == 1 else 0.69)) / ties.size()))
		var d: Vector3 = q[1]
		var out := Vector3(-d.z, 0, d.x)
		var deep := 0.0 if ends else ties[tie] * (1.0 if (tie + j) % 2 == 0 else 0.4)  # blown up against one side
		for i in cols:
			var side := signf(i - BED.size() + 1)
			var c: Array = BED[absi(i - BED.size() + 1)]
			var p: Vector3 = q[0] + out * side * float(c[0])
			var n := lumps.get_noise_2d(p.x, p.z)
			var high: float = c[1]
			if c[0] < GAUGE - 0.05:
				# sand drifts over the middle of some ties, but by the rails the wood always shows
				high = minf(high + deep * (1.0 - float(c[0]) / 0.62) + 0.022 * n, 0.2 if c[0] < 0.6 else 0.046)
			elif c[0] < 0.9:
				high = minf(high + 0.012 * n, 0.084)  # never up on the rails
			elif c[2] > 0.0:
				high += 0.045 * n + deep * 0.3
			else:
				p += out * side * 0.45 * n  # no straight edge
			p.y = lerpf(0.002, high, _off_road(p))
			at.append(p)
			kind.append(Vector2(float(c[2]) * _off_road(p), clampf(float(c[3]) + deep * 9.0 + 0.5 * n, 0.0, 1.0)))
	for j in rows:
		for i in cols:
			var k := j * cols + i
			var across := at[j * cols + mini(i + 1, cols - 1)] - at[j * cols + maxi(i - 1, 0)]
			var along := at[mini(j + 1, rows - 1) * cols + i] - at[maxi(j - 1, 0) * cols + i]
			if j == 0 or j == rows - 1:
				along.y = 0.0  # the next stretch carries on with the same light
			var up := along.cross(across)
			b.point(at[k], Vector3.UP if i == 0 or i == cols - 1 else up * signf(up.y), kind[k])  # at its edge it is lit like the land
	b._weave(0, rows, cols)
	beds.append(b.mesh())
	# small stones that have rolled off, and never one by a rail
	for k in int((to - from) * 4.5):
		var u := r.randf_range(0.0, 0.5) if r.randf() < 0.16 else r.randf_range(0.98, 2.7)
		var i := 0
		while i < BED.size() - 2 and float(BED[i + 1][0]) < u:
			i += 1
		var side := 1.0 if r.randf() < 0.5 else -1.0
		var v := r.randf() * (rows - 1)
		var j := mini(int(v), rows - 2)
		var col := BED.size() - 1 + int(side) * i
		var w := clampf(inverse_lerp(BED[i][0], BED[i + 1][0], u), 0.0, 1.0)
		var p := at[j * cols + col].lerp(at[j * cols + col + int(side)], w).lerp(at[(j + 1) * cols + col].lerp(at[(j + 1) * cols + col + int(side)], w), v - j)
		if u > 2.3:
			p += (at[j * cols + col + int(side)] - at[j * cols + col]).normalized() * (u - 2.3)
		p.y = maxf(p.y, 0.0)
		if _off_road(p) < 0.99 or floor_at(p.x, p.z).y > 0.5:
			continue
		_stone(loose, p, r.randf_range(0.022, 0.032 if u < 0.9 or p.y > 0.09 else 0.05), r)
	stones.append(loose.mesh())


# A flat little stone, seven points and no underside.
func _stone(b: RefCounted, p: Vector3, size: float, r: RandomNumberGenerator) -> void:
	var g := r.randf_range(0.20, 0.42)
	b.paint(Color(g, g * r.randf_range(0.80, 0.90), g * r.randf_range(0.62, 0.78)))
	var turn := r.randf() * TAU
	var first: int = b.v.size()
	var lean := Vector3(r.randf_range(-0.3, 0.3), 1.0, r.randf_range(-0.3, 0.3))
	b.point(p + lean * size * r.randf_range(0.55, 0.85), lean, Vector2(2.0, 0.0))
	for k in 6:
		var a := turn + TAU * k / 6.0
		var d := Vector3(cos(a), 0.0, sin(a) * 0.8)
		b.point(p + d * size * r.randf_range(0.85, 1.25) - Vector3(0, 0.012, 0), d + Vector3(0, 0.35, 0), Vector2(2.0, 0.0))
	for k in 6:
		b.tri(first, first + 1 + k, first + 1 + (k + 1) % 6)


# 1 along the track, 0 where a road goes over it: there the planks lie, and no gravel.
static func _off_road(p: Vector3) -> float:
	var free := 1.0
	for c in CROSSINGS:
		var o: Vector3 = p - c[0]
		if absf(o.z) < 4.0:
			free = minf(free, smoothstep(4.1, 5.3, absf(o.x)))
	return free


# Two rails all the way round the town, and the wire that follows them.
func _railway() -> void:
	var long := rail_length()
	var parts := 8
	var own := RandomNumberGenerator.new()  # its own, so that nothing else in the town moves
	own.seed = 1874
	var lumps := FastNoiseLite.new()
	lumps.seed = 74
	lumps.frequency = 0.45
	for part in parts:
		var from := long * part / parts
		var to := long * (part + 1) / parts
		t.paint(_shade(RAW, 0.62), BEAM)
		var n := int((to - from) / 0.92)
		var ties := PackedFloat32Array()
		for k in n:
			var q := rail_at(from + (k + 0.5) * (to - from) / n)
			# no two alike: a little deeper, a little askew, and now and then one nearly lost in sand
			var lost := own.randf()
			ties.append(0.0 if lost < 0.62 else (lost - 0.62) * 0.2)
			var lies := Basis.looking_at(q[1], Vector3.UP) * Basis(Vector3.UP, own.randfn() * 0.018) * Basis(Vector3.BACK, clampf(own.randfn() * 0.006, -0.012, 0.012))
			var keep: Transform3D = _put(Transform3D(lies, q[0] - Vector3(0, own.randf() * own.randf() * 0.028, 0)))
			t.box(Vector3(0, 0.02, 0), Vector3(2.5 + rng.randf() * 0.15, 0.14, 0.24), 0.02)
			t.xf = keep
		t.paint(Color(0.3, 0.25, 0.22), METAL, 0.6)
		for s in [-1.0, 1.0]:
			var path := []
			for k in 65:
				var q := rail_at(lerpf(from, to, k / 64.0))
				var d: Vector3 = q[1]
				path.append((q[0] as Vector3) + Vector3(-d.z, 0, d.x) * s * GAUGE + Vector3(0, 0.13, 0))
			t.tube(path, _all(65, 0.055), 4, false)
		_done()
		_bed(from, to, ties, lumps, own)
	for c in CROSSINGS:
		_crossing(c[0])
	_done()
	# poles just outside the loop, a wire on each end of their arms
	var poles := 28
	var last := []
	var wires := Toy.new()
	for k in poles + 1:
		var q := rail_at(long * (k % poles) / poles + 9.0)
		var d: Vector3 = q[1]
		var out := Vector3(d.z, 0, -d.x)
		var at: Vector3 = (q[0] as Vector3) + out * 5.2
		if k < poles:
			t.paint(_shade(RAW, 0.7), BEAM)
			t.tube([at + Vector3(0, -0.2, 0), at + Vector3(rng.randf_range(-0.12, 0.12), 7.2, 0)], [0.14, 0.1], 8)
			add_wild(at.x, at.z, 0.15, 7.2)
			_beam(at + Vector3(0, 6.7, 0) - out * 0.8, at + Vector3(0, 6.7, 0) + out * 0.8, 0.1, 0.12)
			_sit(at + Vector3(0, 6.8, 0) - out * 0.7, at + Vector3(0, 6.8, 0) + out * 0.7)
			perch_free.append(at + Vector3(0, 7.24, 0))
			if k % 7 == 6:
				_done()
		var ends := [at + Vector3(0, 6.82, 0) - out * 0.7, at + Vector3(0, 6.82, 0) + out * 0.7]
		if not last.is_empty():
			wires.paint(IRON, METAL, 0.2)
			for s in 2:
				var path := []
				for j in 9:
					var u := j / 8.0
					path.append((last[s] as Vector3).lerp(ends[s], u) - Vector3(0, sin(u * PI) * 0.75, 0))
				wires.tube(path, _all(9, 0.012), 4, false)
				for j in 8:
					_sit(path[j], path[j + 1])
		last = ends
	extras.append(wires.mesh())


# Planks between the rails where the road goes over, and a crossed sign on each side.
func _crossing(at: Vector3) -> void:
	t.paint(RAW, PLANK, 0.6)
	for z in [-1.35, -0.42, 0.0, 0.42, 1.35]:
		t.box(at + Vector3(0, 0.08, z), Vector3(8.0, 0.14, 0.40 if absf(z) < 1.0 else 0.9), 0.02)
	for s in [-1.0, 1.0]:
		var keep: Transform3D = _put(Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), at + Vector3(5.2 * s, 0, 3.4 * s)))
		_post(Vector3.ZERO, 0.12, 3.2)
		t.paint(Color(0.8, 0.76, 0.68), BEAM)
		_beam(Vector3(0, 0, 0), Vector3(0, 3.3, 0), 0.14)
		for tilt in [-0.5, 0.5]:
			var arm: Transform3D = _put(Transform3D(Basis(Vector3.BACK, tilt), Vector3(0, 2.85, 0.10 if tilt > 0.0 else 0.15)))
			t.paint(Color(0.85, 0.81, 0.73), SIDING, 0.3)
			t.box(Vector3.ZERO, Vector3(2.3, 0.36, 0.05), 0.01)
			_words(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.035)), "RAILROAD" if tilt > 0.0 else "CROSSING", 0.24, 1.9, Color(0.1, 0.08, 0.07))
			t.xf = arm
		t.xf = keep


# ---------------------------------------------------------------- out in the desert

const PATCH := 10.0

func add_wild(x: float, z: float, r: float, top: float) -> void:
	var one := PackedFloat32Array([x, z, r, top])
	for i in range(floori((x - r - 1.0) / PATCH), floori((x + r + 1.0) / PATCH) + 1):
		for j in range(floori((z - r - 1.0) / PATCH), floori((z + r + 1.0) / PATCH) + 1):
			var key := Vector2i(i, j)
			if not wild.has(key):
				wild[key] = []
			wild[key].append(one)


# Is something solid within r of here?
func wild_at(p: Vector3, r: float) -> bool:
	for i in range(floori((p.x - r) / PATCH), floori((p.x + r) / PATCH) + 1):
		for j in range(floori((p.z - r) / PATCH), floori((p.z + r) / PATCH) + 1):
			for q: PackedFloat32Array in wild.get(Vector2i(i, j), []):
				if Vector2(p.x - q[0], p.z - q[1]).length() < q[2] + r:
					return true
	return false


func _all(k: int, r: float) -> Array:
	var a := []
	a.resize(k)
	a.fill(r)
	return a


# A rail fence behind the livery, with one side open.
func _corral() -> void:
	var line := [Vector3(34.0, 0, -13.0), Vector3(34.0, 0, -33.0), Vector3(58.0, 0, -33.0), Vector3(58.0, 0, -6.0), Vector3(40.0, 0, -6.0)]
	for k in line.size() - 1:
		_fence(line[k], line[k + 1])


func _fence(a: Vector3, b: Vector3) -> void:
	var n := maxi(int(a.distance_to(b) / 2.7), 1)
	t.paint(_shade(RAW, 0.85), BEAM)
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		t.tube([p + Vector3(0, -0.1, 0), p + Vector3(rng.randf_range(-0.04, 0.04), 1.45, 0)], [0.09, 0.075], 7)
		if k < n:
			var q := a.lerp(b, float(k + 1) / n)
			for y in [0.5, 0.88, 1.26]:
				t.tube([p + Vector3(0, y + rng.randf_range(-0.04, 0.04), 0), q + Vector3(0, y + rng.randf_range(-0.04, 0.04), 0)], [0.055, 0.045], 6)
			_wall(p - Vector3(0.05, 0, 0.05), q + Vector3(0.05, 0, 0.05), 1.3)
			_sit(p + Vector3(0, 1.33, 0), q + Vector3(0, 1.33, 0))


# ---------------------------------------------------------------- on the street

func _rail(side: int, z: float) -> void:
	var keep: Transform3D = _put(Transform3D(Basis.IDENTITY, Vector3(side * (HALF - WALK - 1.0), 0, z)))
	t.paint(_shade(RAW, 0.85), BEAM)
	for dz in [-1.5, 1.5]:
		t.tube([Vector3(0, -0.1, dz), Vector3(0.02, 1.18, dz)], [0.085, 0.075], 8)
	_wall(Vector3(-0.08, 0, -1.7), Vector3(0.08, 0, 1.7), 1.1)
	_sit(Vector3(0, 1.12, -1.8), Vector3(0, 1.1, 1.8), true)
	t.tube([Vector3(0, 1.05, -1.95), Vector3(0.0, 1.02, 0), Vector3(0, 1.05, 1.95)], [0.065, 0.06, 0.065], 8)
	t.xf = keep


func _trough(side: int, z: float) -> void:
	var keep: Transform3D = _put(Transform3D(Basis.IDENTITY, Vector3(side * (HALF - WALK - 1.1), 0, z)))
	_wall(Vector3(-0.4, 0, -1.2), Vector3(0.4, 0, 1.2), 0.66)
	t.paint(_shade(RAW, 0.8), BEAM)
	for s in [-1.0, 1.0]:
		t.box(Vector3(s * 0.36, 0.36, 0), Vector3(0.07, 0.6, 2.4), 0.015)
		t.box(Vector3(0, 0.36, s * 1.2), Vector3(0.76, 0.62, 0.08), 0.015)
		t.box(Vector3(0, 0.08, s * 0.8), Vector3(0.95, 0.16, 0.14), 0.02)
	t.paint(Color(0.3, 0.32, 0.3), GLASS, 0.0)
	t.box(Vector3(0, 0.54, 0), Vector3(0.66, 0.02, 2.3), 0.005)
	t.xf = keep


func _barrel(at: Vector3) -> void:
	_post(at, 0.34, at.y + 0.9)
	t.paint(Color(0.48, 0.32, 0.2), BEAM)
	t.lathe_at(at, [Vector2(0.0, 0.0), Vector2(0.26, 0.0), Vector2(0.26, 0.0), Vector2(0.325, 0.28), Vector2(0.335, 0.45), Vector2(0.325, 0.62), Vector2(0.26, 0.9), Vector2(0.26, 0.9), Vector2(0.235, 0.86), Vector2(0.0, 0.86)], 16)
	t.paint(IRON, METAL, 0.8)
	for y: float in [0.1, 0.3, 0.6, 0.8]:
		var r := 0.268 + 0.07 * (1.0 - pow(absf(y - 0.45) / 0.45, 2.0))
		t.lathe_at(at, [Vector2(r - 0.01, y - 0.03), Vector2(r + 0.006, y - 0.025), Vector2(r + 0.006, y + 0.025), Vector2(r - 0.01, y + 0.03)], 16)


func _barrels(side: int, z: float, k: int) -> void:
	for i in k:
		_barrel(Vector3(side * (HALF - 0.6 - rng.randf() * 0.5), DECK if absf(z) > 1e6 else 0.0, z + i * 0.72 - 0.7))


func _sack(at: Vector3, k: float) -> void:
	t.paint(Color(0.72, 0.62, 0.45), LEATHER)
	t.ball(at + Vector3(0, 0.27, 0), Vector3(0.2 + k * 0.03, 0.3, 0.17), 12, 8)
	t.ball(at + Vector3(0.02, 0.58, 0), Vector3(0.07, 0.07, 0.05), 8, 6)


func _bench(x: float) -> void:
	_wall(Vector3(x - 0.85, 0, 0.3), Vector3(x + 0.85, 0, 0.78), DECK + 0.95)
	t.paint(_shade(RAW, 0.8), BEAM)
	t.box(Vector3(x, DECK + 0.46, 0.55), Vector3(1.7, 0.06, 0.4), 0.02)
	t.box(Vector3(x, DECK + 0.82, 0.36), Vector3(1.7, 0.28, 0.05), 0.02)
	for s in [-0.75, 0.75]:
		t.box(Vector3(x + s, DECK + 0.23, 0.55), Vector3(0.07, 0.46, 0.38), 0.015)
		t.box(Vector3(x + s, DECK + 0.72, 0.38), Vector3(0.07, 0.5, 0.06), 0.015)


# A spoked wheel facing along local Z.
func _wheel(at: Transform3D, r: float) -> void:
	var keep: Transform3D = _put(at)
	t.paint(Color(0.45, 0.3, 0.2), BEAM)
	var ring := []
	var fat := []
	for k in 25:
		ring.append(Vector3(cos(TAU * k / 24.0), sin(TAU * k / 24.0), 0) * r)
		fat.append(0.05)
	t.tube(ring, fat, 6, false, 0.7)
	for k in 12:
		var d := Vector3(cos(TAU * k / 12.0), sin(TAU * k / 12.0), 0)
		t.tube([d * 0.08, d * r], [0.03, 0.022], 6, false)
	t.tube([Vector3(0, 0, -0.14), Vector3(0, 0, 0.14)], [0.11, 0.09], 10)
	t.xf = keep


func _wagon(at: Transform3D) -> void:
	var keep: Transform3D = _put(at)
	_wall(Vector3(-0.95, 0, -1.75), Vector3(0.95, 0, 1.7), 1.6)
	_wall(Vector3(-0.1, 0, -4.0), Vector3(0.1, 0, -1.6), 0.7)
	_sit(Vector3(-0.6, 1.5, -1.5), Vector3(-0.6, 1.5, 1.5), true)
	t.paint(Color(0.42, 0.42, 0.34), BEAM)
	t.box(Vector3(0, 0.95, 0), Vector3(1.15, 0.08, 3.1), 0.02)
	for s in [-1.0, 1.0]:
		t.box(Vector3(s * 0.6, 1.2, 0), Vector3(0.06, 0.5, 3.1), 0.02)
		t.box(Vector3(0, 1.2, s * 1.53), Vector3(1.2, 0.5, 0.06), 0.02)
		_wheel(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(s * 0.86, 0.68, 1.0)), 0.66)
		_wheel(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(s * 0.86, 0.55, -1.0)), 0.53)
	t.paint(DARK, BEAM)
	t.box(Vector3(0, 1.62, -1.05), Vector3(1.1, 0.06, 0.42), 0.02)
	_beam(Vector3(0, 0.62, -1.2), Vector3(0, 0.45, -4.0), 0.09)
	for z in [1.0, -1.0]:
		_beam(Vector3(-0.8, 0.62, z), Vector3(0.8, 0.62, z), 0.1)
	for k in 4:
		_sack(Vector3(-0.3 + (k % 2) * 0.55, 0.98, -0.1 + (k / 2) * 0.6), rng.randf())
	t.paint(Color(0.74, 0.58, 0.28), HAY)
	t.box(Vector3(0.05, 1.25, 1.15), Vector3(0.95, 0.5, 0.5), 0.08)
	t.xf = keep
