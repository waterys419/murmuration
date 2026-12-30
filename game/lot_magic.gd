extends Node3D
## The small secrets of Backlot 9, and the things that burn in a way of their own: paper lanterns that
## fly away, popcorn, a piano that plays while it burns, the paper moon, the model of the whole lot,
## fireworks, and palm leaves on the wind.

const Set := preload("res://lot_set.gd")
const Fire := preload("res://lot_fire.gd")
const Kit := preload("res://lot_kit.gd")
const NAMES := {
	"lanterns": "the paper lanterns fly home",
	"popcorn": "popcorn for everybody",
	"piano": "the piano plays its last song",
	"moon": "even the moon was made of paper",
	"saucer": "it really could fly",
	"model": "the little lot. Touch it, and the big one burns",
}
const TINY := 1.0 / 62.0

var hub: Node
var fire: RefCounted
var made: RefCounted
var found := {}  # in this night
var lantern_mat := ShaderMaterial.new()
var corn_mat := ShaderMaterial.new()
var leaf_mat := ShaderMaterial.new()
var tiny_mat := ShaderMaterial.new()
var little := Node3D.new()
var eyes := MeshInstance3D.new()
var eye_mat := StandardMaterial3D.new()
var popped := 0
var notes := 0
var rockets := 0
var _note_t := 0.0
var _tune := 0
var _check := 0.0
var _lit := {}
var _pop := 0.0


func build(from: Node) -> void:
	hub = from
	fire = from.fire
	made = from.made
	lantern_mat.shader = preload("res://shaders/lot_lantern.gdshader")
	corn_mat.shader = preload("res://shaders/lot_corn.gdshader")
	leaf_mat.shader = preload("res://shaders/lot_leaf.gdshader")
	tiny_mat.shader = hub.look.set_mat.shader
	tiny_mat.set_shader_parameter("tiny", 1.0)
	for m in [lantern_mat, corn_mat, leaf_mat, tiny_mat]:
		hub.look.mats.append(m)
		m.set_shader_parameter("cells", fire.tex)
		m.set_shader_parameter("movers", fire.move_tex)
		m.set_shader_parameter("glow_map", hub.look.glow_view.get_texture())
	# lanterns
	var k := Kit.new()
	k.fire = fire
	k.lathe([Vector2(0.16, -0.42), Vector2(0.34, -0.26), Vector2(0.42, 0.0), Vector2(0.34, 0.26), Vector2(0.16, 0.42)], 10)
	var rows := PackedFloat32Array()
	for q: Array in made.lanterns:
		var c := 0
		var best := INF
		for i in made.lantern_cells:
			if fire.kind[i] == Fire.PAPER:
				# the string it hangs on
				var d: float = Fire._gap(fire.lo[i], fire.hi[i], q[0], q[0]) + (fire.mid[i] as Vector3).distance_to(q[0]) * 0.05
				if d < best:
					best = d
					c = i
		rows.append_array(hub.look._row(q[0], c, q[1], 0.0, 0.0))
	hub.look._show(hub.look._many(made.lanterns.size(), k.mesh(), rows), lantern_mat).name = "Lanterns"
	# popcorn
	var ball := SphereMesh.new()
	ball.radius = 0.09
	ball.height = 0.15
	ball.radial_segments = 6
	ball.rings = 3
	rows = PackedFloat32Array()
	for i in 260:
		rows.append_array(hub.look._row(made.popcorn_at + Vector3(0, 2.0, 0), made.popcorn[0], fmod(i * 0.618034, 1.0), fmod(i * 0.754877, 1.0), made.popcorn_at.y))
	hub.look._show(hub.look._many(260, ball, rows), corn_mat).name = "Popcorn"
	# leaves
	rows = PackedFloat32Array()
	var n := 0
	for i in range(1, fire.count):
		if fire.kind[i] == Fire.PALM and fire.hi[i].x - fire.lo[i].x > 3.0:
			for q in 7:
				rows.append_array(hub.look._row(fire.mid[i], i, fmod(n * 0.618034, 1.0), fmod(n * 0.754877, 1.0), 0.0))
				n += 1
	hub.look._show(hub.look._many(n, QuadMesh.new(), rows), leaf_mat).name = "Leaves"
	leaf_mat.render_priority = 3
	# the little lot on its table: the same pieces, the same fire
	add_child(little)
	for c: Array in made.chunks:
		var box: AABB = c[1]
		if String(c[2]) in ["fence", "painted sea", "painted hills west", "painted hills east", "model tent"] or box.get_longest_axis_size() < 6.0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = c[0]
		mi.material_override = tiny_mat
		mi.custom_aabb = box
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 34.0
		little.add_child(mi)
	little.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * TINY), made.model_at)
	# the gorilla's eyes
	var t := Transform3D(Basis(Vector3.UP, 0.62), Set.GORILLA)
	k.clear()
	k.xf = Transform3D.IDENTITY
	for s in [-0.42, 0.42]:
		k.box(Vector3(s, 10.72, 1.2), Vector3(0.34, 0.3, 0.12), 0b111111)
	eyes.mesh = k.mesh()
	eyes.transform = t
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(1.0, 0.82, 0.30) * 3.0
	eyes.material_override = eye_mat
	add_child(eyes)
	fresh()


func fresh() -> void:
	found.clear()
	popped = 0
	notes = 0
	rockets = 0
	_note_t = 0.0
	_tune = 0
	_lit.clear()
	_pop = 0.0


func _burns(cells: PackedInt32Array) -> bool:
	for c in cells:
		if fire.state[c] == Fire.BURNING:
			return true
	return false


# How much of these cells is gone, 0 to 1.
func gone(cells: PackedInt32Array) -> float:
	var sum := 0.0
	for c in cells:
		if fire.now > fire.on[c]:
			sum += clampf((minf(fire.now, fire.off[c]) - fire.on[c]) / fire.life[c], 0.0, 1.0) * (1.0 - fire.mended(c) * float(fire.state[c] == Fire.MENDING))
	return sum / maxi(cells.size(), 1)


func step(dt: float) -> void:
	_check -= dt
	if _check <= 0.0:
		_check = 0.25
		if _burns(made.lantern_cells):
			hub.secret("lanterns")
		if gone(made.moon_cells) > 0.55:
			hub.secret("moon")
	_leaves_and_rockets()
	if _burns(made.popcorn):
		hub.secret("popcorn")
		_pop -= dt
		if _pop <= 0.0:
			_pop = fire.rng.randf_range(0.03, 0.22)
			popped += 1
			hub.sound_at("pop", made.popcorn_at + Vector3.UP * 2.0, 0.5, fire.rng.randf_range(0.8, 1.35))
	if _burns(made.piano):
		hub.secret("piano")
		_play(dt)
	# the little lot: bend down to it, and what you touch there burns in the big one
	var p: Vector3 = hub.pos - made.model_at
	if hub.playing and absf(p.x) < 3.7 and absf(p.z) < 3.7 and p.y > -0.4 and p.y < 2.6:
		hub.secret("model")
		var at := Vector3(p.x, 0, p.z) / TINY
		at.y = Set.height(at.x, at.z) + 2.0
		for c in fire.around(at, 6.0):
			fire.warm(c, dt * 1.2, at)


# A little tune of its own, faster and faster, and more and more out of tune.
const TUNE := [0, 4, 7, 12, 11, 7, 9, 4, 5, 9, 12, 16, 14, 11, 12, 7, 0, 7, 4, 12, 16, 12, 9, 7, 5, 4, 2, 7, 11, 14, 12, 12]

func _play(dt: float) -> void:
	_note_t -= dt
	if _note_t > 0.0:
		return
	var worn := gone(made.piano)
	_note_t = lerpf(0.27, 0.10, worn) * (1.5 if _tune % 8 == 7 else 1.0)
	var bent: float = (fire.rng.randf() - 0.5) * worn * 1.6
	hub.sound_at("piano", made.piano_at + Vector3.UP, 0.75, pow(2.0, (TUNE[_tune % TUNE.size()] + bent - 5.0) / 12.0))
	if _tune % 2 == 0:
		hub.sound_at("piano", made.piano_at + Vector3.UP, 0.5, pow(2.0, ([0, 0, 5, 7][(_tune / 8) % 4] + bent - 17.0) / 12.0))
	fire.burst(made.piano_at + Vector3(fire.rng.randf_range(-1.2, 1.2), 1.7, 0), 0.32, float(_tune % 4))
	_tune += 1
	notes += 1


func _leaves_and_rockets() -> void:
	for c in fire.caught_now:
		if _lit.has(c):
			continue
		if fire.kind[c] == Fire.PALM and fire.hi[c].x - fire.lo[c].x > 3.0:
			_lit[c] = true
			# two of its leaves come down somewhere downwind, still burning
			for q in 2:
				var wait: float = 4.5 + 2.5 * q + fire.rng.randf()
				var down: Vector3 = fire.mid[c] + fire.wind * wait * fire.rng.randf_range(0.75, 1.1)
				down.y = Set.height(down.x, down.z) + 0.5
				fire.later(wait, func() -> void:
					fire.burst(down, 0.35)
					fire.touch(down, 2.6, 0.5))
		elif fire.kind[c] == Fire.POWDER:
			_lit[c] = true
			for q in 4:
				fire.later(0.4 + q * 3.1 + fire.rng.randf() * 2.4, _rocket.bind(c))


func _rocket(c: int) -> void:
	if fire.state[c] != Fire.BURNING:
		return
	rockets += 1
	var r: RandomNumberGenerator = fire.rng
	var from: Vector3 = fire.mid[c]
	var up: Vector3 = Vector3(r.randf_range(-16, 16), r.randf_range(26, 48), r.randf_range(-16, 16)) + fire.wind * 0.8
	hub.sound_at("rocket", from, 0.7, r.randf_range(0.85, 1.2))
	for q in 5:
		fire.later(q * 0.13, fire.burst.bind(from + up * (q / 6.0) + Vector3.UP * sin(q * 0.6) * 2.0, 0.28))
	fire.later(0.85, func() -> void:
		var ink := float(1 + r.randi() % 3)
		for q in 2:
			fire.burst(from + up, 1.3 + 0.7 * q, ink if q == 0 else 0.0, 1.0)
		hub.sound_at("boom", from + up, 0.8, r.randf_range(0.85, 1.15)))


func draw() -> void:
	var a: float = made.arms[0].age(fire.now)
	eyes.visible = a > 0.4
	if eyes.visible:
		var k: float = smoothstep(0.4, 1.4, a) * (1.0 - 0.75 * smoothstep(30.0, 34.0, a)) * (1.0 - hub.phoenix.hush)
		eye_mat.albedo_color = Color(1.0, 0.80, 0.30) * (0.3 + 2.8 * k)
