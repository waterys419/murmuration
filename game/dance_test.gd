extends RefCounted
## Headless check of the dance with made-up sound numbers.
var bad := 0

func _ok(ok: bool, what: String) -> void:
	print("[selftest] dance ", "OK " if ok else "FAIL ", what)
	bad += 0 if ok else 1

func run(t: Node) -> int:
	var m: Node3D = t.m
	var d: Node = m.dance
	m.set_place(m.LAKE)
	await t.get_tree().process_frame
	m.set_process(false)
	m.sound_btn.button_pressed = true
	m.restless = 0.55
	var dist0: float = m.dist
	_ok(not d.on and m.sound.on and m._songs() and is_equal_approx(d.mood(0.55), 0.55), "off: the game is as always")
	m.dance_btn.button_pressed = true
	_ok(d.on and not m._songs() and not m.sound.on and not m.falcon.auto, "on: the game itself is silent, no falcon")
	var beats := 0
	var hue: Color = d._color
	var top := -1e9
	var far_hue := 0.0
	for part in [[0.15, 20.0], [0.95, 20.0]]:
		for i in int(part[1] * 30.0):
			if i % 15 == 0:
				beats += 1
			var k := exp(-(i % 15) * 0.2)
			d.hear("1 %.3f %.3f %.3f %.3f %d 0.8" % [k, 0.5, 0.4, part[0], beats])
			m._process(1.0 / 30.0)
			far_hue = maxf(far_hue, absf(d._color.b - hue.b))
			top = maxf(top, m.flock.center.y)
		if part[0] < 0.5:
			_ok(d.risings == 0, "quiet part: no birds of light")
			_ok(m.flock.hurry < 0.85 and d._mood < 0.3, "quiet part: slow and soft, hurry %.2f" % m.flock.hurry)
			_ok(d.music > 0.99, "it knows that music plays")
	_ok(d.risings == 1 and m.lake_light.birds.on, "loud part: the birds of light rise once")
	_ok(m.dist > 95.0, "the camera steps back for it, %.0f m" % m.dist)
	_ok(m.flock.hurry > 1.2 and d._mood > 0.7, "loud part: fast, hurry %.2f" % m.flock.hurry)
	_ok(far_hue > 0.3 and d._hits.length() > 0.3, "rings and a new colour")
	_ok(is_finite(top) and top < 130.0 and m.flock.center.length() < 170.0, "the flock stays in the picture, top %.0f" % top)
	d.hear("rubbish")
	m.dist = 60.0
	for i in 30 * 12:
		m._process(1.0 / 30.0)
	_ok(absf(m.dist - 60.0) < 0.01, "scrolling wins over the camera seat")
	_ok(d.music < 0.01 and absf(m.flock.hurry - 1.0) < 0.1 and absf(d._mood - 0.55) < 0.1, "no more sound: it flies on as always")
	# and now every place
	for where: String in m.place_buttons:
		m.set_place(where)
		var was: int = d.risings
		var low := INF
		var high := -INF
		var wide := 0.0
		for i in 30 * 45:
			if i % 15 == 0:
				beats += 1
			d.hear("1 %.3f 0.5 0.4 %.3f %d 0.9" % [exp(-(i % 15) * 0.2), 0.3 if i < 300 else 0.95, beats])
			m._process(1.0 / 30.0)
			if i > 300:
				low = minf(low, m.flock.center.y); high = maxf(high, m.flock.center.y)
				wide = maxf(wide, Vector2(m.flock.center.x, m.flock.center.z).length())
		var b: RefCounted = m.lake_light.birds
		_ok(d.risings == was + 1, "%s: the birds of light rise (from %.1f m, %.0f m high), heights %.0f to %.0f, %.0f m out" % [where, b.ground, b.top, low, high, wide])
		_ok(m.flock_inst.visible and m.flock.hurry > 1.2 and wide < 120.0, where + ": the flock is there and dances")
		var star: bool = m.moon.here
		var bm: ShaderMaterial = m.moon.star_bird_mat if star else m.bird_mat
		_ok(bm.get_shader_parameter("dance_on") > 0.9 and m.flock_inst.material_override == bm, where + ": its own birds are lit")
	# being the fire
	m.set_place(m.LOT)
	m.lot.play(0)
	for i in 120:
		d.hear("1 0.9 0.5 0.4 0.9 %d 0.9" % (beats + i / 15))
		m._process(1.0 / 30.0)
	_ok(not m.flock_inst.visible and m.lot.swarm.mat.get_shader_parameter("dance_on") > 0.3, "being the fire: the sparks dance, the starlings are gone")
	m.lot.stop()
	m.set_place(m.MARSH)
	_ok(m.flock_inst.visible, "back at the marsh the birds are there")
	# and off again, everything as before
	m.set_place(m.LAKE)
	m.dance_btn.button_pressed = false
	m._process(1.0 / 30.0)
	_ok(not d.on and m.sound.on and m._songs() and m.falcon.auto == m.falcon_wanted, "off: sound, songs and falcon are back")
	_ok(m.flock.hurry == 1.0 and m.flock.roam == 1.0 and m.flock.lift == 46.0 and is_equal_approx(m.flock.restless, 0.55), "off: they fly as before")
	_ok(is_zero_approx(m.bird_mat.get_shader_parameter("dance_on")) and not m.lake_light.birds.on and m.restless == 0.55, "off: no light left, your menu values untouched")
	_ok(m.dist > 100.0, "off: the camera is back, %.0f m (was %.0f)" % [m.dist, dist0])
	m.set_place(m.LOT)
	m._process(1.0 / 30.0)
	_ok(not m.flock_inst.visible, "off: the film set is empty again")
	m.set_place(m.MARSH)
	m.sound_btn.button_pressed = false
	m.set_process(true)
	print("[selftest] dance tests done; failures=", bad)
	return bad
