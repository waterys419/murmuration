extends Node
## Dry Feather, the old western town, and The Horse With No Name. It builds the place, keeps its
## light, dust and sound, lets you ride and lets the horse wander when you fly. The other places
## never call into this file; everything it changes about the world is put back when you leave.

const West := preload("res://west.gd")
const Dust := preload("res://west_dust.gd")
const Rig := preload("res://horse_rig.gd")
const Wild := preload("res://west_wild.gd")
const Train := preload("res://west_train.gd")
const Lawman := preload("res://west_lawman.gd")
const Ear := preload("res://west_sound.gd")
const Ground := preload("res://ground.gd")
const VERSION := 2  # shown in the menu of the test build
const Sight := preload("res://west_sight.gd")
const NAME := "Dry Feather"
const S := West.SCALE
const LIMIT := 396.0  # how far out you may go: the last of the grass and the cactuses is just beyond
const LABELS := {"golden hour": "late afternoon", "blue dusk": "red sunset", "storm coming": "dust storm", "first snow": "starry night"}
const MOODS := {
	"golden hour": {
		"zenith": Color(0.33, 0.44, 0.56), "mid": Color(0.72, 0.62, 0.5), "horizon": Color(0.98, 0.78, 0.5),
		"sun": Color(1.0, 0.8, 0.55), "cloud_lit": Color(1.0, 0.84, 0.64), "cloud_dark": Color(0.6, 0.5, 0.46),
		"cover": 0.4, "elev": 17.0, "az": 134.0, "glow": 0.32, "fog": 0.0014, "deep": Color(0.2, 0.15, 0.1),
		"light": 2.6, "wind": 0.35, "snow": false, "storm": false, "bird": Color(0.05, 0.035, 0.03), "stars": 0.0, "fill": 1.25, "lamps": 0.5,
	},
	"blue dusk": {
		"zenith": Color(0.17, 0.2, 0.38), "mid": Color(0.62, 0.38, 0.4), "horizon": Color(1.0, 0.5, 0.24),
		"sun": Color(1.0, 0.52, 0.26), "cloud_lit": Color(1.0, 0.5, 0.36), "cloud_dark": Color(0.36, 0.25, 0.34),
		"cover": 0.46, "elev": 6.5, "az": 146.0, "glow": 0.6, "fog": 0.0016, "deep": Color(0.12, 0.08, 0.08),
		"light": 2.2, "wind": 0.25, "snow": false, "storm": false, "bird": Color(0.035, 0.025, 0.03), "stars": 0.05, "fill": 1.05, "lamps": 1.0,
	},
	"storm coming": {
		"zenith": Color(0.5, 0.42, 0.33), "mid": Color(0.7, 0.55, 0.39), "horizon": Color(0.86, 0.66, 0.42),
		"sun": Color(1.0, 0.76, 0.48), "cloud_lit": Color(0.9, 0.7, 0.48), "cloud_dark": Color(0.5, 0.39, 0.29),
		"cover": 0.62, "elev": 21.0, "az": 128.0, "glow": 0.22, "fog": 0.0024, "deep": Color(0.2, 0.15, 0.1),
		"light": 1.7, "wind": 0.95, "snow": false, "storm": false, "bird": Color(0.06, 0.045, 0.035), "stars": 0.0, "fill": 1.3, "lamps": 0.8,
	},
	"first snow": {
		"zenith": Color(0.015, 0.025, 0.07), "mid": Color(0.05, 0.075, 0.15), "horizon": Color(0.17, 0.17, 0.24),
		"sun": Color(0.62, 0.72, 0.95), "cloud_lit": Color(0.2, 0.22, 0.3), "cloud_dark": Color(0.04, 0.05, 0.08),
		"cover": 0.12, "elev": 34.0, "az": 150.0, "glow": 0.12, "fog": 0.0012, "deep": Color(0.03, 0.03, 0.05),
		"light": 0.55, "wind": 0.2, "snow": false, "storm": false, "bird": Color(0.012, 0.012, 0.018), "stars": 1.0, "fill": 1.1, "lamps": 1.3,
	},
}
const NIGHT := {
	"zenith": Color(0.012, 0.018, 0.05), "mid": Color(0.04, 0.05, 0.1), "horizon": Color(0.15, 0.12, 0.16),
	"sun": Color(0.6, 0.45, 0.42), "cloud_lit": Color(0.12, 0.11, 0.15), "cloud_dark": Color(0.03, 0.03, 0.05),
	"deep": Color(0.02, 0.02, 0.03), "bird": Color(0.01, 0.01, 0.014),
}
const DUST_WORDS := ["off", "a little", "some", "lots"]
const RIDE_HINT := "W goes, S slows and backs up, A and D turn.   Shift gallops, Ctrl walks.   Space jumps, R rears up.   H gets off."
const DRIVE_HINT := "W goes faster, S brakes.   Space blows the whistle, B rings the bell.   C looks out of the cab.   Right drag looks around.   T gets off."
const DRIVE_PAD := "RT goes faster, LT brakes.   A blows the whistle, X rings the bell.   Click the left stick for the cab.   Right stick looks around.   Down on the D-pad gets off."
const RIDE_PAD := "Left stick rides and turns.   RT gallops, LT walks.   A jumps, X rears up.   Right stick looks around.   Back gets off."

var m: Node3D
var here := false
var west: RefCounted
var town := Node3D.new()  # in the town's own metres
var out_there := Node3D.new()  # in world units
var dust: Node3D
var horse: Node3D
var ear: Node
var train: Node3D
var law: Node
var man_mat := ShaderMaterial.new()
var gun_mat := ShaderMaterial.new()
var ground: RefCounted
var desert: RefCounted
var wood_mat := ShaderMaterial.new()
var land_mat := ShaderMaterial.new()
var grass_mat := ShaderMaterial.new()
var horse_mat := ShaderMaterial.new()
var lamps: Array[OmniLight3D] = []
var signs: Array[Dictionary] = []
var doors: Array[Dictionary] = []
var bell: Node3D
var bell_t := -1.0
var clock := 0.0
var dust_level := Dust.LOTS
var chose_dust := false  # a choice of yours is never changed for you

# riding
var riding := false
var was_flying := 0  # what you were before you got on
var ride := {}  # the self test can ride by itself with this
var cam_yaw := 0.0
var cam_turn := 0.0
var cam_at := Vector3.ZERO
var cam_y := 0.0
var cam_near := 1.0
var ride_dist := 10.4
var _steer := 0.0

# driving the train
var driving := false
var drive := {}  # the self test can drive with this: {"go": -1 to 1}
var in_cab := false
var train_dist := 28.0
var _lift := 0.0

# when nobody rides him
var goal := Vector3.ZERO
var rest := 6.0
var going := false
var _doing := 0
var _stuck := 0.0
var _closest := INF
var rng := RandomNumberGenerator.new()

var _kept := {}
var _slow := 0.0
var _dip := 0.0
var _dip_wait := 35.0
var _odd := 0
var _fade := 0.0


func label(preset: String) -> String:
	return LABELS.get(preset, preset)


func palette(preset: String) -> Dictionary:
	return MOODS[preset]


# ---------------------------------------------------------------- building

func build(main: Node3D) -> void:
	m = main
	rng.seed = 1873
	west = West.new()
	west.build()
	town.name = "DryFeather"
	town.scale = Vector3.ONE * S
	town.position = -West.MIDDLE * S
	town.visible = false
	out_there.visible = false
	m.add_child(town)
	m.add_child(out_there)
	wood_mat.shader = preload("res://shaders/west.gdshader")
	land_mat.shader = preload("res://shaders/west_land.gdshader")
	grass_mat.shader = preload("res://shaders/west_grass.gdshader")
	horse_mat.shader = preload("res://shaders/horse.gdshader")
	for piece in west.pieces:
		_show(town, piece, wood_mat)
	var bed_mat := ShaderMaterial.new()
	bed_mat.shader = preload("res://shaders/west_bed.gdshader")
	for bed in west.beds:
		_show(town, bed, bed_mat, false)
	for few in west.stones:
		var mi := _show(town, few, bed_mat, false)
		mi.visibility_range_end = 150.0
	for wires in west.extras:
		_show(town, wires, wood_mat, false)
	desert = Wild.new()
	desert.build(west, out_there, town)
	for q in west.movers:
		var node := _show(town, q[2], wood_mat)
		node.transform = q[1]
		match q[0]:
			"sign": signs.append({"node": node, "rest": q[1], "a": 0.0, "v": 0.0, "side": 0.0, "turned": 0.0, "seed": rng.randf() * 9.0})
			"door": doors.append({"node": node, "rest": q[1], "side": 1.0, "a": 0.0, "v": 0.0})
			"door left": doors.append({"node": node, "rest": q[1], "side": -1.0, "a": 0.0, "v": 0.0})
			"bell": bell = node
	for f in west.fires:
		var o := OmniLight3D.new()
		o.position = West.to_world(f[0])
		o.light_color = f[1]
		o.omni_range = float(f[2]) * S
		o.light_energy = 1.6
		o.light_volumetric_fog_energy = 0.6
		o.shadow_enabled = false
		out_there.add_child(o)
		lamps.append(o)
	_land()
	_grass()
	_solid()
	train = Train.new()
	town.add_child(train)
	train.build(west, wood_mat, out_there)
	horse = Rig.new()
	horse.build(horse_mat)
	horse.town = west
	town.add_child(horse)
	horse.fence = LIMIT / S
	horse.put(Vector3(1.0, 0, 3.0), 0.4)
	man_mat.shader = preload("res://shaders/sheriff.gdshader")
	gun_mat.shader = man_mat.shader
	law = Lawman.new()
	add_child(law)
	law.build(self, gun_mat, man_mat)
	law.man.fence = LIMIT / S
	west.train = train
	dust = Dust.new()
	out_there.add_child(dust)
	dust.level = dust_level
	dust.build(west)
	ear = Ear.new()
	add_child(ear)
	ear.build(self)


func _show(parent: Node3D, mesh: Mesh, mat: Material, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _land() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(5600, 5600)
	_show(out_there, pm, land_mat, false)


# Dry grass in tufts, a tile at a time, so only what is near is drawn.
func _grass() -> void:
	var tufts: Array[ArrayMesh] = []
	for kind in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 6 if kind == 0 else 9:
			var a := rng.randf() * TAU
			var o := Vector3(cos(a), 0, sin(a)) * rng.randf() * (0.12 if kind == 0 else 0.07)
			var side := Vector3(-sin(a), 0, cos(a)) * (0.013 if kind == 0 else 0.028)
			var lean := Vector3(cos(a), 0, sin(a)) * (rng.randf_range(0.05, 0.22) if kind == 0 else rng.randf_range(0.12, 0.34))
			var h := rng.randf_range(0.3, 0.6) if kind == 0 else rng.randf_range(0.18, 0.42)
			var mid := o + lean * 0.35 + Vector3.UP * h * 0.6
			var tip := o + lean + Vector3.UP * h
			for c: Vector3 in [o - side, o + side, mid + side * 0.7, o - side, mid + side * 0.7, mid - side * 0.7, mid - side * 0.7, mid + side * 0.7, tip]:
				st.set_normal(Vector3(cos(a), 0.3, sin(a)).normalized())
				st.set_color(Color(kind, 0, 0))
				st.add_vertex(c)
		tufts.append(st.commit())
	var tiles := {}
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.03
	var tile := 26.0
	for k in 52000:
		var r := 245.0 * pow(rng.randf(), 0.62)
		var th := rng.randf() * TAU
		var p := Vector3(cos(th) * r, 0, sin(th) * r * 1.05) + West.MIDDLE
		var ax := absf(p.x)
		var small := false
		if p.z > -141.0 and p.z < 16.0 and ax < 27.0:
			# in town only thin tufts, along the edges and between the houses
			if ax < 8.4 or (ax > 9.5 and ax < 13.0) or rng.randf() < 0.55:
				continue
			small = true
		if absf(West.rail_gap(p)) < 1.9 or (absf(p.x + sin(p.z * 0.012) * 6.0) < 5.5):
			continue
		if noise.get_noise_2d(p.x, p.z) < -0.22:
			continue
		if west.push_out(p, 0.1, 0.0).distance_to(p) > 0.001 or west.floor_at(p.x, p.z).y > 0.5:
			continue
		var kind := 1 if rng.randf() < 0.16 and not small else 0
		var key := Vector3i(floori(p.x / tile), floori(p.z / tile), kind)
		if not tiles.has(key):
			tiles[key] = []
		var s := rng.randf_range(0.3, 0.65) if small else rng.randf_range(0.8, 1.7)
		tiles[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p))
	for key: Vector3i in tiles:
		var list: Array = tiles[key]
		var c := Vector3((key.x + 0.5) * tile, 0, (key.y + 0.5) * tile)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = tufts[key.z]
		mm.instance_count = list.size()
		for i in list.size():
			var tf: Transform3D = list[i]
			tf.origin -= c
			mm.set_instance_transform(i, tf)
			mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0, 0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = grass_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = c
		mi.visibility_range_end = 190.0
		town.add_child(mi)


# What birds slide over and land on.
func _solid() -> void:
	var g := Ground.new(520.0, LIMIT, 150.0)
	g.water = -0.2
	g.top.fill(0.0)
	for b in west.boxes:
		if b[4] > 0.7:
			var a := West.to_world(Vector3(b[0], 0, b[1]))
			var c := West.to_world(Vector3(b[2], 0, b[3]))
			g.add_box(a.x, a.z, c.x, c.z, b[4] * S)
	for b in west.roofs:
		var a := West.to_world(Vector3(b[0], 0, b[1]))
		var c := West.to_world(Vector3(b[2], 0, b[3]))
		g.add_box(a.x, a.z, c.x, c.z, b[4] * S)
	for key in west.wild:
		for q: PackedFloat32Array in west.wild[key]:
			if q[2] < 1.6 and q[3] > 1.0:  # poles and tall cactuses; the rocks come as they are, below
				var a := West.to_world(Vector3(q[0], 0, q[1]))
				g.add_round(a.x, a.z, maxf(q[2] * S, 0.4), q[3] * S)
	var faces := PackedVector3Array()
	var tf := Transform3D(Basis.from_scale(Vector3.ONE * S), -West.MIDDLE * S)
	for piece: Mesh in west.pieces:
		faces.append_array(tf * piece.get_faces())
	for bed: Mesh in west.beds:
		faces.append_array(tf * bed.get_faces())
	faces.append_array(desert.faces)
	# every gable, chimney and shop front as it really is, not only the plain boxes above
	var top := g.top
	var n: int = g.n
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		if maxf(a.y, maxf(b.y, c.y)) < 2.2:
			continue
		var many := mini(ceili(sqrt(maxf(a.distance_squared_to(b), maxf(b.distance_squared_to(c), c.distance_squared_to(a)))) / 1.6), 24)
		for j in many + 1:
			for k in many + 1 - j:
				var p := a + (b - a) * (float(j) / many) + (c - a) * (float(k) / many)
				var cell := int((p.z + g.half) * 0.5) * n + int((p.x + g.half) * 0.5)
				if p.y > top[cell]:
					top[cell] = p.y
	g.top = top
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		faces.append(Vector3(c.x * 600.0, 0, c.y * 600.0))
	g.landing_mesh = TriangleMesh.new()
	g.landing_mesh.create_from_faces(faces)
	for p in west.perch_free:
		g.perches.append(West.to_world(p))
	g.perches.append_array(desert.tops)
	ground = g
	m.grounds[NAME] = g


# ---------------------------------------------------------------- arriving and leaving

func enter(yes: bool) -> void:
	if yes == here:
		return
	here = yes
	town.visible = yes
	out_there.visible = yes
	var env: Environment = m.env
	var sun: DirectionalLight3D = m.sun
	if yes:
		for key in ["volumetric_fog_enabled", "volumetric_fog_density", "volumetric_fog_albedo", "volumetric_fog_anisotropy",
				"volumetric_fog_length", "volumetric_fog_detail_spread", "volumetric_fog_ambient_inject", "volumetric_fog_sky_affect",
				"volumetric_fog_temporal_reprojection_amount", "ssao_enabled", "ssao_radius", "ssao_intensity", "tonemap_exposure",
				"glow_intensity", "glow_bloom", "glow_hdr_threshold", "fog_aerial_perspective", "fog_sun_scatter", "fog_sky_affect",
				"adjustment_saturation", "adjustment_contrast", "ambient_light_sky_contribution", "ambient_light_color"]:
			_kept[key] = env.get(key)
		_kept["sun_fog"] = sun.light_volumetric_fog_energy
		_kept["sun_far"] = sun.directional_shadow_max_distance
		_kept["sun_bias"] = sun.shadow_bias
		_kept["sun_blur"] = sun.shadow_blur
		_kept["lift"] = m.flock.lift
		_kept["floor"] = m.flock.floor_h
		env.ambient_light_sky_contribution = 0.45
		env.volumetric_fog_density = 0.0003
		env.volumetric_fog_albedo = Color(0.95, 0.78, 0.56)
		env.volumetric_fog_anisotropy = 0.4
		env.volumetric_fog_length = 250.0
		env.volumetric_fog_detail_spread = 1.6
		env.volumetric_fog_ambient_inject = 0.05
		env.volumetric_fog_sky_affect = 1.0
		env.volumetric_fog_temporal_reprojection_amount = 0.92
		env.ssao_enabled = true
		env.ssao_radius = 2.4
		env.ssao_intensity = 2.2
		env.tonemap_exposure = 0.98
		env.glow_intensity = 0.3
		env.glow_bloom = 0.05
		env.glow_hdr_threshold = 1.0
		env.fog_aerial_perspective = 0.5
		env.fog_sun_scatter = 0.2
		env.adjustment_saturation = 0.88
		env.adjustment_contrast = 1.05
		sun.shadow_enabled = true
		sun.light_volumetric_fog_energy = 2.6
		sun.directional_shadow_max_distance = 300.0
		sun.shadow_bias = 0.05
		sun.shadow_blur = 1.2
		m.flock.lift = 34.0
		m.flock.floor_h = 7.0
		m.flock.perch_at = _roost_points()
		_dip_wait = 25.0
		_slow = 0.0
		set_dust(dust_level, false)
	else:
		if busy():
			stop_ride(false)
		law.settle()
		for key in _kept:
			if key in env:
				env.set(key, _kept[key])
		sun.light_volumetric_fog_energy = _kept.sun_fog
		sun.directional_shadow_max_distance = _kept.sun_far
		sun.shadow_bias = _kept.sun_bias
		sun.shadow_blur = _kept.sun_blur
		m.flock.lift = 46.0
		m.flock.floor_h = 14.0
		m.flock.perch_at = PackedVector3Array()
		m.flock.follow = Vector3.ZERO
		m.flock.roam = 1.0
		m.flock.hurry = 1.0
		m.flock.org = Vector3.ZERO
		RenderingServer.environment_set_volumetric_fog_volume_size(64, 64)
	ear.enter(yes)


var _roost := PackedVector3Array()

func _roost_points() -> PackedVector3Array:
	if _roost.is_empty():
		var list := Array(west.perches)
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for i in range(list.size() - 1, 0, -1):
			var j := r.randi_range(0, i)
			var keep = list[i]
			list[i] = list[j]
			list[j] = keep
		for p: Vector3 in list:
			_roost.append(West.to_world(p) + Vector3.UP * 0.35)
	return _roost


func set_dust(k: int, chosen := true) -> void:
	dust_level = clampi(k, Dust.NONE, Dust.LOTS)
	if chosen:
		chose_dust = true
	dust.set_level(dust_level)
	if here:
		m.env.volumetric_fog_enabled = dust.beams()
		if dust.beams():
			var l: Dictionary = Dust.LEVELS[dust_level]
			RenderingServer.environment_set_volumetric_fog_volume_size(l.grid, l.deep)
			RenderingServer.environment_set_volumetric_fog_filter_active(true)


# ---------------------------------------------------------------- the light of the hour

func apply_sky(p: Dictionary, sd: Vector3, night: float, wind: float) -> void:
	var env: Environment = m.env
	var st: float = dust.storm
	var dim := lerpf(1.0, 0.42, night)
	var low: float = clampf(1.0 - (rad_to_deg(asin(sd.y)) - 3.0) / 14.0, 0.0, 1.0)
	m.sky_mat.set_shader_parameter("stars", maxf(smoothstep(0.55, 1.0, m.ev), float(p.stars)) * (1.0 - st))
	env.ambient_light_energy = lerpf(float(p.fill), 0.72, night) * lerpf(1.0, 0.9, st)
	# dust and dirt throw warm light into the shade
	env.ambient_light_color = Color(0.84, 0.70, 0.55).lerp(Color(0.30, 0.31, 0.42), maxf(night, smoothstep(0.5, 1.0, float(p.stars))))
	# in a storm the air closes in, but never so far that the street is lost
	env.fog_density += 0.0062 * st * (1.0 if dust_level > Dust.NONE else 0.0)
	env.fog_sky_affect = 0.86 * st
	if st > 0.0:
		var sand := Color(0.80, 0.59, 0.37) * lerpf(0.95, 0.3, maxf(night, float(p.stars)))
		env.fog_light_color = env.fog_light_color.lerp(sand, st * 0.8)
		m.sun.light_energy *= 1.0 - 0.45 * st
	var lit: Color = env.fog_light_color.lerp(p.sun, 0.35) * lerpf(1.02, 0.5, night) * (0.45 if float(p.stars) > 0.5 else 1.0)
	var shade: Color = env.fog_light_color.lerp(p.mid, 0.4) * 0.6 * dim * (0.45 if float(p.stars) > 0.5 else 1.0)
	var glow_ := lerpf(float(p.lamps), 1.35, maxf(night, low * 0.4)) + st * 0.3
	# the dust is the colour of the street, whatever the sky does
	var clay := Color(1.0, 0.83, 0.62)
	dust.light(sd, lit * clay, shade * clay, env.fog_light_color)
	train.light(lit, shade, sd, glow_)
	dust.thin = 1.0 - 0.72 * maxf(smoothstep(0.4, 1.0, float(p.stars)), night * 0.7)
	var glow := glow_
	wood_mat.set_shader_parameter("lamps", glow)
	wood_mat.set_shader_parameter("day", dim * (0.3 if float(p.stars) > 0.5 else 1.0))
	for i in lamps.size():
		lamps[i].light_energy = (0.7 + 1.5 * glow) * (0.93 + 0.07 * sin(clock * 9.0 + i * 2.0) * sin(clock * 5.3 + i))
	horse_mat.set_shader_parameter("fill", 0.26 * dim * (0.4 if float(p.stars) > 0.5 else 1.0))
	horse_mat.set_shader_parameter("clock", clock)
	for mat in [man_mat, gun_mat]:
		mat.set_shader_parameter("fill", 0.26 * dim * (0.4 if float(p.stars) > 0.5 else 1.0))
	law.feather_mat.set_shader_parameter("day", dim * (0.4 if float(p.stars) > 0.5 else 1.0))
	# far rock fades into the same air as the sky behind it, by night too
	var air: Color = env.fog_light_color.lerp(p.horizon, 0.5).lerp((p.horizon as Color).lerp(p.mid, 0.6), maxf(night, smoothstep(0.5, 1.0, float(p.stars))) * (1.0 - st))
	desert.light(air, st if dust_level > Dust.NONE else 0.0, dim, sd, (p.horizon as Color).lerp(p.sun, 0.4) * dim)
	grass_mat.set_shader_parameter("clock", clock)
	grass_mat.set_shader_parameter("wind", dust.gust + wind * 0.4)


# ---------------------------------------------------------------- every frame

func step(dt: float) -> void:
	if not here:
		return
	clock += dt
	dust.less_motion = m.calm.less_motion
	dust.storm_on = m.preset == "storm coming"
	if riding:
		_ride_input(dt)
	else:
		_wander(dt)
	horse.step(dt)
	law.step(dt)
	_keep_in()
	if driving:
		_drive_input()
	train.step(dt, [horse.pos, law.man.pos])
	var v: Vector3 = horse.forward() * horse.speed * S
	horse_mat.set_shader_parameter("flow", Vector3(0, 0.012, 0.030).rotated(Vector3.UP, horse.yaw) * clampf(absf(horse.speed), 0.0, 11.0) + Dust.WIND * 0.03 * dust.gust)
	for s in horse.steps:
		var at := West.to_world(s[0])
		if not s[2]:
			dust.hoof(at, s[1], -v.normalized(), absf(horse.speed))
		ear.hoof(at, s[1], s[2])
	horse.steps.clear()
	_swing(dt)
	_flock(dt)
	dust.step(dt, m.cam.global_position)
	ear.step(dt)
	_mind_speed(dt)


# The horse and the sheriff turn along the edge of the prairie by themselves. This only makes sure.
func _keep_in() -> void:
	for who in [horse, law.man]:
		var off: Vector3 = (who.pos - West.MIDDLE) * Vector3(1, 0, 1)
		if off.length() > LIMIT / S:
			off = off.normalized() * (LIMIT / S)
			who.pos.x = West.MIDDLE.x + off.x
			who.pos.z = West.MIDDLE.z + off.z


# Hanging signs, the saloon's doors and the church bell all move by themselves.
func _swing(dt: float) -> void:
	var gust: float = dust.gust
	for s in signs:
		var push := gust * gust * (0.55 + 0.45 * sin(clock * 0.9 + s.seed)) * 1.5 + 0.9 * gust * sin(clock * 2.3 + s.seed * 3.0)
		s.v += (push - s.a * 16.0 - s.v * 0.5) * dt
		var was: float = s.side
		s.side = signf(s.v)
		s.a = clampf(s.a + s.v * dt, -0.5, 0.5)
		s.node.transform = s.rest * Transform3D(Basis(Vector3.RIGHT, s.a), Vector3.ZERO)
		if s.side != was:  # it swings back, and the hook complains
			if absf(s.a - s.turned) > 0.035:
				ear.creak(West.to_world(s.rest.origin), absf(s.a - s.turned) * 6.0)
			s.turned = s.a
	for d in doors:
		var push := 0.9 * gust * sin(clock * 1.4 + float(d.side)) * maxf(sin(clock * 0.23), 0.0)
		d.v += (push - float(d.a) * 9.0 - d.v * 1.1) * dt
		d.a = clampf(d.a + d.v * dt, -0.9, 0.9)
		d.node.transform = d.rest * Transform3D(Basis(Vector3.UP, float(d.side) * 0.12 + d.a), Vector3.ZERO)
	# it rings when a wing passes close by the belfry
	if bell_t >= 0.0:
		bell_t += dt
		bell.rotation.z = sin(bell_t * 3.6) * 0.42 * exp(-bell_t * 0.5)
		if bell_t > 9.0:
			bell_t = -1.0
	elif m.pilot.mode != m.Pilot.NONE and bell and m.pilot.pos.distance_to(bell.global_position) < 9.0:
		bell_t = 0.0
		ear.bell(bell.global_position)


# The flock keeps over you when you ride. Now and then, when you do not, it sweeps low.
func _flock(dt: float) -> void:
	var f: Flock = m.flock
	var w := West.to_world(horse.pos)
	if riding:
		var ahead: Vector3 = w + horse.forward() * horse.speed * S * 1.5
		f.follow = f.follow.move_toward(Vector3(ahead.x, 0, ahead.z), dt * 34.0)
		f.roam = move_toward(f.roam, 0.36, dt * 0.2)
		var lag := Vector2(f.center.x - ahead.x, f.center.z - ahead.z).length()
		f.hurry = lerpf(f.hurry, 1.0 + 0.45 * smoothstep(3.0, 10.0, horse.speed) + 0.5 * smoothstep(35.0, 120.0, lag), minf(dt, 1.0))
		f.lift = move_toward(f.lift, 27.0, dt * 4.0)
	elif driving:
		# they go along with the train
		var nose: Vector3 = West.to_world(train.cars[0].pos + train.cars[0].dir * train.speed * 1.5)
		f.follow = f.follow.move_toward(Vector3(nose.x, 0, nose.z), dt * 34.0)
		f.roam = move_toward(f.roam, 0.36, dt * 0.2)
		var lag := Vector2(f.center.x - nose.x, f.center.z - nose.z).length()
		f.hurry = lerpf(f.hurry, 1.0 + 0.45 * smoothstep(3.0, 10.0, train.speed) + 0.5 * smoothstep(35.0, 120.0, lag), minf(dt, 1.0))
		f.lift = move_toward(f.lift, 30.0, dt * 4.0)
	elif law.on:
		# over the street in front of him, where he can see them
		var a: float = law.cam_yaw
		var ahead: Vector3 = West.to_world(law.man.pos) - Vector3(sin(a), 0, cos(a)) * 62.0
		f.follow = f.follow.move_toward(Vector3(ahead.x, 0, ahead.z), dt * 16.0)
		f.roam = move_toward(f.roam, 0.45, dt * 0.2)
		f.hurry = move_toward(f.hurry, 1.0, dt * 0.2)
		f.lift = move_toward(f.lift, 30.0, dt * 4.0)
	else:
		f.follow = f.follow.move_toward(Vector3.ZERO, dt * 12.0)
		f.roam = move_toward(f.roam, 0.8, dt * 0.1)
		f.hurry = move_toward(f.hurry, 1.0, dt * 0.2)
		_dip_wait -= dt
		if _dip_wait < 0.0 and _dip <= 0.0:
			_dip = 13.0
			_dip_wait = rng.randf_range(38.0, 70.0)
		_dip = maxf(_dip - dt, 0.0)
		f.lift = move_toward(f.lift, 13.0 if _dip > 0.0 else 34.0, dt * 9.0)
	# its grid of neighbours goes where it goes
	f.org = Vector3(roundf(f.center.x / 24.0) * 24.0, 0, roundf(f.center.z / 24.0) * 24.0)


# After each step of the flock: birds slide up over the houses, and wings near the ground raise dust.
func after_flock() -> void:
	if not here:
		return
	var f: Flock = m.flock
	var g := ground
	var top: PackedFloat32Array = g.top
	var half: float = g.half
	var n: int = g.n
	var py := f.py
	var px := f.px
	var pz := f.pz
	var vy := f.vy
	var i := _odd
	_odd = (_odd + 1) % 3
	var puffs := 3
	var nn := f.n
	var changed := false
	while i < nn:
		var y := py[i]
		if y < 26.0 and f.landed[i] == 0:
			var cx := int((px[i] + half) * 0.5)
			var cz := int((pz[i] + half) * 0.5)
			if cx >= 0 and cz >= 0 and cx < n and cz < n:
				var h := top[cz * n + cx]
				if y < 11.0 and h < 8.0:
					h = maxf(h, train.top_at(West.to_town(Vector3(px[i], 0, pz[i])), 0.6) * S)
				if h > 1.5 and y < h + 2.0 and not f.roosting:
					vy[i] = maxf(vy[i], minf((h + 3.0 - y) * 2.5, 14.0))
					if y < h:
						py[i] = y + minf(h - y, 0.9)
					changed = true
				elif h < 0.7 and y < 8.0 and puffs > 0 and rng.randf() < 0.12:
					puffs -= 1
					dust.wings(Vector3(px[i], 0, pz[i]), Vector3(f.vx[i], 0, f.vz[i]), 1.0 - y / 9.0)
		i += 3
	if changed:
		f.py = py
		f.vy = vy
	if m.pilot.mode != m.Pilot.NONE:
		var p: Vector3 = m.pilot.pos
		var roof: float = train.top_at(West.to_town(p), 0.5) * S + 0.6
		if roof > 0.7 and p.y < roof:  # up and over the train
			m.pilot.pos.y = minf(roof, p.y + 0.8)
		var up: float = p.y - ground.height(p.x, p.z)
		if up < 5.0 and m.pilot.speed > 4.0 and ground.height(p.x, p.z) < 0.7 and rng.randf() < 0.55:
			dust.wings(p, m.pilot.vel, 1.3 * (1.0 - up / 6.0))


# If the picture stutters for a while, turn the dust down a step, once, and say so. Never against
# a choice of yours.
func _mind_speed(dt: float) -> void:
	if chose_dust or m.test_mode or dust_level <= Dust.LITTLE or clock < 8.0 or not m.get_window().has_focus():
		return
	_slow = maxf(_slow + (dt if Engine.get_frames_per_second() < 38.0 else -dt), 0.0)
	if _slow > 7.0:
		_slow = 0.0
		set_dust(dust_level - 1, false)
		m.show_dust()
		m._say("I turned the dust down a little, to keep things smooth", 0.0)


# ---------------------------------------------------------------- the horse on his own

const DRINK := [[Vector3(-7.6, 0, -7.0), 1.571], [Vector3(-7.6, 0, -28.0), 1.571], [Vector3(7.6, 0, -25.5), -1.571]]

func _wander(dt: float) -> void:
	horse.steer = 0.0
	horse.go = 0.0
	if not going:
		rest -= dt
		var want: float = [0.0, 1.0, 0.62][_doing]
		horse.graze = move_toward(horse.graze, want, dt * 0.45)
		horse.look = lerpf(horse.look, sin(clock * 0.23) * sin(clock * 0.61 + 1.0) * 0.7, minf(dt * 0.8, 1.0))
		if rest <= 1.6:
			horse.graze = move_toward(horse.graze, 0.0, dt * 1.2)
		if rest <= 0.0:
			_choose()
		return
	horse.graze = move_toward(horse.graze, 0.0, dt * 0.6)
	horse.look = lerpf(horse.look, 0.0, minf(dt, 1.0))
	var to: Vector3 = (goal - horse.pos) * Vector3(1, 0, 1)
	var d := to.length()
	if d < _closest - 0.15:
		_closest = d
		_stuck = 0.0
	else:
		_stuck += dt
	if d < 0.9 + absf(horse.speed) * 0.4 or _stuck > 7.0:
		going = false
		rest = rng.randf_range(9.0, 26.0) if _stuck <= 7.0 else 1.0
		if _stuck > 7.0:
			_doing = 0
		return
	var off := angle_difference(horse.yaw, atan2(-to.x, -to.z))
	horse.steer = clampf(-off * 1.7, -1.0, 1.0)
	horse.pace = 1 if d > 26.0 and absf(off) < 0.5 and _far else 0
	horse.go = lerpf(1.0, 0.35, smoothstep(0.7, 1.6, absf(off))) * (1.0 if horse.pace == 1 else smoothstep(0.0, 2.5, d) * 0.5 + 0.5)


var _far := false

func _choose() -> void:
	going = true
	_stuck = 0.0
	_closest = INF
	_doing = 0
	_far = rng.randf() < 0.4
	var k := rng.randf()
	if k < 0.24:
		var spot: Array = DRINK[rng.randi() % DRINK.size()]
		goal = spot[0]
		_doing = 2
	elif k < 0.55 and horse.pos.z > -45.0:
		goal = Vector3(rng.randf_range(-13, 13), 0, rng.randf_range(24, 46))  # grass at the near end of town
		_doing = 1
	else:
		goal = Vector3(rng.randf_range(-4.5, 3.5), 0, clampf(horse.pos.z + rng.randf_range(-42, 34), -108, 10))


# ---------------------------------------------------------------- riding him

func start_ride() -> void:
	if not here or riding:
		return
	if m.menu.visible:
		m.toggle_menu()
	if busy():
		m.soft_cut()
		_leave()
	else:
		was_flying = m.pilot.mode
		m.soft_cut()
		m.stop_flying()
	riding = true
	going = false
	rest = 4.0
	_steer = 0.0
	m.look_yaw = 0.0
	m.look_pitch = 0.0
	cam_yaw = horse.yaw
	cam_turn = 0.0
	cam_near = 1.0
	camera(1.0)
	m.show_ride_hint()


# Down from the sky or the saddle into the sheriff's boots.
func start_law() -> void:
	if not here or law.on:
		return
	if m.menu.visible:
		m.toggle_menu()
	if busy():
		m.soft_cut()
		_leave()
	else:
		was_flying = m.pilot.mode
		m.soft_cut()
		m.stop_flying()
	m.look_yaw = 0.0
	m.look_pitch = 0.0
	law.start()
	m.show_ride_hint()


# Up into the engine: from here on you are the driver.
func start_train() -> void:
	if not here or driving:
		return
	if m.menu.visible:
		m.toggle_menu()
	if busy():
		m.soft_cut()
		_leave()
	else:
		was_flying = m.pilot.mode
		m.soft_cut()
		m.stop_flying()
	driving = true
	in_cab = false
	train.take_over()
	m.look_yaw = 0.0
	m.look_pitch = 0.0
	camera(1.0)
	m.show_ride_hint()


# Is one of the three you: the rider, the sheriff or the driver?
func busy() -> bool:
	return riding or law.on or driving


# Stop being whichever of them you are.
func _leave() -> void:
	if riding:
		_let_go()
	elif law.on:
		law.stop()
	elif driving:
		driving = false
		train.hand_back()


func _let_go() -> void:
	riding = false
	horse.go = 0.0
	horse.steer = 0.0
	going = false
	_doing = 0
	rest = 5.0


# Off his back, or out of his boots: you are the bird again, or the watcher you were before.
func stop_ride(back := true) -> void:
	if not busy():
		return
	_leave()
	if not back:
		return
	m.soft_cut()
	m.look_yaw = 0.0
	m.look_pitch = 0.0
	if was_flying != m.Pilot.NONE:
		m.start_flying(was_flying)
		m._place_camera(1.0)
	else:
		var off: Vector3 = m.cam.global_position - m.flock.center
		m.yaw = atan2(off.x, off.z)
		m.focus = m.flock.center
		m.idle = 0.0
		m._place_camera(1.0)
	m.end_ride_hint()


func switch() -> void:
	if riding:
		stop_ride()
	else:
		start_ride()


func switch_law() -> void:
	if law.on:
		stop_ride()
	else:
		start_law()


func switch_train() -> void:
	if driving:
		stop_ride()
	else:
		start_train()


# W and S, or the triggers and the left stick.
func _drive_input() -> void:
	var want := 0.0
	if not drive.is_empty():
		want = drive.get("go", 0.0)
	elif not m.menu.visible:
		if m.pad_active:
			want = clampf(m.pad_rt_v - m.pad_lt_v - m._stick(m.pad_walk).y, -1.0, 1.0)
		else:
			want = m._key_axis(KEY_S, KEY_DOWN, KEY_W, KEY_UP)
	train.throttle = want


func blow_whistle() -> void:
	if driving:
		train.blow()
		ear.my_whistle()


func ring_bell() -> void:
	if driving:
		ear.my_bell()


# Out of the cab window, or behind the engine.
func switch_cab() -> void:
	if driving:
		m.soft_cut()
		in_cab = not in_cab
		m.look_yaw = 0.0
		m.look_pitch = 0.0
		camera(1.0)


func _ride_input(dt: float) -> void:
	horse.graze = move_toward(horse.graze, 0.0, dt * 1.6)
	horse.look = lerpf(horse.look, 0.0, minf(dt * 2.0, 1.0))
	var want := Vector2.ZERO
	var pace := 1
	if not ride.is_empty():
		want = ride.get("want", Vector2.ZERO)
		pace = ride.get("pace", 1)
	elif not m.menu.visible:
		if m.pad_active:
			var st: Vector2 = m._stick(m.pad_walk)
			want = Vector2(st.x, -st.y)
			if absf(want.y) > 0.05:
				want.y = signf(want.y) * maxf(absf(want.y), 0.45)
			pace = 2 if m.pad_rt_v > 0.35 else (0 if m.pad_lt_v > 0.35 else 1)
		else:
			want.x = m._key_axis(KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT)
			want.y = m._key_axis(KEY_S, KEY_DOWN, KEY_W, KEY_UP)
			pace = 2 if Input.is_physical_key_pressed(KEY_SHIFT) else (0 if Input.is_physical_key_pressed(KEY_CTRL) else 1)
	_steer = move_toward(_steer, want.x, dt * (3.0 if absf(want.x) > 0.05 else 4.5))
	horse.steer = _steer
	horse.go = want.y
	horse.pace = pace


func jump() -> void:
	if riding:
		horse.jump()
	else:
		blow_whistle()


func rear() -> void:
	if riding:
		horse.rear()
	elif law.on:
		law.reload()
	else:
		ring_bell()


# The riding camera: level, and slow to turn. It keeps the horse in the same place in the picture
# and never copies his bounce, his lean, his jumps or his rearing.
func camera(dt: float) -> void:
	if law.on:
		law.camera(dt)
		return
	if driving:
		_train_camera(dt)
		return
	var snap := dt >= 1.0
	if snap:
		cam_yaw = horse.yaw
		cam_turn = 0.0
	else:
		m._ease_look(dt)
		# a soft spring that never overshoots
		var off := angle_difference(cam_yaw, horse.yaw)
		var w := 2.1
		cam_turn += (off * w * w - cam_turn * 2.0 * w) * dt
		cam_turn = clampf(cam_turn, -1.1, 1.1)
		cam_yaw = wrapf(cam_yaw + cam_turn * dt, -PI, PI)
	var w3 := West.to_world(horse.pos)
	var base: float = west.floor_at(horse.pos.x, horse.pos.z).x * S
	cam_y = base if snap else lerpf(cam_y, base, minf(dt * 1.8, 1.0))
	var at := Vector3(w3.x, cam_y + 3.1, w3.z)
	cam_at = at if snap else Vector3(lerpf(cam_at.x, at.x, minf(dt * 9.0, 1.0)), at.y, lerpf(cam_at.z, at.z, minf(dt * 9.0, 1.0)))
	var a: float = cam_yaw + m.look_yaw
	var up: float = clampf(0.17 + m.look_pitch, -0.12, 1.1)
	var back := Vector3(sin(a) * cos(up), sin(up), cos(a) * cos(up))
	var goal_ := cam_at + back * ride_dist
	# come closer, gently, when a wall is in the way, right up to the saddle if need be
	var k: float = west.clear(West.to_town(cam_at), West.to_town(goal_), 0.24)
	k = maxf(k, 0.05)
	if snap:
		cam_near = k
	else:  # gently, whatever happens
		cam_near += clampf((k - cam_near) * (6.0 if k < cam_near else 1.1), -1.3, 0.8) * dt
	var p := cam_at + back * ride_dist * cam_near
	p.y += 0.6 * (1.0 - smoothstep(0.05, 0.4, cam_near))  # up over the saddle when there is no room behind him
	p.y = maxf(p.y, 0.7)
	m.cam.global_position = p
	var look := cam_at + Vector3(0, 0.55, 0) - Vector3(sin(a), 0, cos(a)) * 3.0
	m.cam.look_at(look, Vector3.UP)


# Behind the engine and well above it, so that you see the track ahead over its stack. Always
# level, slow to come round, and it never copies the rocking of the cars.
func _train_camera(dt: float) -> void:
	var snap := dt >= 1.0
	var engine: Dictionary = train.cars[0]
	var heading := atan2(-engine.dir.x, -engine.dir.z)
	if snap:
		cam_yaw = heading
		cam_turn = 0.0
	else:
		m._ease_look(dt)
		var off := angle_difference(cam_yaw, heading)
		var w := 3.4 if in_cab else 2.1
		cam_turn += (off * w * w - cam_turn * 2.0 * w) * dt
		cam_turn = clampf(cam_turn, -1.1, 1.1)
		cam_yaw = wrapf(cam_yaw + cam_turn * dt, -PI, PI)
	var a: float = cam_yaw + m.look_yaw
	var right := Vector3(cos(heading), 0, -sin(heading))
	if in_cab:
		# leaning out of the window on the right-hand side, past the boiler
		var eye := West.to_world(engine.pos + right * 1.78 - engine.dir * 1.98 + Vector3.UP * 2.80)
		m.cam.global_position = eye
		m.cam.global_basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, clampf(-0.05 - m.look_pitch, -0.7, 0.6))
		cam_at = eye
		_lift = 0.0
		return
	cam_at = West.to_world(engine.pos) + Vector3(0, 4.6, 0)
	var up: float = clampf(0.34 + m.look_pitch, 0.02, 1.2)
	var back := Vector3(sin(a) * cos(up), sin(up), cos(a) * cos(up))
	var goal_ := cam_at + back * train_dist
	var k: float = maxf(west.clear(West.to_town(cam_at), West.to_town(goal_), 0.24), 0.25)
	cam_near = k if snap else cam_near + clampf((k - cam_near) * (6.0 if k < cam_near else 1.1), -1.3, 0.8) * dt
	var p := cam_at + back * train_dist * cam_near
	# up and over the roofs of its own coaches
	var roof: float = train.top_at(West.to_town(p), 1.2) * S
	var need := maxf(roof + 1.6 - p.y, 0.0) if roof > 0.0 else 0.0
	_lift = need if snap else lerpf(_lift, need, minf(dt * 3.0, 1.0))
	p.y = maxf(p.y + _lift, 0.9)
	m.cam.global_position = p
	m.cam.look_at(cam_at + Vector3(0, 0.8, 0) - Vector3(sin(a), 0, cos(a)) * 7.0, Vector3.UP)
