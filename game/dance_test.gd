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
	_ok(d.on and not m.music_on and not m.sound.on, "dance is on and the game itself is silent")
	_ok(m.settings_path != m.SETTINGS, "the real game's settings are not touched")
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
			_ok(m.flock.hurry < 0.85 and m.restless < 0.3, "quiet part: slow and soft, hurry %.2f" % m.flock.hurry)
			_ok(d.music > 0.99, "it knows that music plays")
	_ok(d.risings == 1 and m.lake_light.birds.on, "loud part: the birds of light rise once")
	_ok(m.dist > 95.0, "the camera steps back for it, %.0f m" % m.dist)
	_ok(m.flock.hurry > 1.2 and m.restless > 0.7, "loud part: fast, hurry %.2f" % m.flock.hurry)
	_ok(far_hue > 0.3 and d._hits.length() > 0.3, "rings and a new colour")
	_ok(is_finite(top) and top < 130.0 and m.flock.center.length() < 170.0, "the flock stays in the picture, top %.0f" % top)
	d.hear("rubbish")
	m.dist = 60.0
	for i in 30 * 12:
		m._process(1.0 / 30.0)
	_ok(absf(m.dist - 60.0) < 0.01, "scrolling wins over the camera seat")
	_ok(d.music < 0.01 and absf(m.flock.hurry - 1.0) < 0.1 and m.restless > 0.3, "no more sound: it flies on as always")
	m.set_place(m.MARSH)
	for i in 30:
		d.hear("1 1 1 1 1 %d 1" % (beats + i))
		m._process(1.0 / 30.0)
	_ok(d.risings == 1, "no lake, no birds of light")
	m.set_process(true)
	print("[selftest] dance tests done; failures=", bad)
	return bad
