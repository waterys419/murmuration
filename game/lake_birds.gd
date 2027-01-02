extends RefCounted
## Birds of warm golden light that rise out of the lake when it blooms.
## One MultiMesh and one shader draw every bird and its falling sparks; the script only starts
## the flock and sets a few numbers each frame, so no work grows with the birds.

const Sound := preload("res://sound.gd")

const BIRDS := 460
const SPARKS := 2          # up to two drops of light fall back for each bird
const RISE_T := 9.5        # seconds from the water to about 34 m
const WITH_T := 17.0       # seconds as glowing guests in the middle of the real flock
const FADE_T := 5.0        # soft fade like embers
const LIFE := RISE_T + WITH_T + FADE_T
const DELAY := 13.0        # the last bird starts this long after the first
const TOP := 34.0          # metres above the water before it turns to the flock
const RING := 7.0          # radius of the bloom ring on the water
const CALM_SPEED := 0.8    # calm mode: fewer, slower, no spiral
const CALM_DENSITY := 0.4
# The real birds catch the light: it runs through the flock from the side the guests come from.
const CATCH_AT := RISE_T * 0.92   # the first guests are close now
const CATCH_SPEED := 7.0          # metres a second
const CATCH_TILL := RISE_T + WITH_T + 4.0
const AFTER := 9.0                # one by one they go dark again, like embers
const CATCH := 1.0
const CATCH_CALM := 0.6
const NOTE_FIRST := 0.9
const NOTE_GAP := 1.05
const NOTE_GAP_CALM := 1.55
const NOTE_LIMIT := 18
const NOTE_LIMIT_CALM := 7
const NOTE_AMP := 0.32
const NOTE_AMP_CALM := 0.20

var m: Node3D
var node := MultiMeshInstance3D.new()
var twin := MultiMeshInstance3D.new()
var mat := ShaderMaterial.new()
var on := false
var ground := 0.0         # in other places than the lake they may leave from higher up
var top := TOP
var clock := 0.0
var heart := Vector3.ZERO
var _notes := 0
var _from := Vector3.ZERO  # the side of the flock they come to, seen from its middle
var glow := 0.0            # how strongly the real flock shines now
var reach := 0.0           # how far the light has run through it


func build(main: Node3D) -> void:
	m = main
	mat.shader = preload("res://shaders/lake_birds.gdshader")
	mat.render_priority = 2
	mat.set_shader_parameter("life", LIFE)
	mat.set_shader_parameter("rise_t", RISE_T)
	mat.set_shader_parameter("with_t", WITH_T)
	mat.set_shader_parameter("fade_t", FADE_T)
	mat.set_shader_parameter("top", TOP)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = BIRDS * (1 + SPARKS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 481
	var at := 0
	for i in BIRDS:
		# one after another round the ring, a little late or early each
		var a := i * 2.39996 + rng.randf_range(-0.18, 0.18)
		var r := RING + rng.randf_range(-5.0, 7.0)
		var base := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var delay := clampf(float(i) / float(BIRDS) * DELAY + rng.randf_range(-0.12, 0.12), 0.0, DELAY)
		var seed := rng.randf()
		# a low-discrepancy rank spreads the calm half evenly over the whole rise
		var rank := fmod(float(i) * 0.61803398875 + 0.17, 1.0)
		var tr := Transform3D(Basis.IDENTITY, base)
		mm.set_instance_transform(at, tr)
		mm.set_instance_custom_data(at, Color(delay, seed, 0.0, rank))
		at += 1
		for s in SPARKS:
			mm.set_instance_transform(at, tr)
			mm.set_instance_custom_data(at, Color(delay, seed, float(s + 1), rank))
			at += 1
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-260, -5, -260), Vector3(520, 110, 520))
	node.visible = false
	m.add_child(node)
	# the same birds once more, upside down, for the lake to show
	twin.multimesh = mm
	twin.material_override = mat
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twin.custom_aabb = node.custom_aabb
	twin.visible = false
	m.get_node("Mirror").add_child(twin)


# Height of one bird above the water with age in its flight, for the self test.
static func climb(age: float) -> float:
	var u := clampf((age - 0.45) / (RISE_T - 0.45), 0.0, 1.0)
	return 0.10 + (TOP - 0.10) * smoothstep(0.0, 1.0, u)


# Real seconds from the bloom to the last ember, in the guests and in the flock.
static func total(calm: bool) -> float:
	var k := CALM_SPEED if calm else 1.0
	return DELAY * k + LIFE / k + AFTER


func _dark() -> float:
	if m.shore_mat.get_shader_parameter("dusk") != null:
		return clampf(m.shore_mat.get_shader_parameter("dusk"), 0.0, 1.0)
	return 0.45


func _set_params(calm: bool) -> void:
	var speed := CALM_SPEED if calm else 1.0
	mat.set_shader_parameter("clock", clock)
	mat.set_shader_parameter("ground", ground)
	mat.set_shader_parameter("top", top)
	mat.set_shader_parameter("heart", heart)
	mat.set_shader_parameter("flock_pos", m.flock.center if m.flock != null else heart + Vector3(0, TOP, 0))
	mat.set_shader_parameter("speed", speed)
	mat.set_shader_parameter("delay_scale", speed)
	mat.set_shader_parameter("density", CALM_DENSITY if calm else 1.0)
	mat.set_shader_parameter("spiral", 0.0 if calm else 1.0)
	mat.set_shader_parameter("flock_r", clampf(m.flock.spread, 14.0, 46.0) if m.flock != null else 26.0)
	mat.set_shader_parameter("flap", 0.55 if calm else 1.0)
	# pretty in daylight, brightest at dusk and at night
	mat.set_shader_parameter("brightness", lerpf(0.78, 1.15, _dark()))


func start(at: Vector2, calm: bool, from := 0.0, high := TOP) -> void:
	ground = from
	top = high
	heart = Vector3(at.x, 0.0, at.y)
	clock = 0.0
	_notes = 0
	glow = 0.0
	reach = 0.0
	on = true
	node.visible = true
	twin.visible = from <= 0.5 and m.water_plane.visible
	_set_params(calm)


## The light in the real flock: where it started, how far it has run, and how strong it is.
func _catch(calm: bool) -> void:
	var k := CALM_SPEED if calm else 1.0
	var s := clock * k
	var c: Vector3 = m.flock.center
	if s < CATCH_AT:
		_from = (heart + Vector3(0, ground + top * 0.8, 0) - c).limit_length(m.flock.spread * 0.8)
	reach = maxf(s - CATCH_AT, 0.0) * CATCH_SPEED
	var end := CATCH_TILL + DELAY * 0.5
	glow = smoothstep(CATCH_AT, CATCH_AT + 2.0, s) * (CATCH_CALM if calm else CATCH)
	_light_flock(c + _from, clampf((s - end) / (AFTER + DELAY * 0.35), 0.0, 1.0))


func _light_flock(from: Vector3, out: float) -> void:
	for fm in [m.bird_mat, m.bird_mat_m]:
		fm.set_shader_parameter("catch_from", from)
		fm.set_shader_parameter("catch_reach", reach)
		fm.set_shader_parameter("catch_glow", glow)
		fm.set_shader_parameter("catch_out", out)


func _queue_notes(calm: bool) -> void:
	var limit := NOTE_LIMIT_CALM if calm else NOTE_LIMIT
	var gap := NOTE_GAP_CALM if calm else NOTE_GAP
	var amp := NOTE_AMP_CALM if calm else NOTE_AMP
	while _notes < limit and clock >= NOTE_FIRST + _notes * gap:
		m.sound.note(Sound.CHIME[_notes % Sound.CHIME.size()], amp)
		_notes += 1


func step(dt: float, calm: bool) -> void:
	if not on:
		return
	clock += dt
	_set_params(calm)
	_catch(calm)
	_queue_notes(calm)
	if clock >= total(calm):
		stop()


func stop() -> void:
	if on:
		glow = 0.0
		_light_flock(Vector3.ZERO, 1.0)
	on = false
	node.visible = false
	twin.visible = false
