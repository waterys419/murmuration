extends Node3D
## Who fights back: the film crew's machines. Sprinklers on timers, a water truck that drives by itself
## to the biggest fire, and the big water tower. They make you small, they never end the game. And you
## can beat them: when the tower falls, the sprinklers have no water any more, and the truck runs dry.

const Set := preload("res://lot_set.gd")
const Fire := preload("res://lot_fire.gd")
const Kit := preload("res://lot_kit.gd")
const TURN := 16.0  # a sprinkler goes round in this many seconds
const RUNS := 7.0  # and rains for so many of them
const REACH := 8.5
const DROPS := 210
const TANK_LASTS := 20.0
const FILLS := 11.0
const NODES := [Vector2(0, 108), Vector2(0, 60), Vector2(0, 24), Vector2(0, -14), Vector2(0, -44), Vector2(-66, 104), Vector2(-122, 84), Vector2(-128, 24),
	Vector2(-60, 24), Vector2(-60, -56), Vector2(48, -58), Vector2(50, -12), Vector2(92, -12), Vector2(121, -15), Vector2(150, -18), Vector2(-94, -16)]
const EDGES := [[0, 1], [1, 2], [2, 3], [3, 4], [0, 5], [5, 6], [6, 7], [7, 8], [8, 2], [4, 9], [9, 15], [15, 7], [4, 10], [3, 11], [11, 12], [12, 13], [13, 14]]
const HOME := 5

var hub: Node
var fire: RefCounted
var made: RefCounted
var rain := false  # the sprinklers are on in this night
var driving := false  # and so is the truck
var dry_at := Fire.NEVER  # when the tower fell
var flood_at := Fire.NEVER
var spray_mat := ShaderMaterial.new()
var jet_mat := ShaderMaterial.new()
var truck := Node3D.new()
var lamp := OmniLight3D.new()
var at := Vector2.ZERO  # the truck
var heading := 0.0
var route: Array[int] = []
var last := HOME
var tank := 1.0
var filling := false
var aim := Vector3.ZERO
var squirts := false
var trips := 0  # how often it had to go back, for the test
var stopped := 0  # how many cells the water put out
var burns := 0.0  # the hawk dived into the truck: for so long it still burns
var hits := 0
var _t := 0.0
var _think := 0.0
var _roads: Array = []


func build(from: Node) -> void:
	hub = from
	fire = from.fire
	made = from.made
	for i in NODES.size():
		_roads.append([])
	for e: Array in EDGES:
		_roads[e[0]].append(e[1])
		_roads[e[1]].append(e[0])
	spray_mat.shader = preload("res://shaders/lot_spray.gdshader")
	jet_mat.shader = spray_mat.shader
	var rows := PackedFloat32Array()
	for i in made.sprinklers.size():
		for k in DROPS:
			var p: Vector3 = made.sprinklers[i]
			rows.append_array([1.0, 0.0, 0.0, p.x, 0.0, 1.0, 0.0, p.y, 0.0, 0.0, 1.0, p.z, i, fmod(k * 0.618034, 1.0), fmod(k * 0.754877 + i * 0.1, 1.0), 0.0])
	hub.look._show(hub.look._many(made.sprinklers.size() * DROPS, QuadMesh.new(), rows), spray_mat).name = "Rain"
	rows = PackedFloat32Array()
	for k in 170:
		rows.append_array([1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, fmod(k * 0.618034, 1.0), fmod(k * 0.754877, 1.0), 0.0])
	hub.look._show(hub.look._many(170, QuadMesh.new(), rows), jet_mat).name = "Jet"
	jet_mat.set_shader_parameter("jet", 1.0)
	for m in [spray_mat, jet_mat]:
		m.render_priority = 4
		hub.look.mats.append(m)
		m.set_shader_parameter("glow_map", hub.look.glow_view.get_texture())
	_build_truck()
	fresh()


func _build_truck() -> void:
	add_child(truck)
	var k := Kit.new()
	k.fire = fire
	k.paint(Color(0.20, 0.42, 0.62), Kit.METAL)
	k.box(Vector3(2.6, 1.7, 0), Vector3(1.9, 2.1, 2.3), 0b111111)
	k.paint(Color(0.10, 0.10, 0.11), Kit.METAL)
	k.box(Vector3(-0.6, 0.85, 0), Vector3(8.0, 0.35, 2.1), 0b111111)
	k.paint(Color(0.78, 0.80, 0.80), Kit.METAL)
	var keep := k.xf
	k.xf = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(1.4, 2.1, 0))
	k.lathe([Vector2(0, 0), Vector2(1.15, 0.1), Vector2(1.2, 0.5), Vector2(1.2, 5.0), Vector2(1.15, 5.4), Vector2(0, 5.5)], 14)
	k.xf = keep
	k.paint(Color(0.20, 0.42, 0.62), Kit.METAL)
	for x in [0.4, -1.4, -3.2]:
		k.box(Vector3(x, 2.1, 0), Vector3(0.14, 2.5, 2.5), 0b110000)
	k.paint(Color(0.06, 0.06, 0.06), Kit.RUBBER)
	for x in [2.4, -1.6, -3.1]:
		for s in [-1.0, 1.0]:
			k.xf = Transform3D(Basis.IDENTITY if s > 0.0 else Basis(Vector3.UP, PI), Vector3(x, 0.55, s * 1.16))
			k.disc(0.56, 12, 0.0, false)
	k.xf = keep
	# nobody sits in it: there is only an aerial and a lamp
	k.paint(Color(0.1, 0.1, 0.1), Kit.METAL)
	k.beam(Vector3(2.0, 2.7, 0.7), Vector3(1.8, 5.2, 0.7), 0.05)
	k.box(Vector3(-0.2, 3.5, 0), Vector3(0.5, 0.5, 0.5), 0b111111)
	k.beam(Vector3(-0.2, 3.6, 0), Vector3(0.7, 4.1, 0), 0.22)
	k.paint(Color(0.30, 0.62, 1.0), Kit.BULB)
	k.box(Vector3(2.6, 2.85, 0), Vector3(0.36, 0.24, 1.1), 0b111111)
	k.paint(Color(1.0, 0.90, 0.70), Kit.BULB)
	for s in [-0.7, 0.7]:
		k.box(Vector3(3.57, 1.25, s), Vector3(0.06, 0.26, 0.36), 0b111111)
	var mi := MeshInstance3D.new()
	mi.mesh = k.mesh()
	mi.material_override = hub.look.set_mat
	truck.add_child(mi)
	lamp.light_color = Color(0.35, 0.62, 1.0)
	lamp.omni_range = 11.0
	lamp.light_energy = 0.8
	lamp.position = Vector3(2.6, 3.6, 0)
	truck.add_child(lamp)


# For a new night. The first is quiet, in the second the sprinklers are on, in the third the truck too.
func set_night(night: int) -> void:
	rain = night >= 2
	driving = night >= 3


func fresh() -> void:
	dry_at = Fire.NEVER
	flood_at = Fire.NEVER
	at = NODES[HOME]
	heading = 0.0
	route.clear()
	last = HOME
	tank = 1.0
	filling = false
	squirts = false
	trips = 0
	stopped = 0
	burns = 0.0
	hits = 0
	_t = 0.0
	_think = 0.0
	_show_truck()


func sprinkles(i: int, t: float) -> bool:
	return rain and t < dry_at and fposmod(t + i * 5.3, TURN) < RUNS


# How wet it is where you are, 0 to 1.
func wetness(p: Vector3) -> float:
	var w := 0.0
	for i in made.sprinklers.size():
		var s: Vector3 = made.sprinklers[i]
		if sprinkles(i, fire.now) and p.y < s.y + 3.5 and Vector2(p.x - s.x, p.z - s.z).length() < REACH:
			w = 0.7
	if squirts and p.distance_to(aim) < 5.0:
		w = 1.0
	if flooded(p) and p.y < 4.0:
		w = maxf(w, 0.6)
	return w


func _front(t: float) -> float:
	return minf((t - flood_at) * 9.0, 64.0)


func flooded(p: Vector3) -> bool:
	var a: float = fire.now - flood_at
	return a > 0.0 and a < 40.0 and absf(p.x) < 10.5 and p.z > -50.0 and p.z < -44.0 + _front(fire.now)


# The tower lies in the street, and all its water runs down Main Street.
func break_tower(_p: Vector3, _dir: Vector3) -> void:
	dry_at = fire.now
	flood_at = fire.now
	for i in 5:
		fire.burst(Vector3(-14 + i * 4.0, 1.0, -44 + i), 2.0, 4.0)


func step(dt: float) -> void:
	_t -= dt
	if driving:
		_drive(dt)
	if _t <= 0.0:
		_t += 0.2
		_wet()


# The hawk dives into the truck: it bursts into flames, loses its water and drives home to be put out.
func hit_truck() -> bool:
	if burns > 0.0:
		return false
	burns = 9.0
	hits += 1
	squirts = false
	filling = false
	tank = 0.0
	fire.burst(truck.position + Vector3.UP * 2.6, 1.6, 4.0)
	hub.ear.at("splash", truck.position, 0.8)
	return true


func aflame() -> float:
	return clampf(burns / 2.5, 0.0, 1.0)


# Where the truck burns.
func flames() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if burns > 0.0:
		for p: Vector3 in [Vector3(2.4, 2.2, 0.3), Vector3(0.6, 3.0, -0.5), Vector3(-1.4, 2.9, 0.5), Vector3(-3.0, 2.6, -0.2)]:
			out.append(truck.transform * p)
	return out


func _wet() -> void:
	for i in made.sprinklers.size():
		if sprinkles(i, fire.now):
			var s: Vector3 = made.sprinklers[i]
			for c in fire.around(s + Vector3.DOWN * 1.0, REACH - 1.5):
				# it takes a while to put a thing out, so a quick fire can still jump past
				if fire.state[c] == Fire.BURNING and fire.rng.randf() < 0.10:
					stopped += int(fire.quench(c, 4.0))
	var a: float = fire.now - flood_at
	if a > 0.0 and a < 8.0:
		var z := -44.0 + _front(fire.now)
		for x in [-7.0, 0.0, 7.0]:
			for c in fire.around(Vector3(x, 1.0, z - 4.0), 5.5):
				if fire.lo[c].y < 3.0:
					stopped += int(fire.quench(c, 22.0))


# ---------------------------------------------------------------- the truck

func _drive(dt: float) -> void:
	_think -= dt
	if burns > 0.0:
		burns -= dt
		if not filling:
			burns = maxf(burns, 0.5)  # only at home there is water for it
		# whatever it passes on its way may catch too
		if int(burns * 2.0) != int((burns + dt) * 2.0):
			fire.touch(truck.position + Vector3.UP * 2.0, 3.2, 0.3)
	if filling:
		tank = minf(tank + dt / FILLS, 1.0)
		squirts = false
		if tank >= 1.0:
			filling = false
		return
	if tank <= 0.0 and (route.is_empty() or route[-1] != HOME):
		squirts = false
		if last == HOME and route.is_empty():
			filling = true
			trips += 1
			return
		route = _way(last, HOME)
	if _think <= 0.0:
		_think = 0.8
		_look_round()
	if not route.is_empty() and not (squirts and tank > 0.0):
		var to: Vector2 = NODES[route[0]]
		var d := to - at
		var go := 10.5 * dt
		if d.length() <= go:
			at = to
			last = route[0]
			route.remove_at(0)
		else:
			at += d.normalized() * go
			heading = lerp_angle(heading, atan2(-d.y, d.x), minf(dt * 3.5, 1.0))
	if squirts:
		tank = maxf(tank - dt / TANK_LASTS, 0.0)
		var n := 0
		for c in fire.around(aim, 4.2):
			if fire.state[c] == Fire.BURNING and n < 2 and fire.rng.randf() < dt * 1.6:
				stopped += int(fire.quench(c, 6.0))
				n += 1
	_show_truck()


# The Phoenix is here, and there is nothing left to do for it.
func drive_home(dt: float) -> void:
	squirts = false
	burns = maxf(burns - dt, 0.0)
	if not driving:
		return
	if route.is_empty() or route[-1] != HOME:
		if last == HOME and route.is_empty():
			return
		route = _way(last, HOME)
	if route.is_empty():
		return
	var d: Vector2 = NODES[route[0]] - at
	if d.length() <= 10.5 * dt:
		last = route.pop_front()
	else:
		at += d.normalized() * 10.5 * dt
		heading = lerp_angle(heading, atan2(-d.y, d.x), minf(dt * 3.5, 1.0))
	_show_truck()


# Where does it burn most? Squirt at what is near, and drive to what is far.
func _look_round() -> void:
	squirts = false
	if tank <= 0.0:
		return
	var here := Vector3(at.x, 2.5, at.y)
	var near := {}
	var far := {}
	for c in fire.live:
		var p: Vector3 = fire.mid[c]
		if p.y > 16.0:
			continue
		var w: float = fire.power(c) * minf(fire.size[c], 6.0)
		var d := p.distance_to(here)
		var list: Dictionary = near if d < 21.0 else far
		var key := Vector3i(floori(p.x / 9.0), floori(p.y / 9.0), floori(p.z / 9.0)) if d < 21.0 else Vector3i(floori(p.x / 28.0), 0, floori(p.z / 28.0))
		var q: Array = list.get(key, [Vector3.ZERO, 0.0])
		q[0] += p * w
		q[1] += w
		list[key] = q
	var best: Array = []
	for key in near:
		if best.is_empty() or near[key][1] > best[1]:
			best = near[key]
	var worst: Array = []
	for key in far:
		if worst.is_empty() or far[key][1] > worst[1]:
			worst = far[key]
	# it does not stop for every little thing when there is a big fire further on
	if not best.is_empty() and best[1] > 1.5 and (worst.is_empty() or best[1] * 7.0 > worst[1]):
		aim = best[0] / best[1]
		squirts = true
		return
	best = worst
	if best.is_empty():
		return
	var goal: Vector3 = best[0] / best[1]
	var node := 0
	for i in NODES.size():
		if (NODES[i] as Vector2).distance_to(Vector2(goal.x, goal.z)) < (NODES[node] as Vector2).distance_to(Vector2(goal.x, goal.z)):
			node = i
	if route.is_empty() or route[-1] != node:
		var from := last if route.is_empty() else route[0]
		var way := _way(from, node)
		route = way if route.is_empty() else ([route[0]] as Array[int]) + way


# The shortest way over the roads.
func _way(from: int, to: int) -> Array[int]:
	var far := {from: 0.0}
	var back := {}
	var open_ := [from]
	while not open_.is_empty():
		var a: int = open_[0]
		for q in open_:
			if far[q] < far[a]:
				a = q
		open_.erase(a)
		if a == to:
			break
		for b in _roads[a]:
			var d: float = far[a] + (NODES[a] as Vector2).distance_to(NODES[b])
			if d < far.get(b, INF):
				far[b] = d
				back[b] = a
				if not open_.has(b):
					open_.append(b)
	var way: Array[int] = []
	var k := to
	while k != from and back.has(k):
		way.push_front(k)
		k = back[k]
	return way


func _show_truck() -> void:
	truck.transform = Transform3D(Basis(Vector3.UP, heading), Vector3(at.x, Set.height(at.x, at.y), at.y))


# ---------------------------------------------------------------- drawing it

# hush: the Phoenix is here, and the water runs dry too.
func draw(hush: float) -> void:
	var t: float = fire.now
	truck.visible = driving
	spray_mat.set_shader_parameter("raining", 1.0 if rain and hush < 0.05 else 0.0)
	spray_mat.set_shader_parameter("dry_at", dry_at)
	jet_mat.set_shader_parameter("raining", 1.0 if squirts and driving and hush < 0.05 else 0.0)
	jet_mat.set_shader_parameter("jet_from", truck.transform * Vector3(0.8, 4.1, 0))
	jet_mat.set_shader_parameter("jet_to", aim)
	var g: ShaderMaterial = hub.look.ground_mat
	var age := t - flood_at
	g.set_shader_parameter("flood", maxf(_front(t), 0.01) if age > 0.0 else 0.0)
	g.set_shader_parameter("flood_from", Vector4(0, -44, 0, 1))
	g.set_shader_parameter("shine", clampf(age * 2.0, 0.0, 1.0) * (1.0 - smoothstep(30.0, 60.0, age)) * (1.0 - hush) if age > 0.0 else 0.0)
