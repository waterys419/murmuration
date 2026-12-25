extends Node
## The three calm places, made purely for resting, and the quiet touches they share:
## light, glow and flock that slowly breathe; sound that follows your height; a bird that can
## drift by itself; a very soft rumble on wingbeats; and a "less motion" setting.
## Nothing hunts here and nothing flashes. The old places never call into this file.

const Meadow := preload("res://meadow.gd")
const Clouds := preload("res://clouds.gd")
const Forest := preload("res://forest.gd")
const Ground := preload("res://ground.gd")
const MEADOW := "firefly meadow"
const CLOUDS := "above the clouds"
const FOREST := "snowy forest"
const PLACES := [MEADOW, CLOUDS, FOREST]
const BREATH_PERIOD := 10.0  # six slow breaths a minute
const WAKE_N := 128
const WAKE_HALF := 256.0
const WAKE_INV := WAKE_N / (2.0 * WAKE_HALF)
# The pond notes: a major pentatonic scale over two octaves, so any of them sound well together.
const NOTES := [293.66, 329.63, 369.99, 440.0, 493.88, 587.33, 659.25, 739.99, 880.0, 987.77]
const GLOW_COL := Color(0.55, 0.85, 0.32)

# Each sky button shows a calm mood of its own here. The keys stay the old sky names.
const LABELS := {
	MEADOW: {"golden hour": "warm night", "blue dusk": "blue night", "storm coming": "misty night", "first snow": "starry night"},
	CLOUDS: {"golden hour": "sunrise", "blue dusk": "pink morning", "storm coming": "soft haze", "first snow": "pale gold"},
	FOREST: {"golden hour": "green lights", "blue dusk": "violet lights", "storm coming": "falling snow", "first snow": "clear and still"},
}
const BASE := {
	"cover": 0.2, "elev": 24.0, "az": 200.0, "glow": 0.6, "fog": 0.0018, "light": 0.35, "wind": 0.15,
	"snow": false, "storm": false, "moon": 0.0, "aurora": 0.0, "aurora_violet": 0.0, "stars": 0.0, "sun_size": 1.0,
}
const SKY_MOODS := {
	MEADOW: {
		"golden hour": {
			"zenith": Color(0.03, 0.045, 0.11), "mid": Color(0.08, 0.1, 0.2), "horizon": Color(0.24, 0.2, 0.26),
			"sun": Color(0.78, 0.8, 0.92), "light": 0.55, "cloud_lit": Color(0.32, 0.32, 0.4), "cloud_dark": Color(0.06, 0.065, 0.1),
			"deep": Color(0.01, 0.015, 0.03), "bird": Color(0.012, 0.012, 0.018), "moon": 1.0, "stars": 0.55,
		},
		"blue dusk": {
			"zenith": Color(0.02, 0.05, 0.14), "mid": Color(0.06, 0.12, 0.25), "horizon": Color(0.14, 0.2, 0.32),
			"sun": Color(0.7, 0.78, 0.95), "cloud_lit": Color(0.25, 0.3, 0.42), "cloud_dark": Color(0.04, 0.06, 0.11),
			"deep": Color(0.008, 0.016, 0.035), "bird": Color(0.01, 0.012, 0.02), "moon": 0.9, "stars": 0.7, "elev": 34.0, "az": 215.0,
		},
		"storm coming": {
			"zenith": Color(0.05, 0.06, 0.1), "mid": Color(0.11, 0.12, 0.17), "horizon": Color(0.22, 0.22, 0.25),
			"sun": Color(0.7, 0.72, 0.8), "cloud_lit": Color(0.28, 0.28, 0.33), "cloud_dark": Color(0.08, 0.085, 0.11),
			"deep": Color(0.015, 0.018, 0.025), "bird": Color(0.015, 0.015, 0.02), "moon": 0.65, "stars": 0.2,
			"cover": 0.5, "fog": 0.0042, "elev": 20.0,
		},
		"first snow": {
			"zenith": Color(0.012, 0.02, 0.06), "mid": Color(0.04, 0.06, 0.13), "horizon": Color(0.13, 0.12, 0.18),
			"sun": Color(0.75, 0.75, 0.88), "cloud_lit": Color(0.2, 0.2, 0.28), "cloud_dark": Color(0.03, 0.035, 0.06),
			"deep": Color(0.005, 0.008, 0.018), "bird": Color(0.01, 0.01, 0.015), "moon": 0.8, "stars": 1.0,
			"cover": 0.04, "elev": 14.0, "az": 185.0, "light": 0.28,
		},
	},
}
const CLOUD_MOODS := {
	"golden hour": {
		"zenith": Color(0.3, 0.43, 0.7), "mid": Color(0.82, 0.66, 0.74), "horizon": Color(1.0, 0.74, 0.52),
		"sun": Color(1.0, 0.78, 0.56), "cloud_lit": Color(1.0, 0.84, 0.74), "cloud_dark": Color(0.66, 0.55, 0.66),
		"deep": Color(0.2, 0.18, 0.25), "bird": Color(0.07, 0.05, 0.07), "cover": 0.16, "elev": 4.0, "az": 110.0,
		"glow": 1.0, "fog": 0.0011, "light": 1.25, "sun_size": 1.7,
	},
	"blue dusk": {
		"zenith": Color(0.24, 0.34, 0.62), "mid": Color(0.76, 0.6, 0.76), "horizon": Color(0.98, 0.66, 0.68),
		"sun": Color(1.0, 0.7, 0.64), "cloud_lit": Color(1.0, 0.76, 0.78), "cloud_dark": Color(0.58, 0.5, 0.66),
		"deep": Color(0.18, 0.16, 0.25), "bird": Color(0.06, 0.045, 0.07), "cover": 0.22, "elev": 1.5, "az": 100.0,
		"glow": 0.9, "fog": 0.0012, "light": 1.0, "sun_size": 1.9,
	},
	"storm coming": {
		"zenith": Color(0.42, 0.45, 0.6), "mid": Color(0.76, 0.68, 0.72), "horizon": Color(0.95, 0.8, 0.68),
		"sun": Color(1.0, 0.84, 0.66), "cloud_lit": Color(0.95, 0.86, 0.8), "cloud_dark": Color(0.68, 0.62, 0.68),
		"deep": Color(0.25, 0.23, 0.28), "bird": Color(0.08, 0.065, 0.08), "cover": 0.45, "elev": 6.0, "az": 115.0,
		"glow": 0.6, "fog": 0.0024, "light": 0.95, "sun_size": 2.2,
	},
	"first snow": {
		"zenith": Color(0.4, 0.56, 0.82), "mid": Color(0.86, 0.78, 0.7), "horizon": Color(1.0, 0.86, 0.6),
		"sun": Color(1.0, 0.88, 0.62), "cloud_lit": Color(1.0, 0.92, 0.78), "cloud_dark": Color(0.72, 0.66, 0.66),
		"deep": Color(0.25, 0.24, 0.27), "bird": Color(0.07, 0.06, 0.06), "cover": 0.12, "elev": 10.0, "az": 120.0,
		"glow": 1.0, "fog": 0.0009, "light": 1.4, "sun_size": 1.5,
	},
}
const FOREST_MOODS := {
	"golden hour": {
		"zenith": Color(0.01, 0.02, 0.05), "mid": Color(0.03, 0.06, 0.1), "horizon": Color(0.08, 0.13, 0.16),
		"sun": Color(0.62, 0.72, 0.88), "cloud_lit": Color(0.12, 0.16, 0.2), "cloud_dark": Color(0.02, 0.03, 0.05),
		"deep": Color(0.04, 0.05, 0.07), "bird": Color(0.01, 0.012, 0.016), "aurora": 1.0, "stars": 0.8,
		"snow": true, "cover": 0.05, "elev": 22.0, "az": 160.0, "light": 0.32, "glow": 0.3, "fog": 0.0017,
	},
	"blue dusk": {
		"zenith": Color(0.02, 0.015, 0.06), "mid": Color(0.06, 0.04, 0.12), "horizon": Color(0.13, 0.1, 0.2),
		"sun": Color(0.7, 0.68, 0.9), "cloud_lit": Color(0.15, 0.13, 0.22), "cloud_dark": Color(0.03, 0.02, 0.06),
		"deep": Color(0.05, 0.04, 0.08), "bird": Color(0.012, 0.01, 0.018), "aurora": 0.9, "aurora_violet": 0.6, "stars": 0.8,
		"snow": true, "cover": 0.05, "elev": 26.0, "az": 150.0, "light": 0.3, "glow": 0.3, "fog": 0.0017,
	},
	"storm coming": {
		"zenith": Color(0.03, 0.04, 0.07), "mid": Color(0.07, 0.09, 0.13), "horizon": Color(0.14, 0.17, 0.21),
		"sun": Color(0.6, 0.68, 0.8), "cloud_lit": Color(0.15, 0.18, 0.22), "cloud_dark": Color(0.04, 0.05, 0.07),
		"deep": Color(0.05, 0.06, 0.08), "bird": Color(0.012, 0.014, 0.018), "aurora": 0.45, "stars": 0.25,
		"snow": true, "cover": 0.4, "elev": 20.0, "az": 170.0, "light": 0.26, "glow": 0.2, "fog": 0.0034,
	},
	"first snow": {
		"zenith": Color(0.005, 0.012, 0.035), "mid": Color(0.02, 0.045, 0.085), "horizon": Color(0.06, 0.11, 0.14),
		"sun": Color(0.62, 0.72, 0.9), "cloud_lit": Color(0.1, 0.13, 0.18), "cloud_dark": Color(0.02, 0.025, 0.04),
		"deep": Color(0.04, 0.05, 0.07), "bird": Color(0.01, 0.012, 0.016), "aurora": 1.1, "stars": 1.0,
		"snow": false, "cover": 0.0, "elev": 18.0, "az": 165.0, "light": 0.3, "glow": 0.3, "fog": 0.0012,
	},
}
# Later in the night everything settles a little deeper, but never goes black.
const NIGHT := {
	MEADOW: {"zenith": Color(0.012, 0.02, 0.06), "mid": Color(0.04, 0.055, 0.12), "horizon": Color(0.12, 0.11, 0.16),
		"sun": Color(0.6, 0.62, 0.75), "cloud_lit": Color(0.18, 0.18, 0.24), "cloud_dark": Color(0.03, 0.035, 0.06),
		"deep": Color(0.005, 0.008, 0.016), "bird": Color(0.008, 0.008, 0.012)},
	FOREST: {"zenith": Color(0.005, 0.01, 0.03), "mid": Color(0.02, 0.04, 0.07), "horizon": Color(0.05, 0.08, 0.11),
		"sun": Color(0.5, 0.6, 0.75), "cloud_lit": Color(0.08, 0.1, 0.14), "cloud_dark": Color(0.015, 0.02, 0.035),
		"deep": Color(0.03, 0.035, 0.05), "bird": Color(0.008, 0.01, 0.013)},
	CLOUDS: {"zenith": Color(0.02, 0.035, 0.09), "mid": Color(0.07, 0.09, 0.18), "horizon": Color(0.2, 0.18, 0.28),
		"sun": Color(0.45, 0.5, 0.7), "cloud_lit": Color(0.2, 0.22, 0.32), "cloud_dark": Color(0.05, 0.06, 0.1),
		"deep": Color(0.02, 0.025, 0.05), "bird": Color(0.01, 0.01, 0.018)},
}
const ROOST_SAY := {MEADOW: "down they go, into the round bushes", CLOUDS: "down they go, onto the mountain's shoulder",
	FOREST: "down they go, into the snowy pines"}
const NIGHT_SAY := {MEADOW: "all settled. the fireflies keep watch", CLOUDS: "all settled. the stars come out over the clouds",
	FOREST: "all settled. the northern lights keep moving"}
# How high the flock roams and how low it dips in each place, over its roost ground.
const FLOCK := {MEADOW: Vector2(20.0, 5.0), CLOUDS: Vector2(15.0, 5.0), FOREST: Vector2(22.0, 9.0)}
# Birds lower than this light up the place below them.
const LOW := {MEADOW: 16.0, CLOUDS: 12.0, FOREST: 18.0}

var m: Node3D
var built_meadow: RefCounted
var meadow := Node3D.new()
var meadow_mirror := Node3D.new()
var sky_mat := ShaderMaterial.new()
var land_mat := ShaderMaterial.new()
var bush_mat := ShaderMaterial.new()
var far_mat: ShaderMaterial
var grass_mat := ShaderMaterial.new()
var firefly_mat := ShaderMaterial.new()
var fireflies: GPUParticles3D
var built_clouds: RefCounted
var clouds := Node3D.new()
var sea_mat := ShaderMaterial.new()
var far_sea_mat: ShaderMaterial
var tower_mat: ShaderMaterial
var peak_mat := ShaderMaterial.new()
var far_peak_mat: ShaderMaterial
var in_cloud := 0.0  # how far the camera is inside the cloud, 0 to 1
var built_forest: RefCounted
var forest := Node3D.new()
var forest_mirror := Node3D.new()
var snow_mat := ShaderMaterial.new()
var forest_pine_mat := ShaderMaterial.new()
var puff_pool: Array[GPUParticles3D] = []
var _puff_next := 0
var _puff_last := -10.0
var _tree_puffed := PackedFloat32Array()
var _roost_trees := PackedInt32Array()
var _landed_seen := 0
var _was_resting := false
var puffs := 0  # how many snow puffs fell, for the self test
var aurora_time := 0.0
var aurora_lean := 0.0
var aurora_bright := 1.0
var _flock_was := Vector3.ZERO
var _snow_defaults := {}
var veil: ColorRect  # the soft pale light inside a cloud, over the view but under the menu
var wake_mats: Array[ShaderMaterial] = []

var place := ""
var clock := 0.0
var breath := 0.0
var less_motion := false
var rumble := true
var rumbles := 0  # how many soft pulses were sent, for the self test
var _beat := 0.0

# the wake: one texel per 4 m, each r = last pass, g = first pass, b, a = heading
var wake_img: Image
var wake_tex: ImageTexture
var wake_data := PackedFloat32Array()
var _wake_odd := 0
var stamps := 0

# drifting: the bird flies itself on a slow path until you steer
var drifting := false
var drift_t := 0.0

# rings on the pond, and the note each one played
var ripples: Array[Vector4] = []
var notes_played: Array = []  # [time, frequency]
var _last_ring := -10.0
var _ring_at := Vector3.INF
var _note_i := 3


func is_calm(where: String) -> bool:
	return where in PLACES


func label(where: String, preset: String) -> String:
	if LABELS.has(where):
		return LABELS[where].get(preset, preset)
	return preset


func palette(where: String, preset: String) -> Dictionary:
	var p: Dictionary = BASE.duplicate()
	var moods: Dictionary = CLOUD_MOODS if where == CLOUDS else (FOREST_MOODS if where == FOREST else SKY_MOODS[where])
	p.merge(moods[preset], true)
	return p


func night_sky(where: String) -> Dictionary:
	return NIGHT[where]


# How dark the place is for the birds you fly: the night places keep them dark.
func darkness() -> float:
	return 0.85 if place == MEADOW or place == FOREST else 0.0


func breath_k() -> float:
	return 0.3 if less_motion else 1.0


# ---------------------------------------------------------------- building

func build(main: Node3D, mirror: Node3D) -> void:
	m = main
	sky_mat.shader = preload("res://shaders/calm_sky.gdshader")
	wake_data.resize(WAKE_N * WAKE_N * 4)
	for i in WAKE_N * WAKE_N:
		wake_data[i * 4] = -1000.0
		wake_data[i * 4 + 1] = -1000.0
	wake_img = Image.create_from_data(WAKE_N, WAKE_N, false, Image.FORMAT_RGBAF, wake_data.to_byte_array())
	wake_tex = ImageTexture.create_from_image(wake_img)
	_build_meadow(mirror)
	_build_clouds()
	_build_forest(mirror)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	veil = ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.color = Color(1, 1, 1, 0)
	veil.visible = false
	layer.add_child(veil)
	for mat in wake_mats:
		mat.set_shader_parameter("wake_tex", wake_tex)
		mat.set_shader_parameter("wake_half", WAKE_HALF)


func _build_meadow(mirror: Node3D) -> void:
	var b := Meadow.new()
	b.build()
	built_meadow = b
	m.add_child(meadow)
	mirror.add_child(meadow_mirror)
	land_mat.shader = preload("res://shaders/meadow_land.gdshader")
	bush_mat.shader = preload("res://shaders/bush.gdshader")
	grass_mat.shader = preload("res://shaders/grass.gdshader")
	far_mat = bush_mat.duplicate()
	far_mat.set_shader_parameter("far", 1.0)
	far_mat.set_shader_parameter("leaf_col", Color(0.012, 0.018, 0.016))
	far_mat.set_shader_parameter("lit_col", Color(0.02, 0.03, 0.03))
	wake_mats.append_array([land_mat, bush_mat, grass_mat, firefly_mat])
	for parent in [meadow, meadow_mirror]:
		parent.visible = false
		for pair in [[b.ground_mesh, land_mat], [b.hills_mesh, land_mat]]:
			var mi := MeshInstance3D.new()
			mi.mesh = pair[0]
			mi.material_override = pair[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)
		for mm: MultiMesh in b.bush_mm:
			var bi := MultiMeshInstance3D.new()
			bi.multimesh = mm
			bi.material_override = bush_mat
			bi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(bi)
	var fi := MultiMeshInstance3D.new()
	fi.multimesh = b.far_mm
	fi.material_override = far_mat
	fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	meadow.add_child(fi)
	for mm: MultiMesh in b.grass:
		var gi := MultiMeshInstance3D.new()
		gi.multimesh = mm
		gi.material_override = grass_mat
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		meadow.add_child(gi)
	# fireflies
	fireflies = GPUParticles3D.new()
	fireflies.amount = 720
	fireflies.lifetime = 86400.0
	fireflies.explosiveness = 1.0
	fireflies.fixed_fps = 30
	fireflies.visibility_aabb = AABB(Vector3(-260, -10, -260), Vector3(520, 40, 520))
	firefly_mat.shader = preload("res://shaders/fireflies.gdshader")
	firefly_mat.set_shader_parameter("center", Vector3(-10, 0, 10))
	firefly_mat.set_shader_parameter("radius", 150.0)
	fireflies.process_material = firefly_mat
	var dot := QuadMesh.new()
	dot.size = Vector2(0.22, 0.22)
	var dm := ShaderMaterial.new()
	dm.shader = preload("res://shaders/firefly_dot.gdshader")
	dm.render_priority = 3
	dot.material = dm
	fireflies.draw_pass_1 = dot
	fireflies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	meadow.add_child(fireflies)
	# where you can fly, bump and land
	var g := Ground.new(640.0, Meadow.LIMIT, 170.0)
	g.add_surface(b.surface_grid)
	for s_ in b.solids:
		g.add_round(s_[0], s_[1], s_[2], s_[3], s_[4] if s_.size() > 4 else 0.0)
	for t in b.far_trees:
		var foot: Vector3 = t[0]
		g.add_round(foot.x, foot.z, t[1], t[2], t[2] * 0.5)
	g.set_landing_mesh(b.landing_mesh)
	b.landing_mesh = null
	b.surface_grid = []
	m.grounds[MEADOW] = g


func _build_clouds() -> void:
	var b := Clouds.new()
	b.build()
	built_clouds = b
	m.add_child(clouds)
	clouds.visible = false
	sea_mat.shader = preload("res://shaders/cloud_sea.gdshader")
	sea_mat.set_shader_parameter("peaks", PackedVector4Array([
		Vector4(Clouds.PEAK.x, Clouds.PEAK.z, Clouds.PEAK_R * 0.75, 0), Vector4(Clouds.FAR_PEAK.x, Clouds.FAR_PEAK.z, Clouds.FAR_PEAK_R * 0.75, 0)]))
	far_sea_mat = sea_mat.duplicate()
	far_sea_mat.set_shader_parameter("kind", 1)
	tower_mat = sea_mat.duplicate()
	tower_mat.set_shader_parameter("kind", 2)
	peak_mat.shader = preload("res://shaders/peak.gdshader")
	far_peak_mat = peak_mat.duplicate()
	far_peak_mat.set_shader_parameter("far", 1.0)
	wake_mats.append(sea_mat)
	for pair in [[b.sea_mesh, sea_mat], [b.far_sea_mesh, far_sea_mat], [b.tower_mesh, tower_mat], [b.peaks_mesh, peak_mat], [b.far_peaks_mesh, far_peak_mat]]:
		var mi := MeshInstance3D.new()
		mi.mesh = pair[0]
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		clouds.add_child(mi)
	var g := Ground.new(600.0, Clouds.LIMIT, 230.0)
	g.water = Clouds.FLOOR
	g.perch_floor = Clouds.TOP + 1.5
	for pg in b.peak_grids:
		g.add_surface(pg[0], pg[1])
	g.set_landing_mesh(b.peaks_mesh)
	b.peak_grids = []
	m.grounds[CLOUDS] = g


func _build_forest(mirror: Node3D) -> void:
	var b := Forest.new()
	b.build()
	built_forest = b
	m.add_child(forest)
	mirror.add_child(forest_mirror)
	snow_mat.shader = preload("res://shaders/snow_land.gdshader")
	forest_pine_mat.shader = preload("res://shaders/pine.gdshader")
	forest_pine_mat.set_shader_parameter("snow", 1.0)
	for parent in [forest, forest_mirror]:
		parent.visible = false
		var gi := MeshInstance3D.new()
		gi.mesh = b.ground_mesh
		gi.material_override = snow_mat
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(gi)
	for mm: MultiMesh in b.pine_near + [b.pine_far]:
		var pi := MultiMeshInstance3D.new()
		pi.multimesh = mm
		pi.material_override = forest_pine_mat
		pi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		forest.add_child(pi)
	_tree_puffed.resize(b.trees.size())
	_tree_puffed.fill(-100.0)
	for i in b.trees.size():
		var foot: Vector3 = b.trees[i][0]
		if Vector2(foot.x - Forest.ROOST.x, foot.z - Forest.ROOST.z).length() < Forest.ROOST_R:
			_roost_trees.append(i)
	# snow puffs: a few small one-shot falls of snow, used in turn
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 1.4
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0.1, -0.7, 0.05)
	pm.damping_min = 0.6
	pm.damping_max = 1.2
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	var flake := QuadMesh.new()
	flake.size = Vector2(0.35, 0.35)
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://shaders/snow_puff.gdshader")
	fm.render_priority = 3
	flake.material = fm
	for k in 8:
		var e := GPUParticles3D.new()
		e.one_shot = true
		e.emitting = false
		e.amount = 36
		e.lifetime = 3.5
		e.explosiveness = 0.85
		e.process_material = pm
		e.draw_pass_1 = flake
		e.visibility_aabb = AABB(Vector3(-8, -12, -8), Vector3(16, 16, 16))
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		forest.add_child(e)
		puff_pool.append(e)
	var g := Ground.new(620.0, Forest.LIMIT, 220.0)
	g.add_surface(b.surface_grid)
	for t in b.trees:
		var foot: Vector3 = t[0]
		var h: float = t[1]
		g.add_round(foot.x, foot.z, h * 0.46, foot.y + h * 1.02, h * 0.8)
	g.set_landing_mesh(b.landing_mesh)
	b.landing_mesh = null
	b.surface_grid = []
	m.grounds[FOREST] = g


# A soft fall of snow from a pine's crown, or wherever a bird lands.
func puff(at: Vector3) -> void:
	if m.clock - _puff_last < 0.25:
		return
	_puff_last = m.clock
	var e := puff_pool[_puff_next]
	_puff_next = (_puff_next + 1) % puff_pool.size()
	e.global_position = at
	e.restart()
	puffs += 1


func _puff_tree(i: int) -> void:
	if m.clock - _tree_puffed[i] < 8.0:
		return
	_tree_puffed[i] = m.clock
	var foot: Vector3 = built_forest.trees[i][0]
	var h: float = built_forest.trees[i][1]
	puff(foot + Vector3(0, h * 0.82, 0))


func _snow_for(here: bool) -> void:
	var sn: GPUParticles3D = m.snow
	var pm: ParticleProcessMaterial = sn.process_material
	if _snow_defaults.is_empty():
		_snow_defaults = {"lifetime": sn.lifetime, "pre": sn.preprocess, "box": pm.emission_box_extents,
			"vmin": pm.initial_velocity_min, "vmax": pm.initial_velocity_max, "grav": pm.gravity, "turb": pm.turbulence_noise_strength, "aabb": sn.visibility_aabb, "size": (sn.draw_pass_1 as QuadMesh).size}
	if here:
		# slow, quiet snowfall
		sn.lifetime = 30.0
		sn.preprocess = 30.0
		pm.emission_box_extents = Vector3(70, 20, 70)
		pm.initial_velocity_min = 0.2
		pm.initial_velocity_max = 0.5
		pm.gravity = Vector3(0.05, -0.35, 0.03)
		pm.turbulence_noise_strength = 0.25
		sn.visibility_aabb = AABB(Vector3(-80, -60, -80), Vector3(160, 110, 160))
		(sn.draw_pass_1 as QuadMesh).size = Vector2(0.14, 0.14)
	elif sn.lifetime != _snow_defaults.lifetime:
		sn.lifetime = _snow_defaults.lifetime
		sn.preprocess = _snow_defaults.pre
		pm.emission_box_extents = _snow_defaults.box
		pm.initial_velocity_min = _snow_defaults.vmin
		pm.initial_velocity_max = _snow_defaults.vmax
		pm.gravity = _snow_defaults.grav
		pm.turbulence_noise_strength = _snow_defaults.turb
		sn.visibility_aabb = _snow_defaults.aabb
		(sn.draw_pass_1 as QuadMesh).size = _snow_defaults.size


# ---------------------------------------------------------------- entering a place

func enter(where: String) -> void:
	place = where if is_calm(where) else ""
	var here := place == MEADOW
	meadow.visible = here
	meadow_mirror.visible = here
	fireflies.emitting = here
	clouds.visible = place == CLOUDS
	forest.visible = place == FOREST
	forest_mirror.visible = place == FOREST
	m.water_mat.set_shader_parameter("ice", 1.0 if place == FOREST else 0.0)
	_snow_for(place == FOREST)
	_landed_seen = m.flock.landed_count
	in_cloud = 0.0
	m.env.fog_sky_affect = 0.0
	if veil:
		veil.visible = false
	if place == "":
		drifting = false
		ripples.clear()
		m.water_mat.set_shader_parameter("ripple_count", 0)
		m.flock.breath = 0.0
		return
	var f: Vector2 = FLOCK[place]
	m.flock.lift = f.x
	m.flock.floor_h = f.y


func water_visible() -> bool:
	return place != CLOUDS


# The flock's reflection is only drawn where there is water to show it.
func mirror_visible() -> bool:
	return place == "" or place == MEADOW


func roost_site() -> Vector3:
	match place:
		MEADOW: return Meadow.ROOST
		CLOUDS: return Clouds.ROOST
		FOREST: return Forest.ROOST
	return Vector3.ZERO


# ---------------------------------------------------------------- every frame

func step(dt: float) -> void:
	clock += dt
	if place == "":
		return
	if place == CLOUDS:
		var cp: Vector3 = m.cam.global_position
		var depth := maxf(smoothstep(Clouds.TOP + 4.0, Clouds.TOP - 7.0, cp.y), Clouds.in_tower(cp))
		var was := in_cloud
		in_cloud = move_toward(in_cloud, depth, dt * 0.9)
		m.sound.hush = in_cloud
		# coming back out is like taking a breath: the air opens up for a moment
		if was > 0.4 and in_cloud <= 0.4:
			m.sound.emerge = 1.0
	var k := breath_k()
	breath = sin(clock * TAU / BREATH_PERIOD) * k
	m.flock.breath = breath
	for mat in wake_mats:
		mat.set_shader_parameter("wake_now", m.clock)
	if m.pilot.mode != m.Pilot.NONE:
		_stamp_pilot()
		_rumble()
	if place == MEADOW:
		_pond(dt)
	if place == FOREST:
		_forest_step(dt)
	_listen()


# After each flock step: everyone flying low leaves a mark where they pass.
func after_flock() -> void:
	if place == "":
		return
	var f: Flock = m.flock
	var top: float = f.roost_c.y + LOW[place]
	var band: float = LOW[place]
	var px := f.px
	var py := f.py
	var pz := f.pz
	var vx := f.vx
	var vz := f.vz
	var landed := f.landed
	var data := wake_data
	var now: float = m.clock
	var nn := f.n
	var i := _wake_odd
	_wake_odd = 1 - _wake_odd
	var near_pond := Vector2.INF
	var checks := 14 if place == FOREST else 0
	var forest_b: RefCounted = built_forest
	while i < nn:
		var y := py[i]
		if y < top and landed[i] == 0:
			var tx := int((px[i] + WAKE_HALF) * WAKE_INV)
			var tz := int((pz[i] + WAKE_HALF) * WAKE_INV)
			if tx >= 0 and tz >= 0 and tx < WAKE_N and tz < WAKE_N:
				var c := (tz * WAKE_N + tx) * 4
				if now - data[c] > 1.5:
					data[c + 1] = now
				data[c] = now
				var close := (top - y) / band
				data[c + 2] = vx[i] * close
				data[c + 3] = vz[i] * close
				stamps += 1
				if y < 9.0 and place == MEADOW:
					near_pond = Vector2(px[i], pz[i])
				elif checks > 0:
					checks -= 1
					var ti: int = forest_b.tree_near(Vector3(px[i], y, pz[i]))
					if ti >= 0:
						_puff_tree(ti)
		i += 2
	wake_data = data
	if place == MEADOW and near_pond.is_finite() and Meadow.pond_edge(near_pond.x, near_pond.y) < -2.0:
		_ring(Vector3(near_pond.x, 0, near_pond.y), 0.55)
	wake_img.set_data(WAKE_N, WAKE_N, false, Image.FORMAT_RGBAF, wake_data.to_byte_array())
	wake_tex.update(wake_img)


func stamp(at: Vector3, vel: Vector3, close: float) -> void:
	var tx := int((at.x + WAKE_HALF) * WAKE_INV)
	var tz := int((at.z + WAKE_HALF) * WAKE_INV)
	if tx < 0 or tz < 0 or tx >= WAKE_N or tz >= WAKE_N:
		return
	var c := (tz * WAKE_N + tx) * 4
	var now: float = m.clock
	if now - wake_data[c] > 1.5:
		wake_data[c + 1] = now
	wake_data[c] = now
	wake_data[c + 2] = vel.x * close
	wake_data[c + 3] = vel.z * close


func _stamp_pilot() -> void:
	var p: RefCounted = m.pilot
	var g: RefCounted = m.grounds[place]
	var above: float = p.pos.y - g.height(p.pos.x, p.pos.z)
	var band: float = LOW[place]
	if above < band:
		stamp(p.pos, p.vel, clampf(1.2 - above / band, 0.3, 1.0))


# A very soft pulse on each downstroke, only with a controller and only if wanted.
func _rumble() -> void:
	var hero: Node3D = m.pilot_hawk if m.pilot.mode == m.Pilot.HAWK else m.pilot_inst
	var ph: float = hero._phase
	var wrapped := ph < _beat
	_beat = ph
	if not wrapped or not rumble or not m.pad_active or m.pilot.flap < 0.2 or m.pilot.landing.state != m.pilot.landing.AIR:
		return
	rumbles += 1
	if m.pad_id >= 0:
		Input.start_joy_vibration(m.pad_id, 0.05, 0.0, 0.06)


# ---------------------------------------------------------------- the snowy forest

func _forest_step(dt: float) -> void:
	var f: Flock = m.flock
	# the northern lights drift slowly, lean a little the way the flock goes, and brighten with it
	var calm_k := 0.3 if less_motion else 1.0
	aurora_time += dt * calm_k
	var vel := (f.center - _flock_was) / maxf(dt, 0.001)
	_flock_was = f.center
	var lean_goal := clampf(vel.x * 0.08, -1.0, 1.0) * calm_k
	aurora_lean = move_toward(aurora_lean, lean_goal, dt * 0.15)
	aurora_bright = move_toward(aurora_bright, (1.0 + clampf(f.activity, 0.0, 1.0) * 0.3) * (0.75 if less_motion else 1.0), dt * 0.1)
	var p: RefCounted = m.pilot
	if p.mode != m.Pilot.NONE:
		var ti: int = built_forest.tree_near(p.pos)
		if ti >= 0:
			_puff_tree(ti)
		var resting: bool = p.landing.state == p.landing.REST
		if resting and not _was_resting:
			puff(p.pos)
		_was_resting = resting
	# as they settle into the roost pines, a little snow falls here and there
	if f.landed_count > _landed_seen + 40 and not _roost_trees.is_empty():
		_landed_seen = f.landed_count
		_puff_tree(_roost_trees[randi() % _roost_trees.size()])
	elif f.landed_count < _landed_seen:
		_landed_seen = f.landed_count


# ---------------------------------------------------------------- the pond

func _pond(_dt: float) -> void:
	var p: RefCounted = m.pilot
	if p.mode != m.Pilot.NONE and p.pos.y < 3.4 and Meadow.pond_edge(p.pos.x, p.pos.z) < -1.0:
		if not _ring_at.is_finite() or _ring_at.distance_to(p.pos) > 3.5:
			_ring(p.pos, 1.0)
	var arr := PackedVector4Array()
	var now: float = m.clock
	var keep: Array[Vector4] = []
	for r in ripples:
		if now - r.z < 7.0:
			keep.append(r)
			arr.append(r)
	ripples = keep
	m.water_mat.set_shader_parameter("ripples", arr)
	m.water_mat.set_shader_parameter("ripple_count", arr.size())


# One widening ring, and one quiet note. Never more than one note at a time, and never a crowd.
func _ring(at: Vector3, strength: float) -> void:
	var now: float = m.clock
	if now - _last_ring < 0.45 or ripples.size() >= 8:
		return
	_last_ring = now
	_ring_at = at
	ripples.append(Vector4(at.x, at.z, now, strength))
	# step gently up or down the scale, so a skim across the pond plays a small tune
	_note_i = clampi(_note_i + [-2, -1, 1, 1, 2][randi() % 5], 0, NOTES.size() - 1)
	var freq: float = NOTES[_note_i]
	notes_played.append([now, freq])
	while notes_played.size() > 16:
		notes_played.pop_front()
	m.sound.note(freq, 0.6 + 0.4 * strength)


# ---------------------------------------------------------------- sound follows height

func _listen() -> void:
	var g: RefCounted = m.grounds[place]
	var cp: Vector3 = m.cam.global_position
	var above: float = cp.y - g.height(cp.x, cp.z)
	m.sound.height = smoothstep(4.0, 70.0, above)


# ---------------------------------------------------------------- drifting

func start_drift() -> void:
	drifting = true
	drift_t = randf() * 100.0


# Steering for a slow, wide wander about the place: x turns, y climbs, z slows down.
func drift_steer(p: RefCounted, g: RefCounted, dt: float) -> Vector3:
	drift_t += dt
	var t := drift_t * 0.035
	var goal := Vector2(sin(t) * 150.0 + sin(t * 2.3 + 1.0) * 45.0, sin(t * 0.8 + 0.6) * 120.0 + cos(t * 1.7) * 40.0)
	if place == MEADOW:
		# now and then the path leads over the pond, low enough to touch it
		var k := smoothstep(0.55, 0.9, sin(t * 0.9))
		goal = goal.lerp(Vector2(Meadow.POND.x, Meadow.POND.z) + Vector2(cos(t * 3.0), sin(t * 3.0)) * 12.0, k)
	var to := goal - Vector2(p.pos.x, p.pos.z)
	var want_yaw := atan2(-to.x, -to.y)
	var turn := clampf(-angle_difference(p.yaw, want_yaw) * 0.7, -0.4, 0.4)
	var ahead: Vector3 = p.pos + p.forward() * 12.0
	var floor_y: float = maxf(g.height(p.pos.x, p.pos.z), g.height(ahead.x, ahead.z))
	var climb := clampf((drift_target(t, p.pos, floor_y) - p.pos.y) * 0.05, -0.45, 0.45)
	return Vector3(turn, climb, 0.55)


# How high the drifting bird wants to be, over the floor below it.
func drift_target(t: float, at: Vector3, floor_y: float) -> float:
	match place:
		MEADOW:
			if Meadow.pond_edge(at.x, at.z) < -3.0:
				return floor_y + 1.6
			return floor_y + 9.0 + 5.5 * sin(t * 1.9)
		CLOUDS:
			# skimming the cloud tops, and now and then a slow dip into the cloud and out again
			var dip := smoothstep(0.9, 0.99, sin(t * 0.8))
			var y := Clouds.TOP + 9.0 + 4.0 * sin(t * 1.9) - dip * 16.0
			if floor_y > Clouds.TOP - 5.0:
				y = maxf(y, floor_y + 10.0)
			return y
		FOREST:
			# over the clearing it glides low; over the pines it stays above the snowy crowns
			if Vector2(at.x, at.z).length() < Forest.CLEAR_R - 20.0:
				return floor_y + 7.0 + 3.0 * sin(t * 1.9)
			return floor_y + 26.0 + 5.0 * sin(t * 1.9)
	return floor_y + 12.0


func nowhere_to_land() -> String:
	match place:
		CLOUDS: return "only the mountain tops are firm enough to land on"
	return "no quiet spot to land just here"


# ---------------------------------------------------------------- the watching camera

func keep_camera(flat: Vector3) -> Vector3:
	if place == FOREST:
		# stay in the clearing, so the pines never stand in the way
		if flat.length() > Forest.CLEAR_R - 26.0:
			flat = flat.normalized() * (Forest.CLEAR_R - 26.0)
	if place == CLOUDS:
		# keep the camera out of the near mountain tip
		var c := Vector3(Clouds.PEAK.x, 0, Clouds.PEAK.z)
		var off := flat - c
		if off.length() < 82.0:
			flat = c + off.normalized() * 82.0
	return flat


func camera_lift() -> float:
	return 16.0 if place == CLOUDS else 0.0


# ---------------------------------------------------------------- light and colour

func apply_sky(p: Dictionary, sd: Vector3, night: float, wind: float, haze_col: Color, fog: float) -> void:
	var glow_k := 0.45 if less_motion else 1.0
	var swell := 1.0 + breath * 0.18
	sky_mat.set_shader_parameter("stars", maxf(float(p.stars) * lerpf(1.0, 1.15, night), smoothstep(0.55, 1.0, m.ev)))
	sky_mat.set_shader_parameter("sun_size", p.sun_size)
	if place == MEADOW:
		sky_mat.set_shader_parameter("moon", float(p.moon) * (1.0 + breath * 0.03))
		sky_mat.set_shader_parameter("moon_dir", sd)
		sky_mat.set_shader_parameter("sun_glow", 0.0)
		sky_mat.set_shader_parameter("aurora", 0.0)
		for mat in [land_mat, bush_mat, grass_mat, far_mat]:
			mat.set_shader_parameter("haze_col", haze_col)
			mat.set_shader_parameter("haze", fog)
			mat.set_shader_parameter("glow", glow_k * swell)
			mat.set_shader_parameter("glow_col", GLOW_COL)
		for mat in [bush_mat, grass_mat, far_mat]:
			mat.set_shader_parameter("clock", m.clock)
			mat.set_shader_parameter("wind", wind)
		firefly_mat.set_shader_parameter("clock", m.clock)
		firefly_mat.set_shader_parameter("calm", glow_k)
	elif place == CLOUDS:
		sky_mat.set_shader_parameter("moon", 0.0)
		sky_mat.set_shader_parameter("aurora", 0.0)
		var lit := (p.sun as Color).lerp(p.horizon, 0.35) * lerpf(1.05, 0.5, night)
		var shade := (p.mid as Color).lerp(p.zenith, 0.45) * 0.74
		var top := (p.mid as Color).lerp(p.horizon, 0.4)
		# inside the cloud: soft, pale and close
		var inside_col := top.lerp(lit, 0.4).lerp(Color(0.92, 0.9, 0.92) * (1.0 - night * 0.8), 0.3)
		m.env.fog_density = lerpf(m.env.fog_density, 0.04, in_cloud)
		m.env.fog_light_color = m.env.fog_light_color.lerp(inside_col, in_cloud)
		m.env.fog_sky_affect = in_cloud
		veil.visible = in_cloud > 0.001
		veil.color = Color(inside_col, in_cloud * 0.6)
		for mat in [sea_mat, far_sea_mat, tower_mat]:
			mat.set_shader_parameter("sun_dir", sd)
			mat.set_shader_parameter("lit_col", lit)
			mat.set_shader_parameter("shade_col", shade)
			mat.set_shader_parameter("top_col", top)
			mat.set_shader_parameter("sun_col", (p.sun as Color) * float(p.glow) * (1.0 - night))
			mat.set_shader_parameter("haze_col", m.env.fog_light_color)
			mat.set_shader_parameter("haze", m.env.fog_density * 0.8)
			mat.set_shader_parameter("clock", m.clock)
			mat.set_shader_parameter("breath", breath)
		for mat in [peak_mat, far_peak_mat]:
			mat.set_shader_parameter("haze_col", m.env.fog_light_color)
			mat.set_shader_parameter("haze", m.env.fog_density)
			mat.set_shader_parameter("glow_col", p.sun)
			mat.set_shader_parameter("glow", (1.0 - smoothstep(2.0, 14.0, rad_to_deg(asin(clampf(sd.y, -1.0, 1.0))))) * (1.0 - night) * (1.0 + breath * 0.1))
	elif place == FOREST:
		var aur := float(p.aurora) * aurora_bright * (1.0 + breath * 0.06)
		sky_mat.set_shader_parameter("moon", 0.0)
		sky_mat.set_shader_parameter("sun_glow", 0.0)
		sky_mat.set_shader_parameter("aurora", aur)
		sky_mat.set_shader_parameter("aurora_time", aurora_time)
		sky_mat.set_shader_parameter("aurora_lean", aurora_lean)
		sky_mat.set_shader_parameter("aurora_violet", p.aurora_violet)
		# the lights tint the snow and the air a little
		var tint := Color(0.1, 0.5, 0.3).lerp(Color(0.35, 0.2, 0.5), float(p.aurora_violet))
		m.env.fog_light_color = m.env.fog_light_color.lerp(tint * 0.5, clampf(aur * 0.25, 0.0, 0.4))
		m.env.ambient_light_energy *= 1.0 + aur * 0.15
		var haze: Color = m.env.fog_light_color
		snow_mat.set_shader_parameter("haze_col", haze)
		snow_mat.set_shader_parameter("haze", fog)
		snow_mat.set_shader_parameter("snow_col", Color(0.78, 0.82, 0.92).lerp(Color(0.6, 0.95, 0.8), aur * 0.06))
		forest_pine_mat.set_shader_parameter("clock", m.clock)
		forest_pine_mat.set_shader_parameter("wind", wind)
		forest_pine_mat.set_shader_parameter("night", 0.55 + night * 0.3)
		forest_pine_mat.set_shader_parameter("haze_col", haze)
		forest_pine_mat.set_shader_parameter("haze", fog)
