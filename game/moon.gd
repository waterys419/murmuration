extends Node
## The ringed moon: a quiet place far above the marsh, with a blue Earth always in the north.
## It builds the place, keeps its light, its comets, its loose rocks and its small secrets, and
## looks after everyone you can fly as there. The other places never call into this file;
## everything it changes about the world is put back when you leave.

var flight := preload("res://moon_flight.gd").new()
const World := preload("res://moon_world.gd")
const Actors := preload("res://moon_actors.gd")
const Ear := preload("res://moon_sound.gd")
const Play := preload("res://moon_play.gd")
const Pilot := preload("res://pilot.gd")
const MOON := "the ringed moon"
const ROOST := World.ROOST
const LABELS := {"golden hour": "amber rings", "blue dusk": "aurora tide", "storm coming": "rose nebula", "first snow": "still starlight"}
# The first lines are what every place has. The rest are the moon's own: the sun's strength and colour,
# a breath of colour in the sky, how strong the clouds, the curtains, the stars and the lines between
# birds are, and which colour the clouds lean to, and how far.
const BASE := {
	"zenith": Color(0.012, 0.02, 0.063), "mid": Color(0.027, 0.043, 0.118), "horizon": Color(0.03, 0.045, 0.12),
	"sun": Color(1.0, 0.96, 0.88), "cloud_lit": Color(0.1, 0.1, 0.16), "cloud_dark": Color(0.02, 0.02, 0.05),
	"cover": 0.0, "elev": 18.0, "az": 118.0, "glow": 0.0, "fog": 0.0, "deep": Color(0.01, 0.012, 0.02),
	"light": 0.0, "wind": 0.1, "snow": false, "storm": false, "bird": Color(0.03, 0.03, 0.05),
	"shine": 1.35, "tint": Color(0, 0, 0), "nebula": 1.0, "aurora": 0.75, "stars": 1.0, "lines": 1.0,
	"lean": Color(1.0, 0.68, 0.3), "leaning": 0.0,
}
const MOODS := {
	"golden hour": {"sun": Color(1.0, 0.90, 0.72), "shine": 1.35, "tint": Color(0.10, 0.055, 0.025), "nebula": 1.1, "lean": Color(1.0, 0.7, 0.34), "leaning": 0.38, "aurora": 0.75},
	"blue dusk": {"zenith": Color(0.014, 0.018, 0.08), "mid": Color(0.02, 0.05, 0.13), "sun": Color(0.86, 0.93, 1.0), "shine": 0.95,
		"tint": Color(0.01, 0.075, 0.085), "nebula": 1.1, "lean": Color(0.16, 0.88, 0.80), "leaning": 0.62, "aurora": 1.35},
	"storm coming": {"mid": Color(0.05, 0.03, 0.11), "sun": Color(1.0, 0.86, 0.88), "shine": 1.05, "tint": Color(0.12, 0.03, 0.075), "nebula": 1.3,
		"lean": Color(1.0, 0.45, 0.66), "leaning": 0.62, "aurora": 0.7},
	"first snow": {"zenith": Color(0.008, 0.012, 0.045), "mid": Color(0.016, 0.026, 0.08), "sun": Color(0.95, 0.97, 1.0), "shine": 1.1,
		"tint": Color(0.005, 0.01, 0.03), "nebula": 0.55, "lean": Color(0.5, 0.66, 1.0), "leaning": 0.55, "aurora": 0.45, "stars": 1.35, "lines": 1.2},
}
# Later on, the sky settles a little deeper. It never goes black, and the sun does not set.
const NIGHT := {
	"zenith": Color(0.006, 0.01, 0.035), "mid": Color(0.014, 0.022, 0.07), "horizon": Color(0.02, 0.03, 0.09),
	"sun": Color(0.80, 0.86, 1.0), "cloud_lit": Color(0.08, 0.08, 0.13), "cloud_dark": Color(0.02, 0.02, 0.05),
	"deep": Color(0.01, 0.012, 0.02), "bird": Color(0.02, 0.02, 0.03),
}
const HINTS := {
	Pilot.BIRD: ["A and D turn, W and S climb or descend.   Shift faster, Ctrl slower, Space flaps.   L land / take off.   Right drag looks around.   Esc to stop.",
		"Left stick steers, right stick looks around, click it to centre.   RT faster, LT slower, A flaps up.   X land / take off.   B to stop flying."],
	Pilot.STAR: ["A and D turn, W and S climb or descend.   Shift faster, Ctrl slower, Space shines.   L land / take off.   Right drag looks around.   Esc to stop.",
		"Left stick steers, right stick looks around, click it to centre.   RT faster, LT slower, A shines.   X land / take off.   B to stop flying."],
	Pilot.ICE_COMET: ["A and D turn, W and S climb or descend.   Shift faster, Ctrl slower, Space pushes.   L land / take off.   Right drag looks around.   Esc to stop.",
		"Left stick steers, right stick looks around, click it to centre.   RT faster, LT slower, A pushes.   X land / take off.   B to stop flying."],
	Pilot.SURPRISE: ["A and D turn, W and S climb or descend.   Shift faster, Ctrl slower, Space pulses.   L land / take off.   Right drag looks around.   Esc to stop.",
		"Left stick steers, right stick looks around, click it to centre.   RT faster, LT slower, A pulses.   X land / take off.   B to stop flying."],
}
const COMETS := [[128.0, 50.0, 9.5, 0.4], [165.0, 62.0, 11.0, 2.6], [192.0, 40.0, 8.2, 4.7], [98.0, -312.0, 8.5, 2.2], [166.0, -265.0, 10.0, 5.3]]  # how far out, how high, how fast, where it starts
const TAIL := 16
const SONG := [5, 6, 7, 8, 9, 10, 11]  # the seven round the middle crater, as notes of moon_play.gd

var m: Node3D
var here := false
var world: RefCounted
var root := Node3D.new()
var cap_surface: MeshInstance3D
var actors: Node3D
var ear: Node
var play: Node3D
var sky_mat := ShaderMaterial.new()
var land_mat := ShaderMaterial.new()
var earth_mat := ShaderMaterial.new()
var ring_mat := ShaderMaterial.new()
var boulder_mat := ShaderMaterial.new()
var sheet_mat := ShaderMaterial.new()
var nebula_mat := ShaderMaterial.new()
var crystal_mat := ShaderMaterial.new()
var aurora_mat := ShaderMaterial.new()
var points_mat := ShaderMaterial.new()
var wreck_mat := ShaderMaterial.new()
var star_bird_mat := ShaderMaterial.new()
var lit: Array[ShaderMaterial] = []  # everything that shares the moon's own light
var earth: MeshInstance3D
var dust: GPUParticles3D
var ground: RefCounted
var clock := 0.0
var drift := 0.0  # the slow clock of the clouds and curtains
var glow := 1.0
var _kept := {}

# the loose boulders
var stone_mm: MultiMesh
var stone_at := PackedVector3Array()
var stone_vel := PackedVector3Array()
var stone_spin := PackedVector3Array()
var stone_turn: Array[Quaternion] = []
var stone_warm := PackedFloat32Array()
var stone_lit := PackedFloat32Array()  # how brightly each glows while it sings
var bumps := 0  # for the self test
var _stone_calm := 0.0

# comets
var comets: Array[Node3D] = []
var comet_mats: Array[ShaderMaterial] = []
var comet_a := PackedFloat32Array()
var comet_wish := PackedFloat32Array()
var wishes := 0

# secrets
var sing := PackedFloat32Array()
var song_at := -1
var _song_t := 0.0
var _hover := 0.0
var _song_rest := 0.0
var lamp := PackedFloat32Array()
var lamp_t := 0.0
var _lamps := [0.0, 0.0, 0.0, 0.0]
var trail: Array[Vector4] = []
var _trail_i := 0
var _trail_last := Vector3.INF
var _cells := {}  # the round solid things, by where they are


func label(preset: String) -> String:
	return LABELS.get(preset, preset)


func palette(preset: String) -> Dictionary:
	var p: Dictionary = BASE.duplicate()
	p.merge(MOODS[preset], true)
	return p


func hint(kind: int, pad: bool) -> String:
	return HINTS[kind][1 if pad else 0]


func still() -> bool:
	return m.calm.less_motion


# ---------------------------------------------------------------- building

func build(main: Node3D) -> void:
	m = main
	world = World.new()
	world.build()
	root.name = "RingedMoon"
	root.visible = false
	m.add_child(root)
	sky_mat.shader = preload("res://shaders/moon_sky.gdshader")
	land_mat.shader = preload("res://shaders/moon_surface.gdshader")
	earth_mat.shader = preload("res://shaders/moon_earth.gdshader")
	ring_mat.shader = preload("res://shaders/moon_ring_rock.gdshader")
	boulder_mat.shader = ring_mat.shader
	boulder_mat.set_shader_parameter("crust", 1.0)
	sheet_mat.shader = preload("res://shaders/moon_sheet.gdshader")
	nebula_mat.shader = preload("res://shaders/moon_nebula.gdshader")
	crystal_mat.shader = preload("res://shaders/moon_crystal.gdshader")
	aurora_mat.shader = preload("res://shaders/moon_aurora.gdshader")
	points_mat.shader = preload("res://shaders/moon_points.gdshader")
	wreck_mat.shader = preload("res://shaders/moon_wreck.gdshader")
	lit = [land_mat, earth_mat, ring_mat, boulder_mat, sheet_mat, nebula_mat, crystal_mat, aurora_mat, wreck_mat]
	land_mat.set_shader_parameter("relief", world.relief_tex)
	land_mat.set_shader_parameter("craters",world.impacts.atlas)
	_show(world.moon_mesh, land_mat)
	world.far = preload("res://moon_far.gd").new()
	root.add_child(world.far)
	world.far.build(world)
	world.far.dress(land_mat, crystal_mat)
	var ball := SphereMesh.new()
	ball.radius = World.EARTH_R
	ball.height = World.EARTH_R * 2.0
	ball.radial_segments = 96
	ball.rings = 48
	earth = _show(ball, earth_mat)
	earth.position = World.EARTH
	for mm: MultiMesh in world.ice_mm + world.rock_mm:
		_show_many(mm, ring_mat)
	for mm: MultiMesh in world.crystal_mm:
		_show_many(mm, crystal_mat)
	_show(world.wreck_mesh, wreck_mat)
	_show(world.sheet_mesh, sheet_mat)
	_show(world.aurora_mesh, aurora_mat)
	_show_many(world.nebula_mm, nebula_mat)
	_show_many(world.star_mm, points_mat)
	# light on light: the flat veil first, then the curtains, the clouds and the points
	sheet_mat.render_priority = -3
	aurora_mat.render_priority = -2
	nebula_mat.render_priority = -1
	points_mat.render_priority = 1
	# A broken train of loose stones on the lee side, away from the ridges.
	for k in 14:
		var a := k*2.399963
		var n := Vector3(cos(a),-0.24-0.17*(k%6),sin(a)).normalized()
		world.boulders.append([flight.CENTER+n*(194+5*(k%3)),1.4+0.42*(k%4),n])
	_stones()
	_comets()
	_dust()
	sing.resize(8)
	lamp.resize(4)
	wreck_mat.set_shader_parameter("lamp_at", world.lanterns[0])
	for k in 8:
		trail.append(Vector4(0, -1000, 0, -1000))
	_push_trail()
	for s in world.far.solids():
		world.solids.append([world.far.point(s), s[2]])
	for s in world.solids:
		var key := _cell(s[0])
		if not _cells.has(key):
			_cells[key] = []
		_cells[key].append(s)
	ground = world.build_ground()
	flight.cap = ground.landing_mesh
	flight.far_side = world.far
	flight.crest = world.far.crest
	for vertex: Vector3 in world.moon_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		flight.crest = maxf(flight.crest,vertex.distance_to(flight.CENTER))
	flight.obstacles = world.solids
	flight.loose = stone_at
	flight.sizes = world.boulders
	m.grounds[MOON] = ground
	ear = Ear.new()
	add_child(ear)
	ear.build(self)
	world.far.cap_mesh = ground.landing_mesh
	play = Play.new()
	root.add_child(play)
	play.build(self)
	actors = Actors.new()
	root.add_child(actors)
	actors.build(self)


func _show(mesh: Mesh, mat: Material, parent: Node3D = root) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mesh == world.moon_mesh: cap_surface = mi
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _show_many(mm: MultiMesh, mat: Material, parent: Node3D = root) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _stones() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 36
	stone_mm = MultiMesh.new()
	stone_mm.transform_format = MultiMesh.TRANSFORM_3D
	stone_mm.use_custom_data = true
	stone_mm.mesh = world.rock_shape
	stone_mm.instance_count = world.boulders.size()
	stone_mm.custom_aabb = AABB(Vector3(-300, -425, -300), Vector3(600, 580, 600))
	for b in world.boulders:
		stone_at.append(b[0])
		stone_vel.append(Vector3.ZERO)
		stone_spin.append(Vector3.ZERO)
		stone_turn.append(Quaternion(b[2], r.randf() * TAU))
		stone_warm.append(0.0)
		stone_lit.append(0.0)
	_write_stones(r)
	_show_many(stone_mm, boulder_mat)


func _write_stones(r: RandomNumberGenerator = null) -> void:
	for i in stone_at.size():
		stone_mm.set_instance_transform(i, Transform3D(Basis(stone_turn[i]).scaled(Vector3.ONE * float(world.boulders[i][1])), stone_at[i]))
		_paint_stone(i)


# r says which colour its note has, as a number below nothing; a is the glow of its seams, with ten
# whole steps for each tenth of the glow it sings with.
func _paint_stone(i: int) -> void:
	var note: int = play.singers[world.crystals.size() + i].note % 5 if play else 0
	stone_mm.set_instance_custom_data(i, Color(-1.0 - note, i / 36.0, fposmod(i * 0.618, 1.0), roundf(stone_lit[i] * 100.0) + clampf(stone_warm[i], 0.0, 1.0) * 0.99))


func sing_stone(i: int, lit_now: float) -> void:
	if stone_lit[i] != lit_now:
		stone_lit[i] = lit_now
		_paint_stone(i)


func _comets() -> void:
	var head := SphereMesh.new()
	head.radius = 0.85
	head.height = 1.7
	head.radial_segments = 16
	head.rings = 8
	# a flat ribbon in its own numbers: the shader bends it back along the way the comet came
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for q in TAIL:
		for k: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			v.append(Vector3.ZERO)
			uv.append(Vector2((q + k.x) / TAIL, k.y))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	var tail := ArrayMesh.new()
	tail.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	tail.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 20, 80))
	for c in COMETS:
		var node := Node3D.new()
		root.add_child(node)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/moon_comet.gdshader")
		mat.set_shader_parameter("orbit", c[0])
		var core := ShaderMaterial.new()
		core.shader = mat.shader
		core.set_shader_parameter("core", 1.0)
		_show(head, core, node)
		_show(tail, mat, node)
		comets.append(node)
		comet_mats.append(mat)
		comet_mats.append(core)
		comet_a.append(c[3])
		comet_wish.append(0.0)


func _dust() -> void:
	dust = GPUParticles3D.new()
	dust.amount = 1200
	dust.lifetime = 24.0
	dust.preprocess = 24.0
	dust.fixed_fps = 30
	dust.visibility_aabb = AABB(Vector3(-280, 0, -280), Vector3(560, 110, 560))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_height = 46.0
	pm.emission_ring_radius = 255.0
	pm.emission_ring_inner_radius = 148.0
	pm.emission_shape_offset = Vector3(0, 48, 0)
	pm.gravity = Vector3.ZERO
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.35
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	var kinds := Gradient.new()
	kinds.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	kinds.offsets = PackedFloat32Array([0.0, 0.5, 0.78])
	kinds.colors = PackedColorArray([Color("dff7ff"), Color("ffe29a"), Color("ffb3e0")])
	var kt := GradientTexture1D.new()
	kt.gradient = kinds
	pm.color_initial_ramp = kt
	dust.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 0.75)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/moon_dust.gdshader")
	mat.render_priority = 2
	q.material = mat
	dust.draw_pass_1 = q
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.emitting = false
	root.add_child(dust)


# ---------------------------------------------------------------- arriving and leaving

func arrive() -> void:
	here = true
	flight.frame = Basis.IDENTITY
	m.pilot.globe = flight
	root.visible = true
	dust.emitting = true
	var env: Environment = m.env
	for key in ["fog_enabled", "tonemap_exposure", "glow_intensity", "glow_bloom", "glow_hdr_threshold", "ambient_light_energy", "adjustment_contrast"]:
		_kept[key] = env.get(key)
	_kept["lift"] = m.flock.lift
	_kept["floor"] = m.flock.floor_h
	_kept["dist"] = m.dist
	_kept["cam_h"] = m.cam_h
	_kept["yaw"] = m.yaw
	env.sky.sky_material = sky_mat
	env.fog_enabled = false
	env.tonemap_exposure = 1.02
	env.glow_hdr_threshold = 0.92
	env.adjustment_contrast = 1.0
	m.sun.shadow_enabled = false
	m.flock_inst.material_override = star_bird_mat
	m.flock.lift = 36.0
	m.flock.floor_h = 12.0
	m.flock.perch_at = _beds()
	m.dist = 115.0
	m.cam_h = 44.0
	m.yaw = 0.0  # looking north, to the Earth
	m.focus = Vector3(0, 56, 0)
	m.pitch = 0.0
	m.sound.hush = true
	ear.enter(true)
	play.enter(true)
	actors.enter(true)
	settle()


# Everything back as it was, before the next place puts its own things up.
func leave() -> void:
	if not here:
		return
	here = false
	flight.reset_sky(m)
	m.pilot.globe = null
	root.visible = false
	dust.emitting = false
	var env: Environment = m.env
	for key in ["fog_enabled", "tonemap_exposure", "glow_intensity", "glow_bloom", "glow_hdr_threshold", "ambient_light_energy", "adjustment_contrast"]:
		env.set(key, _kept[key])
	env.sky.sky_material = m.sky_mat
	m.flock_inst.material_override = m.bird_mat
	m.flock.lift = _kept.lift
	m.flock.floor_h = _kept.floor
	m.flock.perch_at = PackedVector3Array()
	m.dist = _kept.dist
	m.cam_h = _kept.cam_h
	m.yaw = _kept.yaw
	m.sound.hush = false
	m.pilot.gentle = {}
	m.pilot.push = 0.0
	ear.enter(false)
	play.enter(false)
	world.far.reset()
	actors.enter(false)


# The two switches of its own.
func settle() -> void:
	glow = 0.45 if m.moon_less_glow else 1.0
	dust.amount_ratio = 0.25 if m.moon_less_dust else 1.0
	if here:
		m.env.glow_intensity = 0.22 if m.moon_less_glow else 0.65
		m.env.glow_bloom = 0.01 if m.moon_less_glow else 0.06


# Where the birds sleep: here and there among the crystals round the middle crater.
var _bed := PackedVector3Array()

func _beds() -> PackedVector3Array:
	if _bed.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = 7
		for k in 420:
			var s: Array = world.singers[k % 7]
			var c: Vector3 = s[0]
			_bed.append(Vector3(c.x + r.randfn() * 0.8, clampf(c.y + r.randfn() * 2.0, 22.4, 29.0), c.z + r.randfn() * 0.8))
	return _bed


# ---------------------------------------------------------------- the watching camera

func orbit() -> float:
	return 0.0 if still() else 0.015


func keep_camera(flat: Vector3) -> Vector3:
	return flat.limit_length(185.0)


# ---------------------------------------------------------------- every frame

func step(dt: float) -> void:
	if not here:
		return
	# Cull the old cap only if even its highest peak is behind a
	# conservative inner sphere. Keep the rim and rings independent.
	var eye: Vector3 = m.cam.global_position-flight.CENTER
	var horizon := acos(145.0/maxf(145,eye.length()))+acos(145.0/flight.crest)
	cap_surface.visible = eye.normalized().y >= cos(minf(PI,horizon+asin(World.CAP_R/World.MOON_R)+0.01))
	clock += dt
	drift += dt * (0.0 if still() else 1.0)
	_move_comets(dt)
	_move_stones(dt)
	_secrets(dt)
	actors.step(dt)
	play.step(dt)
	world.far.step(self, dt)
	ear.step(dt)


func after_flock() -> void:
	if here:
		actors.after_flock()


func _move_comets(dt: float) -> void:
	var k := 0.3 if still() else 1.0
	var who: Vector3 = m.pilot.pos if m.pilot.mode != Pilot.NONE else Vector3.INF
	for i in comets.size():
		var c: Array = COMETS[i]
		comet_a[i] = fposmod(comet_a[i] + dt * k * float(c[2]) / float(c[0]), TAU)
		comets[i].position = comet_spot(i, comet_a[i])
		comet_wish[i] = maxf(comet_wish[i] - dt, 0.0)
		if comet_wish[i] <= 0.0 and who.is_finite() and who.distance_to(comets[i].position) < 18.0:
			comet_wish[i] = 8.0
			wishes += 1
			ear.note(play.pitch(11), 1.0, comets[i].position)
			play.note_up(comets[i].position, 11, 1.0)
		var on := smoothstep(0.0, 1.5, comet_wish[i]) * smoothstep(8.0, 7.2, comet_wish[i])
		for q in 2:
			comet_mats[i * 2 + q].set_shader_parameter("angle", comet_a[i])
			comet_mats[i * 2 + q].set_shader_parameter("wish", on)
			comet_mats[i * 2 + q].set_shader_parameter("glow_scale", glow)


# Not quite a circle: a little longer from north to south than from east to west.
func comet_spot(i: int, a: float) -> Vector3:
	var c: Array = COMETS[i]
	return Vector3(cos(a) * float(c[0]) * 0.94, float(c[1]), sin(a) * float(c[0]) * 1.06)


# The loose boulders: whoever flies the ice comet knocks them on, and each finds its own way home.
func _move_stones(dt: float) -> void:
	var p: RefCounted = m.pilot
	var heavy: bool = p.mode == Pilot.ICE_COMET
	var busy := _stone_calm > 0.0
	_stone_calm = maxf(_stone_calm - dt, 0.0)
	if heavy:
		for i in stone_at.size():
			var to := stone_at[i] - (p.pos as Vector3)
			var room: float = 1.8 + float(world.boulders[i][1])
			var d := to.length()
			if d >= room or d < 0.001:
				continue
			var n := to / d
			stone_at[i] += n * (room - d)
			var hit := maxf(((p.vel as Vector3) - stone_vel[i]).dot(n), 0.0)
			if stone_vel[i].dot(n) < 2.5:
				stone_vel[i] += n * maxf(hit, 4.0) * 1.35
				stone_spin[i] = (n.cross(Vector3.UP) + Vector3(0.1, 0.2, 0.0)).normalized() * 0.45
				stone_warm[i] = 1.0
				p.speed *= 0.88  # it slows you a little, and never jerks
				bumps += 1
				actors.bumped(p.pos + n * 1.8, float(world.boulders[i][1]))
				play.bumped(i)
			busy = true
			_stone_calm = 30.0
	if not busy:
		return
	var decay := pow(0.88, dt * 6.0)
	for i in stone_at.size():
		var home: Vector3 = world.boulders[i][0]
		var off := home - stone_at[i]
		if off.length_squared() < 0.0001 and stone_vel[i].length_squared() < 0.0001 and stone_warm[i] <= 0.0:
			continue
		stone_vel[i] = (stone_vel[i] + off * 0.18 * dt) * decay
		if stone_vel[i].length_squared() < 1.0:
			# nearly still: ease the rest of the way home
			stone_vel[i] += off.limit_length(1.6) * 0.5 * dt
		stone_at[i] += stone_vel[i] * dt
		var up := (stone_at[i]-flight.CENTER).normalized()
		var depth: float = world.boulders[i][1]-flight.clearance(stone_at[i])
		if depth > 0:
			stone_at[i] += up*depth
			stone_vel[i] = stone_vel[i].slide(up)
		stone_spin[i] *= exp(-dt * 0.75)
		if stone_spin[i].length() > 0.001:
			stone_turn[i] = (Quaternion(stone_spin[i].normalized(), stone_spin[i].length() * dt) * stone_turn[i]).normalized()
		stone_warm[i] = maxf(stone_warm[i] - dt * 0.45, 0.0)
	_write_stones()


# ---------------------------------------------------------------- the small secrets

func _secrets(dt: float) -> void:
	var p: RefCounted = m.pilot
	var flying: bool = p.mode != Pilot.NONE
	# the singing crater: stay quietly over the middle, and the crystals light up one after the other
	_song_rest = maxf(_song_rest - dt, 0.0)
	var over: bool = flying and Vector2(p.pos.x, p.pos.z).length() < 18.0 and p.pos.y > 0 and p.pos.y < 32.0 and p.speed < 12.0
	_hover = _hover + dt if over else maxf(_hover - dt * 2.0, 0.0)
	if song_at < 0 and _hover >= 3.0 and _song_rest <= 0.0:
		song_at = 0
		_song_t = 0.0
		_song_rest = 25.0
	if song_at >= 0:
		_song_t -= dt
		if _song_t <= 0.0:
			if song_at < 7:
				sing[song_at + 1] = 1.0
				ear.note(play.pitch(SONG[song_at]), 1.0, world.singers[song_at][0])
				play.note_up(world.singers[song_at][0] + Vector3.UP * float(world.singers[song_at][1]) * 0.5, SONG[song_at])
				song_at += 1
				_song_t = 0.45
			else:
				song_at = -1
	var sum := 0.0
	for k in range(1, 8):
		sing[k] = maxf(sing[k] - dt * 0.12, 0.0)
		sum += sing[k]
	crystal_mat.set_shader_parameter("sing", sing)
	var asleep := float(m.flock.landed_count) / maxf(m.flock.n, 1.0)
	crystal_mat.set_shader_parameter("nest", asleep)
	land_mat.set_shader_parameter("crystal_glow", minf(sum / 7.0 * 1.4 + asleep * 0.5, 1.4))
	# the sleeping wreck: a star that comes close wakes its lamp
	if p.mode == Pilot.STAR:
		var d: float = p.pos.distance_to(world.lanterns[0])
		if lamp_t <= 0.0 and (d < 22.0 or (d < 40.0 and actors.flare > 0.3)):
			lamp_t = 18.0
			ear.note(play.pitch(7), 0.9, world.lanterns[0])
			actors.motes(world.lanterns[0])
	lamp_t = maxf(lamp_t - dt, 0.0)
	lamp[1] = move_toward(lamp[1], smoothstep(0.0, 2.0, lamp_t), dt * 0.8)
	for k in [2, 3]:  # the other two wake for anybody
		_lamps[k] = maxf(_lamps[k] - dt, 0.0)
		lamp[k] = move_toward(lamp[k], smoothstep(0.0, 2.0, _lamps[k]), dt * 0.8)
	wreck_mat.set_shader_parameter("lamp", lamp)


func wake_lamp(k: int) -> void:
	if k > 0:
		_lamps[k + 1] = 14.0


# Where the fourth one passed, for a while. See moon_wake.gdshaderinc.
func mark(at: Vector3) -> void:
	if _trail_last.is_finite() and _trail_last.distance_to(at) < 10.0:
		return
	_trail_last = at
	trail[_trail_i] = Vector4(at.x, at.y, at.z, clock)
	_trail_i = (_trail_i + 1) % 8
	_push_trail()


func _push_trail() -> void:
	var arr := PackedVector4Array(trail)
	for mat in [ring_mat, boulder_mat, crystal_mat, sheet_mat]:
		mat.set_shader_parameter("aura_trail", arr)


# ---------------------------------------------------------------- flying

func _cell(p: Vector3) -> Vector3i:
	return Vector3i((p / 16.0).floor())


# Slide round the rocks, the crystals and the wrecks. Nothing here ever stops you dead.
func slide(_dt: float) -> void:
	var p: RefCounted = m.pilot
	if p.mode == Pilot.NONE or p.landing.state in [p.landing.APPROACH,p.landing.REST]:
		return
	var radius: float = Pilot.TUNE[p.mode].radius
	var at: Vector3 = p.pos
	var c := _cell(at)
	var closest := INF
	var by: Array = []
	for x in range(c.x - 1, c.x + 2):
		for y in range(c.y - 1, c.y + 2):
			for z in range(c.z - 1, c.z + 2):
				for s in _cells.get(Vector3i(x, y, z), []):
					var gap := at.distance_to(s[0]) - float(s[1]) - radius
					if gap < 0.0:
						at = _push_out(at, s[0], float(s[1]) + radius)
						play.touch(at, s[0])
					elif gap < 2.6 and gap < closest:
						closest = gap
						by = s
	if closest < INF:
		play.passing(by[0], by[1])
	if p.mode != Pilot.ICE_COMET:
		for i in stone_at.size():
			var was := at
			at = _push_out(at, stone_at[i], float(world.boulders[i][1]) * 0.95 + radius)
			if at != was:
				play.touch(at, stone_at[i])
	if at != p.pos:
		p.pos = at
		flight.lift(p,radius)
		p._update_vel()


func _push_out(at: Vector3, mid: Vector3, room: float) -> Vector3:
	var off := at - mid
	var d2 := off.length_squared()
	if d2 >= room * room or d2 < 0.0001:
		return at
	return mid + off * (room / sqrt(d2))


func before_flight(dt: float, up: bool, steering: bool) -> bool:
	if m.pilot.landing.state != m.pilot.landing.AIR: return up
	if m.pilot.mode == Pilot.BIRD:
		m.pilot.gentle = Pilot.MOON_BIRD if m.pilot.landing.state == m.pilot.landing.AIR else {}
		return up
	actors.act(dt, up, steering)
	return false


func start_actor(kind: int, at: Vector3) -> void:
	var f: Vector3 = -m.cam.global_basis.z
	if not at.is_finite():
		at = m.cam.global_position + f * 30.0
		var n := (at-flight.CENTER).normalized()
		at = flight.CENTER + n * clampf(at.distance_to(flight.CENTER),flight.radius(n)+20.0,260.0)
	m.pilot.start(kind, at, f * float(Pilot.TUNE[kind].cruise))
	actors.start(kind)


func stop_actor() -> void:
	actors.stop()


func show_actor(kind: int) -> void:
	actors.select(kind if here else Pilot.NONE)


func write_actor(dt: float) -> void:
	actors.write(dt)


func chase(kind: int) -> Dictionary:
	return actors.camera[kind]


func zoom(kind: int, k: float) -> void:
	var c: Dictionary = actors.camera[kind]
	var was: float = c.dist
	c.dist = clampf(c.dist * k, c.near, c.far)
	c.height *= c.dist / was


func presence(kind: int) -> String:
	return actors.presence(kind)


func fourth_name() -> String:
	return actors.fourth.display_name(m.moon_surprise_found)


func first_time() -> void:
	actors.fourth.first_time()


# ---------------------------------------------------------------- light and colour

func apply_sky(p: Dictionary, night: float) -> void:
	sky_mat.set_shader_parameter("zenith", p.zenith)
	sky_mat.set_shader_parameter("mid", p.mid)
	sky_mat.set_shader_parameter("nadir", (p.zenith as Color).lerp(p.mid, 0.3))
	sky_mat.set_shader_parameter("sun_dir", World.SUN_DIR)
	sky_mat.set_shader_parameter("sun_col", p.sun)
	var tint: Color = p.tint * (1.0 - night * 0.5)
	sky_mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b) * 0.12 * glow)
	sky_mat.set_shader_parameter("stars", float(p.stars) * (1.0 + night * 0.2) * lerpf(0.75, 1.0, (glow - 0.45) / 0.55))
	sky_mat.set_shader_parameter("river", 0.22 * (0.55 if m.moon_less_glow else 1.0) * lerpf(1.0, 1.25, night))
	sky_mat.set_shader_parameter("clock", clock if not still() else clock * 0.3)
	var s: Color = (p.sun as Color).srgb_to_linear()
	var shine: float = float(p.shine) * (1.0 - night * 0.3) * 2.3
	var sun_light := Vector3(s.r, s.g, s.b) * shine
	var lean: Color = (p.lean as Color).srgb_to_linear()
	var who: RefCounted = m.pilot
	var star_on: float = actors.star_power()
	for mat in lit:
		mat.set_shader_parameter("sun_light", sun_light)
		mat.set_shader_parameter("clock", clock)
		mat.set_shader_parameter("glow_scale", glow)
		mat.set_shader_parameter("star_pos", who.pos if star_on > 0.0 else Vector3(0, -1000, 0))
		mat.set_shader_parameter("star_energy", star_on)
	earth_mat.set_shader_parameter("sun_light", Vector3.ONE)
	earth_mat.set_shader_parameter("drift", drift * 0.002)
	ring_mat.set_shader_parameter("bob", 0.0 if still() else 0.18)
	for mat in [nebula_mat, sheet_mat]:
		mat.set_shader_parameter("mood_col", Vector3(lean.r, lean.g, lean.b))
		mat.set_shader_parameter("mood", p.leaning)
	nebula_mat.set_shader_parameter("strength", float(p.nebula) * (0.45 if m.moon_less_dust else 1.0))
	nebula_mat.set_shader_parameter("drift", drift * 0.012)
	sheet_mat.set_shader_parameter("strength", lerpf(0.6, 1.0, clampf(float(p.nebula), 0.0, 1.0)) * (0.7 if m.moon_less_dust else 1.0))
	aurora_mat.set_shader_parameter("strength", float(p.aurora) * (1.0 + night * 0.15))
	aurora_mat.set_shader_parameter("drift", drift * 0.04)
	points_mat.set_shader_parameter("clock", clock)
	points_mat.set_shader_parameter("strength", (0.9 + 0.35 * (float(p.stars) - 1.0)) * lerpf(0.5, 1.0, (glow - 0.45) / 0.55))
	points_mat.set_shader_parameter("breathe", 0.3 if still() else 1.0)
	actors.light(p, night)
