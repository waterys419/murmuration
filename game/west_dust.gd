extends Node3D
## All the dust of Dry Feather: puffs from hooves and wings, the haze in the street with light
## shining through it, dust devils, tumbleweeds and, now and then, a storm. World units here, not the
## town's own metres. Four levels, from none to lots, so it can always be turned down.

const West := preload("res://west.gd")
const Toy := preload("res://toy.gd")
enum { NONE, LITTLE, SOME, LOTS }
# puffs alive at once, sheets drifting in the street, dust devils, pieces in each, haze with beams,
# how fine that haze is, how thick
const LEVELS := [
	{"puffs": 0, "sheets": 0, "devils": 0, "bits": 0, "beams": false, "grid": 64, "deep": 32, "thick": 0.0},
	{"puffs": 140, "sheets": 0, "devils": 1, "bits": 60, "beams": false, "grid": 64, "deep": 32, "thick": 0.0},
	{"puffs": 300, "sheets": 18, "devils": 1, "bits": 90, "beams": true, "grid": 80, "deep": 48, "thick": 0.0095},
	{"puffs": 560, "sheets": 34, "devils": 2, "bits": 130, "beams": true, "grid": 128, "deep": 80, "thick": 0.0128},
]
const POOL := 560
const WIND := Vector3(0.94, 0, 0.34)
const REACH := 430.0

var town: RefCounted
var level := LOTS
var clock := 0.0
var drift := 0.0
var gust := 0.0  # how hard the wind blows just now, 0 to 1
var storm := 0.0  # how much of the storm is here, 0 to 1
var storm_far := 0.0  # its front can be seen coming
var storm_on := false  # the menu can ask for one that stays
var storms := true
var thin := 1.0  # clear nights have less of it in the air
var less_motion := false
var made := 0  # puffs so far, for the self test
var puff_mat := ShaderMaterial.new()
var sheet_mat := ShaderMaterial.new()
var haze_mat := ShaderMaterial.new()
var wall_mat := ShaderMaterial.new()
var fog_box := FogVolume.new()
var wall := MeshInstance3D.new()
var weeds: Array[Dictionary] = []
var devils: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

var _puffs := MultiMesh.new()
var _next := 0
var _sheets := MultiMeshInstance3D.new()
var _storm_t := 0.0
var _storm_wait := 170.0


func build(from: RefCounted) -> void:
	town = from
	rng.seed = 77
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	puff_mat.shader = preload("res://shaders/west_puff.gdshader")
	puff_mat.render_priority = 2
	_puffs.transform_format = MultiMesh.TRANSFORM_3D
	_puffs.mesh = quad
	_puffs.instance_count = POOL
	for i in POOL:
		_puffs.set_instance_transform(i, Transform3D(Basis(Vector3(1, -1000, 1), Vector3.ZERO, Vector3.ZERO), Vector3.ZERO))
	_cloud(_puffs, puff_mat)
	sheet_mat.shader = preload("res://shaders/west_drift.gdshader")
	sheet_mat.render_priority = 1
	_sheets = _cloud(_bits(quad, 34, false), sheet_mat)
	for k in 2:
		var mat: ShaderMaterial = sheet_mat.duplicate()
		mat.set_shader_parameter("devil", 1.0)
		mat.render_priority = 2
		var mi := _cloud(_bits(quad, 130, true), mat)
		devils.append({"node": mi, "mat": mat, "t": -4.0 - k * 17.0, "life": 0.0, "from": Vector3.ZERO, "to": Vector3.ZERO, "at": Vector3.ZERO, "k": 0.0})
	_haze()
	_front()
	_make_weeds()
	set_level(level)


func _cloud(mm: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 200, 1400))
	add_child(mi)
	return mi


func _bits(quad: Mesh, count: int, devil: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = count
	for i in count:
		var size := rng.randf_range(0.9, 1.5) if devil else rng.randf_range(8.0, 15.0)
		var thick := rng.randf_range(0.22, 0.42) if devil else rng.randf_range(0.05, 0.12)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3(rng.randf(), rng.randf(), rng.randf()), Vector3(size, thick, 0), Vector3.ZERO), Vector3.ZERO))
	return mm


func _haze() -> void:
	fog_box.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog_box.size = Vector3(300, 108, 480)
	fog_box.position = Vector3(0, 30, 0)
	haze_mat.shader = preload("res://shaders/west_haze.gdshader")
	var noise := FastNoiseLite.new()
	noise.frequency = 0.05
	var n3 := NoiseTexture3D.new()
	n3.width = 48
	n3.height = 48
	n3.depth = 48
	n3.seamless = true
	n3.noise = noise
	haze_mat.set_shader_parameter("clouds", n3)
	fog_box.material = haze_mat
	add_child(fog_box)


# The storm's front: a third of a ring, very tall and wide, that stands upwind.
func _front() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	for k in n:
		for c: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var u := (k + c.x) / n
			var a := (u - 0.5) * 2.2
			st.set_uv(Vector2(u, 1.0 - c.y))
			st.add_vertex(Vector3(-cos(a) * 1000.0 + 1000.0, c.y * 330.0 - 10.0, sin(a) * 1000.0))
	wall.mesh = st.commit()
	wall_mat.shader = preload("res://shaders/west_wall.gdshader")
	wall.material_override = wall_mat
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.rotation.y = -atan2(WIND.z, WIND.x)
	wall.visible = false
	add_child(wall)


func _make_weeds() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/west_weed.gdshader")
	for w in 6:
		var t := Toy.new()
		var r := rng.randf_range(0.6, 0.95)
		for k in 62:
			var n := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
			var side := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
			var path := []
			var bend := rng.randf_range(1.4, 2.6)
			for q in 7:
				var a := q / 6.0 * bend
				path.append((n * cos(a) + side * sin(a)) * r * lerpf(0.35, 1.0, sin(q / 6.0 * PI)) + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.04)
			t.paint(Color(0.55, 0.4, 0.22).darkened(rng.randf() * 0.4), 0)
			t.tube(path, [0.014, 0.014, 0.013, 0.012, 0.011, 0.008, 0.005], 3, false)
		var mi := MeshInstance3D.new()
		mi.mesh = t.mesh()
		mi.material_override = mat
		add_child(mi)
		var d := {"node": mi, "r": r, "at": Vector3.ZERO, "v": Vector3.ZERO, "rest": rng.randf_range(0.0, 9.0)}
		weeds.append(d)
		d.at = West.to_world(Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-110, 20))) + Vector3.UP * r
		mi.position = d.at


# ---------------------------------------------------------------- how much

func set_level(k: int) -> void:
	level = clampi(k, NONE, LOTS)
	var l: Dictionary = LEVELS[level]
	_sheets.multimesh.visible_instance_count = l.sheets
	_sheets.visible = l.sheets > 0
	for i in devils.size():
		devils[i].node.multimesh.visible_instance_count = l.bits
		devils[i].node.visible = i < l.devils and devils[i].k > 0.0
	fog_box.visible = l.beams
	_puffs.visible_instance_count = l.puffs
	_next = 0
	if level == NONE:
		_storm_t = 0.0
		storm = 0.0
		storm_far = 0.0
		wall.visible = false


func beams() -> bool:
	return LEVELS[level].beams


# One puff. v is where it is thrown, grow how much wider it gets, long how many seconds it hangs.
func puff(at: Vector3, v: Vector3, size: float, thick: float, long: float, grow := 1.6) -> void:
	var most: int = LEVELS[level].puffs
	if most == 0:
		return
	_puffs.set_instance_transform(_next, Transform3D(Basis(Vector3(size, clock, long), v, Vector3(grow, thick, rng.randf())), at))
	_next = (_next + 1) % most
	made += 1


# A hoof comes down: a burst at the foot, and at speed some of it is thrown back.
func hoof(at: Vector3, hard: float, back: Vector3, speed: float) -> void:
	var k := clampf(speed / 10.0, 0.0, 1.0)
	var many := 1 + int(k * 2.4 + hard * 0.8)
	for i in many:
		var out := Vector3(rng.randfn(), 0, rng.randfn()) * (0.5 + hard)
		puff(at + Vector3(rng.randfn() * 0.15, 0.25, rng.randfn() * 0.15), out + back * (1.0 + 4.0 * k) * rng.randf_range(0.4, 1.0) + Vector3.UP * (0.5 + 2.4 * k) * rng.randf_range(0.6, 1.3),
			lerpf(0.42, 1.15, k) * rng.randf_range(0.7, 1.2), lerpf(0.2, 0.62, k) * rng.randf_range(0.7, 1.1), lerpf(1.8, 6.0, k) * rng.randf_range(0.8, 1.2), 1.4 + 1.7 * k)


# Wings close over the ground.
func wings(at: Vector3, v: Vector3, close: float) -> void:
	puff(Vector3(at.x, 0.5, at.z), v * 0.22 + Vector3(rng.randfn(), 0.7, rng.randfn()) * 0.9, rng.randf_range(0.9, 1.7), 0.24 * close, rng.randf_range(2.2, 4.2), 1.9)


# ---------------------------------------------------------------- every frame

func step(dt: float, eye: Vector3) -> void:
	clock += dt
	gust = clampf(0.45 + 0.3 * sin(clock * 0.21) + 0.25 * sin(clock * 0.53 + 1.0) + storm * 0.8, 0.05, 1.5)
	drift += dt * (1.0 + 1.6 * gust + 3.2 * storm * (0.5 if less_motion else 1.0))
	_storm(dt)
	for mat in [puff_mat, sheet_mat, wall_mat]:
		mat.set_shader_parameter("clock", clock)
	puff_mat.set_shader_parameter("wind", WIND * (0.6 + 2.2 * gust))
	sheet_mat.set_shader_parameter("drift", drift * 1.8)
	sheet_mat.set_shader_parameter("middle", Vector3(eye.x, 0, eye.z))
	sheet_mat.set_shader_parameter("strength", 0.75 + 1.4 * storm)
	haze_mat.set_shader_parameter("drift", drift)
	haze_mat.set_shader_parameter("thick", float(LEVELS[level].thick) * lerpf(thin, 1.45, storm))
	haze_mat.set_shader_parameter("tall", 5.5 + 6.0 * storm)
	_devils(dt)
	_weeds(dt)


# Calm for some minutes, then a front on the horizon, twenty-five seconds later it is here, it blows
# for most of a minute, and it thins away.
const COMING := 26.0
const STAYS := 48.0
const GOING := 28.0

func call_storm() -> void:
	if level != NONE and _storm_t <= 0.0:
		_storm_t = 0.001


func _storm(dt: float) -> void:
	if level == NONE:
		return
	if _storm_t <= 0.0:
		if storm_on:
			call_storm()
		elif storms:
			_storm_wait -= dt
			if _storm_wait <= 0.0:
				call_storm()
		storm = move_toward(storm, 0.0, dt / GOING)
		return
	_storm_t += dt
	var t := _storm_t
	if storm_on and t > COMING + STAYS * 0.5:
		_storm_t = minf(_storm_t, COMING + STAYS * 0.5)
	if t < COMING + STAYS:
		storm = smoothstep(COMING * 0.62, COMING + 5.0, t)
	else:
		storm = 1.0 - smoothstep(0.0, GOING, t - COMING - STAYS)
		if t > COMING + STAYS + GOING:
			_storm_t = 0.0
			_storm_wait = rng.randf_range(260.0, 420.0)
	# the front crosses the prairie and is lost in its own dust as it arrives
	var u := clampf(t / COMING, 0.0, 1.0)
	storm_far = smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.72, 0.98, u)) if t < COMING else 0.0
	wall.visible = storm_far > 0.003
	if wall.visible:
		wall.position = -WIND.normalized() * lerpf(1150.0, 90.0, pow(u, 0.85))
		wall_mat.set_shader_parameter("strength", storm_far)
		wall_mat.set_shader_parameter("far_k", lerpf(0.42, 0.06, u))


func storm_left() -> bool:
	return _storm_t > 0.0


func _devils(dt: float) -> void:
	for i in devils.size():
		var d := devils[i]
		if i >= int(LEVELS[level].devils):
			d.node.visible = false
			d.k = 0.0
			continue
		d.t += dt
		if d.life <= 0.0 and d.t >= 0.0:
			# across the street, from one gap between the houses to another
			d.life = rng.randf_range(24.0, 36.0)
			d.t = 0.0
			var z := rng.randf_range(-100.0, 0.0)
			d.from = West.to_world(Vector3(-8.0, 0, z))
			d.to = West.to_world(Vector3(8.0, 0, z + rng.randf_range(-26.0, 26.0)))
			if rng.randf() < 0.35:  # or out on the open prairie
				d.from = Vector3(rng.randf_range(-90, 90), 0, 190)
				d.to = d.from + Vector3(70, 0, rng.randf_range(-20, 20))
		if d.life > 0.0:
			var u: float = d.t / d.life
			d.k = smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.8, 1.0, u))
			var at: Vector3 = (d.from as Vector3).lerp(d.to, u)
			at.x += sin(d.t * 0.42 + i) * 5.0
			at.z += sin(d.t * 0.31 + i * 2.0) * 7.0
			d.at = at
			if u >= 1.0:
				d.life = 0.0
				d.t = -rng.randf_range(6.0, 22.0)
				d.k = 0.0
		d.node.visible = d.k > 0.0
		d.mat.set_shader_parameter("clock", clock * (0.6 if less_motion else 1.0))
		d.mat.set_shader_parameter("strength", d.k)
		d.mat.set_shader_parameter("foot", d.at)


func _weeds(dt: float) -> void:
	for d in weeds:
		var v: Vector3 = d.v
		var at: Vector3 = d.at
		var r: float = d.r
		d.rest -= dt
		var push := WIND * (1.5 + 9.0 * maxf(gust - 0.32, 0.0)) if d.rest < 0.0 else Vector3.ZERO
		if at.y <= r + 0.02:
			v.x = lerpf(v.x, push.x, minf(dt * 0.9, 1.0))
			v.z = lerpf(v.z, push.z + sin(clock * 0.7 + r * 30.0) * push.length() * 0.35, minf(dt * 0.9, 1.0))
			if d.rest < -rng.randf_range(12.0, 60.0):
				d.rest = rng.randf_range(2.0, 8.0)
			if Vector2(v.x, v.z).length() > 2.2 and rng.randf() < dt * 1.6:
				v.y = rng.randf_range(1.6, 4.2) * (0.6 + gust * 0.5)
				puff(Vector3(at.x, 0.3, at.z), Vector3(v.x * 0.3, 0.4, v.z * 0.3), 0.6, 0.12, 1.8)
		else:
			v.y -= 15.0 * dt
		at += v * dt
		if at.y < r:
			at.y = r
			v.y = 0.0 if absf(v.y) < 1.2 else -v.y * 0.42
		if town:
			var p := West.to_town(at)
			var q: Vector3 = town.push_out(p, r / West.SCALE, p.y - r / West.SCALE)
			if not q.is_equal_approx(p):
				var w := West.to_world(Vector3(q.x, 0, q.z))
				at.x = w.x
				at.z = w.z
				v.z += signf(rng.randfn()) * 0.5
		if at.x > 150.0 or absf(at.z) > 260.0:
			# round again, from upwind, down one of the gaps or the open end
			at = Vector3(rng.randf_range(-20.0, -12.0), r, rng.randf_range(-100.0, 170.0))
			var clear_: Vector3 = town.push_out(West.to_town(at), r, 0.0) if town else at
			if town:
				at = West.to_world(Vector3(clear_.x, 0, clear_.z)) + Vector3.UP * r
			v = Vector3.ZERO
		d.at = at
		d.v = v
		var node: MeshInstance3D = d.node
		node.position = at
		var flat := Vector3(v.x, 0, v.z)
		if flat.length() > 0.05:
			node.basis = (Basis(Vector3.UP.cross(flat).normalized(), flat.length() * dt / r) * node.basis).orthonormalized()


# The colours of the hour, from the sky.
func light(sun_dir: Vector3, lit: Color, shade: Color, air: Color) -> void:
	var mats: Array[ShaderMaterial] = [puff_mat, sheet_mat, wall_mat]
	for d in devils:
		mats.append(d.mat)
	for mat in mats:
		mat.set_shader_parameter("sun_dir", sun_dir)
		mat.set_shader_parameter("lit_col", lit)
		mat.set_shader_parameter("shade_col", shade)
	puff_mat.set_shader_parameter("lit_col", lit * 1.18)  # fresh dust shows up against the street
	wall_mat.set_shader_parameter("haze_col", air)
