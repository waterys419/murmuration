extends Node3D
## How Backlot 9 is drawn: the set itself, the light of the fire, flames, smoke and embers. All of it
## follows from what the fire knows about each cell, so nothing here has to be put back when she mends it.

const Set := preload("res://lot_set.gd")
const Fire := preload("res://lot_fire.gd")
const SLOTS := 32
const BITS := 80  # sparks in each burst
const LAMPS := 5  # real lights that move with the biggest fires
const SHADOWS := 3  # and how many of them throw shadows

var made: RefCounted  # the set
var fire: RefCounted
var set_mat := ShaderMaterial.new()
var ground_mat := ShaderMaterial.new()
var flame_mat := ShaderMaterial.new()
var smoke_mat := ShaderMaterial.new()
var ember_mat := ShaderMaterial.new()
var burst_mat := ShaderMaterial.new()
var sea_mat := ShaderMaterial.new()
var glow_mat := ShaderMaterial.new()
var mats: Array[ShaderMaterial] = []
var glow_view := SubViewport.new()
var lights: Array[OmniLight3D] = []
var light_want: Array = []
var model := Node3D.new()
var sea: MeshInstance3D
var flames: MultiMeshInstance3D
var smoke: MultiMeshInstance3D
var embers: MultiMeshInstance3D
var bursts: MultiMeshInstance3D
var flick := 0.0
var hush := 0.0  # the Phoenix is near
var rush := 0.0  # how fast you pass by
var swarm := PackedVector4Array()
var swarm_tint := Color(1.0, 0.45, 0.12)
var winds := PackedVector3Array()  # how far the air has gone, twice a second, since the film began
var _dt_light := 0.0


func build(from: RefCounted) -> void:
	made = from
	fire = made.fire
	set_mat.shader = preload("res://shaders/lot_set.gdshader")
	ground_mat.shader = preload("res://shaders/lot_ground.gdshader")
	flame_mat.shader = preload("res://shaders/lot_flame.gdshader")
	smoke_mat.shader = preload("res://shaders/lot_smoke.gdshader")
	ember_mat.shader = preload("res://shaders/lot_ember.gdshader")
	burst_mat.shader = preload("res://shaders/lot_burst.gdshader")
	sea_mat.shader = preload("res://shaders/lot_sea.gdshader")
	glow_mat.shader = preload("res://shaders/lot_glow.gdshader")
	mats = [set_mat, ground_mat, flame_mat, smoke_mat, ember_mat, burst_mat, sea_mat, glow_mat]
	_light_map()
	for m in mats:
		m.set_shader_parameter("cells", fire.tex)
		m.set_shader_parameter("movers", fire.move_tex)
		if m != glow_mat:
			m.set_shader_parameter("glow_map", glow_view.get_texture())
	flame_mat.render_priority = 2
	smoke_mat.render_priority = 1
	ember_mat.render_priority = 3
	burst_mat.render_priority = 4
	for c: Array in made.chunks:
		var mi := MeshInstance3D.new()
		mi.name = String(c[2]).validate_node_name()
		mi.mesh = c[0]
		mi.material_override = set_mat
		mi.custom_aabb = c[1]
		# what is far off throws no shadow worth its price
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
	_ground()
	_sea()
	_flames()
	_smoke_and_embers()
	_bursts()
	for i in LAMPS:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.50, 0.17)
		l.omni_range = 46.0
		l.omni_attenuation = 1.1
		l.light_energy = 0.0
		l.light_specular = 0.4
		l.shadow_enabled = i < SHADOWS
		l.shadow_blur = 1.6
		l.shadow_bias = 0.12
		l.shadow_normal_bias = 1.6
		l.omni_shadow_mode = OmniLight3D.SHADOW_CUBE if i == 0 else OmniLight3D.SHADOW_DUAL_PARABOLOID
		add_child(l)
		lights.append(l)
		light_want.append([Vector3.ZERO, 0.0])
	for q: Array in made.lamps:
		var s := SpotLight3D.new()
		s.light_color = q[2]
		s.spot_range = q[3]
		s.spot_angle = 24.0
		s.spot_angle_attenuation = 0.7
		s.light_energy = 5.0
		s.spot_attenuation = 0.8
		add_child(s)
		s.look_at_from_position(q[0], q[1], Vector3.UP)
	swarm.resize(8)
	winds.append(Vector3.ZERO)


func _ground() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = made.ground_mesh
	mi.material_override = ground_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var lines := PackedVector4Array()
	var how := PackedVector2Array()
	for r: Array in Set.ROADS:
		lines.append(Vector4(r[0].x, r[0].y, r[1].x, r[1].y))
		how.append(Vector2(r[2], r[3]))
	ground_mat.set_shader_parameter("road_count", lines.size())
	while lines.size() < 16:
		lines.append(Vector4.ZERO)
		how.append(Vector2.ZERO)
	ground_mat.set_shader_parameter("road_line", lines)
	ground_mat.set_shader_parameter("road_how", how)


func _sea() -> void:
	sea = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Set.TANK.size
	sea.mesh = pm
	sea.material_override = sea_mat
	sea.position = Vector3(Set.TANK.get_center().x, Set.WATER, Set.TANK.get_center().y)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)


func _show(mm: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mm.custom_aabb = AABB(Vector3(-260, -20, -260), Vector3(520, 320, 520))
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _many(count: int, mesh: Mesh, rows: PackedFloat32Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.buffer = rows
	return mm


static func _row(p: Vector3, a: float, b: float, c: float, d: float) -> Array:
	return [1.0, 0.0, 0.0, p.x, 0.0, 1.0, 0.0, p.y, 0.0, 0.0, 1.0, p.z, a, b, c, d]


# Tongues of flame: a few for each cell, most of them near its upper edge.
func _flames() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var rows := PackedFloat32Array()
	var n := 0
	for i in range(1, fire.count):
		if fire.share[i] <= 0.0:
			continue
		var s: Vector3 = fire.hi[i] - fire.lo[i]
		var tall: float = Fire.KINDS[fire.kind[i]][6]
		var many := clampi(roundi(fire.size[i] * 0.55), 1, 4)
		for q in many:
			var u := (q + rng.randf()) / many
			var p := Vector3(fire.lo[i].x + s.x * (u if s.x >= s.z else rng.randf()), fire.lo[i].y + s.y * sqrt(rng.randf_range(0.02, 1.0)), fire.lo[i].z + s.z * (u if s.z > s.x else rng.randf()))
			rows.append_array(_row(p, i, rng.randf(), tall * rng.randf_range(0.75, 1.25) * clampf(0.55 + fire.size[i] * 0.10, 0.6, 1.25), 0.0))
			n += 1
	flames = _show(_many(n, QuadMesh.new(), rows), flame_mat)


func _smoke_and_embers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var a := PackedFloat32Array()
	var b := PackedFloat32Array()
	var na := 0
	var nb := 0
	for i in range(1, fire.count):
		if fire.share[i] <= 0.0:
			continue
		var much: float = Fire.KINDS[fire.kind[i]][5]
		if rng.randf() < much * 0.8 * clampf(fire.size[i] / 5.0, 0.3, 1.3):
			a.append_array(_row(fire.mid[i], i, rng.randf(), rng.randf_range(0.8, 1.25), 0.0))
			na += 1
		for q in (3 if fire.size[i] > 3.0 else 1):
			var p: Vector3 = fire.lo[i].lerp(fire.hi[i], rng.randf())
			b.append_array(_row(p, i, rng.randf(), 0.0, 0.0))
			nb += 1
	smoke = _show(_many(na, QuadMesh.new(), a), smoke_mat)
	embers = _show(_many(nb, QuadMesh.new(), b), ember_mat)


func _bursts() -> void:
	var rows := PackedFloat32Array()
	for i in SLOTS * BITS:
		rows.append_array(_row(Vector3.ZERO, 0, 0, 0, 0))
	bursts = _show(_many(SLOTS * BITS, QuadMesh.new(), rows), burst_mat)


# One small picture of all the light there is, seen from above. Everything on the set reads it.
func _light_map() -> void:
	glow_view.size = Vector2i(384, 128)
	glow_view.disable_3d = true
	glow_view.use_hdr_2d = true
	glow_view.transparent_bg = false
	glow_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	glow_view.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	glow_view.gui_disable_input = true
	add_child(glow_view)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = Vector2(384, 128)
	glow_view.add_child(black)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	mm.mesh = q
	var rows := []
	for i in range(1, fire.count):
		if fire.share[i] <= 0.0:
			continue
		for field in 3:
			rows.append([fire.mid[i], Color.WHITE, i, 0.0, field])
	for s: Array in made.k.shines:
		for field in 2:
			rows.append([s[0], (s[1] as Color).srgb_to_linear(), s[2], s[3], field])
	for i in 8:
		for field in 2:
			rows.append([Vector3.ZERO, Color.WHITE, 60000 + i, 0.0, field])
	mm.instance_count = rows.size()
	for i in rows.size():
		var r: Array = rows[i]
		var p: Vector3 = r[0]
		mm.set_instance_transform_2d(i, Transform2D(0.0, Vector2(p.x, p.z)))
		mm.set_instance_color(i, r[1])
		mm.set_instance_custom_data(i, Color(r[2], p.y, r[3], r[4]))
	var mi := MultiMeshInstance2D.new()
	mi.multimesh = mm
	mi.material = glow_mat
	glow_view.add_child(mi)


# ---------------------------------------------------------------- every frame

func enter(yes: bool) -> void:
	visible = yes
	glow_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if yes else SubViewport.UPDATE_DISABLED


func fresh() -> void:
	winds = PackedVector3Array([Vector3.ZERO])
	hush = 0.0


# Keep the way of the wind, so that smoke and embers know how they were carried.
func blow(dt: float) -> void:
	while winds.size() <= int(fire.now * 2.0) + 1:
		winds.append(winds[-1] + fire.wind * 0.5)


func _gone(t: float) -> Vector3:
	var f := clampf(t * 2.0, 0.0, winds.size() - 1.001)
	if winds.size() < 2:
		return Vector3.ZERO
	var i := int(f)
	return winds[i].lerp(winds[i + 1], f - i)


func update(dt: float, me: Vector3, still: bool, cam: Vector3) -> void:
	flick += dt
	var t: float = fire.now
	var here := _gone(t)
	var drift := PackedVector4Array()
	for i in 24:
		var d := here - _gone(t - i * 0.5)
		drift.append(Vector4(d.x, d.y, d.z, 0.0))
	for m in mats:
		m.set_shader_parameter("now", t)
		m.set_shader_parameter("flick", flick)
		m.set_shader_parameter("quiet", 1.0 if still else 0.0)
		m.set_shader_parameter("hush", hush)
		m.set_shader_parameter("rush", rush)
	for m in [set_mat, flame_mat, smoke_mat, ember_mat, burst_mat]:
		m.set_shader_parameter("drift", drift)
		m.set_shader_parameter("me", me)
	glow_mat.set_shader_parameter("swarm", swarm)
	glow_mat.set_shader_parameter("swarm_tint", Vector4(swarm_tint.r, swarm_tint.g, swarm_tint.b, 1.0))
	_throw(t)
	_lamps(dt, cam, still)
	fire.push()


func _throw(t: float) -> void:
	var at := PackedVector4Array()
	var how := PackedVector4Array()
	var k: int = fire.bursts.size() - 1
	while k >= 0 and at.size() < SLOTS:
		var b: Array = fire.bursts[k]
		if b[0] <= t:
			if b[0] < t - 4.0:
				break
			at.append(Vector4(b[1].x, b[1].y, b[1].z, b[0]))
			how.append(Vector4(b[2], b[3], b[4], 0.0))
		k -= 1
	while at.size() < SLOTS:
		at.append(Vector4(0, -900, 0, -100))
		how.append(Vector4.ZERO)
	burst_mat.set_shader_parameter("burst_at", at)
	burst_mat.set_shader_parameter("burst_how", how)


# A few real lights stand where it burns most, near you first. They wander slowly, so the shadows move.
func _lamps(dt: float, cam: Vector3, still: bool) -> void:
	_dt_light -= dt
	if _dt_light <= 0.0:
		_dt_light = 0.22
		var heaps := {}
		var list: PackedInt32Array = fire.live
		var hop := maxi(list.size() / 260, 1)
		var i := 0
		while i < list.size():
			var c := list[i]
			i += hop
			var p: Vector3 = fire.place(c) if fire.mover[c] > 0 else fire.mid[c]
			var w: float = fire.power(c) * minf(fire.size[c], 7.0) * hop
			var key := Vector2i(floori(p.x / 16.0), floori(p.z / 16.0))
			var h: Array = heaps.get(key, [Vector3.ZERO, 0.0, 0.0])
			h[0] += p * w
			h[1] += w
			h[2] = maxf(h[2], p.y)
			heaps[key] = h
		var best := []
		for key in heaps:
			var h: Array = heaps[key]
			if h[1] > 0.2:
				var p: Vector3 = h[0] / h[1]
				p.y = minf(p.y + 2.6, h[2] + 2.0)
				best.append([h[1] / (1.0 + p.distance_to(cam) * 0.02), p, h[1]])
		best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var picked := []
		for b: Array in best:
			if picked.size() >= LAMPS:
				break
			if picked.all(func(q: Array) -> bool: return (q[1] as Vector3).distance_to(b[1]) > 20.0):
				picked.append(b)
		# each lamp takes the nearest place that nobody else has
		var free := picked.duplicate()
		for l in LAMPS:
			light_want[l][1] = 0.0
		for l in LAMPS:
			if free.is_empty():
				break
			var near := 0
			for q in free.size():
				if lights[l].position.distance_to(free[q][1]) < lights[l].position.distance_to(free[near][1]):
					near = q
			var b: Array = free[near]
			free.remove_at(near)
			light_want[l] = [b[1], clampf(1.4 + b[2] * 0.16, 0.0, 6.5) * (1.0 - hush)]
	for l in LAMPS:
		var o := lights[l]
		var w: Array = light_want[l]
		var far := o.position.distance_to(w[0]) > 26.0
		# a lamp that has to go a long way goes dark first
		var goal: float = 0.0 if far else w[1]
		o.light_energy = move_toward(o.light_energy, goal, dt * (7.0 if far else 3.5))
		if far and o.light_energy <= 0.01:
			o.position = w[0]
		elif not far:
			o.position = o.position.lerp(w[0], minf(dt * 1.6, 1.0))
		var sway := 0.25 if still else 1.0
		var at := Vector3(sin(flick * 1.7 + l * 2.0), 0.6 * sin(flick * 2.3 + l), cos(flick * 1.4 + l * 3.0)) * 0.45 * sway
		o.visible = o.light_energy > 0.01
		o.global_position = o.global_position + at * dt * 3.0
