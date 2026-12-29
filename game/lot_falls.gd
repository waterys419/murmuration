extends RefCounted
## What falls, rolls and flies on the film set, and what it sets going. Towers fall one into the next,
## the letters go like dominoes if the first one burns first, the donut and the big wheel roll through
## whatever is in their way.

const Set := preload("res://lot_set.gd")
const Fire := preload("res://lot_fire.gd")

var hub: Node
var made: RefCounted
var fire: RefCounted
var chain := 0  # how many letters fell like dominoes, for the test and the sound
var towers_down := 0
var tumbling := false  # the letters are falling one into the next


func build(from: Node) -> void:
	hub = from
	made = from.made
	fire = from.fire
	for m: Fire.Mover in made.fronts:
		m.start = _front
	for i in made.towers.size():
		(made.towers[i] as Fire.Mover).start = _tower.bind(i)
	for i in made.letters.size():
		(made.letters[i] as Fire.Mover).start = _letter.bind(i)
	made.water_tower.start = _water_tower
	made.donut.start = _donut
	made.wheel.start = _wheel
	made.saucer.start = _saucer
	for a: Fire.Mover in made.arms:
		a.legs = made.gorilla_cells
		a.need = 0.16
		a.start = _arm
	_roads()


func fresh() -> void:
	chain = 0
	tumbling = false
	towers_down = 0


# ---------------------------------------------------------------- falling over

func _front(m: Fire.Mover) -> void:
	fire.go(m)
	hub.sound_at("groan", m.pivot + Vector3.UP * m.tall * 0.5, 0.7)
	fire.later(m.time, _lands.bind(m, 3.0, 0.55))


# It has come down: sparks all along it, and heat for what lies under it.
func _lands(m: Fire.Mover, wide: float, loud: float) -> void:
	hub.sound_at("crash", m.pivot + m.dir * m.tall * 0.5, loud)
	hub.excite(m.tall * 0.4)
	for i in 4:
		var u := 0.25 + 0.25 * i
		var p := m.pivot + m.dir * m.tall * u
		p.y = Set.height(p.x, p.z) + 0.6
		fire.burst(p, 0.7 + m.tall * 0.02)
		for c in fire.around(p, wide):
			fire.warm(c, 1.5, p)


func _tower(m: Fire.Mover, i: int) -> void:
	if m.at < Fire.NEVER:
		return
	m.asked = true
	fire.go(m)
	towers_down += 1
	hub.sound_at("groan", m.pivot + Vector3.UP * m.tall * 0.4, 1.0)
	fire.later(m.time, _lands.bind(m, 6.5, 1.0))
	if i + 1 < made.towers.size():
		var next: Fire.Mover = made.towers[i + 1]
		fire.later(m.when(m.hook), _tower_hits.bind(m, next, i + 1))


func _tower_hits(m: Fire.Mover, next: Fire.Mover, i: int) -> void:
	# where its top strikes the next one
	var p: Vector3 = m.pivot + m.dir * sin(m.hook) * m.tall + Vector3.UP * cos(m.hook) * m.tall
	p.y = minf(p.y, next.tall * 0.95)
	fire.burst(p, 1.7)
	hub.sound_at("crash", p, 0.8)
	hub.excite(24.0)
	for c in fire.around(p, 7.0):
		fire.warm(c, 2.0, p)
	if next.at >= Fire.NEVER:
		_tower(next, i)


# The first letter leans on the second, and so on. A letter that burns out of turn falls on its face,
# and the row is broken there.
func _letter(m: Fire.Mover, i: int, pushed := false) -> void:
	if m.at < Fire.NEVER:
		return
	m.asked = true
	if i == 0:
		tumbling = true
	elif not pushed and tumbling:
		return  # the ones before it are on their way: it stands until it is pushed
	m.slide = Vector3.ZERO
	var down: float = 15.0 + 9.0 * fmod(i * 0.618, 1.0)
	if i == 0 or pushed:
		m.dir = Vector3.RIGHT
		m.pivot = _foot(i)
		m.most = 1.36
		m.hook = 0.34 if i + 1 < made.letters.size() else 0.0
		m.time = 2.9 if i == 0 else 2.0
		m.slide_from = m.time + 0.7
		chain += 1
		hub.sound_at("knock", m.pivot + Vector3.UP * 4.0, 0.8, 0.85 + 0.07 * i)
		if i + 1 < made.letters.size():
			fire.later(m.when(m.hook), _letter_hits.bind(m, i + 1))
	else:
		m.dir = Vector3.BACK
		m.pivot = _foot(i) + Vector3(-3.4, -0.4, 0.4)
		m.most = 1.28
		m.hook = 0.0
		m.time = 2.4
		m.slide_from = m.time + 0.1
		hub.sound_at("groan", m.pivot + Vector3.UP * 5.0, 0.6)
	m.slide = Vector3(0, Set.height(m.pivot.x, m.pivot.z + down) - Set.height(m.pivot.x, m.pivot.z), down)
	if m.dir == Vector3.BACK:
		m.slide *= 0.55
	m.long = m.slide_from + m.slide_time + 0.2
	fire.go(m)
	fire.later(m.time, _lands.bind(m, 3.5, 0.6))


func _foot(i: int) -> Vector3:
	return made.letter_feet[i]


func _letter_hits(m: Fire.Mover, i: int) -> void:
	var next: Fire.Mover = made.letters[i]
	if next.at < Fire.NEVER:
		# this one is down already, so nobody pushes the rest
		tumbling = false
		for k in range(i + 1, made.letters.size()):
			if made.letters[k].asked:
				_letter(made.letters[k], k)
		return
	var p: Vector3 = _foot(i) + Vector3(-5.0, 7.0, 0)
	fire.burst(p, 0.9)
	hub.excite(9.0)
	for c in next.cells:
		fire.warm(c, 0.8 + 1.4 * fire.rng.randf(), p)
	_letter(next, i, true)


func _water_tower(m: Fire.Mover) -> void:
	fire.go(m)
	hub.sound_at("groan", m.pivot + Vector3.UP * 12.0, 1.0)
	fire.later(m.time, func() -> void:
		var p: Vector3 = m.pivot + m.dir * 17.0
		p.y = 1.0
		hub.sound_at("crash", p, 1.0)
		hub.sound_at("splash", p, 1.0)
		hub.excite(30.0)
		hub.water.break_tower(p, m.dir))


# ---------------------------------------------------------------- rolling and flying

func _roads() -> void:
	# the donut: off the roof, down the diner's hill, round the corner and all the way down Main Street
	var d: Fire.Mover = made.donut
	_roll(d, [Vector2(d.pivot.x, d.pivot.z), Vector2(44, -67), Vector2(30, -55), Vector2(14, -48), Vector2(4, -38), Vector2(1.5, -24), Vector2(-1.5, 0), Vector2(1.6, 26), Vector2(-1.0, 52), Vector2(0.6, 76), Vector2(3.0, 94), Vector2(8.0, 104)], Set.DONUT_R + Set.DONUT_FAT, 4.0, 15.0, 0.9)
	# the wheel: down the avenue between the palms, and into the cinema
	var w: Fire.Mover = made.wheel
	_roll(w, [Vector2(w.pivot.x, w.pivot.z), Vector2(-120, 24), Vector2(-90, 24.6), Vector2(-60, 23.4), Vector2(-30, 24.2), Vector2(-6, 24), Vector2(2.4, 24)], Set.WHEEL_R + 0.2, 1.0, 9.5, 1.6)
	# the saucer: up, once round the towers, over the whole city, and into the sea
	var s: Fire.Mover = made.saucer
	var pts := [s.pivot, Vector3(74, 36, -44), Vector3(104, 60, -84), Vector3(166, 74, -60), Vector3(196, 72, 0), Vector3(150, 66, 56), Vector3(80, 52, 60), Vector3(10, 38, 30), Vector3(-60, 30, 0), Vector3(-120, 20, 40), Vector3(-160, 8, 62), Vector3(-184, -0.6, 70)]
	var line := _smooth(pts, 14)
	var at := 0.0
	var v := 2.0
	var run := 0.0
	var spin := 0.0
	var i := 0
	s.path.clear(); s.heading.clear(); s.tilt.clear(); s.rolled.clear()
	while i < line.size() - 1:
		var p: Vector3 = (line[i] as Vector3).lerp(line[i + 1], run)
		s.path.append(p)
		s.heading.append(0.0)
		s.tilt.append(0.24 * sin(at * 1.4) * minf(at, 1.0))
		s.rolled.append(spin)
		at += 0.1
		v = minf(v + 0.9 * 0.1 * 10.0 * 0.6, 34.0)
		spin += 0.1 * minf(at, 3.0) * 1.3
		var go := v * 0.1
		while i < line.size() - 1:
			var left: float = (line[i] as Vector3).distance_to(line[i + 1]) * (1.0 - run)
			if go < left:
				run += go / (line[i] as Vector3).distance_to(line[i + 1])
				break
			go -= left
			i += 1
			run = 0.0
	for k in 14:  # it floats for a moment and goes down
		s.path.append(Vector3(-184 - k * 0.1, -0.6 - k * 0.22, 70))
		s.heading.append(0.0)
		s.tilt.append(0.05 * k)
		s.rolled.append(spin + k * 0.04)
	s.long = s.path.size() * 0.1


static func _smooth(pts: Array, parts: int) -> Array:
	var out := []
	for i in pts.size() - 1:
		var a = pts[maxi(i - 1, 0)]
		var b = pts[i]
		var c = pts[i + 1]
		var d = pts[mini(i + 2, pts.size() - 1)]
		for k in parts:
			out.append(b.cubic_interpolate(c, a, d, float(k) / parts))
	out.append(pts[-1])
	return out


# Where a round thing is, every tenth of a second, on its way through pts.
func _roll(m: Fire.Mover, pts: Array, r: float, v0: float, v1: float, thick: float) -> void:
	var line := _smooth(pts, 12)
	var y: float = m.pivot.y
	var vy := 0.0
	var v := v0
	var i := 0
	var run := 0.0
	var turned := 0.0
	m.path.clear(); m.heading.clear(); m.tilt.clear(); m.rolled.clear()
	var yaw: float = m.rest_yaw
	while i < line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var p := a.lerp(b, run)
		var to := b - a
		var floor_y := Set.height(p.x, p.y) + r
		vy -= 9.8 * 0.1
		y += vy * 0.1
		if y <= floor_y:
			y = floor_y
			vy = -vy * 0.38 if vy < -3.0 else maxf((Set.height(p.x + to.normalized().x, p.y + to.normalized().y) - Set.height(p.x, p.y)) * v, -20.0)
		if to.length() > 0.001:
			yaw = lerp_angle(yaw, atan2(-to.y, to.x), 0.22)
		m.path.append(Vector3(p.x, y, p.y))
		m.heading.append(yaw)
		m.tilt.append(0.0)
		m.rolled.append(turned)
		v = move_toward(v, v1, 0.32)
		var go := v * 0.1
		turned += go / r
		while i < line.size() - 1:
			var len_: float = (line[i] as Vector2).distance_to(line[i + 1])
			var left: float = len_ * (1.0 - run)
			if go < left:
				run += go / len_
				break
			go -= left
			i += 1
			run = 0.0
	# it stops, tips and lies down, ringing round like a coin
	var last: Vector3 = m.path[-1]
	var ground := Set.height(last.x, last.z)
	for k in 26:
		var u := (k + 1) / 26.0
		var lean := 1.50 * u * u
		m.path.append(Vector3(last.x, ground + r * cos(lean) + thick * sin(lean), last.z + r * 0.6 * sin(lean)))
		m.heading.append(yaw)
		m.tilt.append(lean)
		m.rolled.append(turned + 0.5 * u)
	m.long = m.path.size() * 0.1


func _donut(m: Fire.Mover) -> void:
	_let_go(m, 4.4, 0.8)


func _wheel(m: Fire.Mover) -> void:
	_let_go(m, 8.5, 1.0)


func _let_go(m: Fire.Mover, reach: float, loud: float) -> void:
	fire.go(m)
	hub.excite(20.0)
	hub.sound_at("groan", m.pivot, loud)
	hub.rolls(m)
	for c in m.cells:
		fire.warm(c, fire.rng.randf() * 1.6, m.pivot)
	fire.later(0.2, _rolling.bind(m, reach))


# Whatever it touches on its way catches fire, for as long as it is moving.
func _rolling(m: Fire.Mover, reach: float) -> void:
	var a: float = fire.now - m.at
	var stop: float = (m.path.size() - 26) * 0.1
	var p: Vector3 = m.path[clampi(int(a * 10.0), 0, m.path.size() - 1)]
	for c in fire.around(p + Vector3.DOWN * reach * 0.3, reach):
		if fire.mover[c] != m.id:
			fire.warm(c, 0.55, p)
	if a < stop:
		if int(a * 5.0) % 3 == 0:
			fire.burst(p + Vector3.DOWN * reach * 0.6, 0.5)
		fire.later(0.2, _rolling.bind(m, reach))
	else:
		hub.sound_at("crash", p, 1.0)
		hub.excite(22.0)
		for k in 5:
			fire.burst(p + Vector3(cos(k * 1.26), 0.2, sin(k * 1.26)) * reach * 0.6, 1.2)
		for c in fire.around(p, reach + 3.0):
			fire.warm(c, 2.0, p)


func _saucer(m: Fire.Mover) -> void:
	fire.go(m)
	hub.excite(26.0)
	hub.secret("saucer")
	hub.flies(m)
	for c in m.cells:
		fire.warm(c, fire.rng.randf() * 1.5, m.pivot)
	fire.later((m.path.size() - 14) * 0.1, func() -> void:
		var p := Vector3(-184, 0.4, 70)
		hub.sound_at("splash", p, 1.0)
		fire.burst(p, 1.6, 4.0)
		for c in m.cells:
			fire.quench(c, 999.0))


func _arm(m: Fire.Mover) -> void:
	fire.go(m)
	if m == made.arms[0]:
		hub.excite(12.0)
		hub.sound_at("motor", Set.GORILLA + Vector3.UP * 7.0, 1.0)
