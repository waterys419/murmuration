extends RefCounted
## Fir trees for the winter wonderland, grown bough by bough. Every mesh is one unit tall.
## COLOR: r how open to the light, g height, b how near a tip. UV.x: 0 needles, 1 bark, 2 snow.

const Toy := preload("res://toy.gd")

var rng := RandomNumberGenerator.new()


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
func tree(tiers: int, around: int, width: float, nu: int, nv: int, trunk := 0.028) -> ArrayMesh:
	var t := Toy.new()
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
			_fan(t, Vector3(0, y + rng.randf_range(-0.012, 0.012), 0), dir, length, length * lerpf(0.5, 0.62, q) + 0.012, rng.randf_range(0.5, 0.72), 5, nu, nv, y)
	# the leader
	t.col = Color(1.0, 1.0, 0.7)
	t.tube([Vector3(0, 0.94, 0), Vector3(0, 1.0, 0)], [0.011, 0.002], 6, true)
	return t.mesh()


func scatter(list: Array, mesh: ArrayMesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		var h: float = list[i][1]
		var fat := rng.randf_range(0.88, 1.18)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h * fat, h, h * fat)), list[i][0]))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf() * TAU, 0.0, 0.0))
	return mm
