extends Node3D
## The Phoenix. When the city has burned down, or when you call her, the fires lie down and only the
## ashes glow. The ashes come together from all over the lot and she rises out of them. Where she flies,
## the city stands up again. When all of it is whole she flies home to the broken stage lamp, folds her
## wings, and is one small spark again.

const Set := preload("res://lot_set.gd")
const Fire := preload("res://lot_fire.gd")
const Bird := preload("res://lot_bird.gd")

const SPAN := 6.9  # half of her span, in metres
const RISE := 6.8  # seconds from the last flame to her first flight
const WIDE := 25.0  # so far around her the city mends
const SONG := 78.0  # and so far her song reaches
const SONG_REST := 5.0
const MOTES := 2600
const PATH := 128  # places on the way she came, for her long tail
const STEP := 0.28  # metres between two of them
const VEIL := 72  # and moments, for the light she leaves in the air
const VEIL_STEP := 0.12
const PLUMES := 7

var hub: Node
var fire: RefCounted
var made: RefCounted
var bird: Node3D
var here := false
var hush := 0.0  # how quiet the fires are
var from := Vector3.ZERO  # where she rises
var spin := 0.0
var todo := PackedInt32Array()  # cells that are not whole yet
var at_first := 1.0  # how much there was to do
var left := 0.0  # what is still to do, 0 to 1
var ring: Array = []  # what her song still has to reach: [distance, cell]
var ring_r := 0.0
var ring_at := Vector3.ZERO
var ring_t := -1.0
var rest := 0.0
var alone := 0.0  # seconds since you last steered
var done_t := 0.0
var home_from: Array[Vector3] = []
var home_long := 5.0
var beats := 0  # wing beats, for the sounds and the test
var bank := 0.0
var size := 1.0
var motes: MultiMeshInstance3D
var mote_mat := ShaderMaterial.new()
var plume_mat := ShaderMaterial.new()
var veil_mat := ShaderMaterial.new()
var sprout_mat := ShaderMaterial.new()
var plumes: MeshInstance3D
var veil: MeshInstance3D
var _path := PackedVector3Array()
var _gap := 0.0
var _path_tex: ImageTexture
var _veil := PackedFloat32Array()
var _veil_t := 0.0
var _veil_tex: ImageTexture
var _clock := 0.0
var _turn := 0
var _goal := Vector3.ZERO
var _goal_t := 0.0
var _stray := 0.0
var rng := RandomNumberGenerator.new()


func build(main: Node) -> void:
	hub = main
	fire = main.fire
	made = main.made
	bird = Bird.new()
	add_child(bird)
	bird.build(Bird.PHOENIX)
	bird.visible = false
	_motes()
	_plumes()
	_veils()
	_sprouts()
	fresh()


func fresh() -> void:
	here = false
	hush = 0.0
	todo = PackedInt32Array()
	left = 0.0
	ring.clear()
	ring_t = -1.0
	rest = 0.0
	alone = 0.0
	done_t = 0.0
	bank = 0.0
	size = 1.0
	_goal_t = 0.0
	_stray = 0.0
	bird.form = 0.0
	bird.visible = false
	motes.visible = false
	plumes.visible = false
	veil.visible = false
	rng.seed = 7


# ---------------------------------------------------------------- what she is made of besides feathers

func _motes() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = MOTES
	mote_mat.shader = preload("res://shaders/lot_mote.gdshader")
	mote_mat.render_priority = 5
	motes = hub.look._show(mm, mote_mat)
	motes.name = "Motes"


# The sparks of ash that will become her: they start wherever something has burned.
func _gather_motes() -> void:
	var cells: PackedInt32Array = todo
	var rows := PackedFloat32Array()
	rows.resize(MOTES * 16)
	for i in MOTES:
		var p := from + Vector3(rng.randfn(), 0.0, rng.randfn()) * 14.0
		p.y = Set.height(p.x, p.z) + rng.randf()
		if not cells.is_empty() and (cells.size() > 60 or i % 3 > 0):
			var c := cells[(i * 7919) % cells.size()]
			var a: Vector3 = fire.lo[c]
			var b: Vector3 = fire.hi[c]
			p = Vector3(rng.randf_range(a.x, b.x), a.y + (b.y - a.y) * rng.randf() * rng.randf(), rng.randf_range(a.z, b.z))
			if fire.mover[c] > 0:
				p = p - fire.mid[c] + fire.place(c)
			p.y = maxf(p.y, Set.height(p.x, p.z) + 0.2)
		var q := i * 16
		rows[q] = 1.0; rows[q + 5] = 1.0; rows[q + 10] = 1.0
		rows[q + 3] = p.x; rows[q + 7] = p.y; rows[q + 11] = p.z
		rows[q + 12] = rng.randf()
		rows[q + 13] = clampf(p.distance_to(from) / 230.0, 0.0, 1.0)
		rows[q + 14] = rng.randf()
	motes.multimesh.buffer = rows


# Seven long feathers that follow the way she came.
func _plumes() -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var u2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var rows := 44
	for k in PLUMES:
		var side := float(k) - (PLUMES - 1) * 0.5
		for i in rows:
			for q in 3:
				v.append(Vector3(side, 0, 0))
				uv.append(Vector2(q - 1.0, float(i) / (rows - 1)))
				u2.append(Vector2(SPAN * (2.05 - 0.27 * absf(side)), fmod(k * 0.618 + 0.21, 1.0)))
				if i > 0 and q < 2:
					var a := (k * rows + i) * 3 + q
					idx.append_array([a - 3, a - 2, a + 1, a - 3, a + 1, a])
	plume_mat.shader = preload("res://shaders/lot_train.gdshader")
	plumes = _strip(v, uv, u2, idx, plume_mat, "Train")
	_path.resize(PATH)
	_path_tex = ImageTexture.create_from_image(Image.create_empty(PATH, 1, false, Image.FORMAT_RGBAF))
	plume_mat.set_shader_parameter("path", _path_tex)


func _strip(v: PackedVector3Array, uv: PackedVector2Array, u2: PackedVector2Array, idx: PackedInt32Array, mat: ShaderMaterial, label: String) -> MeshInstance3D:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = u2
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = m
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-260, -20, -260), Vector3(520, 320, 520))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _veils() -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var u2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for layer in 3:
		for i in VEIL:
			for q in 2:
				v.append(Vector3(layer - 1, 0, 0))
				uv.append(Vector2(q, i))
				u2.append(Vector2(layer, 0))
				if i > 0 and q == 0:
					var a := (layer * VEIL + i) * 2
					idx.append_array([a - 2, a - 1, a + 1, a - 2, a + 1, a])
	veil_mat.shader = preload("res://shaders/lot_veil.gdshader")
	veil_mat.render_priority = 4
	veil = _strip(v, uv, u2, idx, veil_mat, "Veil")
	_veil.resize(VEIL * 4)
	_veil_tex = ImageTexture.create_from_image(Image.create_empty(VEIL, 1, false, Image.FORMAT_RGBAF))
	veil_mat.set_shader_parameter("path", _veil_tex)


# Small green leaves and flowers, waiting in the ground wherever something may burn.
func _sprouts() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var rows := PackedFloat32Array()
	var n := 0
	for i in range(1, fire.count):
		if fire.share[i] <= 0.0:
			continue
		var a: Vector3 = fire.lo[i]
		var b: Vector3 = fire.hi[i]
		if a.y - Set.height(fire.mid[i].x, fire.mid[i].z) > 1.2:
			continue
		for q in clampi(roundi(fire.size[i] * 0.7), 1, 5):
			var p := Vector3(r.randf_range(a.x - 1.3, b.x + 1.3), 0, r.randf_range(a.z - 1.3, b.z + 1.3))
			if Set.surface(p.x, p.z) > 0:
				continue
			p.y = Set.height(p.x, p.z)
			rows.append_array(hub.look._row(p, i, r.randf(), r.randf(), 0.0))
			n += 1
	sprout_mat.shader = preload("res://shaders/lot_sprout.gdshader")
	hub.look._show(hub.look._many(n, QuadMesh.new(), rows), sprout_mat).name = "Sprouts"
	sprout_mat.set_shader_parameter("cells", fire.tex)
	sprout_mat.set_shader_parameter("movers", fire.move_tex)
	sprout_mat.set_shader_parameter("glow_map", hub.look.glow_view.get_texture())
	hub.look.mats.append(sprout_mat)


# ---------------------------------------------------------------- rising

func rise(p: Vector3) -> void:
	fresh()
	here = true
	from = p
	from.y = maxf(Set.height(p.x, p.z), Set.WATER)
	fire.sleep()
	fire.measure()
	at_first = maxf(fire.part, 0.0001)
	left = 1.0
	todo = fire.hurt()
	_gather_motes()
	motes.visible = true
	var off: Vector3 = hub.m.cam.global_position - from
	spin = atan2(off.x, off.z)  # she looks at you while she comes, and then turns away over her wing
	bird.fold = 1.0
	bird.amp = 0.0
	bird.beat = PI * 0.5
	var low := from + Vector3.UP * 1.2
	for i in PATH:
		_path[i] = low + Vector3.DOWN * STEP * i * 0.4
	for i in VEIL:
		_veil[i * 4 + 3] = -99.0


# u: seconds since you called. She is there when it is over.
func rising(u: float, dt: float) -> void:
	hush = smoothstep(0.0, 1.7, u)
	bird.form = smoothstep(2.3, 5.4, u)
	var up := smoothstep(2.0, RISE + 0.6, u)
	hub.pos = from + Vector3.UP * lerpf(1.6, 16.0, up)
	# she opens her wings slowly, holds them high, and brings them down
	bird.fold = 1.0 - smoothstep(3.7, 5.5, u)
	bird.amp = smoothstep(4.0, 5.4, u)
	bird.beat = PI * 0.5 if u < 5.5 else PI * 0.5 + (u - 5.5) * 3.0
	bird.spread = lerpf(0.2, 0.95, smoothstep(3.6, 5.6, u))
	hub.yaw = wrapf(spin + PI + PI * (1.0 - smoothstep(3.4, RISE, u)), -PI, PI)
	hub.pitch = lerpf(0.75, 0.10, smoothstep(3.0, RISE, u))
	bird.gaze = Vector2(0.0, lerpf(-0.55, 0.0, smoothstep(3.0, 5.0, u)))
	hub.vel = Vector3.UP * 3.0 + hub.forward() * 6.0 * smoothstep(5.6, RISE, u)
	hub.speed = 6.0
	hub.turn_v = 0.0
	mote_mat.set_shader_parameter("time", u)
	mote_mat.set_shader_parameter("goal", hub.pos)
	mote_mat.set_shader_parameter("clock", _clock)
	mote_mat.set_shader_parameter("quiet", 1.0 if hub.still() else 0.0)


# ---------------------------------------------------------------- flying as the Phoenix

func fly(dt: float) -> void:
	var a: Dictionary = hub._asked(dt)
	var s: Vector2 = a.get("steer", Vector2.ZERO)
	var fast: float = a.get("faster", 0.0)
	var slow: float = a.get("slower", 0.0)
	var busy: bool = s.length() > 0.05 or fast > 0.05 or slow > 0.05 or a.get("breath", false)
	alone = 0.0 if busy else alone + dt
	if a.get("breath", false):
		sing()
	if alone > 5.0:
		s = _by_herself(dt)
	var want := lerpf(lerpf(11.5, 19.0, fast), 5.0, slow * (1.0 - fast))
	hub.speed = lerpf(hub.speed, want, minf(dt * 0.9, 1.0))
	var goal: float = -clampf(s.x, -1.0, 1.0) * 0.85 * (0.75 + 0.25 * hub.m.steer_factor())
	var r := Vector2(hub.pos.x, hub.pos.z).length()
	var soft: float = hub.LIMIT * 0.86
	var swing := 1.9
	if r > soft:
		if absf(s.x) < 0.05:
			goal = clampf(angle_difference(hub.yaw, atan2(hub.pos.x, hub.pos.z)) * 0.8, -0.5, 0.5) * smoothstep(soft, hub.LIMIT, r)
		var held: float = hub.edge.turn(hub.pos.x, hub.pos.z, hub.yaw, hub.speed * cos(hub.pitch), hub.LIMIT, goal, 1.2)
		if held != goal:
			goal = held
			swing = 5.0
	hub.turn_v = lerpf(hub.turn_v, goal, minf(dt * swing, 1.0))
	hub.yaw = wrapf(hub.yaw + hub.turn_v * dt, -PI, PI)
	var low := maxf(Set.height(hub.pos.x, hub.pos.z), Set.WATER) + 3.2
	var up := clampf(s.y, -1.0, 1.0) * 0.55
	# she lifts softly over hills and never touches the ground
	var ahead: Vector3 = hub.pos + hub.forward() * 9.0
	var over: float = maxf(Set.height(ahead.x, ahead.z), Set.WATER) + 4.6 - hub.pos.y
	if over > 0.0:
		up = maxf(up, minf(over * 0.12, 0.6))
	if hub.pos.y > 110.0:
		up = minf(up, (125.0 - hub.pos.y) * 0.02)
	hub.pitch = lerpf(hub.pitch, up, minf(dt * 1.5, 1.0))
	var v: Vector3 = hub.forward() * hub.speed + fire.wind * 0.05
	v = hub.Edge.soften(hub.pos.x, hub.pos.z, v, hub.LIMIT)
	hub.pos += v * dt
	r = Vector2(hub.pos.x, hub.pos.z).length()
	if r > hub.LIMIT:
		hub.pos.x *= hub.LIMIT / r
		hub.pos.z *= hub.LIMIT / r
	hub.pos.y = clampf(hub.pos.y, low, hub.HIGH)
	hub.vel = v
	bird.gaze = bird.gaze.lerp(Vector2(clampf(hub.turn_v * 0.75, -0.6, 0.6), clampf(s.y * 0.35, -0.35, 0.35)), minf(dt * 3.0, 1.0))
	bird.fold = move_toward(bird.fold, 0.0, dt)
	bird.spread = lerpf(bird.spread, 0.62 + 0.25 * absf(hub.turn_v), minf(dt * 2.0, 1.0))
	_beat(dt, clampf(0.20 + maxf(hub.pitch, 0.0) * 1.4 + 0.55 * fast + 0.5 * float(ring_t >= 0.0 and ring_t < 1.2), 0.0, 1.0))


# She beats her wings slowly, a few times, and then glides.
func _beat(dt: float, effort: float) -> void:
	var pause := smoothstep(-0.35, 0.45, sin(_clock * 0.55) + effort * 1.5 - 0.35)
	var was: float = bird.beat
	bird.amp = lerpf(bird.amp, clampf(lerpf(0.10, 0.62, pause) + effort * 0.38, 0.0, 1.0), minf(dt * 1.6, 1.0))
	bird.beat += dt * TAU * lerpf(0.42, 0.66, effort) * (0.75 if hub.still() else 1.0)
	if floorf((was - 1.2) / TAU) != floorf((bird.beat - 1.2) / TAU):
		beats += 1
		if bird.amp > 0.3:
			hub.ear.at("beat_soft", hub.pos, 0.28 + 0.34 * bird.amp, 1.0)


# When nobody steers her she knows the way by herself: to what still lies in ashes, one place after the other.
func _by_herself(dt: float) -> Vector2:
	_goal_t -= dt
	var flat := Vector2(_goal.x - hub.pos.x, _goal.z - hub.pos.z)
	if _goal_t <= 0.0 or flat.length() < WIDE * 0.55:
		_goal_t = 7.0
		var most := INF
		_goal = Vector3(0, 14, 0)
		for q in mini(todo.size(), 90):
			var c := todo[rng.randi() % todo.size()]
			var p: Vector3 = fire.place(c)
			var d: float = Vector2(p.x - hub.pos.x, p.z - hub.pos.z).length()
			var off := absf(angle_difference(hub.yaw, atan2(hub.pos.x - p.x, hub.pos.z - p.z)))
			if d + off * 12.0 < most:
				most = d + off * 12.0
				_goal = p
		flat = Vector2(_goal.x - hub.pos.x, _goal.z - hub.pos.z)
	var turn := angle_difference(hub.yaw, atan2(-flat.x, -flat.y))
	var high: float = maxf(Set.height(_goal.x, _goal.z) + 13.0, _goal.y * 0.7 + 6.0)
	return Vector2(clampf(-turn * 1.1, -0.8, 0.8), clampf((high - hub.pos.y) * 0.05, -0.6, 0.7))


# One big song, and a wide ring of light that mends everything it touches.
func sing() -> void:
	if rest > 0.0 or ring_t >= 0.0:
		return
	rest = SONG_REST
	ring_t = 0.0
	ring_r = 0.0
	ring_at = hub.pos
	ring.clear()
	for c in todo:
		var p: Vector3 = fire.place(c)
		var d := Vector2(p.x - ring_at.x, p.z - ring_at.z).length()
		if d < SONG:
			ring.append([d, c])
	ring.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	hub.ear.song(hub.pos)
	if hub.hud and alone < 5.0:
		hub.hud.did("song")


# ---------------------------------------------------------------- mending

func mend(dt: float) -> void:
	rest = maxf(rest - dt, 0.0)
	if ring_t >= 0.0:
		ring_t += dt
		ring_r += dt * (15.0 if hub.still() else 21.0) * (1.15 - 0.45 * ring_r / SONG)
		while not ring.is_empty() and ring[-1][0] <= ring_r:
			_touch(ring.pop_back()[1], ring_at)
		if ring_r >= SONG:
			ring_t = -1.0
			ring.clear()
	# a part of the list in every picture, so that a whole city costs no more than a street
	var k := mini(todo.size(), 420)
	for q in k:
		if todo.is_empty():
			break
		_turn = _turn + 1 if _turn + 1 < todo.size() else 0
		var c := todo[_turn]
		if fire.state[c] == Fire.WHOLE or fire.state[c] == Fire.MENDING:
			todo[_turn] = todo[-1]
			todo.resize(todo.size() - 1)
			continue
		var p: Vector3 = fire.mid[c] if fire.mover[c] == 0 else fire.place(c)
		var x: float = p.x - hub.pos.x
		var z: float = p.z - hub.pos.z
		var y: float = p.y - hub.pos.y
		var d2 := x * x + z * z + y * y * 0.35
		if d2 < WIDE * WIDE:
			_touch(c, hub.pos, sqrt(d2) * 0.022)
	# what fell may lie where nothing burned
	for m: Fire.Mover in fire.movers:
		if m.at < Fire.NEVER and m.back >= Fire.NEVER:
			var p := _middle(m)
			if Vector2(p.x - hub.pos.x, p.z - hub.pos.z).length() < WIDE + 3.0 or ring_t >= 0.0 and Vector2(p.x - ring_at.x, p.z - ring_at.z).length() < ring_r:
				bring(m)
	# the last few places, and everything while you only look: she does it by herself
	_stray -= dt * (1.0 if alone > 5.0 or left < 0.05 else 0.0)
	if _stray <= 0.0 and not todo.is_empty():
		_stray = 0.5 if left < 0.05 else 1.1
		var c := todo[rng.randi() % todo.size()]
		var p: Vector3 = fire.place(c)
		for i in fire.around(p, 7.0):
			_touch(i, p, rng.randf() * 0.8)
	elif todo.is_empty():
		for m: Fire.Mover in fire.movers:
			bring(m)
	fire.step_mending()
	left = clampf(fire.part / at_first, 0.0, 1.0)


func _middle(m: Fire.Mover) -> Vector3:
	var c := m.cells[m.cells.size() / 2] if not m.cells.is_empty() else 0
	return m.pose(m.age(fire.now)) * (fire.mid[c] as Vector3)


func _touch(c: int, at: Vector3, wait := 0.0) -> void:
	var id: int = fire.mover[c]
	if id > 0 and (fire.movers[id - 1] as Fire.Mover).at < Fire.NEVER:
		bring(fire.movers[id - 1])
	else:
		fire.mend(c, at, wait)


# What fell gets up and goes home. Towers that lean on each other get up in turn, the first one first.
func bring(m: Fire.Mover, wait := 0.0) -> void:
	if m.at >= Fire.NEVER or m.back < Fire.NEVER:
		return
	var i: int = made.towers.find(m)
	if i > 0:
		var before: Fire.Mover = made.towers[i - 1]
		if before.at < Fire.NEVER and before.back >= Fire.NEVER:
			bring(before, wait)
			wait += 0.55
	var long := 3.8
	match m.how:
		Fire.Mover.TOPPLE: long = 3.0 + m.tall * 0.035 + (1.4 if m.slide != Vector3.ZERO else 0.0)
		Fire.Mover.ROLL: long = clampf(minf(fire.now - m.at, m.long) * 0.34, 3.0, 7.5)
		Fire.Mover.FLY: long = 8.0
		Fire.Mover.SWING: long = 2.6
	if fire.call_home(m, long, wait):
		var lit: Vector3 = m.pivot
		for c in m.cells:
			fire.mend(c, m.pose(m.age(fire.now)) * lit, wait + rng.randf() * long * 0.55)
		hub.ear.at("mend", _middle(m), 0.55, rng.randf_range(0.8, 1.1))


func finished(dt: float) -> bool:
	done_t = done_t + dt if todo.is_empty() and ring_t < 0.0 and fire.all_whole() else 0.0
	return done_t > 1.6


# ---------------------------------------------------------------- home to the lamp

func go_home() -> void:
	var to: Vector3 = hub.START
	var p: Vector3 = hub.pos
	var far := p.distance_to(to)
	home_from = [p, p + hub.forward() * clampf(far * 0.45, 10.0, 60.0) + Vector3.UP * 6.0, to + Vector3(-3.0, 13.0, clampf(far * 0.35, 16.0, 40.0)), to + Vector3(0, 2.4, 1.6)]
	home_long = clampf(far / 24.0, 4.0, 8.5)


# Gives true when only the spark is left.
func homing(t: float, dt: float) -> bool:
	var u := clampf(t / home_long, 0.0, 1.0)
	var k := u * u * (3.0 - 2.0 * u) * 0.5 + (1.0 - (1.0 - u) * (1.0 - u)) * 0.5
	var was: Vector3 = hub.pos
	var p := home_from[0].bezier_interpolate(home_from[1], home_from[2], home_from[3], k)
	p.y = maxf(p.y, Set.height(p.x, p.z) + lerpf(3.2, 0.5, u))
	var sink := smoothstep(home_long - 0.5, home_long + 1.9, t)
	p = p.lerp(hub.START, sink)
	hub.pos = p
	var v := (p - was) / maxf(dt, 0.001)
	hub.vel = v
	hub.speed = v.length()
	if Vector2(v.x, v.z).length() > 1.0 and u < 0.98:
		var to := atan2(-v.x, -v.z)
		var turn := angle_difference(hub.yaw, to)
		hub.turn_v = lerpf(hub.turn_v, clampf(turn * 2.0, -1.4, 1.4), minf(dt * 4.0, 1.0))
		hub.yaw = lerp_angle(hub.yaw, to, minf(dt * 4.0, 1.0))
		hub.pitch = lerpf(hub.pitch, clampf(atan2(v.y, Vector2(v.x, v.z).length()), -0.7, 0.6), minf(dt * 3.0, 1.0))
	else:
		hub.turn_v = lerpf(hub.turn_v, 0.0, minf(dt * 4.0, 1.0))
		hub.yaw = lerp_angle(hub.yaw, 0.0, minf(dt * 2.2, 1.0))
		hub.pitch = lerpf(hub.pitch, 0.35 * (1.0 - sink), minf(dt * 3.0, 1.0))
	bird.gaze = bird.gaze.lerp(Vector2(0, -0.5 * sink), minf(dt * 3.0, 1.0))
	bird.fold = smoothstep(home_long - 0.3, home_long + 1.0, t)
	bird.spread = lerpf(0.75, 0.15, bird.fold)
	_beat(dt, 0.5 * (1.0 - bird.fold))
	bird.amp *= 1.0 - bird.fold
	size = lerpf(1.0, 0.06, smoothstep(home_long + 0.4, home_long + 2.0, t))
	bird.form = 1.0 - 0.85 * smoothstep(home_long + 1.1, home_long + 2.2, t)
	hush = 1.0 - smoothstep(home_long, home_long + 2.0, t)
	return t > home_long + 2.2


# A place so many metres back along the way she came.
func behind(far: float) -> Vector3:
	return _path[clampi(int(far / STEP), 0, PATH - 1)]


# ---------------------------------------------------------------- drawing

func draw(dt: float) -> void:
	_clock += dt
	if not here:
		return
	var calm := 1.0 if hub.still() else 0.0
	bank = lerpf(bank, clampf(hub.turn_v * 0.62, -0.62, 0.62), minf(dt * 2.6, 1.0))
	bird.bank = bank
	bird.tail_pitch = lerpf(bird.tail_pitch, clampf(-hub.pitch * 0.4, -0.3, 0.3), minf(dt * 3.0, 1.0))
	var b := Basis(Vector3.UP, hub.yaw) * Basis(Vector3.RIGHT, hub.pitch) * Basis(Vector3.BACK, bank)
	var s := SPAN * size
	bird.transform = Transform3D(b.scaled(Vector3.ONE * s), hub.pos)
	bird.show_it(_clock, -hub.vel * 0.12 + Vector3.UP * 0.9, calm)
	motes.visible = hub.act == hub.HUSH
	# the way she came, for the long feathers
	var tail: Vector3 = hub.pos + b * (bird.rump + Vector3(0, 0, 0.05)) * s
	var last := _path[1]
	_gap = tail.distance_to(last)
	var guard := 0
	while _gap >= STEP and guard < 40:
		var p := last.move_toward(tail, STEP)
		_path.insert(1, p)
		_path.resize(PATH)
		last = p
		_gap = tail.distance_to(last)
		guard += 1
	if guard >= 40:
		for i in PATH:
			_path[i] = tail
	_path[0] = tail
	var rows := PackedFloat32Array()
	for p in _path:
		rows.append_array([p.x, p.y, p.z, 1.0])
	_path_tex.update(Image.create_from_data(PATH, 1, false, Image.FORMAT_RGBAF, rows.to_byte_array()))
	plumes.visible = bird.visible and size > 0.1
	plume_mat.set_shader_parameter("gap", _gap)
	plume_mat.set_shader_parameter("step_", STEP)
	plume_mat.set_shader_parameter("right", b.x)
	plume_mat.set_shader_parameter("clock", _clock)
	plume_mat.set_shader_parameter("quiet", calm)
	plume_mat.set_shader_parameter("form", smoothstep(0.35, 1.0, bird.form))
	plume_mat.set_shader_parameter("size", size)
	plume_mat.set_shader_parameter("sag", clampf(1.0 - hub.speed / 9.0, 0.0, 1.0))
	# and the light that stays in the air for a while
	_veil_t -= dt
	if _veil_t <= 0.0:
		_veil_t += VEIL_STEP
		_veil = _veil.slice(0, (VEIL - 1) * 4)
		var row := PackedFloat32Array([tail.x, tail.y, tail.z, _clock])
		row.append_array(_veil)
		_veil = row
	_veil[0] = tail.x; _veil[1] = tail.y; _veil[2] = tail.z; _veil[3] = _clock
	_veil_tex.update(Image.create_from_data(VEIL, 1, false, Image.FORMAT_RGBAF, _veil.to_byte_array()))
	veil.visible = bird.visible
	veil_mat.set_shader_parameter("clock", _clock)
	veil_mat.set_shader_parameter("quiet", calm)
	veil_mat.set_shader_parameter("strength", smoothstep(0.7, 1.0, bird.form) * smoothstep(0.2, 0.8, size))
