extends Node
## The sounds of Dry Feather, each from its own place: wind, signs that creak where they hang, hooves
## on dirt and on wood, the church bell, a train far away, and a piano behind the saloon doors.
## The sounds are made by tools/west_sounds.py. To change the piano or the town's song without
## building anything, put saloon-piano.mp3 or high-prairie.mp3 beside the game.

const West := preload("res://west.gd")
const PIANO := "saloon-piano.mp3"
const SONG := "high-prairie.mp3"
const PIANO_NEAR := 9.0  # metres from the saloon doors where the piano is at its loudest
const PIANO_FAR := 34.0  # and where it can no longer be heard

var place: Node
var wind := AudioStreamPlayer.new()
var gale := AudioStreamPlayer.new()
var piano := AudioStreamPlayer3D.new()
var whistle := AudioStreamPlayer.new()
var ring := AudioStreamPlayer3D.new()
var hooves: Array[AudioStreamPlayer3D] = []
var creaks: Array[AudioStreamPlayer3D] = []
var dirt: Array[AudioStream] = []
var wood: Array[AudioStream] = []
var squeaks: Array[AudioStream] = []
var bus := 0
var here := false
var piano_k := 0.0  # how near the piano is, 0 to 1
var heard := {"dirt": 0, "wood": 0, "creak": 0, "whistle": 0, "bell": 0}  # for the self test
var own_song: AudioStream  # one put beside the game
var _train_wait := 40.0
var _hoof_i := 0
var _creak_i := 0
var _creak_rest := 0.0
var rng := RandomNumberGenerator.new()


func build(from: Node) -> void:
	place = from
	bus = AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Dry Feather")
	AudioServer.set_bus_mute(bus, true)
	for k in 5:
		dirt.append(load("res://west_sounds/dirt_%d.wav" % k))
		wood.append(load("res://west_sounds/wood_%d.wav" % k))
		squeaks.append(load("res://west_sounds/creak_%d.wav" % k))
	_flat(wind, _round(load("res://west_sounds/wind.wav")))
	_flat(gale, _round(load("res://west_sounds/storm.wav")))
	_flat(whistle, load("res://west_sounds/whistle.wav"))
	var tune := _beside(PIANO)
	_set_at(piano, tune if tune else _round(load("res://west_sounds/piano.wav")), 40.0)
	piano.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED  # its nearness is worked out below
	piano.panning_strength = 0.7
	piano.position = West.to_world(Vector3(-West.HALF - 2.0, 2.2, -10.5))
	_set_at(ring, load("res://west_sounds/bell.wav"), 60.0)
	for k in 10:
		var h := AudioStreamPlayer3D.new()
		_set_at(h, null, 13.0)
		hooves.append(h)
	for k in 4:
		var c := AudioStreamPlayer3D.new()
		_set_at(c, null, 7.0)
		c.max_distance = 75.0
		creaks.append(c)
	own_song = _beside(SONG)


func _flat(p: AudioStreamPlayer, stream: AudioStream) -> void:
	p.stream = stream
	p.bus = "Dry Feather"
	add_child(p)


func _set_at(p: AudioStreamPlayer3D, stream: AudioStream, unit: float) -> void:
	p.stream = stream
	p.unit_size = unit
	p.bus = "Dry Feather"
	p.attenuation_filter_cutoff_hz = 9000.0
	add_child(p)


func _round(s: AudioStreamWAV) -> AudioStreamWAV:
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	return s


# A song of your own in the folder the game is in wins over the one inside it.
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
	if yes:
		for p in [wind, gale, piano]:
			p.play()
		_train_wait = rng.randf_range(30.0, 60.0)
	else:
		piano_k = 0.0
		for p in [wind, gale, piano, whistle, ring] + hooves + creaks:
			p.stop()
		AudioServer.set_bus_mute(bus, true)


func step(dt: float) -> void:
	var sound: Node = place.m.sound
	AudioServer.set_bus_mute(bus, not sound.on)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(sound.volume, 0.001)) + 1.0)
	var eye: Vector3 = place.m.cam.global_position
	var high := smoothstep(8.0, 90.0, eye.y)
	var gust: float = place.dust.gust
	var storm: float = place.dust.storm
	wind.volume_db = lerpf(-17.0, -9.0, clampf(gust, 0.0, 1.0)) + 3.0 * high
	wind.pitch_scale = 0.94 + 0.1 * clampf(gust, 0.0, 1.2)
	gale.volume_db = linear_to_db(maxf(storm, 0.0001)) - 7.0
	# the piano: only near the saloon, and duller through the wall when you are off to one side
	var ears: Vector3 = place.cam_at if place.riding else (place.m.pilot.pos if place.m.pilot.mode != 0 else eye)
	var d := ears.distance_to(piano.position) / West.SCALE
	piano_k = lerpf(piano_k, 1.0 - smoothstep(PIANO_NEAR, PIANO_FAR, d), minf(dt * 2.5, 1.0))
	piano.volume_db = linear_to_db(maxf(piano_k * piano_k, 0.0001)) - 7.0
	piano.stream_paused = piano_k < 0.004
	_train_wait -= dt
	if _train_wait <= 0.0:
		_train_wait = rng.randf_range(120.0, 230.0)
		whistle.volume_db = -19.0
		whistle.pitch_scale = rng.randf_range(0.95, 1.02)
		whistle.play()
		heard.whistle += 1
	_creak_rest -= dt


# How much the town's song steps back for the piano, 1 for not at all.
func duck() -> float:
	return lerpf(1.0, 0.12, piano_k) if here and place.m.sound.on else 1.0


func hoof(at: Vector3, hard: float, on_wood: bool) -> void:
	var p := hooves[_hoof_i]
	_hoof_i = (_hoof_i + 1) % hooves.size()
	p.stream = (wood if on_wood else dirt)[rng.randi() % 5]
	p.position = at
	p.volume_db = lerpf(-15.0, -3.0, clampf(hard, 0.0, 1.0)) + (1.5 if on_wood else 0.0) + rng.randf_range(-1.5, 1.0)
	p.pitch_scale = rng.randf_range(0.92, 1.08)
	p.play()
	heard["wood" if on_wood else "dirt"] += 1


func creak(at: Vector3, hard: float) -> void:
	if _creak_rest > 0.0 or place.m.cam.global_position.distance_to(at) > 75.0:
		return
	_creak_rest = rng.randf_range(0.7, 2.6)
	var p := creaks[_creak_i]
	_creak_i = (_creak_i + 1) % creaks.size()
	p.stream = squeaks[rng.randi() % 5]
	p.position = at
	p.volume_db = lerpf(-10.0, -2.0, clampf(hard, 0.0, 1.0))
	p.pitch_scale = rng.randf_range(0.85, 1.12)
	p.play()
	heard.creak += 1


func bell(at: Vector3) -> void:
	ring.position = at
	ring.volume_db = -8.0
	ring.play()
	heard.bell += 1
