extends Node3D
## Murmuration: an evening over a marsh, and a sky full of starlings.

enum { FLY, ROOST, NIGHT, DAWN }
const PHASE_NAMES := {FLY: "flying", ROOST: "roosting", NIGHT: "night", DAWN: "dawn"}

const SKIES := {
	"golden hour": {
		"zenith": Color(0.17, 0.25, 0.46), "mid": Color(0.55, 0.47, 0.58), "horizon": Color(1.0, 0.66, 0.36),
		"sun": Color(1.0, 0.78, 0.45), "cloud_lit": Color(1.0, 0.66, 0.46), "cloud_dark": Color(0.36, 0.3, 0.42),
		"cover": 0.38, "elev": 5.0, "az": 200.0, "glow": 1.0, "fog": 0.0026, "deep": Color(0.05, 0.05, 0.07),
		"light": 1.6, "wind": 0.25, "snow": false, "storm": false, "bird": Color(0.035, 0.03, 0.04),
	},
	"blue dusk": {
		"zenith": Color(0.08, 0.11, 0.27), "mid": Color(0.33, 0.3, 0.5), "horizon": Color(0.93, 0.55, 0.5),
		"sun": Color(1.0, 0.55, 0.42), "cloud_lit": Color(0.95, 0.55, 0.6), "cloud_dark": Color(0.2, 0.2, 0.33),
		"cover": 0.3, "elev": -1.5, "az": 160.0, "glow": 0.8, "fog": 0.003, "deep": Color(0.03, 0.035, 0.06),
		"light": 0.5, "wind": 0.15, "snow": false, "storm": false, "bird": Color(0.025, 0.025, 0.04),
	},
	"storm coming": {
		"zenith": Color(0.13, 0.15, 0.19), "mid": Color(0.3, 0.31, 0.35), "horizon": Color(0.95, 0.6, 0.32),
		"sun": Color(1.0, 0.62, 0.3), "cloud_lit": Color(0.75, 0.5, 0.35), "cloud_dark": Color(0.13, 0.14, 0.18),
		"cover": 0.72, "elev": 3.0, "az": 230.0, "glow": 1.0, "fog": 0.0036, "deep": Color(0.03, 0.035, 0.04),
		"light": 1.1, "wind": 0.85, "snow": false, "storm": true, "bird": Color(0.03, 0.03, 0.035),
	},
	"first snow": {
		"zenith": Color(0.3, 0.36, 0.5), "mid": Color(0.6, 0.6, 0.68), "horizon": Color(0.92, 0.8, 0.76),
		"sun": Color(1.0, 0.86, 0.72), "cloud_lit": Color(0.9, 0.85, 0.85), "cloud_dark": Color(0.5, 0.52, 0.6),
		"cover": 0.62, "elev": 4.0, "az": 190.0, "glow": 0.55, "fog": 0.0055, "deep": Color(0.07, 0.08, 0.1),
		"light": 0.8, "wind": 0.3, "snow": true, "storm": false, "bird": Color(0.04, 0.04, 0.05),
	},
}
const NIGHT_SKY := {
	"zenith": Color(0.01, 0.015, 0.045), "mid": Color(0.03, 0.04, 0.09), "horizon": Color(0.1, 0.1, 0.18),
	"sun": Color(0.5, 0.3, 0.3), "cloud_lit": Color(0.08, 0.08, 0.13), "cloud_dark": Color(0.03, 0.03, 0.06),
	"deep": Color(0.01, 0.012, 0.02), "bird": Color(0.01, 0.01, 0.015),
}
const ORDER := ["golden hour", "blue dusk", "storm coming", "first snow"]
const City := preload("res://city.gd")
const Lake := preload("res://lake.gd")
const MARSH := "the marsh"
const CITY := "old city rooftops"
const LAKE := "mountain lake"
const LINE := "No bird leads. Each one only watches a handful of neighbours, and the whole sky moves as one."

var flock: Flock
var falcon: Falcon
var env: Environment
var sky_mat := ShaderMaterial.new()
var bird_mat := ShaderMaterial.new()
var bird_mat_m: ShaderMaterial
var falcon_mat := ShaderMaterial.new()
var falcon_mat_m: ShaderMaterial
var water_mat := ShaderMaterial.new()
var reed_mat := ShaderMaterial.new()
var land_mat := ShaderMaterial.new()
var city_mat := ShaderMaterial.new()
var mist_mat := ShaderMaterial.new()
var marsh := Node3D.new()
var marsh_mirror := Node3D.new()
var rooftops := MeshInstance3D.new()
var city_mirror := MeshInstance3D.new()
var lake := Node3D.new()
var lake_mirror := Node3D.new()
var shore_mat := ShaderMaterial.new()
var range_mat := ShaderMaterial.new()
var pine_mat := ShaderMaterial.new()
var lake_mist_mat: ShaderMaterial
var rain: GPUParticles3D
var wet := 0.0
var settled := 0.0
var place := MARSH
var place_buttons := {}
var sun: DirectionalLight3D
var cam: Camera3D
var snow: GPUParticles3D
var sound: Node

var yaw := 0.0
var cam_h := 7.0
var dist := 125.0
var focus := Flock.HOME
var idle := 0.0
var mouse_idle := 0.0
var rdrag := false
var lhold := false
var mouse := Vector2.ZERO
var drag_vel := Vector2.ZERO

const STICK_DEADZONE := 0.2
const MOUSE_HINT := "Hold the mouse button to send a gust of wind.   Drag with the right button to walk around.   Press Esc for more."
const PAD_HINT := "Left stick to walk.   Right stick to look.   Hold A or RT for wind.   LB / RB to change sky.   Y to save a clip.   Start for more."
var pad_id := -1
var pad_active := false
var pad_walk := Vector2.ZERO
var pad_look := Vector2.ZERO
var pad_a := false
var pad_rt := false
var pitch := 0.0
var hint_tween: Tween
var menu_hint: Label
var menu_controls: Array[Control] = []

var ev := 0.0
var phase := FLY:
	set(value):
		phase = value
		Presence.update_activity(place + " · " + preset, PHASE_NAMES[phase])
var phase_t := 0.0
var auto_evening := true
var cursor_scares := true
var preset := "golden hour"
var pal_a: Dictionary
var pal_b: Dictionary
var pal_mix := 1.0
var clock := 0.0
var flash := 0.0
var flash_next := 8.0
var wave_cool := 0.0
var restless := 0.4
var count_k := 0.4
var sim_acc := 0.0

var ui: CanvasLayer
var menu: PanelContainer
var hint: Label
var msg: Label
var msg_tw: Tween
var sky_buttons := {}
var full_btn: Button
var sound_btn: CheckButton
var music: AudioStreamPlayer
var falcon_btn: CheckButton
var test_mode := false
var clip_toggle: CheckButton
var clips: Node


func _ready() -> void:
	Presence.update_activity(place + " · " + preset, PHASE_NAMES[phase])
	Engine.max_fps = 60
	test_mode = "--selftest" in OS.get_cmdline_user_args()
	pal_a = SKIES[preset]
	pal_b = SKIES[preset]
	_build_world()
	_build_ui()
	Input.joy_connection_changed.connect(_pad_connection_changed)
	var accept := InputEventJoypadButton.new()
	accept.device = -1
	accept.button_index = JOY_BUTTON_A
	if not InputMap.action_has_event("ui_accept", accept):
		InputMap.action_add_event("ui_accept", accept)
	_full_text()
	var s: Dictionary = SKIES[preset]
	yaw = deg_to_rad(s.az) + PI
	_apply_sky(0.0)
	_place_camera(1.0)
	_say("evening over the marsh", 1.5)
	if test_mode:
		var tr: Node = load("res://selftest.gd").new()
		add_child(tr)


# ---------------------------------------------------------------- world

func _build_world() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.95
	env.fog_enabled = true
	env.fog_density = 0.0026
	env.fog_aerial_perspective = 0.75
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = false
	add_child(sun)

	cam = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.3
	cam.far = 6000.0
	add_child(cam)
	cam.current = true

	var mirror := Node3D.new()
	mirror.name = "Mirror"
	mirror.scale = Vector3(1, -1, 1)
	add_child(mirror)

	# starlings
	flock = Flock.new()
	bird_mat.shader = load("res://shaders/bird.gdshader")
	bird_mat_m = bird_mat.duplicate()
	bird_mat_m.set_shader_parameter("mirror_sign", -1.0)
	var bi := MultiMeshInstance3D.new()
	bi.multimesh = flock.mm
	bi.material_override = bird_mat
	bi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bi)
	var bim := MultiMeshInstance3D.new()
	bim.multimesh = flock.mm
	bim.material_override = bird_mat_m
	bim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mirror.add_child(bim)

	# the falcon
	falcon = Falcon.new()
	falcon_mat.shader = bird_mat.shader
	falcon_mat.set_shader_parameter("flap_rate", 3.2)
	falcon_mat.set_shader_parameter("flap_amp", 0.6)
	falcon_mat_m = falcon_mat.duplicate()
	falcon_mat_m.set_shader_parameter("mirror_sign", -1.0)
	var fi := MultiMeshInstance3D.new()
	fi.multimesh = falcon.mm
	fi.material_override = falcon_mat
	add_child(fi)
	var fim := MultiMeshInstance3D.new()
	fim.multimesh = falcon.mm
	fim.material_override = falcon_mat_m
	mirror.add_child(fim)

	# water
	water_mat.shader = load("res://shaders/water.gdshader")
	var wm := PlaneMesh.new()
	wm.size = Vector2(4200, 4200)
	var wi := MeshInstance3D.new()
	wi.mesh = wm
	wi.material_override = water_mat
	wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wi)

	# land and trees
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lm := Meshes.land(rng)
	add_child(marsh)
	mirror.add_child(marsh_mirror)
	land_mat.shader = preload("res://shaders/marsh.gdshader")
	for parent in [marsh, marsh_mirror]:
		var li := MeshInstance3D.new()
		li.mesh = lm
		li.material_override = land_mat
		li.position.y = 0.35
		li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(li)

	# reed beds
	reed_mat.shader = load("res://shaders/reed.gdshader")
	var spots: Array = []
	_reed_patch(spots, rng, flock.roost_c, flock.roost_r, 1500)
	for k in 7:
		var a := rng.randf() * TAU
		var r := rng.randf_range(40.0, 170.0)
		_reed_patch(spots, rng, Vector3(cos(a) * r, 0, sin(a) * r), rng.randf_range(10.0, 30.0), rng.randi_range(120, 380))
	for k in 3400:
		var th := rng.randf() * TAU
		var r := Meshes.shore_radius(th) - pow(rng.randf(), 2.0) * 34.0 + 2.0
		spots.append(Vector3(cos(th) * r, 0, sin(th) * r))
	var variants := 3
	for v in variants:
		var mesh := Meshes.reed_clump(rng)
		var mmr := MultiMesh.new()
		mmr.transform_format = MultiMesh.TRANSFORM_3D
		mmr.mesh = mesh
		var mine: Array = []
		for idx in spots.size():
			if idx % variants == v:
				mine.append(spots[idx])
		mmr.instance_count = mine.size()
		for idx in mine.size():
			var tf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), mine[idx])
			mmr.set_instance_transform(idx, tf)
		for parent in [marsh, marsh_mirror]:
			var ri := MultiMeshInstance3D.new()
			ri.multimesh = mmr
			ri.material_override = reed_mat
			ri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(ri)

	# Low, slowly folding layers above the water, drawn after its reflection.
	mist_mat.shader = preload("res://shaders/mist.gdshader")
	mist_mat.render_priority = 2
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(1200, 1200)
	sheet.subdivide_depth = 95
	sheet.subdivide_width = 95
	for j in 4:
		var bank := MeshInstance3D.new()
		bank.mesh = sheet
		bank.position.y = 1.2 + j * 1.45
		bank.material_override = mist_mat
		bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marsh.add_child(bank)

	city_mat.shader = preload("res://shaders/city.gdshader")
	rooftops.mesh = City.new().build()
	city_mirror.mesh = rooftops.mesh
	for instance in [rooftops, city_mirror]:
		instance.visible = false
		instance.material_override = city_mat
	city_mirror.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rooftops)
	mirror.add_child(city_mirror)
	_build_lake(mirror, sheet)
	sun.directional_shadow_max_distance = 260.0
	sun.shadow_bias = 0.045

	# snow
	snow = GPUParticles3D.new()
	snow.amount = 8500
	snow.lifetime = 9.0
	snow.preprocess = 9.0
	snow.visibility_aabb = AABB(Vector3(-80, -40, -80), Vector3(160, 80, 160))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(70, 2, 70)
	pm.direction = Vector3(0.2, -1, 0.1)
	pm.spread = 15.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 3.0
	pm.gravity = Vector3(0.4, -0.6, 0.2)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 6.0
	snow.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.95, 0.95, 1.0, 0.8)
	q.material = sm
	snow.draw_pass_1 = q
	snow.emitting = false
	sm.render_priority = 3
	add_child(snow)

	rain = GPUParticles3D.new()
	rain.emitting = false
	rain.amount = 14000
	rain.lifetime = 2.0
	rain.preprocess = 1.8
	rain.visibility_aabb = AABB(Vector3(-85,-100,-85),Vector3(170,110,170))
	var shower := ParticleProcessMaterial.new()
	shower.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	shower.emission_box_extents = Vector3(64,2,64)
	shower.direction = Vector3(0.16,-1,0.035)
	shower.spread = 2
	shower.initial_velocity_min = 34
	shower.initial_velocity_max = 42
	shower.gravity = Vector3(0,-3,0)
	rain.process_material = shower
	var streak := QuadMesh.new()
	streak.size = Vector2(0.022,0.87)
	var drop := sm.duplicate() as StandardMaterial3D
	drop.albedo_color = Color(0.72,0.83,1,0.29)
	drop.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	streak.material = drop
	rain.draw_pass_1 = streak
	add_child(rain)

	sound = load("res://sound.gd").new()
	add_child(sound)

	music = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://music/turning-flocks.mp3"):
		var song: AudioStreamMP3 = load("res://music/turning-flocks.mp3")
		song.loop = true
		music.stream = song
		music.volume_db = -8.0
		add_child(music)
		if not test_mode:
			music.play()

	clips = load("res://clips.gd").new()
	add_child(clips)
	clips.saved.connect(_on_clip_saved)
	clips.low_memory.connect(_clip_memory_warning)


func _build_lake(mirror: Node3D, sheet: PlaneMesh) -> void:
	var built := Lake.new()
	built.build()
	add_child(lake)
	mirror.add_child(lake_mirror)
	shore_mat.shader = preload("res://shaders/lake_land.gdshader")
	range_mat.shader = preload("res://shaders/mountain.gdshader")
	pine_mat.shader = preload("res://shaders/pine.gdshader")
	for parent in [lake, lake_mirror]:
		parent.visible = false
		for pair in [[built.shore_mesh, shore_mat], [built.mountain_mesh, range_mat]]:
			var mi := MeshInstance3D.new()
			mi.mesh = pair[0]
			mi.material_override = pair[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)
		# the far pines sit behind the shore rows, so the water never shows them
		for mm: MultiMesh in built.pine_near + ([built.pine_far] if parent == lake else []):
			var pi := MultiMeshInstance3D.new()
			pi.multimesh = mm
			pi.material_override = pine_mat
			pi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(pi)
	# two thin sheets of mist low over the water
	lake_mist_mat = mist_mat.duplicate()
	for j in 2:
		var bank := MeshInstance3D.new()
		bank.mesh = sheet
		bank.position.y = 0.9 + j * 1.3
		bank.material_override = lake_mist_mat
		bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lake.add_child(bank)


func _reed_patch(spots: Array, rng: RandomNumberGenerator, c: Vector3, r: float, k: int) -> void:
	for i in k:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var p := c + Vector3(cos(a) * d * 1.2, 0, sin(a) * d * 0.85)
		spots.append(p)


# ---------------------------------------------------------------- sky and light

func _lerp_pal(a: Dictionary, b: Dictionary, t: float, key: String):
	var x = a[key]
	var y = b[key]
	if x is Color:
		return (x as Color).lerp(y, t)
	if x is bool:
		return y if t > 0.5 else x
	return lerpf(x, y, t)


func _apply_sky(dt: float) -> void:
	pal_mix = minf(pal_mix + dt / 3.0, 1.0)
	var m := smoothstep(0.0, 1.0, pal_mix)
	var night := smoothstep(0.3, 1.0, ev)
	var p := {}
	for key in pal_b.keys():
		p[key] = _lerp_pal(pal_a, pal_b, m, key)
	for key in NIGHT_SKY.keys():
		p[key] = (p[key] as Color).lerp(NIGHT_SKY[key], night)
	var elev := deg_to_rad(float(p.elev) - ev * 12.0)
	var az := deg_to_rad(float(p.az))
	var sd := Vector3(cos(elev) * sin(az), sin(elev), cos(elev) * cos(az))
	var glow: float = p.glow * (1.0 - night * 0.8)
	sky_mat.set_shader_parameter("zenith", p.zenith)
	sky_mat.set_shader_parameter("mid", p.mid)
	sky_mat.set_shader_parameter("horizon", p.horizon)
	sky_mat.set_shader_parameter("sun_col", p.sun)
	sky_mat.set_shader_parameter("cloud_lit", p.cloud_lit)
	sky_mat.set_shader_parameter("cloud_dark", p.cloud_dark)
	sky_mat.set_shader_parameter("cover", p.cover)
	sky_mat.set_shader_parameter("sun_dir", sd)
	sky_mat.set_shader_parameter("sun_glow", glow)
	sky_mat.set_shader_parameter("stars", smoothstep(0.55, 1.0, ev))
	sky_mat.set_shader_parameter("clock", clock)
	sky_mat.set_shader_parameter("flash", flash)
	var energy := clampf((rad_to_deg(elev) + 4.0) / 10.0, 0.0, 1.0) * float(p.light)
	sun.light_energy = energy + flash * 1.5
	sun.light_color = (p.sun as Color).lerp(Color(0.75,0.84,1.0),flash)
	if sd.y > -0.99:
		sun.look_at_from_position(sd * 50.0, Vector3.ZERO, Vector3.UP if absf(sd.y) < 0.95 else Vector3.FORWARD)
	env.ambient_light_energy = lerpf(0.75, 0.25, night)
	env.fog_density = p.fog * (1.18 if place == CITY else 1.0)
	var at_lake := place == LAKE
	env.fog_light_color = (p.horizon as Color).lerp(p.mid, 0.4)
	env.fog_light_energy = lerpf(1.0, 0.4, night)
	var bird: Color = p.bird
	var glint: Color = (p.sun as Color) * 0.5 * glow
	for mat in [bird_mat, bird_mat_m, falcon_mat, falcon_mat_m]:
		mat.set_shader_parameter("bird_col", bird)
		mat.set_shader_parameter("glint_col", glint)
		mat.set_shader_parameter("sun_dir", sd)
		mat.set_shader_parameter("clock", clock)
	var wv := PackedVector4Array()
	for w in flock.waves:
		wv.append(Vector4(w.x, w.y, w.z, w.w - flock.t + clock))
	while wv.size() < 4:
		wv.append(Vector4(0, -1000, 0, -100))
	bird_mat.set_shader_parameter("waves", wv)
	bird_mat_m.set_shader_parameter("waves", wv)
	water_mat.set_shader_parameter("deep_col", p.deep)
	water_mat.set_shader_parameter("haze_col", env.fog_light_color * lerpf(1.0, 0.5, night))
	water_mat.set_shader_parameter("sun_col", (p.sun as Color) * glow)
	water_mat.set_shader_parameter("sun_dir", sd)
	water_mat.set_shader_parameter("clock", clock)
	var wind: float = p.wind
	if p.storm:
		wind += 0.35 * (0.5 + 0.5 * sin(clock * 0.7)) * (0.5 + 0.5 * sin(clock * 1.9))
	wind += flock.gust * 0.012
	water_mat.set_shader_parameter("wind", wind * (0.6 if at_lake else 1.0))
	water_mat.set_shader_parameter("haze", float(p.fog) * 0.8)
	reed_mat.set_shader_parameter("wind", wind)
	reed_mat.set_shader_parameter("clock", clock)
	reed_mat.set_shader_parameter("base_col", Color(0.03, 0.035, 0.02).lerp(Color(0.01, 0.01, 0.01), night))
	reed_mat.set_shader_parameter("tip_col", Color(0.32, 0.24, 0.13).lerp(Color(0.04, 0.04, 0.05), night))
	var city := place == CITY
	var raining: bool = (city or at_lake) and p.storm
	wet = move_toward(wet, 1.0 if raining else 0.0, dt * (0.35 if raining else 0.055))
	city_mat.set_shader_parameter("wet", wet)
	city_mat.set_shader_parameter("lightning", flash)
	var dusk := 1.0 - smoothstep(-6.0, 7.0, rad_to_deg(elev))
	city_mat.set_shader_parameter("dusk", lerpf(0.08, 0.91, maxf(night, dusk)))
	rain.emitting = raining
	sound.rain = wet if raining else 0.0
	water_mat.set_shader_parameter("rain", sound.rain)
	mist_mat.set_shader_parameter("tint", env.fog_light_color.lerp(Color(0.68,0.75,0.86),0.42) * (1.0-night*0.82))
	mist_mat.set_shader_parameter("clock", clock)
	mist_mat.set_shader_parameter("density", 0.36 if p.storm or p.snow else 0.17)
	settled = move_toward(settled, 1.0 if p.snow else 0.0, dt * (0.045 if p.snow else 0.08))
	land_mat.set_shader_parameter("snow", settled)
	land_mat.set_shader_parameter("night", night)
	reed_mat.set_shader_parameter("snow", settled)
	if at_lake:
		_apply_lake(p, sd, glow, night, maxf(night, dusk), wind)
	snow.emitting = p.snow and pal_mix > 0.3
	flock.restless = clampf(restless + (0.25 if p.storm else 0.0), 0.0, 1.0)


func _apply_lake(p: Dictionary, sd: Vector3, glow: float, night: float, dark: float, wind: float) -> void:
	var haze := env.fog_light_color.lerp(p.mid, 0.45).lerp(p.zenith, 0.18) * lerpf(1.0, 0.85, night)
	range_mat.set_shader_parameter("sun_dir", sd)
	range_mat.set_shader_parameter("sun_col", (p.sun as Color) * maxf(glow, 0.25))
	range_mat.set_shader_parameter("sky_col", (p.mid as Color).lerp(p.zenith, 0.3))
	range_mat.set_shader_parameter("haze_col", haze)
	range_mat.set_shader_parameter("haze", p.fog)
	range_mat.set_shader_parameter("light", clampf((rad_to_deg(asin(clampf(sd.y, -1.0, 1.0))) + 4.0) / 10.0, 0.0, 1.0) * float(p.light) * 0.55)
	range_mat.set_shader_parameter("night", night)
	range_mat.set_shader_parameter("snow", settled)
	range_mat.set_shader_parameter("flash", flash)
	pine_mat.set_shader_parameter("clock", clock)
	pine_mat.set_shader_parameter("wind", wind)
	pine_mat.set_shader_parameter("snow", settled)
	pine_mat.set_shader_parameter("night", night)
	pine_mat.set_shader_parameter("haze_col", haze)
	pine_mat.set_shader_parameter("haze", p.fog)
	shore_mat.set_shader_parameter("haze_col", haze)
	shore_mat.set_shader_parameter("haze", p.fog)
	shore_mat.set_shader_parameter("snow", settled)
	shore_mat.set_shader_parameter("night", night)
	shore_mat.set_shader_parameter("dusk", dark)
	lake_mist_mat.set_shader_parameter("tint", mist_mat.get_shader_parameter("tint"))
	lake_mist_mat.set_shader_parameter("clock", clock)
	lake_mist_mat.set_shader_parameter("density", 0.26 if p.storm or p.snow else 0.08)


func set_place(next: String) -> void:
	if next == place or not place_buttons.has(next):
		return
	place = next
	var city := place == CITY
	var at_lake := place == LAKE
	idle = 0.0
	rooftops.visible = city
	city_mirror.visible = city
	marsh.visible = place == MARSH
	marsh_mirror.visible = place == MARSH
	lake.visible = at_lake
	lake_mirror.visible = at_lake
	sun.shadow_enabled = city
	rain.visible = city or at_lake
	sound.city = city
	sound.lake = at_lake
	sound.bell_time = -1.0
	sound.loon_time = -1.0
	flock.set_roost(City.GROVE if city else (Lake.ROOST if at_lake else Flock.REEDS))
	falcon.perch = City.PERCH if city else (Lake.PERCH if at_lake else Vector3.ZERO)
	falcon.state = Falcon.AWAY
	falcon.timer = 7.0
	place_buttons[place].set_pressed_no_signal(true)
	for key in place_buttons:
		if key != place:
			place_buttons[key].set_pressed_no_signal(false)
	_apply_sky(0.0)
	_place_camera(1.0)
	Presence.update_activity(place + " · " + preset, PHASE_NAMES[phase])


func set_sky(name: String) -> void:
	if name == preset and pal_mix >= 1.0:
		return
	var m := smoothstep(0.0, 1.0, pal_mix)
	var cur := {}
	for key in pal_b.keys():
		cur[key] = _lerp_pal(pal_a, pal_b, m, key)
	pal_a = cur
	pal_b = SKIES[name]
	pal_mix = 0.0
	preset = name
	Presence.update_activity(place + " · " + preset, PHASE_NAMES[phase])
	for k in sky_buttons.keys():
		sky_buttons[k].set_pressed_no_signal(k == name)


# ---------------------------------------------------------------- evening and roost

func start_roost() -> void:
	if phase == ROOST or phase == NIGHT:
		return
	phase = ROOST
	phase_t = 0.0
	flock.roosting = true
	flock.roost_prog = 0.0
	var where := {CITY: "down they go, into the pines", LAKE: "down they go, into the pines on the island"}
	_say(where.get(place, "down they go, into the reeds for the night"), 0.0)


func new_evening() -> void:
	phase = DAWN
	phase_t = 0.0
	flock.lift_off()
	_say("another evening", 0.0)


func _update_phase(dt: float) -> void:
	phase_t += dt
	match phase:
		FLY:
			if auto_evening:
				ev = minf(ev + dt / 240.0, 0.72)
				if ev >= 0.72:
					start_roost()
		ROOST:
			flock.roost_prog = minf(phase_t / 45.0, 1.05)
			ev = move_toward(ev, 0.94, dt / 70.0)
			var frac := float(flock.landed_count) / float(maxi(flock.n, 1))
			if frac > 0.985 or phase_t > 100.0:
				flock.land_everyone()
				phase = NIGHT
				phase_t = 0.0
				var quiet := {CITY: "all settled. the city lights come on", LAKE: "all settled. the lake goes still"}
				_say(quiet.get(place, "all settled. the marsh goes quiet"), 0.0)
		NIGHT:
			ev = move_toward(ev, 1.0, dt / 20.0)
			if auto_evening and phase_t > 32.0:
				new_evening()
		DAWN:
			ev = move_toward(ev, 0.0, dt / 5.0)
			if ev <= 0.0:
				phase = FLY
				phase_t = 0.0


# ---------------------------------------------------------------- frame

func _process(dt: float) -> void:
	if not test_mode and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED:
		Engine.max_fps = 8
		return
	Engine.max_fps = 60 if get_window().has_focus() or test_mode else 30
	dt = minf(dt, 0.05)
	clock += dt
	idle += dt
	mouse_idle += dt
	_move_pad(dt)
	_update_phase(dt)

	# storm flashes
	flash = maxf(flash - dt * 3.0, 0.0)
	if pal_b.storm and (phase != NIGHT or place == CITY):
		flash_next -= dt
		if flash_next <= 0.0:
			flash = randf_range(0.5, 1.0)
			flash_next = randf_range(6.0, 16.0)

	# cursor and wind
	var pad_wind := pad_a or pad_rt
	var aim := get_viewport().get_visible_rect().get_center() if pad_wind else mouse
	var ro := cam.project_ray_origin(aim)
	var rd := cam.project_ray_normal(aim)
	flock.ray_o = ro
	flock.ray_d = rd
	flock.cursor_on = cursor_scares and not pad_active and mouse_idle < 2.0 and not menu.visible and not rdrag
	flock.wind_on = (lhold or pad_wind) and not menu.visible
	if flock.wind_on:
		flock.gust = minf(flock.gust + dt * 60.0, 45.0)
		var push := rd * 0.8 + cam.global_basis.x * drag_vel.x * 0.02 - cam.global_basis.y * drag_vel.y * 0.02
		flock.wind_dir = rd if pad_wind else push.normalized()
	else:
		flock.gust = maxf(flock.gust - dt * 40.0, 0.0)
	drag_vel = drag_vel.lerp(Vector2.ZERO, minf(dt * 4.0, 1.0))

	# the falcon
	falcon.step(dt, flock)
	if falcon.started:
		_say("a peregrine falcon is hunting", 0.0)
	flock.falcon_pos = falcon.pos
	flock.falcon_vel = falcon.vel
	wave_cool -= dt
	if falcon.just_struck:
		flock.add_wave(falcon.pos)
		wave_cool = 0.45
	elif falcon.state == Falcon.STOOP or falcon.state == Falcon.PASS:
		if wave_cool <= 0.0 and falcon.pos.distance_to(flock.center) < 50.0:
			flock.add_wave(falcon.pos)
			wave_cool = 0.6
	var stoop := falcon.state == Falcon.STOOP or falcon.state == Falcon.PASS
	for fm in [falcon_mat, falcon_mat_m]:
		fm.set_shader_parameter("flap_amp", 0.08 if stoop else 0.55)

	# the flock thinks at a steady half pace; the drawing glides them forward in between
	sim_acc += dt
	if sim_acc >= 1.0 / 30.0:
		flock.step(minf(sim_acc, 1.0 / 20.0))
		sim_acc = 0.0
	bird_mat.set_shader_parameter("ahead", sim_acc)
	bird_mat_m.set_shader_parameter("ahead", sim_acc)
	_apply_sky(dt)
	_place_camera(dt)

	# sound follows the flock
	if sound.on:
		var to := flock.center - cam.global_position
		var d := to.length()
		var near := clampf(1.0 - (d - 30.0) / 200.0, 0.05, 1.0)
		var live := 1.0 - float(flock.landed_count) / float(maxi(flock.n, 1))
		sound.whoosh = (0.15 + flock.activity * 1.4) * near * live * (0.5 + count_k)
		sound.pan = clampf(cam.global_basis.x.dot(to / maxf(d, 1.0)), -1.0, 1.0)
		sound.gust = flock.gust / 45.0
		sound.chatter = 0.25 + (0.8 if phase == ROOST else 0.0) - (0.25 if phase == NIGHT else 0.0)

	if mouse_idle > 3.0 and not menu.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _place_camera(dt: float) -> void:
	var goal := flock.center
	if flock.landed_count >= flock.n:
		goal = flock.roost_c + Vector3(0, 22, 0)
	focus = focus.lerp(goal, minf(dt * 0.7, 1.0))
	if idle > 6.0 and dt < 1.0:
		yaw += dt * 0.03
	var flat := Vector3(focus.x, 0, focus.z) + Vector3(sin(yaw), 0, cos(yaw)) * dist
	var lim := 185.0
	if flat.length() > lim:
		flat = flat.normalized() * lim
	if place == LAKE:
		# keep the camera out of the island pines
		var off := flat - Vector3(Lake.ISLAND.x, 0, Lake.ISLAND.z)
		if off.length() < Lake.ISLAND_R + 32.0:
			flat = Vector3(Lake.ISLAND.x, 0, Lake.ISLAND.z) + off.normalized() * (Lake.ISLAND_R + 32.0)
	var p := flat + Vector3(0, cam_h + (29.0 if place == CITY else 0.0), 0)
	cam.global_position = cam.global_position.lerp(p, minf(dt * 1.5, 1.0)) if dt < 1.0 else p
	var look := focus - Vector3(0, 10.0, 0)
	if look.distance_to(cam.global_position) > 1.0:
		cam.look_at(look, Vector3.UP)
		cam.rotate_object_local(Vector3.RIGHT, pitch)
	rain.global_position = cam.global_position + Vector3(-6, 32, 0) - cam.global_basis.z * 32.0
	snow.global_position = cam.global_position + Vector3(0, 30, 0) - cam.global_basis.z * 30.0


# ---------------------------------------------------------------- input

func _reset_pad() -> void:
	pad_walk = Vector2.ZERO
	pad_look = Vector2.ZERO
	pad_a = false
	pad_rt = false


func _pad_connection_changed(device: int, connected: bool) -> void:
	if not connected and device == pad_id:
		_reset_pad()
		pad_id = -1
		_use_pad(false)


func _use_pad(active: bool) -> void:
	if active == pad_active:
		return
	pad_active = active
	_set_menu_focus()
	hint.text = PAD_HINT if active else MOUSE_HINT
	menu_hint.text = ("D-pad or left stick to move.   A to choose.   B to go back." if active
		else "Scroll to come closer or step back.  Double-click for full screen.")
	_show_hint(0.0)


func _set_menu_focus() -> void:
	var enabled := pad_active and menu.visible
	for control in menu_controls:
		if not enabled and control.has_focus():
			control.release_focus()
		# Sky buttons already supported keyboard focus before controller use.
		control.focus_mode = Control.FOCUS_ALL if enabled or sky_buttons.values().has(control) else Control.FOCUS_NONE
	if enabled:
		menu_controls[0].grab_focus()


func _stick(raw: Vector2) -> Vector2:
	var strength := clampf((raw.length() - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), 0.0, 1.0)
	return raw.normalized() * strength * strength


func _walk(delta: Vector2) -> void:
	yaw -= delta.x * 0.005
	cam_h = clampf(cam_h + delta.y * 0.12, 4.0, 80.0)
	idle = 0.0


func _move_pad(dt: float) -> void:
	if menu.visible:
		return
	var walk := _stick(pad_walk)
	var look := _stick(pad_look)
	if not walk.is_zero_approx():
		_walk(walk * 260.0 * dt)
	if not look.is_zero_approx():
		yaw -= look.x * 1.5 * dt
		pitch = clampf(pitch - look.y * dt, -0.6, 0.6)
		idle = 0.0
	elif idle > 6.0 or not pad_active:
		pitch = move_toward(pitch, 0.0, dt * 0.4)


func _release_gust(aim: Vector2) -> void:
	if not menu.visible and not (lhold or pad_a or pad_rt) and flock.gust > 25.0:
		var rd := cam.project_ray_normal(aim)
		flock.add_wave(cam.global_position + rd * cam.global_position.distance_to(flock.center))


func _input(e: InputEvent) -> void:
	if e is InputEventMouse or e is InputEventKey:
		_use_pad(false)
		return
	if not (e is InputEventJoypadButton or e is InputEventJoypadMotion):
		return
	var motion := e is InputEventJoypadMotion
	var active: bool = absf(e.axis_value) > STICK_DEADZONE if motion else e.pressed
	if active:
		if pad_id != e.device:
			_reset_pad()
			pad_id = e.device
		_use_pad(true)
	elif e.device != pad_id:
		return

	# Leave menu navigation and accept to Godot, including slider repeats.
	if menu.visible and (motion or e.button_index in [JOY_BUTTON_A, JOY_BUTTON_DPAD_LEFT,
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]):
		return
	get_viewport().set_input_as_handled()
	var blowing := pad_a or pad_rt
	if motion:
		match e.axis:
			JOY_AXIS_LEFT_X: pad_walk.x = e.axis_value
			JOY_AXIS_LEFT_Y: pad_walk.y = e.axis_value
			JOY_AXIS_RIGHT_X: pad_look.x = e.axis_value
			JOY_AXIS_RIGHT_Y: pad_look.y = e.axis_value
			JOY_AXIS_TRIGGER_RIGHT: pad_rt = e.axis_value > (0.2 if pad_rt else 0.35)
	elif e.button_index == JOY_BUTTON_A:
		pad_a = e.pressed
	elif e.pressed:
		match e.button_index:
			JOY_BUTTON_START: toggle_menu()
			JOY_BUTTON_B:
				if menu.visible:
					toggle_menu()
			JOY_BUTTON_Y: save_clip()
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
				var step := 1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1
				set_sky(ORDER[posmod(ORDER.find(preset) + step, ORDER.size())])
	if blowing and not (pad_a or pad_rt):
		_release_gust(get_viewport().get_visible_rect().get_center())


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		toggle_menu()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F:
		toggle_fullscreen()
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F9:
		save_clip()
	if e is InputEventMouseMotion:
		mouse = e.position
		mouse_idle = 0.0
		if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if rdrag:
			_walk(e.relative)
		if lhold:
			drag_vel += e.relative
	if e is InputEventMouseButton:
		mouse = e.position
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.double_click:
				toggle_fullscreen()
				lhold = false
				return
			lhold = e.pressed
			if not e.pressed:
				_release_gust(mouse)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			rdrag = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist = clampf(dist * 0.92, 45.0, 220.0)
			idle = 0.0
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist = clampf(dist * 1.08, 45.0, 220.0)
			idle = 0.0


func _clip_memory_warning() -> void:
	if clip_toggle:
		clip_toggle.set_pressed_no_signal(false)
	_say("low memory · clip recording stopped", 0.0)


func save_clip() -> void:
	if menu.visible:
		toggle_menu()
	if clips.save_clip():
		_say("saving your clip", 0.0)
	elif clips.stopped:
		_clip_memory_warning()
	elif clips.saving:
		_say("still saving the last clip", 0.0)
	elif not clips.enabled:
		_say("turn on clip recording in the menu", 0.0)
	else:
		_say("give it a moment, then try again", 0.0)


func _on_clip_saved(ok: bool, _path: String) -> void:
	if ok:
		_say("clip saved in the Murmuration Clips folder", 0.0)
	else:
		_say("the clip could not be saved", 0.0)


func toggle_fullscreen() -> void:
	var w := get_window()
	if w.mode == Window.MODE_FULLSCREEN or w.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
		w.mode = Window.MODE_WINDOWED
	else:
		w.mode = Window.MODE_FULLSCREEN
	_full_text()


func _full_text() -> void:
	var w := get_window()
	if full_btn:
		full_btn.text = "back to a window" if w.mode == Window.MODE_FULLSCREEN or w.mode == Window.MODE_EXCLUSIVE_FULLSCREEN else "full screen"


func toggle_menu() -> void:
	menu.visible = not menu.visible
	clips.paused = menu.visible
	_reset_pad()
	_set_menu_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mouse_idle = 0.0
	if menu.visible:
		hint_tween.kill()
		hint.modulate.a = 0.0
	elif pad_active:
		_show_hint(0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset_pad()
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()


func _say(text: String, delay: float) -> void:
	if msg_tw:
		msg_tw.kill()
	msg.text = text
	msg.modulate.a = 0.0
	msg_tw = create_tween()
	msg_tw.tween_interval(delay)
	msg_tw.tween_property(msg, "modulate:a", 0.9, 1.6)
	msg_tw.tween_interval(3.5)
	msg_tw.tween_property(msg, "modulate:a", 0.0, 2.5)


# ---------------------------------------------------------------- the menu

func _show_hint(delay: float) -> void:
	if hint_tween:
		hint_tween.kill()
	if menu.visible:
		return
	hint_tween = create_tween()
	hint_tween.tween_interval(delay)
	hint_tween.tween_property(hint, "modulate:a", 0.8, 2.0 if delay else 0.3)
	hint_tween.tween_interval(12.0)
	hint_tween.tween_property(hint, "modulate:a", 0.0, 3.0)


func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "Cambria", "Times New Roman", "serif"])
	var italic := SystemFont.new()
	italic.font_names = serif.font_names
	italic.font_italic = true
	var th := Theme.new()
	th.default_font = serif
	th.default_font_size = 22
	var cream := Color(0.97, 0.93, 0.86)
	for cls in ["Label", "Button", "CheckButton"]:
		th.set_color("font_color", cls, cream)
	th.set_color("font_hover_color", "Button", Color(1, 1, 1))
	th.set_color("font_pressed_color", "Button", Color(1, 0.86, 0.62))
	th.set_color("font_hover_pressed_color", "Button", Color(1, 0.9, 0.7))
	th.set_color("font_hover_color", "CheckButton", Color(1, 1, 1))
	th.set_color("font_pressed_color", "CheckButton", Color(1, 0.86, 0.62))
	th.set_color("font_hover_pressed_color", "CheckButton", Color(1, 0.9, 0.7))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.04, 0.045, 0.08, 0.78)
	panel.set_corner_radius_all(26)
	panel.set_content_margin_all(34)
	panel.border_color = Color(1, 1, 1, 0.09)
	panel.set_border_width_all(1)
	panel.shadow_color = Color(0, 0, 0, 0.35)
	panel.shadow_size = 24
	th.set_stylebox("panel", "PanelContainer", panel)
	var bn := StyleBoxFlat.new()
	bn.bg_color = Color(1, 1, 1, 0.07)
	bn.set_corner_radius_all(20)
	bn.content_margin_left = 18; bn.content_margin_right = 18
	bn.content_margin_top = 7; bn.content_margin_bottom = 7
	bn.border_color = Color(1, 1, 1, 0.14)
	bn.set_border_width_all(1)
	var bh := bn.duplicate()
	bh.bg_color = Color(1, 1, 1, 0.16)
	var bp := bn.duplicate()
	bp.bg_color = Color(0.95, 0.72, 0.42, 0.28)
	bp.border_color = Color(1, 0.8, 0.55, 0.5)
	th.set_stylebox("normal", "Button", bn)
	th.set_stylebox("hover", "Button", bh)
	th.set_stylebox("pressed", "Button", bp)
	th.set_stylebox("hover_pressed", "Button", bp)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color(1, 0.83, 0.56)
	ring.set_border_width_all(2)
	ring.set_corner_radius_all(16)
	ring.set_expand_margin_all(3)
	for cls in ["Button", "CheckButton", "HSlider"]:
		th.set_stylebox("focus", cls, ring)
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		th.set_stylebox(st, "CheckButton", empty)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.16)
	track.set_corner_radius_all(4)
	track.content_margin_top = 3; track.content_margin_bottom = 3
	var fill := track.duplicate()
	fill.bg_color = Color(0.96, 0.76, 0.5, 0.8)
	th.set_stylebox("slider", "HSlider", track)
	th.set_stylebox("grabber_area", "HSlider", fill)
	th.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var knob := Image.create(26, 26, false, Image.FORMAT_RGBA8)
	for y in 26:
		for x in 26:
			var d := Vector2(x - 12.5, y - 12.5).length()
			knob.set_pixel(x, y, Color(0.99, 0.96, 0.92, clampf(11.5 - d, 0.0, 1.0)))
	var kt := ImageTexture.create_from_image(knob)
	th.set_icon("grabber", "HSlider", kt)
	th.set_icon("grabber_highlight", "HSlider", kt)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = th
	ui.add_child(root)

	msg = Label.new()
	msg.add_theme_font_override("font", italic)
	msg.add_theme_font_size_override("font_size", 30)
	msg.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	msg.add_theme_constant_override("shadow_offset_y", 2)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	msg.offset_top = 46
	msg.modulate.a = 0.0
	msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(msg)

	hint = Label.new()
	hint.add_theme_font_override("font", italic)
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	hint.add_theme_constant_override("shadow_offset_y", 2)
	hint.text = MOUSE_HINT
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -64
	hint.offset_bottom = -30
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.modulate.a = 0.0
	root.add_child(hint)
	menu = PanelContainer.new()
	menu.set_anchors_preset(Control.PRESET_CENTER)
	menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	menu.custom_minimum_size = Vector2(900, 0)
	menu.visible = false
	root.add_child(menu)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	menu.add_child(vb)

	var title := Label.new()
	title.text = "Murmuration"
	title.add_theme_font_override("font", italic)
	title.add_theme_font_size_override("font_size", 46)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var line := Label.new()
	line.text = LINE
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_theme_font_override("font", italic)
	line.modulate.a = 0.8
	vb.add_child(line)
	var places := HBoxContainer.new()
	places.alignment = BoxContainer.ALIGNMENT_CENTER
	places.add_theme_constant_override("separation", 14)
	var caption := Label.new()
	caption.text = "place"
	caption.add_theme_font_override("font", italic)
	places.add_child(caption)
	var choices := ButtonGroup.new()
	for key in [MARSH, CITY, LAKE]:
		var choice := _button(places, key, set_place.bind(key))
		choice.toggle_mode = true
		choice.button_group = choices
		choice.button_pressed = key == place
		place_buttons[key] = choice
	vb.add_child(places)

	var skyrow := HBoxContainer.new()
	skyrow.alignment = BoxContainer.ALIGNMENT_CENTER
	skyrow.add_theme_constant_override("separation", 10)
	var grp := ButtonGroup.new()
	for name in ORDER:
		var b := Button.new()
		b.text = name
		b.toggle_mode = true
		b.button_group = grp
		b.button_pressed = name == preset
		b.pressed.connect(set_sky.bind(name))
		skyrow.add_child(b)
		sky_buttons[name] = b
	vb.add_child(skyrow)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	var gc := CenterContainer.new()
	gc.add_child(grid)
	vb.add_child(gc)
	_knob(grid, "calm", "restless", restless, func(v): restless = v)
	_knob(grid, "small flock", "huge flock", count_k, func(v):
		count_k = v
		flock.set_count(int(lerpf(1200.0, Flock.MAXN, v))))
	_knob(grid, "soft", "loud", 0.6, func(v): sound.volume = v)
	flock.set_count(int(lerpf(1200.0, Flock.MAXN, count_k)))

	var toggles := HFlowContainer.new()
	toggles.alignment = FlowContainer.ALIGNMENT_CENTER
	toggles.add_theme_constant_override("h_separation", 22)
	sound_btn = _check(toggles, "sound", false, func(v): sound.set_on(v))
	_check(toggles, "music", true, func(v): music.stream_paused = not v)
	falcon_btn = _check(toggles, "a falcon hunts on its own", true, func(v): falcon.auto = v)
	_check(toggles, "my cursor frightens them", true, func(v): cursor_scares = v)
	_check(toggles, "evening falls by itself", true, func(v): auto_evening = v)
	clip_toggle = _check(toggles, "clip recording", clips.enabled, clips.set_recording)
	vb.add_child(toggles)
	# Keep every toggle reachable when the flow wraps differently across fonts.
	for i in range(1, toggles.get_child_count()):
		var prev := toggles.get_child(i - 1) as Control
		var next := toggles.get_child(i) as Control
		prev.focus_neighbor_right = prev.get_path_to(next)
		next.focus_neighbor_left = next.get_path_to(prev)

	var acts := HBoxContainer.new()
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	acts.add_theme_constant_override("separation", 12)
	_button(acts, "call the falcon", func(): falcon.call_now(flock))
	_button(acts, "scatter them", func(): flock.scatter())
	_button(acts, "send them to roost", func(): start_roost())
	_button(acts, "a new evening", func(): new_evening())
	vb.add_child(acts)
	vb.add_child(_gap(2))

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 12)
	_button(bottom, "save a clip", func(): save_clip())
	full_btn = _button(bottom, "back to a window", func(): toggle_fullscreen())
	_button(bottom, "carry on", func(): toggle_menu())
	_button(bottom, "leave", func(): get_tree().quit())
	vb.add_child(bottom)
	menu_hint = Label.new()
	menu_hint.text = "Scroll to come closer or step back.  Double-click for full screen."
	menu_hint.add_theme_font_override("font", italic)
	menu_hint.add_theme_font_size_override("font_size", 18)
	menu_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_hint.modulate.a = 0.55
	vb.add_child(menu_hint)
	for node in menu.find_children("*", "Control", true, false):
		if node is BaseButton or node is HSlider:
			menu_controls.append(node)
	_set_menu_focus()
	_show_hint(4.0)


func _gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _knob(grid: GridContainer, l: String, r: String, v: float, cb: Callable) -> void:
	var a := Label.new()
	a.text = l
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	a.custom_minimum_size = Vector2(150, 0)
	a.modulate.a = 0.8
	grid.add_child(a)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = v
	s.custom_minimum_size = Vector2(300, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(cb)
	grid.add_child(s)
	var b := Label.new()
	b.text = r
	b.custom_minimum_size = Vector2(150, 0)
	b.modulate.a = 0.8
	grid.add_child(b)


func _check(parent: Control, text: String, on: bool, cb: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = on
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(cb)
	parent.add_child(c)
	return c


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)
	return b
