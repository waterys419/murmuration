extends Node3D
## Everything by the ringed moon that plays along with you: the crystals and loose rocks that sing
## when you come close, the notes that float up from them, the glitter in the rings, the sparkles, and
## the small surprises. All of it is tuned to the same five notes, so whatever you wake, in whatever
## order, it fits together and it fits the song.

const Pilot := preload("res://pilot.gd")
const World := preload("res://moon_world.gd")
# D E G A B and up again: the five notes that "Golden Hour" by Waterys leans on most. None of them
# rubs against another. A song in another key only needs its own line here: how many half tones up.
const NOTES := [293.66, 329.63, 392.00, 440.00, 493.88, 587.33, 659.25, 783.99, 880.00, 987.77, 1174.66, 1318.51]
const KEYS := {"golden-hour.mp3": 0, "ringed-moon.mp3": 0}
# one colour to a note, the same all over the moon: D teal, E blue, G gold, A coral, B violet
const COLOURS := [Color("2fe6c4"), Color("4fb0ff"), Color("ffc247"), Color("ff7a6b"), Color("b77bff")]
const GLYPHS := 72
const SPARKS := 1400
const CURLS := 90
const GLINTS := 460
const NEAR := 15.0  # this close to its side, a thing sings
const AGAIN := 3.5  # seconds before the same one sings again

var place: Node
var m: Node3D
var singers: Array[Dictionary] = []  # each: at, room, note, lit (how it glows now), t, rest, inside, and where it is drawn
var active := {}  # the ones glowing just now
var halo_mm: MultiMesh
var halo_mat := ShaderMaterial.new()
var glyph_mm: MultiMesh
var glyph_mat := ShaderMaterial.new()
var spark_mm: MultiMesh
var curl_mm: MultiMesh
var spark_mat := ShaderMaterial.new()
var curl_mat := ShaderMaterial.new()
var glint_mm: MultiMesh
var glint_mat := ShaderMaterial.new()
var clock := 0.0
var sung := 0  # for the self test, and so are the next four
var glyphs := 0
var sparks := 0
var curls := 0
var seen := {"arch": 0, "crater": 0, "ripple": 0, "wreck": 0, "lights": 0, "touch": 0, "pass": 0, "spiral": 0}
var _g := 0
var _s := 0
var _c := 0
var _later: Array = []  # songs still to come: [when, which, how loud]
var _gap := 0.0
var _own_t := 6.0
var _arch_side := 0.0
var _arch_rest := 0.0
var _high := 0.0
var _ripple_rest := 0.0
var _ripple_i := 0
var ripples: Array[Vector4] = []
var _crater_rest := PackedFloat32Array()
var _wreck_rest := PackedFloat32Array()
var _touch_rest := 0.0
var _touched := Vector3.INF
var _touch_t := -99.0
var _pass_rest := 0.0
var _passed := Vector3.INF
var _part := 0.0
var _lights_rest := {}
var rng := RandomNumberGenerator.new()


func build(from: Node) -> void:
	place = from
	m = place.m
	rng.seed = 512
	var w: RefCounted = place.world
	for i in w.crystals.size():
		var c: Array = w.crystals[i]
		# the seven round the middle climb one after the other; the arch goes up and comes down again
		var note: int = (i * 5 + 3) % NOTES.size()
		if int(c[2]) > 0:
			note = 4 + int(c[2])
		elif i >= w.arch_first:
			note = [2, 4, 5, 7, 8, 10, 11, 10, 8, 7, 5, 4][i - w.arch_first]
		singers.append({"at": c[0], "room": float(c[1]) * 0.5, "note": note, "crystal": i, "stone": -1})
	for i in w.boulders.size():
		singers.append({"at": w.boulders[i][0], "room": float(w.boulders[i][1]), "note": (i * 7) % 9, "crystal": -1, "stone": i})
	for s in singers:
		s.merge({"lit": 0.0, "t": 99.0, "rest": 0.0, "inside": false})
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	halo_mat.shader = preload("res://shaders/moon_song.gdshader")
	glyph_mat.shader = preload("res://shaders/moon_note.gdshader")
	spark_mat.shader = preload("res://shaders/moon_spark.gdshader")
	curl_mat.shader = preload("res://shaders/moon_curl.gdshader")
	glint_mat.shader = preload("res://shaders/moon_glint.gdshader")
	halo_mm = _pool(quad, singers.size(), halo_mat, 1)
	glyph_mm = _pool(quad, GLYPHS, glyph_mat, 3)
	spark_mm = _pool(quad, SPARKS, spark_mat, 2)
	curl_mm = _pool(quad, CURLS, curl_mat, 2)
	for k in CURLS:
		curl_mm.set_instance_transform(k, _gone())
	glint_mm = _pool(quad, GLINTS, glint_mat, 1)
	for k in singers.size():
		_show_singer(k)
	for k in GLYPHS:
		glyph_mm.set_instance_transform(k, _gone())
	for k in SPARKS:
		spark_mm.set_instance_transform(k, _gone())
	var pale := [Color("dff4ff"), Color("ffe9b8"), Color("ffd0ec"), Color("c4fff0")]
	for k in GLINTS:
		var a := rng.randf() * TAU
		var r := rng.randf_range(152.0, 231.0)
		var c: Color = (pale[k % 4] as Color).srgb_to_linear()
		glint_mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.30, 0.62)), Vector3(cos(a) * r, World.RING_Y + rng.randfn() * 6.5, sin(a) * r)))
		glint_mm.set_instance_custom_data(k, Color(c.r, c.g, c.b, rng.randf()))
	for k in 4:
		ripples.append(Vector4(0, 0, 0, -1000))
	_crater_rest.resize(World.CRATERS.size())
	_wreck_rest.resize(3)


func _pool(mesh: Mesh, count: int, mat: ShaderMaterial, order: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.custom_aabb = AABB(Vector3(-550, -550, -550), Vector3(1100, 1100, 1100))
	mat.render_priority = order
	place._show_many(mm, mat, self)
	return mm


func _gone() -> Transform3D:
	return Transform3D(Basis(Vector3(0.1, -1000, 1), Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)


# ---------------------------------------------------------------- notes

# How high a note sounds, moved to the key of whatever song is on.
func pitch(note: int) -> float:
	var song := ""
	if m.place_music.stream:
		song = m.place_music.stream.resource_path.get_file()
	elif m.music.stream:
		song = m.music.stream.resource_path.get_file()
	return float(NOTES[note]) * pow(2.0, float(KEYS.get(song, 0)) / 12.0)


static func colour(note: int) -> Color:
	return (COLOURS[note % 5] as Color).srgb_to_linear()


func still() -> bool:
	return place.still()


# Whoever is there to hear it: the one you fly, or the eye when you only watch.
func ears() -> Vector3:
	return m.pilot.pos if m.pilot.mode != Pilot.NONE else m.cam.global_position


# This one sings: a clear note, a glow in the colour of the note, and small notes floating up.
func sing(k: int, loud := 1.0) -> void:
	var s: Dictionary = singers[k]
	s.t = 0.0
	s.rest = AGAIN
	s["loud"] = maxf(loud, 0.45)
	active[k] = true
	sung += 1
	place.ear.sing(pitch(s.note), loud, s.at, s.stone >= 0)
	var many := 1 if still() else (3 if loud > 0.6 else 2)
	for q in many:
		note_up(s.at + Vector3(rng.randf_range(-1.0, 1.0) * float(s.room) * 0.7, float(s.room) * 0.75, rng.randf_range(-1.0, 1.0) * float(s.room) * 0.7), s.note, loud, q * 0.42)
	for q in 3 if still() else 7:
		var out := Vector3(rng.randfn(), rng.randfn() + 0.6, rng.randfn()).normalized()
		spark(s.at + out * float(s.room) * 0.7, out * rng.randf_range(0.6, 1.8), colour(s.note), rng.randf_range(0.16, 0.34), rng.randf_range(1.8, 3.2), 0.10)


# One small glowing note, a moment from now.
func note_up(at: Vector3, note: int, strong := 1.0, wait := 0.0) -> void:
	var c := colour(note)
	var drift := Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(1.5, 2.1) * (0.5 if still() else 1.0), rng.randf_range(-0.35, 0.35))
	drift = Basis(Quaternion(Vector3.UP,(at-Vector3(0,World.MOON_Y,0)).normalized()))*drift
	glyph_mm.set_instance_transform(_g, Transform3D(Basis(Vector3(rng.randf_range(1.35, 1.75), clock + wait, rng.randf_range(3.0, 3.8)), drift, Vector3(rng.randi() % 3, rng.randf(), 0)), at))
	glyph_mm.set_instance_custom_data(_g, Color(c.r, c.g, c.b, clampf(0.45 + 0.55 * strong, 0.0, 1.0)))
	_g = (_g + 1) % GLYPHS
	glyphs += 1


# One sparkle. wander: how far it drifts by itself, in metres a second.
func spark(at: Vector3, push: Vector3, col: Color, size: float, life: float, wander: float, strong := 1.0, wait := 0.0) -> void:
	spark_mm.set_instance_transform(_s, Transform3D(Basis(Vector3(size, clock + wait, life), push, Vector3(wander, rng.randf(), 0)), at))
	spark_mm.set_instance_custom_data(_s, Color(col.r, col.g, col.b, strong))
	_s = (_s + 1) % SPARKS
	sparks += 1


# One curl off the star's trail. lies: how it lies on the screen, in turns. side: which way it rolls.
func curl(at: Vector3, push: Vector3, col: Color, size: float, life: float, lies: float, side: float, strong := 1.0) -> void:
	curl_mm.set_instance_transform(_c, Transform3D(Basis(Vector3(size, clock, life), push, Vector3(lies, side, rng.randf())), at))
	curl_mm.set_instance_custom_data(_c, Color(col.r, col.g, col.b, strong))
	_c = (_c + 1) % CURLS
	curls += 1


# ---------------------------------------------------------------- every frame

func enter(yes: bool) -> void:
	_later.clear()
	if yes:
		for k in range(place.world.crystals.size(),singers.size()):
			singers[k].inside = false
			singers[k].rest = 0.0
			_show_singer(k)
	if not yes:
		for k in active:
			singers[k].t = 99.0
			singers[k].lit = 0.0
			_show_singer(k)
		active.clear()
	_arch_side = 0.0


func step(dt: float) -> void:
	clock += dt
	var at := ears()
	var flying: bool = m.pilot.mode != Pilot.NONE
	var calm := still()
	for mat in [halo_mat, glyph_mat, spark_mat, curl_mat, glint_mat]:
		mat.set_shader_parameter("clock", clock)
		mat.set_shader_parameter("glow_scale", place.glow)
	for mat in [halo_mat, glint_mat]:
		mat.set_shader_parameter("who", at)
		mat.set_shader_parameter("turning", 0.0 if calm else 1.0)
	for mat in [glyph_mat, spark_mat]:
		mat.set_shader_parameter("sway", 0.12 if calm else 1.0)
	glint_mm.visible_instance_count = GLINTS / 3 if m.moon_less_dust else GLINTS
	_gap = maxf(_gap - dt, 0.0)
	_listen(dt, at)
	while not _later.is_empty() and _later[0][0] <= clock:
		var q: Array = _later.pop_front()
		sing(q[1], q[2])
	_fade(dt)
	_ripple_rest = maxf(_ripple_rest - dt, 0.0)
	_touch_rest = maxf(_touch_rest - dt, 0.0)
	_pass_rest = maxf(_pass_rest - dt, 0.0)
	_arch_rest = maxf(_arch_rest - dt, 0.0)
	# the small pieces of the rings move aside for you and close up again behind you
	_part = lerpf(_part, clampf(m.pilot.speed / 18.0, 0.0, 1.0) * 1.3 if flying and not calm else 0.0, minf(dt * 1.5, 1.0))
	place.ring_mat.set_shader_parameter("part", Vector4(at.x, at.y, at.z, _part))
	if flying:
		_surprises(dt, m.pilot.pos)
	else:
		_arch_side = 0.0
		# nobody flies: now and then one of them sings by itself, so there is something to see
		_own_t -= dt
		if _own_t <= 0.0:
			_own_t = rng.randf_range(9.0, 14.0) * (2.0 if calm else 1.0)
			sing(rng.randi() % place.world.crystals.size(), 0.35)


func _listen(dt: float, at: Vector3) -> void:
	var best := -1
	var least := INF
	for k in singers.size():
		var s := singers[k]
		if s.rest > 0.0:
			s.rest -= dt
		if s.stone >= 0:
			if place.flight.shattered.has(s.stone): continue
			s.at = place.stone_at[s.stone]
		var gap: float = at.distance_to(s.at) - float(s.room)
		if gap > NEAR:
			s.inside = s.inside and gap < NEAR + 4.0  # it has to be left before it sings again
			continue
		if not s.inside and s.rest <= 0.0 and gap < least:
			least = gap
			best = k
	if best >= 0 and _gap <= 0.0:
		_gap = 0.16
		singers[best].inside = true
		sing(best, clampf(1.15 - least / NEAR * 0.5, 0.6, 1.0))


# It swells in a quarter of a second and is slow to go out. Nothing here ever flashes.
func _fade(dt: float) -> void:
	for k in active.keys():
		var s := singers[k]
		s.t += dt
		s.lit = smoothstep(0.0, 0.3, s.t) * exp(-maxf(s.t - 0.3, 0.0) * 0.95) * float(s.loud)
		if s.t > 6.0:
			s.lit = 0.0
			active.erase(k)
		_show_singer(k)


func _show_singer(k: int) -> void:
	var s := singers[k]
	if place.flight.shattered.has(s.stone):
		halo_mm.set_instance_transform(k,Transform3D(Basis.IDENTITY,place.flight.CENTER))
		return
	var c := colour(s.note)
	halo_mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * (float(s.room) * 1.5 + 2.2)), s.at))
	halo_mm.set_instance_custom_data(k, Color(c.r, c.g, c.b, s.lit))
	if s.crystal >= 0:
		var q: Array = place.world.crystals[s.crystal]
		var own: Color = q[5]
		var deep := Color(sqrt(c.r), sqrt(c.g), sqrt(c.b))  # the crystals square their colour
		var col := own.lerp(deep, smoothstep(0.0, 0.35, s.lit))
		place.world.crystal_mm[q[3]].set_instance_custom_data(q[4], Color(col.r, col.g, col.b, (float(q[2]) + 0.9 * clampf(s.lit, 0.0, 1.0)) / 8.0))
	else:
		place.sing_stone(s.stone, s.lit)


func later(k: int, wait: float, loud: float) -> void:
	_later.append([clock + wait, k, loud])
	_later.sort_custom(func(x, y): return x[0] < y[0])


# ---------------------------------------------------------------- small surprises

func _surprises(dt: float, at: Vector3) -> void:
	_through_arch(at)
	_through_veil(at)
	_over_craters(dt, at)
	_by_wrecks(dt, at)
	_wake_lights(dt, at)


# Through the arch in the east: its twelve crystals light and sing one after the other, up and over.
func _through_arch(at: Vector3) -> void:
	var out := Vector3(World.ARCH.x, 0, World.ARCH.z).normalized()
	var way := Vector3(-out.z, 0, out.x)
	var off := at - (World.ARCH + Vector3.DOWN * 3.0)
	var side := off.dot(way)
	var inside := (off - way * side).length() < 11.0 and off.y > -4.0
	if inside and absf(side) < 6.0 and _arch_side != 0.0 and signf(side) != signf(_arch_side) and _arch_rest <= 0.0:
		_arch_rest = 12.0
		seen.arch += 1
		place.ear.shimmer(at, 1.0)
		var n: int = place.world.crystals.size() - place.world.arch_first
		for k in n:
			later(place.world.arch_first + (k if side > 0.0 else n - 1 - k), 0.12 * k, 0.75)
		for k in 10 if still() else 36:
			var a := rng.randf() * PI
			spark(World.ARCH + Vector3.DOWN * 3.0 + (out * cos(a) + Vector3.UP * sin(a)) * rng.randf_range(5.0, 10.0), way * signf(side) * rng.randf_range(0.5, 3.0), colour(k), rng.randf_range(0.2, 0.42), rng.randf_range(2.5, 4.5), 0.16, 1.0, rng.randf() * 1.2)
	_arch_side = side


# Down or up through the thin veil of dust: a drop into still water, and a ring that runs outward.
func _through_veil(at: Vector3) -> void:
	var high := at.y - World.RING_Y
	var r := Vector2(at.x, at.z).length()
	if (high > 0.0) != (_high > 0.0) and absf(high) < 4.0 and absf(_high) < 4.0 and r > 146.0 and r < 236.0 and _ripple_rest <= 0.0:
		_ripple_rest = 1.6
		seen.ripple += 1
		var note := rng.randi_range(4, 9)
		place.ear.drop(pitch(note), at)
		note_up(at + Vector3.UP * 0.8, note, 0.7)
		if not still():
			ripples[_ripple_i] = Vector4(at.x, at.y, at.z, place.clock)
			_ripple_i = (_ripple_i + 1) % 4
			place.sheet_mat.set_shader_parameter("ripples", PackedVector4Array(ripples))
		for k in 5 if still() else 16:
			var a := TAU * k / 16.0
			spark(Vector3(at.x, World.RING_Y, at.z), Vector3(cos(a), 0.12, sin(a)) * 5.0, colour(note), 0.22, rng.randf_range(1.6, 2.6), 0.05, 0.9)
	_high = high


# Low over a crater: it says hello with three notes of its own, and a little dust jumps up.
func _over_craters(dt: float, at: Vector3) -> void:
	for k in range(1, World.CRATERS.size()):
		_crater_rest[k] = maxf(_crater_rest[k] - dt, 0.0)
		var c: Array = World.CRATERS[k]
		if _crater_rest[k] > 0.0 or Vector2(at.x - c[0], at.z - c[1]).length() > float(c[2]) * 0.75:
			continue
		var low: float = place.world.height_at(c[0], c[1])
		if absf(at.y - low) > 15.0:
			continue
		_crater_rest[k] = 16.0
		seen.crater += 1
		for q in 3:
			var note: int = (k + [0, 2, 4][q]) % 10
			place.ear.pluck_later(pitch(note), 0.16 * q, 0.8, Vector3(c[0], low + 2.0, c[1]))
			note_up(Vector3(c[0], low + 1.5, c[1]) + Vector3(rng.randfn(), 0, rng.randfn()) * 1.6, note, 0.9, 0.16 * q)
		for q in 8 if still() else 26:
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * float(c[2]) * 0.6
			var x: float = c[0] + cos(a) * d
			var z: float = c[1] + sin(a) * d
			spark(Vector3(x, place.world.height_at(x, z) + 0.3, z), Vector3(cos(a) * 0.4, rng.randf_range(2.0, 5.5), sin(a) * 0.4), colour((k + q) % 10), rng.randf_range(0.14, 0.3), rng.randf_range(2.0, 3.6), 0.12, 0.9, d * 0.03)


# Close by a wreck its bell still answers, very softly.
func _by_wrecks(dt: float, at: Vector3) -> void:
	for k in 3:
		_wreck_rest[k] = maxf(_wreck_rest[k] - dt, 0.0)
		if _wreck_rest[k] > 0.0 or at.distance_to([World.W1, World.W2, World.W3][k]) > 21.0:
			continue
		_wreck_rest[k] = 24.0
		seen.wreck += 1
		var lamp: Vector3 = place.world.lanterns[k]
		place.ear.ship(lamp)
		place.wake_lamp(k)
		note_up(lamp + Vector3.UP * 0.6, 2, 0.8)
		for q in 4 if still() else 12:
			spark(lamp, Vector3(rng.randfn() * 0.5, rng.randf_range(0.4, 1.3), rng.randfn() * 0.5), Color(1.0, 0.56, 0.2), rng.randf_range(0.14, 0.26), rng.randf_range(3.0, 5.0), 0.12)


# Six small lights sleep in each of the crystals adrift in the ice. Come right up to one and they
# wake, dance a slow round about it, and go back to bed.
func _wake_lights(dt: float, at: Vector3) -> void:
	for k in range(18, place.world.arch_first):
		if _lights_rest.has(k):
			_lights_rest[k] -= dt
			if _lights_rest[k] <= 0.0:
				_lights_rest.erase(k)
			continue
		var s := singers[k]
		if at.distance_to(s.at) - float(s.room) > 8.0:
			continue
		_lights_rest[k] = 20.0
		seen.lights += 1
		place.ear.shimmer(s.at, 0.45)
		var n := 6
		for q in n:
			var c := colour(q)
			var wide := float(s.room) + 1.6 + 0.5 * (q % 3)
			spark_mm.set_instance_transform(_s, Transform3D(Basis(Vector3(0.42, clock, 9.0), Vector3(wide, 0.9, (0.35 if still() else 0.9) * (1.0 if q % 2 == 0 else -1.0)), Vector3(0, float(q) / n, 1.0)), s.at))
			spark_mm.set_instance_custom_data(_s, Color(c.r, c.g, c.b, 1.6))
			_s = (_s + 1) % SPARKS
			sparks += 1


# ---------------------------------------------------------------- touching, bumping, slipping past

# You slid along something. mid: the middle of it.
func touch(at: Vector3, mid: Vector3) -> void:
	if _touched.distance_to(mid) < 0.5 and clock - _touch_t < 1.5:
		_touch_t = clock  # still leaning on the same one
		return
	if _touch_rest > 0.0:
		return
	_touch_rest = 0.35
	_touched = mid
	_touch_t = clock
	seen.touch += 1
	var note := _note_of(mid)
	place.ear.tok(pitch(note), at)
	note_up(at, note, 0.6)
	for q in 3 if still() else 8:
		spark(at, (at - mid).normalized() * 1.5 + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.8, colour(note), rng.randf_range(0.14, 0.26), rng.randf_range(1.0, 2.0), 0.08)

# Something hard went by very close.
func passing(mid: Vector3, room: float) -> void:
	if _pass_rest > 0.0 or _passed.distance_to(mid) < 0.5 or m.pilot.speed < 7.0:
		return
	_pass_rest = 0.7
	_passed = mid
	seen["pass"] += 1
	place.ear.swish(mid, clampf(m.pilot.speed / 20.0, 0.4, 1.0), room)


# Each thing keeps its own note, wherever you meet it.
func _note_of(mid: Vector3) -> int:
	return absi(int(roundf(mid.x) * 7.0 + roundf(mid.z) * 13.0)) % 10


func bumped(stone: int) -> void:
	sing(place.world.crystals.size() + stone, 1.0)


# The star calls, and whatever can sing close by answers, the nearest first.
func answer(at: Vector3) -> void:
	var list := []
	for k in singers.size():
		if place.flight.shattered.has(singers[k].stone): continue
		var d: float = at.distance_to(singers[k].at)
		if d < 60.0:
			list.append([d, k])
	list.sort_custom(func(x, y): return x[0] < y[0])
	for q in mini(list.size(), 9):
		later(list[q][1], 0.35 + float(list[q][0]) / 34.0 + 0.10 * q, 0.6)
