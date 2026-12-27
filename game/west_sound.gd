extends Node
## The sounds of Dry Feather, each from its own place: wind, signs that creak where they hang, hooves
## on dirt and on wood, boots, the church bell, the train, the sheriff's gun, and a piano behind the saloon doors.
## The sounds are made by tools/west_sounds.py. To change the piano or the town's song without
## building anything, put saloon-piano.mp3 or high-prairie.mp3 beside the game.

const West := preload("res://west.gd")
const PIANO := "saloon-piano.mp3"
const SONG := "high-prairie.mp3"
const PIANO_NEAR := 9.0  # metres from the saloon doors where the piano is at its loudest
const SHOTS := 5  # how many different shots there are
const PIANO_FAR := 34.0  # and where it can no longer be heard

var place: Node
var wind := AudioStreamPlayer.new()
var gale := AudioStreamPlayer.new()
var piano := AudioStreamPlayer3D.new()
var whistle := AudioStreamPlayer3D.new()
var engine: Array[AudioStreamPlayer3D] = []  # puffs, taking turns
var steam := AudioStreamPlayer3D.new()
var engine_bell := AudioStreamPlayer3D.new()
var boots: Array[AudioStreamPlayer3D] = []
var bangs: Array[AudioStreamPlayer3D] = []
var small: Array[AudioStreamPlayer3D] = []  # thuds, feathers, the click of loading
var kept := {}  # every short sound by name
var ring := AudioStreamPlayer3D.new()
var hooves: Array[AudioStreamPlayer3D] = []
var creaks: Array[AudioStreamPlayer3D] = []
var dirt: Array[AudioStream] = []
var wood: Array[AudioStream] = []
var squeaks: Array[AudioStream] = []
var bus := 0
var here := false
var piano_k := 0.0  # how near the piano is, 0 to 1
var heard := {"dirt": 0, "wood": 0, "creak": 0, "whistle": 0, "bell": 0, "chuff": 0, "shot": 0, "boot": 0}  # for the self test
var last_shot := 0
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
	_set_at(whistle, load("res://west_sounds/whistle.wav"), 120.0)
	_set_at(steam, load("res://west_sounds/steam.wav"), 14.0)
	_set_at(engine_bell, load("res://west_sounds/train_bell.wav"), 20.0)
	for file in ["chuff", "boot_dirt", "boot_wood"]:
		for k in 4:
			kept["%s_%d" % [file, k]] = load("res://west_sounds/%s_%d.wav" % [file, k])
	for row in [["shot", SHOTS], ["thud", 3], ["load", 3]]:
		for k in int(row[1]):
			kept["%s_%d" % [row[0], k]] = load("res://west_sounds/%s_%d.wav" % [row[0], k])
	for file in ["pof", "empty"]:
		kept[file] = load("res://west_sounds/%s.wav" % file)
	for list in [[engine, 4, 16.0], [boots, 4, 9.0], [bangs, 7, 45.0], [small, 5, 26.0]]:
		for k in int(list[1]):
			var p := AudioStreamPlayer3D.new()
			_set_at(p, null, list[2])
			list[0].append(p)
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
		_train_wait = 12.0
	else:
		piano_k = 0.0
		for p in [wind, gale, piano, whistle, ring, steam, engine_bell] + hooves + creaks + engine + boots + bangs + small:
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
	var ears: Vector3 = place.cam_at if place.riding or place.driving else West.to_world(place.law.man.pos) if place.law.on else (place.m.pilot.pos if place.m.pilot.mode != 0 else eye)
	var d := ears.distance_to(piano.position) / West.SCALE
	piano_k = lerpf(piano_k, 1.0 - smoothstep(PIANO_NEAR, PIANO_FAR, d), minf(dt * 2.5, 1.0))
	piano.volume_db = linear_to_db(maxf(piano_k * piano_k, 0.0001)) - 7.0
	piano.stream_paused = piano_k < 0.004
	_train(dt)
	_creak_rest -= dt


# The train says when it puffs, whistles and rings; here it is heard from where it is.
func _train(dt: float) -> void:
	_train_wait -= dt
	var t: Node3D = place.train
	var at := West.to_world(t.cars[0].pos) + Vector3(0, 6, 0)
	whistle.position = at
	steam.position = at
	engine_bell.position = at
	for word: String in t.calls:
		match word:
			"chuff":
				var k: float = clampf(t.speed / 8.5, 0.0, 1.0)
				_next(engine, kept["chuff_%d" % (heard.chuff % 4)], at, lerpf(-9.0, -13.0, k), lerpf(0.88, 1.10, k))
				heard.chuff += 1
			"whistle":
				if _train_wait <= 0.0:  # now and then, not at every road
					_train_wait = 55.0
					whistle.volume_db = -17.0
					whistle.pitch_scale = rng.randf_range(0.97, 1.02)
					whistle.play()
					heard.whistle += 1
			"bell":
				engine_bell.volume_db = -17.0
				engine_bell.play()
			"stop":
				steam.volume_db = -13.0
				steam.play()
	t.calls.clear()


# You at the cord: it blows when you pull it, and starts afresh if you pull again.
func my_whistle() -> void:
	if whistle.playing and whistle.get_playback_position() < 0.5:
		return
	whistle.volume_db = -12.0
	whistle.pitch_scale = 1.0
	whistle.play()
	_train_wait = 30.0
	heard.whistle += 1


func my_bell() -> void:
	engine_bell.volume_db = -12.0
	engine_bell.play()
	heard.ring = heard.get("ring", 0) + 1


# The next free one of a few players plays a sound at a place.
func _next(list: Array[AudioStreamPlayer3D], stream: AudioStream, at: Vector3, loud: float, pitch: float) -> void:
	var p: AudioStreamPlayer3D = list.pop_front()
	list.append(p)
	p.stream = stream
	p.position = at
	p.volume_db = loud
	p.pitch_scale = pitch
	p.play()


func boot(at: Vector3, hard: float, on_wood: bool) -> void:
	_next(boots, kept["%s_%d" % ["boot_wood" if on_wood else "boot_dirt", rng.randi() % 4]], at, lerpf(-19.0, -11.0, clampf(hard, 0.0, 1.0)), rng.randf_range(0.93, 1.07))
	heard.boot += 1


# A crack, a boom and the echo off the rocks. Never the same one twice running, and each at a
# slightly different pitch.
func shot(at: Vector3) -> void:
	last_shot = (last_shot + 1 + rng.randi() % (SHOTS - 1)) % SHOTS
	_next(bangs, kept["shot_%d" % last_shot], at, -10.0, rng.randf_range(0.94, 1.06))
	heard.shot += 1


func thud(at: Vector3) -> void:
	_next(small, kept["thud_%d" % (rng.randi() % 3)], at, -10.0, rng.randf_range(0.9, 1.15))


func pof(at: Vector3) -> void:
	_next(small, kept["pof"], at, -7.0, rng.randf_range(0.9, 1.15))


func reload(at: Vector3) -> void:
	_next(small, kept["load_%d" % (rng.randi() % 3)], at, -11.0, 1.0)
	heard["load"] = heard.get("load", 0) + 1


func empty(at: Vector3) -> void:
	_next(small, kept["empty"], at, -14.0, rng.randf_range(0.96, 1.04))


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
