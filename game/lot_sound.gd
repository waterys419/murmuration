extends Node
## The sounds of Backlot 9: a thin hiss while you are one spark, crackle and roar when you are big,
## wood that groans before it falls, water, and far away an old film projector.
## All of them are made out of numbers by tools/lot_sounds.py.
##
## The song: Waterys makes it. Put it in the project as res://music/backlot-9.mp3, or as backlot-9.mp3
## beside the finished game. Until then there are only the sounds here.

const Fire := preload("res://lot_fire.gd")
const SONG := "backlot-9.mp3"
const LOOPS := ["hiss", "crackle", "roar", "wind", "projector", "sprinkler", "truck", "hearth"]
const MANY := {"groan": 3, "crash": 3, "catch": 3, "song": 3}
const FAR := {"groan": 26.0, "crash": 42.0, "splash": 36.0, "boom": 60.0, "knock": 30.0, "piano": 16.0, "motor": 24.0, "exhale": 26.0, "inhale": 18.0, "rocket": 24.0, "pop": 9.0, "catch": 14.0, "steam": 14.0,
	"hawk": 34.0, "beat": 16.0, "beat_soft": 26.0, "ready": 30.0, "gather": 28.0, "dive": 24.0, "strike": 34.0, "take": 18.0, "mend": 34.0}

var hub: Node
var here := false
var bus := 0
var kept := {}
var loops := {}  # name -> player
var near: Array[AudioStreamPlayer3D] = []  # take turns
var flat: Array[AudioStreamPlayer] = []
var riders := {}  # "roll" and "whirr" go with a mover
var own_song: AudioStream
var heard := {}  # for the self test
var rng := RandomNumberGenerator.new()
var _catch_rest := 0.0
var _level := {}
var _song := -1


func build(from: Node) -> void:
	hub = from
	bus = AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Backlot 9")
	AudioServer.set_bus_mute(bus, true)
	for f in ["hiss", "crackle", "roar", "wind", "projector", "sprinkler", "truck", "hearth", "knock", "inhale", "exhale", "splash", "steam", "motor", "pop", "piano", "rocket", "boom", "roll", "whirr", "chime",
			"hawk", "beat", "beat_soft", "ready", "gather", "dive", "strike", "take", "mend", "hush", "rise", "home"]:
		kept[f] = load("res://lot_sounds/%s.wav" % f)
	for f: String in MANY:
		for k in int(MANY[f]):
			kept["%s_%d" % [f, k]] = load("res://lot_sounds/%s_%d.wav" % [f, k])
	for f in LOOPS + ["roll", "whirr"]:
		var s: AudioStreamWAV = kept[f]
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	for f in LOOPS:
		var p := AudioStreamPlayer.new()
		p.stream = kept[f]
		p.bus = "Backlot 9"
		p.volume_db = -80.0
		add_child(p)
		loops[f] = p
		_level[f] = 0.0
	for k in 14:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Backlot 9"
		p.attenuation_filter_cutoff_hz = 7000.0
		add_child(p)
		near.append(p)
	for f in ["roll", "whirr"]:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Backlot 9"
		p.stream = kept[f]
		p.unit_size = 24.0
		add_child(p)
		riders[f] = [p, null]
	for k in 3:
		var p := AudioStreamPlayer.new()
		p.bus = "Backlot 9"
		add_child(p)
		flat.append(p)
	own_song = _beside(SONG)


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
	if not yes:
		quiet()


# Everything stops: when you leave, and when a new film begins.
func quiet() -> void:
	for f in loops:
		loops[f].stop()
		_level[f] = 0.0
	for p in near:
		p.stop()
	for f in riders:
		riders[f][0].stop()
		riders[f][1] = null
	for p in flat:
		p.stop()


func begin() -> void:
	for f in riders:
		riders[f][0].stop()
		riders[f][1] = null


func _file(name: String) -> AudioStream:
	return kept["%s_%d" % [name, rng.randi() % int(MANY[name])]] if MANY.has(name) else kept[name]


func at(name: String, place: Vector3, loud := 1.0, tone := 1.0) -> void:
	heard[name] = heard.get(name, 0) + 1
	if not _on():
		return
	var p: AudioStreamPlayer3D = near.pop_front()
	near.append(p)
	p.stream = _file(name)
	p.unit_size = FAR.get(name, 20.0)
	p.position = place
	p.volume_db = linear_to_db(maxf(loud, 0.01)) - 5.0
	p.pitch_scale = clampf(tone * (1.0 if name == "piano" else rng.randf_range(0.93, 1.07)), 0.2, 4.0)
	p.play()


func _plain(name: String, db: float) -> void:
	heard[name] = heard.get(name, 0) + 1
	if not _on():
		return
	var p: AudioStreamPlayer = flat.pop_front()
	flat.append(p)
	p.stream = kept[name]
	p.volume_db = db
	p.play()


# The fires lie down, and she rises.
func hush() -> void:
	begin()
	_plain("hush", -8.0)
	_plain("rise", -7.0)


# Her big song. There are three, one after the other.
func song(place: Vector3) -> void:
	heard["song"] = heard.get("song", 0) + 1
	if _on():
		_song = (_song + 1) % int(MANY.song)
		kept["song"] = kept["song_%d" % _song]
		_plain("song", -6.0)


func home() -> void:
	_plain("home", -8.0)


func chime() -> void:
	_plain("chime", -13.0)


# A whole wall can catch in one moment, so only some of it is heard.
func catches(c: int) -> void:
	if _catch_rest > 0.0:
		return
	_catch_rest = rng.randf_range(0.10, 0.26)
	var big: float = clampf(hub.fire.size[c] / 6.0, 0.2, 1.0)
	at("catch", hub.fire.mid[c], 0.30 + 0.35 * big, lerpf(1.35, 0.8, big))


func follow(name: String, mover: Object) -> void:
	heard[name] = heard.get(name, 0) + 1
	riders[name][1] = mover
	if _on():
		riders[name][0].play()


func _on() -> bool:
	return here and hub.m.sound.on


func step(dt: float) -> void:
	_catch_rest -= dt
	AudioServer.set_bus_mute(bus, not _on())
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(hub.m.sound.volume * 1.45, 0.001)))
	if not _on():
		for f in loops:
			if loops[f].playing:
				loops[f].stop()
		return
	var fire: RefCounted = hub.fire
	var here_: Vector3 = hub.m.cam.global_position
	var b: float = sqrt(hub.big())
	var hush: float = hub.phoenix.hush  # she is here: the fires are quiet, and it hums
	var you: float = 1.0 if hub.act == hub.PLAY else 0.0
	# how much burns near the camera
	var close := 0.0
	var hop := maxi(fire.live.size() / 160, 1)
	var i := 0
	while i < fire.live.size():
		var c: int = fire.live[i]
		close += fire.power(c) * minf(fire.size[c], 7.0) * hop / (1.0 + here_.distance_squared_to(fire.mid[c]) * 0.0016)
		i += hop
	var want := {
		"hiss": you * lerpf(0.42, 0.10, b),
		"crackle": clampf(close / 45.0, 0.0, 1.0) * 0.75 + you * 0.22 * b,
		"roar": clampf(close / 260.0, 0.0, 1.0) * 0.85 + you * 0.28 * b * b,
		"wind": 0.10 + clampf(fire.wind.length() / 11.0, 0.0, 1.0) * 0.34,
		"projector": 0.075,
		"sprinkler": _rain(here_),
		"truck": 0.42 / (1.0 + Vector2(here_.x, here_.z).distance_squared_to(hub.water.at) * 0.0014) if hub.water.driving else 0.0,
	}
	for f in want:
		if f != "wind":
			want[f] *= 1.0 - 0.94 * hush
	want["hearth"] = 0.30 * hush
	for f: String in want:
		_level[f] = lerpf(_level[f], want[f], minf(dt * 2.5, 1.0))
		var p: AudioStreamPlayer = loops[f]
		if _level[f] > 0.004:
			p.volume_db = linear_to_db(_level[f])
			if not p.playing:
				p.play(rng.randf() * p.stream.get_length())
		elif p.playing:
			p.stop()
	for f in riders:
		var mv = riders[f][1]
		if mv == null:
			continue
		var a: float = mv.age(fire.now)
		var p: AudioStreamPlayer3D = riders[f][0]
		if a < 0.0 or a > mv.long - (2.6 if f == "roll" else 1.4) or mv.at >= Fire.NEVER:
			p.stop()
			riders[f][1] = null
		else:
			p.position = mv.pose(maxf(a, 0.01)) * mv.pivot
			p.volume_db = -3.0


# How many things are sounding just now, for the test.
func loud_now() -> int:
	var n := 0
	for f in loops:
		n += int(loops[f].playing)
	for p in near + flat:
		n += int(p.playing)
	for f in riders:
		n += int(riders[f][0].playing)
	return n


func _rain(p: Vector3) -> float:
	var w: Node = hub.water
	if not w.rain:
		return 0.0
	var most := 0.0
	for i in w.made.sprinklers.size():
		if w.sprinkles(i, hub.fire.now):
			most = maxf(most, 0.5 / (1.0 + p.distance_squared_to(w.made.sprinklers[i]) * 0.004))
	return most
