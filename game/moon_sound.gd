extends Node
## The sounds of the ringed moon: quiet air, glass notes that ring where they are struck, the hum of
## whoever you fly as, and a few soft held notes in place of a song. The sounds are made by
## tools/moon_sounds.py. To give the moon a song of its own without building anything,
## put ringed-moon.mp3 beside the game.

const SONG := "ringed-moon.mp3"
const BUS := "Ringed Moon"
const BELL := 739.99  # the pitch that bell.wav was made at
const GLASS := 1479.98
const GLASS_NOTES := [1046.50, 1174.66, 1318.51, 1479.98, 1760.00, 2093.00]

var place: Node
var bus := 0
var own_song: AudioStream  # one put beside the game
var air := AudioStreamPlayer.new()
var held := AudioStreamPlayer.new()
var hums := {}  # who you are -> their hum
var ringers: Array[AudioStreamPlayer3D] = []
var _bell: AudioStream
var _glass: AudioStream
var _chord: AudioStream
var _shove: AudioStream
var _knocks: Array[AudioStream] = []
var _deeps: Array[AudioStream] = []
var _queue: Array = []  # glass notes still to come: [when, pitch, loudness]
var _clock := 0.0
var _speed := 0.0
var here := false
var heard := {"note": 0, "chord": 0, "bump": 0, "shove": 0, "glass": 0, "deep": 0}  # for the self test
var rng := RandomNumberGenerator.new()


func build(from: Node) -> void:
	place = from
	bus = AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, BUS)
	AudioServer.set_bus_mute(bus, true)
	air.stream = _round(preload("res://moon_sounds/air.wav"))
	air.bus = BUS
	add_child(air)
	held.stream = _round(preload("res://moon_sounds/held.wav"))
	add_child(held)
	for pair in [[3, preload("res://moon_sounds/hum_star.wav")], [4, preload("res://moon_sounds/hum_stone.wav")], [5, preload("res://moon_sounds/hum_flow.wav")]]:
		var p := AudioStreamPlayer.new()
		p.stream = _round(pair[1])
		p.bus = BUS
		p.volume_db = -80.0
		p.set_meta("k", 0.0)
		add_child(p)
		hums[pair[0]] = p
	_bell = preload("res://moon_sounds/bell.wav")
	_glass = preload("res://moon_sounds/glass.wav")
	_chord = preload("res://moon_sounds/chord.wav")
	_shove = preload("res://moon_sounds/shove.wav")
	for k in 3:
		_knocks.append(load("res://moon_sounds/knock_%d.wav" % k))
	for k in 2:
		_deeps.append(load("res://moon_sounds/deep_%d.wav" % k))
	for k in 10:
		var p := AudioStreamPlayer3D.new()
		p.bus = BUS
		p.unit_size = 24.0
		p.max_db = 0.0
		p.panning_strength = 0.8
		p.attenuation_filter_cutoff_hz = 9000.0
		add_child(p)
		ringers.append(p)
	own_song = _beside(SONG)


func _round(s: AudioStreamWAV) -> AudioStreamWAV:
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	return s


func _beside(file: String) -> AudioStream:
	if not OS.has_feature("template"):
		return null
	var path := OS.get_executable_path().get_base_dir().path_join(file)
	if not FileAccess.file_exists(path):
		return null
	var s := AudioStreamMP3.load_from_file(path)
	if s:
		s.loop = true
	return s


func enter(yes: bool) -> void:
	here = yes
	_queue.clear()
	if yes:
		air.play()
	else:
		air.stop()
		for k in hums:
			hums[k].stop()
			hums[k].set_meta("k", 0.0)
		for p in ringers:
			p.stop()
		AudioServer.set_bus_mute(bus, true)


# The held notes stand in for a song, so they follow the music switch and not the sound switch.
func hold(k: float) -> void:
	if k <= 0.001:
		if held.playing:
			held.stop()
		return
	held.volume_db = -15.0 + linear_to_db(sin(k * PI * 0.5))
	if not held.playing:
		held.play()


func step(dt: float) -> void:
	_clock += dt
	var sound: Node = place.m.sound
	AudioServer.set_bus_mute(bus, not sound.on)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(sound.volume, 0.001)) + 1.0)
	air.volume_db = -13.0
	var p: RefCounted = place.m.pilot
	_speed = lerpf(_speed, clampf(p.speed / 24.0, 0.0, 1.0) if p.mode != 0 else 0.0, minf(dt * 1.5, 1.0))
	for who in hums:
		var h: AudioStreamPlayer = hums[who]
		var k := move_toward(float(h.get_meta("k")), 1.0 if p.mode == who else 0.0, dt / 1.5)
		h.set_meta("k", k)
		if k > 0.0:
			if not h.playing:
				h.play(rng.randf() * 8.0)
			h.volume_db = [-27.0, -17.0, -21.0][who - 3] + linear_to_db(maxf(k * (0.35 + _speed), 0.0001))
			h.pitch_scale = 1.0 + 0.05 * _speed
		elif h.playing:
			h.stop()
	while not _queue.is_empty() and _queue[0][0] <= _clock:
		var q: Array = _queue.pop_front()
		_ring(_glass, place.actors.fourth.position, q[1], q[2])


func _ring(stream: AudioStream, at: Vector3, pitch: float, loud_db: float) -> void:
	if not here:
		return
	var p: AudioStreamPlayer3D = ringers.pop_front()
	ringers.append(p)
	p.stream = stream
	p.position = at
	p.pitch_scale = pitch
	p.volume_db = loud_db
	p.play()


# One clear glass note at a place.
func note(freq: float, loud: float, at: Vector3) -> void:
	heard.note += 1
	_ring(_bell, at, freq / BELL, -15.0 + linear_to_db(maxf(loud, 0.01)))


func chord(at: Vector3) -> void:
	heard.chord += 1
	_ring(_chord, at, 1.0, -13.0)


func shove(at: Vector3) -> void:
	heard.shove += 1
	_ring(_shove, at, 1.0, -9.0)


func bump(at: Vector3, big: float) -> void:
	heard.bump += 1
	_ring(_knocks[rng.randi() % 3], at, lerpf(1.15, 0.86, clampf((big - 1.4) / 1.8, 0.0, 1.0)), -9.0)


# A few glass notes, one after the other.
func glass(_at: Vector3, which: Array, loud: float) -> void:
	heard.glass += 1
	for i in which.size():
		_queue.append([_clock + 0.34 * i, float(GLASS_NOTES[which[i]]) / GLASS, -21.0 + linear_to_db(maxf(loud, 0.01))])


func deep(at: Vector3, loud: float) -> void:
	heard.deep += 1
	_ring(_deeps[heard.deep % 2], at, rng.randf_range(0.97, 1.03), -10.0 + linear_to_db(maxf(loud, 0.01)))
