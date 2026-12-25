extends RefCounted
## The Christmas village: cottages, Santa's workshop, lamps, candy canes, snowmen and presents.
## Everything is built once from the toy kit into one mesh, and this file keeps the list of where
## the lights, chimneys, roofs and perches are.

const Toy := preload("res://toy.gd")
const SNOW := Color(0.955, 0.965, 0.99)
const DARK := Color(0.24, 0.19, 0.2)
const OAK := Color(0.5, 0.34, 0.24)
const PINE_GREEN := Color(0.16, 0.36, 0.27)
const RED := Color(0.78, 0.15, 0.16)
const GOLD := Color(0.96, 0.74, 0.32)
const CREAM := Color(0.97, 0.92, 0.82)
const IRON := Color(0.2, 0.22, 0.27)

var t := Toy.new()  # what stands still
var rng := RandomNumberGenerator.new()
var height: Callable  # the land's height at x, z

var lanterns := []  # [where, colour, range, energy] of real lights
var halos := []  # [where, size, colour] soft glows round lamps and windows
var chimneys: Array[Vector3] = []
var perches: Array[Vector3] = []  # places made for landing on
var hooks := []  # where strings of lights are tied: [house, point]
var eave_lights := []  # lines of points along the gables for little lights
var solids := []  # [centre, yaw, half width, half depth, eave height, ridge height, ridge along x?]
var rounds := []  # [x, z, radius, top]
var shades := []  # [x, z, half size, yaw, reach, strength]


# One cottage. The door is on the front (+z). The ridge runs front to back, or side to side if turned.
class Home:
	var at := Vector3.ZERO
	var yaw := 0.0
	var wide := 12.0  # across the front
	var deep := 10.5
	var wall := 5.2  # up to the eaves
	var rise := 7.6
	var turned := false
	var walls := Color.WHITE
	var trim := OAK
	var door := RED
	var shutters := PINE_GREEN
	var tiles := Color(0.45, 0.25, 0.24)
	var curtains := Color(0.85, 0.2, 0.18)
	var beams := true
	var chimney := Vector2(0.5, -0.4)
	var eave := 1.35
	var over := 1.0
	var big := false

	func half_span() -> float:
		return (deep if turned else wide) * 0.5 + eave

	func half_run() -> float:
		return (wide if turned else deep) * 0.5 + over

	# The roof's height over the wall foot, at s across the slope and r along the ridge.
	func roof(s: float, r: float) -> float:
		var w := half_span()
		var a := (sqrt(s * s + 0.5) - 0.25) / (w + 0.05)
		var low := wall - rise * eave / w * 0.62
		var sag := 1.0 - 0.055 * (1.0 - pow(clampf(r / half_run(), -1.0, 1.0), 2.0))
		return low + (rise + wall - low) * pow(maxf(1.0 - a, 0.0), 1.16) * sag

	func point(s: float, r: float, lift := 0.0) -> Vector3:
		var y := roof(s, r) + lift
		return Vector3(r, y, -s) if turned else Vector3(s, y, r)


func build(land: Callable, spots: Array, workshop: Vector3) -> void:
	height = land
	rng.seed = 31
	var looks := [
		{"walls": Color(0.93, 0.86, 0.74), "door": RED, "shutters": Color(0.17, 0.4, 0.33), "tiles": Color(0.5, 0.24, 0.22), "wide": 12.0, "deep": 11.0},
		{"walls": Color(0.62, 0.74, 0.8), "door": Color(0.86, 0.6, 0.2), "shutters": Color(0.92, 0.9, 0.86), "tiles": Color(0.28, 0.32, 0.42), "wide": 14.5, "deep": 10.5, "turned": true, "beams": false, "rise": 6.8, "wall": 5.0},
		{"walls": Color(0.8, 0.45, 0.36), "door": Color(0.2, 0.38, 0.34), "shutters": Color(0.95, 0.88, 0.76), "tiles": Color(0.35, 0.24, 0.26), "wide": 11.0, "deep": 10.5, "beams": false, "rise": 8.2},
		{"walls": Color(0.95, 0.9, 0.82), "door": Color(0.2, 0.42, 0.62), "shutters": Color(0.24, 0.42, 0.6), "tiles": Color(0.42, 0.27, 0.24), "wide": 14.0, "deep": 11.0, "turned": true, "rise": 7.0},
		{"walls": Color(0.66, 0.77, 0.64), "door": RED, "shutters": Color(0.62, 0.2, 0.18), "tiles": Color(0.4, 0.26, 0.28), "wide": 11.5, "deep": 11.5, "beams": false, "rise": 8.0},
		{"walls": Color(0.95, 0.79, 0.6), "door": Color(0.25, 0.42, 0.3), "shutters": Color(0.7, 0.2, 0.2), "tiles": Color(0.46, 0.25, 0.22), "wide": 12.5, "deep": 11.0},
	]
	for k in spots.size():
		var h := Home.new()
		var look: Dictionary = looks[k % looks.size()]
		for key in look:
			h.set(key, look[key])
		var at: Vector3 = spots[k]
		h.at = Vector3(at.x, height.call(at.x, at.z) - 0.1, at.z)
		h.yaw = atan2(-at.x, -at.z) + [0.16, -0.1, 0.12, -0.14, 0.1, -0.12][k % 6]
		h.chimney = Vector2([0.5, -0.55, -0.5, 0.6, 0.5, -0.5][k % 6], [-0.35, 0.2, -0.3, 0.15, -0.35, 0.1][k % 6])
		_home(h, k)
	_workshop(workshop)


# ---------------------------------------------------------------- one cottage

func _frame(h: Home) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, h.yaw), h.at)


# A place on a wall: x along it, y up, z outward. face 0 front, 1 right, 2 back, 3 left.
func _on(h: Home, face: int, along: float, y: float) -> Transform3D:
	var far := (h.deep if face % 2 == 0 else h.wide) * 0.5
	var b := Basis(Vector3.UP, [0.0, PI * 0.5, PI, -PI * 0.5][face])
	return _frame(h) * Transform3D(b, b * Vector3(along, y, far))


func _home(h: Home, k: int) -> void:
	var f := _frame(h)
	_walls(h)
	_roof(h)
	_stone_foot(h)
	_door(h, 0.0 if not h.turned else -h.wide * 0.04)
	# windows: either side of the door, upstairs in the gable, and along the sides
	var y := h.wall * 0.5 + 0.15
	var spread := h.wide * 0.3
	_window(h, 0, -spread, y, 1.75, 2.1, true, k + 0.2)
	_window(h, 0, spread, y, 1.75, 2.1, true, k + 0.7)
	if not h.turned:
		_window(h, 0, 0.0, h.wall + h.rise * 0.27, 1.5, 1.9, true, k + 0.45)
		_window(h, 2, 0.0, h.wall + h.rise * 0.2, 1.5, 1.8, true, k + 0.6)
	else:
		_dormer(h, -h.wide * 0.24, k + 0.35)
		_dormer(h, h.wide * 0.24, k + 0.8)
		_window(h, 1, 0.0, h.wall + h.rise * 0.2, 1.4, 1.8, true, k + 0.4)
		_window(h, 3, 0.0, h.wall + h.rise * 0.2, 1.4, 1.8, true, k + 0.9)
	for face in [1, 3]:
		var w := (h.deep if not h.turned else h.deep)
		_window(h, face, -w * 0.22, y, 1.6, 2.0, false, k + 0.15 * face)
		_window(h, face, w * 0.22, y, 1.6, 2.0, false, k + 0.21 * face)
	_window(h, 2, -spread, y, 1.6, 2.0, false, k + 0.33)
	_window(h, 2, spread, y, 1.6, 2.0, false, k + 0.77)
	_chimney(h, h.chimney.x, h.chimney.y, 1.5, 3.0)
	_drifts(h)
	# a warm pool of light before the front windows
	var glow: Vector3 = f * Vector3(0, 2.6, h.deep * 0.5 + 3.2)
	lanterns.append([glow, Color(1.0, 0.62, 0.3), 15.0, 1.5])
	solids.append([h.at, h.yaw, h.wide * 0.5, h.deep * 0.5, h])
	shades.append([h.at.x, h.at.z, Vector2(h.wide, h.deep) * 0.5, h.yaw, 3.2, 1.0])


# How high the wall reaches at x along a face: up to the underside of the roof.
func _wall_top(h: Home, face: int, x: float) -> float:
	var gable := (face % 2 == 0) != h.turned
	if gable:
		return h.roof(x, 0.0) - 0.12
	return h.roof((h.deep if h.turned else h.wide) * 0.5, 0.0) - 0.05


func _walls(h: Home) -> void:
	for face in 4:
		var w := (h.wide if face % 2 == 0 else h.deep) * 0.5
		t.xf = _on(h, face, 0, 0)
		t.paint(h.walls, Toy.PLASTER)
		var nu := 14
		var nv := 7
		var first := t.v.size()
		for j in nv + 1:
			for i in nu + 1:
				var x := lerpf(-w, w, float(i) / nu)
				var top := _wall_top(h, face, x)
				var y := lerpf(-1.2, top, float(j) / nv)
				# darker right under the eaves and near the ground
				var under := smoothstep(0.0, 2.2, top - y) * 0.45 + 0.55
				t.col.a = under * (0.75 + 0.25 * smoothstep(0.0, 1.6, y))
				t.point(Vector3(x, y, 0.0), Vector3(0, 0, 1), Vector2(x + face * 31.0, y))
		t._weave(first, nv + 1, nu + 1)
		t.col.a = 1.0
		# corner posts, plinth beam and, for some, a timber frame
		t.paint(h.trim, Toy.WOOD)
		t.box(Vector3(w - 0.02, _wall_top(h, face, w) * 0.5 - 0.5, -0.02), Vector3(0.5, _wall_top(h, face, w) + 1.0, 0.5), 0.09)
		var gable := (face % 2 == 0) != h.turned
		if h.beams:
			t.box(Vector3(0, h.wall - 0.35, 0.02), Vector3(w * 2.0, 0.42, 0.26), 0.07)
			t.box(Vector3(0, 1.0, 0.02), Vector3(w * 2.0, 0.34, 0.24), 0.07)
			for s: float in [-1.0, 1.0]:
				t.box(Vector3(s * w * 0.32, h.wall * 0.5 + 0.3, 0.0), Vector3(0.32, h.wall - 1.4, 0.22), 0.06)
				var keep := t.xf
				if absf(w * 0.8) > 3.0:
					t.xf = keep * Transform3D(Basis(Vector3(0, 0, 1), s * 0.62), Vector3(s * w * 0.87, 1.9, 0.0))
					t.box(Vector3.ZERO, Vector3(0.28, 2.2, 0.2), 0.05)
				t.xf = keep
			if gable:
				var hi := h.wall + h.rise * 0.52
				t.box(Vector3(0, hi, 0.02), Vector3(w * 0.72, 0.34, 0.24), 0.07)
				for s: float in [-1.0, 1.0]:
					var keep := t.xf
					t.xf = keep * Transform3D(Basis(Vector3(0, 0, 1), s * 0.5), Vector3(s * w * 0.44, h.wall + h.rise * 0.16, 0.0))
					t.box(Vector3.ZERO, Vector3(0.28, h.rise * 0.33, 0.2), 0.05)
					t.xf = keep
		elif gable:
			t.box(Vector3(0, h.wall - 0.25, 0.04), Vector3(w * 2.0 + 0.2, 0.36, 0.3), 0.08)


func _stone_foot(h: Home) -> void:
	for face in 4:
		var w := (h.wide if face % 2 == 0 else h.deep) * 0.5
		t.xf = _on(h, face, 0, 0)
		var x := -w - 0.2
		while x < w:
			var s := rng.randf_range(0.7, 1.25)
			s = minf(s, w + 0.25 - x) if x + s > w - 0.2 else s
			var tone := rng.randf_range(0.5, 0.68)
			t.paint(Color(tone, tone * rng.randf_range(0.95, 1.0), tone * rng.randf_range(0.96, 1.08), 0.8), Toy.PAINT)
			t.box(Vector3(x + s * 0.5, 0.1 + rng.randf_range(-0.04, 0.04), 0.02), Vector3(s - 0.05, 1.25 + rng.randf_range(-0.1, 0.12), 0.5), 0.16)
			x += s


# The roof: tiles below, a thick soft blanket of snow above, carved boards along the gables, icicles.
func _roof(h: Home) -> void:
	t.xf = _frame(h)
	var w := h.half_span()
	var l := h.half_run()
	var uv := Vector2(w * 2.4, l * 2.0)
	t.paint(h.tiles, Toy.SHINGLE)
	var over := func(u: float, v: float) -> Vector3: return h.point(lerpf(-w, w, u), lerpf(-l, l, v))
	var under := func(u: float, v: float) -> Vector3: return h.point(lerpf(-w, w, u), lerpf(-l, l, v), -0.3)
	t.sheet(24, 4, over, _faces_down(over), Vector2(uv.y, uv.x))
	t.paint(h.trim.darkened(0.25), Toy.WOOD)
	t.col.a = 0.55
	t.sheet(24, 2, under, not _faces_down(under), Vector2(uv.y, uv.x))
	t.col.a = 1.0
	# snow
	t.paint(SNOW, Toy.SNOW)
	var seed_ := rng.randf() * 100.0
	var lump := func(u: float, v: float) -> float:
		return 0.9 + 0.16 * sin(u * 9.0 + seed_) * sin(v * 7.0 + seed_ * 1.7) + 0.1 * sin(v * 15.0 + u * 4.0 + seed_)
	var bed := func(u: float, v: float) -> Vector3:
		var uu := u * 2.0 - 1.0
		# the edge of the snow wanders a little
		var edge := w + 0.1 + 0.16 * sin(v * 11.0 + seed_ + signf(uu) * 2.0)
		return h.point(uu * edge, lerpf(-l - 0.12, l + 0.12, v), -0.04 - 0.1 * absf(uu))
	t.pillow(30, 14, bed, Vector3.UP, 0.95, 0.24, lump)
	# carved boards along both gable ends, following the curve of the roof
	for end in [-1.0, 1.0]:
		t.paint(CREAM, Toy.PAINT)
		var path := []
		var radii := []
		for i in 25:
			path.append(h.point(lerpf(-w - 0.02, w + 0.02, i / 24.0), end * (l + 0.03), -0.3))
			radii.append(0.3)
		var side := Vector3.UP
		t.tube(path, radii, 8, true, 0.42, side)
		# little scallops hanging from the board
		for i in 22:
			var s := lerpf(-w + 0.3, w - 0.3, i / 21.0)
			var p := h.point(s, end * (l + 0.05), -0.62)
			t.ball(p, Vector3(0.24, 0.2, 0.09), 8, 5)
		var line := []
		for i in 21:
			line.append(t.xf * h.point(lerpf(-w + 0.1, w - 0.1, i / 20.0), end * (l + 0.24), -0.42))
		eave_lights.append(line)
	# icicles under the eaves
	t.paint(Color(0.8, 0.9, 1.0), Toy.ICE)
	for s: float in [-1.0, 1.0]:
		var r := -l + 0.4
		while r < l - 0.3:
			var len_ := rng.randf_range(0.25, 0.95) * (0.6 + 0.4 * sin(r * 2.1 + seed_))
			var p := h.point(s * (w + 0.06), r, -0.18)
			var wd := 0.05 + len_ * 0.07
			var keep := t.xf
			t.xf = keep * Transform3D(Basis.IDENTITY, p)
			t.lathe([Vector2(0.004, -len_), Vector2(wd * 0.45, -len_ * 0.6), Vector2(wd * 0.62, -len_ * 0.55), Vector2(wd, -0.1), Vector2(wd * 1.3, 0.08)], 7)
			t.xf = keep
			r += rng.randf_range(0.28, 0.75)
	# the middle of the ridge is a fine place to sit
	for q in [-0.45, 0.45]:
		perches.append(t.xf * h.point(0.0, l * q, 0.95))
	hooks.append(t.xf * h.point(0.0, l + 0.1, 0.1))
	hooks.append(t.xf * h.point(-w * 0.96, 0.0, 0.0))
	hooks.append(t.xf * h.point(w * 0.96, 0.0, 0.0))


func _faces_down(fn: Callable) -> bool:
	var a: Vector3 = fn.call(0.7, 0.5)
	var b: Vector3 = fn.call(0.72, 0.5)
	var c: Vector3 = fn.call(0.7, 0.55)
	return (b - a).cross(c - a).y < 0.0


# ---------------------------------------------------------------- windows and doors

func _window(h: Home, face: int, along: float, y: float, w: float, tall: float, fancy: bool, seed_: float) -> void:
	t.xf = _on(h, face, along, y)
	_pane(w, tall, h.trim if h.beams else CREAM, h.curtains, seed_)
	if fancy:
		# shutters, folded back
		for s: float in [-1.0, 1.0]:
			t.paint(h.shutters, Toy.WOOD)
			var keep := t.xf
			t.xf = keep * Transform3D(Basis(Vector3.UP, s * 0.12), Vector3(s * (w * 0.5 + 0.55), 0, 0.12))
			t.box(Vector3.ZERO, Vector3(0.78, tall + 0.1, 0.12), 0.05)
			t.paint(h.shutters.lightened(0.12), Toy.WOOD)
			for q in [-0.25, 0.25]:
				t.box(Vector3(0, q * tall, 0.06), Vector3(0.52, tall * 0.36, 0.08), 0.04)
			t.xf = keep
		# a box of fir and berries under the window
		t.paint(h.trim, Toy.WOOD)
		t.box(Vector3(0, -tall * 0.5 - 0.42, 0.38), Vector3(w + 0.5, 0.4, 0.5), 0.07)
		for i in 9:
			var x := lerpf(-w * 0.5 - 0.1, w * 0.5 + 0.1, i / 8.0)
			_sprig(Vector3(x, -tall * 0.5 - 0.22, 0.4 + rng.randf_range(-0.08, 0.1)), Vector3(rng.randf_range(-0.5, 0.5), 0.8, rng.randf_range(0.1, 0.8)), 0.42)
		t.paint(RED, Toy.GLOSS)
		for i in 6:
			t.ball(Vector3(rng.randf_range(-w * 0.5, w * 0.5), -tall * 0.5 - 0.1 + rng.randf_range(0, 0.12), 0.55 + rng.randf_range(-0.05, 0.12)), Vector3.ONE * 0.075, 8, 6)
	var c: Vector3 = t.xf * Vector3(0, 0, 0.35)
	halos.append([c, 2.6 if fancy else 2.2, Color(1.0, 0.6, 0.28, 0.34)])


# Glass, frame, bars and a sill with snow on it, on the plane z = 0.
func _pane(w: float, tall: float, frame: Color, curtain: Color, seed_: float) -> void:
	t.paint(curtain, Toy.WINDOW, seed_)
	var first := t.v.size()
	for j in 2:
		for i in 2:
			t.point(Vector3((i - 0.5) * w, (j - 0.5) * tall, 0.07), Vector3(0, 0, 1), Vector2(i * 2.0 - 1.0, j * 2.0 - 1.0))
	t._weave(first, 2, 2)
	t.paint(frame, Toy.WOOD)
	var fr := 0.2
	for s: float in [-1.0, 1.0]:
		t.box(Vector3(s * w * 0.5, 0, 0.1), Vector3(fr, tall + fr * 2.0, 0.3), 0.06)
		t.box(Vector3(0, s * tall * 0.5, 0.1), Vector3(w + fr, fr, 0.28), 0.06)
	t.box(Vector3(0, 0, 0.1), Vector3(0.085, tall, 0.1), 0.03)
	t.box(Vector3(0, tall * 0.12, 0.1), Vector3(w, 0.085, 0.1), 0.03)
	t.box(Vector3(0, -tall * 0.5 - 0.14, 0.2), Vector3(w + 0.6, 0.16, 0.5), 0.06, true)
	t.paint(SNOW, Toy.SNOW)
	var wd := w * 0.5 + 0.24
	t.pillow(8, 3, func(u, v): return Vector3(lerpf(-wd, wd, u), -tall * 0.5 - 0.07, lerpf(0.12, 0.42, v)), Vector3.UP, 0.17, 0.05,
		func(u, _v): return 0.75 + 0.35 * sin(u * 5.0 + seed_ * 9.0))
	t.pillow(8, 2, func(u, v): return Vector3(lerpf(-wd, wd, u) * 0.9, tall * 0.5 + 0.2, lerpf(0.02, 0.24, v)), Vector3.UP, 0.12, 0.03)


# A short sprig of fir: a stem with soft needles either side.
func _sprig(at: Vector3, dir: Vector3, len_: float) -> void:
	var g := rng.randf_range(0.85, 1.2)
	t.paint(Color(0.14 * g, 0.34 * g, 0.25 * g), Toy.CLOTH)
	var d := dir.normalized() * len_
	t.plain = true
	t.tube([at, at + d * 0.45, at + d], [len_ * 0.2, len_ * 0.24, len_ * 0.05], 5, true)
	t.plain = false


func _door(h: Home, along: float) -> void:
	t.xf = _on(h, 0, along, 0.0)
	var w := 1.12
	var spring := 2.6
	# round-topped door of planks
	t.paint(h.door, Toy.WOOD)
	var fn := func(u: float, v: float) -> Vector3:
		var x := lerpf(-w, w, u)
		var top := spring + sqrt(maxf(w * w - x * x, 0.0))
		return Vector3(x, lerpf(0.2, top, v), 0.12 + 0.03 * absf(sin(u * PI * 5.0)))
	t.sheet(30, 6, fn, false, Vector2(4.0, 2.4))
	# its frame
	t.paint(CREAM if not h.beams else h.trim, Toy.WOOD)
	var arch := [Vector3(-w - 0.12, 0.1, 0.12), Vector3(-w - 0.12, spring * 0.5, 0.12)]
	for i in 13:
		var a := PI - PI * i / 12.0
		arch.append(Vector3(cos(a) * (w + 0.12), spring + sin(a) * (w + 0.12), 0.12))
	arch.append_array([Vector3(w + 0.12, spring * 0.5, 0.12), Vector3(w + 0.12, 0.1, 0.12)])
	var radii := []
	radii.resize(arch.size())
	radii.fill(0.2)
	t.tube(arch, radii, 8, true)
	# strap hinges and a brass knob
	t.paint(IRON, Toy.GLOSS)
	for y in [0.95, 2.3]:
		t.box(Vector3(-0.42, y, 0.17), Vector3(1.1, 0.12, 0.06), 0.028)
	t.paint(GOLD, Toy.GLOSS)
	t.ball(Vector3(w * 0.7, 1.55, 0.27), Vector3.ONE * 0.12, 12, 8)
	# a wreath with a bow
	wreath(Vector3(0, 2.55, 0.24), 0.52, 0.17)
	# a little window's worth of light over the door comes from the lantern beside it
	var side := w + 0.95
	_wall_lantern(Vector3(side, 2.95, 0.0))
	# steps
	t.paint(Color(0.6, 0.58, 0.62), Toy.STONE)
	t.box(Vector3(0, 0.02, 0.85), Vector3(3.3, 0.5, 1.7), 0.12, true)
	t.box(Vector3(0, -0.12, 1.75), Vector3(3.9, 0.42, 1.5), 0.12, true)
	t.paint(SNOW, Toy.SNOW)
	for s: float in [-1.0, 1.0]:
		t.pillow(5, 5, func(u, v): return Vector3(s * lerpf(0.95, 1.6, u), 0.25, lerpf(0.2, 1.65, v)), Vector3.UP, 0.2, 0.05)
	# the hood: a small curved roof on brackets, with its own snow
	var hw := 1.95
	var hood := func(u: float, v: float) -> Vector3:
		var x := lerpf(-hw, hw, u)
		return Vector3(x, spring + w + 0.52 + 0.75 * pow(cos(clampf(x / hw, -1.0, 1.0) * PI * 0.5), 1.0) - 0.02, lerpf(0.0, 1.75, v))
	t.paint(h.tiles, Toy.SHINGLE)
	t.sheet(16, 2, hood, true, Vector2(3.0, 4.0))
	t.paint(h.trim, Toy.WOOD)
	t.sheet(16, 2, func(u, v): return hood.call(u, v) - Vector3(0, 0.14, 0), false, Vector2(2.0, 3.0))
	var lip := []
	var lr := []
	for i in 17:
		lip.append(hood.call(i / 16.0, 1.0) - Vector3(0, 0.07, 0))
		lr.append(0.13)
	t.paint(CREAM, Toy.PAINT)
	t.tube(lip, lr, 7, true)
	for s: float in [-1.0, 1.0]:
		t.paint(h.trim, Toy.WOOD)
		t.tube([Vector3(s * (hw - 0.35), spring - 0.1, 0.05), Vector3(s * (hw - 0.35), spring + 0.45, 0.42), Vector3(s * (hw - 0.3), spring + w + 0.42, 1.45)], [0.11, 0.12, 0.1], 7, true)
	t.paint(SNOW, Toy.SNOW)
	t.pillow(14, 6, func(u, v): return hood.call(u, v) + Vector3((u - 0.5) * 0.12, 0.0, (v - 0.4) * 0.1), Vector3.UP, 0.42, 0.13)


func wreath(at: Vector3, r: float, fat: float, bow := true) -> void:
	for i in 18:
		var a := TAU * i / 18.0
		var p := at + Vector3(cos(a), sin(a), 0) * r
		for k in 2:
			_sprig(p, Vector3(-sin(a) + rng.randf_range(-0.5, 0.5) + cos(a) * (k * 1.2 - 0.6), cos(a) + rng.randf_range(-0.5, 0.5) + sin(a) * (k * 1.2 - 0.6), rng.randf_range(0.2, 0.9)), fat * 1.9)
	t.paint(RED, Toy.GLOSS)
	for i in 9:
		var a := TAU * i / 9.0 + 0.2
		t.ball(at + Vector3(cos(a) * r, sin(a) * r, fat * 0.95), Vector3.ONE * fat * 0.36, 7, 5)
	if bow:
		bow_at(at + Vector3(0, -r, fat * 1.2), r * 0.62, RED)


# A ribbon bow facing +z.
func bow_at(at: Vector3, size: float, color: Color) -> void:
	t.paint(color, Toy.CLOTH)
	for s: float in [-1.0, 1.0]:
		var loop := []
		var rr := []
		for i in 13:
			var a := TAU * i / 12.0
			loop.append(at + Vector3(s * (1.0 - cos(a)) * 0.5, sin(a) * 0.36 * (1.0 - cos(a)) * 0.6 + (1.0 - cos(a)) * 0.08, 0.06 * sin(a * 0.5)) * size)
			rr.append(size * 0.16)
		t.tube(loop, rr, 6, false, 0.35, Vector3(0, 0, 1))
		t.tube([at, at + Vector3(s * 0.28, -0.55, 0.05) * size, at + Vector3(s * 0.42, -1.1, 0.0) * size], [size * 0.09, size * 0.15, size * 0.17], 6, true, 0.3, Vector3(1, 0.2 * s, 0))
	t.ball(at, Vector3(0.17, 0.17, 0.15) * size, 10, 7)


func _wall_lantern(at: Vector3) -> void:
	t.paint(IRON, Toy.GLOSS)
	t.tube([at + Vector3(0, 0.55, 0), at + Vector3(0, 0.75, 0.25), at + Vector3(0, 0.62, 0.5), at + Vector3(0, 0.45, 0.5)], [0.05, 0.05, 0.05, 0.04], 6, true)
	var keep := t.xf
	t.xf = keep * Transform3D(Basis.IDENTITY, at + Vector3(0, 0, 0.5))
	lantern_head(0.42)
	t.xf = keep
	halos.append([t.xf * (at + Vector3(0, 0.05, 0.5)), 2.6, Color(1.0, 0.66, 0.32, 0.55)])


# Six panes of warm glass in an iron frame, about one unit tall times s.
func lantern_head(s: float) -> void:
	var a := s * 0.36
	t.paint(Color(1.0, 0.74, 0.38), Toy.BULB, 0.9)
	t.lathe([Vector2(a * 0.72, -0.42 * s), Vector2(a * 0.98, 0.32 * s)], 6)
	t.paint(Color(1.0, 0.86, 0.6), Toy.BULB, 2.0)
	t.ball(Vector3(0, -0.06 * s, 0), Vector3(a * 0.34, a * 0.6, a * 0.34), 8, 6)
	t.paint(IRON, Toy.GLOSS)
	for i in 6:
		var th := TAU * i / 6.0
		var d := Vector3(cos(th), 0, sin(th))
		t.tube([d * a * 0.74 + Vector3.UP * -0.44 * s, d * a * 1.02 + Vector3.UP * 0.34 * s], [0.035 * s, 0.035 * s], 5, true)
	t.lathe([Vector2(0.0, -0.56 * s), Vector2(a * 0.5, -0.52 * s), Vector2(a * 0.86, -0.46 * s), Vector2(a * 0.86, -0.4 * s), Vector2(a * 0.5, -0.4 * s)], 12)
	t.lathe([Vector2(a * 0.9, 0.3 * s), Vector2(a * 1.25, 0.32 * s), Vector2(a * 1.25, 0.36 * s), Vector2(a * 0.7, 0.52 * s), Vector2(a * 0.3, 0.62 * s), Vector2(0.0, 0.64 * s)], 12)


func _dormer(h: Home, along: float, seed_: float) -> void:
	# sits on the front slope: s < 0 faces the front when turned (z = -s)
	var s0 := -h.half_span() * 0.56
	var foot := h.roof(s0, along)
	var z := -s0
	t.xf = _frame(h) * Transform3D(Basis.IDENTITY, Vector3(along, foot, z))
	var w := 1.35
	var tall := 1.9
	# front and cheeks
	t.paint(h.walls, Toy.PLASTER)
	t.box(Vector3(0, tall * 0.5 - 0.4, -1.3), Vector3(w * 2.0, tall + 0.8, 2.9), 0.06)
	var top := func(u: float, lift: float, zz: float) -> Vector3:
		var x := lerpf(-w - 0.45, w + 0.45, u)
		return Vector3(x, tall - 0.22 + 1.25 * pow(maxf(1.0 - (sqrt(x * x + 0.08) - 0.1) / (w + 0.5), 0.0), 1.1) + lift, zz)
	# the small gable above the front
	t.sheet(12, 1, func(u, v): return Vector3(lerpf(-w, w, u), lerpf(tall - 0.3, (top.call(0.5 + (u - 0.5) * w / (w + 0.45), -0.08, 0) as Vector3).y, v), 0.15), false, Vector2(2, 1))
	t.paint(h.tiles, Toy.SHINGLE)
	t.sheet(14, 2, func(u, v): return top.call(u, 0.0, lerpf(-3.4, 0.55, v)), true, Vector2(3.0, 4.0))
	t.paint(h.trim, Toy.WOOD)
	t.sheet(14, 1, func(u, v): return top.call(u, -0.16, lerpf(-3.4, 0.55, v)), false, Vector2(3.0, 4.0))
	var lip := []
	var lr := []
	for i in 15:
		lip.append(top.call(i / 14.0, -0.09, 0.57))
		lr.append(0.14)
	t.paint(CREAM, Toy.PAINT)
	t.tube(lip, lr, 7, true)
	t.paint(SNOW, Toy.SNOW)
	t.pillow(12, 6, func(u, v): return top.call(u, -0.02, lerpf(-3.3, 0.62, v)), Vector3.UP, 0.5, 0.13)
	var keep := t.xf
	t.xf = keep * Transform3D(Basis.IDENTITY, Vector3(0, tall * 0.42, 0.16))
	_pane(1.35, 1.45, CREAM, h.curtains, seed_)
	halos.append([t.xf * Vector3(0, 0, 0.35), 2.0, Color(1.0, 0.6, 0.28, 0.32)])
	t.xf = keep


func _chimney(h: Home, a: float, b: float, w: float, tall: float) -> void:
	# a across the slope, b along the ridge, both -1 to 1
	var s := a * h.half_span()
	var r := b * h.half_run()
	var foot := h.point(s, r)
	t.xf = _frame(h) * Transform3D(Basis.IDENTITY, Vector3(foot.x, foot.y, foot.z))
	var top := h.wall + h.rise - foot.y + tall * 0.45
	t.paint(Color(0.66, 0.5, 0.46), Toy.STONE)
	t.box(Vector3(0, (top - 1.2) * 0.5, 0), Vector3(w, top + 1.2, w * 0.9), 0.12, true)
	t.box(Vector3(0, top - 0.05, 0), Vector3(w + 0.36, 0.42, w * 0.9 + 0.36), 0.12, true)
	t.paint(Color(0.62, 0.34, 0.27), Toy.PAINT)
	t.lathe([Vector2(0.4, top + 0.1), Vector2(0.44, top + 0.2), Vector2(0.36, top + 0.32), Vector2(0.32, top + 0.85), Vector2(0.4, top + 0.92), Vector2(0.4, top + 1.02), Vector2(0.28, top + 1.02), Vector2(0.26, top + 0.7)], 14)
	t.paint(SNOW, Toy.SNOW)
	var hw := w * 0.5 + 0.16
	t.pillow(7, 7, func(u, v): return Vector3(lerpf(-hw, hw, u), top + 0.14, lerpf(-hw, hw, v) * 0.92), Vector3.UP, 0.34, 0.1)
	# snow heaped against its uphill side
	t.ball(Vector3(-signf(a) * w * 0.55, 0.9 + absf(a) * 0.5, 0), Vector3(0.7, 0.6, w * 0.62), 12, 8)
	chimneys.append(t.xf * Vector3(0, top + 1.1, 0))


# Snow blown up against the walls, so the house sits in the land.
func _drifts(h: Home) -> void:
	t.paint(SNOW, Toy.SNOW)
	for face in 4:
		var w := (h.wide if face % 2 == 0 else h.deep) * 0.5
		var spots := [-1.0, -0.62, 0.62, 1.0] if face == 0 else [-1.0, -0.5, 0.05, 0.55, 1.0]
		for s: float in spots:
			t.xf = _on(h, face, s * w, -0.35)
			t.ball(Vector3(rng.randf_range(-0.3, 0.3), 0, 0.15), Vector3(rng.randf_range(1.7, 2.6), rng.randf_range(0.7, 1.15), rng.randf_range(0.9, 1.4)), 14, 7)


# ---------------------------------------------------------------- the workshop

func _workshop(at: Vector3) -> void:
	var h := Home.new()
	h.at = Vector3(at.x, height.call(at.x, at.z) - 0.1, at.z)
	h.yaw = 0.0
	h.wide = 17.0
	h.deep = 15.0
	h.wall = 7.2
	h.rise = 9.6
	h.eave = 1.7
	h.over = 1.5
	h.big = true
	h.walls = Color(0.78, 0.2, 0.18)
	h.trim = CREAM
	h.door = Color(0.18, 0.42, 0.33)
	h.shutters = Color(0.18, 0.42, 0.33)
	h.tiles = Color(0.3, 0.36, 0.36)
	h.curtains = Color(0.95, 0.82, 0.55)
	h.beams = true
	h.chimney = Vector2(-0.52, -0.3)
	_walls(h)
	_roof(h)
	_stone_foot(h)
	_big_doors(h)
	for s: float in [-1.0, 1.0]:
		_window(h, 0, s * 5.9, 3.6, 2.3, 2.9, true, 6.2 + s * 0.3)
		_window(h, 0, s * 2.9, 10.0, 1.7, 2.2, true, 7.4 + s * 0.2)
		for face in [1, 3]:
			_window(h, face, s * 3.8, 3.8, 2.1, 2.6, false, 8.0 + s * 0.27 + face * 0.1)
		_window(h, 2, s * 4.0, 3.8, 2.1, 2.6, false, 9.0 + s * 0.31)
	_round_window(h, 13.0)
	_chimney(h, h.chimney.x, h.chimney.y, 2.2, 4.0)
	_cupola(h)
	_drifts(h)
	_stable(h)
	lanterns.append([_frame(h) * Vector3(0, 4.0, 12.5), Color(1.0, 0.62, 0.3), 22.0, 2.4])
	solids.append([h.at, h.yaw, h.wide * 0.5, h.deep * 0.5, h])
	shades.append([h.at.x, h.at.z, Vector2(h.wide, h.deep) * 0.5, h.yaw, 4.0, 1.0])


# Tall double doors with candy-cane posts and a striped awning.
func _big_doors(h: Home) -> void:
	t.xf = _on(h, 0, 0.0, 0.0)
	var w := 2.1
	var spring := 3.7
	for s: float in [-1.0, 1.0]:
		t.paint(h.door, Toy.WOOD)
		t.sheet(16, 6, func(u, v):
			var x := lerpf(0.03, w, u) * s
			return Vector3(x, lerpf(0.15, spring + sqrt(maxf(w * w - x * x, 0.0)) * 0.75, v), 0.13 + 0.03 * absf(sin(u * PI * 4.0))), s < 0.0, Vector2(4.0, 2.2))
		t.paint(GOLD, Toy.GLOSS)
		t.tube([Vector3(s * 0.32, 1.7, 0.2), Vector3(s * 0.32, 1.85, 0.38), Vector3(s * 0.32, 2.35, 0.38), Vector3(s * 0.32, 2.5, 0.2)], [0.06, 0.06, 0.06, 0.06], 7, true)
		t.paint(IRON, Toy.GLOSS)
		for y in [1.0, 3.2]:
			t.box(Vector3(s * 1.4, y, 0.19), Vector3(1.3, 0.16, 0.07), 0.03)
		# candy-cane posts
		t.paint(Color.WHITE, Toy.CANDY)
		var x0 := s * (w + 0.95)
		t.tube([Vector3(x0, 0.0, 1.0), Vector3(x0, 5.4, 1.0)], [0.3, 0.3], 12, true)
		t.paint(GOLD, Toy.GLOSS)
		t.ball(Vector3(x0, 0.25, 1.0), Vector3(0.48, 0.34, 0.48), 14, 8)
		wreath_small(Vector3(s * 1.1, 3.4, 0.3))
	t.paint(CREAM, Toy.WOOD)
	var arch := [Vector3(-w - 0.15, 0.1, 0.12), Vector3(-w - 0.15, spring * 0.5, 0.12)]
	for i in 15:
		var a := PI - PI * i / 14.0
		arch.append(Vector3(cos(a) * (w + 0.15), spring + sin(a) * (w * 0.75 + 0.15), 0.12))
	arch.append_array([Vector3(w + 0.15, spring * 0.5, 0.12), Vector3(w + 0.15, 0.1, 0.12)])
	var radii := []
	radii.resize(arch.size())
	radii.fill(0.25)
	t.tube(arch, radii, 8, true)
	# the hood over the doors, thick with snow
	var hw := 4.0
	var hood := func(u: float, v: float) -> Vector3:
		var x := lerpf(-hw, hw, u)
		return Vector3(x, 5.5 + 1.15 * cos(clampf(x / hw, -1.0, 1.0) * PI * 0.5), lerpf(0.0, 1.9, v))
	t.paint(RED, Toy.PAINT)
	t.sheet(20, 2, hood, true)
	t.sheet(20, 2, func(u, v): return hood.call(u, v) - Vector3(0, 0.2, 0), false)
	var lip := []
	var lr := []
	for i in 21:
		lip.append(hood.call(i / 20.0, 1.0) - Vector3(0, 0.1, 0))
		lr.append(0.19)
	t.paint(Color.WHITE, Toy.CANDY)
	t.tube(lip, lr, 9, true)
	t.paint(SNOW, Toy.SNOW)
	t.pillow(18, 6, hood, Vector3.UP, 0.6, 0.16)
	t.paint(Color(0.6, 0.58, 0.62), Toy.STONE)
	t.box(Vector3(0, -0.05, 1.3), Vector3(7.4, 0.5, 2.7), 0.14, true)


func wreath_small(at: Vector3) -> void:
	wreath(at, 0.55, 0.19)


# A round window high in the gable, like a rose of coloured glass around warm light.
func _round_window(h: Home, y: float) -> void:
	t.xf = _on(h, 0, 0.0, y)
	var r := 1.15
	t.paint(Color(1.0, 0.72, 0.34), Toy.BULB, 0.15)
	t.sheet(24, 2, func(u, v): return Vector3(cos(TAU * u) * r * v, sin(TAU * u) * r * v, 0.08), false)
	t.paint(CREAM, Toy.PAINT)
	var ring := []
	var rr := []
	for i in 25:
		var a := TAU * i / 24.0
		ring.append(Vector3(cos(a) * r, sin(a) * r, 0.12))
		rr.append(0.19)
	t.tube(ring, rr, 8, false)
	for i in 3:
		var a := PI * i / 3.0 + PI / 6.0
		var d := Vector3(cos(a), sin(a), 0) * r
		t.tube([-d + Vector3(0, 0, 0.13), d + Vector3(0, 0, 0.13)], [0.055, 0.055], 6, false)
	t.ball(Vector3(0, 0, 0.14), Vector3(0.2, 0.2, 0.1), 12, 7)
	halos.append([t.xf * Vector3(0, 0, 0.4), 3.6, Color(1.0, 0.64, 0.3, 0.45)])


# A little open tower on the ridge with a golden bell, and a weather vane on top.
func _cupola(h: Home) -> void:
	var y := h.wall + h.rise
	t.xf = _frame(h) * Transform3D(Basis.IDENTITY, Vector3(0, y - 0.4, 1.5))
	t.paint(CREAM, Toy.WOOD)
	t.box(Vector3(0, 0.6, 0), Vector3(2.7, 2.0, 2.7), 0.12, true)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			t.box(Vector3(sx * 1.08, 2.5, sz * 1.08), Vector3(0.28, 2.2, 0.28), 0.07)
	t.box(Vector3(0, 3.65, 0), Vector3(2.8, 0.26, 2.8), 0.1, true)
	t.paint(GOLD, Toy.GLOSS)
	t.lathe([Vector2(0.0, 2.05), Vector2(0.1, 2.1), Vector2(0.12, 2.2), Vector2(0.03, 2.24), Vector2(0.62, 2.24), Vector2(0.66, 2.32), Vector2(0.5, 2.55), Vector2(0.42, 2.95), Vector2(0.26, 3.2), Vector2(0.0, 3.28)], 20)
	t.paint(h.tiles, Toy.SHINGLE)
	var roof := [Vector2(1.95, 3.72), Vector2(1.5, 4.05), Vector2(1.0, 4.65), Vector2(0.55, 5.5), Vector2(0.16, 6.3), Vector2(0.0, 6.4)]
	t.lathe(roof, 24)
	t.paint(SNOW, Toy.SNOW)
	t.lathe([Vector2(1.9, 3.72), Vector2(2.13, 3.8), Vector2(2.16, 3.95), Vector2(1.95, 4.12), Vector2(1.55, 4.38), Vector2(1.1, 4.95), Vector2(0.66, 5.75), Vector2(0.34, 6.25), Vector2(0.0, 6.42)], 28,
		func(a: float, _q: float) -> float: return 1.0 + 0.035 * sin(a * 5.0) + 0.02 * sin(a * 9.0 + 1.0))
	t.paint(IRON, Toy.GLOSS)
	t.tube([Vector3(0, 6.2, 0), Vector3(0, 8.0, 0)], [0.07, 0.05], 7, true)
	t.tube([Vector3(-0.9, 7.3, 0), Vector3(0.9, 7.3, 0)], [0.045, 0.045], 6, true)
	t.paint(GOLD, Toy.GLOSS)
	t.ball(Vector3(0, 6.75, 0), Vector3.ONE * 0.22, 14, 9)
	star(Transform3D(Basis.IDENTITY, Vector3(0, 8.35, 0)), 0.55, 0.16)
	perches.append(t.xf * Vector3(0, 8.95, 0))
	hooks.append(t.xf * Vector3(0, 3.6, 1.3))
	rounds.append([(t.xf * Vector3.ZERO).x, (t.xf * Vector3.ZERO).z, 1.0, (t.xf * Vector3(0, 8.95, 0)).y])
	halos.append([t.xf * Vector3(0, 2.7, 0), 3.0, Color(1.0, 0.7, 0.35, 0.3)])


# A plump five-pointed star with folded faces, standing upright, facing +z and -z.
func star(where: Transform3D, r: float, fat: float, into: RefCounted = null) -> void:
	var k: Toy = into if into else t
	var keep := k.xf
	k.xf = keep * where
	var rim := []
	for i in 10:
		var a := PI * 0.5 + TAU * i / 10.0
		rim.append(Vector3(cos(a), sin(a), 0) * (r if i % 2 == 0 else r * 0.47))
	for side in [-1.0, 1.0]:
		var top := Vector3(0, 0, fat * side)
		for i in 10:
			var a: Vector3 = rim[i]
			var b: Vector3 = rim[(i + 1) % 10]
			var nn := (b - a).cross(top - a).normalized()
			if nn.z * side < 0.0:
				nn = -nn
			k.tri(k.point(a, nn), k.point(b, nn), k.point(top, nn))
	k.xf = keep


# An open stable leaning on the workshop's east side, with hay for the reindeer.
func _stable(h: Home) -> void:
	var f := _frame(h) * Transform3D(Basis.IDENTITY, Vector3(h.wide * 0.5, 0, 0.5))
	t.xf = f
	var w := 8.0
	var d := 11.0
	t.paint(OAK, Toy.WOOD)
	for z in [-d * 0.5, 0.0, d * 0.5]:
		t.box(Vector3(w - 0.4, 2.1, z), Vector3(0.45, 5.0, 0.45), 0.1)
		t.tube([Vector3(w - 0.4, 3.2, z), Vector3(w - 1.7, 4.55, z)], [0.14, 0.14], 7, true)
	t.box(Vector3(w - 0.4, 4.35, 0), Vector3(0.4, 0.4, d + 0.5), 0.1)
	t.box(Vector3(w * 0.5, 1.5, -d * 0.5), Vector3(w - 0.6, 0.24, 0.2), 0.07)
	t.box(Vector3(w * 0.5, 2.5, -d * 0.5), Vector3(w - 0.6, 0.24, 0.2), 0.07)
	var slope := func(u: float, v: float) -> Vector3:
		return Vector3(lerpf(-0.2, w + 0.7, u), lerpf(6.1, 4.55, u) - 0.18 * sin(u * PI), lerpf(-d * 0.5 - 0.8, d * 0.5 + 0.8, v))
	t.paint(h.tiles, Toy.SHINGLE)
	t.sheet(10, 4, slope, true, Vector2(9.0, 12.0))
	t.paint(OAK.darkened(0.3), Toy.WOOD)
	t.col.a = 0.6
	t.sheet(10, 2, func(u, v): return slope.call(u, v) - Vector3(0, 0.2, 0), false, Vector2(9.0, 12.0))
	t.col.a = 1.0
	var lip := []
	var lr := []
	for i in 9:
		lip.append(slope.call(1.0, i / 8.0) - Vector3(0, 0.1, 0))
		lr.append(0.17)
	t.paint(CREAM, Toy.PAINT)
	t.tube(lip, lr, 7, true)
	t.paint(SNOW, Toy.SNOW)
	t.pillow(12, 14, slope, Vector3.UP, 0.75, 0.2, func(u, v): return 0.9 + 0.15 * sin(v * 9.0 + u * 5.0))
	perches.append(f * Vector3(w * 0.5, 6.0, 0.0))
	# hay
	t.paint(Color(0.86, 0.68, 0.36), Toy.CLOTH)
	for q in [Vector3(1.6, 0.35, -3.2), Vector3(3.2, 0.25, -3.9), Vector3(1.4, 0.3, 2.6)]:
		t.ball(q, Vector3(1.5, 0.75, 1.2), 14, 8)
		for i in 26:
			var a := rng.randf() * TAU
			var u := rng.randf()
			var p: Vector3 = q + Vector3(cos(a) * 1.35 * u, 0.7 * sqrt(1.0 - u * u * 0.9), sin(a) * 1.1 * u)
			t.tube([p, p + Vector3(cos(a) * 0.4, rng.randf_range(0.05, 0.35), sin(a) * 0.4)], [0.028, 0.012], 4, false)
	t.paint(OAK, Toy.WOOD)
	t.box(Vector3(5.8, 0.55, -3.8), Vector3(2.6, 0.75, 1.1), 0.12)
	t.paint(Color(0.86, 0.68, 0.36), Toy.CLOTH)
	t.ball(Vector3(5.8, 0.9, -3.8), Vector3(1.15, 0.35, 0.45), 14, 8)
	t.xf = f
	_hang_lantern(Vector3(w - 1.4, 3.55, d * 0.25))
	lanterns.append([f * Vector3(w * 0.55, 3.2, 1.0), Color(1.0, 0.64, 0.32), 13.0, 1.5])
	shades.append([(f * Vector3(w * 0.5, 0, 0)).x, (f * Vector3(w * 0.5, 0, 0)).z, Vector2(w, d) * 0.45, h.yaw, 2.0, 0.55])


func _hang_lantern(at: Vector3) -> void:
	t.paint(IRON, Toy.GLOSS)
	t.tube([at + Vector3(0, 0.35, 0), at + Vector3(0, 1.1, 0)], [0.03, 0.03], 5, true)
	var keep := t.xf
	t.xf = keep * Transform3D(Basis.IDENTITY, at)
	lantern_head(0.7)
	t.xf = keep
	halos.append([t.xf * at, 3.0, Color(1.0, 0.66, 0.32, 0.5)])


# ---------------------------------------------------------------- strings of lights

var bulbs := []  # [where, colour number, on the big tree?, size]


# A wire that hangs between two points, with a bulb every step or so.
func string(a: Vector3, b: Vector3, sag: float, gap := 1.35) -> void:
	t.xf = Transform3D.IDENTITY
	var n := 18
	var line := []
	var radii := []
	for i in n + 1:
		var s := float(i) / n
		line.append(a.lerp(b, s) - Vector3.UP * sag * 4.0 * s * (1.0 - s))
		radii.append(0.04)
	t.paint(Color(0.12, 0.2, 0.17), Toy.PAINT)
	t.tube(line, radii, 5, false)
	var run := gap * 0.6
	var count := bulbs.size()
	for i in n:
		var d: float = line[i].distance_to(line[i + 1])
		while run < d:
			var p: Vector3 = (line[i] as Vector3).lerp(line[i + 1], run / d)
			bulbs.append([p, (count + bulbs.size()) % 5, 0.0, 1.0])
			run += gap
		run -= d


# Little warm lights along the carved boards of every roof.
func eaves() -> void:
	for line: Array in eave_lights:
		for i in range(1, line.size() - 1):
			bulbs.append([line[i], 10 if int(line[0].x * 3.0) % 2 == 0 else i % 5, 0.0, 0.7])


static func bulb_mesh() -> ArrayMesh:
	var k := Toy.new()
	k.col = Color(0, 0, 0)
	k.lathe([Vector2(0.0, 0.05), Vector2(0.055, 0.04), Vector2(0.06, -0.06), Vector2(0.05, -0.08)], 7)
	k.col = Color(1, 1, 1)
	k.lathe([Vector2(0.0, -0.36), Vector2(0.045, -0.34), Vector2(0.09, -0.27), Vector2(0.112, -0.19), Vector2(0.095, -0.12), Vector2(0.05, -0.07)], 9)
	return k.mesh()


# ---------------------------------------------------------------- along the paths

func _stand(x: float, z: float, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, height.call(x, z), z))


func lamp(x: float, z: float, yaw: float) -> void:
	t.xf = _stand(x, z, yaw)
	var top := 6.6
	t.paint(Color(0.16, 0.26, 0.25), Toy.GLOSS)
	t.lathe([Vector2(0.62, -0.4), Vector2(0.62, 0.22), Vector2(0.62, 0.22), Vector2(0.46, 0.34), Vector2(0.44, 0.6), Vector2(0.3, 0.75), Vector2(0.26, 1.3), Vector2(0.32, 1.38), Vector2(0.32, 1.48), Vector2(0.17, 1.6), Vector2(0.13, 4.7), Vector2(0.2, 4.8), Vector2(0.2, 4.95), Vector2(0.11, 5.05), Vector2(0.1, 5.7), Vector2(0.24, 5.86), Vector2(0.24, 5.92)], 14,
		func(a: float, q: float) -> float: return 1.0 + (0.1 * cos(a * 7.0) if q > 0.55 and q < 0.62 else 0.0))
	# a curled arm either side, with a bow
	for s: float in [-1.0, 1.0]:
		t.tube([Vector3(0, 4.85, 0), Vector3(s * 0.4, 5.05, 0), Vector3(s * 0.72, 4.95, 0), Vector3(s * 0.8, 4.72, 0), Vector3(s * 0.64, 4.62, 0)], [0.05, 0.05, 0.045, 0.04, 0.035], 6, true)
	var keep := t.xf
	t.xf = keep * Transform3D(Basis.IDENTITY, Vector3(0, top, 0))
	lantern_head(1.45)
	t.xf = keep
	# a cushion of snow, flat enough to stand on
	t.paint(SNOW, Toy.SNOW)
	var y := top + 0.62
	t.lathe([Vector2(0.4, y - 0.1), Vector2(0.66, y - 0.06), Vector2(0.74, y + 0.05), Vector2(0.68, y + 0.2), Vector2(0.52, y + 0.3), Vector2(0.3, y + 0.34), Vector2(0.0, y + 0.345)], 18)
	wreath(Vector3(0, 4.1, 0.16), 0.42, 0.14)
	t.paint(SNOW, Toy.SNOW)
	t.ball(Vector3(0.1, -0.1, 0), Vector3(1.25, 0.42, 1.1), 16, 8)
	var tip: Vector3 = t.xf * Vector3(0, y + 0.345, 0)
	perches.append(tip)
	rounds.append([tip.x, tip.z, 0.45, tip.y])
	lanterns.append([t.xf * Vector3(0, top - 0.6, 0), Color(1.0, 0.68, 0.36), 17.0, 2.3])
	halos.append([t.xf * Vector3(0, top, 0), 6.5, Color(1.0, 0.68, 0.34, 0.75)])
	shades.append([x, z, Vector2(0.2, 0.2), 0.0, 1.4, 0.6])


func cane(x: float, z: float, yaw: float, tall := 3.4) -> void:
	t.xf = _stand(x, z, yaw)
	t.paint(Color.WHITE, Toy.CANDY)
	var r := 0.21 * tall / 3.4
	var hook := 0.62 * tall / 3.4
	var path := [Vector3(0, -0.3, 0), Vector3(0, tall * 0.35, 0), Vector3(0, tall * 0.72, 0)]
	for i in 13:
		var a := PI - PI * 1.12 * i / 12.0
		path.append(Vector3(hook + cos(a) * hook, tall * 0.78 + sin(a) * hook, 0))
	var radii := []
	radii.resize(path.size())
	radii.fill(r)
	t.tube(path, radii, 14, true)
	bow_at(Vector3(0, tall * 0.6, r * 1.1), 0.62 * tall / 3.4, [RED, PINE_GREEN.lightened(0.1)][int(absf(x * 7.0)) % 2])
	t.paint(SNOW, Toy.SNOW)
	t.ball(Vector3(0, -0.12, 0), Vector3(0.85, 0.36, 0.8), 14, 7)
	t.pillow(4, 6, func(u, v): return Vector3(hook, tall * 0.78 + hook + r * 0.82, 0) + Vector3(lerpf(-0.34, 0.34, v), -0.2 * pow(v * 2.0 - 1.0, 2.0), lerpf(-0.11, 0.11, u)), Vector3.UP, 0.12, 0.03)
	shades.append([x, z, Vector2(0.15, 0.15), 0.0, 0.9, 0.5])


# done 0 to 1: how much of the snowman is built (two balls when half done).
func snowman(x: float, z: float, yaw: float, size: float, hat: Color, scarf: Color, whole := true) -> void:
	t.xf = _stand(x, z, yaw).scaled_local(Vector3.ONE * size)
	t.paint(SNOW, Toy.SNOW)
	t.ball(Vector3(0, 0.78, 0), Vector3(1.12, 1.0, 1.08), 24, 16)
	t.ball(Vector3(0, 2.12, 0), Vector3(0.82, 0.78, 0.8), 22, 14)
	t.ball(Vector3(0, -0.05, 0), Vector3(1.7, 0.35, 1.6), 18, 7)
	t.paint(Color(0.1, 0.1, 0.12), Toy.GLOSS)
	for q in [Vector2(1.72, 0.7), Vector2(2.1, 0.79), Vector2(2.46, 0.72)]:
		t.ball(Vector3(0, q.x, q.y), Vector3(0.09, 0.09, 0.06), 9, 6)
	if whole:
		_snow_head(Vector3(0, 3.12, 0), hat)
		# scarf
		t.paint(scarf, Toy.CLOTH)
		var ring := []
		var rr := []
		for i in 21:
			var a := TAU * i / 20.0
			ring.append(Vector3(cos(a) * 0.55, 2.72 + sin(a) * 0.05, sin(a) * 0.55))
			rr.append(0.17)
		t.tube(ring, rr, 8, false)
		t.tube([Vector3(0.3, 2.72, 0.52), Vector3(0.42, 2.3, 0.82), Vector3(0.46, 1.75, 0.9)], [0.16, 0.18, 0.2], 7, true, 0.4, Vector3(1, 0, 0))
	# twig arms
	t.paint(Color(0.36, 0.25, 0.2), Toy.WOOD)
	for s: float in [-1.0, 1.0]:
		t.tube([Vector3(s * 0.7, 2.25, 0.1), Vector3(s * 1.2, 2.5, 0.25), Vector3(s * 1.65, 2.95, 0.3)], [0.065, 0.055, 0.03], 6, true)
		t.tube([Vector3(s * 1.38, 2.68, 0.27), Vector3(s * 1.7, 2.62, 0.4)], [0.035, 0.018], 5, true)
		t.tube([Vector3(s * 1.46, 2.76, 0.28), Vector3(s * 1.45, 3.08, 0.36)], [0.032, 0.016], 5, true)
	if whole:
		var tip: Vector3 = t.xf * Vector3(0, 4.12, 0)
		perches.append(tip)
		rounds.append([x, z, 0.9 * size, tip.y])
	shades.append([x, z, Vector2.ONE * 0.6 * size, 0.0, 1.6 * size, 0.7])


func _snow_head(at: Vector3, hat: Color) -> void:
	var keep := t.xf
	t.xf = keep * Transform3D(Basis.IDENTITY, at)
	t.paint(SNOW, Toy.SNOW)
	t.ball(Vector3.ZERO, Vector3(0.6, 0.57, 0.58), 22, 14)
	t.paint(Color(0.08, 0.08, 0.1), Toy.GLOSS)
	for s: float in [-1.0, 1.0]:
		t.ball(Vector3(s * 0.2, 0.12, 0.53), Vector3(0.075, 0.095, 0.05), 10, 7)
	for i in 5:
		var a := lerpf(-0.62, 0.62, i / 4.0)
		t.ball(Vector3(sin(a) * 0.36, -0.1 - cos(a) * 0.14, 0.545 - absf(a) * 0.06), Vector3(0.042, 0.042, 0.03), 7, 5)
	t.paint(Color(0.95, 0.5, 0.16), Toy.PAINT)
	t.tube([Vector3(0, 0.02, 0.5), Vector3(0.02, 0.0, 0.8), Vector3(0.05, -0.04, 1.08)], [0.1, 0.07, 0.02], 9, true)
	# a tall felt hat with a ribbon
	t.paint(hat, Toy.CLOTH)
	t.lathe([Vector2(0.0, 0.42), Vector2(0.62, 0.42), Vector2(0.68, 0.46), Vector2(0.62, 0.51), Vector2(0.4, 0.52), Vector2(0.38, 0.56), Vector2(0.36, 0.92), Vector2(0.39, 0.98), Vector2(0.34, 1.0), Vector2(0.0, 1.0)], 20)
	t.paint(RED, Toy.CLOTH)
	t.lathe([Vector2(0.385, 0.54), Vector2(0.41, 0.56), Vector2(0.4, 0.68), Vector2(0.37, 0.7)], 20)
	t.xf = keep


func gift(where: Transform3D, size: Vector3, paper: Color, ribbon: Color) -> void:
	t.xf = where
	t.paint(paper, Toy.PAINT)
	t.box(Vector3(0, size.y * 0.5, 0), size, 0.06, true)
	t.box(Vector3(0, size.y * 0.93, 0), Vector3(size.x + 0.07, size.y * 0.2, size.z + 0.07), 0.05, true)
	t.paint(ribbon, Toy.CLOTH)
	t.box(Vector3(0, size.y * 0.52, 0), Vector3(size.x * 0.17, size.y * 1.05, size.z + 0.1), 0.025)
	t.box(Vector3(0, size.y * 0.52, 0), Vector3(size.x + 0.1, size.y * 1.05, size.z * 0.17), 0.025)
	var keep := t.xf
	t.xf = keep * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, size.y * 1.05, 0))
	bow_at(Vector3.ZERO, minf(size.x, size.z) * 0.5, ribbon)
	t.xf = keep


# A ring of split logs round a small fire, with two seats.
func campfire(x: float, z: float) -> void:
	t.xf = _stand(x, z)
	for i in 11:
		var a := TAU * i / 11.0
		var g := rng.randf_range(0.42, 0.6)
		t.paint(Color(g, g * 0.98, g * 1.05), Toy.PAINT)
		t.ball(Vector3(cos(a) * 1.25, 0.12, sin(a) * 1.25), Vector3(0.34, 0.28, 0.3) * rng.randf_range(0.85, 1.15), 10, 7)
	t.paint(Color(0.4, 0.27, 0.2), Toy.WOOD)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		t.tube([d * 0.85 + Vector3.UP * 0.1, d * 0.08 + Vector3.UP * 0.95], [0.13, 0.1], 8, true)
	t.paint(Color(1.0, 0.36, 0.1), Toy.BULB, 0.8)
	t.ball(Vector3(0, 0.15, 0), Vector3(0.7, 0.16, 0.7), 14, 6)
	for k in 3:
		var a := [0.4, 2.5, 4.4][k] as float
		var c := Vector3(cos(a) * 3.3, 0.38, sin(a) * 3.3)
		var s := Vector3(-sin(a), 0, cos(a)) * 1.25
		t.paint(Color(0.45, 0.31, 0.23), Toy.WOOD)
		t.tube([c - s, c + s], [0.46, 0.44], 14, true)
		t.paint(Color(0.86, 0.7, 0.5), Toy.WOOD)
		for q in [-1.0, 1.0]:
			t.ball(c + s * q * 1.32, Vector3(0.36, 0.36, 0.12).rotated(Vector3.UP, 0.0), 12, 6)
	lanterns.append([t.xf * Vector3(0, 1.6, 0), Color(1.0, 0.5, 0.2), 14.0, 2.6])
	halos.append([t.xf * Vector3(0, 1.0, 0), 5.0, Color(1.0, 0.5, 0.2, 0.6)])
	shades.append([x, z, Vector2(0.9, 0.9), 0.0, 1.2, 0.5])


# A low fence of rounded pickets with snow on every top.
func fence(points: Array) -> void:
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var n := maxi(int(a.distance_to(b) / 0.95), 1)
		t.xf = Transform3D.IDENTITY
		var rail := []
		for q in 5:
			var p := a.lerp(b, q / 4.0)
			rail.append(Vector3(p.x, height.call(p.x, p.y), p.y))
		t.paint(CREAM, Toy.WOOD)
		for y in [0.55, 1.1]:
			var line := []
			for p: Vector3 in rail:
				line.append(p + Vector3.UP * y)
			t.tube(line, [0.08, 0.08, 0.08, 0.08, 0.08], 6, true)
		for q in n:
			var p := a.lerp(b, (q + 0.5) / n)
			var yaw := atan2(b.x - a.x, b.y - a.y) + PI * 0.5
			t.xf = _stand(p.x, p.y, yaw)
			t.paint(CREAM, Toy.WOOD)
			t.box(Vector3(0, 0.6, 0.02), Vector3(0.3, 1.7, 0.13), 0.06)
			t.paint(SNOW, Toy.SNOW)
			t.ball(Vector3(0, 1.47, 0.02), Vector3(0.21, 0.13, 0.15), 9, 6)
