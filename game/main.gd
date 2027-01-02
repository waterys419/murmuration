extends Node3D
## Murmuration: an evening over a marsh, and a sky full of starlings.

enum { FLY, ROOST, NIGHT, DAWN }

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
		"cover": 0.3, "elev": -1.5, "az": 160.0, "glow": 0.8, "fog": 0.0021, "deep": Color(0.03, 0.035, 0.06),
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
const WindCue := preload("res://wind_cue.gd")
const Lake := preload("res://lake.gd")
const Ground := preload("res://ground.gd")
const Pilot := preload("res://pilot.gd")
const SETTINGS := "user://settings.cfg"
const SETTINGS_VERSION := 2  # from 2 on, the cursor setting is kept; before that it was always on
const MARSH := "the marsh"
const CITY := "old city rooftops"
const LAKE := "mountain lake"
const Calm := preload("res://calm.gd")
const MEADOW := Calm.MEADOW
const WONDER := Calm.WONDER
const FOREST := Calm.FOREST
const DryFeather := preload("res://dry_feather.gd")
const WEST := DryFeather.NAME
const Moon := preload("res://moon.gd")
const MOON := Moon.MOON
const Lot := preload("res://lot.gd")
const LOT := Lot.NAME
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
var main_page: VBoxContainer
var settings_page: VBoxContainer
var settings_btn: Button
var key_nav := false  # the arrow keys are walking through the menu
var sun: DirectionalLight3D
var cam: Camera3D
var snow: GPUParticles3D
var sound: Node
var lake_light: RefCounted = preload("res://lake_light.gd").new()
var calm: Node  # the three calm places and their quiet touches
var west: Node  # Dry Feather, its dust and the horse
var moon: Node  # the ringed moon and everyone you can be there
var lot: Node  # Backlot 9, where you are the fire
var lot_row: HBoxContainer
var lot_keys: Label
var bird_acts: HBoxContainer
var flock_inst: MultiMeshInstance3D
var moon_less_dust := false
var moon_less_glow := false
var moon_surprise_found := false
var moon_toggles: Array[CheckButton] = []
var moon_fly: HBoxContainer
var sky_fly: HBoxContainer
var dust_buttons: Array[Button] = []
var dust_row: HBoxContainer
var ride_btn: HBoxContainer  # the horse, the sheriff and the train
var water_plane: MeshInstance3D
var mirror_flock: Array[MultiMeshInstance3D] = []
var falcon_wanted := true  # what the menu switch says; the calm places keep the falcon away
var fade_rect: TextureRect
var drift_btn: Button
var less_btn: CheckButton
var rumble_btn: CheckButton
var calm_less_motion := false  # read from the settings before the calm places are built
var calm_rumble := true
var fade_tw: Tween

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
const MOUSE_HINT := "Click or hold the left button for wind.   Drag with the right button to walk around.   Press Esc for more."
const FLY_HINTS := {
	Pilot.BIRD: ["A and D turn, W and S climb or descend.   Shift faster, Ctrl slower, Space flaps.   L land / take off.   Right drag looks around.   Esc to stop.",
		"Left stick steers, right stick looks around, click it to centre.   RT faster, LT slower, A flaps up.   X land / take off.   B to stop flying."],
	Pilot.HAWK: ["A and D turn, W and S climb or descend.   Click to dive.   Shift faster, Ctrl slower.   L land / take off.   Right drag looks around.   Esc to stop.",
		"Left stick steers, right stick looks around, click it to centre.   RT faster, LT slower, A dives.   X land / take off.   B to stop flying."],
}
const STEER_IN := 1.4  # how fast a held key builds up to a full turn or climb, per second
const STEER_OUT := 2.2  # how fast it eases back when you let go

const MENU_HINT := "Mouse, or arrow keys and Enter.   Esc to go back.   Outside the menu: scroll to come closer, F for full screen."
const CARDS := {MARSH: "marsh", CITY: "rooftops", LAKE: "lake", WEST: "west", LOT: "lot",
	MEADOW: "meadow", WONDER: "wonder", FOREST: "forest", MOON: "moon"}
const SMALL_WINDOW := 800.0  # below this height the menu grows a little
const PUFF := 0.35  # a quick click still blows for this long
const PAD_HINT := "Left stick to walk.   Right stick to look.   Hold A or RT for wind.   LB / RB to change sky.   Y to save a clip.   Start for more."
var pad_id := -1
var pad_active := false
var pad_walk := Vector2.ZERO
var pad_look := Vector2.ZERO
var pad_a := false
var pad_rt := false
var pad_rt_v := 0.0
var pad_lt_v := 0.0
var puff := 0.0
var full_toggles := 0

# flying yourself
var pilot := Pilot.new()
var grounds := {}
const HeroBird := preload("res://hero_birds.gd")
var pilot_inst := HeroBird.new()
var pilot_hawk := HeroBird.new()
var watching_hawks: Array[MultiMeshInstance3D] = []
var fly_dist := {Pilot.BIRD: 6.0, Pilot.HAWK: 14.0}
var chase_fwd := Vector3.FORWARD
var fly_steer := Vector2.ZERO  # the eased steering that the keys or stick build up
var look_yaw := 0.0  # right drag looks around the bird; see the chase camera modes below
var look_pitch := 0.0
var steer_sense := 0.3  # the steering sensitivity slider, gentle by default
var steer_slider: HSlider
var fly_wave_cool := 0.0
var dance: Node  # the flock dances to the music this PC plays, if you switch it on
var settings_path := SETTINGS
var edge_haze := 1.0
# how much thicker the air gets at the edge (x) and up high (y), in each place
const EDGE_HAZE := {MARSH: Vector2(1.0, 1.2), CITY: Vector2(3.5, 2.5), LAKE: Vector2(0.4, 0.4),
	MEADOW: Vector2(0.8, 0.8), WONDER: Vector2(0.7, 0.6), FOREST: Vector2(0.9, 0.7), WEST: Vector2(1.6, 0.8), MOON: Vector2.ZERO}
var pitch := 0.0
var hint_tween: Tween
var menu_hint: Label
var menu_controls: Array[Control] = []

var ev := 0.0
var phase := FLY:
	set(value):
		phase = value
		Presence.update_activity(place + " · " + sky_name(), _presence_state())
var phase_t := 0.0
var auto_evening := true
var cursor_scares := false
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
var wind_cue: Control
var msg: Label
var msg_tw: Tween
var sky_buttons := {}
var full_btn: Button
var sound_btn: CheckButton
var dance_btn: CheckButton
# by Waterys; they play one after the other, round and round
const SONGS := ["res://music/golden-hour.mp3", "res://music/turning-flocks.mp3"]
var music: AudioStreamPlayer
var songs: Array[AudioStream] = []
var song_at := 0
# a place can have a song of its own: it fades in as you arrive, and the others carry on when you leave
const PLACE_SONGS := {"winter wonderland": "res://music/lanterns-in-the-snow.mp3", "Dry Feather": "res://music/high-prairie.mp3",
	"the ringed moon": ["res://music/ringed-moon.mp3", "res://music/golden-hour.mp3"],
	"Backlot 9": "res://music/backlot-9.mp3"}  # Waterys makes this one; until it is there, only the fire is heard
const MUSIC_DB := -8.0
const MUSIC_FADE := 4.0
var place_music: AudioStreamPlayer
var place_songs := {}  # path -> looped copy for a song also in SONGS
var place_mix := 0.0  # 0 = the songs that take turns, 1 = the place's own
var music_on := true
var falcon_btn: CheckButton
var cursor_btn: CheckButton
var test_mode := false
var clip_toggle: CheckButton
var clips: Node


func _ready() -> void:
	Presence.update_activity(place + " · " + sky_name(), _presence_state())
	Engine.max_fps = 60
	for flag in ["--selftest", "--calmtest", "--westtest", "--moontest", "--edgetest", "--roundtest", "--cometest", "--lottest", "--laketest", "--dancetest"]:
		test_mode = test_mode or flag in OS.get_cmdline_user_args()
	if test_mode:
		settings_path = "user://selftest_settings.cfg"
	dance = preload("res://dance.gd").new()
	dance.m = self
	pal_a = SKIES[preset]
	pal_b = SKIES[preset]
	load_settings()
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
	if not test_mode and ProjectSettings.get_setting("application/config/name") != "Murmuration":
		# the test build opens on the film set, with the sound on
		set_place(LOT)
		fade_rect.visible = false
		sound_btn.button_pressed = true
		_say("Backlot 9.   Press 1 to be the fire, 2 to just burn, or Esc for the menu", 1.5)
	add_child(dance)
	if "--dance" in OS.get_cmdline_user_args() and not test_mode:
		dance.set_on(true)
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
	flock_inst = bi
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
	watching_hawks = [fi, fim]
	mirror_flock = [bim, fim]

	# water
	water_mat.shader = load("res://shaders/water.gdshader")
	var wm := PlaneMesh.new()
	wm.size = Vector2(4200, 4200)
	var wi := MeshInstance3D.new()
	wi.mesh = wm
	wi.material_override = water_mat
	wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wi)
	water_plane = wi

	# land and trees
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var marsh_surface := []
	var marsh_solids := []
	var lm := Meshes.land(rng, marsh_surface, marsh_solids)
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
	var skyline := City.new()
	rooftops.mesh = skyline.build()
	city_mirror.mesh = rooftops.mesh
	for instance in [rooftops, city_mirror]:
		instance.visible = false
		instance.material_override = city_mat
	city_mirror.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rooftops)
	mirror.add_child(city_mirror)
	var built_lake := _build_lake(mirror, sheet)
	_build_grounds(marsh_surface, marsh_solids, skyline, built_lake)
	calm = Calm.new()
	calm.less_motion = calm_less_motion
	calm.rumble = calm_rumble
	add_child(calm)
	calm.build(self, mirror)
	lake_light.build(self)
	west = DryFeather.new()
	west.dust_level = west_dust
	west.chose_dust = west_dust_chosen
	add_child(west)
	west.build(self)
	west.law.best = west_best
	moon = Moon.new()
	add_child(moon)
	moon.build(self)
	lot = Lot.new()
	add_child(lot)
	lot.build(self)
	lot.best = lot_best
	lot.secrets = lot_secrets
	grounds[MARSH].set_landing_mesh(lm, 0.35)
	grounds[CITY].set_landing_mesh(rooftops.mesh)
	grounds[LAKE].set_landing_mesh(built_lake.shore_mesh)
	_build_pilot(mirror)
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
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/snowflake.gdshader")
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
	var drop := StandardMaterial3D.new()
	drop.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop.render_priority = 3
	drop.albedo_color = Color(0.72,0.83,1,0.29)
	drop.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	streak.material = drop
	rain.draw_pass_1 = streak
	add_child(rain)

	sound = load("res://sound.gd").new()
	add_child(sound)

	music = AudioStreamPlayer.new()
	music.volume_db = MUSIC_DB
	add_child(music)
	place_music = AudioStreamPlayer.new()
	add_child(place_music)
	for path in SONGS:
		if ResourceLoader.exists(path):
			songs.append(load(path))
	music.finished.connect(_next_song)
	if not songs.is_empty():
		music.stream = songs[0]
		if not test_mode:
			music.play()

	clips = load("res://clips.gd").new()
	add_child(clips)
	clips.saved.connect(_on_clip_saved)
	clips.low_memory.connect(_clip_memory_warning)


func _build_lake(mirror: Node3D, sheet: PlaneMesh) -> RefCounted:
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
	return built


# What you cannot fly through in each place, and how far out you may go before you are turned back.
func _build_grounds(marsh_surface: Array, marsh_solids: Array, skyline: RefCounted, built: RefCounted) -> void:
	var g := Ground.new(700.0, 620.0, 160.0)
	g.add_surface(marsh_surface, Vector2.ZERO, 0.35)
	g.water = 0.0
	for t in marsh_solids:
		g.add_round(t[0], t[1], t[2], t[3])
	grounds[MARSH] = g
	g = Ground.new(520.0, 340.0, 140.0)
	for b in skyline.boxes:
		g.add_box(b[0], b[1], b[2], b[3], b[4], b[5], b[6])
	for r in skyline.rounds:
		g.add_round(r[0], r[1], r[2], r[3])
	grounds[CITY] = g
	g = Ground.new(620.0, 560.0, 230.0)
	g.add_surface(built.shore_grid)
	g.add_surface(built.island_grid, Vector2(Lake.ISLAND.x, Lake.ISLAND.z))
	for grid in built.range_grids:
		g.add_surface(grid)
	for t in built.trees:
		var foot: Vector3 = t[0]
		var h: float = t[1]
		g.add_round(foot.x, foot.z, h * 0.46, foot.y + h * 1.02, h * 0.8)
	for s_ in built.solids:
		g.add_round(s_[0], s_[1], s_[2], s_[3], s_[4] if s_.size() > 4 else 0.0)
	grounds[LAKE] = g


func _build_pilot(mirror: Node3D) -> void:
	for hero in [pilot_inst, pilot_hawk]:
		add_child(hero)
		hero.build(hero == pilot_hawk, mirror)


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
	var calm_here: bool = calm.is_calm(place)
	var night_sky: Dictionary = calm.night_sky(place) if calm_here else (DryFeather.NIGHT if west.here else (Moon.NIGHT if moon.here else NIGHT_SKY))
	if lot.here:
		night = 0.0  # it is always night here, and the sky looks after itself
	for key in night_sky.keys():
		p[key] = (p[key] as Color).lerp(night_sky[key], night)
	var elev := deg_to_rad(float(p.elev) - ev * (12.0 if not west.here else float(p.elev) + 7.0))
	var az := deg_to_rad(float(p.az))
	var sd := Vector3(cos(elev) * sin(az), sin(elev), cos(elev) * cos(az))
	var glow: float = p.glow * (1.0 - night * 0.8)
	var sm: ShaderMaterial = calm.sky_mat if calm_here else sky_mat
	sm.set_shader_parameter("zenith", p.zenith)
	sm.set_shader_parameter("mid", p.mid)
	sm.set_shader_parameter("horizon", p.horizon)
	sm.set_shader_parameter("sun_col", p.sun)
	sm.set_shader_parameter("cloud_lit", p.cloud_lit)
	sm.set_shader_parameter("cloud_dark", p.cloud_dark)
	sm.set_shader_parameter("cover", p.cover)
	sm.set_shader_parameter("sun_dir", sd)
	sm.set_shader_parameter("sun_glow", glow)
	sm.set_shader_parameter("stars", smoothstep(0.55, 1.0, ev))
	sm.set_shader_parameter("clock", clock)
	if not calm_here:
		sky_mat.set_shader_parameter("flash", flash)
	var energy := clampf((rad_to_deg(elev) + 4.0) / 10.0, 0.0, 1.0) * float(p.light)
	sun.light_energy = energy + flash * 1.5
	sun.light_color = (p.sun as Color).lerp(Color(0.75,0.84,1.0),flash)
	if sd.y > -0.99:
		sun.look_at_from_position(sd * 50.0, Vector3.ZERO, Vector3.UP if absf(sd.y) < 0.95 else Vector3.FORWARD)
	env.ambient_light_energy = lerpf(0.75, 0.25, night)
	# while you fly, the air thickens toward the edge of the place and up high, so its end never shows
	var haze_goal := 1.0
	if pilot.mode != Pilot.NONE:
		var g: RefCounted = grounds[place]
		var cp := cam.global_position
		var k: Vector2 = EDGE_HAZE[place]
		haze_goal += k.x * smoothstep(g.limit * 0.5, g.limit, Vector2(cp.x, cp.z).length())
		haze_goal += k.y * smoothstep(g.ceiling * 0.4, g.ceiling, cp.y)
	edge_haze = move_toward(edge_haze, haze_goal, dt * 1.5) if dt > 0.0 else haze_goal
	env.fog_density = p.fog * (1.18 if place == CITY else 1.0) * edge_haze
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
	for hero in [pilot_inst, pilot_hawk]:
		if calm_here:
			# the night places keep the bird you fly as dark as the flock
			var dark: float = calm.darkness()
			hero.light(sd, sun.light_color, (p.mid as Color).lerp(p.horizon, 0.5) * (1.0 - dark * 0.75), sun.light_energy * (1.0 - dark * 0.6), maxf(night, dark))
		else:
			hero.light(sd, sun.light_color, (p.mid as Color).lerp(p.horizon, 0.5), sun.light_energy, night)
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
	water_mat.set_shader_parameter("wind", wind * (0.6 if at_lake else (0.2 if calm_here else 1.0)))
	water_mat.set_shader_parameter("haze", float(p.fog) * 0.8 * edge_haze)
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
	flock.restless = clampf(dance.mood(restless) + (0.25 if p.storm else 0.0), 0.0, 1.0)
	if calm_here:
		calm.apply_sky(p, sd, night, wind, env.fog_light_color, env.fog_density)
	if west.here:
		west.apply_sky(p, sd, night, wind)
	if moon.here:
		moon.apply_sky(p, night)
	if lot.here:
		lot.apply_sky(p)


func _apply_lake(p: Dictionary, sd: Vector3, glow: float, night: float, dark: float, wind: float) -> void:
	var haze := env.fog_light_color.lerp(p.mid, 0.45).lerp(p.zenith, 0.18) * lerpf(1.0, 0.85, night)
	range_mat.set_shader_parameter("sun_dir", sd)
	range_mat.set_shader_parameter("sun_col", (p.sun as Color) * maxf(glow, 0.25))
	range_mat.set_shader_parameter("sky_col", (p.mid as Color).lerp(p.zenith, 0.3))
	range_mat.set_shader_parameter("haze_col", haze)
	range_mat.set_shader_parameter("haze", float(p.fog) * edge_haze)
	range_mat.set_shader_parameter("light", clampf((rad_to_deg(asin(clampf(sd.y, -1.0, 1.0))) + 4.0) / 10.0, 0.0, 1.0) * float(p.light) * 0.55)
	range_mat.set_shader_parameter("night", night)
	range_mat.set_shader_parameter("snow", settled)
	range_mat.set_shader_parameter("flash", flash)
	pine_mat.set_shader_parameter("clock", clock)
	pine_mat.set_shader_parameter("wind", wind)
	pine_mat.set_shader_parameter("snow", settled)
	pine_mat.set_shader_parameter("night", night)
	pine_mat.set_shader_parameter("haze_col", haze)
	pine_mat.set_shader_parameter("haze", float(p.fog) * edge_haze)
	shore_mat.set_shader_parameter("haze_col", haze)
	shore_mat.set_shader_parameter("haze", float(p.fog) * edge_haze)
	shore_mat.set_shader_parameter("snow", settled)
	shore_mat.set_shader_parameter("night", night)
	shore_mat.set_shader_parameter("dusk", dark)
	lake_mist_mat.set_shader_parameter("tint", mist_mat.get_shader_parameter("tint"))
	lake_mist_mat.set_shader_parameter("clock", clock)
	lake_mist_mat.set_shader_parameter("density", 0.26 if p.storm or p.snow else 0.08)


func _place_song_path(where: String = place) -> String:
	var entry: Variant = PLACE_SONGS.get(where, "")
	if entry is Array:
		for path: String in entry:
			if ResourceLoader.exists(path):
				return path
		return ""
	return entry if entry != "" and ResourceLoader.exists(entry) else ""


func _place_song() -> AudioStream:
	if place == WEST and west.ear.own_song:
		return west.ear.own_song
	if place == MOON and moon.ear.own_song:
		return moon.ear.own_song
	if place == LOT and lot.built and lot.ear.own_song:
		return lot.ear.own_song
	var path := _place_song_path()
	if path == "":
		return null
	if path in SONGS:
		if not place_songs.has(path):
			var copy: AudioStreamMP3 = load(path).duplicate()
			copy.loop = true
			place_songs[path] = copy
		return place_songs[path]
	var song: AudioStreamMP3 = load(path)
	song.loop = true
	return song


func _same_song(a: AudioStream, b: AudioStream) -> bool:
	return a != null and b != null and (a == b or place_songs.get(a.resource_path) == b or place_songs.get(b.resource_path) == a)


# While they dance to your music, the game's own songs wait.
func _songs() -> bool:
	return music_on and not dance.on


func _mix_music(dt: float) -> void:
	var own := _place_song() if PLACE_SONGS.has(place) else null
	# if the round is already playing this song, let it carry on instead of playing it twice
	var same: bool = place_music.stream != own and _same_song(music.stream, own)
	var want: AudioStream = null if same else own
	# a different song waits until the last one has faded out
	if want and place_music.stream != want and place_mix <= 0.0:
		place_music.stream = want
	var here: bool = want != null and place_music.stream == want
	# last fallback for the ringed moon if no song is found: a few soft held notes
	var held: bool = place == MOON and own == null and place_music.stream == null
	# Backlot 9 has no song yet: the others wait outside, and only the fire is heard
	var hushed: bool = place == LOT and own == null and place_music.stream == null
	here = here or held or hushed
	place_mix = move_toward(place_mix, 1.0 if here else 0.0, dt / MUSIC_FADE)
	music.volume_db = MUSIC_DB + linear_to_db(maxf(cos(place_mix * PI * 0.5), 0.0001))
	place_music.volume_db = MUSIC_DB + linear_to_db(maxf(sin(place_mix * PI * 0.5) * west.ear.duck(), 0.0001))
	music.stream_paused = not _songs() or place_mix >= 1.0
	place_music.stream_paused = not _songs()
	moon.ear.hold(place_mix if held and _songs() else 0.0)
	if held:
		pass
	elif place_mix > 0.0 and place_music.stream:
		if not place_music.playing and _songs() and not test_mode:
			place_music.play()
	elif place_music.stream:
		place_music.stop()
		if not here:
			place_music.stream = null
	if place_mix <= 0.0 and place_music.stream == null and music.stream and not music.playing and _songs() and not test_mode:
		music.play()


func _next_song() -> void:
	if songs.is_empty():
		return
	var own := _place_song() if PLACE_SONGS.has(place) else null
	if not _same_song(music.stream, own):
		song_at = (song_at + 1) % songs.size()
		music.stream = songs[song_at]
	if not test_mode and not _same_song(music.stream, place_music.stream):
		music.play()


func set_place(next: String) -> void:
	if next == place or not place_buttons.has(next):
		return
	if pilot.mode != Pilot.NONE and (pilot.mode >= Pilot.STAR or (next == MOON and pilot.mode == Pilot.HAWK)):
		stop_flying()  # the hawk stays on the Earth, and the others stay by the moon
	if pilot.mode != Pilot.NONE and next == LOT:
		stop_flying()  # no birds on the film set
	if west.here:
		west.enter(false)
	if moon.here:
		moon.leave()
	var was_lot := place == LOT
	if was_lot:
		lot.enter(false)
	var was_moon := place == MOON
	var was_west := place == WEST
	place = next
	var in_west := place == WEST
	var in_moon := place == MOON
	var in_lot := place == LOT
	var city := place == CITY
	var at_lake := place == LAKE
	idle = 0.0
	var calm_here: bool = calm.is_calm(place)
	var was_calm: bool = calm.place != ""
	if (calm_here or was_calm or in_west or was_west or in_moon or was_moon or in_lot or was_lot) and not test_mode:
		_crossfade()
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
	sound.calm = place if calm_here else ""
	sound.bell_time = -1.0
	sound.loon_time = -1.0
	calm.enter(place)
	env.sky.sky_material = calm.sky_mat if calm_here else sky_mat
	water_plane.visible = calm.water_visible() and not in_west and not in_moon and not in_lot
	for instance in mirror_flock:
		instance.visible = calm.mirror_visible() and not in_west and not in_moon and not in_lot
	if in_west:
		west.enter(true)
	if calm_here:
		pal_a = calm.palette(place, preset)
		pal_b = pal_a
		pal_mix = 1.0
	elif was_calm:
		pal_a = SKIES[preset]
		pal_b = pal_a
		pal_mix = 1.0
		flock.lift = 46.0
		flock.floor_h = 14.0
	if in_west or was_west or in_moon or was_moon or in_lot or was_lot:
		pal_a = _palette(preset)
		pal_b = pal_a
		pal_mix = 1.0
	if in_west:
		flock.lift = 34.0
		flock.floor_h = 7.0
		yaw = 0.16  # looking down the street
	if in_moon:
		moon.arrive()
	if in_lot:
		lot.enter(true)
	lot_row.visible = in_lot
	lot_keys.visible = in_lot
	bird_acts.visible = not in_lot
	show_moon_menu()
	dust_row.visible = in_west
	ride_btn.visible = in_west
	_update_sky_labels()
	falcon.auto = falcon_wanted and not dance.on and not calm_here and not in_moon and not in_lot
	if falcon_btn:
		falcon_btn.disabled = calm_here or in_moon or in_lot
	if drift_btn:
		drift_btn.visible = calm_here
	flock.set_roost(City.GROVE if city else (Lake.ROOST if at_lake else (calm.roost_site() if calm_here else (Vector3.ZERO if in_west else (Moon.ROOST if in_moon else Flock.REEDS)))))
	falcon.perch = City.PERCH if city else (Lake.PERCH if at_lake else Vector3.ZERO)
	if pilot.mode == Pilot.HAWK:
		falcon.state = Falcon.CIRCLE
	else:
		falcon.state = Falcon.AWAY
		falcon.timer = 7.0
	if pilot.mode != Pilot.NONE:
		# carry on flying in the new place, just behind the flock and clear of anything solid
		var g: RefCounted = grounds[place]
		var at := flock.center + Vector3(0, 6, 0) - pilot.forward() * 25.0
		at.y = maxf(at.y, g.height(at.x, at.z) + 12.0)
		pilot.landing.reset()
		pilot.pos = at
		if in_moon:
			moon.flight.begin(pilot,pilot.forward())
		elif was_moon:
			pilot.pitch = clampf(pilot.pitch,-0.4,0.4)
		if pilot.speed < pilot.TUNE[pilot.mode].slow: # it was standing
			pilot.speed = pilot.TUNE[pilot.mode].cruise
		pilot.vel = pilot.forward() * pilot.speed
		pilot.lowest = INF
		cam.global_position = at - pilot.forward() * fly_dist[pilot.mode] + Vector3(0, 3, 0)
	place_buttons[place].set_pressed_no_signal(true)
	for key in place_buttons:
		if key != place:
			place_buttons[key].set_pressed_no_signal(false)
	_apply_sky(0.0)
	_place_camera(1.0)
	Presence.update_activity(place + " · " + sky_name(), _presence_state())


# The sky button's own words: in the calm places each one is a mood of that place.
func sky_name() -> String:
	return _mood(preset) if calm else preset


func _mood(key: String) -> String:
	if place == MOON:
		return moon.label(key)
	if place == LOT:
		return lot.label(key)
	return west.label(key) if place == WEST else calm.label(place, key)


func _palette(key: String) -> Dictionary:
	if place == WEST:
		return west.palette(key)
	if place == MOON:
		return moon.palette(key)
	if place == LOT:
		return lot.palette(key)
	return calm.palette(place, key) if calm.is_calm(place) else SKIES[key]


func _update_sky_labels() -> void:
	for k in sky_buttons.keys():
		sky_buttons[k].text = _mood(k)
		sky_buttons[k].icon = _sky_dot(k)


# A soft cross-fade from the last place to the new one, so the light never jumps.
func _crossfade(long := 1.6) -> void:
	if fade_rect == null or DisplayServer.get_name() == "headless":
		return
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	fade_rect.texture = ImageTexture.create_from_image(img)
	fade_rect.modulate.a = 1.0
	fade_rect.visible = true
	if fade_tw:
		fade_tw.kill()
	fade_tw = create_tween()
	fade_tw.tween_property(fade_rect, "modulate:a", 0.0, long).set_trans(Tween.TRANS_SINE)
	fade_tw.tween_callback(func(): fade_rect.visible = false)


func set_sky(name: String) -> void:
	if name == preset and pal_mix >= 1.0:
		return
	var m := smoothstep(0.0, 1.0, pal_mix)
	var cur := {}
	for key in pal_b.keys():
		cur[key] = _lerp_pal(pal_a, pal_b, m, key)
	pal_a = cur
	pal_b = _palette(name)
	pal_mix = 0.0
	preset = name
	Presence.update_activity(place + " · " + sky_name(), _presence_state())
	for k in sky_buttons.keys():
		sky_buttons[k].set_pressed_no_signal(k == name)


# ---------------------------------------------------------------- evening and roost

func start_roost() -> void:
	if phase == ROOST or phase == NIGHT or lot.here:
		return
	phase = ROOST
	phase_t = 0.0
	flock.roosting = true
	flock.roost_prog = 0.0
	var where := {CITY: "down they go, into the pines", LAKE: "down they go, into the pines on the island",
		WEST: "down they go, onto the roofs and the hitching rails", MOON: "down they go, into the crystals round the crater"}
	where.merge(Calm.ROOST_SAY)
	_say(where.get(place, "down they go, into the reeds for the night"), 0.0)


func new_evening() -> void:
	phase = DAWN
	phase_t = 0.0
	flock.lift_off()
	_say("another evening", 0.0)


func _update_phase(dt: float) -> void:
	if lot.here:
		return  # the evening waits for you
	phase_t += dt
	match phase:
		FLY:
			if auto_evening and not dance.on:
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
				var quiet := {CITY: "all settled. the city lights come on", LAKE: "all settled. the lake goes still",
					WEST: "all settled. the lamps burn low in Dry Feather", MOON: "all settled. the crystals glow with sleeping stars"}
				quiet.merge(Calm.NIGHT_SAY)
				_say(quiet.get(place, "all settled. the marsh goes quiet"), 0.0)
		NIGHT:
			ev = move_toward(ev, 1.0, dt / 20.0)
			if (auto_evening or dance.on) and phase_t > 32.0:
				new_evening()
		DAWN:
			ev = move_toward(ev, 0.0, dt / 5.0)
			if ev <= 0.0:
				phase = FLY
				phase_t = 0.0


# ---------------------------------------------------------------- frame

func _process(dt: float) -> void:
	_mix_music(dt)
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

	# cursor and wind: the mouse alone does nothing; a click puffs, holding blows. None while you fly.
	var flying := pilot.mode != Pilot.NONE
	var busy: bool = flying or west.busy() or lot.here
	puff = maxf(puff - dt, 0.0)
	var pad_wind := (pad_a or pad_rt) and not busy
	var aim := get_viewport().get_visible_rect().get_center() if pad_wind else mouse
	var ro := cam.project_ray_origin(aim)
	var rd := cam.project_ray_normal(aim)
	flock.ray_o = ro
	flock.ray_d = rd
	flock.cursor_on = cursor_scares and not busy and not pad_active and mouse_idle < 2.0 and not menu.visible and not rdrag
	flock.wind_on = (lhold or puff > 0.0 or pad_wind) and not menu.visible and not busy
	if flock.wind_on:
		flock.gust = minf(flock.gust + dt * 60.0, 45.0)
		var push := rd * 0.8 + cam.global_basis.x * drag_vel.x * 0.02 - cam.global_basis.y * drag_vel.y * 0.02
		flock.wind_dir = rd if pad_wind else push.normalized()
	else:
		flock.gust = maxf(flock.gust - dt * 40.0, 0.0)
	wind_cue.blow(flock.wind_on, aim, flock.gust / 45.0, dt)
	drag_vel = drag_vel.lerp(Vector2.ZERO, minf(dt * 4.0, 1.0))

	if flying:
		_fly(dt)

	if moon.here:
		moon.flight.escort(self,dt)
		var local: Transform3D = moon.flight.sky.inverse()
		flock.ray_o = local*ro
		flock.ray_d = local.basis*rd
		if flock.wind_on: flock.wind_dir = local.basis*flock.wind_dir

	# the falcon
	falcon.step(dt, flock)
	if falcon.started:
		_say("a peregrine falcon is hunting", 0.0)
	var peaceful: bool = calm.is_calm(place) or moon.here
	# in the calm places nothing hunts: the flock does not fear even the hawk you fly yourself
	flock.falcon_pos = Vector3(1e6, 1e6, 1e6) if peaceful else falcon.pos
	flock.falcon_vel = Vector3.ZERO if peaceful else falcon.vel
	wave_cool -= dt
	if peaceful:
		pass
	elif falcon.just_struck:
		flock.add_wave(falcon.pos)
		wave_cool = 0.45
	elif falcon.state == Falcon.STOOP or falcon.state == Falcon.PASS or (pilot.mode == Pilot.HAWK and (pilot.dive_t > 0.0 or pilot.speed > 24.0)):
		if wave_cool <= 0.0 and falcon.pos.distance_to(flock.center) < 50.0:
			flock.add_wave(falcon.pos)
			wave_cool = 0.6
	var stoop := falcon.state == Falcon.STOOP or falcon.state == Falcon.PASS
	if pilot.mode == Pilot.HAWK:
		stoop = pilot.dive_t > 0.0
	for fm in [falcon_mat, falcon_mat_m]:
		fm.set_shader_parameter("flap_amp", 0.08 if stoop else 0.55)
		fm.set_shader_parameter("glide_min", pilot.flap if pilot.mode == Pilot.HAWK else 0.0)

	# the flock thinks at a steady half pace; the drawing glides them forward in between
	sim_acc += dt
	if lot.here and not dance.on_set():
		sim_acc = 0.0  # the starlings are not on the film set; the fire has a flock of its own
	dance.step(dt)
	if sim_acc >= 1.0 / 30.0:
		flock.step(minf(sim_acc, 1.0 / 20.0))
		sim_acc = 0.0
		calm.after_flock()
		west.after_flock()
		moon.after_flock()
	bird_mat.set_shader_parameter("ahead", sim_acc)
	bird_mat_m.set_shader_parameter("ahead", sim_acc)
	calm.step(dt)
	lake_light.step(dt)
	west.step(dt)
	moon.step(dt)
	lot.step(dt)
	dance.steer(dt)
	_apply_sky(dt)
	_place_camera(dt)

	# sound follows the flock
	if sound.on and not lot.here:
		var to := flock_inst.transform * flock.center - cam.global_position
		var d := to.length()
		var near := clampf(1.0 - (d - 30.0) / 200.0, 0.05, 1.0)
		var live := 1.0 - float(flock.landed_count) / float(maxi(flock.n, 1))
		sound.whoosh = (0.15 + flock.activity * 1.4) * near * live * (0.5 + count_k) * (0.7 if moon.here else 1.0)
		sound.pan = clampf(cam.global_basis.x.dot(to / maxf(d, 1.0)), -1.0, 1.0)
		sound.gust = flock.gust / 45.0
		sound.chatter = 0.25 + (0.8 if phase == ROOST else 0.0) - (0.25 if phase == NIGHT else 0.0)

	if mouse_idle > 3.0 and not menu.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _place_camera(dt: float) -> void:
	if lot.here:
		lot.camera(dt)
		return
	if west.busy():
		west.camera(dt)
		return
	if pilot.mode != Pilot.NONE:
		_chase_camera(dt)
		return
	var goal := flock.center
	if flock.landed_count >= flock.n:
		goal = flock.roost_c + Vector3(0, 22, 0)
	focus = focus.lerp(goal, minf(dt * 0.7, 1.0))
	if idle > 6.0 and dt < 1.0:
		yaw += dt * (moon.orbit() if moon.here else 0.03)
	var flat := Vector3(focus.x, 0, focus.z) + Vector3(sin(yaw), 0, cos(yaw)) * dist
	var lim := 185.0
	if flat.length() > lim:
		flat = flat.normalized() * lim
	if place == LAKE:
		# keep the camera out of the island pines
		var off := flat - Vector3(Lake.ISLAND.x, 0, Lake.ISLAND.z)
		if off.length() < Lake.ISLAND_R + 32.0:
			flat = Vector3(Lake.ISLAND.x, 0, Lake.ISLAND.z) + off.normalized() * (Lake.ISLAND_R + 32.0)
	if calm.is_calm(place):
		flat = calm.keep_camera(flat)
	if moon.here:
		flat = moon.keep_camera(flat)
	var p := flat + Vector3(0, cam_h + (29.0 if place == CITY else (25.0 if west.here else calm.camera_lift())), 0)
	cam.global_position = (flock_inst.transform.inverse()*cam.global_position).lerp(p, minf(dt * 1.5, 1.0)) if dt < 1.0 else p
	var look := focus - Vector3(0, 10.0, 0)
	if look.distance_to(cam.global_position) > 1.0:
		cam.look_at(look, Vector3.UP)
		cam.rotate_object_local(Vector3.RIGHT, pitch)
	if moon.here: cam.global_transform = moon.flight.sky * cam.global_transform
	rain.global_position = cam.global_position + Vector3(-6, 32, 0) - cam.global_basis.z * 32.0
	snow.global_position = cam.global_position + Vector3(0, 30, 0) - cam.global_basis.z * 30.0


# ---------------------------------------------------------------- flying yourself

func start_flying(kind: int) -> void:
	if lot.here:
		lot.play()
		return
	if menu.visible:
		toggle_menu()
	if west.busy():
		west.stop_ride(false)
		end_ride_hint()
	if pilot.mode == kind:
		return
	if kind >= Pilot.STAR and not moon.here or kind == Pilot.HAWK and moon.here:
		return
	var switching: bool = moon.here and pilot.mode != Pilot.NONE
	var previous := pilot.pos
	var angles := Vector2(pilot.yaw,pilot.pitch)
	var kept := Vector2(look_yaw, look_pitch) if pilot.mode != Pilot.NONE and camera_stays else Vector2.ZERO
	stop_flying()
	if kind == Pilot.BIRD:
		# the bird nearest the middle of what you are looking at
		var near := cam.global_position - cam.global_basis.z * cam.global_position.distance_to(flock_inst.transform*flock.center)
		if flock.take(flock_inst.transform.inverse()*near) < 0:
			return
		pilot.start(kind, flock_inst.transform*flock.ctrl_pos, flock_inst.basis*flock.ctrl_vel)
	elif kind >= Pilot.STAR:
		moon.start_actor(kind, previous if switching else Vector3.INF)
	else:
		falcon.take(flock)
		pilot.start(kind, falcon.pos, falcon.vel)
	var g: RefCounted = grounds[place]
	if moon.here:
		if switching: pilot.pos = previous
		moon.flight.lift(pilot,Pilot.TUNE[kind].radius)
		if switching:
			# Keep the horizon and the camera spring even in a vertical climb.
			pilot.yaw = angles.x
			pilot.pitch = angles.y
			pilot._update_vel()
		else:
			moon.flight.begin(pilot,flock_inst.basis*flock.ctrl_vel if kind == Pilot.BIRD else -cam.global_basis.z)
	else:
		pilot.pos.y = maxf(pilot.pos.y, g.height(pilot.pos.x, pilot.pos.z) + Pilot.TUNE[kind].radius)
	pilot.lowest = INF
	chase_fwd = pilot.forward()
	lhold = false
	puff = 0.0
	flock.wind_on = false
	flock.cursor_on = false
	_write_pilot()
	_set_pilot_draw()
	fly_steer = Vector2.ZERO
	look_yaw = kept.x
	look_pitch = kept.y
	pilot.sense = steer_factor()
	_show_fly_hint()
	Presence.update_activity(place + " · " + sky_name(), _presence_state())


func stop_flying() -> void:
	if pilot.mode == Pilot.NONE:
		return
	if pilot.mode == Pilot.BIRD:
		flock.ctrl_pos = flock_inst.transform.inverse()*pilot.pos
		flock.ctrl_vel = pilot.vel*flock_inst.basis
		flock.release()
		if phase == NIGHT:
			flock.land_everyone()  # everyone else is asleep, so it settles in beside them
	elif pilot.mode >= Pilot.STAR:
		moon.stop_actor()
	else:
		falcon.pos = pilot.pos
		falcon.vel = pilot.vel
		falcon.release()
	pilot.landing.reset()
	pilot.mode = Pilot.NONE
	calm.drifting = false
	_set_pilot_draw()
	# the watching camera carries on from where the chase camera is
	var off := flock_inst.transform.inverse()*cam.global_position - flock.center
	yaw = atan2(off.x, off.z)
	focus = flock_inst.transform.inverse()*pilot.pos
	idle = 0.0
	look_yaw = 0.0
	look_pitch = 0.0
	if hint_tween:
		hint_tween.kill()
	hint.modulate.a = 0.0
	hint.text = PAD_HINT if pad_active else MOUSE_HINT
	Presence.update_activity(place + " · " + sky_name(), _presence_state())


# The horse and his rider, the sheriff and the driver, in Dry Feather only.
func show_ride_hint() -> void:
	if lot.busy():
		show_lot_keys()
		return
	Presence.update_activity(place + " · " + sky_name(), _presence_state())
	if west.driving:
		hint.text = DryFeather.DRIVE_PAD if pad_active else DryFeather.DRIVE_HINT
	elif west.law.on:
		hint.text = west.law.PAD if pad_active else west.law.HINT
	else:
		hint.text = DryFeather.RIDE_PAD if pad_active else DryFeather.RIDE_HINT
	if hint_tween:
		hint_tween.kill()
	hint.modulate.a = 0.0
	hint_tween = create_tween()
	hint_tween.tween_property(hint, "modulate:a", 0.95, 0.4)
	hint_tween.tween_interval(9.0)
	hint_tween.tween_property(hint, "modulate:a", 0.0, 2.0)


# The fire and its two birds have their own small sign with pictures, so the line below stays away.
func show_lot_keys() -> void:
	if hint_tween:
		hint_tween.kill()
	hint.modulate.a = 0.0
	if lot.hud:
		lot.hud.again()


func end_ride_hint() -> void:
	Presence.update_activity(place + " · " + sky_name(), _presence_state())
	if pilot.mode != Pilot.NONE:
		_show_fly_hint()
		return
	if hint_tween:
		hint_tween.kill()
	hint.modulate.a = 0.0
	hint.text = PAD_HINT if pad_active else MOUSE_HINT


func soft_cut() -> void:
	if not test_mode:
		_crossfade(0.9)


func set_west_dust(k: int) -> void:
	west.set_dust(k)
	west_dust = k
	west_dust_chosen = true
	show_dust()
	save_settings()


func show_dust() -> void:
	for i in dust_buttons.size():
		dust_buttons[i].set_pressed_no_signal(i == west.dust_level)


func _presence_state() -> String:
	if lot and lot.here:
		return lot.presence()
	if west and west.busy():
		if west.driving:
			return "driving the train"
		if west.riding:
			return "riding the horse with no name"
		var birds: int = west.law.hits
		if birds > 0:
			return "playing as the sheriff · %d %s" % [birds, "bird" if birds == 1 else "birds"]
		return "playing as the sheriff"
	match pilot.mode:
		Pilot.BIRD: return "flying as starlight" if moon.here else "flying as the brightest star"
		Pilot.HAWK: return "flying as the hawk"
	if pilot.mode >= Pilot.STAR:
		return moon.presence(pilot.mode)
	return "flying as the wind"


func _set_pilot_draw() -> void:
	pilot_inst.select(pilot.mode == Pilot.BIRD)
	pilot_hawk.select(pilot.mode == Pilot.HAWK)
	for instance in watching_hawks:
		instance.visible = pilot.mode != Pilot.HAWK
	for mat in [bird_mat, bird_mat_m]:
		mat.set_shader_parameter("near_fade", 8.0 if pilot.mode != Pilot.NONE else 0.0)
	moon.show_actor(pilot.mode)


func _write_pilot(dt := 0.0) -> void:
	if pilot.mode == Pilot.BIRD:
		pilot_inst.fly(pilot, dt)
		flock.ctrl_pos = pilot.pos
		flock.ctrl_vel = pilot.vel
	elif pilot.mode == Pilot.HAWK:
		pilot_hawk.fly(pilot, dt)
		falcon.pos = pilot.pos
		falcon.vel = pilot.vel
		falcon.bank = pilot.bank
	elif pilot.mode >= Pilot.STAR:
		moon.write_actor(dt)


func _land_button() -> void:
	if pilot.mode == Pilot.NONE or menu.visible:
		return
	fly_steer = Vector2.ZERO
	calm.drifting = false
	if calm.board_sleigh():
		_show_fly_hint()
		return
	var was_air := pilot.landing.state == pilot.landing.AIR
	if pilot.mode == Pilot.ICE_COMET: moon.garden.reset()
	pilot.landing.toggle(pilot, grounds[place])
	if was_air and pilot.landing.state == pilot.landing.AIR and (calm.is_calm(place) or moon.here):
		_say(calm.nowhere_to_land(), 0.0)
	_show_fly_hint()


func _show_fly_hint() -> void:
	if pilot.mode == Pilot.NONE:
		return
	hint.text = _fly_hint_text()
	if hint_tween:
		hint_tween.kill()
	hint.modulate.a = 0.0
	hint_tween = create_tween()
	hint_tween.tween_property(hint, "modulate:a", 0.95, 0.4)
	hint_tween.tween_interval(5.0)
	hint_tween.tween_property(hint, "modulate:a", 0.0, 2.0)


# The slider runs from 0.6 to about 1.9 times the gentle default; 0.3 on the slider is the default.
func steer_factor() -> float:
	return 0.6 + steer_sense * 1.333


func _key_axis(neg_a: Key, neg_b: Key, pos_a: Key, pos_b: Key) -> float:
	var v := 0.0
	if Input.is_physical_key_pressed(pos_a) or Input.is_physical_key_pressed(pos_b):
		v += 1.0
	if Input.is_physical_key_pressed(neg_a) or Input.is_physical_key_pressed(neg_b):
		v -= 1.0
	return v


# Ease toward what is held: slowly in, a bit quicker back to nothing, so a tap is a small correction.
func _ease_axis(cur: float, want: float, dt: float) -> float:
	var building := absf(want) > 0.01 and (signf(want) == signf(cur) or absf(cur) < 0.01)
	var rate := (STEER_IN * steer_factor() if building else STEER_OUT)
	return move_toward(cur, want, dt * rate)


# What the player is asking for this frame. The self test can set fly_override to fly by itself.
var fly_override := {}

func _fly(dt: float) -> void:
	var steer := Vector2.ZERO
	var faster := 0.0
	var slower := 0.0
	var up := false
	var dive := false
	var hawk := pilot.mode == Pilot.HAWK
	if not fly_override.is_empty():
		steer = fly_override.get("steer", Vector2.ZERO)
		faster = fly_override.get("faster", 0.0)
		slower = fly_override.get("slower", 0.0)
		up = fly_override.get("up", false)
		dive = fly_override.get("dive", false)
	else:
		# keys or the stick steer; the mouse never does
		var want := Vector2.ZERO
		if not menu.visible:
			if pad_active:
				var st := _stick(pad_walk)
				want = Vector2(st.x, -st.y)
				faster = pad_rt_v
				slower = pad_lt_v
				up = pad_a and not hawk
				dive = pad_a and hawk
			else:
				want.x = _key_axis(KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT)
				want.y = _key_axis(KEY_S, KEY_DOWN, KEY_W, KEY_UP)
				faster = 1.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 0.0
				slower = 1.0 if Input.is_physical_key_pressed(KEY_CTRL) else 0.0
				up = Input.is_physical_key_pressed(KEY_SPACE)
				dive = lhold and hawk
		if calm.drifting:
			if not want.is_zero_approx() or faster > 0.0 or slower > 0.0 or up or dive:
				calm.drifting = false  # any steering gives you the bird back
			else:
				var d: Vector3 = calm.drift_steer(pilot, grounds[place], dt)
				fly_steer = Vector2(d.x, d.y)
				slower = d.z
		if not calm.drifting:
			fly_steer = Vector2(_ease_axis(fly_steer.x, want.x, dt), _ease_axis(fly_steer.y, want.y, dt))
		steer = fly_steer
	pilot.sense = steer_factor()
	if moon.here:
		up = moon.before_flight(dt, up, not steer.is_zero_approx())
	pilot.step(dt, steer, faster, slower, up, dive, grounds[place])
	if moon.here:
		moon.slide(dt)
	_write_pilot(dt)


func _chase_camera(dt: float) -> void:
	if moon.here:
		moon.flight.camera(self,dt,moon.chase(pilot.mode))
		return
	var rest := pilot.landing.folded
	var d: float = lerpf(fly_dist[pilot.mode], 1.75 * pilot.landing.scale, rest)
	var snap := dt >= 1.0
	var f := pilot.forward()
	chase_fwd = f if snap else chase_fwd.slerp(f, minf(dt * 1.4, 1.0)).normalized()
	_ease_look(dt)
	# follow climbs and dives only partly, so the horizon stays in view
	var flat := Vector2(chase_fwd.x, chase_fwd.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector2(-sin(pilot.yaw), -cos(pilot.yaw))
	flat = flat.rotated(-look_yaw)
	var e := clampf(asin(clampf(chase_fwd.y, -1.0, 1.0)) * 0.45, -0.3, 0.3) - look_pitch
	var back := Vector3(flat.x * cos(e), sin(e), flat.y * cos(e))
	var goal := pilot.pos - back * d + Vector3.UP * lerpf(d * 0.3 + 0.6, 0.32 * pilot.landing.scale, rest)
	var clearance := lerpf(1.6, 0.24, rest)
	var g: RefCounted = grounds[place]
	goal.y = maxf(goal.y, g.height(goal.x, goal.z) + clearance)
	goal = _clear_view(pilot.pos, goal, g, lerpf(0.6, 0.05, rest))
	var p := goal if snap else cam.global_position.lerp(goal, minf(dt * 3.0, 1.0))
	p.y = maxf(p.y, g.height(p.x, p.z) + clearance)
	cam.global_position = p
	var look := pilot.pos + chase_fwd * d * 0.35 + Vector3.UP * 0.3
	# looking around: turn toward the bird itself
	look = look.lerp(pilot.pos, clampf((absf(look_yaw) + absf(look_pitch)) * 1.5, 0.0, 1.0))
	look = look.lerp(pilot.pos + Vector3.UP * (0.065 * pilot.landing.scale), rest)
	var to := look - p
	var level := Vector2(to.x, to.z).length()
	if to.y < -level * 0.75:  # never look down steeper than about 37 degrees
		look.y = p.y - level * 0.75
	if look.distance_to(p) > 0.5:
		cam.look_at(look, Vector3.UP)
	rain.global_position = p + Vector3(-6, 32, 0) - cam.global_basis.z * 32.0
	snow.global_position = p + Vector3(0, 30, 0) - cam.global_basis.z * 30.0


# In a calm place, the bird can fly itself on a slow, pretty path. The hints fade away,
# and any steering hands it back to you.
func start_drift() -> void:
	if not calm.is_calm(place):
		return
	if menu.visible:
		toggle_menu()
	if pilot.mode == Pilot.NONE:
		start_flying(Pilot.BIRD)
		if pilot.mode == Pilot.NONE:
			return
	var l: RefCounted = pilot.landing
	if l.state == l.REST:
		l.launch(pilot, grounds[place])
	elif l.state == l.APPROACH:
		l.cancel(pilot, grounds[place])
	calm.start_drift()
	if hint_tween:
		hint_tween.kill()
	hint_tween = create_tween()
	hint_tween.tween_property(hint, "modulate:a", 0.0, 1.5)
	if msg_tw:
		msg_tw.kill()
	msg_tw = create_tween()
	msg_tw.tween_property(msg, "modulate:a", 0.0, 1.5)


# ---------------------------------------------------------------- the chase camera after right drag
# Two modes, chosen in the menu: the camera swings back behind the bird, or it stays at the angle
# you left it (the default). It always follows and turns with the bird. A middle click centres it.
var camera_stays := true
var camera_btn: CheckButton
var recentre := false


func set_camera_stays(on: bool) -> void:
	camera_stays = on
	if camera_btn:
		camera_btn.set_pressed_no_signal(on)
	save_settings()
	if pilot.mode != Pilot.NONE:
		_show_fly_hint()


# How much dust Dry Feather has, and whether that was your own choice.
var west_dust := 3
var west_dust_chosen := false
var west_best := 0  # the most birds the sheriff ever shot in one go
var lot_best := 0.0  # the most of the film city that ever burned in one take
var lot_secrets := {}


func recentre_camera() -> void:
	recentre = true


# The right stick looks around the bird just as a right drag does; it never changes where it flies.
# Round and round is fine, so the angle wraps instead of stopping behind you.
func _look_with_stick(dt: float) -> bool:
	if not pad_active or menu.visible:
		return false
	var look := _stick(pad_look)
	if look.is_zero_approx():
		return false
	look_yaw = wrapf(look_yaw - look.x * 2.4 * dt, -PI, PI)
	look_pitch = clampf(look_pitch + look.y * 1.5 * dt, -0.5, 0.9)
	return true


func _ease_look(dt: float) -> void:
	if rdrag or _look_with_stick(minf(dt, 0.1)):
		recentre = false
		return
	if camera_stays and not recentre:
		return
	var k := minf(dt * (3.0 if recentre else 1.3), 1.0)
	look_yaw = lerpf(look_yaw, 0.0, k)
	look_pitch = lerpf(look_pitch, 0.0, k)
	if recentre and absf(look_yaw) + absf(look_pitch) < 0.005:
		look_yaw = 0.0
		look_pitch = 0.0
		recentre = false


# Pull the camera in toward the bird if anything solid stands between them.
func _clear_view(from: Vector3, to: Vector3, g: RefCounted, margin := 0.6) -> Vector3:
	for k in range(2, 9):
		var t := k / 8.0
		var q := from.lerp(to, t)
		# the margin grows from the bird outward: a bird standing on the ground is not in the way
		if q.y < g.height(q.x, q.z) + margin * t:
			return from.lerp(to, maxf(t - 0.125, 0.2))
	return to


func _fly_hint_text() -> String:
	if moon.here:
		var words: String = moon.hint(pilot.mode, pad_active)
		return words.replace("Right drag looks around.", "Right drag looks around, middle click centres.") if camera_stays else words
	if pad_active:
		return FLY_HINTS[pilot.mode][1]
	var text: String = FLY_HINTS[pilot.mode][0]
	if camera_stays:
		text = text.replace("Right drag looks around.", "Right drag looks around, middle click centres.")
	return text


# ---------------------------------------------------------------- settings

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return
	# Before version two the cursor always frightened them. Now that is off unless chosen again.
	if int(cfg.get_value("settings", "version", 1)) >= SETTINGS_VERSION:
		cursor_scares = bool(cfg.get_value("settings", "cursor_avoid", false))
	steer_sense = clampf(float(cfg.get_value("settings", "steer_sense", steer_sense)), 0.0, 1.0)
	camera_stays = bool(cfg.get_value("settings", "camera_stays", true))
	calm_less_motion = bool(cfg.get_value("settings", "less_motion", false))
	calm_rumble = bool(cfg.get_value("settings", "rumble", true))
	west_dust_chosen = cfg.has_section_key("settings", "west_dust")
	west_dust = clampi(int(cfg.get_value("settings", "west_dust", 3)), 0, 3)
	west_best = maxi(int(cfg.get_value("west", "best", 0)), 0)
	if west:
		west.law.best = west_best
	lot_best = clampf(float(cfg.get_value("backlot", "best", 0.0)), 0.0, 1.0)
	lot_secrets = {}
	for word in cfg.get_value("backlot", "secrets", []):
		lot_secrets[String(word)] = true
	if lot:
		lot.best = lot_best
		lot.secrets = lot_secrets
	moon_less_dust = bool(cfg.get_value("moon", "less_dust", false))
	moon_less_glow = bool(cfg.get_value("moon", "less_glow", false))
	moon_surprise_found = bool(cfg.get_value("moon", "surprise_found", false))
	if calm:
		calm.less_motion = calm_less_motion
		calm.rumble = calm_rumble


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(settings_path)
	cfg.set_value("settings", "version", SETTINGS_VERSION)
	cfg.set_value("settings", "cursor_avoid", cursor_scares)
	cfg.set_value("settings", "steer_sense", steer_sense)
	cfg.set_value("settings", "camera_stays", camera_stays)
	if calm:
		cfg.set_value("settings", "less_motion", calm.less_motion)
		cfg.set_value("settings", "rumble", calm.rumble)
	if west_dust_chosen:
		cfg.set_value("settings", "west_dust", west_dust)
	if west and west.law.best > 0:
		west_best = west.law.best
		cfg.set_value("west", "best", west_best)
	if lot and (lot.best > 0.0 or not lot.secrets.is_empty()):
		lot_best = lot.best
		cfg.set_value("backlot", "best", lot_best)
		cfg.set_value("backlot", "secrets", lot.secrets.keys())
	# the moon's own lines appear only once one of them has been changed
	if moon_less_dust or moon_less_glow or moon_surprise_found or cfg.has_section("moon"):
		cfg.set_value("moon", "less_dust", moon_less_dust)
		cfg.set_value("moon", "less_glow", moon_less_glow)
		cfg.set_value("moon", "surprise_found", moon_surprise_found)
	cfg.save(settings_path)


# ---------------------------------------------------------------- input

func _reset_pad() -> void:
	pad_walk = Vector2.ZERO
	pad_look = Vector2.ZERO
	pad_a = false
	pad_rt = false
	pad_rt_v = 0.0
	pad_lt_v = 0.0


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
	menu_hint.text = "D-pad or left stick to move.   A to choose.   B to go back." if active else MENU_HINT
	if pilot.mode != Pilot.NONE:
		_show_fly_hint()
		return
	if west.busy() or lot.busy():
		show_ride_hint()
		return
	hint.text = PAD_HINT if active else MOUSE_HINT
	_show_hint(0.0)


# The arrow keys walk through the menu, like the D-pad. The first press only shows where you are.
func _menu_keys(e: InputEvent) -> void:
	if not menu.visible:
		return
	if e is InputEventKey and e.pressed and e.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB]:
		if not key_nav:
			key_nav = true
			_set_menu_focus()
			get_viewport().set_input_as_handled()
	elif key_nav and (e is InputEventMouseButton or (e is InputEventMouseMotion and e.relative.length() > 3.0)):
		key_nav = false
		_set_menu_focus()


func _set_menu_focus() -> void:
	var enabled := (pad_active or key_nav) and menu.visible
	for control in menu_controls:
		if not enabled and control.has_focus():
			control.release_focus()
		# Sky buttons already supported keyboard focus before controller use.
		control.focus_mode = Control.FOCUS_ALL if enabled or sky_buttons.values().has(control) else Control.FOCUS_NONE
	if enabled:
		# start where you are, not at the first place
		(settings_btn if settings_page.visible else place_buttons[place]).grab_focus()


func _stick(raw: Vector2) -> Vector2:
	var strength := clampf((raw.length() - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), 0.0, 1.0)
	return raw.normalized() * strength * strength


func _walk(delta: Vector2) -> void:
	yaw -= delta.x * 0.005
	cam_h = clampf(cam_h + delta.y * 0.12, 28.0 if moon.here else 4.0, 95.0 if moon.here else 80.0)
	idle = 0.0


func _move_pad(dt: float) -> void:
	if menu.visible or pilot.mode != Pilot.NONE or west.busy() or lot.busy():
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
	if not menu.visible and pilot.mode == Pilot.NONE and not west.busy() and not lot.here and not (lhold or pad_a or pad_rt) and flock.gust > 25.0:
		var rd := cam.project_ray_normal(aim)
		flock.add_wave(flock_inst.transform.inverse()*(cam.global_position + rd * cam.global_position.distance_to(flock_inst.transform*flock.center)))


func _input(e: InputEvent) -> void:
	if e is InputEventMouse or e is InputEventKey:
		_use_pad(false)
		_menu_keys(e)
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
			JOY_AXIS_TRIGGER_RIGHT:
				var pulled := pad_rt
				pad_rt = e.axis_value > (0.2 if pad_rt else 0.35)
				if pad_rt and not pulled and west.law.on:
					west.law.shoot()
				pad_rt_v = clampf((e.axis_value - 0.1) / 0.9, 0.0, 1.0)
			JOY_AXIS_TRIGGER_LEFT:
				pad_lt_v = clampf((e.axis_value - 0.1) / 0.9, 0.0, 1.0)
	elif e.button_index == JOY_BUTTON_A:
		pad_a = e.pressed
		if e.pressed:
			west.jump()
	elif e.pressed:
		match e.button_index:
			JOY_BUTTON_START: toggle_menu()
			JOY_BUTTON_B:
				if menu.visible and settings_page.visible:
					show_settings(false)
				elif menu.visible:
					toggle_menu()
				elif west.busy():
					get_off()
				elif lot.busy():
					lot.stop()
				elif pilot.mode != Pilot.NONE:
					stop_flying()
			JOY_BUTTON_BACK:
				if west.here and not menu.visible:
					west.switch()
			JOY_BUTTON_DPAD_UP:
				if west.here and not menu.visible:
					west.switch_law()
				elif lot.here:
					lot.turn_hawk()
			JOY_BUTTON_DPAD_DOWN:
				if west.here and not menu.visible:
					west.switch_train()
			JOY_BUTTON_DPAD_LEFT:
				if lot.here and not menu.visible:
					lot.call_phoenix()
			JOY_BUTTON_LEFT_STICK: west.switch_cab()
			JOY_BUTTON_Y: save_clip()
			JOY_BUTTON_X:
				if west.busy():
					west.rear()
				elif lot.here:
					lot.grab()
				else:
					_land_button()
			JOY_BUTTON_RIGHT_STICK: recentre_camera()
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
				var step := 1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1
				set_sky(ORDER[posmod(ORDER.find(preset) + step, ORDER.size())])
	if blowing and not (pad_a or pad_rt):
		_release_gust(get_viewport().get_visible_rect().get_center())


# Esc, nought or B: off the horse and back to watching.
func get_off() -> void:
	west.was_flying = Pilot.NONE
	west.stop_ride()


func _unhandled_input(e: InputEvent) -> void:
	var flying: bool = pilot.mode != Pilot.NONE or west.busy() or lot.busy()
	if e.is_action_pressed("ui_cancel"):
		if west.busy() and not menu.visible:
			get_off()
		elif lot.busy() and not menu.visible:
			lot.stop()
		elif flying and not menu.visible:
			stop_flying()
		elif menu.visible and settings_page.visible:
			show_settings(false)
		else:
			toggle_menu()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_F: toggle_fullscreen()
			KEY_F9: save_clip()
			KEY_L when not lot.here: _land_button()
			KEY_H, KEY_R, KEY_G, KEY_T when west.here and not menu.visible:
				if e.keycode == KEY_H:
					west.switch()
				elif e.keycode == KEY_T:
					west.switch_train()
				elif e.keycode == KEY_G:
					west.switch_law()
				else:
					west.rear()
			KEY_B, KEY_C when west.driving and not menu.visible:
				if e.keycode == KEY_B:
					west.ring_bell()
				else:
					west.switch_cab()
			KEY_Z when lot.here and not menu.visible: lot.call_phoenix()
			KEY_E when lot.here: lot.turn_hawk()
			KEY_Q when lot.here: lot.grab()
			KEY_1, KEY_KP_1, KEY_2, KEY_KP_2, KEY_3, KEY_KP_3 when lot.here:
				# 1 the nights, 2 just burn; there is nothing to land on and nowhere to drift
				if e.keycode in [KEY_1, KEY_KP_1]:
					lot.play(maxi(lot.night, 1))
				elif e.keycode in [KEY_2, KEY_KP_2]:
					lot.play(0)
			KEY_0, KEY_KP_0 when lot.here: lot.stop()
			KEY_W, KEY_SPACE, KEY_UP, KEY_S, KEY_DOWN, KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT, KEY_SHIFT, KEY_CTRL:
				if lot.here:
					return
				if west.busy():
					if e.keycode == KEY_SPACE and not menu.visible:
						west.jump()
				elif flying and not menu.visible:
					calm.drifting = false
					if pilot.landing.state == pilot.landing.APPROACH:
						pilot.landing.cancel(pilot, grounds[place])
					elif pilot.landing.state == pilot.landing.REST and e.keycode in [KEY_W, KEY_SPACE, KEY_UP]:
						pilot.landing.launch(pilot, grounds[place])
			KEY_1, KEY_KP_1, KEY_2, KEY_KP_2, KEY_3, KEY_KP_3, KEY_4, KEY_KP_4 when moon.here:
				var one: bool = e.keycode in [KEY_1, KEY_KP_1]
				var two: bool = e.keycode in [KEY_2, KEY_KP_2]
				var three: bool = e.keycode in [KEY_3, KEY_KP_3]
				fly_by_moon(Pilot.BIRD if one else (Pilot.STAR if two else (Pilot.ICE_COMET if three else Pilot.SURPRISE)))
			KEY_1, KEY_KP_1: start_flying(Pilot.BIRD)
			KEY_2, KEY_KP_2: start_flying(Pilot.HAWK)
			KEY_3, KEY_KP_3: start_drift()
			KEY_0, KEY_KP_0:
				if west.busy():
					get_off()
				else:
					stop_flying()
	if e is InputEventMouseMotion:
		mouse = e.position
		mouse_idle = 0.0
		if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN and not west.law.on:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if rdrag and not flying:
			_walk(e.relative)
		elif rdrag:
			# look around the bird; this never changes where it flies
			look_yaw = clampf(look_yaw - e.relative.x * 0.006, -PI, PI)
			look_pitch = clampf(look_pitch + e.relative.y * 0.004, -0.5, 0.9)
		if lhold:
			drag_vel += e.relative
	if e is InputEventMouseButton:
		mouse = e.position
		if e.button_index == MOUSE_BUTTON_LEFT:
			# one click is one puff of wind, never full screen; F and the menu do that now
			lhold = e.pressed
			if e.pressed and west.law.on:
				west.law.point(mouse)
				west.law.shoot()
			if e.pressed and not flying and not menu.visible and not lot.here:
				puff = PUFF
				flock.gust = maxf(flock.gust, 30.0)
			if not e.pressed:
				_release_gust(mouse)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			rdrag = e.pressed
		elif e.button_index == MOUSE_BUTTON_MIDDLE and e.pressed and flying:
			recentre_camera()
		elif (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN) and e.pressed:
			var k := 0.92 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.08
			if lot.busy():
				lot.zoom = clampf(lot.zoom * k, 0.45, 2.4)
			elif west.law.on:
				west.law.dist = clampf(west.law.dist * k, 4.4, 11.0)
			elif west.driving:
				west.train_dist = clampf(west.train_dist * k, 20.0, 62.0)
			elif west.riding:
				west.ride_dist = clampf(west.ride_dist * k, 6.0, 20.0)
			elif flying and moon.here:
				moon.zoom(pilot.mode, k)
			elif moon.here:
				dist = clampf(dist * k, 55.0, 195.0)
				idle = 0.0
			elif flying:
				var near := 3.0 if pilot.mode == Pilot.BIRD else 6.0
				fly_dist[pilot.mode] = clampf(fly_dist[pilot.mode] * k, near, near * 13.0)
			else:
				dist = clampf(dist * k, 45.0, 220.0)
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
	full_toggles += 1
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


# If the menu is larger than the window it shrinks to fit. In a small window it grows a little.
func _fit_menu() -> void:
	var room := get_viewport().get_visible_rect().size.y - 12.0
	var wide := get_viewport().get_visible_rect().size.x - 12.0
	# rows come and go with the place: never keep the height of the tallest one
	if menu.size.y > menu.get_combined_minimum_size().y + 1.0:
		menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	menu.pivot_offset = menu.size * 0.5
	# in a small window the letters may take all the room there is
	var want := clampf(SMALL_WINDOW / maxf(get_window().size.y, 1.0), 1.0, 1.25)
	menu.scale = Vector2.ONE * minf(want, minf(room / maxf(menu.size.y, 1.0), wide / maxf(menu.size.x, 1.0)))


func toggle_menu() -> void:
	menu.visible = not menu.visible
	key_nav = false
	show_settings(false)
	if lot_keys:
		lot_keys.text = Lot.PAD_KEYS if pad_active else Lot.KEYS
	clips.paused = menu.visible
	_reset_pad()
	_set_menu_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mouse_idle = 0.0
	if menu.visible:
		_fit_menu.call_deferred()
		hint_tween.kill()
		hint.modulate.a = 0.0
	elif pad_active:
		_show_hint(0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset_pad()
		# a button let go outside the window never reaches us
		lhold = false
		rdrag = false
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
	if lot.busy():
		show_lot_keys()
		return
	hint_tween = create_tween()
	hint_tween.tween_interval(delay)
	hint_tween.tween_property(hint, "modulate:a", 0.95, 2.0 if delay else 0.3)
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
	panel.bg_color = Color(0.04, 0.045, 0.08, 0.86)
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
	# a switch you can read at a glance: the knob sits left and grey, or right and warm
	for st in ["checked", "unchecked", "checked_disabled", "unchecked_disabled"]:
		th.set_icon(st, "CheckButton", _switch_icon(st.begins_with("checked"), st.ends_with("disabled")))

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = th
	ui.add_child(root)
	fade_rect = TextureRect.new()
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade_rect.stretch_mode = TextureRect.STRETCH_SCALE
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.visible = false
	root.add_child(fade_rect)

	msg = Label.new()
	msg.add_theme_font_override("font", italic)
	msg.add_theme_font_size_override("font_size", 30)
	msg.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	msg.add_theme_color_override("font_outline_color", Color(0.07, 0.07, 0.13, 0.32))
	msg.add_theme_constant_override("outline_size", 6)
	msg.add_theme_constant_override("shadow_offset_y", 2)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	msg.offset_top = 46
	msg.modulate.a = 0.0
	msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(msg)

	wind_cue = WindCue.new()
	wind_cue.set_anchors_preset(Control.PRESET_FULL_RECT)
	wind_cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wind_cue.visible = false
	root.add_child(wind_cue)
	hint = Label.new()
	hint.add_theme_font_override("font", italic)
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	hint.add_theme_color_override("font_outline_color", Color(0.07, 0.07, 0.13, 0.62))
	hint.add_theme_constant_override("outline_size", 7)
	hint.add_theme_constant_override("shadow_offset_y", 2)
	hint.text = MOUSE_HINT
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -64
	hint.offset_bottom = -30
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.modulate.a = 0.0
	root.add_child(hint)
	var sight := DryFeather.Sight.new()
	sight.law = west.law
	sight.italic = italic
	root.add_child(sight)
	var board := preload("res://lot_hud.gd").new()
	board.lot = lot
	board.italic = italic
	lot.hud = board
	root.add_child(board)
	menu = PanelContainer.new()
	menu.set_anchors_preset(Control.PRESET_CENTER)
	menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	menu.custom_minimum_size = Vector2(1180, 0)
	menu.visible = false
	root.add_child(menu)
	menu.resized.connect(_fit_menu)  # the first time, its true height is only known a moment later
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	menu.add_child(vb)

	var title := Label.new()
	title.text = "Murmuration"
	title.add_theme_font_override("font", italic)
	title.add_theme_font_size_override("font_size", 42)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var line := Label.new()
	line.text = LINE
	if ProjectSettings.get_setting("application/config/name") != "Murmuration" and not test_mode:
		line.text = "Test version.   New in Backlot 9: the firehawk and the phoenix."
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_theme_font_override("font", italic)
	line.modulate.a = 0.8
	vb.add_child(line)
	# two pages: where you are and who you are, and behind one button the things you set once
	main_page = VBoxContainer.new()
	main_page.add_theme_constant_override("separation", 16)
	vb.add_child(main_page)
	settings_page = VBoxContainer.new()
	settings_page.add_theme_constant_override("separation", 22)
	settings_page.visible = false
	vb.add_child(settings_page)

	# every place has its own small picture; the quiet ones are the second row
	var where := _section(main_page, "place", italic)
	var choices := ButtonGroup.new()
	for row in [[MARSH, CITY, LAKE, WEST, LOT], Calm.PLACES + [MOON]]:
		var places := HBoxContainer.new()
		places.add_theme_constant_override("separation", 12)
		for key in row:
			if key in Calm.PLACES and not grounds.has(key):
				continue
			var choice := _button(places, key, set_place.bind(key))
			choice.toggle_mode = true
			choice.button_group = choices
			choice.button_pressed = key == place
			_make_card(choice, load("res://menu/%s.jpg" % CARDS[key]))
			place_buttons[key] = choice
		where.add_child(places)

	var air := _section(main_page, "sky", italic)
	var skyrow := HBoxContainer.new()
	skyrow.add_theme_constant_override("separation", 12)
	var grp := ButtonGroup.new()
	for name in ORDER:
		var b := Button.new()
		b.text = name
		b.toggle_mode = true
		b.button_group = grp
		b.button_pressed = name == preset
		b.pressed.connect(set_sky.bind(name))
		b.add_theme_constant_override("h_separation", 10)
		skyrow.add_child(b)
		sky_buttons[name] = b
	air.add_child(skyrow)

	# how much dust hangs over Dry Feather
	dust_row = HBoxContainer.new()
	dust_row.add_theme_constant_override("separation", 10)
	var dusty := Label.new()
	dusty.text = "dust"
	dusty.add_theme_font_override("font", italic)
	dust_row.add_child(dusty)
	var how_much := ButtonGroup.new()
	for i in 4:
		var b := _button(dust_row, DryFeather.DUST_WORDS[i], set_west_dust.bind(i))
		b.toggle_mode = true
		b.button_group = how_much
		dust_buttons.append(b)
	dust_row.visible = false
	air.add_child(dust_row)
	show_dust()

	# who you can be here: each place shows its own row
	var who := _section(main_page, "be", italic)
	var fly := HBoxContainer.new()
	fly.add_theme_constant_override("separation", 12)
	_button(fly, "fly as the brightest star", func(): start_flying(Pilot.BIRD))
	_button(fly, "fly as the hawk", func(): start_flying(Pilot.HAWK))
	drift_btn = _button(fly, "just drift", func(): start_drift())
	drift_btn.visible = false
	who.add_child(fly)
	sky_fly = fly
	moon_fly = HBoxContainer.new()
	moon_fly.add_theme_constant_override("separation", 12)
	_button(moon_fly, "fly as starlight", func(): fly_by_moon(Pilot.BIRD))
	_button(moon_fly, "fly as a star", func(): fly_by_moon(Pilot.STAR))
	_button(moon_fly, "fly as an ice comet", func(): fly_by_moon(Pilot.ICE_COMET))
	_button(moon_fly, "", func(): fly_by_moon(Pilot.SURPRISE))
	who.add_child(moon_fly)
	ride_btn = HBoxContainer.new()
	ride_btn.add_theme_constant_override("separation", 12)
	_button(ride_btn, "ride The Horse With No Name", func(): west.start_ride())
	_button(ride_btn, "be the sheriff", func(): west.start_law())
	_button(ride_btn, "drive the train", func(): west.start_train())
	ride_btn.visible = false
	who.add_child(ride_btn)
	lot_row = HBoxContainer.new()
	lot_row.add_theme_constant_override("separation", 12)
	for i in 3:
		_button(lot_row, Lot.NIGHTS[i + 1], func(): lot.play(i + 1))
	_button(lot_row, "just burn", func(): lot.play(0))
	_button(lot_row, "firehawk", func():
		toggle_menu()
		lot.turn_hawk())
	_button(lot_row, "phoenix", func(): lot.call_phoenix())
	lot_row.visible = false
	who.add_child(lot_row)
	lot_keys = Label.new()
	lot_keys.add_theme_font_override("font", italic)
	lot_keys.add_theme_font_size_override("font_size", 19)
	lot_keys.modulate.a = 0.8
	lot_keys.visible = false
	who.add_child(lot_keys)

	var birds := _section(main_page, "flock", italic)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 14)
	birds.add_child(grid)
	_knob(grid, "calm", "restless", restless, func(v): restless = v, 190)
	_knob(grid, "small flock", "huge flock", count_k, func(v):
		count_k = v
		flock.set_count(int(lerpf(1200.0, Flock.MAXN, v))), 190)
	flock.set_count(int(lerpf(1200.0, Flock.MAXN, count_k)))
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 12)
	_button(acts, "call the falcon", func():
		if not calm.is_calm(place) and not moon.here:
			falcon.call_now(flock))
	_button(acts, "scatter them", func(): flock.scatter())
	_button(acts, "send them to roost", func(): start_roost())
	_button(acts, "a new evening", func(): new_evening())
	birds.add_child(acts)
	bird_acts = acts
	if dance.possible():
		dance_btn = _check(birds, "dance to the music this PC plays", false, func(v): dance.set_on(v))

	# the second page
	var set_grid := GridContainer.new()
	set_grid.columns = 3
	set_grid.add_theme_constant_override("h_separation", 18)
	set_grid.add_theme_constant_override("v_separation", 16)
	var gc := CenterContainer.new()
	gc.add_child(set_grid)
	settings_page.add_child(gc)
	_knob(set_grid, "soft", "loud", 0.6, func(v): sound.volume = v)
	steer_slider = _knob(set_grid, "gentle steering", "quick steering", steer_sense, func(v):
		steer_sense = v
		pilot.sense = steer_factor()
		save_settings())
	var toggles := GridContainer.new()
	toggles.columns = 2
	toggles.add_theme_constant_override("h_separation", 60)
	toggles.add_theme_constant_override("v_separation", 12)
	var tc := CenterContainer.new()
	tc.add_child(toggles)
	settings_page.add_child(tc)
	sound_btn = _check(toggles, "sound", false, func(v): sound.set_on(v))
	_check(toggles, "music", true, func(v): music_on = v)
	falcon_btn = _check(toggles, "a falcon hunts on its own", true, func(v):
		falcon_wanted = v
		falcon.auto = v and not dance.on and not calm.is_calm(place) and not moon.here)
	cursor_btn = _check(toggles, "birds avoid the cursor", cursor_scares, func(v):
		cursor_scares = v
		save_settings())
	camera_btn = _check(toggles, "camera stays where I put it", camera_stays, set_camera_stays)
	_check(toggles, "evening falls by itself", true, func(v): auto_evening = v)
	less_btn = _check(toggles, "less motion", calm.less_motion, func(v):
		calm.less_motion = v
		save_settings())
	rumble_btn = _check(toggles, "soft controller rumble", calm.rumble, func(v):
		calm.rumble = v
		save_settings())
	clip_toggle = _check(toggles, "clip recording", clips.enabled, clips.set_recording)
	moon_toggles.append(_check(toggles, "less dust", moon_less_dust, func(v):
		moon_less_dust = v
		moon.settle()
		save_settings()))
	moon_toggles.append(_check(toggles, "less glow", moon_less_glow, func(v):
		moon_less_glow = v
		moon.settle()
		save_settings()))

	vb.add_child(_gap(2))
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 12)
	_button(bottom, "carry on", func(): toggle_menu())
	settings_btn = _button(bottom, "settings", func(): show_settings(not settings_page.visible))
	_button(bottom, "save a clip", func(): save_clip())
	full_btn = _button(bottom, "back to a window", func(): toggle_fullscreen())
	_button(bottom, "leave", func(): get_tree().quit())
	vb.add_child(bottom)
	menu_hint = Label.new()
	menu_hint.text = MENU_HINT
	menu_hint.add_theme_font_override("font", italic)
	menu_hint.add_theme_font_size_override("font_size", 19)
	menu_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_hint.modulate.a = 0.7
	vb.add_child(menu_hint)
	for node in menu.find_children("*", "Control", true, false):
		if node is BaseButton or node is HSlider:
			menu_controls.append(node)
	_update_sky_labels()
	_set_menu_focus()
	show_moon_menu()
	_show_hint(4.0)


# One line of the menu: a quiet word on the left, and on the right what belongs to it.
func _section(page: Control, word: String, italic: Font) -> VBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var caption := Label.new()
	caption.text = word
	caption.add_theme_font_override("font", italic)
	caption.custom_minimum_size = Vector2(62, 42)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	caption.modulate.a = 0.75
	row.add_child(caption)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	row.add_child(content)
	page.add_child(row)
	return content


func _make_card(b: Button, picture: Texture2D) -> void:
	b.icon = picture
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.custom_minimum_size = Vector2(198, 132)
	b.add_theme_font_size_override("font_size", 19)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var box: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
		box.set_corner_radius_all(14)
		box.content_margin_left = 6; box.content_margin_right = 6
		box.content_margin_top = 6; box.content_margin_bottom = 5
		if st in ["pressed", "hover_pressed"]:
			box.border_color = Color(1, 0.8, 0.55, 0.9)
			box.set_border_width_all(2)
		b.add_theme_stylebox_override(st, box)


func _switch_icon(on: bool, off_duty: bool) -> Texture2D:
	var img := Image.create(50, 26, false, Image.FORMAT_RGBA8)
	var track := Color(0.96, 0.76, 0.5, 0.75) if on else Color(1, 1, 1, 0.2)
	var knob := Color(1, 0.98, 0.94) if on else Color(0.78, 0.78, 0.82)
	var at := Vector2(36.5 if on else 12.5, 12.5)
	for y in 26:
		for x in 50:
			var p := Vector2(x, y)
			var body := clampf(12.5 - p.distance_to(Vector2(clampf(x, 12.5, 36.5), 12.5)), 0.0, 1.0)
			var c := Color(track, track.a * body)
			c = c.lerp(Color(knob, 1.0), clampf(9.0 - p.distance_to(at), 0.0, 1.0))
			if off_duty:
				c.a *= 0.4
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


# A small round piece of a sky, so its colours can be seen before it is chosen.
func _sky_dot(key: String) -> Texture2D:
	var p := _palette(key)
	var top: Color = p.get("zenith", Color(0.1, 0.1, 0.2))
	var low: Color = p.get("horizon", top)
	var mid: Color = p.get("mid", top.lerp(low, 0.5))
	if p.get("aurora", 0.0) > 0.0:
		mid = Color(0.2, 0.75, 0.48).lerp(Color(0.58, 0.36, 0.85), p.get("aurora_violet", 0.0))
	# a night sky is so dark that its dot would be a hole: keep its colours, lift its light
	var lift := maxf(1.0, 0.5 / maxf(maxf(top.v, mid.v), low.v))
	top *= lift
	mid *= lift
	low *= lift
	var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	for y in 28:
		var k := y / 27.0
		var c := top.lerp(mid, k * 2.0) if k < 0.5 else mid.lerp(low, k * 2.0 - 1.0)
		for x in 28:
			c.a = clampf(13.5 - Vector2(x - 13.5, y - 13.5).length(), 0.0, 1.0)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


# The second page, and back again. The menu always opens on the first one.
func show_settings(on: bool) -> void:
	settings_page.visible = on
	main_page.visible = not on
	settings_btn.text = "back" if on else "settings"
	_set_menu_focus()
	_fit_menu.call_deferred()


# By the moon you fly as other things, and there are two more switches.
func show_moon_menu() -> void:
	if moon_fly == null:
		return
	moon_fly.visible = moon.here
	sky_fly.visible = not moon.here and not lot.here
	(moon_fly.get_child(3) as Button).text = moon.fourth_name()
	for c in moon_toggles:
		c.visible = moon.here


func fly_by_moon(kind: int) -> void:
	if not moon.here:
		return
	var first: bool = kind == Pilot.SURPRISE and not moon_surprise_found
	if first:
		moon_surprise_found = true
		save_settings()
		show_moon_menu()
	start_flying(kind)
	if first:
		moon.first_time()


func _gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _knob(grid: GridContainer, l: String, r: String, v: float, cb: Callable, wide := 300) -> HSlider:
	var a := Label.new()
	a.text = l
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	a.custom_minimum_size = Vector2(150 if wide == 300 else 0, 0)
	a.modulate.a = 0.8
	grid.add_child(a)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = v
	s.custom_minimum_size = Vector2(wide, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(cb)
	grid.add_child(s)
	var b := Label.new()
	b.text = r
	b.custom_minimum_size = Vector2(150 if wide == 300 else 0, 0)
	b.modulate.a = 0.8
	grid.add_child(b)
	return s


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
