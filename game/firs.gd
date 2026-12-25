extends RefCounted
## Fir trees for the winter wonderland, grown bough by bough. Every mesh is one unit tall.
## COLOR: r how open to the light, g height, b how near a tip. UV.x: 0 needles, 1 bark, 2 snow, 3 full twigs.

const Toy := preload("res://toy.gd")

var rng := RandomNumberGenerator.new()
var plain := false  # grow the same tree with fewer sides to every twig, for seeing from further off
var tips := []  # [end of a bough, which way it points, how long], of the last tree grown


# One bough: a drooping fan with soft fingers along its edge, arched across like a real branch.
func _fan(t: Toy, root: Vector3, dir: Vector3, length: float, width: float, droop: float, fingers: int, nu: int, nv: int, y: float) -> void:
	var side := dir.cross(Vector3.UP).normalized()
	var bend := rng.randf_range(-0.12, 0.12)
	var first := t.v.size()
	var pts := PackedVector3Array()
	for j in nv + 1:
		var s := float(j) / nv
		for i in nu + 1:
			var a := (float(i) / nu) * 2.0 - 1.0
			var finger := absf(cos(a * PI * 0.5 * fingers))
			var reach := lerpf(1.0, 0.8 + 0.2 * finger, smoothstep(0.35, 1.0, s)) * (1.0 - 0.36 * a * a)
			var wide := sin(minf(s * 1.25 + 0.16, 1.0) * PI * 0.5) * (1.0 - 0.45 * smoothstep(0.55, 1.0, s))
			var out := s * length * reach
			var drop := droop * length * (0.35 * s + 0.65 * s * s) - length * 0.10 * smoothstep(0.75, 1.0, s)
			var arch := width * 0.55 * a * a * wide - width * 0.16 * finger * s
			pts.append(root + dir * out + side * (a * width * wide + bend * out * s) - Vector3.UP * (drop + arch))
	var w := nu + 1
	for j in nv + 1:
		for i in nu + 1:
			var a := pts[j * w + maxi(i - 1, 0)]
			var b := pts[j * w + mini(i + 1, nu)]
			var d := pts[maxi(j - 1, 0) * w + i]
			var e := pts[mini(j + 1, nv) * w + i]
			var nn := (b - a).cross(e - d)
			if nn.y < 0.0:
				nn = -nn
			nn = (nn.normalized() + Vector3.UP * 0.25 + dir * 0.2).normalized()
			var s := float(j) / nv
			var u := (float(i) / nu) * 2.0 - 1.0
			t.col = Color(lerpf(0.12, 1.0, pow(s, 0.8)) * (1.0 - 0.25 * u * u), y, smoothstep(0.55, 1.0, s))
			t.point(pts[j * w + i], nn, Vector2(s * length * 30.0, u * 1.3))
	t._weave(first, nv + 1, w)


# A whole tree. tiers rings of boughs, each a little shorter than the one below.
func tree(tiers: int, around: int, width: float, nu: int, nv: int, trunk := 0.028, fingers := 5, wide_k := 1.0) -> ArrayMesh:
	var t := Toy.new()
	tips.clear()
	t.mat = 1
	t.col = Color(0.5, 0.0, 0.0)
	t.tube([Vector3(0, -0.03, 0), Vector3(0, 0.3, 0), Vector3(0, 0.94, 0)], [trunk, trunk * 0.6, trunk * 0.1], 7, false)
	t.mat = 0
	var turn := rng.randf() * TAU
	for k in tiers:
		var q := float(k) / (tiers - 1)
		var y := lerpf(0.13, 0.965, pow(q, 0.82))
		var reach := width * pow(1.0 - q, 0.8) + 0.034
		var count := maxi(int(round(lerpf(around, 4.0, q))), 4)
		turn += 0.7
		for i in count:
			var a := turn + TAU * (i + rng.randf_range(-0.16, 0.16)) / count
			var dir := Vector3(cos(a), 0, sin(a))
			var length := reach * rng.randf_range(0.86, 1.14)
			var root := Vector3(0, y + rng.randf_range(-0.012, 0.012), 0)
			var droop := rng.randf_range(0.5, 0.72)
			_fan(t, root, dir, length, length * wide_k * lerpf(0.5, 0.62, q) + 0.012, droop, fingers, nu, nv, y)
			tips.append([root + dir * length * 0.96 - Vector3.UP * (droop - 0.09) * length, dir, length])
	# the leader
	t.col = Color(1.0, 1.0, 0.7)
	t.tube([Vector3(0, 0.94, 0), Vector3(0, 1.0, 0)], [0.011, 0.002], 6, true)
	return t.mesh()


# One full twig: a plump brush of needles that bends down and lifts again at its end.
func _brush(t: Toy, a: Vector3, dir: Vector3, length: float, fat: float, sag: float, open: float, hf: float, seg := 6) -> void:
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir).normalized()
	var first := t.v.size()
	var rings := [[0.0, 0.5], [0.22, 0.95], [0.52, 1.0], [0.8, 0.66], [1.0, 0.06]]
	if plain:
		rings = [[0.0, 0.5], [0.42, 1.0], [1.0, 0.06]]
		seg = 4
	for q in rings:
		var s: float = q[0]
		var r: float = q[1] * fat
		var c := a + dir * length * s - Vector3.UP * sag * length * (s * s - 0.55 * pow(s, 4.0))
		var slope := lerpf(-0.25, 1.1, s)
		for i in seg + 1:
			var th := TAU * i / seg
			var d := side * cos(th) + up * sin(th) * 0.72
			# a little ragged, like real needles
			var rag := 1.0 + (0.16 if i % 2 == 0 else -0.1) * sin(s * 3.0)
			t.col = Color(clampf(open * (0.35 + 0.65 * s) * (0.75 + 0.25 * sin(th)), 0.0, 1.0), hf, smoothstep(0.35, 1.0, s))
			t.point(c + d * r * rag, (d + dir * slope * 0.5).normalized(), Vector2(s * length, float(i) / seg))
	t._weave(first, rings.size(), seg + 1)


# A fir to be looked at from close by, in real metres: rows of full boughs round a dark heart,
# each bough a spray of twigs, with cushions of snow on many of them. gap is the space between rows.
func lush(tall: float, wide: float, gap: float, across: float, snowy: float) -> ArrayMesh:
	var t := Toy.new()
	tips.clear()
	var reach := func(y: float) -> float: return wide * pow(clampf(1.0 - y / tall, 0.0, 1.0), 0.86) + 0.12
	t.mat = 1
	t.col = Color(0.5, 0.0, 0.0)
	t.lathe([Vector2(wide * 0.1, -1.0), Vector2(wide * 0.075, tall * 0.06), Vector2(wide * 0.06, tall * 0.12)], 14)
	# the dark heart, so no sky shows through
	t.mat = 3
	var heart := []
	for i in 13:
		var y := lerpf(tall * 0.055, tall * 0.97, i / 12.0)
		heart.append(Vector2(reach.call(y) * 0.6, y))
	heart.push_front(Vector2(0.05, tall * 0.075))
	t.col = Color(0.05, 0.3, 0.0)
	t.lathe(heart, 20)
	var y := tall * 0.075
	var turn := 0.0
	while y < tall * 0.985:
		var r: float = reach.call(y)
		var q := y / tall
		var count := maxi(int(TAU * r / across), 5)
		turn += 0.5 * TAU / count + 0.13
		for i in count:
			var a := turn + TAU * (i + rng.randf_range(-0.2, 0.2)) / count
			var dir := Vector3(cos(a), 0, sin(a))
			var out := r * rng.randf_range(0.93, 1.07)
			var len_ := minf(maxf(out * 0.62, 0.35), across * 1.75)
			var root := dir * (out - len_) + Vector3.UP * (y + len_ * 0.42 + rng.randf_range(-0.12, 0.12) * gap)
			var fwd := (dir - Vector3.UP * 0.26).normalized()
			var fat := len_ * 0.135
			var sag := rng.randf_range(0.3, 0.42)
			var hf := q
			# the middle twig, then pairs that reach out sideways
			_brush(t, root, fwd, len_, fat, sag, 1.0, hf)
			for k in 2:
				var s := [0.26, 0.55][k] as float
				var at := root + fwd * len_ * s - Vector3.UP * sag * len_ * s * s
				for side in [-1.0, 1.0]:
					var sd := (fwd.rotated(Vector3.UP, side * rng.randf_range(0.72, 0.95))).normalized()
					_brush(t, at, sd, len_ * [0.6, 0.42][k], fat * [0.9, 0.78][k], sag * 0.9, 0.85, hf, 5)
			var tip := root + fwd * len_ - Vector3.UP * sag * len_ * 0.45
			tips.append([tip, dir, len_])
			if rng.randf() < snowy:
				# snow lying along the bough
				t.mat = 2
				t.col = Color(1.0, hf, 0.0)
				var c := root + fwd * len_ * 0.6 - Vector3.UP * sag * len_ * 0.3 + Vector3.UP * fat * 0.75
				var keep := t.xf
				t.xf = Transform3D(Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, 0.62), c)
				t.ball(Vector3.ZERO, Vector3(len_ * rng.randf_range(0.15, 0.24), fat * rng.randf_range(0.45, 0.65), len_ * rng.randf_range(0.24, 0.34)), 6 if plain else 12, 4 if plain else 7)
				t.xf = keep
				t.mat = 3
		y += gap * lerpf(1.0, 0.55, q)
	t.col = Color(1.0, 1.0, 0.8)
	_brush(t, Vector3.UP * tall * 0.95, Vector3(0.02, 1, 0.01).normalized(), tall * 0.055, wide * 0.018, 0.0, 1.0, 1.0)
	return t.mesh()


# The same tree twice: as it is from close by, and a plainer one for further off and for shadows.
func lush_pair(tall: float, wide: float, gap: float, across: float, snowy: float) -> Array[ArrayMesh]:
	var start := rng.state
	plain = true
	var far := lush(tall, wide, gap, across, snowy)
	plain = false
	rng.state = start
	return [lush(tall, wide, gap, across, snowy), far]


# mesh is one unit tall, or tall / unit if it was grown in metres.
func scatter(list: Array, mesh: ArrayMesh, unit := 1.0) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	var stands := []  # kept beside it, so the trees can be shared out later
	for i in list.size():
		var h: float = list[i][1] * unit
		var fat := rng.randf_range(0.88, 1.18)
		stands.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h * fat, h, h * fat)), list[i][0]), Color(rng.randf(), rng.randf() * TAU, 0.0, 0.0)])
		mm.set_instance_transform(i, stands[i][0])
		mm.set_instance_custom_data(i, stands[i][1])
	mm.set_meta("stands", stands)
	return mm
