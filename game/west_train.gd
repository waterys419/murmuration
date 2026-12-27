extends Node3D
## The train of Dry Feather: a small old engine, its tender, two coaches and a caboose, going round
## the town on a loop of track. It calls at the depot, slows for the bends, and always stops for
## anybody on the rails. Metres of the town's own; it stands inside the town's node.

const West := preload("res://west.gd")
const Toy := preload("res://toy.gd")
const FAST := 8.5
const TOP := 12.0  # as fast as it goes when somebody is at the throttle
const BENDS := 9.0  # and round the bends
const REST := 26.0  # seconds at the depot
const CARS := [["engine", 8.4, 5.2], ["tender", 5.4, 3.0], ["coach", 11.6, 8.0], ["coach", 11.6, 8.0], ["caboose", 7.8, 5.0]]  # how long each is, and how far apart its wheels
const GAP := 0.55
const WIDE := 1.42  # half as wide as it is
const RED := Color(0.44, 0.13, 0.09)
const GREEN := Color(0.14, 0.24, 0.19)
const GOLD := Color(0.74, 0.55, 0.24)
const BLACK := Color(0.075, 0.07, 0.07)
const CREAM := Color(0.80, 0.72, 0.56)

var west: RefCounted
var mat: Material
var at := 0.0  # how far along the loop its front is
var speed := 0.0
var wait := 0.0  # seconds still to stand at the depot
var held := false  # it has stopped for somebody
var driven := false  # somebody is at the throttle: no timetable
var throttle := 0.0  # 1 opens it, -1 is the brake, 0 leaves the speed as it is
var _aim := 0.0  # the speed the driver has asked for
var _through := false  # let go too close and too fast to stop at the depot: it goes by this time
var cars: Array[Dictionary] = []
var wheels: Array[Dictionary] = []
var rods: Array[Node3D] = []
var roll := 0.0
var chuffs := 0  # one for each puff of the engine, for the sound and the self test
var calls: Array[String] = []  # what the sound should do: "whistle", "bell", "chuff", "stop"
var lamp := OmniLight3D.new()
var smoke_mat := ShaderMaterial.new()
var _smoke := MultiMesh.new()
var _next := 0
var _clock := 0.0
var _idle := 0.0
var _bell := 0.0
var _beat := 0.0
var _sway := 0.0
var _off := 0.0
var _held_t := 0.0
var rng := RandomNumberGenerator.new()
const SMOKES := 120


func build(town: RefCounted, wood: Material, out_there: Node3D) -> void:
	west = town
	mat = wood
	rng.seed = 99
	var t := Toy.new()
	for k in CARS.size():
		var c: Array = CARS[k]
		var node := Node3D.new()
		add_child(node)
		var mi := MeshInstance3D.new()
		t = Toy.new()
		match c[0]:
			"engine": _engine(t)
			"tender": _tender(t)
			"coach": _coach(t, float(c[1]))
			"caboose": _caboose(t, float(c[1]))
		mi.mesh = t.mesh()
		mi.material_override = mat
		node.add_child(mi)
		cars.append({"node": node, "long": c[1], "base": c[2], "off": _off + float(c[1]) * 0.5, "pos": Vector3.ZERO, "dir": Vector3.FORWARD, "mid": Vector3.ZERO})
		_off += float(c[1]) + GAP
		if c[0] == "engine":
			for z in [0.55, 2.35]:
				_axle(node, z, 0.78, true)
			for z in [-2.0, -3.15]:
				_axle(node, z, 0.38, false)
			for s in [-1.0, 1.0]:
				t = Toy.new()
				t.paint(Color(0.55, 0.53, 0.5), West.METAL, 0.2)
				t.box(Vector3(0, 0, 0), Vector3(0.05, 0.10, 2.0), 0.02)
				var rod := MeshInstance3D.new()
				rod.mesh = t.mesh()
				rod.material_override = mat
				rod.set_meta("side", s)
				node.add_child(rod)
				rods.append(rod)
		else:
			var b: float = float(c[2]) * 0.5
			for z in ([-b, b] if c[0] == "tender" else [-b - 0.55, -b + 0.55, b - 0.55, b + 0.55]):
				_axle(node, z, 0.40, false)
	lamp.light_color = Color(1.0, 0.75, 0.42)
	lamp.omni_range = 16.0
	lamp.light_volumetric_fog_energy = 0.6
	lamp.position = Vector3(0, 2.7, -4.6)
	cars[0].node.add_child(lamp)
	# steam and smoke, on the same clockwork as the dust
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	smoke_mat.shader = preload("res://shaders/west_puff.gdshader")
	smoke_mat.render_priority = 2
	smoke_mat.set_shader_parameter("near_a", 3.0)
	smoke_mat.set_shader_parameter("near_b", 14.0)
	_smoke.transform_format = MultiMesh.TRANSFORM_3D
	_smoke.mesh = quad
	_smoke.instance_count = SMOKES
	for i in SMOKES:
		_smoke.set_instance_transform(i, Transform3D(Basis(Vector3(1, -1000, 1), Vector3.ZERO, Vector3.ZERO), Vector3.ZERO))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _smoke
	mi.material_override = smoke_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 200, 1400))
	out_there.add_child(mi)
	at = depot() - 130.0
	speed = FAST
	_place()


# Where the engine's nose stands when the coaches are at the platform.
func depot() -> float:
	return 33.0 - (West.LOOP.position.x + West.BEND) + 20.0


func _axle(node: Node3D, z: float, r: float, big: bool) -> void:
	var t := Toy.new()
	for s in [-1.0, 1.0]:
		t.paint(RED if big else Color(0.2, 0.17, 0.15), West.BEAM)
		var ring := []
		for k in 25:
			ring.append(Vector3(s * 0.74, cos(TAU * k / 24.0) * (r - 0.05), sin(TAU * k / 24.0) * (r - 0.05)))
		var fat := []
		fat.resize(25)
		fat.fill(0.06)
		t.tube(ring, fat, 6, false)
		for k in (12 if big else 8):
			var d := Vector3(0, cos(TAU * k / (12.0 if big else 8.0)), sin(TAU * k / (12.0 if big else 8.0)))
			t.tube([Vector3(s * 0.74, 0, 0) + d * 0.06, Vector3(s * 0.74, 0, 0) + d * (r - 0.05)], [0.035, 0.026], 5, false)
		if big:
			t.box(Vector3(s * 0.76, -r * 0.42, 0), Vector3(0.09, 0.26, 0.5), 0.03)  # the weight that balances the rod
	t.paint(Color(0.25, 0.23, 0.22), West.METAL, 0.3)
	t.tube([Vector3(-0.86, 0, 0), Vector3(0.86, 0, 0)], [0.08, 0.08], 8)
	var mi := MeshInstance3D.new()
	mi.mesh = t.mesh()
	mi.material_override = mat
	mi.position = Vector3(0, r + 0.2, z)
	node.add_child(mi)
	wheels.append({"node": mi, "r": r})


# ---------------------------------------------------------------- the cars, each facing -Z

func _engine(t: RefCounted) -> void:
	t.paint(BLACK, West.METAL, 0.15)
	t.box(Vector3(0, 1.08, -0.4), Vector3(1.1, 0.24, 7.4), 0.04)
	t.tube([Vector3(0, 2.12, -3.5), Vector3(0, 2.12, 1.5)], [0.66, 0.70], 24)
	t.paint(Color(0.32, 0.31, 0.31), West.METAL, 0.2)
	t.tube([Vector3(0, 2.12, -3.52), Vector3(0, 2.12, -3.0)], [0.69, 0.69], 24)  # smokebox
	t.paint(GOLD, West.METAL, 0.1)
	for z in [-2.9, -1.6, -0.3, 1.0]:
		var ring := []
		for k in 25:
			ring.append(Vector3(cos(TAU * k / 24.0) * 0.70, 2.12 + sin(TAU * k / 24.0) * 0.70, z))
		t.tube(ring, _all(25, 0.022), 5, false)
	# the tall stack that opens out at the top
	t.paint(BLACK, West.METAL, 0.2)
	t.lathe_at(Vector3(0, 2.7, -3.1), [Vector2(0.27, 0.0), Vector2(0.22, 0.2), Vector2(0.21, 0.7), Vector2(0.50, 1.25), Vector2(0.52, 1.35), Vector2(0.33, 1.62), Vector2(0.30, 1.62), Vector2(0.0, 1.45)], 20)
	t.paint(GOLD, West.METAL, 0.1)
	t.lathe_at(Vector3(0, 2.72, -1.6), [Vector2(0.36, 0.0), Vector2(0.34, 0.25), Vector2(0.31, 0.5), Vector2(0.18, 0.68), Vector2(0.0, 0.72)], 18)  # steam dome
	t.lathe_at(Vector3(0, 2.98, -2.35), [Vector2(0.20, 0.0), Vector2(0.17, 0.1), Vector2(0.10, 0.24), Vector2(0.0, 0.27)], 14)  # bell
	t.paint(RED, West.METAL, 0.1)
	t.lathe_at(Vector3(0, 2.75, -0.2), [Vector2(0.32, 0.0), Vector2(0.31, 0.42), Vector2(0.2, 0.55), Vector2(0.0, 0.57)], 18)  # sand
	t.paint(BLACK, West.METAL, 0.2)
	for s in [-1.0, 1.0]:
		t.tube([Vector3(s * 0.22, 2.75, -2.35), Vector3(s * 0.22, 3.12, -2.35)], [0.03, 0.03], 6)
		t.tube([Vector3(s * 0.80, 2.46, -3.3), Vector3(s * 0.84, 2.46, 1.5)], [0.02, 0.02], 5)  # hand rail
	# headlamp
	t.paint(RED, West.BEAM)
	t.box(Vector3(0, 3.02, -3.72), Vector3(0.5, 0.52, 0.42), 0.04)
	t.paint(Color(1.0, 0.8, 0.45), West.LAMP, 1.4)
	t.tube([Vector3(0, 3.02, -3.93), Vector3(0, 3.02, -3.96)], [0.19, 0.19], 14)
	t.paint(GOLD, West.METAL, 0.1)
	t.tube([Vector3(0, 2.12, -3.98), Vector3(0, 2.12, -4.05)], [0.24, 0.2], 16)
	# cylinders and the cowcatcher
	for s in [-1.0, 1.0]:
		t.paint(RED, West.METAL, 0.1)
		t.tube([Vector3(s * 0.96, 0.98, -3.05), Vector3(s * 0.96, 0.98, -2.05)], [0.27, 0.27], 16)
		t.paint(BLACK, West.METAL, 0.2)
		t.box(Vector3(s * 0.96, 1.36, -2.55), Vector3(0.34, 0.24, 0.8), 0.04)
		t.box(Vector3(s * 1.05, 1.72, -0.2), Vector3(0.42, 0.05, 4.6), 0.015)  # running board
		t.paint(Color(0.55, 0.53, 0.5), West.METAL, 0.2)
		t.tube([Vector3(s * 0.96, 0.98, -2.05), Vector3(s * 0.96, 0.98, -1.2)], [0.045, 0.045], 8)
	t.paint(RED, West.BEAM)
	t.box(Vector3(0, 1.02, -4.12), Vector3(2.3, 0.3, 0.2), 0.03)
	for k in 9:
		var x := (k - 4) * 0.26
		t.tube([Vector3(x, 0.95, -4.2), Vector3(x * 0.55, 0.22, -4.95 + absf(x) * 0.62)], [0.045, 0.045], 5)
	t.tube([Vector3(-1.04, 0.24, -4.32), Vector3(0, 0.22, -4.98), Vector3(1.04, 0.24, -4.32)], [0.05, 0.055, 0.05], 6)
	# cab
	t.paint(GREEN, West.PLANK, 0.3)
	for s in [-1.0, 1.0]:
		t.box(Vector3(s * 1.18, 1.75, 2.75), Vector3(0.08, 1.1, 2.1), 0.02)
		for z in [1.75, 3.75]:
			t.box(Vector3(s * 1.18, 2.7, z), Vector3(0.09, 1.3, 0.16), 0.02)
		t.box(Vector3(s * 1.18, 2.7, 2.75), Vector3(0.07, 1.2, 0.09), 0.02)
	t.box(Vector3(0, 2.2, 1.74), Vector3(2.36, 2.1, 0.08), 0.02)
	t.paint(CREAM, West.BEAM)
	for s in [-1.0, 1.0]:
		t.box(Vector3(s * 1.2, 2.32, 2.75), Vector3(0.14, 0.07, 2.2), 0.015)
	t.paint(Color(0.9, 0.6, 0.3), West.GLASS, 0.5)
	for s in [-1.0, 1.0]:
		_pane(t, Vector3(s * 0.8, 2.75, 1.69), Vector2(0.5, 0.6), Vector3.FORWARD)
	t.paint(BLACK, West.METAL, 0.3)
	t.sheet(14, 1, func(u: float, w: float) -> Vector3: return Vector3(lerpf(-1.42, 1.42, u), 3.36 + 0.26 * sin(u * PI), lerpf(1.45, 4.25, w)), true)
	t.sheet(14, 1, func(u: float, w: float) -> Vector3: return Vector3(lerpf(-1.42, 1.42, u), 3.32 + 0.26 * sin(u * PI), lerpf(1.45, 4.25, w)))
	t.box(Vector3(0, 1.2, 2.8), Vector3(2.3, 0.12, 2.4), 0.02)
	t.paint(Color(0.9, 0.3, 0.08), West.LAMP, 0.7)
	t.box(Vector3(0, 1.7, 1.82), Vector3(0.5, 0.34, 0.04), 0.01)


func _tender(t: RefCounted) -> void:
	t.paint(BLACK, West.METAL, 0.2)
	t.box(Vector3(0, 0.98, 0), Vector3(1.9, 0.22, 5.3), 0.03)
	t.paint(GREEN, West.PLANK, 0.25)
	t.box(Vector3(0, 1.72, 0.1), Vector3(2.4, 1.3, 4.9), 0.06)
	t.paint(GOLD, West.BEAM)
	for y in [1.14, 2.32]:
		for s in [-1.0, 1.0]:
			t.box(Vector3(s * 1.21, y, 0.1), Vector3(0.03, 0.05, 4.7), 0.01)
	for s: float in [-1.0, 1.0]:
		_name(t, Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 1.215, 1.74, 0.1)), "DRY FEATHER & WESTERN", 0.36, 4.2, GOLD)
	# split logs
	for k in 26:
		t.paint(Color(0.45, 0.31, 0.2).darkened(rng.randf() * 0.3), West.BEAM)
		var y := 2.42 + (k / 9) * 0.19
		var x := (k % 9 - 4) * 0.235 + (k / 9 % 2) * 0.1
		var z := rng.randf_range(-0.25, 0.25) - 0.4
		t.tube([Vector3(x, y, z - 1.5), Vector3(x + rng.randf_range(-0.06, 0.06), y, z + 1.5)], [0.105, 0.1], 6)


func _coach(t: RefCounted, long: float) -> void:
	var half := long * 0.5
	t.paint(BLACK, West.METAL, 0.3)
	t.box(Vector3(0, 0.98, 0), Vector3(1.7, 0.22, long), 0.03)
	for s in [-1.0, 1.0]:
		t.tube([Vector3(s * 0.6, 0.72, -half + 3.2), Vector3(s * 0.6, 0.72, half - 3.2)], [0.03, 0.03], 5)
	t.paint(RAW_FLOOR, West.PLANK, 0.5)
	t.box(Vector3(0, 1.14, 0), Vector3(2.5, 0.1, long), 0.02)
	var body := half - 0.95
	t.paint(RED, West.SIDING, 0.22)
	t.box(Vector3(0, 1.68, 0), Vector3(2.6, 1.0, body * 2.0), 0.02)
	t.box(Vector3(0, 3.14, 0), Vector3(2.6, 0.32, body * 2.0), 0.02)
	t.paint(CREAM, West.BEAM)
	var n := 9
	for s: float in [-1.0, 1.0]:
		t.box(Vector3(s * 1.31, 2.2, 0), Vector3(0.06, 0.07, body * 2.0), 0.015)
		for k in n + 1:
			var z := lerpf(-body + 0.08, body - 0.08, float(k) / n)
			t.box(Vector3(s * 1.27, 2.6, z), Vector3(0.09, 0.8, 0.17), 0.015)
		t.paint(Color.WHITE, West.GLASS, 0.75)
		for k in n:
			_pane(t, Vector3(s * 1.255, 2.6, lerpf(-body, body, (k + 0.5) / n)), Vector2(body * 2.0 / n, 0.8), Vector3(s, 0, 0))
		t.paint(CREAM, West.BEAM)
		_name(t, Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 1.312, 3.14, 0)), "DRY FEATHER & WESTERN", 0.2, 5.0, GOLD)
	for e: float in [-1.0, 1.0]:
		t.paint(RED, West.SIDING, 0.22)
		t.box(Vector3(0, 2.2, e * body), Vector3(2.5, 2.1, 0.08), 0.02)
		t.paint(Color(0.3, 0.13, 0.09), West.BEAM)
		t.box(Vector3(0, 2.12, e * (body + 0.05)), Vector3(0.75, 1.85, 0.06), 0.02)
		t.paint(BLACK, West.METAL, 0.2)
		for x in [-1.1, -0.42, 0.42, 1.1]:
			t.tube([Vector3(x, 1.18, e * (half - 0.06)), Vector3(x, 2.05, e * (half - 0.06))], [0.022, 0.022], 5)
		for x in [-0.76, 0.76]:
			t.tube([Vector3(x - 0.34, 2.05, e * (half - 0.06)), Vector3(x + 0.34, 2.05, e * (half - 0.06))], [0.026, 0.026], 5)
		for s in [-1.0, 1.0]:
			t.box(Vector3(s * 1.12, 0.72, e * (half - 0.45)), Vector3(0.4, 0.05, 0.6), 0.01)
	_roof(t, half + 0.1, 3.3)
	t.paint(CREAM, West.SIDING, 0.2)
	t.box(Vector3(0, 3.72, 0), Vector3(1.0, 0.34, body * 1.9), 0.03)
	t.paint(ROOF, West.METAL, 0.5)
	t.box(Vector3(0, 3.92, 0), Vector3(1.2, 0.07, body * 1.96), 0.03)
	t.tube([Vector3(0.5, 3.6, body * 0.7), Vector3(0.5, 4.3, body * 0.7)], [0.08, 0.08], 7)


const RAW_FLOOR := Color(0.5, 0.4, 0.3)
const ROOF := Color(0.27, 0.25, 0.24)

func _roof(t: RefCounted, half: float, y: float) -> void:
	t.paint(ROOF, West.METAL, 0.5)
	var f := func(u: float, w: float) -> Vector3: return Vector3(lerpf(-1.46, 1.46, u), y + 0.30 * sin(u * PI), lerpf(-half, half, w))
	t.sheet(14, 1, f, true)
	t.sheet(14, 1, func(u: float, w: float) -> Vector3: return (f.call(u, w) as Vector3) - Vector3(0, 0.05, 0))


func _caboose(t: RefCounted, long: float) -> void:
	var half := long * 0.5
	t.paint(BLACK, West.METAL, 0.3)
	t.box(Vector3(0, 0.98, 0), Vector3(1.7, 0.22, long), 0.03)
	t.paint(RAW_FLOOR, West.PLANK, 0.5)
	t.box(Vector3(0, 1.14, 0), Vector3(2.5, 0.1, long), 0.02)
	var body := half - 0.9
	t.paint(Color(0.55, 0.36, 0.14), West.SIDING, 0.4)
	t.box(Vector3(0, 2.25, 0), Vector3(2.55, 2.15, body * 2.0), 0.02)
	t.box(Vector3(0, 3.95, 0.3), Vector3(1.7, 0.85, 1.9), 0.02)
	for s: float in [-1.0, 1.0]:
		for z in [-1.7, 1.7]:
			t.paint(Color.WHITE, West.GLASS, 0.8)
			_pane(t, Vector3(s * 1.285, 2.45, z), Vector2(0.7, 0.7), Vector3(s, 0, 0))
			t.paint(CREAM, West.BEAM)
			for y in [2.06, 2.84]:
				t.box(Vector3(s * 1.3, y, z), Vector3(0.07, 0.08, 0.9), 0.01)
			for q in [-0.39, 0.39]:
				t.box(Vector3(s * 1.3, 2.45, z + q), Vector3(0.07, 0.8, 0.08), 0.01)
		t.paint(Color.WHITE, West.GLASS, 0.8)
		_pane(t, Vector3(s * 0.856, 4.0, 0.3), Vector2(1.3, 0.45), Vector3(s, 0, 0))
		_name(t, Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 1.28, 2.45, 0)), "7", 0.62, 0.6, CREAM)
	for e: float in [-1.0, 1.0]:
		t.paint(Color(0.3, 0.13, 0.09), West.BEAM)
		t.box(Vector3(0, 2.12, e * (body + 0.02)), Vector3(0.75, 1.85, 0.06), 0.02)
		t.paint(BLACK, West.METAL, 0.2)
		for x in [-1.1, -0.42, 0.42, 1.1]:
			t.tube([Vector3(x, 1.18, e * (half - 0.06)), Vector3(x, 2.05, e * (half - 0.06))], [0.022, 0.022], 5)
		for x in [-0.76, 0.76]:
			t.tube([Vector3(x - 0.34, 2.05, e * (half - 0.06)), Vector3(x + 0.34, 2.05, e * (half - 0.06))], [0.026, 0.026], 5)
	_roof(t, half + 0.05, 3.3)
	t.paint(ROOF, West.METAL, 0.5)
	t.box(Vector3(0, 4.42, 0.3), Vector3(1.95, 0.08, 2.15), 0.03)
	t.tube([Vector3(0.6, 3.4, -1.6), Vector3(0.6, 4.4, -1.6)], [0.09, 0.09], 7)
	t.paint(Color(0.9, 0.1, 0.05), West.LAMP, 0.8)
	t.ball(Vector3(1.1, 2.75, half - 0.7), Vector3(0.09, 0.13, 0.09), 8, 6)


func _pane(t: RefCounted, mid: Vector3, size: Vector2, out: Vector3) -> void:
	var x := Vector3.UP.cross(out).normalized()
	var k: int = t.v.size()
	for p: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		t.point(mid + x * p.x * size.x * 0.5 + Vector3.UP * p.y * size.y * 0.5, out, p)
	t.tri(k, k + 1, k + 2)
	t.tri(k, k + 2, k + 3)


func _name(t: RefCounted, where: Transform3D, words: String, tall: float, wide: float, ink: Color) -> void:
	var keep: RefCounted = west.t
	west.t = t
	west._words(where, words, tall, wide, ink)
	west.t = keep


func _all(k: int, r: float) -> Array:
	var a := []
	a.resize(k)
	a.fill(r)
	return a


# ---------------------------------------------------------------- running

# who: places of those it must never touch, in the town's metres.
func step(dt: float, who: Array) -> void:
	_clock += dt
	smoke_mat.set_shader_parameter("clock", _clock)
	var long := West.rail_length()
	# the nearest thing to stop for: somebody on the rails ahead
	var room := INF
	for p: Vector3 in who:
		if absf(West.rail_gap(p)) > 3.4:
			continue
		var ahead := _along(p) - at
		ahead = fposmod(ahead, long)
		if ahead < 60.0:
			room = minf(room, ahead - 7.0)
	held = room < 24.0
	var to_depot := fposmod(depot() - at, long)
	if to_depot > 90.0:
		_through = false
	var want := FAST
	var was := speed
	if driven:
		want = _drive(dt)
	elif wait > 0.0:
		wait -= dt
		want = 0.0
		_bell = 0.0
		if wait <= 3.0 and wait + dt > 3.0:
			calls.append("whistle")
	else:
		if to_depot < 75.0 and to_depot > 0.02 and not _through:
			want = minf(want, sqrt(maxf(2.0 * 0.62 * to_depot, 0.0)) + 0.12)
			_bell -= dt
			if _bell <= 0.0 and to_depot > 6.0 and to_depot < 45.0:
				_bell = 1.15
				calls.append("bell")
		# a little slower round the bends
		if absf(absf(_bend_at(at))) > 0.001:
			want = minf(want, 6.6)
	if held:
		if _held_t <= 0.0 and speed > 0.3:
			calls.append("whistle")
			_held_t = 9.0
		want = minf(want, sqrt(maxf(2.0 * 1.6 * (room - 0.5), 0.0)))
	_held_t -= dt
	var rate := 0.42 if want > speed else (2.6 if held else 1.0)
	if driven:
		rate = 1.3 if want > speed else (3.2 if held else (2.4 if throttle < 0.0 else 1.3))
	speed = move_toward(speed, want, rate * dt)
	if room < 0.5:
		speed = 0.0
	if driven and speed <= 0.0 and was > 0.0:
		calls.append("stop")
	var go := speed * dt
	if not driven and not _through and wait <= 0.0 and to_depot > 0.0 and go >= to_depot - 0.03 and to_depot < 1.0:
		go = to_depot
		speed = 0.0
		wait = REST
		calls.append("stop")
	at = fposmod(at + go + (0.0001 if wait > 0.0 and wait <= dt else 0.0), long)
	if not driven and wait <= 0.0 and to_depot < 0.001:
		at = fposmod(at + 0.02, long)
	# before each road it blows for the crossing; a driver does that himself
	for c in West.CROSSINGS if not driven else []:
		var d := fposmod(_along(c[0]) - at, long)
		if d < 58.0 and d + go >= 58.0:
			calls.append("whistle")
	roll += go
	_beat += go
	var turn_len := TAU * 0.78 / 4.0  # four puffs to each turn of the big wheels
	if _beat > turn_len:
		_beat = fmod(_beat, turn_len)
		chuffs += 1
		calls.append("chuff")
		var up := 3.2 + 1.6 * minf(speed / FAST, 1.0)
		_puff(Vector3(0, 4.35, -3.1), Vector3(0, up, 0), 0.62, 0.50, 5.2, 2.6)
	_idle -= dt
	if speed < 0.5 and _idle <= 0.0:
		_idle = rng.randf_range(0.5, 1.0)
		_puff(Vector3(0, 4.35, -3.1), Vector3(0, 1.5, 0), 0.4, 0.26, 4.0, 1.9)
		if rng.randf() < 0.3:
			_puff(Vector3(1.25 * (1.0 if rng.randf() < 0.5 else -1.0), 0.8, -2.6), Vector3(0, 0.2, 0), 0.4, 0.3, 2.0, 2.0)
	_sway += dt * speed
	_place()


# At the throttle: it gathers speed while you hold it open, keeps it when you let go, and brakes.
func _drive(dt: float) -> float:
	wait = 0.0
	if throttle > 0.05:
		_aim = minf(maxf(_aim, speed) + 1.3 * throttle * dt, TOP)
	elif throttle < -0.05:
		_aim = maxf(minf(_aim, speed) + 2.4 * throttle * dt, 0.0)
	if held:
		_aim = minf(_aim, speed)
	# it eases off for the bends by itself, a little before each one
	for ahead: float in [0.0, 14.0, 28.0]:
		if absf(_bend_at(at + ahead)) > 0.001:
			return minf(_aim, BENDS)
	return _aim


func take_over() -> void:
	driven = true
	throttle = 0.0
	wait = 0.0
	_aim = speed


# Back to the timetable, from wherever it is and however fast it goes.
func hand_back() -> void:
	driven = false
	throttle = 0.0
	wait = 0.0
	var room := fposmod(depot() - at, West.rail_length())
	_through = room < 90.0 and speed * speed > 2.0 * 0.6 * room


# Steam from the whistle, on top of the dome.
func blow() -> void:
	for k in 5:
		_puff(Vector3(0.1, 3.5, -1.6), Vector3(rng.randfn() * 0.3, 3.2 + k * 0.5, 0), 0.30, 0.42, 1.8, 2.2)


# The curve of the track just there.
func _bend_at(s: float) -> float:
	var a: Vector3 = West.rail_at(s)[1]
	var b: Vector3 = West.rail_at(s + 1.0)[1]
	return a.signed_angle_to(b, Vector3.UP)


# How far along the loop the place nearest p is.
func _along(p: Vector3) -> float:
	var r := West.LOOP
	var b := West.BEND
	var lx := r.size.x - 2.0 * b
	var lz := r.size.y - 2.0 * b
	var arc := PI * 0.5 * b
	var x := p.x - r.position.x
	var z := p.z - r.position.y
	var starts := [0.0, lx + arc, lx + arc + lz + arc, 2.0 * (lx + arc) + lz + arc]
	var c := Vector2(clampf(x, b, r.size.x - b), clampf(z, b, r.size.y - b))
	var d := Vector2(x, z) - c
	if absf(d.x) > 0.0001 and absf(d.y) > 0.0001:  # by a bend
		if d.x > 0.0 and d.y < 0.0: return starts[0] + lx + b * atan2(d.x, -d.y)
		if d.x > 0.0: return starts[1] + lz + b * atan2(d.y, d.x)
		if d.y > 0.0: return starts[2] + lx + b * atan2(-d.x, d.y)
		return starts[3] + lz + b * atan2(-d.y, -d.x)
	# by a straight, or somewhere in the middle
	var near := [z, r.size.x - x, r.size.y - z, x]
	var k := near.find(near.min())
	if k == 0: return starts[0] + c.x - b
	if k == 1: return starts[1] + c.y - b
	if k == 2: return starts[2] + (r.size.x - b) - c.x
	return starts[3] + (r.size.y - b) - c.y


func _puff(where: Vector3, v: Vector3, size: float, thick: float, long: float, grow: float) -> void:
	var node: Node3D = cars[0].node
	var p := West.to_world(node.transform * where)
	var along: Vector3 = -node.transform.basis.z * speed * West.SCALE * 0.35
	_smoke.set_instance_transform(_next, Transform3D(Basis(Vector3(size * West.SCALE, _clock, long), v * West.SCALE + along + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.3, Vector3(grow, thick, rng.randf())), p))
	_next = (_next + 1) % SMOKES


func _place() -> void:
	for c in cars:
		var mid: float = at - float(c.off)
		var a: Vector3 = West.rail_at(mid + float(c.base) * 0.5)[0]
		var b: Vector3 = West.rail_at(mid - float(c.base) * 0.5)[0]
		var d := (a - b).normalized()
		var p := (a + b) * 0.5
		c.pos = p
		c.dir = d
		var rock := sin(_sway * 0.55 + float(c.off)) * 0.006 * minf(speed / 4.0, 1.0)
		(c.node as Node3D).transform = Transform3D(Basis.looking_at(d, Vector3.UP) * Basis(Vector3.BACK, rock), p)
	for q in wheels:
		(q.node as Node3D).rotation.x = -roll / float(q.r)
	var turn := roll / 0.78
	for r in rods:
		var s: float = r.get_meta("side")
		var a := turn + (PI * 0.5 if s > 0.0 else 0.0)
		r.position = Vector3(s * 0.86, 0.98 + cos(a) * 0.30, 1.45 - sin(a) * 0.30)


# Out of the way of the cars: like the town's own push_out. y is how high the feet are.
func push_out(p: Vector3, r: float, y: float) -> Vector3:
	if y > 3.4 or absf(West.rail_gap(p)) > WIDE + r + 1.5:
		return p
	for c in cars:
		var d: Vector3 = c.dir
		var side := Vector3(-d.z, 0, d.x)
		var o: Vector3 = p - (c.pos as Vector3)
		var u := o.dot(d)
		var w := o.dot(side)
		var half: float = float(c.long) * 0.5 + GAP * 0.5
		if absf(u) < half + r and absf(w) < WIDE + r:
			if absf(u) > half and absf(u) - half > absf(w) - WIDE:
				u = signf(u) * (half + r)
			else:
				w = signf(w if w != 0.0 else 1.0) * (WIDE + r)
			p = (c.pos as Vector3) + d * u + side * w + Vector3(0, p.y - (c.pos as Vector3).y, 0)
	return p


# How high its roof is over a place, 0 where there is no train.
func top_at(p: Vector3, more := 0.0) -> float:
	if absf(West.rail_gap(p)) > 4.0:
		return 0.0
	for c in cars:
		var d: Vector3 = c.dir
		var o: Vector3 = p - (c.pos as Vector3)
		if absf(o.dot(d)) < float(c.long) * 0.5 + 0.4 + more and absf(o.x * d.z - o.z * d.x) < WIDE + 0.2 + more:
			return 4.5
	return 0.0


func light(lit: Color, shade: Color, sun_dir: Vector3, glow: float) -> void:
	smoke_mat.set_shader_parameter("sun_dir", sun_dir)
	smoke_mat.set_shader_parameter("lit_col", lit.lerp(Color.WHITE * lit.get_luminance() * 1.3, 0.55))
	smoke_mat.set_shader_parameter("shade_col", shade.lerp(Color.WHITE * shade.get_luminance(), 0.6))
	smoke_mat.set_shader_parameter("wind", Vector3(0.94, 0, 0.34) * 1.6)
	lamp.light_energy = 0.5 + 2.2 * glow
