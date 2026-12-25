extends Node
## The three calm places, made purely for resting, and the quiet touches they share:
## light, glow and flock that slowly breathe; sound that follows your height; a bird that can
## drift by itself; a very soft rumble on wingbeats; and a "less motion" setting.
## Nothing hunts here and nothing flashes. The old places never call into this file.

const Meadow := preload("res://meadow.gd")
const Wonder := preload("res://wonder.gd")
const Forest := preload("res://forest.gd")
const Folk := preload("res://wonder_folk.gd")
const Ground := preload("res://ground.gd")
const MEADOW := "firefly meadow"
const WONDER := "winter wonderland"
const FOREST := "snowy forest"
const PLACES := [MEADOW, WONDER, FOREST]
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
	WONDER: {"golden hour": "pink evening", "blue dusk": "blue hour", "storm coming": "falling snow", "first snow": "starry Christmas night"},
	FOREST: {"golden hour": "green lights", "blue dusk": "violet lights", "storm coming": "falling snow", "first snow": "clear and still"},
}
const BASE := {
	"cover": 0.2, "elev": 24.0, "az": 200.0, "glow": 0.6, "fog": 0.0018, "light": 0.35, "wind": 0.15,
	"snow": false, "storm": false, "moon": 0.0, "aurora": 0.0, "aurora_violet": 0.0, "stars": 0.0, "sun_size": 1.0,
	"lamps": 1.0,  # how brightly the village lights burn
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
const WONDER_MOODS := {
	"golden hour": {
		"zenith": Color(0.36, 0.42, 0.7), "mid": Color(0.86, 0.62, 0.74), "horizon": Color(1.0, 0.74, 0.55),
		"sun": Color(1.0, 0.76, 0.52), "cloud_lit": Color(1.0, 0.78, 0.74), "cloud_dark": Color(0.66, 0.5, 0.68),
		"deep": Color(0.2, 0.3, 0.44), "bird": Color(0.09, 0.055, 0.08), "cover": 0.3, "elev": 15.0, "az": 118.0,
		"glow": 0.9, "fog": 0.0009, "light": 1.35, "sun_size": 1.5, "lamps": 0.7,
	},
	"blue dusk": {
		"zenith": Color(0.13, 0.2, 0.44), "mid": Color(0.32, 0.4, 0.68), "horizon": Color(0.66, 0.56, 0.74),
		"sun": Color(0.62, 0.68, 0.95), "cloud_lit": Color(0.55, 0.52, 0.74), "cloud_dark": Color(0.24, 0.28, 0.5),
		"deep": Color(0.1, 0.17, 0.32), "bird": Color(0.03, 0.035, 0.065), "cover": 0.24, "elev": 32.0, "az": 140.0,
		"glow": 0.0, "fog": 0.001, "light": 0.42, "stars": 0.35, "lamps": 1.0,
	},
	"storm coming": {
		"zenith": Color(0.42, 0.46, 0.62), "mid": Color(0.66, 0.62, 0.74), "horizon": Color(0.88, 0.76, 0.78),
		"sun": Color(1.0, 0.86, 0.78), "cloud_lit": Color(0.84, 0.76, 0.82), "cloud_dark": Color(0.56, 0.56, 0.68),
		"deep": Color(0.22, 0.3, 0.42), "bird": Color(0.08, 0.07, 0.09), "cover": 0.62, "elev": 26.0, "az": 130.0,
		"glow": 0.12, "fog": 0.0026, "light": 0.6, "sun_size": 2.0, "snow": true, "lamps": 0.9,
	},
	"first snow": {
		"zenith": Color(0.03, 0.055, 0.17), "mid": Color(0.08, 0.13, 0.31), "horizon": Color(0.2, 0.23, 0.42),
		"sun": Color(0.66, 0.76, 1.0), "cloud_lit": Color(0.3, 0.34, 0.5), "cloud_dark": Color(0.06, 0.08, 0.17),
		"deep": Color(0.05, 0.09, 0.2), "bird": Color(0.012, 0.015, 0.03), "cover": 0.08, "elev": 38.0, "az": 150.0,
		"glow": 0.0, "fog": 0.0009, "light": 0.5, "stars": 1.0, "moon": 1.0, "lamps": 1.0,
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
	WONDER: {"zenith": Color(0.03, 0.05, 0.15), "mid": Color(0.08, 0.12, 0.28), "horizon": Color(0.2, 0.2, 0.36),
		"sun": Color(0.5, 0.58, 0.85), "cloud_lit": Color(0.24, 0.26, 0.4), "cloud_dark": Color(0.06, 0.08, 0.16),
		"deep": Color(0.05, 0.08, 0.17), "bird": Color(0.012, 0.014, 0.026)},
}
const ROOST_SAY := {MEADOW: "down they go, into the round bushes", WONDER: "down they go, into the big Christmas tree",
	FOREST: "down they go, into the snowy pines"}
const NIGHT_SAY := {MEADOW: "all settled. the fireflies keep watch", WONDER: "all settled. the village lights stay on",
	FOREST: "all settled. the northern lights keep moving"}
# How high the flock roams and how low it dips in each place, over its roost ground.
const FLOCK := {MEADOW: Vector2(20.0, 5.0), WONDER: Vector2(36.0, 14.0), FOREST: Vector2(22.0, 9.0)}
# Birds lower than this light up the place below them.
const LOW := {MEADOW: 16.0, WONDER: 14.0, FOREST: 18.0}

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
var built_wonder: RefCounted
var wonder := Node3D.new()
var land_snow_mat := ShaderMaterial.new()
var ice_mat := ShaderMaterial.new()
var fir_mat := ShaderMaterial.new()
var story_mat := ShaderMaterial.new()
var bulb_mat := ShaderMaterial.new()
var bulb_halo_mat := ShaderMaterial.new()
var halo_mat := ShaderMaterial.new()
var smoke_mat := ShaderMaterial.new()
var flame_mat := ShaderMaterial.new()
var figure_mat := ShaderMaterial.new()
var folk: Node3D  # Santa, his sleigh and the elves
var village_lights: Array[OmniLight3D] = []
var glow_time := 0.0  # the slow clock of the coloured lights
var bells := 0  # how often the tree's bell has rung, for the self test
var _bell_wait := 0.0
var cheer := 0.0  # how much brighter the big tree burns just now
var _cam_flat := Vector3.ZERO  # where the watching camera wants to stand
var built_forest: RefCounted
var forest := Node3D.new()
var forest_mirror := Node3D.new()
var snow_mat := ShaderMaterial.new()
var forest_pine_mat := ShaderMaterial.new()
var puff_home := Node3D.new()  # shared by the two snowy places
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
	var moods: Dictionary = WONDER_MOODS if where == WONDER else (FOREST_MOODS if where == FOREST else SKY_MOODS[where])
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
	_build_wonder()
	_build_forest(mirror)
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


func _build_wonder() -> void:
	var b := Wonder.new()
	b.build()
	built_wonder = b
	m.add_child(wonder)
	wonder.visible = false
	land_snow_mat.shader = preload("res://shaders/winter_land.gdshader")
	ice_mat.shader = preload("res://shaders/pond_ice.gdshader")
	fir_mat.shader = preload("res://shaders/fir.gdshader")
	story_mat.shader = preload("res://shaders/story.gdshader")
	b.finish_plan()
	land_snow_mat.set_shader_parameter("plan", b.plan)
	land_snow_mat.set_shader_parameter("plan_half", Wonder.PLAN_HALF)
	ice_mat.set_shader_parameter("middle", Vector2(Wonder.POND.x, Wonder.POND.z))
	wake_mats.append(land_snow_mat)
	for pair in [[b.ground_mesh, land_snow_mat], [b.pond_mesh, ice_mat]]:
		var mi := MeshInstance3D.new()
		mi.mesh = pair[0]
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wonder.add_child(mi)
	var houses := MeshInstance3D.new()
	houses.mesh = b.village_mesh
	houses.material_override = story_mat
	wonder.add_child(houses)
	var hung := MeshInstance3D.new()
	hung.mesh = b.bauble_mesh
	hung.material_override = story_mat
	wonder.add_child(hung)
	var stands := [[Transform3D(Basis.IDENTITY, Wonder.TREE + Vector3.UP * (b.height(0, 0) - 0.6)), Color(0.5, 1.0, 0, 0)]]
	_near_and_far(b.tree_mesh, b.tree_plain, stands, 85.0)
	_hang_lights(b.village)
	figure_mat.shader = preload("res://shaders/figure.gdshader")
	folk = Folk.new()
	wonder.add_child(folk)
	folk.build(b, story_mat, figure_mat)
	for l in b.village.lanterns:
		var lamp := OmniLight3D.new()
		lamp.light_color = l[1]
		lamp.omni_range = l[2]
		lamp.light_energy = l[3]
		lamp.omni_attenuation = 1.4
		lamp.set_meta("full", l[3])
		wonder.add_child(lamp)
		lamp.position = l[0]
		village_lights.append(lamp)
	for k in b.firs_own.size():
		for list in _split(b.firs_own[k], 0):
			_near_and_far(b.firs_own[k].mesh, b.own_plain[k], list, 45.0)
	# the woods are cut into slices like a cake, so the ones behind you cost nothing;
	# a simple fir throws the shadow of each one
	for mm: MultiMesh in b.firs_near:
		for list in _split(mm, 8):
			_show_many(mm.mesh, list, fir_mat)
			_show_many(b.shade_fir, list, fir_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for list in _split(b.firs_far, 8):
		_show_many(b.firs_far.mesh, list, fir_mat)
	b.firs_near.clear()
	b.firs_own.clear()
	b.firs_far = null
	var g := Ground.new(560.0, Wonder.LIMIT, Wonder.CEILING)
	g.add_surface(b.surface_grid)
	for t in b.trees:
		var foot: Vector3 = t[0]
		var h: float = t[1]
		g.add_round(foot.x, foot.z, h * 0.3, foot.y + h * 1.02, h * 0.8)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.land_tris
	var firm := ArrayMesh.new()
	firm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	g.set_landing_mesh(firm)
	b.solid_village(g)
	b.village.t = null  # the points now live in the mesh
	b.land_tris = PackedVector3Array()
	b.surface_grid = []
	m.grounds[WONDER] = g


# Many copies of one mesh, each with its own place and four numbers for the shader.
func _many(mesh: Mesh, list: Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_custom_data(i, list[i][1])
	return mm


# The trees of one mesh as lists for _many: in so many slices round the village, or one by one.
func _split(mm: MultiMesh, slices: int) -> Array:
	var lists := []
	for i in slices if slices > 0 else mm.instance_count:
		lists.append([])
	var stands: Array = mm.get_meta("stands")
	for i in stands.size():
		var at: Vector3 = stands[i][0].origin
		var k := i if slices == 0 else int((atan2(at.z, at.x) + PI) / TAU * slices) % slices
		lists[k].append(stands[i])
	return lists.filter(func(l): return not l.is_empty())


# A full tree from close by, and beyond that its plainer twin, which also throws the shadow.
func _near_and_far(full: Mesh, plain: Mesh, list: Array, away: float) -> void:
	for k in 3:
		var mi := _show_many(full if k == 0 else plain, list, fir_mat)
		if k == 2:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if k == 0:
			mi.visibility_range_end = away
			mi.visibility_range_end_margin = 4.0
		elif k == 1:
			mi.visibility_range_begin = away
			mi.visibility_range_begin_margin = 4.0


func _show_many(mesh: Mesh, list: Array, mat: Material) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _many(mesh, list)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wonder.add_child(mi)
	return mi


# The coloured bulbs, the glow round every light, the chimney smoke and the fire.
func _hang_lights(v: RefCounted) -> void:
	bulb_mat.shader = preload("res://shaders/bulb.gdshader")
	bulb_halo_mat.shader = preload("res://shaders/halo.gdshader")
	bulb_halo_mat.set_shader_parameter("fairy", 1.0)
	halo_mat.shader = bulb_halo_mat.shader
	smoke_mat.shader = preload("res://shaders/smoke.gdshader")
	flame_mat.shader = preload("res://shaders/flame.gdshader")
	for mat in [bulb_halo_mat, halo_mat, smoke_mat, flame_mat]:
		mat.render_priority = 3
	var r := RandomNumberGenerator.new()
	r.seed = 8
	var bulbs := []
	var glows := []
	for q in v.bulbs:
		var who := Color(q[1], r.randf() * 5.0, q[2], 1.0)
		bulbs.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * float(q[3]) * 1.25), q[0]), who])
		who.a = 0.62
		glows.append([Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.7 * float(q[3])), q[0] + Vector3.DOWN * 0.25 * float(q[3])), who])
	_show_many(v.bulb_mesh(), bulbs, bulb_mat)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_show_many(quad, glows, bulb_halo_mat).custom_aabb = AABB(Vector3(-100, -5, -100), Vector3(200, 70, 200))
	var soft := []
	for q in v.halos:
		soft.append([Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(q[1])), q[0]), q[2]])
	_show_many(quad, soft, halo_mat).custom_aabb = AABB(Vector3(-100, -5, -100), Vector3(200, 70, 200))
	var puffs_ := []
	for c in v.chimneys:
		var life := r.randf_range(11.0, 15.0)
		for i in 18:
			puffs_.append([Transform3D(Basis.IDENTITY, c), Color((i + r.randf() * 0.6) / 18.0, r.randf(), r.randf_range(1.0, 1.5), life)])
	_show_many(quad, puffs_, smoke_mat).custom_aabb = AABB(Vector3(-100, -5, -100), Vector3(200, 70, 200))
	var fire := MeshInstance3D.new()
	fire.mesh = quad
	fire.material_override = flame_mat
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 6, 6))
	wonder.add_child(fire)
	fire.position = Vector3(Wonder.FIRE.x, built_wonder.height(Wonder.FIRE.x, Wonder.FIRE.y) + 0.1, Wonder.FIRE.y)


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
	m.add_child(puff_home)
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
		puff_home.add_child(e)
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
	wonder.visible = place == WONDER
	if place == WONDER:
		m.sun.shadow_enabled = true  # long blue shadows on the snow
	# two steps of shadow are enough here, and cost half as much as the city's four
	m.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if place == WONDER else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	m.sun.directional_shadow_max_distance = 200.0 if place == WONDER else 260.0
	forest.visible = place == FOREST
	forest_mirror.visible = place == FOREST
	m.water_mat.set_shader_parameter("ice", 1.0 if place == FOREST else 0.0)
	_snow_for(place == FOREST or place == WONDER)
	puff_home.visible = place == FOREST or place == WONDER
	m.flock.perch_at = built_wonder.tree_points if place == WONDER else PackedVector3Array()
	cheer = 0.0
	_landed_seen = m.flock.landed_count
	if place != WONDER:
		m.snow.amount_ratio = 1.0
		m.snow.speed_scale = 1.0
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
	return place != WONDER  # the skating pond has ice of its own


# The flock's reflection is only drawn where there is water to show it.
func mirror_visible() -> bool:
	return place == "" or place == MEADOW


func roost_site() -> Vector3:
	match place:
		MEADOW: return Meadow.ROOST
		WONDER: return Wonder.ROOST
		FOREST: return Forest.ROOST
	return Vector3.ZERO


# ---------------------------------------------------------------- every frame

func step(dt: float) -> void:
	clock += dt
	if place == "":
		return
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
	if place == WONDER:
		_wonder_step(dt)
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


# ---------------------------------------------------------------- the winter wonderland

# Close to the sleigh, the land button takes you aboard instead.
func board_sleigh() -> bool:
	var p: RefCounted = m.pilot
	if place != WONDER or p.landing.state != p.landing.AIR or p.pos.distance_to(folk.seat().origin) > 24.0:
		return false
	p.landing.board(p, folk.seat)
	return true


func _wonder_step(dt: float) -> void:
	glow_time = fmod(glow_time + dt * (0.25 if less_motion else 1.0), 100000.0)
	m.snow.amount_ratio = 0.4 if less_motion else 1.0
	m.snow.speed_scale = 0.5 if less_motion else 1.0
	_bell_wait -= dt
	figure_mat.set_shader_parameter("clock", m.clock)
	folk.step(dt, m.pilot.pos if m.pilot.mode != m.Pilot.NONE else Vector3(0, 1e6, 0))
	var p: RefCounted = m.pilot
	var by_tree := false
	if p.mode != m.Pilot.NONE:
		var y: float = p.pos.y - built_wonder.height(0.0, 0.0)
		by_tree = y < Wonder.TREE_H + 6.0 and Vector2(p.pos.x, p.pos.z).length() < Wonder.tree_reach(y) + 5.5
		var resting: bool = p.landing.state == p.landing.REST
		if resting and not _was_resting:
			puff(p.pos)
		_was_resting = resting
		# skimming low sends the snow up behind you
		if p.landing.state == p.landing.AIR and p.pos.y - m.grounds[WONDER].height(p.pos.x, p.pos.z) < 2.2 and m.clock - _puff_last > 0.5:
			puff(p.pos - p.forward() * 1.5 - Vector3.UP * 0.6)
	# the sleigh's bells carry a long way; the fire only when you are near
	var ear: Vector3 = m.cam.global_position
	m.sound.sleigh = folk.airborne() * clampf(1.2 - ear.distance_to(folk.sleigh.position) / 230.0, 0.25, 1.0)
	m.sound.fire = clampf(1.0 - ear.distance_to(Vector3(Wonder.FIRE.x, 2.0, Wonder.FIRE.y)) / 45.0, 0.0, 1.0)
	if by_tree and cheer < 0.05 and _bell_wait <= 0.0:
		_bell_wait = 7.0
		bells += 1
		m.sound.note(1174.66, 2.4, 1)
	cheer = move_toward(cheer, 1.0 if by_tree else 0.0, dt * (0.9 if by_tree else 0.3))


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
	if place == WONDER:
		# a slow ring round the village, now wider, now closer in
		var ahead_a := atan2(p.pos.z, p.pos.x) + 0.6
		goal = Vector2(cos(ahead_a), sin(ahead_a)) * (76.0 + 16.0 * sin(t * 1.3))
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
		WONDER:
			# low over the open snow, higher over the roofs and the woods
			var r := Vector2(at.x, at.z).length()
			return maxf(floor_y + lerpf(6.0, 14.0, smoothstep(95.0, 140.0, r)), lerpf(24.0, 0.0, smoothstep(58.0, 74.0, r))) + 3.0 * sin(t * 1.9)
		FOREST:
			# over the clearing it glides low; over the pines it stays above the snowy crowns
			if Vector2(at.x, at.z).length() < Forest.CLEAR_R - 20.0:
				return floor_y + 7.0 + 3.0 * sin(t * 1.9)
			return floor_y + 26.0 + 5.0 * sin(t * 1.9)
	return floor_y + 12.0


func nowhere_to_land() -> String:
	return "no quiet spot to land just here"


# ---------------------------------------------------------------- the watching camera

func keep_camera(flat: Vector3) -> Vector3:
	if place == FOREST:
		# stay in the clearing, so the pines never stand in the way
		if flat.length() > Forest.CLEAR_R - 26.0:
			flat = flat.normalized() * (Forest.CLEAR_R - 26.0)
	if place == WONDER:
		# stay on the open snow round the village, in front of the woods
		var r := clampf(flat.length(), 88.0, Wonder.CLEAR_R - 12.0)
		flat = (flat.normalized() if flat.length() > 0.1 else Vector3.BACK) * r
		_cam_flat = flat
	return flat


func camera_lift() -> float:
	# in the wonderland the snow rolls, so the camera stands on it rather than at one height
	return 7.0 + m.grounds[WONDER].height(_cam_flat.x, _cam_flat.z) if place == WONDER else 0.0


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
	elif place == WONDER:
		sky_mat.set_shader_parameter("moon", float(p.moon) * (1.0 + breath * 0.03))
		sky_mat.set_shader_parameter("moon_dir", sd)
		sky_mat.set_shader_parameter("aurora", 0.0)
		m.env.fog_light_energy = 1.0
		var haze := (p.horizon as Color).lerp(p.mid, 0.45)
		var high := (p.mid as Color).lerp(p.zenith, 0.35)
		land_snow_mat.set_shader_parameter("haze_col", haze)
		land_snow_mat.set_shader_parameter("haze_high", high)
		var lamps := lerpf(float(p.lamps), 1.0, night) * (1.0 + breath * 0.04)
		for l in village_lights:
			l.light_energy = float(l.get_meta("full")) * lamps
		story_mat.set_shader_parameter("cheer", cheer)
		for mat in [story_mat, bulb_mat, bulb_halo_mat, halo_mat]:
			mat.set_shader_parameter("lamps", lamps)
		for mat in [bulb_mat, bulb_halo_mat]:
			mat.set_shader_parameter("glow_clock", glow_time)
			mat.set_shader_parameter("cheer", cheer)
		halo_mat.set_shader_parameter("strength", lerpf(0.55, 1.0, maxf(night, 1.0 - clampf(m.sun.light_energy, 0.0, 1.0))))
		bulb_mat.set_shader_parameter("haze_col", haze)
		bulb_mat.set_shader_parameter("haze", fog)
		smoke_mat.set_shader_parameter("clock", m.clock)
		smoke_mat.set_shader_parameter("wind", wind)
		smoke_mat.set_shader_parameter("sun_dir", sd)
		var bright := m.env.ambient_light_energy as float
		smoke_mat.set_shader_parameter("lit_col", ((p.sun as Color) * clampf(m.sun.light_energy * 0.6, 0.0, 0.7) + high * bright * 0.7).clamp())
		smoke_mat.set_shader_parameter("shade_col", (high * bright * 1.05).clamp())
		flame_mat.set_shader_parameter("clock", m.clock)
		for mat in [story_mat, figure_mat]:
			mat.set_shader_parameter("haze_col", haze)
			mat.set_shader_parameter("sky_col", high)
			mat.set_shader_parameter("low_col", haze)
		for mat in [land_snow_mat, fir_mat, story_mat, figure_mat]:
			mat.set_shader_parameter("sun_dir", sd)
			mat.set_shader_parameter("haze", fog)
		fir_mat.set_shader_parameter("haze_col", haze)
		fir_mat.set_shader_parameter("clock", m.clock)
		fir_mat.set_shader_parameter("wind", wind * (0.4 if less_motion else 1.0))
		ice_mat.set_shader_parameter("deep_col", p.deep)
		ice_mat.set_shader_parameter("haze_col", haze)
		ice_mat.set_shader_parameter("haze", fog)
		ice_mat.set_shader_parameter("night", night)
		# snow lying on the ice, in the same light as the banks
		var day: float = m.sun.light_energy * maxf(sd.y, 0.05) * 0.8
		ice_mat.set_shader_parameter("snow_lit", (high.lerp(p.zenith, 0.3) * m.env.ambient_light_energy * 0.95 + m.sun.light_color * day).clamp())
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
