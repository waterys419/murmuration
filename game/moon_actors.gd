extends Node3D
## Everyone you can be by the ringed moon, and the light they fly in: the star, the asteroid, the
## starling turned to starlight, the fourth one, the trails, and the constellations.

const Pilot := preload("res://pilot.gd")
const Fourth := preload("res://moon_surprise.gd")
const STREAKS := 420  # how many small groups of birds leave a trail
const POINTS := 96  # how many of them can be a star in a constellation
const LINKS := 260
const NODES := 128
const REACH := 13.5
const REACH_FAR := 18.0
const PATH := 26
const TRAIL := 24.0  # how many of those places the star's trail runs through
const TRAIL_LIFE := 3.4  # seconds it lasts at full speed

var place: Node
var m: Node3D
var camera := {
	Pilot.BIRD: {"dist": 7.5, "height": 2.1, "smooth": 3.0, "turn": 1.4, "near": 3.5, "far": 32.0},
	Pilot.STAR: {"dist": 10.5, "height": 2.4, "smooth": 3.2, "turn": 1.6, "near": 6.0, "far": 28.0},
	Pilot.ASTEROID: {"dist": 14.0, "height": 3.4, "smooth": 2.4, "turn": 1.2, "near": 8.0, "far": 36.0},
}
var fourth: Node3D
var kind := 0
var clock := 0.0

# the star
var star := Node3D.new()
var star_mat := ShaderMaterial.new()
var corona_mat := ShaderMaterial.new()
var flare := 0.0
var _flare_t := 99.0
var _call_t := 0.0  # while it calls the birds to it

# the asteroid
var stone := Node3D.new()
var stone_mat := ShaderMaterial.new()
var stone_warm := 0.0
var _push_t := 99.0
var _lean := 0.0

var hero_mat := ShaderMaterial.new()
var halo: MultiMesh  # a small warm glow, so you never lose yourself in a thick flock
var halo_mat := ShaderMaterial.new()
var halo_at: MultiMeshInstance3D

# ribbons
var ribbon: MeshInstance3D
var ribbon_mat := ShaderMaterial.new()
var swirls: MeshInstance3D  # the star's living trail
var swirl_mat := ShaderMaterial.new()
var _curl := PackedFloat32Array()
var trail_life := 2.0
var _spill := 0.0
var _roll := 0.0  # until the next curl, in metres
var _roll_side := 1.0
var _whirl := 0.0  # seconds left of a little spiral of sparkles
var _whirl_a := 0.0
var _spin := 0.0
var _whirl_rest := 0.0
var _whirl_side := 1.0
var _path: Array[Vector4] = []
var _path_t := 0.0
var _path_life := 1.6

# trails and constellations
var streak_node: MultiMeshInstance3D
var streak_mm: MultiMesh
var streak_mat := ShaderMaterial.new()
var streak_buf := PackedFloat32Array()
var line_mm: MultiMesh
var line_mat := ShaderMaterial.new()
var line_buf := PackedFloat32Array()
var node_mm: MultiMesh
var node_mat := ShaderMaterial.new()
var node_buf := PackedFloat32Array()
var links := {}  # pair of points -> how bright the line is just now
var line_count := 0
var near_lines := 0
var _stride := 0
var _tick := 0
var _since := 0.0
var _chime_rest := 0.0

var puffs: Array[GPUParticles3D] = []
var _puff_i := 0
var puffed := 0  # for the self test
var beacon: GPUParticles3D
var _up_was := false
var _herd := 0
var _roam := -1.0  # how far the flock wanders when nobody calls it


func build(from: Node) -> void:
	place = from
	m = place.m
	_build_star()
	_build_stone()
	_build_birds()
	_build_ribbon()
	_build_lines()
	_build_puffs()
	fourth = Fourth.new()
	add_child(fourth)
	fourth.build(place)
	var c: Dictionary = fourth.camera_params()
	camera[Pilot.SURPRISE] = {"dist": c.dist, "height": c.height, "smooth": c.smooth, "turn": c.fwd_slerp, "near": c.min_dist, "far": c.max_dist}
	select(Pilot.NONE)


func _build_star() -> void:
	add_child(star)
	star_mat.shader = preload("res://shaders/moon_star.gdshader")
	corona_mat.shader = preload("res://shaders/moon_corona.gdshader")
	corona_mat.render_priority = 3
	var ball := SphereMesh.new()
	ball.radius = 0.675
	ball.height = 1.35
	ball.radial_segments = 48
	ball.rings = 24
	place._show(ball, star_mat, star)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 14:
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_color(Color(k / 20.0, 0, 0))
			st.set_uv(q)
			st.add_vertex(Vector3(q.x * 2.0 - 1.0, 1.0 - q.y * 2.0, 0))
	place._show(st.commit(), corona_mat, star).custom_aabb = AABB(Vector3.ONE * -30.0, Vector3.ONE * 60.0)


func _build_stone() -> void:
	add_child(stone)
	stone_mat.shader = preload("res://shaders/moon_ring_rock.gdshader")
	stone_mat.set_shader_parameter("crust", 0.55)
	stone_mat.set_shader_parameter("basalt", 1.0)
	stone_mat.set_shader_parameter("bob", 0.0)
	place.lit.append(stone_mat)
	place._show(place.world.rock(3, 58, 0.42), stone_mat, stone).scale = Vector3.ONE * 1.85


func _build_birds() -> void:
	place.star_bird_mat.shader = preload("res://shaders/moon_star_bird.gdshader")
	hero_mat.shader = preload("res://shaders/moon_hero.gdshader")
	halo_mat.shader = preload("res://shaders/moon_halo.gdshader")
	halo_mat.render_priority = 1
	var one := QuadMesh.new()
	one.size = Vector2(2.0, 2.0)
	halo_at = MultiMeshInstance3D.new()
	halo = place.world._many(one, [[Transform3D.IDENTITY, Color(1, 1, 1, 1)]], AABB(Vector3.ONE * -9.0, Vector3.ONE * 18.0))
	halo_at.multimesh = halo
	halo_at.material_override = halo_mat
	halo_at.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo_at)
	# three ribbons to a group, one behind each of its birds
	var src: Array = (m.flock.mm.mesh as ArrayMesh).surface_get_arrays(0)
	var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = src[Mesh.ARRAY_TEX_UV2]
	var seen := []
	var v := PackedVector3Array()
	var t := PackedVector2Array()
	var c := PackedColorArray()
	for i in uv.size():
		var off := Vector3(uv[i].x, uv2[i].x, uv[i].y)
		if seen.any(func(q): return q.is_equal_approx(off)):
			continue
		seen.append(off)
		for q in 5:
			for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				v.append(off)
				t.append(Vector2((q + k.x) / 5.0, k.y))
				c.append(Color(uv2[i].y, 0, 0))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = t
	a[Mesh.ARRAY_COLOR] = c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	streak_mat.shader = preload("res://shaders/moon_streak.gdshader")
	streak_mat.render_priority = 1
	streak_mm = _pool(mesh, STREAKS, streak_mat)
	streak_buf.resize(STREAKS * 16)
	for i in STREAKS:
		streak_buf[i * 16] = 1.0
		streak_buf[i * 16 + 5] = 1.0
		streak_buf[i * 16 + 10] = 1.0


func _pool(mesh: Mesh, count: int, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-550, -550, -550), Vector3(1100, 1100, 1100))
	var node: MultiMeshInstance3D = place._show_many(mm, mat, self)
	if mat == streak_mat: streak_node = node
	return mm


func _strip(steps: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for q in steps:
		for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(Vector3.ZERO)
			uv.append(Vector2((q + k.x) / steps, k.y))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh.custom_aabb = AABB(Vector3(-550, -550, -550), Vector3(1100, 1100, 1100))
	return mesh


func _build_ribbon() -> void:
	ribbon_mat.shader = preload("res://shaders/moon_ribbon.gdshader")
	ribbon_mat.render_priority = 1
	ribbon = place._show(_strip(48), ribbon_mat, self)
	for k in PATH:
		_path.append(Vector4.ZERO)
	# nine strands, each a long strip
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	for s in 9:
		for q in 150:
			for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				v.append(Vector3.ZERO)
				uv.append(Vector2((q + k.x) / 150.0, k.y))
				col.append(Color(s / 16.0, 0, 0))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = col
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh.custom_aabb = AABB(Vector3(-550, -550, -550), Vector3(1100, 1100, 1100))
	swirl_mat.shader = preload("res://shaders/moon_swirl.gdshader")
	swirl_mat.render_priority = 1
	swirl_mat.set_shader_parameter("count", TRAIL)
	swirls = place._show(mesh, swirl_mat, self)
	_curl.resize(PATH)


func _build_lines() -> void:
	line_mat.shader = preload("res://shaders/moon_line.gdshader")
	node_mat.shader = preload("res://shaders/moon_node.gdshader")
	line_mat.render_priority = 2
	node_mat.render_priority = 2
	line_mm = _pool(_strip(4), LINKS, line_mat)
	line_buf.resize(LINKS * 16)
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	node_mm = _pool(q, NODES, node_mat)
	node_buf.resize(NODES * 16)


func _build_puffs() -> void:
	var dot := QuadMesh.new()
	dot.size = Vector2(0.55, 0.55)
	var dm := ShaderMaterial.new()
	dm.shader = preload("res://shaders/moon_dust.gdshader")
	dm.render_priority = 2
	dot.material = dm
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.7
	pm.spread = 180.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 3.4
	pm.gravity = Vector3.ZERO
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_min = 0.6
	pm.scale_max = 1.8
	pm.color = Color("cfeeff")
	pm.color_ramp = _fade()
	for k in 3:
		var e := _burst(24, 2.6, 0.9, pm, dot, 10.0)
		puffs.append(e)
	# the gold motes that rise from the sleeping wreck
	var gm := ParticleProcessMaterial.new()
	gm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	gm.emission_ring_axis = Vector3.UP
	gm.emission_ring_height = 0.5
	gm.emission_ring_radius = 2.4
	gm.emission_ring_inner_radius = 1.2
	gm.direction = Vector3.UP
	gm.spread = 4.0
	gm.initial_velocity_min = 0.7
	gm.initial_velocity_max = 1.2
	gm.gravity = Vector3.ZERO
	gm.orbit_velocity_min = 0.0
	gm.tangential_accel_min = 0.5
	gm.tangential_accel_max = 0.8
	gm.radial_accel_min = -0.45
	gm.radial_accel_max = -0.3
	gm.scale_min = 0.7
	gm.scale_max = 1.3
	gm.color = Color("ffc26e")
	gm.color_ramp = _fade()
	beacon = _burst(24, 9.0, 0.35, gm, dot, 16.0)


func _fade() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


func _burst(count: int, life: float, sudden: float, pm: Material, dot: Mesh, reach: float) -> GPUParticles3D:
	var e := GPUParticles3D.new()
	e.one_shot = true
	e.emitting = false
	e.amount = count
	e.lifetime = life
	e.explosiveness = sudden
	e.process_material = pm
	e.draw_pass_1 = dot
	e.visibility_aabb = AABB(Vector3.ONE * -reach, Vector3.ONE * reach * 2.0)
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.visible = false
	e.finished.connect(func(): e.visible = false)
	add_child(e)
	return e


# ---------------------------------------------------------------- arriving, choosing, leaving

func enter(yes: bool) -> void:
	for part: MeshInstance3D in m.pilot_inst._parts:
		part.material_override = hero_mat if yes else null
	for part: MeshInstance3D in m.pilot_inst._copies:
		part.material_override = hero_mat if yes else null
	links.clear()
	line_mm.visible_instance_count = 0
	node_mm.visible_instance_count = 0
	streak_mm.visible_instance_count = 0
	if not yes:
		select(Pilot.NONE)
		for e in puffs + [beacon]:
			e.visible = false
			e.emitting = false


# Which of them is drawn. The starling itself is drawn by hero_birds.gd.
func select(now: int) -> void:
	var fresh := now != kind
	kind = now
	star.visible = now == Pilot.STAR
	stone.visible = now == Pilot.ASTEROID
	if fourth.visible != (now == Pilot.SURPRISE) or fresh and now == Pilot.SURPRISE:
		fourth.set_active(now == Pilot.SURPRISE)
	halo_at.visible = now == Pilot.BIRD
	ribbon.visible = now in [Pilot.BIRD, Pilot.STAR, Pilot.ASTEROID]
	swirls.visible = now == Pilot.STAR
	if fresh and ribbon.visible:
		_fresh_ribbon()


func start(now: int) -> void:
	_up_was = true  # the key that chose it should not also set it off
	_flare_t = 99.0
	_push_t = 99.0
	_lean = 0.0
	flare = 0.0
	stone_warm = 0.0
	_call_t = 0.0
	select(now)


# While the star calls, the whole flock makes its way over, and not only the birds close by.
func _gather(yes: bool) -> void:
	var f: Flock = m.flock
	if yes:
		if _roam < 0.0:
			_roam = f.roam
		f.roam = 0.12
		f.follow = place.flight.sky.inverse()*m.pilot.pos - Vector3(f.HOME.x, f.lift + f.roost_c.y, f.HOME.z)
	elif _roam >= 0.0:
		f.roam = _roam
		f.follow = Vector3.ZERO
		_roam = -1.0


func stop() -> void:
	_gather(false)
	m.pilot.push = 0.0
	flare = 0.0
	_call_t = 0.0


func _fresh_ribbon() -> void:
	var at: Vector3 = m.pilot.pos
	for k in PATH:
		_path[k] = Vector4(at.x, at.y, at.z, k * 0.001)
	_path_t = 0.0
	_curl.fill(0.0)
	_whirl = 0.0
	trail_life = 2.0
	var how := {
		Pilot.BIRD: [24.0, 1.6, 0.55, 0.42, Color("b0eeff"), Color("ffe8a8"), 0.0],
		Pilot.STAR: [TRAIL, TRAIL_LIFE, 0.7, 0.20, Color("ffe89e"), Color("ff8ec7"), 0.0],  # only a faint heart for the swirls
		Pilot.ASTEROID: [16.0, 2.4, 2.2, 0.30, Color("9ad8f0"), Color("6fa6d8"), 1.0],
	}
	var h: Array = how[kind]
	_path_life = h[1]
	ribbon_mat.set_shader_parameter("count", h[0])
	ribbon_mat.set_shader_parameter("life", h[1])
	ribbon_mat.set_shader_parameter("wide", h[2])
	ribbon_mat.set_shader_parameter("strength", h[3])
	for q in 2:
		var c: Color = (h[4 + q] as Color).srgb_to_linear()
		ribbon_mat.set_shader_parameter(["near_col", "far_col"][q], Vector3(c.r, c.g, c.b))
	ribbon_mat.set_shader_parameter("dusty", h[6])
	ribbon_mat.set_shader_parameter("path", PackedVector4Array(_path))
	ribbon.set_meta("count", h[0])


# ---------------------------------------------------------------- the button

func act(dt: float, up: bool, _steering: bool) -> void:
	var pressed := up and not _up_was
	_up_was = up
	_flare_t += dt
	_push_t += dt
	match kind:
		Pilot.STAR:
			if pressed and _flare_t > 3.2:
				_flare_t = 0.0
				_call_t = 5.0
				place.ear.chord(m.pilot.pos)
				place.play.answer(m.pilot.pos)
		Pilot.ASTEROID:
			if pressed and _push_t > 2.5:
				_push_t = 0.0
				place.ear.shove(m.pilot.pos)
			var on := _push_t < 1.2
			m.pilot.push = 6.0 if on else 0.0
			if on:
				m.pilot.speed = minf(m.pilot.speed + 3.6 * dt, 24.0)
		Pilot.SURPRISE:
			if pressed:
				fourth.pulse()


func bumped(at: Vector3, big: float) -> void:
	stone_warm = 1.0
	place.ear.bump(at, big)
	if m.moon_less_dust and _puff_i % 2 == 1:
		_puff_i += 1
		return
	var e := puffs[_puff_i % puffs.size()]
	_puff_i += 1
	e.visible = true
	e.amount_ratio = 0.5 if m.moon_less_dust else 1.0
	e.global_position = at
	e.restart()
	puffed += 1


func motes(at: Vector3) -> void:
	beacon.visible = true
	beacon.global_position = at
	beacon.restart()


func star_power() -> float:
	return (1.0 + 1.4 * flare) * (0.75 if m.moon_less_glow else 1.0) if kind == Pilot.STAR else 0.0


func presence(now: int) -> String:
	match now:
		Pilot.STAR: return "flying as a star"
		Pilot.ASTEROID: return "drifting as an asteroid"
	return fourth.presence_state() if m.moon_surprise_found else "flying as a secret"


# ---------------------------------------------------------------- every frame

# Put whoever you are where the pilot is. The picture never rolls; only the body may lean.
func write(dt: float) -> void:
	var p: RefCounted = m.pilot
	match kind:
		Pilot.STAR:
			star.position = p.pos
		Pilot.ASTEROID:
			_lean = lerpf(_lean, -p.bank, minf(dt * 2.0, 1.0))
			stone.transform = Transform3D(p.globe.frame * Basis(Vector3.UP, p.yaw) * Basis(Vector3.BACK, _lean), p.pos)
		Pilot.SURPRISE:
			fourth.step(dt, p, place.still(), m.moon_less_glow)


func step(dt: float) -> void:
	clock += dt
	_since += dt
	_call_t = maxf(_call_t - dt, 0.0)
	_gather(kind == Pilot.STAR and _call_t > 0.0)
	_chime_rest = maxf(_chime_rest - dt, 0.0)
	# half a second up, then slowly back
	flare = smoothstep(0.0, 0.5, _flare_t) * (1.0 - smoothstep(0.7, 3.2, _flare_t)) if kind == Pilot.STAR else 0.0
	stone_warm = maxf(stone_warm - dt * 0.6, 0.0)
	stone_mat.set_shader_parameter("warm", stone_warm)
	star_mat.set_shader_parameter("clock", clock)
	star_mat.set_shader_parameter("flare", flare)
	corona_mat.set_shader_parameter("clock", clock)
	corona_mat.set_shader_parameter("flare", flare)
	corona_mat.set_shader_parameter("ring", clampf(_flare_t / 1.6, 0.0, 1.0) if _flare_t < 1.6 else 0.0)
	place.star_bird_mat.set_shader_parameter("ahead", m.sim_acc)
	streak_mat.set_shader_parameter("ahead", m.sim_acc)
	line_mat.set_shader_parameter("since", minf(_since, 0.2))
	node_mat.set_shader_parameter("since", minf(_since, 0.2))
	if halo_at.visible:
		halo_at.position = m.pilot.pos
	if ribbon.visible:
		_grow_ribbon(dt)
	if swirls.visible:
		_grow_swirls(dt)
	if kind == Pilot.BIRD and near_lines >= 16 and _chime_rest <= 0.0:
		_chime_rest = 5.0
		place.ear.note([1318.51, 1567.98][randi() % 2], 0.55, m.pilot.pos)


func _grow_ribbon(dt: float) -> void:
	var p: Vector3 = m.pilot.pos
	if kind == Pilot.BIRD:
		p -= m.pilot.forward() * 0.55
	for k in PATH:
		_path[k].w += dt
	_path_t += dt
	var every: float = _path_life / (float(ribbon.get_meta("count")) - 1.0)
	if _path_t >= every:
		_path_t = fmod(_path_t, every)
		_path.pop_back()
		_path.insert(1, Vector4(p.x, p.y, p.z, _path_t))
		if kind == Pilot.STAR:
			_curl.remove_at(PATH - 1)
			_curl.insert(1, _curl[0])
	_path[0] = Vector4(p.x, p.y, p.z, 0.0)
	ribbon_mat.set_shader_parameter("path", PackedVector4Array(_path))


# The star's trail: longer the faster it flies, and it spills sparkles all the way.
func _grow_swirls(dt: float) -> void:
	var p: RefCounted = m.pilot
	var tune: Dictionary = Pilot.TUNE[Pilot.STAR]
	var calm: bool = place.still()
	var fast: float = clampf(inverse_lerp(tune.slow, tune.fast, p.speed), 0.0, 1.0)
	trail_life = lerpf(trail_life, lerpf(1.7, TRAIL_LIFE, fast), minf(dt * 0.9, 1.0))
	var hard: float = clampf(-p.turn_vel / (tune.turn * 1.1), -1.0, 1.0)
	_curl[0] = lerpf(_curl[0], hard, minf(dt * 5.0, 1.0))
	swirl_mat.set_shader_parameter("path", PackedVector4Array(_path))
	swirl_mat.set_shader_parameter("curl", _curl)
	swirl_mat.set_shader_parameter("life", trail_life)
	swirl_mat.set_shader_parameter("clock", clock)
	swirl_mat.set_shader_parameter("swirl", 0.2 if calm else 1.0)
	ribbon_mat.set_shader_parameter("life", trail_life)
	var play: Node3D = place.play
	var rng: RandomNumberGenerator = play.rng
	var f: Vector3 = p.forward()
	var side: Vector3 = p.attitude().x
	var up := side.cross(f)
	_spill += dt * p.speed * (1.5 if calm else 7.0)
	while _spill >= 1.0:
		_spill -= 1.0
		var a := rng.randf() * TAU
		var out := side * cos(a) + up * sin(a)
		play.spark(p.pos - f * rng.randf() * p.speed * dt + out * rng.randf_range(0.15, 0.95), -f * rng.randf_range(0.0, 1.2) + out * rng.randf_range(0.2, 1.3) + side * hard * 2.2,
			[Color(1.0, 0.78, 0.42), Color(1.0, 0.45, 0.62), Color(0.72, 0.62, 1.0), Color(0.75, 0.92, 1.0)][rng.randi() % 4], pow(rng.randf(), 2.0) * 0.40 + 0.13, rng.randf_range(2.0, 4.6), 0.22)
	# curls roll off to both sides; in a turn they come thicker, grow bigger and fly outward
	_roll += p.speed * dt * (1.0 + 1.4 * absf(hard)) * (0.3 if calm else 1.0)
	if _roll > 3.0:
		_roll = 0.0
		_roll_side = -_roll_side
		var a := rng.randf_range(-0.9, 0.9) + (0.0 if _roll_side > 0.0 else PI)
		var out := side * cos(a) + up * sin(a)
		play.curl(p.pos - f * 0.8 + out * 0.5, out * rng.randf_range(0.7, 1.7) + side * hard * 2.6, [Color(1.0, 0.70, 0.30), Color(1.0, 0.36, 0.55), Color(0.56, 0.40, 1.0), Color(0.24, 0.80, 0.86)][rng.randi() % 4],
			rng.randf_range(0.65, 1.35) * (1.0 + 0.5 * absf(hard)), trail_life * rng.randf_range(1.0, 1.35), (0.0 if _roll_side > 0.0 else 0.5) + rng.randf_range(-0.12, 0.12), _roll_side, 0.8)
	# a sharp turn throws off a little spiral
	_whirl_rest = maxf(_whirl_rest - dt, 0.0)
	if absf(p.turn_vel) > 0.62 and _whirl_rest <= 0.0 and not calm:
		_whirl_rest = 2.2
		_whirl = 0.75
		_whirl_side = signf(p.turn_vel)
		_whirl_a = 0.0
		play.seen.spiral += 1
		for q in 4:
			place.ear.pluck_later(play.pitch(7 + q), 0.09 * q, 0.22, p.pos)
	if _whirl > 0.0:
		_whirl -= dt
		_spin += dt * 64.0
		while _spin >= 1.0:
			_spin -= 1.0
			_whirl_a += 0.42 * _whirl_side
			var out := side * cos(_whirl_a) + up * sin(_whirl_a)
			play.spark(p.pos + out * 0.8, out * lerpf(4.6, 1.6, _whirl / 0.75) - f * 0.6, [Color(1.0, 0.80, 0.45), Color(1.0, 0.5, 0.7)][int(absf(_whirl_a) / PI) % 2], 0.30, 3.2, 0.06, 1.2)


func light(_p: Dictionary, _night: float) -> void:
	var bird: ShaderMaterial = place.star_bird_mat
	bird.set_shader_parameter("clock", m.clock)
	bird.set_shader_parameter("sun_dir", place.World.SUN_DIR)
	bird.set_shader_parameter("waves", m.bird_mat.get_shader_parameter("waves"))
	bird.set_shader_parameter("near_fade", m.bird_mat.get_shader_parameter("near_fade"))
	for mat in [bird, streak_mat, line_mat, node_mat, ribbon_mat, swirl_mat, star_mat, corona_mat, hero_mat, halo_mat]:
		mat.set_shader_parameter("glow_scale", place.glow)


# ---------------------------------------------------------------- after the flock has moved

func after_flock() -> void:
	_tick += 1
	_streaks()
	if _tick % 2 == 0:
		_constellations()
	if kind == Pilot.STAR and _call_t > 0.0:
		_steer_birds(0)
	elif kind == Pilot.ASTEROID:
		_steer_birds(1)
	elif kind == Pilot.SURPRISE:
		_steer_birds(2)


func _streaks() -> void:
	var f: Flock = m.flock
	var src := f.buf
	var out := streak_buf
	streak_buf = PackedFloat32Array()
	var k := mini(STREAKS, f.n)
	var hop := f.n / k
	for i in k:
		var a := i * hop * 16
		var b := i * 16
		out[b + 3] = src[a + 3]; out[b + 7] = src[a + 7]; out[b + 11] = src[a + 11]
		out[b + 12] = src[a + 12]; out[b + 13] = src[a + 13]; out[b + 14] = src[a + 14]; out[b + 15] = src[a + 15]
	streak_buf = out
	streak_mm.visible_instance_count = k
	streak_mat.set_shader_parameter("hop", float(hop))
	RenderingServer.multimesh_set_buffer(streak_mm.get_rid(), streak_buf)


# Birds that are near each other are joined by thin lines of light, at most three to a bird.
# A line never blinks: it grows and fades over a third of a second.
func _constellations() -> void:
	_since = 0.0
	var f: Flock = m.flock
	var hop := maxi(1, f.n / POINTS)
	if hop != _stride:
		_stride = hop
		links.clear()
	var pts := PackedVector3Array()
	var vel := PackedVector3Array()
	var own := PackedByteArray()  # 1 for you, 2 for the fourth one's own stars, 3 for birds asleep
	for k in POINTS:
		var i := mini(k * hop, f.n - 1)
		pts.append(place.flight.sky * Vector3(f.px[i], f.py[i], f.pz[i]))
		vel.append(place.flight.sky.basis * Vector3(f.vx[i], f.vy[i], f.vz[i]))
		own.append(3 if f.landed[i] == 1 or i == f.ctrl else 0)
	var p: RefCounted = m.pilot
	if kind == Pilot.BIRD:
		pts.append(p.pos)
		vel.append(p.vel)
		own.append(1)
	elif kind == Pilot.SURPRISE:
		for q: Vector3 in fourth.constellation_points():
			pts.append(q)
			vel.append(p.vel)
			own.append(2)
	var count := pts.size()
	var used := PackedByteArray()
	used.resize(count)
	var found := []
	for i in count:
		if own[i] == 3:
			continue
		var a := pts[i]
		for j in range(i + 1, count):
			var o := own[j]
			if o == 3 or (o == 2 and own[i] == 2):
				continue
			var d2 := a.distance_squared_to(pts[j])
			if d2 > 12.25 and d2 < (324.0 if o == 2 else 182.25):
				found.append([d2, i, j])
	found.sort_custom(func(x, y): return x[0] < y[0])
	var wanted := {}
	for e in found:
		var i: int = e[1]
		var j: int = e[2]
		if used[i] >= 3 or used[j] >= (2 if own[j] == 2 else 3):
			continue
		used[i] += 1
		used[j] += 1
		wanted[i * 256 + j] = true
		if wanted.size() >= LINKS:
			break
	for key in wanted:
		if links.size() < LINKS or links.has(key):
			links[key] = minf(float(links.get(key, 0.0)) + 0.2, 1.0)
	for key in links.keys():
		if not wanted.has(key):
			links[key] -= 0.2
			if links[key] <= 0.0 or key % 256 >= count:
				links.erase(key)
	var lb := line_buf
	line_buf = PackedFloat32Array()
	var nb := node_buf
	node_buf = PackedFloat32Array()
	var corner := {}
	var n := 0
	near_lines = 0
	var strong: float = 0.65 * float(m.pal_b.get("lines", 1.0))
	for key in links:
		var i: int = key / 256
		var j: int = key % 256
		var a := pts[i]
		var way := pts[j] - a
		var d := way.length()
		var far := REACH_FAR if own[j] == 2 else REACH
		var k: float = smoothstep(far * 1.12, far * 0.6, d) * smoothstep(2.5, 4.5, d) * float(links[key]) * strong
		var v := (vel[i] + vel[j]) * 0.5
		var b := n * 16
		lb[b] = way.x; lb[b + 1] = v.x; lb[b + 2] = 0.0; lb[b + 3] = a.x
		lb[b + 4] = way.y; lb[b + 5] = v.y; lb[b + 6] = 0.0; lb[b + 7] = a.y
		lb[b + 8] = way.z; lb[b + 9] = v.z; lb[b + 10] = 1.0; lb[b + 11] = a.z
		if own[j] == 2:
			lb[b + 12] = 0.262; lb[b + 13] = 0.791; lb[b + 14] = 1.0
		else:
			lb[b + 12] = 1.0; lb[b + 13] = 0.838; lb[b + 14] = 0.539
		lb[b + 15] = k
		n += 1
		corner[i] = maxf(corner.get(i, 0.0), k)
		corner[j] = maxf(corner.get(j, 0.0), k)
		if kind == Pilot.BIRD and a.distance_squared_to(p.pos) < 900.0:
			near_lines += 1
	line_count = n
	line_buf = lb
	line_mm.visible_instance_count = n
	RenderingServer.multimesh_set_buffer(line_mm.get_rid(), line_buf)
	n = 0
	for i in corner:
		if n >= NODES:
			break
		var b := n * 16
		var a := pts[i]
		var v := vel[i]
		var size := 0.45 if own[i] != 2 else 0.3
		nb[b] = size; nb[b + 1] = v.x; nb[b + 2] = 0.0; nb[b + 3] = a.x
		nb[b + 4] = 0.0; nb[b + 5] = v.y; nb[b + 6] = 0.0; nb[b + 7] = a.y
		nb[b + 8] = 0.0; nb[b + 9] = v.z; nb[b + 10] = size; nb[b + 11] = a.z
		nb[b + 12] = 1.0; nb[b + 13] = 0.95; nb[b + 14] = 0.85; nb[b + 15] = minf(float(corner[i]) * 1.5, 1.0)
		n += 1
	node_buf = nb
	node_mm.visible_instance_count = n
	RenderingServer.multimesh_set_buffer(node_mm.get_rid(), node_buf)


# How the birds answer you: they gather round the star when it calls, part before the asteroid,
# and keep the fourth one company. One bird in three is looked at each time, so it stays light.
func _steer_birds(how: int) -> void:
	var f: Flock = m.flock
	var p: RefCounted = m.pilot
	var guide := {}
	var line: PackedVector3Array
	if how == 2:
		guide = fourth.flock_guide()
		line = place.flight.sky.inverse() * (guide.points as PackedVector3Array)
	var px := f.px
	var py := f.py
	var pz := f.pz
	var vx := f.vx
	f.vx = PackedFloat32Array()
	var vy := f.vy
	f.vy = PackedFloat32Array()
	var vz := f.vz
	f.vz = PackedFloat32Array()
	var landed := f.landed
	var at: Vector3 = place.flight.sky.inverse()*p.pos
	var go: Vector3 = p.vel*place.flight.sky.basis
	var dt := 3.0 / 30.0
	var reach := [40.0, 12.0 + 1.8, 0.0][how] as float
	var wide := reach
	if how == 2:
		wide = float(guide.radius) + 30.0
	_herd = (_herd + 1) % 3
	var i := _herd
	var nn := f.n
	while i < nn:
		var x := px[i] - at.x
		if x < wide and x > -wide and landed[i] == 0:
			var z := pz[i] - at.z
			if z < wide and z > -wide:
				var y := py[i] - at.y
				var d := sqrt(x * x + y * y + z * z) + 0.01
				if how == 0 and d < reach:
					# a wide, easy circle about nine metres out
					var k := (1.0 - d / reach) * 2.2 * dt
					var pull := (d - 9.0) * 0.55 / d
					vx[i] += (-x * pull - z / d * 8.0 + go.x - vx[i]) * k
					vy[i] += (-y * pull + go.y - vy[i]) * k
					vz[i] += (-z * pull + x / d * 8.0 + go.z - vz[i]) * k
				elif how == 1 and d < reach:
					var k := (1.0 - d / reach) * 34.0 * dt / d
					vx[i] += x * k
					vy[i] += y * k * 0.7
					vz[i] += z * k
				elif how == 2:
					var best := 1e9
					var bx := 0.0
					var by := 0.0
					var bz := 0.0
					for q in line:
						var qx := q.x - px[i]
						var qy := q.y - py[i]
						var qz := q.z - pz[i]
						var qd := qx * qx + qy * qy + qz * qz
						if qd < best:
							best = qd
							bx = qx; by = qy; bz = qz
					var near: float = guide.radius
					if best < near * near:
						best = sqrt(best) + 0.01
						var k: float = float(guide.pull) * (1.0 - best / near) * dt
						var draw := clampf((best - 3.0) * 0.5, -1.5, 3.0) / best
						vx[i] += (bx * draw + (go.x - vx[i]) * 0.5) * k
						vy[i] += (by * draw + (go.y - vy[i]) * 0.5) * k
						vz[i] += (bz * draw + (go.z - vz[i]) * 0.5) * k
		i += 3
	f.vx = vx
	f.vy = vy
	f.vz = vz
