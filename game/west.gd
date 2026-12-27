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

var t := Toy.new()
var signs := []  # [transform, words, height, colour, outline]
var fires := []  # where lamps and the forge burn: [place, colour, reach]
var rng := RandomNumberGenerator.new()


func build() -> void:
	rng.seed = 1873
	_street()
	_church(Transform3D(Basis.IDENTITY, Vector3(-3.5, 0, -128)))
	_water_tower(Vector3(17.5, 0, -47))
	_depot(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(30, 0, -150)))


func _front(side: int, z: float) -> Transform3D:
	var b := Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)) if side == LEFT else Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0))
	return Transform3D(b, Vector3(HALF * side, 0, z))


func _street() -> void:
	# left, where the late sun falls on the fronts
	_store(_front(LEFT, 5.0), 11.0)
	_saloon(_front(LEFT, -10.5))
	_house(_front(LEFT, -25.0), 8.4, 4.1, 6.6, 11.0, Color(0.55, 0.6, 0.55), Color(0.78, 0.7, 0.55), "peak", "MARSHAL", 0.5, 1)
	_house(_front(LEFT, -35.2), 7.0, 3.9, 6.0, 10.0, Color(0.68, 0.42, 0.3), Color(0.82, 0.73, 0.58), "flat", "BARBER", 0.55, 1)
	_house(_front(LEFT, -49.5), 13.0, 7.2, 9.6, 12.0, Color(0.74, 0.66, 0.48), Color(0.42, 0.24, 0.17), "step", "HOTEL", 0.45, 2)
	_house(_front(LEFT, -62.5), 8.6, 4.0, 6.4, 11.0, Color(0.5, 0.5, 0.44), Color(0.74, 0.68, 0.55), "round", "ASSAY", 0.6, 1)
	_house(_front(LEFT, -78.0), 10.0, 4.2, 7.2, 11.0, Color(0.7, 0.55, 0.36), Color(0.35, 0.24, 0.18), "step", "FEED", 0.6, 1)
	_house(_front(LEFT, -90.5), 8.0, 3.8, 5.8, 10.0, Color(0.6, 0.35, 0.28), Color(0.8, 0.72, 0.58), "flat", "", 0.5, 1)
	# right, dark against the sun, with gaps for the light to come through
	_smithy(_front(RIGHT, 1.0))
	_livery(_front(RIGHT, -19.0))
	_house(_front(RIGHT, -33.0), 8.2, 4.0, 6.8, 11.0, Color(0.56, 0.42, 0.32), Color(0.75, 0.66, 0.5), "round", "BANK", 0.45, 1)
	_house(_front(RIGHT, -59.5), 11.0, 7.0, 9.3, 12.0, Color(0.6, 0.52, 0.42), Color(0.4, 0.25, 0.18), "peak", "", 0.5, 2)
	_house(_front(RIGHT, -71.0), 8.0, 4.0, 6.3, 11.0, Color(0.52, 0.55, 0.5), Color(0.75, 0.68, 0.54), "flat", "", 0.55, 1)
	_house(_front(RIGHT, -88.0), 9.0, 4.1, 6.9, 11.0, Color(0.68, 0.5, 0.36), Color(0.36, 0.24, 0.18), "step", "", 0.55, 1)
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


# ---------------------------------------------------------------- small pieces

func _put(at: Transform3D) -> Transform3D:
	var keep := t.xf
	t.xf = keep * at
	return keep


func _beam(a: Vector3, b: Vector3, w: float, h := 0.0) -> void:
	var d := b - a
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	var keep := _put(Transform3D(Basis.looking_at(d.normalized(), up), (a + b) * 0.5))
	t.box(Vector3.ZERO, Vector3(w, h if h > 0.0 else w, d.length()), minf(w * 0.14, 0.02))
	t.xf = keep


func _shade(color: Color, k: float) -> Color:
	return Color(color.r * k, color.g * k, color.b * k)


func _window(x: float, y: float, w: float, h: float, trim: Color, lit: float, z := 0.0) -> void:
	var keep := _put(Transform3D(Basis.IDENTITY, Vector3(x, y, z)))
	t.paint(Color.WHITE, GLASS, lit)
	var k := t.v.size()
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
	var keep := _put(Transform3D(basis, (b + c) * 0.5))
	t.paint(color, mat)
	t.box(Vector3.ZERO, Vector3(a.distance_to(b), thick, a.distance_to(c)), 0.02)
	t.xf = keep


func _porch(w: float, y: float, color: Color, trim: Color, posts: int, flat_top := false, deep := WALK) -> void:
	var out := deep - 0.18
	var low := y - (0.0 if flat_top else 0.55)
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
		_beam(Vector3(x, 0, out), Vector3(x, low - 0.2, out), 0.17)
		t.box(Vector3(x, DECK + 0.55, out), Vector3(0.24, 0.05, 0.24), 0.015)
		t.box(Vector3(x, low - 0.42, out), Vector3(0.25, 0.06, 0.25), 0.015)
		for s in [-1.0, 1.0]:
			var ex: float = x + s * 0.55
			if absf(ex) < w * 0.5:
				_beam(Vector3(x, low - 0.85, out), Vector3(ex, low - 0.27, out), 0.08, 0.1)


func _deck(w: float, deep := WALK) -> void:
	t.paint(RAW, PLANK, 0.5)
	t.box(Vector3(0, DECK - 0.04, deep * 0.5), Vector3(w + 0.3, 0.09, deep), 0.02)
	t.paint(_shade(RAW, 0.62), BEAM)
	t.box(Vector3(0, DECK * 0.5 - 0.05, deep - 0.09), Vector3(w + 0.2, DECK - 0.06, 0.1), 0.02)
	t.box(Vector3(0, 0.1, deep + 0.2), Vector3(2.4, 0.16, 0.42), 0.02)


# The tall false front with its ledge on top. Returns where its top is.
func _false_front(w: float, h: float, color: Color, trim: Color, shape: String, wear: float) -> void:
	var z := 0.0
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
			var i := t.v.size()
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
	t.paint(trim, BEAM)
	_beam(Vector3(x0, y + 0.02, 0.14), Vector3(x1, y + 0.02, 0.14), 0.6, 0.1)
	_beam(Vector3(x0, y - 0.1, 0.09), Vector3(x1, y - 0.1, 0.09), 0.36, 0.15)
	_beam(Vector3(x0, y - 0.62, 0.03), Vector3(x1, y - 0.62, 0.03), 0.12, 0.1)
	var n := maxi(int((x1 - x0) / 0.62), 2)
	for k in n:
		var x := lerpf(x0 + 0.24, x1 - 0.24, float(k) / (n - 1))
		t.box(Vector3(x, y - 0.33, 0.12), Vector3(0.12, 0.34, 0.24), 0.02)


func _body(w: float, h: float, deep: float, color: Color, wear: float, behind := 0.2) -> void:
	t.paint(_shade(color, 0.9), SIDING, wear + 0.1)
	t.box(Vector3(0, h * 0.5, -deep * 0.5 - behind * 0.5), Vector3(w, h, deep), 0.02)
	var rise := w * 0.2
	for s in [-1.0, 1.0]:
		_slab(Vector3(s * (w * 0.5 + 0.35), h - 0.14, -deep - 0.5), Vector3(s * (w * 0.5 + 0.35), h - 0.14, -0.15), Vector3(0, h + rise, -deep - 0.5), 0.1, SHAKE)
	# the back gable
	var i := t.v.size()
	t.paint(_shade(color, 0.9), SIDING, wear + 0.1)
	for p: Vector3 in [Vector3(-w * 0.5, h, -deep - 0.1), Vector3(w * 0.5, h, -deep - 0.1), Vector3(0, h + rise, -deep - 0.1)]:
		t.point(p, Vector3.FORWARD)
	t.tri(i, i + 1, i + 2)
	# a stovepipe
	t.paint(IRON, METAL, 0.7)
	t.tube([Vector3(w * 0.2, h, -deep * 0.6), Vector3(w * 0.2, h + rise + 1.3, -deep * 0.6)], [0.13, 0.13], 8, false)
	t.tube([Vector3(w * 0.2, h + rise + 1.3, -deep * 0.6), Vector3(w * 0.2, h + rise + 1.42, -deep * 0.6)], [0.24, 0.05], 8, false)


func _board(where: Vector3, w: float, h: float, words: String, back: Color, ink: Color, trim: Color, size := 0.0) -> void:
	t.paint(back, SIDING, 0.36)
	t.box(where, Vector3(w, h, 0.08), 0.02)
	t.paint(trim, BEAM)
	for s in [-1.0, 1.0]:
		_beam(where + Vector3(-w * 0.5, s * h * 0.5, 0.04), where + Vector3(w * 0.5, s * h * 0.5, 0.04), 0.09, 0.09)
		_beam(where + Vector3(s * w * 0.5, -h * 0.5, 0.04), where + Vector3(s * w * 0.5, h * 0.5, 0.04), 0.09, 0.09)
	signs.append([t.xf * Transform3D(Basis.IDENTITY, where + Vector3(0, 0, 0.055)), words, size if size > 0.0 else h * 0.66, ink, w * 0.92])


# A board that hangs under the porch roof, turned to face along the street.
func _hanging(x: float, y: float, words: String, swing: float) -> void:
	var keep := _put(Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, swing), Vector3(x, y, WALK * 0.5)))
	t.paint(IRON, METAL, 0.5)
	for s in [-0.7, 0.7]:
		t.tube([Vector3(s, 0, 0), Vector3(s, -0.32, 0)], [0.018, 0.018], 5, false)
	_board(Vector3(0, -0.56, 0), 1.9, 0.46, words, Color(0.82, 0.74, 0.58), Color(0.2, 0.1, 0.07), DARK)
	var other := _put(Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	signs.append([t.xf * Transform3D(Basis.IDENTITY, Vector3(0, -0.56, 0.055)), words, 0.3, Color(0.2, 0.1, 0.07), 1.7])
	t.xf = other
	t.xf = keep


func _house(at: Transform3D, w: float, wall: float, h: float, deep: float, color: Color, trim: Color, shape: String, words: String, wear: float, floors: int) -> void:
	var keep := _put(at)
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
	var keep := _put(at)
	_body(w, 4.4, 13.0, color, 0.5)
	_false_front(w, 7.4, color, trim, "step", 0.5)
	_deck(w)
	_porch(w, 3.45, trim, trim, 4)
	_door(0, DECK, 1.7, 2.35, Color(0.4, 0.2, 0.13), trim, 0.6)
	for s in [-1.0, 1.0]:
		_window(s * 3.3, 1.75, 2.5, 1.8, trim, 0.8)
	_board(Vector3(0, 5.3, 0.07), 9.0, 1.1, "GENERAL STORE", Color(0.84, 0.77, 0.62), Color(0.28, 0.12, 0.08), Color(0.4, 0.2, 0.13), 0.74)
	_hanging(-3.6, 2.85, "DRY GOODS", 0.05)
	# goods out on the boards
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
	var keep := _put(at)
	_body(w, 7.2, 15.0, color, 0.42)
	_false_front(w, 9.4, color, trim, "round", 0.42)
	_deck(w)
	_porch(w, 3.75, trim, trim, 5, true)
	# the balcony rail
	t.paint(trim, BEAM)
	var out := WALK - 0.12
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
	for s in [-1.0, 1.0]:
		var open := _put(Transform3D(Basis(Vector3.UP, s * (0.5 if s > 0 else 0.22)), Vector3(s * 0.94, DECK + 1.15, 0.12)))
		t.paint(Color(0.42, 0.22, 0.13), BEAM)
		t.box(Vector3(-s * 0.06, 0, 0), Vector3(0.12, 1.25, 0.06), 0.015)
		t.box(Vector3(-s * 0.8, -0.06, 0), Vector3(0.12, 1.13, 0.06), 0.015)
		for y in [-0.56, 0.02, 0.5]:
			t.box(Vector3(-s * 0.43, y, 0), Vector3(0.7, 0.13, 0.055), 0.015)
		for k in 6:
			for y in [-0.44, 0.13]:
				t.box(Vector3(-s * 0.43, y + k * 0.068, 0), Vector3(0.64, 0.03, 0.05), 0.008)
		t.xf = open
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
	_hanging(4.3, 3.6, "WHISKEY", -0.09)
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
	var keep := _put(at)
	var w := 11.0
	_body(w, 3.6, 8.0, SHAKE, 0.9, 6.0)
	# an open shed in front, with the forge inside
	_slab(Vector3(-w * 0.5 - 0.4, 3.0, 2.6), Vector3(w * 0.5 + 0.4, 3.0, 2.6), Vector3(-w * 0.5 - 0.4, 4.5, -3.4), 0.12, SHAKE)
	t.paint(RAW, BEAM)
	for k in 4:
		var x := lerpf(-w * 0.5, w * 0.5, k / 3.0)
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
	var keep := _put(at)
	var w := 13.0
	var h := 5.0
	var deep := 17.0
	var color := Color(0.5, 0.33, 0.24)
	t.paint(color, PLANK, 0.8)
	t.box(Vector3(0, h * 0.5, -deep * 0.5), Vector3(w, h, deep), 0.02)
	var knee := Vector2(w * 0.32, h + 2.7)
	var ridge := h + 4.1
	for z: float in [0.0, -deep]:
		var i := t.v.size()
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
		var open := _put(Transform3D(Basis.IDENTITY, Vector3(s * 2.95, 1.95, 0.12)))
		t.paint(_shade(color, 1.15), PLANK, 0.7)
		t.box(Vector3.ZERO, Vector3(2.0, 3.8, 0.08), 0.02)
		t.paint(trim, BEAM)
		for y in [-1.8, 0.0, 1.8]:
			_beam(Vector3(-1, y, 0.09), Vector3(1, y, 0.09), 0.09, 0.2)
		for y in [-1.7, 0.1]:
			_beam(Vector3(-0.9, y, 0.085), Vector3(0.9, y + 1.6, 0.085), 0.15, 0.06)
			_beam(Vector3(-0.9, y + 1.6, 0.085), Vector3(0.9, y, 0.085), 0.15, 0.06)
		t.xf = open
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
	var keep := _put(at)
	var color := Color(0.88, 0.84, 0.76)
	var w := 9.0
	var deep := 17.0
	var h := 5.4
	t.paint(color, SIDING, 0.3)
	t.box(Vector3(0, h * 0.5, -deep * 0.5), Vector3(w, h, deep), 0.02)
	var rise := 4.6
	for z: float in [0.0, -deep]:
		var i := t.v.size()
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
	t.paint(Color(0.75, 0.52, 0.2), METAL, 0.2)
	t.lathe_at(Vector3(0, 11.3, 1.0), [Vector2(0.62, 0.0), Vector2(0.5, 0.2), Vector2(0.4, 0.62), Vector2(0.26, 0.85), Vector2(0.0, 0.92)], 16)
	t.paint(DARK, BEAM)
	_beam(Vector3(-1.3, 12.35, 1.0), Vector3(1.3, 12.35, 1.0), 0.14)
	t.paint(SHAKE, ROOF)
	var keep2 := _put(Transform3D(Basis(Vector3.UP, PI / 4), Vector3(0, 13.1, 1.0)))
	t.lathe([Vector2(2.75, 0.0), Vector2(2.0, 0.7), Vector2(0.08, 6.6)], 4)
	t.xf = keep2
	t.paint(Color(0.93, 0.89, 0.8), BEAM)
	_beam(Vector3(0, 19.4, 1.0), Vector3(0, 21.4, 1.0), 0.13)
	_beam(Vector3(-0.55, 20.8, 1.0), Vector3(0.55, 20.8, 1.0), 0.13)
	t.xf = keep * at * Transform3D(Basis.IDENTITY, Vector3(0, 0, 2.62))
	_door(0, 0.5, 1.7, 2.8, Color(0.4, 0.2, 0.13), Color(0.93, 0.89, 0.8), 0.5)
	_window(0, 6.6, 1.1, 2.0, Color(0.93, 0.89, 0.8), 0.7)
	t.paint(RAW, PLANK, 0.5)
	t.box(Vector3(0, 0.22, 0.9), Vector3(3.4, 0.44, 1.8), 0.03)
	t.box(Vector3(0, 0.11, 2.0), Vector3(2.8, 0.22, 0.6), 0.03)
	t.xf = keep


func _water_tower(at: Vector3) -> void:
	var keep := _put(Transform3D(Basis(Vector3.UP, 0.3), at))
	t.paint(_shade(RAW, 0.8), BEAM)
	var top := 11.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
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
	var keep := _put(at)
	var color := Color(0.72, 0.56, 0.33)
	var trim := Color(0.4, 0.2, 0.14)
	var w := 18.0
	t.paint(color, SIDING, 0.4)
	t.box(Vector3(0, 2.2, -3.0), Vector3(w, 4.4, 6.0), 0.02)
	for s in [-1.0, 1.0]:
		_slab(Vector3(-w * 0.5 - 1.6, 3.7, -3.0 + s * 5.4), Vector3(w * 0.5 + 1.6, 3.7, -3.0 + s * 5.4), Vector3(-w * 0.5 - 1.6, 7.0, -3.0), 0.16, SHAKE)
	t.paint(RAW, PLANK, 0.5)
	t.box(Vector3(0, 0.4, 2.0), Vector3(w + 8.0, 0.8, 4.6), 0.03)
	_door(0, 0.8, 1.3, 2.3, trim, trim)
	for x in [-6.0, -3.2, 3.2, 6.0]:
		_window(x, 2.3, 1.2, 1.6, trim, 0.7)
	_board(Vector3(0, 4.55, 2.45), 6.4, 0.9, "DRY FEATHER", Color(0.86, 0.79, 0.64), Color(0.18, 0.1, 0.08), trim, 0.62)
	t.xf = keep


# ---------------------------------------------------------------- on the street

func _rail(side: int, z: float) -> void:
	var keep := _put(Transform3D(Basis.IDENTITY, Vector3(side * (HALF - WALK - 1.0), 0, z)))
	t.paint(_shade(RAW, 0.85), BEAM)
	for dz in [-1.5, 1.5]:
		t.tube([Vector3(0, -0.1, dz), Vector3(0.02, 1.18, dz)], [0.085, 0.075], 8)
	t.tube([Vector3(0, 1.05, -1.95), Vector3(0.0, 1.02, 0), Vector3(0, 1.05, 1.95)], [0.065, 0.06, 0.065], 8)
	t.xf = keep


func _trough(side: int, z: float) -> void:
	var keep := _put(Transform3D(Basis.IDENTITY, Vector3(side * (HALF - WALK - 1.1), 0, z)))
	t.paint(_shade(RAW, 0.8), BEAM)
	for s in [-1.0, 1.0]:
		t.box(Vector3(s * 0.36, 0.36, 0), Vector3(0.07, 0.6, 2.4), 0.015)
		t.box(Vector3(0, 0.36, s * 1.2), Vector3(0.76, 0.62, 0.08), 0.015)
		t.box(Vector3(0, 0.08, s * 0.8), Vector3(0.95, 0.16, 0.14), 0.02)
	t.paint(Color(0.3, 0.32, 0.3), GLASS, 0.0)
	t.box(Vector3(0, 0.54, 0), Vector3(0.66, 0.02, 2.3), 0.005)
	t.xf = keep


func _barrel(at: Vector3) -> void:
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
	t.paint(_shade(RAW, 0.8), BEAM)
	t.box(Vector3(x, DECK + 0.46, 0.55), Vector3(1.7, 0.06, 0.4), 0.02)
	t.box(Vector3(x, DECK + 0.82, 0.36), Vector3(1.7, 0.28, 0.05), 0.02)
	for s in [-0.75, 0.75]:
		t.box(Vector3(x + s, DECK + 0.23, 0.55), Vector3(0.07, 0.46, 0.38), 0.015)
		t.box(Vector3(x + s, DECK + 0.72, 0.38), Vector3(0.07, 0.5, 0.06), 0.015)


# A spoked wheel facing along local Z.
func _wheel(at: Transform3D, r: float) -> void:
	var keep := _put(at)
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
	var keep := _put(at)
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
