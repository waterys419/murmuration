extends Node3D
## Who lives in the winter wonderland: Santa, who walks round the village and now and then takes his
## sleigh for a slow circle through the sky, his reindeer, and the elves.
## Every figure is one mesh; the shader moves its arms, legs and head.

enum { WALK, BOARD, FLY, ALIGHT }

const Toy := preload("res://toy.gd")
const Wonder := preload("res://wonder.gd")
const FUR := Color(0.97, 0.96, 0.95)
const SKIN := Color(0.97, 0.76, 0.64)
const RED := Color(0.78, 0.1, 0.12)
const GOLD := Color(0.96, 0.74, 0.32)
const BLACK := Color(0.13, 0.12, 0.14)
const SANTA_SIZE := 1.62
const DEER_SIZE := 1.25
const PAIRS := 3

var land: RefCounted
var santa: MultiMesh
var deer: MultiMesh
var traces: MultiMesh
var sleigh := MeshInstance3D.new()
var way := Curve3D.new()  # the sleigh's round, from its place by the workshop and back again
var walk := Curve3D.new()  # Santa's round on foot
var state := WALK
var t := 0.0
var along := 0.0  # how far along the flight
var strolled := 0.0
var speed := 0.0
var santa_wave := 0.0
var santa_at := Vector3.ZERO
var flights := 0
var elves := []  # what each elf is busy with
var elf_mm: MultiMesh
var gift_mm: MultiMesh
const ELF_SIZE := 1.12
var _clock := 0.0


func build(where: RefCounted, still: Material, moving: Material) -> void:
	land = where
	_lay_ways()
	santa = _group(_santa(), 1, moving)
	deer = _group(_deer(), PAIRS * 2 + 3, moving)
	sleigh.mesh = _sleigh()
	sleigh.material_override = still
	add_child(sleigh)
	var line := Toy.new()
	line.paint(Color(0.55, 0.12, 0.12), Toy.CLOTH)
	line.tube([Vector3.ZERO, Vector3(0, 0, 1)], [1.0, 1.0], 6, false)
	traces = _group(line.mesh(), PAIRS * 2, still)
	# three more rest in and by the stable
	var c: Vector3 = Wonder.WORKSHOP
	var rest := [[Vector3(c.x + 12.0, 0, c.z - 1.0), 2.2, 50], [Vector3(c.x + 14.5, 0, c.z + 4.6), -0.5, 50], [Vector3(c.x + 13.6, 0, c.z - 5.6), 0.9, 0]]
	for k in 3:
		var p: Vector3 = rest[k][0]
		p.y = land.height(p.x, p.z) - (0.92 * DEER_SIZE if rest[k][2] == 50 else 0.0)
		deer.set_instance_transform(PAIRS * 2 + k, Transform3D(Basis(Vector3.UP, rest[k][1]).scaled(Vector3.ONE * DEER_SIZE), p))
		deer.set_instance_custom_data(PAIRS * 2 + k, Color(0, 0, 0, rest[k][2]))
	_elves(still, moving)
	step(0.0, Vector3(0, 1e6, 0))


func _group(mesh: Mesh, count: int, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.custom_aabb = AABB(Vector3(-160, -10, -160), Vector3(320, 90, 320))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	add_child(mi)
	return mm


func _curve(points: Array, closed: bool, curve: Curve3D) -> void:
	var n := points.size()
	for i in n:
		var a: Vector3 = points[(i - 1 + n) % n] if closed or i > 0 else points[i]
		var b: Vector3 = points[(i + 1) % n] if closed or i < n - 1 else points[i]
		var here: Vector3 = points[i]
		var d := (b - a).normalized()
		curve.add_point(here, -d * here.distance_to(a) * 0.33, d * here.distance_to(b) * 0.33)
	curve.bake_interval = 0.6


func _lay_ways() -> void:
	var g := func(x: float, z: float, up: float) -> Vector3: return Vector3(x, land.height(x, z) + up, z)
	var p: Vector3 = Wonder.PARK
	_curve([g.call(p.x, p.z, 0.0), g.call(58, -67, 0.0), g.call(84, -56, 7.0), Vector3(101, 27, -18), Vector3(88, 40, 34), Vector3(38, 49, 82), Vector3(-34, 51, 84),
		Vector3(-88, 47, 34), Vector3(-101, 39, -30), Vector3(-92, 25, -80), g.call(-58, -99, 7.0), g.call(-26, -88, 0.3), g.call(6, -79, 0.0), g.call(p.x, p.z, 0.0)], false, way)
	# the last stretch arrives the way the first one leaves
	way.set_point_in(way.point_count - 1, Vector3(-9, 0, -1.8))
	way.set_point_out(0, Vector3(8, 0, 1.7))
	var stroll := [Vector2(31, -67), Vector2(29, -61), Vector2(23, -52), Vector2(14, -47), Vector2(3, -42), Vector2(1, -30), Vector2(9, -19), Vector2(18.5, -8), Vector2(19, 6), Vector2(13, 16),
		Vector2(1, 20), Vector2(-12, 17), Vector2(-20, 5), Vector2(-19, -8), Vector2(-10, -18), Vector2(-2, -30), Vector2(1, -44), Vector2(13, -49.5), Vector2(23, -55), Vector2(29, -63), Vector2(31, -67)]
	var on := []
	for q: Vector2 in stroll:
		on.append(g.call(q.x, q.y, 0.0))
	_curve(on, false, walk)


# ---------------------------------------------------------------- every frame

func step(dt: float, bird: Vector3) -> void:
	_clock += dt
	t += dt
	match state:
		WALK:
			strolled += dt * 2.7 * (1.0 - 0.85 * santa_wave)
			if strolled >= walk.get_baked_length():
				state = BOARD
				t = 0.0
		BOARD:
			if t > 3.0:
				state = FLY
				flights += 1
				along = 0.0
				speed = 0.0
		FLY:
			var left := way.get_baked_length() - along
			var goal := minf(11.5, sqrt(maxf(left, 0.0) * 2.6) + 0.15)
			speed = move_toward(speed, goal, dt * (2.2 if goal > speed else 6.0))
			along += speed * dt
			if left < 0.25:
				along = 0.0
				state = ALIGHT
				t = 0.0
		ALIGHT:
			if t > 3.0:
				state = WALK
				strolled = 0.0
	_pose_sleigh()
	_pose_santa(dt, bird)
	_pose_elves(dt, bird)


# A place on the sleigh's way, facing along it. Past either end it carries straight on.
func _on_way(s: float) -> Transform3D:
	var full := way.get_baked_length()
	var q := clampf(s, 0.0, full)
	var at := way.sample_baked(q)
	var d := way.sample_baked(minf(q + 1.2, full)) - way.sample_baked(maxf(q - 1.2, 0.0))
	d = d.normalized()
	at += d * (s - q)
	if s != q:
		at.y = land.height(at.x, at.z)
	return Transform3D(Basis.looking_at(-d, Vector3.UP), at)


func airborne() -> float:
	return smoothstep(1.0, 6.0, sleigh.position.y - land.height(sleigh.position.x, sleigh.position.z))


func _pose_sleigh() -> void:
	var here := _on_way(along)
	var up := smoothstep(0.0, 4.0, here.origin.y - land.height(here.origin.x, here.origin.z))
	var ahead := _on_way(along + 9.0)
	var bend := here.basis.z.signed_angle_to(ahead.basis.z, Vector3.UP)
	here.basis = here.basis * Basis(Vector3(0, 0, 1), -bend * 0.55 * up)
	here.origin.y += 0.12 * sin(_clock * 1.1) * up
	sleigh.transform = here
	var team: Array[Transform3D] = []
	var brisk := clampf(speed / 7.0, 0.0, 1.0) if state == FLY else 0.0
	for k in PAIRS:
		var f := _on_way(along + 5.6 + k * 3.3)
		f.origin.y += (0.25 * k + 0.14 * sin(_clock * 1.4 - k)) * up
		for side in 2:
			var i := k * 2 + side
			var off := 1.05 if side == 1 else -1.05
			var at := f.origin + f.basis.x * off
			if up < 0.01:
				at.y = land.height(at.x, at.z)
			team.append(Transform3D(f.basis, at))
			deer.set_instance_transform(i, Transform3D(f.basis.scaled(Vector3.ONE * DEER_SIZE), at))
			deer.set_instance_custom_data(i, Color(fmod(along * 0.62 + i * 0.9, TAU), brisk, 0.0, i))
			# a red trace from the sleigh, or from the deer behind
			var to := at + f.basis * Vector3(-off * 0.36, 1.72, -0.2)
			var from: Vector3
			if k == 0:
				from = here * Vector3(off * 0.5, 1.5, 2.9)
			else:
				from = team[i - 2] * Vector3(-off * 0.36, 1.72, 0.2)
			var d := to - from
			traces.set_instance_transform(i, Transform3D(Basis.looking_at(-d, Vector3.UP).scaled_local(Vector3(0.05, 0.05, d.length())), from))


func _pose_santa(dt: float, bird: Vector3) -> void:
	var seat_ := sleigh.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.42, 0.35))
	var foot := _walker(strolled if state == WALK else (walk.get_baked_length() if state == BOARD else 0.0), walk)
	var k := 0.0
	match state:
		BOARD: k = smoothstep(0.0, 1.0, t / 2.2)
		FLY: k = 1.0
		ALIGHT: k = 1.0 - smoothstep(0.0, 1.0, (t - 0.6) / 2.2)
	var at := foot.interpolate_with(seat_, k)
	at.origin.y += sin(k * PI) * 1.5
	santa_at = at.origin
	santa_wave = move_toward(santa_wave, 1.0 if bird.distance_to(at.origin) < 17.0 else 0.0, dt * 1.6)
	santa.set_instance_transform(0, Transform3D(at.basis.orthonormalized().scaled(Vector3.ONE * SANTA_SIZE), at.origin))
	santa.set_instance_custom_data(0, Color(fmod(strolled * 1.15, TAU), (1.0 - santa_wave) if state == WALK else 0.0, santa_wave, 40.0 if k > 0.5 else 0.0))


func _walker(s: float, curve: Curve3D) -> Transform3D:
	var full := curve.get_baked_length()
	var at := curve.sample_baked(clampf(s, 0.0, full))
	var d := curve.sample_baked(minf(s + 0.8, full)) - curve.sample_baked(maxf(s - 0.8, 0.0))
	d.y = 0.0
	at.y = land.height(at.x, at.z)
	return Transform3D(Basis.looking_at(-d.normalized() if d.length() > 0.01 else Vector3.FORWARD, Vector3.UP), at)


# Where a bird can sit and ride along: on the sack of presents.
func seat() -> Transform3D:
	var s := sleigh.global_transform
	return Transform3D(s.basis * Basis(Vector3.UP, PI), s * Vector3(0, 3.42, -1.35))


# ---------------------------------------------------------------- the elves

func _elves(still: Material, moving: Material) -> void:
	var g := func(points: Array) -> Curve3D:
		var on := []
		for q: Vector2 in points:
			on.append(Vector3(q.x, land.height(q.x, q.y), q.y))
		var c := Curve3D.new()
		_curve(on, false, c)
		return c
	# carrying presents from the workshop to the tree, to the sleigh and round the square
	elves.append({"do": "carry", "way": g.call([Vector2(1.5, -49), Vector2(2, -36), Vector2(2.5, -22), Vector2(6, -16), Vector2(9, -13)]), "at": 4.0, "coat": 0})
	elves.append({"do": "carry", "way": g.call([Vector2(3, -49.5), Vector2(13, -47.5), Vector2(23, -52), Vector2(28, -60), Vector2(32, -67)]), "at": 20.0, "coat": 1})
	elves.append({"do": "carry", "way": g.call([Vector2(-1.5, -49), Vector2(-3, -34), Vector2(-7, -20), Vector2(-16.5, -8), Vector2(-17.5, 3), Vector2(-13, 8)]), "at": 50.0, "coat": 3})
	elves.append({"do": "carry", "way": g.call([Vector2(17.5, 25), Vector2(14, 16), Vector2(18, 4), Vector2(15.5, -5), Vector2(12.5, -6)]), "at": 12.0, "coat": 2})
	for k in 4:
		elves.append({"do": "skate", "a": k * 1.7, "r": Vector2(6.5 + k * 2.4, 5.0 + k * 2.6), "spin": [1.0, -0.8, 0.7, -0.6][k], "coat": (k + 2) % 6})
	var s: Vector2 = Wonder.HALF_MAN
	elves.append({"do": "build", "spot": s + Vector2(1.75, 0.5), "look": s, "coat": 4})
	elves.append({"do": "build", "spot": s + Vector2(-1.2, 1.6), "look": s, "coat": 0})
	elves.append({"do": "stand", "spot": Wonder.FIRE + Vector2(2.6, -1.4), "look": Wonder.FIRE, "pose": 1, "coat": 5})
	elves.append({"do": "stand", "spot": Vector2(-10.5, 16.5), "look": Vector2(-20, 30), "pose": 0, "coat": 1})
	elves.append({"do": "stand", "spot": Vector2(Wonder.WORKSHOP.x + 16.2, Wonder.WORKSHOP.z + 6.4), "look": Vector2(Wonder.WORKSHOP.x + 14.5, Wonder.WORKSHOP.z + 4.6), "pose": 1, "coat": 3})
	for e in elves:
		e.wave = 0.0
		e.turn = 0.0
	elf_mm = _group(_elf(), elves.size(), moving)
	var v: RefCounted = Wonder.Village.new()
	v.gift(Transform3D.IDENTITY, Vector3(0.82, 0.66, 0.7), Color(0.86, 0.2, 0.2), Color(0.97, 0.86, 0.6))
	gift_mm = _group(v.t.mesh(), 4, still)


func _pose_elves(dt: float, bird: Vector3) -> void:
	for i in elves.size():
		var e: Dictionary = elves[i]
		var at := Transform3D.IDENTITY
		var ph := 0.0
		var go := 0.0
		var pose := 0
		var holds := false
		match e.do:
			"carry":
				var full: float = e.way.get_baked_length()
				e.at = fmod(float(e.at) + dt * 2.0 * (1.0 - e.wave), full * 2.0 + 8.0)
				var q: float = e.at
				# there with the present, a moment's rest, back for the next one
				var there := q < full + 4.0
				var d := minf(q, full) if there else maxf(full * 2.0 + 4.0 - q, 0.0)
				at = _walker(d, e.way)
				var walking := (q < full) or (q > full + 4.0 and q < full * 2.0 + 4.0)
				if not there:
					at.basis = at.basis * Basis(Vector3.UP, PI)
				holds = q < full + 2.0
				pose = 1 if holds else 0
				go = (1.0 if walking else 0.0) * (1.0 - e.wave)
				ph = d * 2.3
			"skate":
				e.a = float(e.a) + dt * float(e.spin) * 0.42
				var a: float = e.a
				var r: Vector2 = e.r
				var c: Vector3 = Wonder.POND
				var here := Vector3(c.x + cos(a) * r.x + 2.0 * sin(a * 0.31 + i), 0.02, c.z + sin(a) * r.y)
				var d := Vector3(-sin(a) * r.x + 0.62 * cos(a * 0.31 + i), 0, cos(a) * r.y) * signf(e.spin)
				at = Transform3D(Basis.looking_at(-d.normalized(), Vector3.UP) * Basis(Vector3(0, 0, 1), 0.2 * signf(e.spin) + 0.07 * sin(_clock * 1.7 + i)), here)
				pose = 3
				ph = _clock * 1.7 + i
			_:
				var p: Vector2 = e.spot
				var to: Vector2 = e.look - p
				at = Transform3D(Basis(Vector3.UP, atan2(to.x, to.y)), Vector3(p.x, land.height(p.x, p.y), p.y))
				pose = 2 if e.do == "build" else int(e.pose)
				ph = i * 1.3
		var near := bird.distance_to(at.origin) < 15.0
		e.wave = move_toward(e.wave, 1.0 if near else 0.0, dt * 2.0)
		if e.wave > 0.0 and e.do != "skate":
			# turn to look at the bird
			var to := bird - at.origin
			var want := angle_difference(atan2(at.basis.z.x, at.basis.z.z), atan2(to.x, to.z))
			e.turn = lerp_angle(e.turn, want, minf(dt * 4.0, 1.0)) if near else e.turn
			at.basis = at.basis * Basis(Vector3.UP, float(e.turn) * smoothstep(0.0, 1.0, e.wave))
		elif e.wave <= 0.0:
			e.turn = 0.0
		e.pos = at.origin
		elf_mm.set_instance_transform(i, at.scaled_local(Vector3.ONE * ELF_SIZE))
		elf_mm.set_instance_custom_data(i, Color(fmod(ph, TAU), go, e.wave, pose * 10 + int(e.coat)))
		if i < 4:
			var box := at * Transform3D(Basis.IDENTITY, Vector3(0, 1.12, 0.86))
			gift_mm.set_instance_transform(i, box if holds else Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), at.origin - Vector3.UP * 3.0))


# ---------------------------------------------------------------- the figures

func _limb(k: Toy, x: float, y: float, z: float, which: int) -> void:
	k.pivot = Vector4(x, y, z, which)


# A face with bright eyes, round cheeks and a smile, on a head of the given size.
func _face(k: Toy, c: Vector3, r: float) -> void:
	k.paint(SKIN, Toy.CLOTH)
	k.ball(c, Vector3(r, r * 0.97, r * 0.96), 24, 16)
	k.ball(c + Vector3(0, -0.06, 1.0) * r, Vector3(0.17, 0.15, 0.16) * r, 12, 8)
	k.paint(Color(0.96, 0.5, 0.46), Toy.CLOTH)
	for s: float in [-1.0, 1.0]:
		k.ball(c + Vector3(s * 0.52, -0.2, 0.76) * r, Vector3(0.2, 0.15, 0.1) * r, 12, 7)
	k.paint(Color(0.09, 0.07, 0.08), Toy.GLOSS)
	for s: float in [-1.0, 1.0]:
		k.ball(c + Vector3(s * 0.33, 0.1, 0.89) * r, Vector3(0.12, 0.165, 0.09) * r, 14, 10)
	k.paint(Color(1, 1, 1), Toy.BULB, -0.1)
	for s: float in [-1.0, 1.0]:
		k.ball(c + Vector3(s * 0.33 + 0.045, 0.165, 0.968) * r, Vector3.ONE * 0.032 * r, 6, 4)


# A soft pointed hat with a fur band that flops over to one side.
func _hat(k: Toy, c: Vector3, r: float, tint: Color, ex: float, flop: float) -> void:
	k.paint(tint, Toy.CLOTH, ex)
	k.tube([c + Vector3(0, 0.56, -0.06) * r, c + Vector3(0, 0.72, -0.06) * r, c + Vector3(0.08 * flop, 1.18, -0.14) * r, c + Vector3(0.34 * flop, 1.6, -0.28) * r, c + Vector3(0.78 * flop, 1.72, -0.42) * r, c + Vector3(1.08 * flop, 1.46, -0.5) * r],
		[r * 0.98, r * 0.84, r * 0.58, r * 0.36, r * 0.2, r * 0.1], 18, true)
	k.paint(FUR, Toy.SNOW)
	var ring := []
	var rr := []
	for i in 21:
		var a := TAU * i / 20.0
		ring.append(c + Vector3(cos(a) * 0.95, 0.4 + 0.15 * sin(a), sin(a) * 0.9) * r)
		rr.append(r * (0.19 + 0.012 * sin(a * 7.0)))
	k.tube(ring, rr, 9, false)
	k.ball(c + Vector3(1.12 * flop, 1.38, -0.52) * r, Vector3.ONE * r * 0.24, 14, 9)


# An elf, small and round: a big head, a flared coat, striped stockings and curled boots.
func _elf() -> ArrayMesh:
	var k := Toy.new()
	k.jointed = true
	for s: float in [-1.0, 1.0]:
		_limb(k, s * 0.2, 0.78, 0, 3 if s < 0.0 else 4)
		k.paint(Color.WHITE, Toy.CANDY)
		k.tube([Vector3(s * 0.2, 0.8, 0), Vector3(s * 0.21, 0.26, 0)], [0.125, 0.11], 10, true)
		k.paint(Color(0.2, 0.36, 0.28), Toy.CLOTH, 2.0)
		k.tube([Vector3(s * 0.21, 0.3, 0), Vector3(s * 0.21, 0.13, 0.03), Vector3(s * 0.22, 0.12, 0.26), Vector3(s * 0.22, 0.2, 0.44), Vector3(s * 0.22, 0.34, 0.47)], [0.15, 0.15, 0.13, 0.075, 0.035], 11, true)
		k.paint(GOLD, Toy.GLOSS)
		k.ball(Vector3(s * 0.22, 0.39, 0.46), Vector3.ONE * 0.062, 10, 7)
	k.pivot = Vector4.ZERO
	k.paint(Color.WHITE, Toy.CLOTH, 1.0)
	k.lathe([Vector2(0.3, 0.64), Vector2(0.56, 0.64), Vector2(0.55, 0.76), Vector2(0.46, 1.0), Vector2(0.41, 1.2), Vector2(0.36, 1.4), Vector2(0.24, 1.55), Vector2(0.1, 1.6)], 24)
	k.paint(FUR, Toy.SNOW)
	k.lathe([Vector2(0.48, 0.56), Vector2(0.6, 0.58), Vector2(0.63, 0.65), Vector2(0.58, 0.72), Vector2(0.5, 0.72)], 24)
	k.paint(BLACK, Toy.GLOSS)
	k.lathe([Vector2(0.45, 1.0), Vector2(0.485, 1.01), Vector2(0.47, 1.11), Vector2(0.42, 1.12)], 24)
	k.paint(GOLD, Toy.GLOSS)
	k.box(Vector3(0, 1.06, 0.475), Vector3(0.17, 0.14, 0.05), 0.02)
	for y in [1.24, 1.38]:
		k.ball(Vector3(0, y, 0.41 - (y - 1.24) * 0.3), Vector3(0.05, 0.05, 0.035), 9, 6)
	# a pointed collar, each tip with a tiny bell
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector3(sin(a), 0, cos(a))
		k.paint(Color.WHITE, Toy.CLOTH, 2.0)
		k.tube([d * 0.16 + Vector3.UP * 1.56, d * 0.36 + Vector3.UP * 1.47, d * 0.5 + Vector3.UP * 1.33], [0.12, 0.1, 0.025], 8, true, 0.4, Vector3(cos(a), 0, -sin(a)))
		k.paint(GOLD, Toy.GLOSS)
		k.ball(d * 0.51 + Vector3.UP * 1.3, Vector3.ONE * 0.036, 8, 5)
	for s: float in [-1.0, 1.0]:
		_limb(k, s * 0.33, 1.4, 0, 1 if s < 0.0 else 2)
		k.paint(Color.WHITE, Toy.CLOTH, 1.0)
		k.tube([Vector3(s * 0.3, 1.41, 0), Vector3(s * 0.47, 1.2, 0.03), Vector3(s * 0.54, 0.96, 0.08)], [0.135, 0.13, 0.125], 11, true)
		k.paint(FUR, Toy.SNOW)
		k.ball(Vector3(s * 0.55, 0.92, 0.09), Vector3(0.155, 0.075, 0.15), 12, 7)
		k.paint(Color.WHITE, Toy.CLOTH, 2.0)
		k.ball(Vector3(s * 0.56, 0.79, 0.11), Vector3(0.105, 0.13, 0.115), 12, 8)
		k.ball(Vector3(s * 0.5, 0.83, 0.19), Vector3(0.05, 0.08, 0.055), 8, 6)
	_limb(k, 0, 1.56, 0, 5)
	var c := Vector3(0, 2.02, 0.03)
	var r := 0.52
	_face(k, c, r)
	k.paint(Color(0.72, 0.24, 0.22), Toy.CLOTH)
	var smile := []
	for i in 9:
		var a := lerpf(-0.42, 0.42, i / 8.0)
		smile.append(c + Vector3(sin(a) * 0.8, -0.24 - 0.2 * cos(a * 2.6), sqrt(1.0 - 0.64 * sin(a) * sin(a) - 0.17) + 0.02) * r)
	k.tube(smile, [0.01, 0.017, 0.021, 0.023, 0.024, 0.023, 0.021, 0.017, 0.01], 6, true)
	k.paint(SKIN, Toy.CLOTH)
	for s: float in [-1.0, 1.0]:
		k.tube([c + Vector3(s * 0.86, 0.0, 0.0) * r, c + Vector3(s * 1.16, 0.14, -0.06) * r, c + Vector3(s * 1.52, 0.42, -0.14) * r], [0.2 * r, 0.17 * r, 0.03 * r], 9, true, 0.55, Vector3.UP)
	k.paint(Color(0.68, 0.4, 0.2), Toy.CLOTH)
	for i in 7:
		var a := lerpf(-1.0, 1.0, i / 6.0)
		k.ball(c + Vector3(sin(a) * 0.86, 0.36 - absf(a) * 0.12, cos(a) * 0.82) * r, Vector3(0.2, 0.17, 0.16) * r, 10, 7)
	for s: float in [-1.0, 1.0]:
		k.tube([c + Vector3(s * 0.2, 0.36, 0.94) * r, c + Vector3(s * 0.34, 0.4, 0.9) * r, c + Vector3(s * 0.46, 0.34, 0.85) * r], [0.02, 0.026, 0.014], 6, true)
	_hat(k, c, r * 1.02, Color.WHITE, 1.0, 1.0)
	return k.mesh()


func _santa() -> ArrayMesh:
	var k := Toy.new()
	k.jointed = true
	# legs and boots
	for s: float in [-1.0, 1.0]:
		_limb(k, s * 0.27, 0.92, 0, 3 if s < 0.0 else 4)
		k.paint(RED, Toy.CLOTH)
		k.tube([Vector3(s * 0.27, 0.95, 0), Vector3(s * 0.28, 0.45, 0.02)], [0.27, 0.24], 12, true)
		k.paint(BLACK, Toy.GLOSS)
		k.tube([Vector3(s * 0.28, 0.5, 0.02), Vector3(s * 0.28, 0.16, 0.02), Vector3(s * 0.29, 0.13, 0.3)], [0.22, 0.2, 0.17], 12, true)
		k.paint(FUR, Toy.SNOW)
		k.lathe_at(Vector3(s * 0.28, 0.5, 0.02), [Vector2(0.2, -0.08), Vector2(0.29, -0.05), Vector2(0.3, 0.05), Vector2(0.2, 0.09)], 14)
	k.pivot = Vector4.ZERO
	# the coat, round in the middle
	k.paint(RED, Toy.CLOTH)
	k.xf = Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.03))
	k.lathe([Vector2(0.5, 0.66), Vector2(0.72, 0.7), Vector2(0.76, 0.95), Vector2(0.77, 1.2), Vector2(0.71, 1.5), Vector2(0.58, 1.78), Vector2(0.4, 1.95), Vector2(0.15, 2.02)], 26)
	k.paint(FUR, Toy.SNOW)
	k.lathe([Vector2(0.62, 0.6), Vector2(0.78, 0.63), Vector2(0.82, 0.72), Vector2(0.77, 0.81), Vector2(0.68, 0.82)], 26)
	k.tube([Vector3(0, 0.78, 0.77), Vector3(0, 1.0, 0.79), Vector3(0, 1.25, 0.78), Vector3(0, 1.52, 0.7), Vector3(0, 1.76, 0.58)], [0.11, 0.11, 0.11, 0.1, 0.09], 9, true)
	k.paint(BLACK, Toy.GLOSS)
	k.lathe([Vector2(0.75, 1.03), Vector2(0.805, 1.05), Vector2(0.805, 1.2), Vector2(0.75, 1.22)], 26)
	k.paint(GOLD, Toy.GLOSS)
	for q in [Vector3(0, 1.225, 0.86), Vector3(0, 1.025, 0.86)]:
		k.box(q, Vector3(0.32, 0.05, 0.06), 0.02)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 0.145, 1.125, 0.86), Vector3(0.05, 0.24, 0.06), 0.02)
	k.xf = Transform3D.IDENTITY
	# arms, cuffs and mittens
	for s: float in [-1.0, 1.0]:
		_limb(k, s * 0.5, 1.72, 0, 1 if s < 0.0 else 2)
		k.paint(RED, Toy.CLOTH)
		k.tube([Vector3(s * 0.46, 1.72, 0), Vector3(s * 0.7, 1.45, 0.04), Vector3(s * 0.8, 1.12, 0.12)], [0.22, 0.215, 0.19], 13, true)
		k.paint(FUR, Toy.SNOW)
		k.ball(Vector3(s * 0.815, 1.05, 0.14), Vector3(0.24, 0.12, 0.23), 14, 8)
		k.paint(Color(0.16, 0.36, 0.27), Toy.CLOTH)
		k.ball(Vector3(s * 0.83, 0.88, 0.17), Vector3(0.15, 0.19, 0.17), 13, 9)
		k.ball(Vector3(s * 0.74, 0.93, 0.27), Vector3(0.07, 0.11, 0.08), 9, 6)
	# head: rosy, with a big curly beard
	_limb(k, 0, 1.92, 0, 5)
	var c := Vector3(0, 2.3, 0.04)
	var r := 0.46
	_face(k, c, r)
	k.paint(FUR, Toy.SNOW)
	for i in 13:
		var a := lerpf(-1.35, 1.35, i / 12.0)
		k.ball(c + Vector3(sin(a) * 0.86, -0.42 - cos(a) * 0.1, cos(a) * 0.62) * r, Vector3(0.27, 0.36, 0.25) * r, 11, 8)
	for i in 9:
		var a := lerpf(-0.95, 0.95, i / 8.0)
		k.ball(c + Vector3(sin(a) * 0.66, -0.78 - cos(a) * 0.14, 0.2 + cos(a) * 0.52) * r, Vector3(0.28, 0.4, 0.24) * r, 11, 8)
	for i in 5:
		var a := lerpf(-0.5, 0.5, i / 4.0)
		k.ball(c + Vector3(sin(a) * 0.62, -1.18 - cos(a) * 0.12, 0.62) * r, Vector3(0.24, 0.36, 0.22) * r, 11, 8)
	for s: float in [-1.0, 1.0]:
		k.tube([c + Vector3(s * 0.06, -0.26, 1.0) * r, c + Vector3(s * 0.34, -0.35, 0.99) * r, c + Vector3(s * 0.62, -0.26, 0.82) * r], [0.13 * r, 0.15 * r, 0.05 * r], 9, true)
		k.tube([c + Vector3(s * 0.18, 0.37, 0.93) * r, c + Vector3(s * 0.36, 0.43, 0.88) * r, c + Vector3(s * 0.52, 0.36, 0.8) * r], [0.06 * r, 0.085 * r, 0.04 * r], 8, true)
		k.ball(c + Vector3(s * 0.88, 0.1, 0.1) * r, Vector3(0.2, 0.4, 0.4) * r, 11, 8)
	# small round spectacles
	k.paint(GOLD, Toy.GLOSS)
	for s: float in [-1.0, 1.0]:
		var ring := []
		var rr := []
		for i in 17:
			var a := TAU * i / 16.0
			ring.append(c + Vector3(s * 0.33 + cos(a) * 0.23, 0.08 + sin(a) * 0.21, 1.02 - 0.1 * absf(s * 0.33 + cos(a) * 0.23)) * r)
			rr.append(0.022 * r)
		k.tube(ring, rr, 5, false)
	_hat(k, c, r * 1.02, RED, 0.0, 1.0)
	return k.mesh()


func _deer() -> ArrayMesh:
	var k := Toy.new()
	k.jointed = true
	var coat := Color(0.62, 0.42, 0.29)
	var pale := Color(0.93, 0.85, 0.74)
	k.paint(coat, Toy.CLOTH)
	k.tube([Vector3(0, 1.22, -0.72), Vector3(0, 1.24, -0.4), Vector3(0, 1.2, 0.05), Vector3(0, 1.24, 0.5), Vector3(0, 1.36, 0.78)], [0.3, 0.38, 0.37, 0.39, 0.28], 16, true, 0.86, Vector3.UP)
	k.paint(pale, Toy.CLOTH)
	k.ball(Vector3(0, 1.4, 0.92), Vector3(0.25, 0.34, 0.2), 14, 9)
	k.ball(Vector3(0, 1.36, -1.08), Vector3(0.11, 0.18, 0.12), 10, 7)
	k.ball(Vector3(0, 1.03, 0.0), Vector3(0.26, 0.2, 0.6), 14, 8)
	# a red harness with golden bells
	k.paint(RED, Toy.CLOTH)
	var ring := []
	var rr := []
	for i in 19:
		var a := TAU * i / 18.0
		ring.append(Vector3(cos(a) * 0.36, 1.25 + sin(a) * 0.42, 0.46))
		rr.append(0.05)
	k.tube(ring, rr, 7, false)
	k.paint(GOLD, Toy.GLOSS)
	for i in 5:
		var a := lerpf(0.5, PI - 0.5, i / 4.0)
		k.ball(Vector3(cos(a) * 0.4, 1.25 + sin(a) * 0.46, 0.48), Vector3.ONE * 0.065, 9, 6)
	for q in [[-0.2, 0.62, 11], [0.2, 0.62, 12], [-0.2, -0.62, 13], [0.2, -0.62, 14]]:
		_limb(k, q[0], 1.1, q[1], q[2])
		var back := 0.06 if q[1] < 0.0 else -0.02
		k.paint(coat, Toy.CLOTH)
		k.tube([Vector3(q[0], 1.15, q[1]), Vector3(q[0], 0.62, q[1] - back), Vector3(q[0], 0.18, q[1])], [0.17, 0.09, 0.07], 9, true)
		k.paint(Color(0.22, 0.16, 0.15), Toy.GLOSS)
		k.tube([Vector3(q[0], 0.15, q[1]), Vector3(q[0], 0.06, q[1] + 0.03)], [0.085, 0.095], 9, true)
	_limb(k, 0, 1.45, 0.75, 15)
	k.paint(coat, Toy.CLOTH)
	k.tube([Vector3(0, 1.38, 0.72), Vector3(0, 1.72, 0.98), Vector3(0, 2.0, 1.12)], [0.25, 0.19, 0.17], 13, true)
	k.tube([Vector3(0, 2.06, 1.05), Vector3(0, 2.04, 1.3), Vector3(0, 1.93, 1.58)], [0.21, 0.2, 0.13], 14, true)
	k.paint(pale, Toy.CLOTH)
	k.ball(Vector3(0, 1.9, 1.6), Vector3(0.14, 0.12, 0.15), 12, 8)
	k.paint(Color(0.16, 0.12, 0.12), Toy.GLOSS)
	k.ball(Vector3(0, 1.96, 1.73), Vector3(0.075, 0.06, 0.05), 11, 7)
	for s: float in [-1.0, 1.0]:
		k.paint(Color(0.07, 0.05, 0.05), Toy.GLOSS)
		k.ball(Vector3(s * 0.165, 2.1, 1.32), Vector3(0.045, 0.062, 0.055), 10, 7)
		k.paint(coat, Toy.CLOTH)
		k.tube([Vector3(s * 0.15, 2.2, 1.06), Vector3(s * 0.32, 2.27, 1.02), Vector3(s * 0.46, 2.24, 0.98)], [0.06, 0.09, 0.02], 8, true, 0.45, Vector3.UP)
		k.paint(Color(0.86, 0.74, 0.58), Toy.WOOD)
		k.tube([Vector3(s * 0.08, 2.22, 1.08), Vector3(s * 0.22, 2.5, 0.98), Vector3(s * 0.44, 2.78, 0.95), Vector3(s * 0.46, 3.1, 1.06)], [0.05, 0.045, 0.038, 0.02], 7, true)
		k.tube([Vector3(s * 0.2, 2.46, 1.0), Vector3(s * 0.22, 2.62, 1.2), Vector3(s * 0.2, 2.8, 1.26)], [0.036, 0.03, 0.016], 6, true)
		k.tube([Vector3(s * 0.38, 2.7, 0.96), Vector3(s * 0.6, 2.86, 0.92), Vector3(s * 0.68, 3.04, 0.96)], [0.034, 0.028, 0.015], 6, true)
	return k.mesh()


# The sleigh faces +z: a curled red shell with gold edges on gold runners, a seat, and a sack of presents.
func _sleigh() -> ArrayMesh:
	var v: RefCounted = Wonder.Village.new()
	var k: Toy = v.t
	var hull := func(u: float, q: float, inset: float) -> Vector3:
		var z := lerpf(-2.5, 2.7, q)
		var w := 1.4 * (1.0 - 0.5 * smoothstep(0.62, 1.0, q)) - inset
		var low := 0.82 + 1.0 * pow(smoothstep(0.6, 1.0, q), 1.6) + inset
		var rim := 2.75 - 1.15 * smoothstep(0.0, 0.42, q) + 0.95 * smoothstep(0.62, 1.0, q)
		var a := lerpf(-PI * 0.5, PI * 0.5, u)
		return Vector3(signf(a) * pow(absf(sin(a)), 0.55) * w, rim - (rim - low) * pow(maxf(cos(a), 0.0), 0.55), z + 0.5 * smoothstep(0.7, 1.0, q) * (rim - low) * (1.0 - cos(a)) * 0.4)
	k.paint(RED, Toy.GLOSS)
	k.sheet(26, 26, func(u, q): return hull.call(u, q, 0.0), true)
	k.paint(Color(0.45, 0.08, 0.1), Toy.CLOTH)
	k.sheet(26, 26, func(u, q): return hull.call(u, q, 0.1), false)
	for end: float in [0.0, 1.0]:
		k.paint(RED, Toy.GLOSS)
		for inside in 2:
			var first := k.v.size()
			var z: float = (hull.call(0.5, end, 0.0) as Vector3).z
			for j in 2:
				for i in 27:
					var p: Vector3 = hull.call(i / 26.0, end, 0.05)
					var top: Vector3 = hull.call(0.0, end, 0.05)
					k.point(p if j == 0 else Vector3(p.x, top.y, lerpf(p.z, top.z, 0.9)), Vector3(0, 0, (1.0 if end > 0.5 else -1.0) * (1.0 if inside == 0 else -1.0)))
			k._weave(first, 2, 27)
	k.paint(GOLD, Toy.GLOSS)
	for u: float in [0.0, 1.0]:
		var rim := []
		var rr := []
		for i in 23:
			rim.append(hull.call(u, i / 22.0, 0.05))
			rr.append(0.09)
		k.tube(rim, rr, 9, true)
	for q: float in [0.0, 1.0]:
		var a: Vector3 = hull.call(0.0, q, 0.05)
		var b: Vector3 = hull.call(1.0, q, 0.05)
		k.tube([a, (a + b) * 0.5 + Vector3(0, 0.1, 0), b], [0.09, 0.1, 0.09], 9, true)
	# runners that curl at the front
	for s: float in [-1.0, 1.0]:
		var run := [Vector3(s * 1.05, 0.1, -2.9), Vector3(s * 1.05, 0.1, -1.0), Vector3(s * 1.05, 0.1, 1.2), Vector3(s * 1.05, 0.16, 2.3), Vector3(s * 1.05, 0.5, 3.1), Vector3(s * 1.05, 1.05, 3.45), Vector3(s * 1.05, 1.55, 3.25), Vector3(s * 1.05, 1.62, 2.9)]
		k.tube(run, [0.1, 0.1, 0.1, 0.1, 0.1, 0.09, 0.08, 0.06], 9, true)
		for z in [-1.7, 0.0, 1.5]:
			k.tube([Vector3(s * 1.05, 0.12, z), Vector3(s * 0.95, 0.98, z + 0.12)], [0.065, 0.065], 7, true)
		# a painted swirl on each side
		var curl := []
		var cr := []
		for i in 25:
			var a := i / 24.0 * TAU * 1.4
			var r := 0.5 - 0.3 * i / 24.0
			curl.append(Vector3(s * 1.43, 1.42 + sin(a) * r * 0.55, -0.9 + cos(a) * r * 1.3))
			cr.append(0.045)
		k.tube(curl, cr, 6, true)
	k.paint(Color(0.2, 0.42, 0.33), Toy.CLOTH)
	k.box(Vector3(0, 1.42, 0.05), Vector3(2.4, 0.4, 1.3), 0.18, true)
	k.box(Vector3(0, 2.15, -0.62), Vector3(2.4, 1.5, 0.34), 0.16, true)
	# the sack
	k.paint(Color(0.66, 0.47, 0.3), Toy.CLOTH)
	k.xf = Transform3D(Basis.IDENTITY, Vector3(0, 0, -1.6))
	k.lathe([Vector2(0.3, 0.95), Vector2(0.8, 1.05), Vector2(0.98, 1.6), Vector2(0.92, 2.2), Vector2(0.66, 2.7), Vector2(0.58, 2.86), Vector2(0.72, 3.05), Vector2(0.6, 3.1), Vector2(0.3, 3.0)], 24, func(a: float, _q: float) -> float: return 1.0 + 0.05 * sin(a * 5.0) + 0.03 * sin(a * 9.0))
	k.paint(GOLD, Toy.CLOTH)
	k.lathe([Vector2(0.56, 2.78), Vector2(0.66, 2.82), Vector2(0.66, 2.9), Vector2(0.56, 2.94)], 20)
	v.gift(Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, 0.1), Vector3(0.05, 2.72, -1.5)), Vector3(0.72, 0.62, 0.72), Color(0.24, 0.42, 0.64), GOLD)
	v.gift(Transform3D(Basis(Vector3.UP, 1.2) * Basis(Vector3.RIGHT, 0.3), Vector3(-0.78, 1.95, -2.0)), Vector3(0.6, 0.7, 0.6), Color(0.93, 0.88, 0.78), RED)
	v.gift(Transform3D(Basis(Vector3.UP, -0.5) * Basis(Vector3.BACK, 0.25), Vector3(0.85, 1.9, -1.95)), Vector3(0.62, 0.6, 0.62), Color(0.18, 0.42, 0.33), Color(0.95, 0.9, 0.85))
	k.xf = Transform3D(Basis.IDENTITY, Vector3(0, 3.05, 3.0))
	v.lantern_head(0.6)
	return k.mesh()
