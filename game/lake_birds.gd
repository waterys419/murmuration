extends RefCounted
## Birds of warm golden light that rise out of the lake when it blooms.
## One MultiMesh and one shader draw every bird and its falling sparks; the script only starts
## the flock and sets a few numbers each frame, so no work grows with the birds.

const Sound := preload("res://sound.gd")

const BIRDS := 84
const SPARKS := 2          # up to two drops of light fall back for each bird
const RISE_T := 9.5        # seconds from the water to about 34 m
const WITH_T := 5.0        # seconds as glowing guests of the real flock
const FADE_T := 3.5        # soft fade like embers
const LIFE := RISE_T + WITH_T + FADE_T
const DELAY := 7.5         # the last bird starts this long after the first
const TOP := 34.0          # metres above the water before it turns to the flock
const RING := 7.0          # radius of the bloom ring on the water
const CALM_SPEED := 0.8    # calm mode: fewer, slower, no spiral
const CALM_DENSITY := 0.5
const NOTE_FIRST := 0.9
const NOTE_GAP := 1.05
const NOTE_GAP_CALM := 1.55
const NOTE_LIMIT := 8
const NOTE_LIMIT_CALM := 4
const NOTE_AMP := 0.32
const NOTE_AMP_CALM := 0.20

var m: Node3D
var node := MultiMeshInstance3D.new()
var mat := ShaderMaterial.new()
var on := false
var clock := 0.0
var heart := Vector3.ZERO
var _notes := 0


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
		var r := RING + rng.randf_range(-3.6, 2.4)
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


# Height of one bird above the water with age in its flight, for the self test.
static func climb(age: float) -> float:
	var u := clampf((age - 0.45) / (RISE_T - 0.45), 0.0, 1.0)
	return 0.10 + (TOP - 0.10) * smoothstep(0.0, 1.0, u)


# Real seconds from the bloom to the last bird's last ember.
static func total(calm: bool) -> float:
	var k := CALM_SPEED if calm else 1.0
	return DELAY * k + LIFE / k


func _dark() -> float:
	if m.shore_mat.get_shader_parameter("dusk") != null:
		return clampf(m.shore_mat.get_shader_parameter("dusk"), 0.0, 1.0)
	return 0.45


func _set_params(calm: bool) -> void:
	var speed := CALM_SPEED if calm else 1.0
	mat.set_shader_parameter("clock", clock)
	mat.set_shader_parameter("heart", heart)
	mat.set_shader_parameter("flock_pos", m.flock.center if m.flock != null else heart + Vector3(0, TOP, 0))
	mat.set_shader_parameter("speed", speed)
	mat.set_shader_parameter("delay_scale", speed)
	mat.set_shader_parameter("density", CALM_DENSITY if calm else 1.0)
	mat.set_shader_parameter("spiral", 0.0 if calm else 1.0)
	mat.set_shader_parameter("flap", 0.55 if calm else 1.0)
	# pretty in daylight, brightest at dusk and at night
	mat.set_shader_parameter("brightness", lerpf(0.62, 1.12, _dark()))


func start(at: Vector2, calm: bool) -> void:
	heart = Vector3(at.x, 0.0, at.y)
	clock = 0.0
	_notes = 0
	on = true
	node.visible = true
	_set_params(calm)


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
	_queue_notes(calm)
	if clock >= total(calm):
		stop()


func stop() -> void:
	on = false
	node.visible = false
