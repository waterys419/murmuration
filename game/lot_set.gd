extends RefCounted
## Backlot 9: all of a big city, built out of boards, cloth, card and paint on an old movie lot.
## Houses are only fronts with beams behind them, the hills are painted cloth, the palms are paper and
## wire. Metres, x to the east, z to the south. Main Street runs along z through the middle.

const Kit := preload("res://lot_kit.gd")
const Fire := preload("res://lot_fire.gd")
const LIMIT := 226.0  # the fence
const SPAN := 512.0
const WATER := -0.35  # how high the sea in the tank stands
const TANK := Rect2(-214, -62, 56, 158)
const LETTERS := "BACKLOT9"
const SIGN_TALL := 10.0
const DINER := Vector3(50, 0, -76)
const WHEEL := Vector3(-138, 12.4, 24)
const WHEEL_R := 10.0
const TOWER_AT := Vector3(-34, 0, -50)
const GORILLA := Vector3(-86, 0, -70)
const LAMP := Vector3(3.6, 0, 101)
const TRUCK_HOME := Vector3(-66, 0, 104)
# street surface, from a to b, half as wide as w: [a, b, w, 0 for tar and 1 for concrete]
const ROADS := [
	[Vector2(0, 112), Vector2(0, -44), 9.0, 0], [Vector2(-8, 24), Vector2(-128, 24), 7.0, 0], [Vector2(0, 112), Vector2(-66, 104), 5.0, 0],
	[Vector2(-128, 24), Vector2(-122, 84), 5.0, 0], [Vector2(-122, 84), Vector2(-66, 104), 5.0, 0], [Vector2(0, -44), Vector2(48, -58), 6.0, 0],
	[Vector2(0, -44), Vector2(-60, -56), 5.0, 0], [Vector2(-60, -56), Vector2(-128, 24), 5.0, 0], [Vector2(9, -14), Vector2(92, -12), 6.0, 0],
	[Vector2(92, -12), Vector2(152, -18), 7.0, 0],
	[Vector2(22, 122), Vector2(78, 116), 8.5, 1], [Vector2(78, 116), Vector2(122, 92), 8.5, 1], [Vector2(122, 92), Vector2(146, 54), 8.5, 1], [Vector2(146, 54), Vector2(150, 34), 8.5, 1],
]
# downtown, in the order in which the towers fall: x, z, how wide, how tall, colour, what stands on top
const TOWERS := [
	[92.0, 22.0, 11.0, 27.0, Color(0.62, 0.50, 0.42), 0], [96.0, -2.0, 11.0, 32.0, Color(0.42, 0.47, 0.55), 1], [100.0, -29.0, 12.0, 37.0, Color(0.58, 0.44, 0.36), 2],
	[118.0, -51.0, 12.0, 41.0, Color(0.40, 0.42, 0.50), 0], [146.0, -58.0, 13.0, 44.0, Color(0.60, 0.55, 0.45), 3], [170.0, -40.0, 12.0, 42.0, Color(0.36, 0.44, 0.48), 1],
	[178.0, -12.0, 12.0, 45.0, Color(0.55, 0.42, 0.40), 2], [168.0, 14.0, 12.0, 43.0, Color(0.44, 0.46, 0.56), 0], [142.0, 8.0, 13.0, 49.0, Color(0.58, 0.50, 0.40), 3],
	[134.0, -22.0, 15.0, 63.0, Color(0.46, 0.44, 0.52), 4],
]
const RAW := Kit.BARE
const PALE := Color(0.72, 0.62, 0.48)
const NEON_PINK := Color(1.0, 0.16, 0.42)
const NEON_BLUE := Color(0.12, 0.62, 1.0)
const NEON_GREEN := Color(0.18, 1.0, 0.46)
const NEON_GOLD := Color(1.0, 0.62, 0.12)
const NEON_RED := Color(1.0, 0.13, 0.08)

var k := Kit.new()
var fire := Fire.new()
var chunks: Array = []  # [mesh, box, name]
var rng := RandomNumberGenerator.new()
var towers: Array = []  # their movers, in order
var letters: Array = []
var letter_feet := PackedVector3Array()
var donut: Fire.Mover
var wheel: Fire.Mover
var water_tower: Fire.Mover
var arms: Array = []
var saucer: Fire.Mover
var fronts: Array = []
var sprinklers := PackedVector3Array()
var palms := PackedVector3Array()
var fuse := PackedInt32Array()
var lanterns: Array = []
var lantern_cells := PackedInt32Array()
var popcorn := PackedInt32Array()
var popcorn_at := Vector3.ZERO
var piano := PackedInt32Array()
var piano_at := Vector3.ZERO
var moon_cells := PackedInt32Array()
var moon_at := Vector3.ZERO
var gorilla_cells := PackedInt32Array()
var fireworks := PackedInt32Array()
var fireworks_at := Vector3.ZERO
var saucer_wires := PackedInt32Array()
var model_at := Vector3.ZERO
var lamps: Array = []  # stage lamps: [place, where they look, colour, reach]
var first_cells := PackedInt32Array()  # what stands beside the broken lamp
var ground_mesh: ArrayMesh


# How high the lot is. All of it is flat, but for the hill with the letters, the diner's little hill
# and the beach, which slopes into the tank.
static func height(x: float, z: float) -> float:
	var a := (x - 22.0) / 96.0
	var b := (z + 186.0) / 47.0
	var h := 45.0 * exp(-a * a - b * b)
	var c := (x - 60.0) / 25.0
	var d := (z + 88.0) / 24.0
	h += 9.5 * exp(-c * c - d * d)
	h += 5.0 * exp(-pow((x - 150.0) / 60.0, 2.0) - pow((z + 190.0) / 40.0, 2.0))
	if x < -140.0 and z > -80.0 and z < 114.0:
		var side := minf(z + 80.0, 114.0 - z)
		h -= 1.5 * smoothstep(-146.0, -164.0, x) * smoothstep(0.0, 18.0, side)
	return h


# 1 over water, 2 over bare concrete, 0 anywhere else.
static func surface(x: float, z: float) -> int:
	if TANK.has_point(Vector2(x, z)) and height(x, z) < WATER:
		return 1
	for r: Array in ROADS:
		if r[3] == 1 and _beside(Vector2(x, z), r[0], r[1]) < float(r[2]):
			return 2
	return 0


static func _beside(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


static func on(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)


func build() -> void:
	rng.seed = 9
	k.fire = fire
	_ground()
	_start()
	_main_street()
	_avenue()
	_beach()
	_freeway()
	_downtown()
	_diner()
	_hill()
	_letters()
	_gorilla()
	_water_tower()
	_backdrops()
	_yard()
	_stores()
	_pipes()
	_paint_dock()
	_fuse()
	_secrets()
	fire.finish()
	for m: Fire.Mover in fire.movers:
		if m.cells.is_empty():
			for i in fire.count:
				if fire.mover[i] == m.id:
					m.cells.append(i)


# Everything made since the last time becomes one mesh, so what is out of sight is not drawn.
func _done(what: String, room := 3.0) -> void:
	if k.v.size() > 0:
		chunks.append([k.mesh(), AABB(k.lo, k.hi - k.lo).grow(room), what])
	k.clear()
	k.xf = Transform3D.IDENTITY
	k.mover = 0
	k.sink = 0.0
	k.inert()


func _put(t: Transform3D) -> Transform3D:
	var keep := k.xf
	k.xf = keep * t
	return keep


static func _turned(yaw: float, at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), at)


func _mover(how: int, name: String) -> Fire.Mover:
	var m := Fire.Mover.new()
	m.how = how
	m.name = name
	fire.add_mover(m)
	return m


func _shade(color: Color, by: float) -> Color:
	return Color(color.r * by, color.g * by, color.b * by)


# ---------------------------------------------------------------- the ground

func _ground() -> void:
	var st := Kit.new()
	st.fire = fire
	var step := 4.0
	var half := 300.0
	var m := int(half * 2.0 / step)
	for j in m + 1:
		for i in m + 1:
			var x := -half + i * step
			var z := -half + j * step
			var e := 1.0
			var nn := Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized()
			st.point(on(x, z), nn, Vector2(x, z))
	for j in m:
		for i in m:
			var a := j * (m + 1) + i
			for q in [a, a + 1, a + m + 1, a + 1, a + m + 2, a + m + 1]:
				st.idx.append(q)
	ground_mesh = st.mesh()


# ---------------------------------------------------------------- one front

# Beams that hold a front up from behind.
func _braces(w: float, h: float, many: int, deep: float) -> Array[int]:
	var made: Array[int] = []
	for i in many:
		var x := -w * 0.5 + w * (i + 0.5) / many
		made.append(k.piece(Fire.WOOD, 0.5))
		k.paint(RAW, Kit.BEAM)
		var keep_sink := k.sink
		k.beam(Vector3(x, 0, -0.2), Vector3(x, h, -0.2), 0.18)
		k.beam(Vector3(x, h * 0.86, -0.25), Vector3(x, 0, -deep), 0.16)
		k.beam(Vector3(x, h * 0.45, -0.25), Vector3(x, 0, -deep * 0.5), 0.14)
		k.beam(Vector3(x, 0.1, -0.2), Vector3(x, 0.1, -deep), 0.16)
		if i > 0:
			var x0 := x - w / many
			k.beam(Vector3(x0, 0.2, -0.3), Vector3(x, h * 0.7, -0.3), 0.12)
		# sandbags, so it does not blow over
		k.inert()
		k.paint(Color(0.42, 0.36, 0.26), Kit.CANVAS)
		k.box(Vector3(x, 0.16, -deep + 0.2), Vector3(0.7, 0.3, 0.45))
		k.sink = keep_sink
	return made


func _window(x: float, y: float, w: float, h: float, trim: Color, light: Color, how_lit: float, z := 0.05) -> void:
	k.paint(_shade(trim, 0.9), Kit.PAINT)
	k.box(Vector3(x, y, z), Vector3(w + 0.34, h + 0.34, 0.1), 0b010111)
	k.box(Vector3(x, y - h * 0.5 - 0.2, z + 0.12), Vector3(w + 0.5, 0.12, 0.3), 0b010111)
	k.paint(light, Kit.WINDOW, how_lit)
	k.quad(Vector3(x - w * 0.5, y - h * 0.5, z + 0.07), Vector3(x + w * 0.5, y - h * 0.5, z + 0.07), Vector3(x + w * 0.5, y + h * 0.5, z + 0.07), Vector3(x - w * 0.5, y + h * 0.5, z + 0.07), Vector2(w, h))
	if how_lit > 0.6:
		k.shine(Vector3(x, y, z + 1.0), how_lit * w * h * 0.022)
	k.paint(trim, Kit.PAINT)
	k.box(Vector3(x, y, z + 0.09), Vector3(0.08, h, 0.05), 0b010011)
	k.box(Vector3(x, y, z + 0.09), Vector3(w, 0.08, 0.05), 0b011100)


const LIT := [Color(1.0, 0.72, 0.36), Color(1.0, 0.60, 0.28), Color(0.85, 0.82, 0.62), Color(0.55, 0.70, 0.95)]

# A house: a painted front, a few windows, an awning, a sign, and only beams behind it.
# style: 0 flat top, 1 stepped, 2 round, 3 gable, 4 a tower at one side
func _house(t: Transform3D, w: float, h: float, floors: int, color: Color, trim: Color, style: int, sign_: String, glass: Color, awning := Color(0, 0, 0, 0), forward := true) -> Fire.Mover:
	var keep := _put(t)
	var m := _mover(Fire.Mover.TOPPLE, "front " + sign_)
	k.mover = m.id
	k.number = t.origin.y
	k.sink = 0.0
	var nx := maxi(roundi(w / 3.8), 2)
	var ny := maxi(roundi(h / 3.4), 2)
	var cells := k.flat(w, h, nx, ny, Fire.WOOD, color, Kit.PAINT)
	var here := func(x: float, y: float) -> int:
		return cells[clampi(int(y / h * ny), 0, ny - 1) * nx + clampi(int((x / w + 0.5) * nx), 0, nx - 1)]
	# the shop: one wide window, a door
	var fl := h / floors
	k.cell = here.call(-w * 0.2, 1.5)
	_window(-w * 0.17, fl * 0.46, w * 0.46, fl * 0.56, trim, LIT[rng.randi() % 3], 1.15)
	k.cell = here.call(w * 0.32, 1.5)
	_window(w * 0.32, fl * 0.40, 1.3, fl * 0.74, trim, LIT[rng.randi() % 3], 0.75)
	for f in range(1, floors):
		var many := maxi(int(w / 2.7), 2)
		for i in many:
			var x := -w * 0.5 + w * (i + 0.5) / many
			k.cell = here.call(x, fl * (f + 0.5))
			_window(x, fl * (f + 0.48), 1.15, fl * 0.52, trim, LIT[rng.randi() % 4], [0.0, 0.25, 0.9, 1.1][rng.randi() % 4])
	# ledges
	k.piece(Fire.WOOD, 0.4)
	k.paint(trim, Kit.PAINT)
	k.box(Vector3(0, fl, 0.22), Vector3(w + 0.2, 0.28, 0.42))
	k.piece(Fire.WOOD, 0.5)
	k.box(Vector3(0, h, 0.2), Vector3(w + 0.7, 0.5, 0.8))
	k.box(Vector3(0, h - 0.42, 0.12), Vector3(w + 0.3, 0.3, 0.4))
	var top := h
	match style:
		1:
			k.piece(Fire.WOOD, 0.6)
			k.paint(color, Kit.PAINT)
			k.box(Vector3(0, h + 0.9, 0.0), Vector3(w * 0.6, 1.6, 0.2), 0b111111)
			k.paint(trim, Kit.PAINT)
			k.box(Vector3(0, h + 1.8, 0.05), Vector3(w * 0.64, 0.25, 0.4), 0b111111)
			top = h + 1.9
		2:
			k.piece(Fire.WOOD, 0.6)
			k.paint(color, Kit.PAINT)
			for i in 9:
				var a := PI * (i + 0.5) / 9.0
				k.box(Vector3(cos(a) * w * 0.36, h + sin(a) * 1.0, 0.0), Vector3(w * 0.36 * sin(a) * 0.36 + 0.35, sin(a) * 2.1, 0.2), 0b111111)
			top = h + 2.0
		3:
			k.piece(Fire.WOOD, 0.6)
			k.paint(color, Kit.PAINT)
			k.quad(Vector3(-w * 0.5, h, 0.02), Vector3(w * 0.5, h, 0.02), Vector3(0.1, h + w * 0.24, 0.02), Vector3(-0.1, h + w * 0.24, 0.02), Vector2(w, w * 0.24))
			k.quad(Vector3(w * 0.5, h, -0.1), Vector3(-w * 0.5, h, -0.1), Vector3(-0.1, h + w * 0.24, -0.1), Vector3(0.1, h + w * 0.24, -0.1), Vector2(w, w * 0.24))
			k.paint(trim, Kit.PAINT)
			k.beam(Vector3(-w * 0.55, h - 0.1, 0.15), Vector3(0, h + w * 0.25, 0.15), 0.3)
			k.beam(Vector3(w * 0.55, h - 0.1, 0.15), Vector3(0, h + w * 0.25, 0.15), 0.3)
			top = h + w * 0.2
		4:
			k.piece(Fire.WOOD, 0.7)
			k.paint(_shade(color, 1.1), Kit.PAINT)
			k.box(Vector3(w * 0.32, h + 1.9, 0.05), Vector3(w * 0.26, 3.6, 0.3), 0b111111)
			k.paint(trim, Kit.PAINT)
			k.box(Vector3(w * 0.32, h + 3.8, 0.1), Vector3(w * 0.32, 0.3, 0.7), 0b111111)
	if awning.a > 0.0:
		# striped cloth over the walk
		var strips := maxi(int(w * 0.8 / 0.9), 4)
		k.piece(Fire.CANVAS, 0.4)
		for i in strips:
			var x0 := -w * 0.42 + w * 0.84 * i / strips
			var x1 := -w * 0.42 + w * 0.84 * (i + 1) / strips
			k.paint(awning if i % 2 == 0 else Color(0.86, 0.80, 0.68), Kit.CANVAS)
			var a := Vector3(x0, fl * 0.80, 2.3)
			var b := Vector3(x1, fl * 0.80, 2.3)
			var c := Vector3(x1, fl * 0.98, 0.25)
			var d := Vector3(x0, fl * 0.98, 0.25)
			k.quad(a, b, c, d, Vector2(x1 - x0, 2.2))
			k.quad(b, a, d, c, Vector2(x1 - x0, 2.2))
			k.quad(a - Vector3(0, 0.35, 0), b - Vector3(0, 0.35, 0), b, a, Vector2(x1 - x0, 0.35))
			k.quad(b - Vector3(0, 0.35, 0), a - Vector3(0, 0.35, 0), a, b, Vector2(x1 - x0, 0.35))
	if sign_ != "":
		var tall := minf(1.7, w * 0.84 / (Kit.width(sign_, 6.0) / 6.0))
		k.cell = here.call(0.0, h - 0.4)
		k.paint(Color(0.07, 0.065, 0.09), Kit.PAINT)
		var wide := Kit.width(sign_, tall)
		var y := top + 0.35 if style in [1, 2] else fl * 1.12
		if y < h:
			y = fl + (fl - tall) * 0.5 if floors == 2 else fl * 1.1
		if style in [1, 2]:
			k.beam(Vector3(-wide * 0.4, top - 0.4, -0.05), Vector3(-wide * 0.4, y + tall, -0.05), 0.12)
			k.beam(Vector3(wide * 0.4, top - 0.4, -0.05), Vector3(wide * 0.4, y + tall, -0.05), 0.12)
		k.box(Vector3(0, y + tall * 0.5, 0.42), Vector3(wide + 0.9, tall + 0.7, 0.16), 0b111111)
		k.number = t.origin.y
		k.paint(glass, Kit.NEON, rng.randf())
		k.words(sign_, Vector3(0, y, 0.60), tall, 0.055 * tall / 1.2)
	k.mover = m.id
	var braces := _braces(w, h, maxi(int(w / 4.2), 2), minf(h * 0.42, 4.4))
	m.pivot = t.origin
	m.dir = (t.basis * (Vector3.BACK if forward else Vector3.FORWARD)).normalized()
	m.tall = h
	m.time = 1.6 + 0.16 * h
	m.long = m.time + 2.5
	m.most = 1.50
	m.need = 0.62
	m.legs = PackedInt32Array(braces + cells.slice(0, nx))
	fronts.append(m)
	k.mover = 0
	k.xf = keep
	return m


func _side(right: bool, z: float, x := 12.5) -> Transform3D:
	return _turned(-PI * 0.5 if right else PI * 0.5, Vector3(x if right else -x, 0, z))


# ---------------------------------------------------------------- where it starts

func _crate(at: Vector3, s: float, yaw: float, kind := Fire.WOOD) -> int:
	var keep := _put(_turned(yaw, at))
	var c := k.piece(kind, 0.4)
	k.number = at.y
	k.sink = 0.7
	k.paint(PALE if kind == Fire.WOOD else Color(0.72, 0.58, 0.40), Kit.PLANK if kind == Fire.WOOD else Kit.CARD)
	k.box(Vector3(0, s * 0.5, 0), Vector3(s, s, s))
	if kind == Fire.WOOD:
		k.paint(RAW, Kit.BEAM)
		for x in [-0.5, 0.5]:
			for z in [-0.5, 0.5]:
				k.box(Vector3(x * s, s * 0.5, z * s), Vector3(0.12, s + 0.04, 0.12))
	k.sink = 0.0
	k.xf = keep
	return c


# A heap of loose sheets: old scripts.
func _papers(at: Vector3, r: float, many: int) -> int:
	var c := k.piece(Fire.PAPER, 0.3)
	k.number = at.y
	for i in many:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.35, 0.35))
		var keep := _put(Transform3D(b, at + Vector3(cos(a) * d, 0.04 + 0.35 * (1.0 - d / r) * rng.randf(), sin(a) * d)))
		k.paint(Color(0.90, 0.86, 0.76) * rng.randf_range(0.8, 1.0), Kit.PAPER)
		k.quad(Vector3(-0.22, 0, 0.3), Vector3(0.22, 0, 0.3), Vector3(0.22, 0, -0.3), Vector3(-0.22, 0, -0.3))
		k.quad(Vector3(0.22, -0.01, 0.3), Vector3(-0.22, -0.01, 0.3), Vector3(-0.22, -0.01, -0.3), Vector3(0.22, -0.01, -0.3))
		k.xf = keep
	return c


# A film lamp on three legs. Metal, so it stays.
func _film_lamp(at: Vector3, to: Vector3, tall: float, on_: bool) -> void:
	k.inert()
	k.paint(Color(0.10, 0.10, 0.11), Kit.METAL)
	var head := at + Vector3.UP * tall
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		k.beam(at + Vector3(cos(a), 0, sin(a)) * tall * 0.24, at + Vector3.UP * tall * 0.55, 0.07)
	k.beam(at + Vector3.UP * tall * 0.3, head, 0.09)
	var keep := _put(Transform3D(Basis.looking_at((to - head).normalized(), Vector3.UP), head))
	k.box(Vector3(0, 0, 0.35), Vector3(0.9, 0.9, 0.9), 0b111111)
	for s in [-1.0, 1.0]:
		k.quad(Vector3(s * 0.45, -0.5, -0.1), Vector3(s * 0.85, -0.5, -0.65), Vector3(s * 0.85, 0.5, -0.65), Vector3(s * 0.45, 0.5, -0.1))
		k.quad(Vector3(s * 0.85, -0.5, -0.65), Vector3(s * 0.45, -0.5, -0.1), Vector3(s * 0.45, 0.5, -0.1), Vector3(s * 0.85, 0.5, -0.65))
	k.paint(Color(1.0, 0.86, 0.62) if on_ else Color(0.2, 0.17, 0.14), Kit.BULB if on_ else Kit.METAL)
	k.quad(Vector3(0.38, -0.38, -0.12), Vector3(-0.38, -0.38, -0.12), Vector3(-0.38, 0.38, -0.12), Vector3(0.38, 0.38, -0.12))
	k.xf = keep
	if on_:
		lamps.append([head, to, Color(1.0, 0.86, 0.62), at.distance_to(to) * 1.7])


func _start() -> void:
	_film_lamp(LAMP, Vector3(0, 0, 80), 3.4, false)
	first_cells.append(_papers(Vector3(1.2, 0, 97.0), 1.5, 46))
	first_cells.append(_papers(Vector3(-0.4, 0, 92.6), 1.7, 50))
	first_cells.append(_crate(Vector3(2.6, 0, 94.4), 1.3, 0.3))
	_crate(Vector3(3.9, 0, 93.0), 1.1, -0.2, Fire.CARD)
	_crate(Vector3(2.9, 1.3, 94.2), 0.9, 0.8, Fire.CARD)
	_papers(Vector3(-2.4, 0, 88.4), 1.6, 40)
	_papers(Vector3(2.0, 0, 86.0), 1.5, 40)
	_crate(Vector3(-5.0, 0, 90.0), 1.5, 0.5)
	_crate(Vector3(-6.6, 0, 88.6), 1.2, 0.1, Fire.CARD)
	# a row of posters on a fence, leading to the first houses
	for i in 5:
		for s in [-1.0, 1.0]:
			var at := Vector3(s * (7.8 + i * 0.7), 0, 95.0 - i * 3.0)
			var keep := _put(_turned(-s * PI * 0.5 + s * 0.2, at))
			k.piece(Fire.PAPER, 0.4)
			k.paint([Color(0.75, 0.22, 0.16), Color(0.86, 0.62, 0.22), Color(0.20, 0.40, 0.52), Color(0.62, 0.30, 0.46), Color(0.80, 0.76, 0.62)][(i + int(s)) % 5], Kit.PAPER)
			k.quad(Vector3(-1.1, 0.5, 0.1), Vector3(1.1, 0.5, 0.1), Vector3(1.1, 3.0, 0.1), Vector3(-1.1, 3.0, 0.1), Vector2(2.2, 2.5))
			k.paint(Color(0.95, 0.9, 0.78), Kit.PAPER)
			k.words(["9", "NOW", "BIG", "WOW", "END"][i], Vector3(0, 1.8, 0.12), 0.75, 0.13, true)
			k.piece(Fire.WOOD, 0.4)
			k.number = 0.0
			k.sink = 0.8
			k.paint(RAW, Kit.PLANK)
			k.quad(Vector3(-1.3, 0.2, 0.04), Vector3(1.3, 0.2, 0.04), Vector3(1.3, 3.2, 0.04), Vector3(-1.3, 3.2, 0.04), Vector2(2.6, 3.0))
			k.quad(Vector3(1.3, 0.2, 0), Vector3(-1.3, 0.2, 0), Vector3(-1.3, 3.2, 0), Vector3(1.3, 3.2, 0), Vector2(2.6, 3.0))
			for x in [-1.2, 1.2]:
				k.beam(Vector3(x, 0, 0), Vector3(x, 3.3, 0), 0.14)
				k.beam(Vector3(x, 2.4, 0), Vector3(x, 0, -1.2), 0.1)
			k.sink = 0.0
			k.xf = keep
	_done("start")


# ---------------------------------------------------------------- Main Street

func _main_street() -> void:
	var L := false
	var R := true
	var row := [
		# side, z, wide, tall, floors, colour, trim, style, sign, glass, awning, falls forward
		[L, 78.0, 11.0, 9.0, 2, Color(0.70, 0.34, 0.28), Color(0.86, 0.76, 0.58), 1, "TOYS", NEON_GOLD, Color(0.70, 0.18, 0.14), true],
		[L, 65.5, 12.0, 12.5, 3, Color(0.42, 0.52, 0.56), Color(0.84, 0.80, 0.68), 0, "HOTEL", NEON_PINK, Color(0.14, 0.36, 0.34), true],
		[L, 52.0, 12.5, 8.6, 2, Color(0.80, 0.66, 0.42), Color(0.46, 0.24, 0.18), 2, "BAKERY", NEON_RED, Color(0.78, 0.40, 0.18), false],
		[L, 39.0, 11.0, 13.0, 3, Color(0.58, 0.36, 0.42), Color(0.88, 0.78, 0.62), 4, "BOOKS", NEON_BLUE, Color(0, 0, 0, 0), true],
		[L, 9.5, 12.5, 12.0, 3, Color(0.36, 0.50, 0.44), Color(0.86, 0.78, 0.60), 1, "JAZZ", NEON_BLUE, Color(0, 0, 0, 0), true],
		[L, -3.5, 11.5, 9.2, 2, Color(0.76, 0.52, 0.34), Color(0.30, 0.20, 0.22), 3, "HATS", NEON_GREEN, Color(0.24, 0.30, 0.52), false],
		[L, -16.5, 12.5, 13.6, 3, Color(0.52, 0.42, 0.52), Color(0.84, 0.74, 0.58), 0, "ROOMS", NEON_PINK, Color(0, 0, 0, 0), true],
		[L, -30.0, 12.0, 9.0, 2, Color(0.66, 0.60, 0.44), Color(0.42, 0.22, 0.16), 2, "FLOWERS", NEON_GREEN, Color(0.62, 0.20, 0.32), true],
		[R, 78.0, 11.5, 10.0, 2, Color(0.46, 0.44, 0.56), Color(0.86, 0.78, 0.62), 3, "RADIO", NEON_BLUE, Color(0.22, 0.34, 0.50), true],
		[R, 65.0, 12.0, 8.8, 2, Color(0.78, 0.56, 0.40), Color(0.36, 0.20, 0.16), 1, "SHOES", NEON_GOLD, Color(0.66, 0.24, 0.16), false],
		[R, 51.5, 12.5, 13.0, 3, Color(0.38, 0.46, 0.38), Color(0.84, 0.76, 0.58), 4, "CAFE", NEON_RED, Color(0.70, 0.52, 0.20), true],
		[R, 3.0, 12.0, 9.0, 2, Color(0.72, 0.40, 0.34), Color(0.86, 0.80, 0.66), 2, "TAILOR", NEON_GOLD, Color(0.18, 0.28, 0.38), true],
		[R, -25.5, 11.5, 12.6, 3, Color(0.44, 0.50, 0.60), Color(0.86, 0.78, 0.64), 1, "DANCE", NEON_PINK, Color(0, 0, 0, 0), true],
		[R, -38.5, 11.5, 9.0, 2, Color(0.70, 0.62, 0.40), Color(0.34, 0.24, 0.20), 0, "SODA", NEON_GREEN, Color(0.72, 0.22, 0.20), false],
	]
	var i := 0
	for r: Array in row:
		_house(_side(r[0], r[1]), r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10], r[11])
		_done("house %d" % i, 8.0)
		i += 1
	_cinema()
	_street_things()


# The cinema stands where the avenue meets Main Street: an old marquee with running bulbs.
func _cinema() -> void:
	var t := _side(true, 27.0, 13.2)
	var m := _house(t, 24.0, 15.0, 3, Color(0.50, 0.20, 0.22), Color(0.90, 0.74, 0.46), 1, "", NEON_RED)
	var keep := _put(t)
	k.mover = m.id
	# the marquee
	k.piece(Fire.WOOD, 1.0)
	k.paint(Color(0.86, 0.80, 0.66), Kit.PAINT)
	k.box(Vector3(0, 5.3, 2.4), Vector3(13.0, 2.4, 4.6), 0b111111)
	k.paint(Color(0.14, 0.08, 0.08), Kit.PAINT)
	k.words("THE LAST NIGHT", Vector3(0, 5.35, 4.74), 0.78, 0.13, true)
	k.words("OF BACKLOT 9", Vector3(0, 4.35, 4.74), 0.68, 0.12, true)
	k.piece(Fire.WOOD, 0.4)
	k.paint(Color(1.0, 0.72, 0.34), Kit.BULB, 0.0)
	var n := 0
	for y in [4.02, 6.58]:
		for i in 33:
			k.paint(Color(1.0, 0.72, 0.34), Kit.BULB, fmod(n / 7.0, 1.0) + 0.001)
			k.box(Vector3(-6.4 + i * 0.4, y, 4.78), Vector3(0.15, 0.15, 0.12), 0b010111)
			n += 1
	for s in [-1.0, 1.0]:
		for i in 11:
			k.paint(Color(1.0, 0.72, 0.34), Kit.BULB, fmod(i / 7.0, 1.0) + 0.001)
			k.box(Vector3(s * 6.55, 4.02, 0.3 + i * 0.42), Vector3(0.12, 0.15, 0.15), 0b110100)
			k.box(Vector3(s * 6.55, 6.58, 0.3 + i * 0.42), Vector3(0.12, 0.15, 0.15), 0b110111)
	# the tall sign over it: EMBER, one letter over the other
	k.piece(Fire.WOOD, 1.0)
	k.paint(Color(0.10, 0.07, 0.11), Kit.PAINT)
	k.box(Vector3(0, 13.4, 1.2), Vector3(3.0, 13.4, 0.7), 0b111111)
	k.paint(NEON_GOLD, Kit.NEON, 0.2)
	for i in 5:
		k.words("EMBER"[i], Vector3(0, 17.6 - i * 2.45, 1.64), 1.9, 0.09)
	k.paint(NEON_RED, Kit.NEON, 0.7)
	k.tube([Vector3(-1.35, 6.9, 1.62), Vector3(-1.35, 19.9, 1.62), Vector3(1.35, 19.9, 1.62), Vector3(1.35, 6.9, 1.62)], 0.07, 5)
	# a fan of rays on top
	k.piece(Fire.WOOD, 0.6)
	k.paint(Color(0.90, 0.72, 0.36), Kit.PAINT)
	for i in 9:
		var a := PI * (i + 0.5) / 9.0
		k.beam(Vector3(cos(a) * 1.2, 20.2 + sin(a) * 0.8, 1.2), Vector3(cos(a) * 3.8, 20.2 + sin(a) * 3.2, 1.2), 0.24)
	k.mover = 0
	k.xf = keep
	# cans of film beside the door, and the strip that runs away from them (see _fuse)
	k.number = 0.0
	for i in 7:
		var at := Vector3(11.4 + (i % 3) * 0.75, 0.0, 41.2 + (i / 3) * 0.8)
		var c := k.piece(Fire.FILM, 0.5)
		k.paint(Color(0.45, 0.43, 0.42), Kit.METAL)
		var keep2 := _put(Transform3D(Basis.IDENTITY, at))
		k.lathe([Vector2(0.33, 0.0), Vector2(0.33, 0.5 + (i % 2) * 0.3), Vector2(0.0, 0.5 + (i % 2) * 0.3)], 10)
		k.xf = keep2
		if i == 0:
			fuse.append(c)
	_done("cinema", 10.0)


# Lamps, cars that never drove, crates, a news stand, strings of bulbs over the street.
func _street_things() -> void:
	for z in [84.0, 58.0, 32.0, -10.0, -34.0]:
		for s in [-1.0, 1.0]:
			k.piece(Fire.WOOD, 0.3)
			k.number = 0.0
			k.sink = 0.5
			k.paint(Color(0.16, 0.20, 0.19), Kit.PAINT)
			k.tube([Vector3(s * 8.6, 0, z), Vector3(s * 8.6, 4.6, z), Vector3(s * 8.2, 5.2, z), Vector3(s * 7.4, 5.3, z)], 0.09, 5)
			k.paint(Color(1.0, 0.76, 0.42), Kit.BULB)
			k.box(Vector3(s * 7.3, 5.15, z), Vector3(0.44, 0.34, 0.44), 0b111111)
			k.shine(Vector3(s * 7.3, 4.0, z), 0.30)
			k.sink = 0.0
	# strings of paper pennants and bulbs across the street: this is how the fire gets over
	for z: float in [74.0, 46.0, 14.0, -20.0]:
		for part in 5:
			k.piece(Fire.PAPER, 0.25)
			for i in 6:
				var u := (part * 6 + i + 0.5) / 30.0
				var p := Vector3(lerpf(-12.2, 12.2, u), 8.4 - sin(u * PI) * 1.7, z)
				k.paint([Color(0.80, 0.24, 0.18), Color(0.90, 0.72, 0.30), Color(0.24, 0.46, 0.50)][i % 3], Kit.PAPER)
				k.quad(p + Vector3(-0.3, 0, 0), p + Vector3(0.3, 0, 0), p + Vector3(0.03, -0.75, 0), p + Vector3(-0.03, -0.75, 0))
				k.quad(p + Vector3(0.3, 0, -0.01), p + Vector3(-0.3, 0, -0.01), p + Vector3(-0.03, -0.75, -0.01), p + Vector3(0.03, -0.75, -0.01))
				if i % 2 == 0:
					k.paint(Color(1.0, 0.74, 0.40), Kit.BULB)
					k.box(p + Vector3(0.4, -0.1, 0), Vector3(0.14, 0.2, 0.14), 0b111111)
			var a := part / 5.0
			var b := (part + 1) / 5.0
			k.paint(Color(0.1, 0.1, 0.1), Kit.RUBBER)
			k.beam(Vector3(lerpf(-12.4, 12.4, a), 8.45 - sin(a * PI) * 1.7, z), Vector3(lerpf(-12.4, 12.4, b), 8.45 - sin(b * PI) * 1.7, z), 0.04)
	for r: Array in [[-6.4, 70.0, 0.0], [6.3, 61.0, PI], [-6.4, 46.0, 0.05], [6.4, 11.0, PI], [-6.3, -8.0, 0.0], [6.4, -18.0, PI], [-6.4, -27.0, 0.03]]:
		_car(_turned(PI * 0.5 + r[2], Vector3(r[0], 0, r[1])), int(r[1]))
	for r: Array in [[9.6, 71.5], [-9.5, 58.6], [9.4, 45.0], [-9.7, 3.0], [9.6, -5.0], [-9.6, -23.0], [9.7, -32.0], [9.3, -9.0]]:
		_crate(Vector3(r[0], 0, r[1]), rng.randf_range(0.9, 1.4), rng.randf() * 0.6, Fire.WOOD if rng.randf() < 0.5 else Fire.CARD)
		_papers(Vector3(r[0] - signf(r[0]) * 1.5, 0, r[1] + 1.2), 0.9, 14)
	# a news stand
	var keep := _put(_turned(0.3, Vector3(-9.0, 0, 33.6)))
	k.piece(Fire.WOOD, 0.8)
	k.sink = 0.6
	k.paint(Color(0.24, 0.42, 0.36), Kit.PAINT)
	k.box(Vector3(0, 1.1, 0), Vector3(2.6, 2.2, 1.6))
	k.box(Vector3(0, 2.5, 0.3), Vector3(3.2, 0.2, 2.6), 0b111111)
	k.sink = 0.0
	k.piece(Fire.PAPER, 0.3)
	for i in 10:
		k.paint([Color(0.92, 0.88, 0.76), Color(0.80, 0.30, 0.22), Color(0.90, 0.72, 0.34), Color(0.30, 0.46, 0.60)][i % 4], Kit.PAPER)
		k.quad(Vector3(-1.2 + (i % 5) * 0.5, 0.5 + (i / 5) * 0.8, 0.84), Vector3(-0.8 + (i % 5) * 0.5, 0.5 + (i / 5) * 0.8, 0.84), Vector3(-0.8 + (i % 5) * 0.5, 1.1 + (i / 5) * 0.8, 0.84), Vector3(-1.2 + (i % 5) * 0.5, 1.1 + (i / 5) * 0.8, 0.84))
	k.xf = keep
	_done("street things")


const CAR_COLOURS := [Color(0.72, 0.24, 0.20), Color(0.30, 0.48, 0.54), Color(0.86, 0.74, 0.46), Color(0.42, 0.44, 0.40), Color(0.60, 0.40, 0.52), Color(0.80, 0.78, 0.70), Color(0.24, 0.34, 0.46), Color(0.52, 0.60, 0.42)]

# A car made of cardboard: painted sides, discs for wheels, torches for lamps. It drives along +x.
func _car(t: Transform3D, which: int) -> int:
	var keep := _put(t)
	var c := k.piece(Fire.CARD, 1.0)
	k.number = t.origin.y
	k.sink = 0.8
	var color: Color = CAR_COLOURS[posmod(which * 5 + which / 3, CAR_COLOURS.size())]
	var kind := posmod(which * 7, 5)
	var l := 4.3 if kind != 1 else 5.2
	k.paint(color, Kit.CARD)
	k.box(Vector3(0, 0.72, 0), Vector3(l, 0.72, 1.8), 0b111111)
	var x0 := -l * 0.32
	var x1 := l * 0.20
	var y1 := 1.72
	if kind == 1:  # a van
		x0 = -l * 0.48
		x1 = l * 0.30
		y1 = 2.25
	var y0 := 1.08
	var sl := 0.42
	# the cabin leans in at the front and the back
	var a := [Vector3(x0, y0, 0.84), Vector3(x1, y0, 0.84), Vector3(x1 - sl, y1, 0.70), Vector3(x0 + sl * 0.7, y1, 0.70)]
	k.quad(a[0], a[1], a[2], a[3], Vector2(2, 0.7))
	var f := func(p: Vector3) -> Vector3: return Vector3(p.x, p.y, -p.z)
	k.quad(f.call(a[1]), f.call(a[0]), f.call(a[3]), f.call(a[2]), Vector2(2, 0.7))
	k.quad(a[1], f.call(a[1]), f.call(a[2]), a[2], Vector2(1.6, 0.7))
	k.quad(f.call(a[0]), a[0], a[3], f.call(a[3]), Vector2(1.6, 0.7))
	k.quad(a[3], a[2], f.call(a[2]), f.call(a[3]), Vector2(1.6, 1.6))
	k.paint(Color(0.30, 0.38, 0.44), Kit.CARD)
	for s in [1.0, -1.0]:
		var z: float = s * 0.80
		var p := [Vector3(x0 + 0.42, y0 + 0.08, z + s * 0.045), Vector3(x1 - 0.32, y0 + 0.08, z + s * 0.045), Vector3(x1 - sl - 0.08, y1 - 0.12, z - s * 0.06), Vector3(x0 + sl * 0.7 + 0.12, y1 - 0.12, z - s * 0.06)]
		if s > 0.0: k.quad(p[0], p[1], p[2], p[3])
		else: k.quad(p[1], p[0], p[3], p[2])
	k.paint(Color(0.06, 0.055, 0.055), Kit.CARD)
	for x in [-l * 0.30, l * 0.30]:
		for s in [1.0, -1.0]:
			var keep2 := _put(Transform3D(Basis.IDENTITY if s > 0.0 else Basis(Vector3.UP, PI), Vector3(x, 0.40, s * 0.93)))
			k.disc(0.40, 10, 0.0, false)
			k.xf = keep2
	k.paint(Color(1.0, 0.86, 0.58), Kit.BULB)
	for s in [-0.6, 0.6]:
		k.quad(Vector3(l * 0.5 + 0.02, 0.66, s + 0.16), Vector3(l * 0.5 + 0.02, 0.66, s - 0.16), Vector3(l * 0.5 + 0.02, 0.92, s - 0.16), Vector3(l * 0.5 + 0.02, 0.92, s + 0.16))
	k.paint(Color(1.0, 0.10, 0.05), Kit.NEON)
	for s in [-0.62, 0.62]:
		k.quad(Vector3(-l * 0.5 - 0.02, 0.70, s - 0.18), Vector3(-l * 0.5 - 0.02, 0.70, s + 0.18), Vector3(-l * 0.5 - 0.02, 0.86, s + 0.18), Vector3(-l * 0.5 - 0.02, 0.86, s - 0.18))
	k.sink = 0.0
	k.xf = keep
	return c


# ---------------------------------------------------------------- palms, the avenue and the beach

func _palm(at: Vector3, tall: float, lean: float) -> void:
	var yaw := rng.randf() * TAU
	var keep := _put(_turned(yaw, at))
	k.number = at.y
	k.sink = 0.35
	var top := Vector3(lean, tall, 0)
	for part in 2:
		k.piece(Fire.PALM, 0.7)
		k.paint(Color(0.50, 0.37, 0.24), Kit.LEAF)
		var path := []
		for i in 4:
			var u := (part + i / 3.0) * 0.5
			path.append(Vector3(lean * u * u, tall * u, 0))
		k.tube(path, lerpf(0.34, 0.24, part * 0.6), 7, lerpf(0.27, 0.19, part))
	k.piece(Fire.PALM, 1.6)
	k.sink = 0.2
	for i in 11:
		var a := TAU * i / 11.0 + rng.randf() * 0.3
		var up := rng.randf_range(0.15, 0.9)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		var last := top
		var wide := 0.12
		k.paint(Color(0.20, 0.42, 0.22) * rng.randf_range(0.8, 1.25), Kit.LEAF)
		for j in 5:
			var u := (j + 1) / 5.0
			var p := top + out * 3.5 * u + Vector3.UP * (up * 2.2 * u - 3.1 * u * u)
			var w2: float = [0.44, 0.60, 0.56, 0.38, 0.05][j]
			var dip := Vector3.DOWN * 0.16
			# two halves, so a leaf has a fold along its middle
			k.quad(last - side * wide + dip, last, p, p - side * w2 + dip, Vector2(0.4, 0.8), Vector2(0, u))
			k.quad(last, last + side * wide + dip, p + side * w2 + dip, p, Vector2(0.4, 0.8), Vector2(0, u))
			k.quad(last, last - side * wide + dip, p - side * w2 + dip, p, Vector2(0.4, 0.8), Vector2(0, u))
			k.quad(last + side * wide + dip, last, p, p + side * w2 + dip, Vector2(0.4, 0.8), Vector2(0, u))
			last = p
			wide = w2
	k.sink = 0.0
	k.xf = keep
	palms.append(at + Vector3.UP * tall)


func _avenue() -> void:
	for i in 9:
		for s in [-1.0, 1.0]:
			_palm(Vector3(-20.0 - i * 12.2 + rng.randf_range(-0.8, 0.8), 0, 24.0 + s * 9.6), rng.randf_range(8.0, 11.0), rng.randf_range(-1.2, 1.2))
		if i % 3 == 2:
			_done("avenue %d" % i, 4.0)
	# low garden walls of painted cloth, and card hedges between the palms
	for i in 8:
		for s in [-1.0, 1.0]:
			var keep := _put(_turned(0.0 if s < 0.0 else PI, Vector3(-26.0 - i * 12.2, 0, 24.0 + s * 12.4)))
			k.number = 0.0
			if i % 2 == 0:
				k.flat(8.0, 1.5, 2, 1, Fire.CANVAS, Color(0.80, 0.72, 0.58), Kit.CANVAS, 0.4)
				k.piece(Fire.WOOD, 0.3)
				k.paint(RAW, Kit.BEAM)
				k.beam(Vector3(-3.9, 0, -0.1), Vector3(-3.9, 1.6, -0.1), 0.12)
				k.beam(Vector3(3.9, 0, -0.1), Vector3(3.9, 1.6, -0.1), 0.12)
			else:
				k.piece(Fire.CARD, 0.5)
				k.sink = 0.7
				k.paint(Color(0.20, 0.36, 0.20), Kit.LEAF)
				k.box(Vector3(0, 0.6, 0), Vector3(7.0, 1.2, 0.9))
				k.sink = 0.0
			k.xf = keep
	# four little villas behind the palms, card and cloth
	for q: Array in [[-38.0, 41.5, PI, Color(0.84, 0.66, 0.50)], [-66.0, 6.6, 0.0, Color(0.70, 0.76, 0.66)], [-92.0, 41.6, PI, Color(0.82, 0.78, 0.60)], [-108.0, 6.2, 0.0, Color(0.78, 0.56, 0.52)]]:
		_house(_turned(q[2], Vector3(q[0], 0, q[1])), 11.0, 5.4, 1, q[3], Color(0.88, 0.84, 0.74), 3, "", NEON_GOLD, Color(0, 0, 0, 0), true)
	_done("villas", 6.0)


func _beach() -> void:
	# the sand is paper, in long torn sheets
	for i in 9:
		for j in 2:
			var x0 := -157.0 + j * 9.0
			var z0 := -44.0 + i * 13.0
			if absf(z0 + 6.5 - 24.0) < 10.0 and j == 1:
				continue
			k.piece(Fire.PAPER, 0.7)
			k.paint(Color(0.80, 0.68, 0.48) * rng.randf_range(0.9, 1.05), Kit.SAND)
			for a in 3:
				for b in 4:
					var p := []
					for q: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]:
						var x := x0 + (a + q.x) * 2.9
						var z := z0 + (b + q.y) * 3.1
						p.append(on(x, z) + Vector3.UP * (0.10 + 0.10 * sin(x * 1.9) * sin(z * 1.3)))
					k.quad(p[0], p[1], p[2], p[3], Vector2(2.9, 3.1))
	# parasols
	for i in 8:
		var at := on(-147.0 + (i % 2) * 5.0, -38.0 + i * 6.2 + (34.0 if i > 3 else 0.0))
		var keep := _put(Transform3D(Basis(Vector3.RIGHT, 0.12), at))
		k.piece(Fire.PAPER, 0.4)
		k.number = at.y
		for q in 8:
			var a := TAU * q / 8.0
			var b := TAU * (q + 1) / 8.0
			k.paint([Color(0.82, 0.28, 0.22), Color(0.92, 0.86, 0.72)][q % 2] if i % 2 == 0 else [Color(0.24, 0.50, 0.56), Color(0.92, 0.80, 0.46)][q % 2], Kit.PAPER)
			var p0 := Vector3(cos(a) * 1.6, 2.1, sin(a) * 1.6)
			var p1 := Vector3(cos(b) * 1.6, 2.1, sin(b) * 1.6)
			k.quad(p1, p0, Vector3(0, 2.75, 0.01), Vector3(0, 2.75, 0))
			k.quad(p0, p1, Vector3(0, 2.72, 0), Vector3(0, 2.72, 0.01))
		k.paint(RAW, Kit.BEAM)
		k.beam(Vector3(0, 0, 0), Vector3(0, 2.7, 0), 0.07)
		k.xf = keep
	for i in 7:
		_palm(on(-131.0 + rng.randf_range(-2.0, 2.0), -44.0 + i * 15.0 + (12.0 if i > 3 else 0.0)), rng.randf_range(7.5, 10.0), rng.randf_range(-1.6, 1.6))
	_done("beach", 4.0)
	_pier()
	_wheel()


func _pier() -> void:
	var y := 1.5
	k.number = -1.6
	for i in 7:
		var x := -150.0 - i * 7.6
		k.piece(Fire.WOOD, 1.0)
		k.sink = 0.4
		k.paint(Color(0.55, 0.42, 0.30), Kit.PLANK)
		k.box(Vector3(x, y, 24.0), Vector3(7.6, 0.24, 9.0), 0b111111)
		k.piece(Fire.WOOD, 0.4)
		k.paint(RAW, Kit.BEAM)
		for z in [20.2, 27.8]:
			k.beam(Vector3(x, -1.8, z), Vector3(x, y, z), 0.34)
			k.beam(Vector3(x - 3.6, -1.0, z), Vector3(x + 3.6, y - 0.2, z), 0.14)
		for z in [19.6, 28.4]:
			k.beam(Vector3(x - 3.8, y + 1.0, z), Vector3(x + 3.8, y + 1.0, z), 0.12)
			k.beam(Vector3(x - 3.6, y, z), Vector3(x - 3.6, y + 1.1, z), 0.12)
			k.beam(Vector3(x, y, z), Vector3(x, y + 1.1, z), 0.12)
			k.paint(Color(1.0, 0.72, 0.38), Kit.BULB)
			k.box(Vector3(x, y + 1.3, z), Vector3(0.2, 0.2, 0.2), 0b110111)
			k.paint(RAW, Kit.BEAM)
	k.sink = 0.0
	# the arcade at the far end
	_house(_turned(PI * 0.5, Vector3(-199.0, y, 24.0)), 8.4, 5.6, 1, Color(0.30, 0.46, 0.56), Color(0.90, 0.80, 0.60), 2, "ARCADE", NEON_PINK, Color(0.76, 0.30, 0.22), true)
	_done("pier", 6.0)


func _wheel() -> void:
	# the two frames that hold it
	var legs: Array[int] = []
	k.number = 0.0
	for s in [-1.0, 1.0]:
		for d in [-1.0, 1.0]:
			legs.append(k.piece(Fire.WOOD, 0.8))
			k.paint(Color(0.80, 0.74, 0.62), Kit.BEAM)
			k.beam(on(WHEEL.x + d * 5.4, WHEEL.z + s * 2.9), WHEEL + Vector3(0, 0, s * 1.7), 0.42)
			k.beam(Vector3(WHEEL.x + d * 3.0, 5.6, WHEEL.z + s * 2.3), Vector3(WHEEL.x, 3.6, WHEEL.z + s * 2.5), 0.2)
	_crate(on(WHEEL.x + 7.6, WHEEL.z + 4.4), 1.2, 0.3)
	_crate(on(WHEEL.x + 6.4, WHEEL.z + 5.6), 1.0, 0.7, Fire.CARD)
	_papers(on(WHEEL.x + 5.4, WHEEL.z + 3.0), 1.4, 26)
	_done("wheel frame")
	var m := _mover(Fire.Mover.ROLL, "wheel")
	wheel = m
	k.mover = m.id
	var keep := _put(Transform3D(Basis.IDENTITY, WHEEL))
	var parts := 12
	for i in parts:
		var a0 := TAU * i / parts
		var a1 := TAU * (i + 1) / parts
		k.piece(Fire.WOOD, 0.8)
		for z in [-1.1, 1.1]:
			k.paint(Color(0.84, 0.32, 0.26) if i % 2 == 0 else Color(0.92, 0.84, 0.68), Kit.PAINT)
			for h in 2:
				var a := lerpf(a0, a1, h * 0.5)
				var b := lerpf(a0, a1, (h + 1) * 0.5)
				k.beam(Vector3(cos(a), sin(a), 0) * WHEEL_R + Vector3(0, 0, z), Vector3(cos(b), sin(b), 0) * WHEEL_R + Vector3(0, 0, z), 0.34)
				k.beam(Vector3(cos(a), sin(a), 0) * WHEEL_R * 0.62 + Vector3(0, 0, z), Vector3(cos(b), sin(b), 0) * WHEEL_R * 0.62 + Vector3(0, 0, z), 0.16)
			k.paint(Color(0.88, 0.82, 0.70), Kit.PAINT)
			k.beam(Vector3(0, 0, z * 0.6), Vector3(cos(a0), sin(a0), 0) * WHEEL_R + Vector3(0, 0, z), 0.18)
			k.paint([Color(1.0, 0.72, 0.36), NEON_PINK, NEON_BLUE][i % 3], Kit.BULB, fmod(i / 4.0, 1.0) + 0.001)
			for h in 4:
				var a := lerpf(a0, a1, h * 0.25)
				k.box(Vector3(cos(a), sin(a), 0) * (WHEEL_R - 0.05) + Vector3(0, 0, z * 1.22), Vector3(0.24, 0.24, 0.16), 0b111111)
		k.beam(Vector3(cos(a0), sin(a0), 0) * WHEEL_R - Vector3(0, 0, 1.1), Vector3(cos(a0), sin(a0), 0) * WHEEL_R + Vector3(0, 0, 1.1), 0.14)
		# the little cars, bright card, a bit inside the rim so it can roll
		k.piece(Fire.CARD, 0.5)
		k.paint(CAR_COLOURS[i % 8], Kit.CARD)
		var c := Vector3(cos(a0), sin(a0), 0) * (WHEEL_R - 1.5)
		k.box(c, Vector3(1.3, 1.2, 1.5), 0b111111)
	k.inert()
	k.paint(Color(0.2, 0.2, 0.21), Kit.METAL)
	k.beam(Vector3(0, 0, -1.9), Vector3(0, 0, 1.9), 0.6)
	k.xf = keep
	k.mover = 0
	m.pivot = WHEEL
	m.legs = PackedInt32Array(legs)
	m.need = 0.42
	_done("wheel", 170.0)


# ---------------------------------------------------------------- the freeway

func _road_path(list: Array, step: float) -> Array:
	var out := []
	for i in list.size() - 1:
		var a: Vector2 = list[i]
		var b: Vector2 = list[i + 1]
		var n := maxi(int(a.distance_to(b) / step), 1)
		for j in n:
			out.append(a.lerp(b, float(j) / n))
	return out


func _freeway() -> void:
	var line := _road_path([Vector2(24, 122), Vector2(52, 119.5), Vector2(78, 115), Vector2(103, 104), Vector2(124, 88), Vector2(139, 68), Vector2(147, 48), Vector2(149, 36)], 5.7)
	var which := 0
	for i in line.size():
		var p: Vector2 = line[i]
		var q: Vector2 = line[mini(i + 1, line.size() - 1)] if i < line.size() - 1 else p + (p - line[i - 1])
		var d := (q - p).normalized()
		var s := Vector2(-d.y, d.x)
		for lane in 3:
			var at := p + s * ((lane - 1) * 3.6) + d * rng.randf_range(-0.35, 0.35)
			_car(_turned(-atan2(d.y, d.x) + rng.randf_range(-0.04, 0.04), on(at.x, at.y)), which)
			which += 1
		# a low wall of concrete at both sides: it does not burn
		k.inert()
		k.paint(Color(0.46, 0.45, 0.43), Kit.STONE)
		for w in [-1.0, 1.0]:
			var a: Vector2 = p + s * w * 7.6
			var b: Vector2 = q + s * w * 7.6
			k.beam(on(a.x, a.y) + Vector3.UP * 0.4, on(b.x, b.y) + Vector3.UP * 0.4, 0.3, 0.8)
		if i % 9 == 8:
			_done("freeway %d" % i)
	# a big sign over the road
	for q: Array in [[78.0, 115.6, 0.36, "DOWNTOWN", 0.86], [139.0, 67.0, 1.0, "NO EXIT", 0.86]]:
		var keep := _put(_turned(-PI * 0.5 + float(q[2]), Vector3(q[0], 0, q[1])))
		k.number = 0.0
		k.piece(Fire.WOOD, 0.8)
		k.sink = 0.5
		k.paint(RAW, Kit.BEAM)
		k.beam(Vector3(-8.4, 0, 0), Vector3(-8.4, 7.4, 0), 0.3)
		k.beam(Vector3(8.4, 0, 0), Vector3(8.4, 7.4, 0), 0.3)
		k.beam(Vector3(-8.4, 7.2, 0), Vector3(8.4, 7.2, 0), 0.3)
		k.beam(Vector3(-8.4, 5.0, 0), Vector3(8.4, 5.0, 0), 0.2)
		k.sink = 0.0
		k.xf = keep
		keep = _put(_turned(-PI * 0.5 + float(q[2]), Vector3(q[0], 4.6, q[1])))
		k.flat(9.5, 2.8, 2, 1, Fire.WOOD, Color(0.12, 0.34, 0.26), Kit.PAINT, 0.6)
		k.paint(Color(0.92, 0.90, 0.80), Kit.PAINT)
		k.words(q[3], Vector3(0, 0.85, 0.05), q[4], 0.15, true)
		k.xf = keep
	_done("freeway end")


# ---------------------------------------------------------------- downtown

func _downtown() -> void:
	for i in TOWERS.size():
		_tower(i)
		_done("tower %d" % i, 60.0)
	# lower blocks between them, held up by beams like the rest
	for q: Array in [[112.0, 6.0, PI, 12.0, 12.0, 3, Color(0.60, 0.46, 0.36), "BANK", NEON_GOLD, 0], [120.0, -34.0, 0.0, 11.0, 9.0, 2, Color(0.44, 0.50, 0.52), "GRILL", NEON_RED, 1],
			[154.0, -34.0, 0.4, 12.0, 11.0, 3, Color(0.56, 0.52, 0.42), "NEWS", NEON_BLUE, 0], [156.0, 26.0, PI, 12.0, 10.0, 2, Color(0.50, 0.38, 0.42), "BOWL", NEON_PINK, 2],
			[114.0, 32.0, PI, 13.0, 11.0, 3, Color(0.42, 0.44, 0.40), "GARAGE", NEON_GREEN, 1], [184.0, 34.0, PI + 0.5, 12.0, 9.0, 2, Color(0.62, 0.52, 0.40), "PAWN", NEON_GOLD, 0]]:
		_house(_turned(q[2], Vector3(q[0], 0, q[1])), q[3], q[4], q[5], q[6], Color(0.86, 0.78, 0.62), q[9], q[7], q[8], Color(0.5, 0.2, 0.2) if q[9] == 1 else Color(0, 0, 0, 0), true)
	_done("blocks", 8.0)
	for q: Array in [[106.0, -13.0, 0.0], [116.0, -16.0, PI], [128.0, -14.5, 0.0], [84.0, -14.0, PI], [72.0, -11.0, 0.0], [146.0, -16.0, 0.1]]:
		_car(_turned(q[2], Vector3(q[0], 0, q[1])), int(q[0]))
	for i in 16:
		var a := rng.randf() * TAU
		var p := Vector3(136 + cos(a) * rng.randf_range(18, 46), 0, -18 + sin(a) * rng.randf_range(14, 40))
		_crate(p, rng.randf_range(0.9, 1.6), rng.randf(), Fire.WOOD if i % 2 else Fire.CARD)
	_done("downtown things")


# A tower of plywood sheets on a wooden frame, windows painted on or cut out with lamps behind.
func _tower(i: int) -> void:
	var r: Array = TOWERS[i]
	var w: float = r[2]
	var h: float = r[3]
	var at := Vector3(r[0], 0, r[1])
	var m := _mover(Fire.Mover.TOPPLE, "tower %d" % i)
	towers.append(m)
	k.mover = m.id
	k.number = 0.0
	var rows := maxi(roundi(h / 6.6), 3)
	var legs: Array[int] = []
	for side in 4:
		var keep := _put(_turned(side * PI * 0.5, at) * Transform3D(Basis.IDENTITY, Vector3(0, 0, w * 0.5)))
		var made := k.flat(w, h, 2, rows, Fire.WOOD, r[4], 15, 1.0, float(i) + side * 0.25 + 0.01, true)
		legs.append_array(made.slice(0, 4))
		# corner boards and ledges
		k.cell = made[made.size() - 1]
		k.paint(_shade(r[4], 1.35), Kit.PAINT)
		k.box(Vector3(0, h, 0.1), Vector3(w + 0.8, 0.7, 0.7), 0b111111)
		for j in range(1, 4):
			var y := h * j / 4.0
			k.cell = made[clampi(int(y / h * rows), 0, rows - 1) * 2]
			k.box(Vector3(0, y, 0.1), Vector3(w + 0.4, 0.35, 0.4), 0b111111)
		k.xf = keep
	var keep := _put(Transform3D(Basis.IDENTITY, at))
	k.piece(Fire.WOOD, 0.6)
	k.paint(RAW, Kit.PLANK)
	k.box(Vector3(0, h - 0.4, 0), Vector3(w, 0.2, w), 0b111111)
	match int(r[5]):
		1:  # a stepped crown
			for s in 3:
				k.piece(Fire.WOOD, 0.6)
				k.paint(_shade(r[4], 1.15), Kit.PAINT)
				var q := w * (0.76 - s * 0.22)
				k.box(Vector3(0, h + 1.3 + s * 2.4, 0), Vector3(q, 2.6, q), 0b110111)
			k.paint(NEON_BLUE, Kit.NEON, 0.3)
			k.beam(Vector3(0, h + 7.2, 0), Vector3(0, h + 11.5, 0), 0.2)
		2:  # a water tank on legs
			k.piece(Fire.WOOD, 0.8)
			k.paint(RAW, Kit.BEAM)
			for x in [-1.6, 1.6]:
				for z in [-1.6, 1.6]:
					k.beam(Vector3(x, h, z), Vector3(x * 0.8, h + 3.2, z * 0.8), 0.24)
			k.paint(Color(0.48, 0.34, 0.24), Kit.PLANK)
			var keep2 := _put(Transform3D(Basis.IDENTITY, Vector3(0, h + 3.2, 0)))
			k.lathe([Vector2(0, 0), Vector2(2.1, 0), Vector2(2.1, 3.2), Vector2(2.3, 3.2), Vector2(0, 4.8)], 12)
			k.xf = keep2
		3:  # a name on the roof
			k.piece(Fire.WOOD, 0.8)
			k.paint(RAW, Kit.BEAM)
			for x in [-4.4, 0.0, 4.4]:
				k.beam(Vector3(x, h, 0.4), Vector3(x, h + 5.4, 0.4), 0.2)
				k.beam(Vector3(x, h + 4.6, 0.4), Vector3(x, h, -2.6), 0.16)
			k.paint(NEON_RED if i == 4 else NEON_GOLD, Kit.NEON, 0.6)
			var word := "GRAND" if i == 4 else "STARS"
			k.words(word, Vector3(0, h + 1.0, 0.7), 2.9, 0.12)
			var keep2 := _put(_turned(PI, Vector3.ZERO))
			k.words(word, Vector3(0, h + 1.0, -0.1), 2.9, 0.12)
			k.xf = keep2
		4:  # the tallest: a spire with a ball of light
			for s in 2:
				k.piece(Fire.WOOD, 0.8)
				k.paint(_shade(r[4], 1.2), Kit.PAINT)
				var q := w * (0.7 - s * 0.26)
				k.box(Vector3(0, h + 2.0 + s * 4.0, 0), Vector3(q, 4.2, q), 0b110111)
			k.piece(Fire.WOOD, 0.5)
			k.paint(Color(0.80, 0.68, 0.42), Kit.PAINT)
			k.tube([Vector3(0, h + 8.0, 0), Vector3(0, h + 17.0, 0)], 0.7, 6, 0.08)
			k.paint(NEON_PINK, Kit.NEON, 0.1)
			for y in [h + 4.1, h + 8.1]:
				var q2: float = w * (0.36 if y < h + 5.0 else 0.23)
				k.tube([Vector3(-q2, y, -q2), Vector3(q2, y, -q2), Vector3(q2, y, q2), Vector3(-q2, y, q2), Vector3(-q2, y, -q2)], 0.10, 5)
	k.xf = keep
	k.mover = 0
	m.pivot = at
	m.tall = h
	m.time = 3.2 + h * 0.055
	m.long = m.time + 3.0
	m.need = 0.42
	m.legs = PackedInt32Array(legs)
	var next: Array = TOWERS[i + 1] if i + 1 < TOWERS.size() else [40.0 + 60.0, -40.0]
	var to := Vector3(next[0], 0, next[1]) - at
	m.dir = to.normalized()
	m.most = 1.53
	if i + 1 < TOWERS.size():
		# it hits the next one at this angle
		var gap := to.length() - w * 0.5 - float(next[2]) * 0.5
		m.hook = clampf(asin(clampf(gap / h, 0.0, 1.0)), 0.2, 1.2)
	m.pivot = at + m.dir * w * 0.5


# ---------------------------------------------------------------- the diner and its donut

func _diner() -> void:
	var y := height(DINER.x, DINER.z)
	var at := Vector3(DINER.x, y, DINER.z)
	var t := _turned(-0.7, at)
	var keep := _put(t)
	k.number = y - 2.0
	# a long low box: this one has sides, because you see it from everywhere
	var legs: Array[int] = []
	k.inert()
	k.paint(Color(0.44, 0.42, 0.40), Kit.STONE)
	k.box(Vector3(0, -1.5, 0), Vector3(17.0, 3.2, 10.0))
	for side in 4:
		var w := 15.0 if side % 2 == 0 else 8.0
		var d := 4.0 if side % 2 == 0 else 7.5
		var keep2 := _put(_turned(side * PI * 0.5, Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, d)))
		var made := k.flat(w, 4.0, 4 if side % 2 == 0 else 2, 1, Fire.WOOD, Color(0.80, 0.74, 0.62), Kit.PAINT)
		legs.append_array(made)
		for i in (4 if side % 2 == 0 else 2):
			k.cell = made[i]
			var x := -w * 0.5 + w * (i + 0.5) / made.size()
			_window(x, 2.2, w / made.size() - 0.6, 1.7, Color(0.70, 0.22, 0.20), LIT[0], 1.2)
			k.paint(Color(0.72, 0.20, 0.18), Kit.PAINT)
			k.box(Vector3(x, 0.55, 0.06), Vector3(w / made.size(), 0.5, 0.1), 0b010111)
			k.paint(NEON_PINK, Kit.NEON, 0.5)
			k.box(Vector3(x, 3.72, 0.16), Vector3(w / made.size(), 0.09, 0.09), 0b010111)
		k.xf = keep2
	k.piece(Fire.WOOD, 0.8)
	k.paint(Color(0.66, 0.62, 0.54), Kit.PLANK)
	k.box(Vector3(0, 4.1, 0), Vector3(15.8, 0.3, 8.8), 0b111111)
	k.piece(Fire.WOOD, 0.6)
	k.paint(NEON_BLUE, Kit.NEON, 0.8)
	k.words("DINER", Vector3(-3.4, 4.6, 4.2), 1.6, 0.075)
	k.paint(RAW, Kit.BEAM)
	for x in [-6.6, -0.4]:
		k.beam(Vector3(x, 4.2, 4.1), Vector3(x, 6.4, 4.1), 0.12)
	# the cradle the donut stands in
	for x in [1.0, 5.4]:
		legs.append(k.piece(Fire.WOOD, 0.4))
		k.paint(RAW, Kit.BEAM)
		k.beam(Vector3(x, 4.2, -1.2), Vector3(3.2 + (x - 3.2) * 0.75, 5.4, -1.2), 0.24)
		k.beam(Vector3(x, 4.2, 1.2), Vector3(3.2 + (x - 3.2) * 0.75, 5.4, 1.2), 0.24)
	k.xf = keep
	_done("diner", 5.0)
	# the donut stands on its edge
	var m := _mover(Fire.Mover.ROLL, "donut")
	donut = m
	k.mover = m.id
	var mid := t * Vector3(3.2, 7.0, 0)
	keep = _put(Transform3D(t.basis, mid))
	k.number = mid.y - 3.0
	for i in 8:
		# eight bites of it, each a cell
		k.piece(Fire.CARD, 0.9)
		_donut_part(TAU * i / 8.0, TAU * (i + 1) / 8.0)
	k.xf = keep
	k.mover = 0
	m.pivot = mid
	m.rest_yaw = -0.7
	m.legs = PackedInt32Array(legs)
	m.need = 0.30
	_done("donut", 220.0)
	# a menu board, a few card cars in front
	_car(_turned(0.5, on(DINER.x - 11.0, DINER.z + 6.0)), 3)
	_car(_turned(0.9, on(DINER.x - 6.0, DINER.z + 11.0)), 8)
	_papers(on(DINER.x - 8.0, DINER.z + 2.0), 1.3, 20)
	_crate(on(DINER.x + 6.0, DINER.z + 9.0), 1.3, 0.2)
	_done("diner things")


const DONUT_R := 2.05
const DONUT_FAT := 0.85

func _donut_part(a0: float, a1: float) -> void:
	var first := k.v.size()
	var su := 4
	var sv := 12
	for i in su + 1:
		var a := lerpf(a0, a1, float(i) / su)
		var out := Vector3(cos(a), sin(a), 0)
		for j in sv + 1:
			var b := TAU * j / sv
			var nn := out * cos(b) + Vector3.BACK * sin(b)
			# pink icing on both faces, with a wavy edge; dough round the rim
			var ice := absf(sin(b)) > 0.42 + 0.16 * sin(a * 9.0)
			k.paint(Color(0.96, 0.42, 0.58) if ice else Color(0.72, 0.46, 0.22), Kit.CARD)
			k.point(out * (DONUT_R + DONUT_FAT * cos(b)) + Vector3.BACK * DONUT_FAT * sin(b), nn, Vector2(a * 2.0, b))
	k._weave(first, su + 1, sv + 1)
	for i in 7:
		var a := lerpf(a0, a1, rng.randf())
		var b := rng.randf_range(0.6, 2.4) * (1.0 if rng.randf() < 0.5 else -1.0)
		var out := Vector3(cos(a), sin(a), 0)
		var nn := out * cos(b) + Vector3.BACK * sin(b)
		var p := out * DONUT_R + nn * (DONUT_FAT + 0.03)
		k.paint([Color(1, 0.9, 0.3), Color(0.3, 0.8, 0.9), Color(0.95, 0.95, 0.9), Color(0.5, 0.85, 0.35)][rng.randi() % 4], Kit.CARD)
		var d := nn.cross(Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5)).normalized() * 0.16
		k.beam(p - d, p + d, 0.08)


# ---------------------------------------------------------------- the hill and its letters

func _hill() -> void:
	# painted cloth over a wooden frame, in squares. The fire crawls over it in a long bright line.
	for j in 9:
		for i in 19:
			var x0 := -92.0 + i * 12.0
			var z0 := -206.0 + j * 11.0
			var c := Vector2(x0 + 6.0, z0 + 5.5)
			if height(c.x, c.y) < 2.0 or c.length() > LIMIT - 4.0:
				continue
			k.piece(Fire.CARD, 0.8)
			k.paint(Color(0.30, 0.38, 0.22).lerp(Color(0.46, 0.40, 0.24), rng.randf()), Kit.CANVAS)
			for a in 3:
				for b in 3:
					var p := []
					for q: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]:
						var x := x0 + (a + q.x) * 4.0
						var z := z0 + (b + q.y) * 3.667
						p.append(on(x, z) + Vector3.UP * (0.22 + 0.16 * sin(x * 0.6) * cos(z * 0.7)))
					k.quad(p[0], p[1], p[2], p[3], Vector2(4, 3.667), Vector2(a * 4.0, b * 3.667))
		_done("hill %d" % j)
	# bushes of green paper
	for i in 60:
		var x := rng.randf_range(-70.0, 120.0)
		var z := rng.randf_range(-196.0, -112.0)
		if height(x, z) < 3.0 or Vector2(x, z).length() > LIMIT - 6.0 or (z > -160.0 and z < -138.0 and x > -26.0 and x < 76.0):
			continue
		k.piece(Fire.TUFT, 0.4)
		k.paint(Color(0.16, 0.30, 0.16) * rng.randf_range(0.8, 1.3), Kit.LEAF)
		var keep := _put(Transform3D(Basis.IDENTITY, on(x, z)))
		var s := rng.randf_range(0.7, 1.7)
		k.lathe([Vector2(0.3 * s, 0), Vector2(0.95 * s, 0.4 * s), Vector2(0.8 * s, 1.0 * s), Vector2(0.0, 1.4 * s)], 7)
		k.xf = keep
	_done("bushes")


func _letters() -> void:
	var k6 := SIGN_TALL / 6.0
	var step := 5.9 * k6
	var x := 25.0 - step * (LETTERS.length() - 0.5) * 0.5 - 1.0
	for i in LETTERS.length():
		if i == LETTERS.length() - 1:
			x += k6 * 1.6  # a gap before the 9
		var at := on(x + 2.0 * k6, -149.0)
		var m := _mover(Fire.Mover.TOPPLE, "letter " + LETTERS[i])
		letters.append(m)
		k.mover = m.id
		k.number = at.y
		var keep := _put(Transform3D(Basis.IDENTITY, at + Vector3(-2.0 * k6, 1.6, 0)))
		var legs: Array[int] = []
		for line: Array in Kit.strokes(LETTERS[i], SIGN_TALL):
			for q in line.size() - 1:
				k.piece(Fire.WOOD, 1.2)
				k.paint(Color(0.95, 0.93, 0.88), Kit.PLANK, 0.75)
				var a: Vector3 = line[q]
				var b: Vector3 = line[q + 1]
				var d := (b - a).normalized()
				var mid := (a + b) * 0.5
				var kp := _put(Transform3D(Basis(d, Vector3(-d.y, d.x, 0), Vector3.BACK), mid))
				k.box(Vector3.ZERO, Vector3(a.distance_to(b) + 1.5, 1.75, 0.5), 0b111111)
				k.xf = kp
		for s in [0.4, 3.6]:
			legs.append(k.piece(Fire.WOOD, 0.8))
			k.paint(RAW, Kit.BEAM)
			k.beam(Vector3(s * k6, -2.4, -0.5), Vector3(s * k6, SIGN_TALL * 0.9, -0.5), 0.3)
			k.beam(Vector3(s * k6, SIGN_TALL * 0.7, -0.6), Vector3(s * k6, -1.0, -4.6), 0.24)
			k.beam(Vector3(s * k6, SIGN_TALL * 0.35, -0.6), Vector3(s * k6, -1.4, -2.6), 0.2)
		k.xf = keep
		k.mover = 0
		m.legs = PackedInt32Array(legs)
		m.need = 0.4 if i == 0 else 0.6
		m.tall = SIGN_TALL
		m.time = 2.9
		m.long = 6.0
		m.pivot = Vector3(x + 4.2 * k6, at.y + 0.8, -149.0)
		letter_feet.append(m.pivot)
		m.dir = Vector3.RIGHT
		m.most = 1.36
		m.hook = 0.34
		x += step
	_done("letters", 14.0)
	_film_lamp(on(-8.0, -122.0), on(0.0, -149.0) + Vector3.UP * 6.0, 3.0, true)
	_film_lamp(on(26.0, -118.0), on(25.0, -149.0) + Vector3.UP * 6.0, 3.0, true)
	_film_lamp(on(60.0, -122.0), on(52.0, -149.0) + Vector3.UP * 6.0, 3.0, true)
	_done("hill lamps")


# ---------------------------------------------------------------- the gorilla

# Twelve metres of clockwork that was never finished: an iron frame with cogs, wrapped in canvas.
func _gorilla() -> void:
	var t := _turned(0.62, GORILLA)
	var keep := _put(t)
	k.number = 0.0
	var iron := Color(0.24, 0.25, 0.28)
	var brass := Color(0.62, 0.46, 0.20)
	k.inert()
	k.paint(iron, Kit.METAL)
	# the frame: short legs, a big chest, a small head
	for s in [-1.0, 1.0]:
		k.beam(Vector3(s * 1.9, 0, 0.3), Vector3(s * 1.6, 2.2, -0.2), 0.6)
		k.beam(Vector3(s * 1.6, 2.2, -0.2), Vector3(s * 1.2, 4.2, 0), 0.55)
		k.box(Vector3(s * 2.0, 0.3, 0.8), Vector3(1.5, 0.6, 2.4))
	k.beam(Vector3(0, 3.8, 0), Vector3(0, 10.0, -0.2), 0.7)
	for y in [4.6, 5.8, 7.0, 8.2]:
		var r: float = {4.6: 1.7, 5.8: 2.1, 7.0: 2.6, 8.2: 2.7}[y]
		var hoop := []
		for i in 13:
			var a := TAU * i / 12.0
			hoop.append(Vector3(cos(a) * r, y, sin(a) * r * 0.72))
		k.tube(hoop, 0.13, 5)
	k.beam(Vector3(-3.2, 8.7, -0.1), Vector3(3.2, 8.7, -0.1), 0.6)
	k.paint(brass, Kit.METAL)
	for q: Array in [[Vector3(0.6, 6.6, 1.5), 0.9], [Vector3(-0.7, 7.6, 1.5), 0.7], [Vector3(0.3, 5.2, 1.3), 0.55]]:
		var kp := _put(Transform3D(Basis.IDENTITY, q[0]))
		k.disc(q[1], 14)
		for i in 10:
			var a := TAU * i / 10.0
			k.box(Vector3(cos(a), sin(a), 0) * float(q[1]), Vector3(0.2, 0.2, 0.12), 0b111111)
		k.xf = kp
	# the head, with a jaw like a drawer
	k.paint(iron, Kit.METAL)
	k.box(Vector3(0, 10.6, 0.4), Vector3(1.5, 1.4, 1.5), 0b111111)
	k.box(Vector3(0, 9.95, 1.15), Vector3(1.3, 0.5, 1.0), 0b111111)
	k.box(Vector3(0, 11.0, 1.2), Vector3(1.6, 0.25, 0.35), 0b111111)
	# canvas, patched, not quite all of him
	var fur := Color(0.40, 0.33, 0.27)
	for part in 6:
		for level in 3:
			if part == 1 and level == 1:
				continue  # the part they never got to
			gorilla_cells.append(k.piece(Fire.CANVAS, 1.4))
			k.paint(_shade(fur, rng.randf_range(0.8, 1.25)), Kit.CANVAS)
			var ys := [3.6, 5.4, 7.4, 9.5]
			var rs := [1.9, 2.4, 3.05, 2.2]
			var first := k.v.size()
			for j in 4:
				var u := (level * 3 + j) / 9.0 * 3.0
				var y := lerpf(ys[int(minf(u, 2.0))], ys[int(minf(u, 2.0)) + 1], u - int(minf(u, 2.0)))
				var r := lerpf(rs[int(minf(u, 2.0))], rs[int(minf(u, 2.0)) + 1], u - int(minf(u, 2.0)))
				for i in 4:
					var a := TAU * (part + i / 3.0) / 6.0
					var d := Vector3(cos(a), 0, sin(a) * 0.8)
					k.point(d * (r + 0.12 * sin(a * 9.0 + y * 2.0)) + Vector3.UP * y, d.normalized(), Vector2(a * 2.5, y))
			k._weave(first, 4, 4)
	gorilla_cells.append(k.piece(Fire.CANVAS, 1.2))
	k.paint(_shade(fur, 0.9), Kit.CANVAS)
	var kh := _put(Transform3D(Basis.IDENTITY, Vector3(0, 10.0, 0.2)))
	k.lathe([Vector2(1.1, -0.3), Vector2(1.35, 0.5), Vector2(1.2, 1.3), Vector2(0.55, 1.95), Vector2(0.0, 2.05)], 10)
	k.xf = kh
	for s in [-1.0, 1.0]:
		gorilla_cells.append(k.piece(Fire.CANVAS, 0.8))
		k.paint(_shade(fur, 0.85), Kit.CANVAS)
		k.tube([Vector3(s * 1.95, 0.6, 0.3), Vector3(s * 1.75, 2.2, 0.0), Vector3(s * 1.35, 4.0, 0)], 0.95, 8, 1.15)
	# his arms are movers: they swing about the shoulder
	for s in [-1.0, 1.0]:
		var m := _mover(Fire.Mover.SWING, "arm")
		arms.append(m)
		k.mover = m.id
		var sh := Vector3(s * 3.3, 8.7, 0)
		var elbow := Vector3(s * 4.7, 6.2, 0.7)
		var hand := Vector3(s * 4.4, 3.4, 2.0)
		k.inert()
		k.paint(iron, Kit.METAL)
		k.beam(sh, elbow, 0.45)
		k.beam(elbow, hand, 0.4)
		k.paint(brass, Kit.METAL)
		for p: Vector3 in [sh, elbow]:
			var kp := _put(Transform3D(Basis(Vector3.UP, s * 0.5), p))
			k.lathe([Vector2(0, -0.45), Vector2(0.5, -0.45), Vector2(0.5, 0.45), Vector2(0, 0.45)], 10)
			k.xf = kp
		k.paint(iron, Kit.METAL)
		for f in 4:
			k.beam(hand, hand + Vector3(s * (f - 1.5) * 0.32, -0.95, 0.35), 0.2)
		gorilla_cells.append(k.piece(Fire.CANVAS, 0.9))
		k.paint(_shade(fur, 1.05), Kit.CANVAS)
		k.tube([sh.lerp(elbow, 0.1), sh.lerp(elbow, 0.5), elbow], 0.95, 8, 0.75)
		if s > 0.0:
			gorilla_cells.append(k.piece(Fire.CANVAS, 0.8))
			k.tube([elbow, elbow.lerp(hand, 0.5), hand], 0.8, 8, 0.7)
		k.mover = 0
		m.pivot = t * sh
		m.axis = (t.basis * Vector3(0, 0, 1)).normalized() if s > 0.0 else (t.basis * Vector3(1, 0, 0)).normalized()
		# the right one waves, high up; the left one only swings along
		m.lift = 2.35 if s > 0.0 else 0.0
		m.wide = 0.42 if s > 0.0 else 0.30
		m.rate = 4.2 if s > 0.0 else 2.1
		m.long = 34.0
		m.tail = 33.0
	k.xf = keep
	_done("gorilla", 9.0)
	# the scaffold round him, with a painted board
	keep = _put(t)
	k.number = 0.0
	for x in [-5.6, 5.6]:
		for z in [-3.6, 3.4]:
			k.piece(Fire.WOOD, 0.6)
			k.sink = 0.5
			k.paint(RAW, Kit.BEAM)
			k.beam(Vector3(x, 0, z), Vector3(x, 10.4, z), 0.24)
			k.beam(Vector3(x, 0.3, z), Vector3(x, 5.0, -z * 0.98), 0.14)
			k.beam(Vector3(x, 5.2, z), Vector3(x, 10.0, -z * 0.98), 0.14)
	for y in [5.0, 9.8]:
		k.piece(Fire.WOOD, 0.8)
		k.paint(PALE, Kit.PLANK)
		k.box(Vector3(0, y, -3.6), Vector3(12.0, 0.16, 1.5), 0b111111)
		k.box(Vector3(-5.6, y, 0), Vector3(1.3, 0.16, 7.0), 0b111111)
	k.sink = 0.0
	var ks := _put(Transform3D(Basis.IDENTITY, Vector3(7.8, 0, 4.2)))
	k.flat(4.6, 2.6, 2, 1, Fire.CARD, Color(0.84, 0.76, 0.56), Kit.CARD, 0.5)
	k.paint(Color(0.20, 0.12, 0.10), Kit.CARD)
	k.words("DO NOT", Vector3(0, 1.45, 0.05), 0.62, 0.11, true)
	k.words("WIND UP", Vector3(0, 0.55, 0.05), 0.62, 0.11, true)
	k.xf = ks
	for i in 5:
		_crate(Vector3(-7.5 + i * 0.4, 0, -4.0 + i * 1.9), rng.randf_range(0.9, 1.4), rng.randf(), Fire.CARD if i % 2 else Fire.WOOD)
	_papers(Vector3(3.6, 0, 5.0), 1.6, 26)
	k.xf = keep
	_done("gorilla's scaffold")


# ---------------------------------------------------------------- the water tower and the pipes

func _water_tower() -> void:
	var m := _mover(Fire.Mover.TOPPLE, "water tower")
	water_tower = m
	k.mover = m.id
	k.number = 0.0
	var keep := _put(Transform3D(Basis.IDENTITY, TOWER_AT))
	var legs: Array[int] = []
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		for part in 2:
			var c := k.piece(Fire.WOOD, 0.8)
			if part == 0:
				legs.append(c)
			k.paint(Color(0.50, 0.38, 0.28), Kit.BEAM)
			var a := Vector3(q.x * 4.4, 0, q.y * 4.4).lerp(Vector3(q.x * 2.9, 14, q.y * 2.9), part * 0.5)
			var b := Vector3(q.x * 4.4, 0, q.y * 4.4).lerp(Vector3(q.x * 2.9, 14, q.y * 2.9), part * 0.5 + 0.5)
			k.beam(a, b, 0.55)
			var r := Vector3(-q.y, 0, q.x) if q.x * q.y > 0 else Vector3(q.y, 0, -q.x)
			k.beam(a, Vector3(b.x * absf(r.z) - b.x * absf(r.x), b.y, b.z * absf(r.x) - b.z * absf(r.z)), 0.2)
			k.beam(b, Vector3(-b.x if absf(r.x) > 0.5 else b.x, b.y, -b.z if absf(r.z) > 0.5 else b.z), 0.24)
	for i in 6:
		k.piece(Fire.WOOD, 1.0)
		k.paint(Color(0.56, 0.36, 0.26), Kit.PLANK)
		var a0 := TAU * i / 6.0
		var first := k.v.size()
		for j in 4:
			var y: float = [14.0, 16.2, 18.6, 21.0][j]
			for g in 4:
				var a := a0 + TAU / 6.0 * g / 3.0
				var d := Vector3(cos(a), 0, sin(a))
				k.point(d * 4.3 + Vector3.UP * y, d, Vector2(a * 4.3, y))
		k._weave(first, 4, 4)
	k.piece(Fire.WOOD, 0.8)
	k.paint(RAW, Kit.PLANK)
	k.box(Vector3(0, 13.9, 0), Vector3(9.4, 0.3, 9.4), 0b111111)
	k.piece(Fire.WOOD, 0.8)
	k.paint(Color(0.34, 0.22, 0.20), Kit.PLANK)
	var kr := _put(Transform3D(Basis.IDENTITY, Vector3(0, 21.0, 0)))
	k.lathe([Vector2(4.8, -0.2), Vector2(4.8, 0.1), Vector2(0.3, 2.9), Vector2(0.0, 3.3)], 14)
	k.xf = kr
	k.inert()
	k.paint(Color(0.30, 0.27, 0.25), Kit.METAL)
	for y in [14.9, 17.3, 19.8]:
		var hoop := []
		for i in 19:
			hoop.append(Vector3(cos(TAU * i / 18.0) * 4.36, y, sin(TAU * i / 18.0) * 4.36))
		k.tube(hoop, 0.09, 4)
	k.xf = keep
	k.mover = 0
	m.legs = PackedInt32Array(legs)
	m.need = 0.55
	m.tall = 22.0
	m.time = 4.2
	m.long = 7.0
	m.most = 1.42
	m.dir = Vector3(1.0, 0, 0.30).normalized()
	m.pivot = TOWER_AT + m.dir * 4.4
	_done("water tower", 26.0)
	for i in 4:
		_crate(TOWER_AT + Vector3(-6.0 + i * 3.6, 0, 6.0 + (i % 2) * 1.4), rng.randf_range(0.9, 1.4), rng.randf(), Fire.CARD if i % 2 else Fire.WOOD)
	_done("water tower things")


func _pipes() -> void:
	for p: Vector3 in [Vector3(-9.9, 0, 71.6), Vector3(9.9, 0, 58.3), Vector3(-9.9, 0, 45.6), Vector3(9.9, 0, 9.6), Vector3(-9.9, 0, -10.0), Vector3(9.9, 0, -32.0),
			Vector3(108.0, 0, 18.0), Vector3(110.0, 0, -18.0), Vector3(134.0, 0, -44.0), Vector3(158.0, 0, -14.0),
			Vector3(-10.0, 0, -140.0), Vector3(25.0, 0, -140.0), Vector3(58.0, 0, -140.0), Vector3(-60.0, 0, 15.8), Vector3(-96.0, 0, 32.4)]:
		var at := on(p.x, p.z)
		sprinklers.append(at + Vector3.UP * 3.2)
		k.inert()
		k.paint(Color(0.46, 0.12, 0.10), Kit.METAL)
		k.tube([at, at + Vector3.UP * 3.1], 0.08, 6)
		k.paint(Color(0.62, 0.56, 0.44), Kit.METAL)
		k.box(at + Vector3.UP * 3.15, Vector3(0.5, 0.12, 0.12), 0b111111)
		k.box(at + Vector3.UP * 3.15, Vector3(0.12, 0.12, 0.5), 0b111111)
		k.box(at + Vector3.UP * 0.1, Vector3(0.5, 0.2, 0.5))
	# where the truck fills up
	k.paint(Color(0.46, 0.45, 0.43), Kit.STONE)
	k.box(TRUCK_HOME + Vector3(-5.0, 0.4, 5.0), Vector3(3.0, 0.8, 3.0))
	k.paint(Color(0.16, 0.34, 0.50), Kit.METAL)
	var keep := _put(Transform3D(Basis.IDENTITY, TRUCK_HOME + Vector3(-5.0, 0.8, 5.0)))
	k.lathe([Vector2(1.2, 0), Vector2(1.2, 4.0), Vector2(0.8, 4.6), Vector2(0, 4.7)], 14)
	k.xf = keep
	k.tube([TRUCK_HOME + Vector3(-4.0, 3.6, 4.4), TRUCK_HOME + Vector3(-2.4, 4.4, 3.0), TRUCK_HOME + Vector3(-1.4, 4.4, 1.8), TRUCK_HOME + Vector3(-1.2, 3.4, 1.6)], 0.16, 7)
	_done("pipes")


# ---------------------------------------------------------------- painted hills, the edge of the lot

func _backdrops() -> void:
	# the sea's sky, behind the tank: a sunset that never ends
	for i in 13:
		var z := -66.0 + i * 13.0
		var h := 17.0 + 1.5 * sin(i * 1.7)
		if Vector2(-219.0, z).length() > 236.0:
			continue
		_canvas(_turned(PI * 0.5, Vector3(-218.0 + 0.0011 * (z - 14.0) * (z - 14.0), 0, z)), 13.0, h, h, [Color(0.86, 0.42, 0.24), Color(0.62, 0.30, 0.40), Color(0.24, 0.20, 0.42)], 0.35)
	_done("painted sea")
	# painted mountains round the north
	var peaks := [16.0, 21.0, 17.0, 24.0, 19.0, 14.0, 20.0, 26.0, 18.0, 15.0, 22.0, 17.0, 23.0, 16.0, 20.0, 14.0, 18.0]
	for i in 16:
		var a := deg_to_rad(212.0 + i * 3.55 + (0.0 if i < 8 else 72.0))
		var p := Vector3(cos(a), 0, sin(a)) * 219.0
		if height(p.x, p.z) > 9.0:
			continue
		p.y = height(p.x, p.z) - 0.3
		_canvas(_turned(atan2(-p.x, -p.z), p), 13.8, peaks[i], peaks[i + 1], [Color(0.24, 0.26, 0.42), Color(0.34, 0.32, 0.50), Color(0.46, 0.38, 0.54)], 0.18)
		if i == 7:
			_done("painted hills west")
	_done("painted hills east")


# One tall painted cloth in a wooden frame. The colours go from the bottom to the top.
func _canvas(t: Transform3D, w: float, h0: float, h1: float, colours: Array, lamp: float) -> void:
	var keep := _put(t)
	k.number = t.origin.y
	for j in 3:
		for i in 2:
			k.piece(Fire.CANVAS, 0.8)
			var xs := [-w * 0.5 + i * w * 0.5, -w * 0.5 + (i + 1) * w * 0.5]
			var p := []
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var x: float = xs[q.x]
				var h := lerpf(h0, h1, x / w + 0.5)
				p.append(Vector3(x, h * (j + q.y) / 3.0, 0))
			k.paint(colours[j], Kit.CANVAS, lamp)
			k.quad(p[0], p[1], p[2], p[3], Vector2(w * 0.5, h0 / 3.0), Vector2(xs[0], h0 * j / 3.0))
			k.paint(PALE, Kit.CANVAS)
			for q in 4:
				p[q].z -= 0.08
			k.quad(p[1], p[0], p[3], p[2], Vector2(w * 0.5, h0 / 3.0))
	for s in [-0.46, 0.0, 0.46]:
		k.piece(Fire.WOOD, 0.4)
		k.sink = 0.4
		k.paint(RAW, Kit.BEAM)
		var h := lerpf(h0, h1, s + 0.5)
		k.beam(Vector3(w * s, 0, -0.3), Vector3(w * s, h, -0.3), 0.22)
		k.beam(Vector3(w * s, h * 0.8, -0.3), Vector3(w * s, 0, -h * 0.4), 0.18)
	k.sink = 0.0
	k.xf = keep


# The film crew's things: camera cranes, big lamps, chairs with nobody in them, the fence, the trailers.
func _yard() -> void:
	k.inert()
	for q: Array in [[Vector3(-22, 0, 92), Vector3(0, 6, 60)], [Vector3(24, 0, -58), Vector3(0, 6, -10)], [Vector3(72, 0, 24), Vector3(96, 20, 0)], [Vector3(-108, 0, 62), Vector3(-138, 10, 24)], [Vector3(-52, 0, -34), Vector3(-34, 12, -50)]]:
		_camera_crane(q[0], q[1])
	for q: Array in [[Vector3(-16, 0, 84), Vector3(8, 4, 66)], [Vector3(17, 0, 88), Vector3(-9, 4, 68)], [Vector3(17, 0, -8), Vector3(-10, 5, 6)], [Vector3(80, 0, 38), Vector3(94, 16, 14)], [Vector3(84, 0, -52), Vector3(112, 18, -44)],
			[Vector3(-116, 0, 44), Vector3(-138, 12, 24)], [Vector3(-68, 0, -54), Vector3(-86, 8, -70)]]:
		_film_lamp(q[0], q[1], 5.6, true)
	_done("crew's things")
	# the fence
	for i in 90:
		var a := TAU * i / 90.0
		var b := TAU * (i + 1) / 90.0
		var r := LIMIT + 6.0
		var p := on(cos(a) * r, sin(a) * r)
		var q := on(cos(b) * r, sin(b) * r)
		k.inert()
		k.paint(Color(0.13, 0.13, 0.15), Kit.METAL)
		k.beam(p, p + Vector3.UP * 3.0, 0.16)
		k.beam(p + Vector3.UP * 2.9, q + Vector3.UP * 2.9, 0.09)
		k.beam(p + Vector3.UP * 1.5, q + Vector3.UP * 1.5, 0.07)
		k.beam(p + Vector3.UP * 0.4, q + Vector3.UP * 0.4, 0.07)
		if i % 6 == 0:
			k.paint(Color(1.0, 0.24, 0.12), Kit.BULB)
			k.box(p + Vector3.UP * 3.15, Vector3(0.3, 0.3, 0.3), 0b111111)
	# the crew's trailers, far enough away
	for i in 14:
		var a := 0.35 + TAU * i / 14.0 + sin(i * 2.2) * 0.1
		var r := LIMIT + 22.0 + 8.0 * sin(i * 1.3)
		var p := on(cos(a) * r, sin(a) * r)
		var keep := _put(_turned(-a + 0.3 * sin(i * 3.0), p))
		k.paint(Color(0.34, 0.35, 0.38), Kit.METAL)
		k.box(Vector3(0, 1.9, 0), Vector3(2.8, 2.6, 8.0))
		k.paint(Color(1.0, 0.76, 0.44), Kit.WINDOW, 1.2)
		for z in [-2.6, 0.0, 2.6]:
			if (i + int(z)) % 3 != 0:
				k.quad(Vector3(-1.42, 1.8, z - 0.6), Vector3(-1.42, 1.8, z + 0.6), Vector3(-1.42, 2.6, z + 0.6), Vector3(-1.42, 2.6, z - 0.6))
		k.xf = keep
	_done("fence")


# What a film set keeps lying about: stacks of flats, rolled cloth, boards, card trees, boxes. They fill
# the ground between the streets, and the fire finds its way over them.
func _stores() -> void:
	var heaps := [
		[-24, 52, 0.3, 0], [-40, 58, 1.2, 3], [-52, 50, 0.0, 1], [-24, 82, 1.5, 2], [-74, 62, 0.4, 0], [-84, 78, 1.1, 3], [-98, 58, 0.2, 2],
		[-28, 2, 0.2, 1], [-36, -14, 1.4, 0], [-48, -4, 0.7, 3], [-66, -18, 0.1, 2], [-78, -34, 1.0, 0], [-104, -30, 0.5, 1], [-62, -78, 0.9, 3], [-106, -76, 0.3, 0], [-44, -84, 0.0, 2],
		[26, 8, 1.3, 0], [36, -4, 0.3, 3], [30, -24, 0.8, 1], [40, -36, 0.1, 2], [66, -4, 1.2, 0], [76, -22, 0.4, 3], [78, 6, 0.0, 1], [82, 48, 0.9, 2], [30, 48, 0.2, 3], [66, 54, 1.4, 0], [40, 92, 0.6, 1], [58, 88, 0.2, 3], [78, 82, 1.0, 0], [98, 68, 0.3, 2], [116, 54, 0.8, 1],
		[20, -78, 0.4, 0], [0, -74, 1.1, 2], [-18, -84, 0.2, 3], [84, -88, 0.7, 1], [96, -78, 0.0, 0], [6, -98, 0.8, 3], [30, -104, 0.2, 2], [128, -84, 0.5, 0], [196, 24, 0.3, 1], [190, -62, 0.8, 3], [-126, -24, 1.2, 0], [-114, -52, 0.6, 2], [180, 60, 0.2, 0], [166, 78, 0.9, 3],
	]
	var n := 0
	for h: Array in heaps:
		var at := on(h[0], h[1])
		var keep := _put(_turned(h[2], at))
		k.number = at.y
		match int(h[3]):
			0:  # painted flats leaning on a frame, one behind the other
				for i in 4:
					var c: Color = [Color(0.46, 0.56, 0.60), Color(0.70, 0.46, 0.34), Color(0.56, 0.58, 0.40), Color(0.62, 0.44, 0.52)][(i + n) % 4]
					var kp := _put(Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0.3 * i, 0, -1.2 + i * 0.75)))
					k.flat(4.6, 3.0 + 0.4 * ((i + n) % 3), 2, 1, Fire.CANVAS, c, Kit.CANVAS, 0.5)
					k.xf = kp
				k.piece(Fire.WOOD, 0.5)
				k.sink = 0.5
				k.paint(RAW, Kit.BEAM)
				for x in [-2.4, 2.8]:
					k.beam(Vector3(x, 0, -2.2), Vector3(x, 3.4, -2.2), 0.18)
					k.beam(Vector3(x, 3.2, -2.2), Vector3(x, 0, 1.4), 0.14)
				k.beam(Vector3(-2.4, 3.2, -2.2), Vector3(2.8, 3.2, -2.2), 0.16)
			1:  # boards
				k.sink = 0.6
				for i in 3:
					k.piece(Fire.WOOD, 0.5)
					for q in 5:
						k.paint(PALE * rng.randf_range(0.75, 1.1), Kit.PLANK)
						k.box(Vector3(-1.0 + q * 0.5 + rng.randf_range(-0.05, 0.05), 0.2 + i * 0.42, rng.randf_range(-0.3, 0.3)), Vector3(0.46, 0.36, 6.0), 0b111111)
			2:  # rolls of cloth
				for i in 5:
					k.piece(Fire.CANVAS, 0.6)
					k.paint([Color(0.62, 0.20, 0.18), Color(0.78, 0.70, 0.54), Color(0.24, 0.36, 0.50)][(i + n) % 3], Kit.CANVAS)
					var y := 0.42 if i < 3 else 1.12
					var x := (i - 1) * 0.86 if i < 3 else (i - 3.5) * 0.86
					var kp := _put(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, y, -2.2)))
					k.lathe([Vector2(0, 0), Vector2(0.42, 0), Vector2(0.42, 4.4), Vector2(0, 4.4)], 9)
					k.xf = kp
			3:  # a few card trees and boxes
				for i in 3:
					k.piece(Fire.CARD, 0.7)
					var p := Vector3(-2.4 + i * 2.4, 0, 0.6 * (i % 2))
					k.paint(Color(0.20, 0.38, 0.22) * rng.randf_range(0.85, 1.2), Kit.CARD)
					for s in 2:
						var kp := _put(Transform3D(Basis(Vector3.UP, s * PI * 0.5 + 0.3 * i), p))
						for lv in 3:
							var y := 0.8 + lv * 1.0
							var w := 1.25 - lv * 0.33
							for f in 2:
								var a := Vector3(-w, y, 0.01 * f)
								var b := Vector3(w, y, 0.01 * f)
								var t := Vector3(0.02, y + 1.6, 0.01 * f)
								if f == 0:
									k.quad(a, b, t, t - Vector3(0.04, 0, 0), Vector2(2, 1.6))
								else:
									k.quad(b, a, t - Vector3(0.04, 0, 0), t, Vector2(2, 1.6))
						k.xf = kp
					k.paint(RAW, Kit.BEAM)
					k.beam(p, p + Vector3.UP * 1.0, 0.16)
				_crate(Vector3(1.0, 0, 2.2), 1.2, 0.4)
				_crate(Vector3(2.4, 0, 2.0), 0.9, 0.1, Fire.CARD)
				_papers(Vector3(-1.0, 0, 2.6), 1.3, 16)
		k.sink = 0.0
		k.xf = keep
		n += 1
		if n % 8 == 0:
			_done("stores %d" % n)
	_done("stores")


func _camera_crane(at: Vector3, to: Vector3) -> void:
	k.inert()
	k.paint(Color(0.15, 0.15, 0.17), Kit.METAL)
	var d := (to - at) * Vector3(1, 0, 1)
	d = d.normalized()
	k.box(at + Vector3.UP * 0.5, Vector3(2.4, 0.7, 2.4))
	k.beam(at + Vector3.UP * 0.8, at + Vector3.UP * 3.0, 0.4)
	var tip := at + d * 5.0 + Vector3.UP * 6.6
	k.beam(at - d * 2.6 + Vector3.UP * 1.6, tip, 0.3)
	k.box(at - d * 2.8 + Vector3.UP * 1.5, Vector3(1.0, 0.9, 1.0), 0b111111)
	var keep := _put(Transform3D(Basis.looking_at((to - tip).normalized(), Vector3.UP), tip + Vector3.UP * 0.5))
	k.box(Vector3.ZERO, Vector3(0.6, 0.8, 1.3), 0b111111)
	k.box(Vector3(0, 0, -0.85), Vector3(0.36, 0.36, 0.5), 0b111111)
	for z in [-0.3, 0.35]:
		var kp := _put(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.75, z)))
		k.disc(0.42, 12)
		k.xf = kp
	k.paint(Color(1.0, 0.08, 0.04), Kit.BULB)
	k.box(Vector3(0.34, 0.2, -0.4), Vector3(0.12, 0.12, 0.12), 0b111111)
	k.xf = keep


# ---------------------------------------------------------------- paint and film

func _paint_dock() -> void:
	# where the painters worked: an open shed full of cans
	var at := Vector3(-31.0, 0, 68.0)
	k.number = 0.0
	for x in [-5.0, 5.0]:
		for z in [-3.0, 3.0]:
			k.piece(Fire.WOOD, 0.4)
			k.sink = 0.5
			k.paint(RAW, Kit.BEAM)
			k.beam(at + Vector3(x, 0, z), at + Vector3(x, 4.2, z), 0.24)
	for i in 4:
		k.piece(Fire.WOOD, 0.7)
		k.paint(Color(0.44, 0.36, 0.30), Kit.PLANK)
		k.box(at + Vector3(-4.2 + i * 2.8, 4.3, 0), Vector3(2.8, 0.2, 7.4), 0b111111)
	k.sink = 0.0
	var inks := [Color(0.16, 0.62, 0.28), Color(0.14, 0.34, 0.80), Color(0.52, 0.20, 0.70)]
	var spots := []
	for i in 18:
		spots.append(at + Vector3(-4.0 + (i % 6) * 1.6, 0, -1.8 + (i / 6) * 1.7))
	# and a few cans that somebody forgot in the streets
	for p: Vector3 in [Vector3(-9.4, 0, 16.6), Vector3(9.5, 0, -12.4), Vector3(-9.2, 0, -36.4), Vector3(104, 0, 12), Vector3(126, 0, -8), Vector3(160, 0, -26), Vector3(-126, 0, 18), Vector3(-78, 0, -60), Vector3(62, 0, 112), Vector3(134, 0, 82), Vector3(44, 8.6, -86), Vector3(20, 0, 70)]:
		spots.append(Vector3(p.x, height(p.x, p.z), p.z))
	var n := 0
	for p: Vector3 in spots:
		var ink := n % 3
		fire.tint_now = 1.0 + ink
		k.piece(Fire.COLOUR, 1.0)
		k.number = p.y
		for q in 3:
			var o := Vector3(cos(q * 2.1), 0, sin(q * 2.1)) * 0.42
			var keep := _put(Transform3D(Basis.IDENTITY, p + o + Vector3.UP * (0.0 if q < 2 else 0.0)))
			k.paint(Color(0.66, 0.65, 0.62), Kit.METAL)
			k.lathe([Vector2(0.34, 0), Vector2(0.34, 0.62)], 10)
			k.paint(inks[ink], Kit.PAINT)
			k.lathe([Vector2(0.35, 0.16), Vector2(0.35, 0.46)], 10)
			k.lathe([Vector2(0.34, 0.62), Vector2(0.0, 0.60)], 10)
			k.xf = keep
		fire.tint_now = 0.0
		n += 1
	# half-painted boards against the shed
	for i in 4:
		var keep := _put(_turned(PI, at + Vector3(-4.6 + i * 3.1, 0, 4.3)))
		k.flat(2.7, 3.2, 1, 1, Fire.CANVAS, inks[i % 3] * 1.1, Kit.CANVAS, 0.5)
		k.xf = keep
	_done("paint")


# The strip of film that somebody pulled out of the projection room. It races down the street like a
# fuse, to the truck with the fireworks.
func _fuse() -> void:
	fireworks_at = Vector3(27.0, 0, 83.0)
	var pts := [Vector3(12.0, 0.7, 42.6), Vector3(9.8, 0.5, 46.0), Vector3(9.9, 0.35, 52.0), Vector3(10.4, 0.3, 58.0), Vector3(9.7, 0.4, 64.0), Vector3(10.3, 0.3, 70.0), Vector3(9.8, 0.35, 76.0),
		Vector3(10.6, 0.4, 82.0), Vector3(12.2, 0.4, 86.8), Vector3(16.0, 0.4, 88.0), Vector3(20.0, 0.5, 86.6), Vector3(23.4, 0.9, 84.4)]
	fire.tint_now = 4.0
	var line := []
	for i in pts.size() - 1:
		for j in 3:
			line.append((pts[i] as Vector3).lerp(pts[i + 1], j / 3.0))
	line.append(pts[-1])
	for i in line.size() - 1:
		fuse.append(k.piece(Fire.FILM, 0.3))
		k.number = 0.0
		k.paint(Color.WHITE, Kit.FILM)
		var a: Vector3 = line[i]
		var b: Vector3 = line[i + 1]
		for q in 3:
			var p0 := a.lerp(b, q / 3.0) + Vector3.UP * 0.16 * sin((i * 3 + q) * 0.9)
			var p1 := a.lerp(b, (q + 1) / 3.0) + Vector3.UP * 0.16 * sin((i * 3 + q + 1) * 0.9)
			var up := Vector3.UP.rotated((b - a).normalized(), 0.5 * sin((i * 3 + q) * 0.5)) * 0.17
			var up1 := Vector3.UP.rotated((b - a).normalized(), 0.5 * sin((i * 3 + q + 1) * 0.5)) * 0.17
			var len_ := p0.distance_to(p1)
			var u0 := (i * 3 + q) * len_
			k.quad(p0 - up, p1 - up1, p1 + up1, p0 + up, Vector2(len_, 1.0), Vector2(u0, -0.5))
			k.quad(p1 - up1, p0 - up, p0 + up, p1 + up1, Vector2(len_, 1.0), Vector2(u0, -0.5))
	fire.tint_now = 0.0
	# the truck
	var keep := _put(_turned(0.55, fireworks_at))
	k.number = 0.0
	k.inert()
	k.paint(Color(0.10, 0.10, 0.10), Kit.RUBBER)
	for x in [-2.6, 2.4]:
		for s in [-1.0, 1.0]:
			var kp := _put(Transform3D(Basis.IDENTITY if s > 0.0 else Basis(Vector3.UP, PI), Vector3(x, 0.55, s * 1.2)))
			k.disc(0.55, 12)
			k.xf = kp
	k.piece(Fire.WOOD, 0.8)
	k.sink = 0.4
	k.paint(Color(0.66, 0.16, 0.14), Kit.PAINT)
	k.box(Vector3(2.7, 1.5, 0), Vector3(1.9, 2.0, 2.2), 0b111111)
	k.box(Vector3(-0.9, 0.95, 0), Vector3(5.2, 0.4, 2.4), 0b111111)
	for s in [-1.0, 1.0]:
		k.piece(Fire.WOOD, 0.4)
		k.paint(Color(0.90, 0.72, 0.30), Kit.PLANK)
		k.box(Vector3(-0.9, 1.7, s * 1.2), Vector3(5.2, 1.1, 0.1), 0b111111)
	k.sink = 0.0
	for i in 12:
		fire.tint_now = 1.0 + i % 3
		fireworks.append(k.piece(Fire.POWDER, 0.7))
		var p := Vector3(-3.0 + (i % 6) * 0.84, 1.2, -0.5 + (i / 6) * 1.0)
		k.paint([Color(0.80, 0.24, 0.20), Color(0.90, 0.80, 0.40), Color(0.26, 0.42, 0.66)][i % 3], Kit.PAPER)
		var kp := _put(Transform3D(Basis(Vector3.RIGHT, 0.12 * ((i % 3) - 1)), p))
		k.lathe([Vector2(0.24, 0), Vector2(0.24, 1.5), Vector2(0.34, 1.5), Vector2(0.0, 2.1)], 8)
		k.xf = kp
	fire.tint_now = 0.0
	k.xf = keep
	_done("fireworks")


# ---------------------------------------------------------------- the small secrets

func _secrets() -> void:
	_lantern_yard()
	_popcorn_cart()
	_piano_stage()
	_paper_moon()
	_saucer()
	_model_table()


# A little square with paper lanterns on strings, all of them lit. See lot_magic.gd for what they do.
func _lantern_yard() -> void:
	var c := Vector3(54, 0, 32)
	var posts: Array[Vector3] = []
	k.number = 0.0
	for i in 6:
		var a := TAU * i / 6.0
		var p := c + Vector3(cos(a) * 9.5, 0, sin(a) * 9.5)
		posts.append(p)
		lantern_cells.append(k.piece(Fire.WOOD, 0.4))
		k.sink = 0.5
		k.paint(Color(0.50, 0.18, 0.14), Kit.PAINT)
		k.beam(p, p + Vector3.UP * 6.0, 0.24)
		k.box(p + Vector3.UP * 6.1, Vector3(0.9, 0.2, 0.9), 0b111111)
	k.sink = 0.0
	for i in 6:
		for j in [1, 2, 3]:
			var a: Vector3 = posts[i] + Vector3.UP * 5.9
			var b: Vector3 = posts[(i + j) % 6] + Vector3.UP * 5.9
			if j == 3 and i > 2:
				continue
			lantern_cells.append(k.piece(Fire.PAPER, 0.4))
			k.paint(Color(0.08, 0.07, 0.07), Kit.RUBBER)
			for q in 6:
				var u0 := q / 6.0
				var u1 := (q + 1) / 6.0
				k.beam(a.lerp(b, u0) + Vector3.DOWN * sin(u0 * PI) * 1.2, a.lerp(b, u1) + Vector3.DOWN * sin(u1 * PI) * 1.2, 0.04)
				if q > 0:
					lanterns.append([a.lerp(b, u0) + Vector3.DOWN * (sin(u0 * PI) * 1.2 + 0.55), rng.randf()])
	# a tea house front beside it, and paper on the ground to lead you there
	_house(_turned(-PI * 0.5, Vector3(67.0, 0, 32.0)), 10.0, 6.0, 1, Color(0.56, 0.22, 0.18), Color(0.86, 0.70, 0.40), 3, "TEA", NEON_RED, Color(0, 0, 0, 0), true)
	for i in 6:
		_papers(Vector3(24.0 + i * 4.2, 0, 30.0 + sin(i * 1.7) * 2.5), 1.0, 12)
	_done("lantern yard", 8.0)


func _popcorn_cart() -> void:
	popcorn_at = on(-121.0, 41.0)
	var keep := _put(_turned(0.5, popcorn_at))
	k.number = popcorn_at.y
	k.inert()
	k.paint(Color(0.10, 0.10, 0.10), Kit.RUBBER)
	for s in [-1.0, 1.0]:
		var kp := _put(Transform3D(Basis.IDENTITY if s > 0.0 else Basis(Vector3.UP, PI), Vector3(-0.5, 0.6, s * 0.85)))
		k.disc(0.6, 14)
		k.xf = kp
	popcorn.append(k.piece(Fire.WOOD, 0.7))
	k.paint(Color(0.76, 0.18, 0.16), Kit.PAINT)
	k.box(Vector3(0, 1.0, 0), Vector3(2.4, 0.9, 1.4), 0b111111)
	for i in 6:
		k.paint(Color(0.92, 0.88, 0.76), Kit.PAINT)
		k.box(Vector3(-1.0 + i * 0.4, 1.0, 0.71), Vector3(0.18, 0.86, 0.02), 0b010000)
	k.paint(Color(1.0, 0.86, 0.52), Kit.WINDOW, 1.3)
	for s in 4:
		var kp := _put(_turned(s * PI * 0.5, Vector3(0, 0, 0)))
		var d := 0.62 if s % 2 == 0 else 1.1
		var w := 1.1 if s % 2 == 0 else 0.62
		k.quad(Vector3(-w, 1.45, d), Vector3(w, 1.45, d), Vector3(w, 2.45, d), Vector3(-w, 2.45, d))
		k.xf = kp
	popcorn.append(k.piece(Fire.CANVAS, 0.4))
	for i in 8:
		k.paint(Color(0.80, 0.20, 0.17) if i % 2 == 0 else Color(0.92, 0.88, 0.76), Kit.CANVAS)
		var x0 := -1.5 + i * 0.375
		k.quad(Vector3(x0, 2.5, 1.1), Vector3(x0 + 0.375, 2.5, 1.1), Vector3(x0 + 0.375, 3.0, 0), Vector3(x0, 3.0, 0))
		k.quad(Vector3(x0 + 0.375, 2.5, -1.1), Vector3(x0, 2.5, -1.1), Vector3(x0, 3.0, 0), Vector3(x0 + 0.375, 3.0, 0))
	k.paint(NEON_GOLD, Kit.NEON, 0.4)
	k.words("POP", Vector3(0, 3.1, 0.1), 0.75, 0.04)
	k.xf = keep
	_papers(popcorn_at + Vector3(1.8, 0, 1.6), 1.1, 16)
	_done("popcorn", 3.0)


func _piano_stage() -> void:
	piano_at = Vector3(44.0, 0.9, 66.0)
	var keep := _put(_turned(-2.3, Vector3(44.0, 0, 66.0)))
	k.number = 0.0
	for i in 4:
		k.piece(Fire.WOOD, 0.8)
		k.sink = 0.3
		k.paint(Color(0.48, 0.32, 0.22), Kit.PLANK)
		k.box(Vector3(-4.5 + i * 3.0, 0.45, 0), Vector3(3.0, 0.9, 8.0))
	k.sink = 0.0
	# red curtains behind
	for i in 6:
		k.piece(Fire.CANVAS, 0.7)
		k.paint(Color(0.50, 0.08, 0.10) * (0.8 + 0.4 * (i % 2)), Kit.CANVAS)
		var x := -5.0 + i * 2.0
		for q in 4:
			var a := Vector3(x - 1.0 + q * 0.5, 0.9, -3.6 + 0.16 * (q % 2))
			var b := Vector3(x - 0.5 + q * 0.5, 0.9, -3.6 + 0.16 * ((q + 1) % 2))
			k.quad(a, b, b + Vector3.UP * 5.4, a + Vector3.UP * 5.4, Vector2(0.5, 5.4))
			k.quad(b, a, a + Vector3.UP * 5.4, b + Vector3.UP * 5.4, Vector2(0.5, 5.4))
	k.piece(Fire.WOOD, 0.5)
	k.paint(RAW, Kit.BEAM)
	k.beam(Vector3(-6.2, 0, -3.8), Vector3(-6.2, 6.6, -3.8), 0.2)
	k.beam(Vector3(6.2, 0, -3.8), Vector3(6.2, 6.6, -3.8), 0.2)
	k.beam(Vector3(-6.2, 6.4, -3.7), Vector3(6.2, 6.4, -3.7), 0.2)
	# an old upright piano that plays by itself
	piano.append(k.piece(Fire.WOOD, 1.4))
	k.paint(Color(0.30, 0.17, 0.11), Kit.PLANK)
	k.box(Vector3(0, 1.7, -0.6), Vector3(3.2, 1.6, 0.8), 0b111111)
	k.box(Vector3(0, 1.55, 0.05), Vector3(3.2, 0.2, 0.8), 0b111111)
	k.box(Vector3(-1.5, 1.2, 0.2), Vector3(0.16, 0.7, 0.4))
	k.box(Vector3(1.5, 1.2, 0.2), Vector3(0.16, 0.7, 0.4))
	piano.append(k.piece(Fire.WOOD, 0.3))
	k.paint(Color(0.92, 0.89, 0.80), Kit.PAINT)
	k.box(Vector3(0, 1.68, 0.2), Vector3(2.9, 0.08, 0.45), 0b110111)
	k.paint(Color(0.05, 0.04, 0.04), Kit.PAINT)
	for i in 14:
		if i % 7 in [2, 6]:
			continue
		k.box(Vector3(-1.3 + i * 0.2, 1.74, 0.1), Vector3(0.09, 0.06, 0.26), 0b110111)
	k.piece(Fire.WOOD, 0.2)
	k.paint(Color(0.24, 0.14, 0.10), Kit.PLANK)
	k.lathe([Vector2(0, 0)], 3)
	k.box(Vector3(0, 1.35, 1.3), Vector3(0.9, 0.12, 0.5), 0b111111)
	k.beam(Vector3(0, 0.9, 1.3), Vector3(0, 1.3, 1.3), 0.14)
	k.xf = keep
	_film_lamp(Vector3(36.0, 0, 58.0), piano_at + Vector3.UP, 4.0, true)
	for i in 5:
		_papers(Vector3(24.0 + i * 4.0, 0, 62.0 + sin(i * 2.1) * 2.0), 1.0, 12)
	_done("piano")


# A big paper moon on a crane. It burns through all its shapes.
func _paper_moon() -> void:
	moon_at = Vector3(-66.0, 39.0, -112.0)
	var foot := Vector3(-78.0, 0, -118.0)
	k.number = 0.0
	k.inert()
	k.paint(Color(0.20, 0.20, 0.23), Kit.METAL)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		k.beam(foot + Vector3(q.x * 1.6, 0, q.y * 1.6), foot + Vector3(q.x * 0.6, 50, q.y * 0.6), 0.22)
	for i in 10:
		var y := i * 5.0
		var r := lerpf(1.6, 0.6, y / 50.0)
		var r2 := lerpf(1.6, 0.6, (y + 5.0) / 50.0)
		k.beam(foot + Vector3(-r, y, -r), foot + Vector3(r2, y + 5.0, -r2), 0.12)
		k.beam(foot + Vector3(r, y, r), foot + Vector3(-r2, y + 5.0, r2), 0.12)
		k.beam(foot + Vector3(-r, y, r), foot + Vector3(-r2, y + 5.0, -r2), 0.12)
		k.beam(foot + Vector3(r, y, -r), foot + Vector3(r2, y + 5.0, r2), 0.12)
	var tip := moon_at + Vector3(0, 11.5, 0)
	k.beam(foot + Vector3(0, 50, 0), tip, 0.5)
	k.beam(foot + Vector3(0, 50, 0), foot + Vector3(-8, 52, -4), 0.4)
	k.beam(tip, moon_at + Vector3(0, 6.6, 0), 0.05)
	var to := Vector3(40, 10, 60) - moon_at
	var keep := _put(Transform3D(Basis.looking_at(-to.normalized(), Vector3.UP), moon_at))
	var cols := 7
	for i in cols:
		# upright slices, so that it burns from one side to the other
		moon_cells.append(k.piece(Fire.PAPER, 1.0))
		var x0 := -7.0 + 14.0 * i / cols
		for q in 3:
			var a := x0 + 2.0 * q / 3.0
			var b := x0 + 2.0 * (q + 1) / 3.0
			var ha := sqrt(maxf(49.0 - a * a, 0.0))
			var hb := sqrt(maxf(49.0 - b * b, 0.0))
			for h in 4:
				var u0 := -1.0 + h * 0.5
				var u1 := u0 + 0.5
				k.paint(Color(1.0, 0.93, 0.74), 16)
				k.quad(Vector3(a, ha * u0, 0), Vector3(b, hb * u0, 0), Vector3(b, hb * u1, 0), Vector3(a, ha * u1, 0), Vector2(b - a, 1), Vector2(a, u0 * 7.0))
				k.paint(Color(0.70, 0.62, 0.48), Kit.PAPER)
				k.quad(Vector3(b, hb * u0, -0.1), Vector3(a, ha * u0, -0.1), Vector3(a, ha * u1, -0.1), Vector3(b, hb * u1, -0.1))
	k.xf = keep
	_done("paper moon")


# A flying saucer from some other film, hanging on two ropes. When the ropes burn, it really flies.
func _saucer() -> void:
	var c := Vector3(68.0, 30.0, -34.0)
	k.number = 0.0
	for s in [-1.0, 1.0]:
		var foot := c * Vector3(1, 0, 1) + Vector3(s * 9.0, 0, 0)
		saucer_wires.append(k.piece(Fire.WOOD, 0.9))
		k.sink = 0.2
		k.paint(RAW, Kit.BEAM)
		k.beam(foot, foot + Vector3.UP * 17.0, 0.4)
		k.beam(foot + Vector3(0, 0, 3.0), foot + Vector3.UP * 12.0, 0.24)
		k.beam(foot + Vector3(0, 0, -3.0), foot + Vector3.UP * 12.0, 0.24)
		saucer_wires.append(k.piece(Fire.WOOD, 0.7))
		k.beam(foot + Vector3.UP * 17.0, foot + Vector3.UP * 35.0, 0.34)
		k.beam(foot + Vector3(0, 9.0, 0), foot + Vector3.UP * 26.0 + Vector3(-s * 1.4, 0, 0), 0.16)
		k.piece(Fire.PAPER, 0.2)
		k.paint(Color(0.6, 0.5, 0.36), Kit.CANVAS)
		k.beam(foot + Vector3.UP * 34.6, c + Vector3(s * 3.4, 0.6, 0), 0.07)
	k.sink = 0.0
	var m := _mover(Fire.Mover.FLY, "saucer")
	saucer = m
	k.mover = m.id
	var keep := _put(Transform3D(Basis(Vector3.RIGHT, 0.16), c))
	for i in 6:
		k.piece(Fire.CARD, 0.8)
		k.paint(Color(0.66, 0.68, 0.72), Kit.PAINT)
		var first := k.v.size()
		var prof := [Vector2(0.5, -0.9), Vector2(2.6, -0.55), Vector2(4.2, 0.0), Vector2(2.6, 0.55), Vector2(1.6, 0.8)]
		for j in prof.size():
			for g in 4:
				var a := TAU * (i + g / 3.0) / 6.0
				var d := Vector3(cos(a), 0, sin(a))
				k.point(d * prof[j].x + Vector3.UP * prof[j].y, (d * 0.35 + Vector3.UP * (1.0 if j > 2 else (-1.0 if j < 2 else 0.0))).normalized(), Vector2(a * 3.0, prof[j].x))
		k._weave(first, prof.size(), 4)
		k.paint([NEON_GREEN, NEON_GOLD, NEON_PINK][i % 3], Kit.BULB, i / 6.0 + 0.001)
		for g in 2:
			var a := TAU * (i + g * 0.5 + 0.25) / 6.0
			k.box(Vector3(cos(a) * 3.7, -0.22, sin(a) * 3.7), Vector3(0.34, 0.3, 0.34), 0b111111)
	k.piece(Fire.CARD, 0.4)
	k.paint(Color(0.40, 0.90, 0.86), Kit.WINDOW, 1.3)
	k.lathe([Vector2(1.6, 0.75), Vector2(1.35, 1.5), Vector2(0.8, 2.0), Vector2(0.0, 2.15)], 12)
	k.xf = keep
	k.mover = 0
	m.pivot = c
	m.legs = saucer_wires
	m.need = 0.45
	_done("saucer", 150.0)


# In the model makers' tent, on a table: the whole of Backlot 9 again, very small. The hub hangs the
# little one up; here are only the tent and the table.
func _model_table() -> void:
	model_at = Vector3(-46.0, 1.32, 88.0)
	var c := Vector3(-46.0, 0, 88.0)
	k.number = 0.0
	k.inert()
	k.paint(Color(0.30, 0.31, 0.34), Kit.METAL)
	for x in [-3.2, 3.2]:
		for z in [-3.2, 3.2]:
			k.beam(c + Vector3(x, 0, z), c + Vector3(x, 1.2, z), 0.2)
	k.paint(Color(0.20, 0.20, 0.21), Kit.METAL)
	k.box(c + Vector3(0, 1.24, 0), Vector3(7.6, 0.12, 7.6), 0b111111)
	for x in [-5.4, 5.4]:
		for z in [-5.4, 5.4]:
			k.piece(Fire.WOOD, 0.4)
			k.sink = 0.4
			k.paint(RAW, Kit.BEAM)
			k.beam(c + Vector3(x, 0, z), c + Vector3(x, 4.4, z), 0.2)
	k.sink = 0.0
	for s in 4:
		k.piece(Fire.CANVAS, 0.9)
		k.paint([Color(0.86, 0.80, 0.66), Color(0.34, 0.50, 0.54)][s % 2], Kit.CANVAS)
		var keep := _put(_turned(s * PI * 0.5, c))
		k.quad(Vector3(-5.6, 4.3, 5.6), Vector3(5.6, 4.3, 5.6), Vector3(0.05, 7.0, 0.05), Vector3(-0.05, 7.0, 0.05), Vector2(11, 6))
		k.quad(Vector3(5.6, 4.28, 5.6), Vector3(-5.6, 4.28, 5.6), Vector3(-0.05, 6.98, 0.05), Vector3(0.05, 6.98, 0.05), Vector2(11, 6))
		k.xf = keep
	_done("model tent")
