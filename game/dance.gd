extends Node
## The flock dances to whatever this PC is playing.
## A small helper beside the game (ears.exe) listens and sends a few numbers each moment, on this
## computer only; no sound is kept. Bass lets the flock breathe, each beat sends a ring through it,
## the middle notes roll it like a wave, high notes glitter, and when a song opens up
## the birds of light rise out of the lake.

const RING_SPEED := 62.0
const CHORUS_REST := 55.0     # seconds between two risings
const SEAT := 86.0            # a front seat
const SEAT_RISE := 128.0      # a step back, so the lake is in the picture too
const QUIET_AFTER := 1.5      # no news for this long: fly on as always
const COLORS := [Color(1.0, 0.55, 0.25), Color(1.0, 0.35, 0.55), Color(0.45, 0.6, 1.0), Color(0.35, 0.95, 0.8), Color(0.8, 0.5, 1.0)]

var m: Node3D
var on := false
var udp := PacketPeerUDP.new()
var helper := 0
var news := 99.0      # seconds since the helper last spoke
var music := 0.0      # 0 no music, 1 the flock is dancing
var bass := 0.0
var mid := 0.0
var high := 0.0
var power := 0.0
var beats := 0
var _seen := -1
var _strength := 0.0
var _phase := 0.0
var _rings := Vector4(-100, -100, -100, -100)
var _hits := Vector4.ZERO
var _next := 0
var _since_beat := 9.0
var _rest := 8.0
var _low := 0.0       # how long ago the song was quiet
var _loud := 0.0
var _color := Color(1.0, 0.55, 0.25)
var _want_color := _color
var _step := 0
var risings := 0
var _seat := 0.0
var _place := ""
var _hurry := 1.0
var _gaze := Vector3(0, 30, 0)
var _roam := 1.0
var _lift := 46.0


static func ears_path() -> String:
	return OS.get_executable_path().get_base_dir().path_join("ears.exe")


func wanted() -> bool:
	return "--dancetest" in OS.get_cmdline_user_args() or (OS.get_name() == "Windows" and FileAccess.file_exists(ears_path()))


func build(main: Node3D) -> void:
	m = main
	if not wanted():
		return
	on = true
	if udp.bind(0, "127.0.0.1") == OK and not m.test_mode:
		helper = OS.create_process(ears_path(), [str(udp.get_local_port()), str(OS.get_process_id())])
	# the PC's music is the music: the game itself stays silent, or it would dance to itself
	m.music_on = false
	m.sound_btn.button_pressed = false
	m.sound_btn.disabled = true
	m.auto_evening = false
	m.falcon_wanted = false
	if not m.test_mode:
		m.set_sky("blue dusk")
		m.set_place(m.LAKE)
		m.fade_rect.visible = false
	m.falcon.auto = false
	m.dist = SEAT
	_seat = SEAT
	m.cam_h = 9.0
	m._say("play a song, and the birds will dance", 1.0)


func _exit_tree() -> void:
	udp.close()  # the helper sees the game end and stops by itself


## One message: is it listening, bass, mid, high, power, beats so far, strength of the last beat.
func hear(text: String) -> void:
	var p := text.split(" ", false)
	if p.size() != 7:
		return
	news = 0.0
	bass = clampf(p[1].to_float(), 0.0, 1.0)
	mid = clampf(p[2].to_float(), 0.0, 1.0)
	high = clampf(p[3].to_float(), 0.0, 1.0)
	power = clampf(p[4].to_float(), 0.0, 1.0)
	beats = p[5].to_int()
	if _seen < 0 or beats < _seen:
		_seen = beats
	_strength = clampf(p[6].to_float(), 0.0, 1.0)


func step(dt: float) -> void:
	if not on:
		return
	if m.place != _place:
		_arrive()
	while udp.is_bound() and udp.get_available_packet_count() > 0:
		hear(udp.get_packet().get_string_from_ascii())
	news += dt
	if news > QUIET_AFTER:
		bass = 0.0; mid = 0.0; high = 0.0; power = 0.0
	var sounding := maxf(mid, bass) > 0.02
	music = move_toward(music, 1.0 if sounding else 0.0, dt * (0.8 if sounding else 0.35))
	var calm: bool = m.calm.less_motion
	_since_beat += dt
	if beats > _seen:
		_seen = beats
		_beat(calm)
	for i in 4:
		_rings[i] += RING_SPEED * dt
		_hits[i] = maxf(_hits[i] - dt * 0.75, 0.0)
	_phase += dt * lerpf(1.2, 3.2, power)
	_color = _color.lerp(_want_color, 1.0 - exp(-dt * 1.2))
	_watch_chorus(dt, calm)
	_sit(dt)
	var birds: RefCounted = m.lake_light.birds
	if birds.on and m.place != m.LAKE:
		birds.step(dt, calm)  # at the lake, the lake does it
	if m.lot.here:
		m.flock_inst.visible = on_set()
	var k := music * (0.4 if calm else 1.0)
	var home: Vector3 = m.flock_inst.transform * m.flock.center
	for bm in [m.bird_mat, m.bird_mat_m]:
		_show(bm, k, home, 1.0, 0.0)
	if m.moon.here:
		_show(m.moon.star_bird_mat, k, home, 1.0, birds.glow if birds.on else 0.0)
	if m.lot.here and m.lot.built:
		_show(m.lot.swarm.mat, k, m.lot.swarm.outside(m.lot.swarm.center), m.lot.swarm.SHRINK, 0.0)


func _show(bm: ShaderMaterial, k: float, home: Vector3, size: float, gold: float) -> void:
	bm.set_shader_parameter("dance_c", home)
	bm.set_shader_parameter("dance_on", k)
	bm.set_shader_parameter("dance_size", size)
	bm.set_shader_parameter("dance_bass", bass)
	bm.set_shader_parameter("dance_mid", mid)
	bm.set_shader_parameter("dance_high", high)
	bm.set_shader_parameter("dance_phase", _phase)
	bm.set_shader_parameter("dance_gold", gold)
	bm.set_shader_parameter("dance_rings", _rings)
	bm.set_shader_parameter("dance_hits", _hits)
	bm.set_shader_parameter("dance_col", Vector3(_color.r, _color.g, _color.b))


func _beat(calm: bool) -> void:
	_since_beat = 0.0
	_step += 1
	_rings[_next] = 0.0
	_hits[_next] = lerpf(0.45, 1.0, _strength)
	_next = (_next + 1) % 4
	if _step % 16 == 0:
		_new_figure()
	if _strength > 0.6 and power > 0.55 and _step % 4 == 0 and not calm:
		m.flock.add_wave(m.flock.center)


## Every sixteen beats another figure: a wheel one way, a wheel the other way, a long ribbon, a ball.
func _new_figure() -> void:
	var f: RefCounted = m.flock
	f.mood_t = 30.0
	match (_step / 16) % 4:
		0:
			f.swirl_goal = 9.0; f.lag_goal = 0.3
		1:
			f.swirl_goal = 2.0; f.lag_goal = 1.3
		2:
			f.swirl_goal = -9.0; f.lag_goal = 0.3
		3:
			f.swirl_goal = -3.0; f.lag_goal = 0.1
	_want_color = COLORS[(_step / 16) % COLORS.size()]


## The real flight: slow and low in the quiet parts, fast and high when the song opens up.
## It runs after the places, so it has the last word, except when you ride or drive in Dry Feather.
func steer(dt: float) -> void:
	if not on or m.west.busy():
		return
	var f: RefCounted = m.flock
	var e := 1.0 - exp(-dt * 0.9)
	var high: float = home_lift()
	_hurry = lerpf(_hurry, lerpf(1.0, lerpf(0.72, 1.35, power), music), e)
	_roam = lerpf(_roam, lerpf(1.0, 0.4 if m.lot.here else 0.55, music), e)  # it stays in front of you
	_lift = lerpf(_lift, high * lerpf(1.0, lerpf(0.8, 1.22, power), music), e)
	f.hurry = _hurry
	f.roam = _roam
	f.lift = _lift
	m.restless = lerpf(m.restless, lerpf(0.4, lerpf(0.1, 0.85, power), music), e)


## How high the flock flies in each place without music.
func home_lift() -> float:
	if m.calm.is_calm(m.place):
		return m.calm.FLOCK[m.place].x
	return {m.WEST: 34.0, m.MOON: 36.0, m.LOT: 36.0}.get(m.place, 46.0)


## The film set has no birds of its own. While you only watch, the starlings come and dance there.
func on_set() -> bool:
	return on and m.lot.here and m.lot.act == m.lot.WATCH


## Where you look on the film set: mostly at the birds, with the houses below them.
func gaze(dt: float) -> Vector3:
	var goal: Vector3 = m.flock.center * Vector3(0.8, 0.8, 0.8)
	_gaze = goal if dt >= 1.0 else _gaze.lerp(goal, minf(dt * 0.9, 1.0))
	return _gaze


func _arrive() -> void:
	_place = m.place
	_rest = 8.0
	_low = 0.0
	_loud = 0.0
	_hurry = 1.0
	_roam = 1.0
	_lift = home_lift()
	m.flock.lift = _lift
	m.lake_light.birds.stop()
	_seat = home_seat()
	m.dist = _seat


func home_seat() -> float:
	return {m.MOON: 100.0, m.LOT: 100.0}.get(m.place, SEAT)


## The camera steps back while the birds of light leave the water. If you scroll, it is yours.
func _sit(dt: float) -> void:
	if absf(m.dist - _seat) > 0.01:
		return
	var b: RefCounted = m.lake_light.birds
	_seat = lerpf(_seat, home_seat() + (SEAT_RISE - SEAT if b.on and b.clock < 20.0 else 0.0), 1.0 - exp(-dt * 0.6))
	m.dist = _seat


func _watch_chorus(dt: float, calm: bool) -> void:
	_rest = maxf(_rest - dt, 0.0)
	_low = 0.0 if power < 0.6 else _low + dt
	_loud = _loud + dt if power > 0.75 else 0.0
	if music < 0.9 or _rest > 0.0 or m.lake_light.birds.on or not _can_rise():
		return
	# it just opened up, or it has been strong for so long that it deserves one anyway
	if _since_beat < 0.05 and ((_loud > 1.2 and _low < 25.0) or _loud > 30.0):
		rise(calm)


func _can_rise() -> bool:
	if m.west.busy() or (m.lot.here and not on_set()):
		return false
	return not m.moon.here or m.flock_inst.transform.is_equal_approx(Transform3D.IDENTITY)


func rise(calm := false) -> void:
	_rest = CHORUS_REST
	risings += 1
	var l: RefCounted = m.lake_light
	var c: Vector3 = m.flock.center
	var eye: Vector3 = m.cam.global_position
	var between := Vector2(c.x, c.z).lerp(Vector2(eye.x, eye.z), 0.25)
	if m.place != m.LAKE:
		# out of the water, the snow, the sand, or from above the roofs
		var from := _ground(between)
		from = minf(from, c.y - 12.0)
		l.birds.start(between, calm, from, clampf(c.y - from - 4.0, 10.0, 40.0))
		return
	l.heart = l._inside(between)
	l.at = l.heart + Vector2(l.RING_R, 0)
	l._tune_i = 0
	l._go(l.BLOOM)
	l.birds.start(l.heart, calm)


## The highest thing under the ring they leave from.
func _ground(at: Vector2) -> float:
	var g: RefCounted = m.grounds[m.place] if m.grounds.has(m.place) else null
	var top := 0.0 if m.water_plane.visible else -INF
	for i in 9:
		var p := at + (Vector2.from_angle(i * TAU / 8.0) * 8.0 if i < 8 else Vector2.ZERO)
		if m.lot.here:
			top = maxf(top, m.lot.Set.height(p.x, p.y))
		elif g:
			top = maxf(top, g.height(p.x, p.y))
	return top if is_finite(top) else 0.0


## Without a window the game rests, so an invisible try of the listening runs from here.
func _process(dt: float) -> void:
	if on and not m.test_mode and DisplayServer.get_name() == "headless":
		step(minf(dt, 0.05))
		if Engine.get_process_frames() % 60 == 0:
			var f := FileAccess.open("user://heard.txt", FileAccess.WRITE)
			f.store_line("news %.2f music %.2f bass %.2f mid %.2f high %.2f power %.2f beats %d helper %d" % [news, music, bass, mid, high, power, beats, helper])
			f.close()
