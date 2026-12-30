extends Node3D
## The firehawk. In Australia people tell of hawks that carry burning sticks to start new fires. When the
## swarm is big enough all its sparks pull together into one big hawk of flames. He flies like the hawk
## over the marsh, dives, and carries burning things over water and concrete, where the swarm cannot go.
## A part of the swarm flies behind him as a long tail of sparks. He is as big as you are: when he does
## not eat he gets smaller, and in the end he falls apart into the swarm again.

const Set := preload("res://lot_set.gd")
const Fire := preload("res://lot_fire.gd")
const Bird := preload("res://lot_bird.gd")
const Kit := preload("res://lot_kit.gd")
const Pilot := preload("res://pilot.gd")

const NEED := 2600.0  # so many sparks make a hawk
const LEAST := 1300.0  # and with fewer he falls apart
const FORMS := 2.0  # seconds from the swarm to the hawk
const PARTS := 1.3  # and back
const SEES := 30.0  # so near a thing he can carry begins to shine
const TAKES := 17.0  # and so near he can take it
const HUNGER := 0.026  # how much of him goes in a second when he does not eat

enum { HERE, HELD, FALLS, BURNS, GONE }


# The ground as the hawk over the marsh knows it.
class Ground:
	var limit := 221.0
	var ceiling := 150.0

	func height(x: float, z: float) -> float:
		return maxf(Set.height(x, z), Set.WATER)


class Thing:
	var what := 0  # a branch, a palm leaf, a letter
	var home := Transform3D.IDENTITY
	var cell := 0  # when this one has burned, it has burned with it
	var node: MeshInstance3D
	var state := HERE
	var at := Vector3.ZERO
	var v := Vector3.ZERO
	var spin := Vector3.ZERO
	var t := 0.0
	var back := 1.0  # how much of it the Phoenix has brought back
	var shine := 0.0


var hub: Node
var fire: RefCounted
var made: RefCounted
var bird: Node3D
var pilot := Pilot.new()
var ground := Ground.new()
var on := false  # you are the hawk
var morph := 0.0  # 0 swarm, 1 hawk
var form_t := 9.0
var ready_ := false  # the swarm is big enough
var ready_k := 0.0
var first_beat := false
var things: Array = []
var shining: Thing  # the one he could take
var held: Thing
var strikes := 0  # how often he dived into something
var flown := 0  # how often he let something go, for the test
var omen: MeshInstance3D
var omen_mat := ShaderMaterial.new()
var thing_mat := ShaderMaterial.new()
var torch_mat := ShaderMaterial.new()
var torches: MultiMesh
var bank := 0.0
var _flap := 0.0
var _rest := 0.0
var _look := 0.0
var _spark := 0.0
var _clock := 0.0
var _was_dive := false
var _torches_on := true
var rng := RandomNumberGenerator.new()


func build(main: Node) -> void:
	hub = main
	fire = main.fire
	made = main.made
	bird = Bird.new()
	add_child(bird)
	bird.build(Bird.HAWK)
	bird.form = 0.0
	bird.visible = false
	omen_mat.shader = preload("res://shaders/lot_omen.gdshader")
	omen_mat.render_priority = 6
	omen = MeshInstance3D.new()
	omen.mesh = QuadMesh.new()
	omen.material_override = omen_mat
	omen.custom_aabb = AABB(Vector3.ONE * -12.0, Vector3.ONE * 24.0)
	omen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(omen)
	torch_mat.shader = preload("res://shaders/lot_torch.gdshader")
	torch_mat.render_priority = 3
	torches = MultiMesh.new()
	torches.transform_format = MultiMesh.TRANSFORM_3D
	torches.use_custom_data = true
	torches.mesh = QuadMesh.new()
	torches.instance_count = 16
	hub.look._show(torches, torch_mat).name = "Torches"
	_make_things()
	fresh()


func fresh() -> void:
	on = false
	morph = 0.0
	form_t = 9.0
	ready_ = false
	ready_k = 0.0
	first_beat = false
	held = null
	shining = null
	strikes = 0
	flown = 0
	bank = 0.0
	_flap = 0.0
	_rest = 0.0
	_was_dive = false
	bird.form = 0.0
	bird.visible = false
	omen.visible = false
	rng.seed = 41
	for q: Thing in things:
		_put_home(q)


func _put_home(q: Thing) -> void:
	q.state = HERE
	q.back = 1.0
	q.t = 0.0
	q.v = Vector3.ZERO
	q.shine = 0.0
	q.at = q.home.origin
	q.node.transform = q.home
	q.node.visible = true
	q.node.set_instance_shader_parameter("burnt", 0.0)
	q.node.set_instance_shader_parameter("shine", 0.0)


# ---------------------------------------------------------------- what he can carry

func _make_things() -> void:
	thing_mat.shader = preload("res://shaders/lot_thing.gdshader")
	hub.look.mats.append(thing_mat)
	thing_mat.set_shader_parameter("cells", fire.tex)
	thing_mat.set_shader_parameter("movers", fire.move_tex)
	thing_mat.set_shader_parameter("glow_map", hub.look.glow_view.get_texture())
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var branch := _branch()
	var leaf := _palm_leaf()
	# branches on the ground beside whatever is made of wood
	var many := 0
	var last := Vector3.ZERO
	for i in range(1, fire.count):
		if fire.kind[i] != Fire.WOOD or fire.mover[i] > 0 or many >= 18:
			continue
		var p: Vector3 = fire.mid[i]
		if fire.lo[i].y > Set.height(p.x, p.z) + 0.6 or fire.size[i] > 5.0 or p.distance_to(last) < 26.0:
			continue
		last = p
		var a := r.randf() * TAU
		var at: Vector3 = p + Vector3(cos(a), 0, sin(a)) * (fire.size[i] * 0.5 + 1.4)
		if Set.surface(at.x, at.z) > 0 or Vector2(at.x, at.z).length() > Set.LIMIT - 16.0:
			continue
		at.y = Set.height(at.x, at.z) + 0.16
		_thing(0, branch, Transform3D(Basis(Vector3.UP, r.randf() * TAU), at), 0)
		many += 1
	# palm leaves: one on every other crown, and some that lie below
	for i in made.palms.size():
		var top: Vector3 = made.palms[i]
		var a := r.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		if i % 2 == 0:
			_thing(1, leaf, Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.35), top + out * 1.2 + Vector3.UP * 0.8), _nearest(top))
		elif i % 3 == 0:
			var p := Vector3(top.x, 0, top.z) + out * 3.4
			if Set.surface(p.x, p.z) == 0:
				p.y = Set.height(p.x, p.z) + 0.12
				_thing(1, leaf, Transform3D(Basis(Vector3.UP, -a), p), 0)
	# letters that stand on the houses, a little loose
	var words := "WOWOPENDINERSTARMOONFILM"
	var n := 0
	for m: Fire.Mover in made.fronts:
		n += 1
		if n % 2 == 1 or n / 2 > words.length():
			continue
		var top := m.pivot
		var c := 0
		for i in m.cells:
			if fire.hi[i].y > top.y and Vector2(fire.mid[i].x - m.pivot.x, fire.mid[i].z - m.pivot.z).length() < 5.0:
				top.y = fire.hi[i].y
				c = i
		top.x = fire.mid[c].x if c > 0 else top.x
		top.z = fire.mid[c].z if c > 0 else top.z
		# it looks the way the house looks: to the street
		var face := m.dir if absf(top.x) > 18.0 else Vector3(-signf(top.x), 0, 0)
		var yaw := atan2(face.x, face.z)
		_thing(2, _letter(words[n / 2 - 1], [Color(1.0, 0.24, 0.14), Color(0.98, 0.72, 0.20), Color(0.24, 0.66, 0.78), Color(0.90, 0.88, 0.80)][n % 4]), Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, r.randf_range(-0.14, 0.14)), top + Vector3.UP * 0.05), c)


func _nearest(p: Vector3) -> int:
	var best := 0
	for i in fire.around(p, 3.0):
		if best == 0 or fire.mid[i].distance_to(p) < fire.mid[best].distance_to(p):
			best = i
	return best


func _thing(what: int, mesh: Mesh, home: Transform3D, cell: int) -> void:
	var q := Thing.new()
	q.what = what
	q.home = home
	q.cell = cell
	q.node = MeshInstance3D.new()
	q.node.mesh = mesh
	q.node.material_override = thing_mat
	q.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.node.visibility_range_end = 150.0
	add_child(q.node)
	things.append(q)


func _kit() -> RefCounted:
	var k := Kit.new()
	k.fire = fire
	return k


func _branch() -> Mesh:
	var k := _kit()
	k.paint(Color(0.42, 0.29, 0.18), Kit.BEAM)
	k.tube([Vector3(-1.3, 0, 0), Vector3(-0.6, 0.10, 0.10), Vector3(0.2, 0.05, -0.04), Vector3(1.0, 0.16, 0.08), Vector3(1.5, 0.12, 0.16)], 0.085, 6, 0.030)
	k.tube([Vector3(-0.4, 0.09, 0.08), Vector3(0.0, 0.32, 0.42), Vector3(0.35, 0.42, 0.75)], 0.050, 5, 0.016)
	k.tube([Vector3(0.5, 0.09, 0.0), Vector3(0.95, 0.30, -0.40), Vector3(1.25, 0.34, -0.72)], 0.044, 5, 0.014)
	k.tube([Vector3(0.0, 0.32, 0.42), Vector3(0.10, 0.56, 0.52)], 0.030, 4, 0.012)
	k.paint(Color(0.50, 0.34, 0.14), Kit.LEAF)
	for q: Vector3 in [Vector3(1.5, 0.12, 0.16), Vector3(0.35, 0.42, 0.75), Vector3(1.25, 0.34, -0.72), Vector3(0.10, 0.56, 0.52), Vector3(1.0, 0.16, 0.08)]:
		for s in [-1.0, 1.0]:
			var a := q
			var b := q + Vector3(0.24, 0.10 * s, 0.20 * s)
			var w := Vector3(-0.06, 0.05, 0.07)
			k.quad(a, a.lerp(b, 0.5) - w, b, a.lerp(b, 0.5) + w, Vector2(0.3, 0.3))
			k.quad(a, a.lerp(b, 0.5) + w, b, a.lerp(b, 0.5) - w, Vector2(0.3, 0.3))
	return k.mesh()


func _palm_leaf() -> Mesh:
	var k := _kit()
	k.paint(Color(0.40, 0.33, 0.16), Kit.LEAF)
	var bow := func(u: float) -> Vector3: return Vector3(-1.5 + 3.1 * u, 0.55 * u * (1.2 - u), 0)
	k.tube([bow.call(0.0), bow.call(0.35), bow.call(0.7), bow.call(1.0)], 0.045, 5, 0.012)
	k.paint(Color(0.34, 0.46, 0.18), Kit.LEAF)
	for i in 15:
		var u := 0.14 + 0.85 * i / 14.0
		var a: Vector3 = bow.call(u)
		var long := 0.95 * sin(PI * (0.18 + 0.78 * u))
		for s in [-1.0, 1.0]:
			var b := a + Vector3(0.42 * long + 0.10, -0.30 * long, s * long)
			var w := Vector3(0.09, 0.0, 0.0)
			k.quad(a - w * 0.5, a.lerp(b, 0.45) - w, b, a.lerp(b, 0.45) + w, Vector2(0.4, 0.8))
			k.quad(a - w * 0.5, a.lerp(b, 0.45) + w, b, a.lerp(b, 0.45) - w, Vector2(0.4, 0.8))
	return k.mesh()


func _letter(sign_: String, ink: Color) -> Mesh:
	var k := _kit()
	k.paint(ink, Kit.PLANK, 0.55)
	# sawn out of a thick board, with a small foot under it
	var tall := 1.8
	for line: Array in Kit.strokes(sign_, tall):
		for i in line.size() - 1:
			var a: Vector3 = line[i]
			var b: Vector3 = line[i + 1]
			var d := (b - a).normalized()
			k.xf = Transform3D(Basis(d, Vector3(-d.y, d.x, 0), Vector3.BACK), (a + b) * 0.5 + Vector3(-tall / 3.0, 0.18, 0))
			k.box(Vector3.ZERO, Vector3(a.distance_to(b) + 0.34, 0.36, 0.20), 0b111111)
	k.xf = Transform3D.IDENTITY
	k.paint(Color(0.50, 0.38, 0.26), Kit.PLANK)
	k.box(Vector3(0, 0.04, 0), Vector3(1.3, 0.10, 0.5), 0b111111)
	return k.mesh()


# ---------------------------------------------------------------- from the swarm to the hawk and back

func toggle() -> void:
	if hub.act != hub.PLAY or form_t < 0.6:
		return
	if on:
		fall_apart()
	elif ready_:
		become()


func become() -> void:
	on = true
	form_t = 0.0
	first_beat = false
	_was_dive = false
	pilot.mode = Pilot.NONE
	pilot.start(Pilot.HAWK, hub.pos, hub.vel if Vector2(hub.vel.x, hub.vel.z).length() > 1.0 else hub.forward() * 8.0)
	pilot.yaw = hub.yaw
	pilot.pitch = clampf(hub.pitch, -0.4, 0.4)
	pilot.speed = maxf(hub.speed, 9.0)
	hub.breath = -1.0
	hub.ear.at("gather", hub.pos, 0.8)
	hub.tell()


func fall_apart() -> void:
	if not on:
		return
	on = false
	form_t = 0.0
	let_go()
	hub.speed = minf(pilot.speed, 16.0)
	hub.ear.at("exhale", hub.pos, 0.45, 1.2)
	hub.tell()


# How far he is: 0 only sparks, 1 all hawk.
func _become(dt: float) -> void:
	form_t += dt
	morph = move_toward(morph, 1.0 if on else 0.0, dt / (FORMS if on else PARTS))
	bird.form = smoothstep(0.30, 0.88, morph) if on else smoothstep(0.05, 0.95, morph)
	if on and not first_beat and morph > 0.80:
		# the first beat of his wings throws embers
		first_beat = true
		_flap = PI * 0.5
		for i in 3:
			fire.burst(hub.pos + Basis(Vector3.UP, hub.yaw) * Vector3((i - 1) * 2.6, -0.4, 0.6), 0.6)
		hub.ear.at("beat", hub.pos, 0.9)
		hub.ear.at("hawk", hub.pos, 0.55)


# How big he is: as big as the swarm is, but never small.
func span() -> float:
	return lerpf(2.7, 4.3, smoothstep(LEAST, 11000.0, hub.size))


# ---------------------------------------------------------------- flying

func fly(dt: float) -> void:
	var a: Dictionary = hub._asked(dt)
	var s: Vector2 = a.get("steer", Vector2.ZERO)
	var dive: bool = (a.get("breath", false) or hub.clicking()) and morph > 0.9
	pilot.sense = hub.m.steer_factor()
	pilot.step(dt, s, a.get("faster", 0.0), a.get("slower", 0.0), false, dive, ground)
	if dive and not _was_dive:
		hub.ear.at("dive", hub.pos, 0.6)
		if rng.randf() < 0.45:
			hub.ear.at("hawk", hub.pos, 0.45)
	_was_dive = dive
	hub.pos = pilot.pos
	hub.vel = pilot.vel
	hub.yaw = pilot.yaw
	hub.pitch = pilot.pitch
	hub.speed = pilot.speed
	hub.turn_v = pilot.turn_vel
	bird.gaze = bird.gaze.lerp(Vector2(clampf(pilot.turn_vel * 0.8, -0.7, 0.7), clampf(s.y * 0.3, -0.4, 0.3)), minf(dt * 5.0, 1.0))
	_strike(dt)
	if hub.size < LEAST and form_t > FORMS:
		fall_apart()


# When he dives into something, it bursts into flames.
func _strike(dt: float) -> void:
	_rest -= dt
	if _rest > 0.0 or not (pilot.dive_t > 0.0 or pilot.speed > 31.0):
		return
	var p: Vector3 = pilot.pos + pilot.forward() * 1.2
	if hub.water.driving and p.distance_to(hub.water.truck.position + Vector3.UP * 2.0) < 6.0:
		if hub.water.hit_truck():
			_rest = 1.2
			_bang(p)
			return
	var hit := false
	for c in fire.around(p, 2.3):
		if fire.state[c] == Fire.WHOLE or fire.state[c] == Fire.WET:
			hit = true
			break
	if not hit:
		return
	_rest = 0.45
	for c in fire.around(p, 5.2):
		if fire.state[c] == Fire.WET:
			fire.wet[c] = fire.now  # no water holds him off
		fire.light(c, p)
	# whatever holds a thing up burns all at once: all the legs of the water tower
	for m: Fire.Mover in fire.movers:
		if m.at >= Fire.NEVER and not m.legs.is_empty() and Array(m.legs).any(func(c: int) -> bool: return fire.state[c] == Fire.BURNING and fire.on[c] >= fire.now - 0.05 and fire.lo[c].distance_to(p) < 12.0):
			for c in m.legs:
				fire.light(c, p)
	_bang(p)


func _bang(p: Vector3) -> void:
	strikes += 1
	fire.burst(p, 1.5)
	fire.burst(p + Vector3.UP, 0.8)
	hub.ear.at("strike", p, 0.8)


# ---------------------------------------------------------------- his claws

func _there(q: Thing) -> bool:
	return q.state == HERE and q.back >= 1.0 and _stands(q)


# Has what it lies on neither burned nor fallen?
func _stands(q: Thing) -> bool:
	if q.cell == 0:
		return true
	var s: int = fire.state[q.cell]
	var m: int = fire.mover[q.cell]
	return (s == Fire.WHOLE or s == Fire.WET) and (m == 0 or fire.movers[m - 1].at >= Fire.NEVER)


# One key takes what shines, and the same key lets it go.
func grab() -> void:
	if hub.act != hub.PLAY or not on or morph < 0.8:
		return
	if held:
		let_go()
	elif shining and shining.at.distance_to(hub.pos) < SEES:
		held = shining
		shining = null
		held.state = HELD
		held.t = 0.0
		hub.ear.at("take", hub.pos, 0.7)


func let_go() -> void:
	if not held:
		return
	held.state = FALLS
	held.t = 0.0
	held.at = held.node.position
	held.v = hub.vel * 0.55 + Vector3.DOWN * 1.5
	held.spin = Vector3(rng.randf_range(-2, 2), rng.randf_range(-2, 2), rng.randf_range(-3, 3))
	flown += 1
	held = null
	hub.ear.at("take", hub.pos, 0.45, 0.75)


func _claws() -> Vector3:
	return hub.pos + bird.transform.basis * Vector3(0, -0.30, 0.02)


func _carry(dt: float) -> void:
	_look -= dt
	if _look <= 0.0:
		_look = 0.12
		shining = null
		if on and not held and morph > 0.8:
			var best := SEES
			for q: Thing in things:
				if not _there(q):
					continue
				var d: Vector3 = q.at - hub.pos
				# what lies ahead counts more than what lies behind
				var far := d.length() * (1.0 - 0.25 * d.normalized().dot(hub.forward()))
				if far < best:
					best = far
					shining = q
	_spark -= dt
	for q: Thing in things:
		match q.state:
			HERE:
				if q.cell > 0 and _look == 0.12:
					q.node.visible = _stands(q)
			HELD:
				q.t += dt
				var to := _claws()
				q.at = q.at.lerp(to, smoothstep(0.0, 1.0, clampf(q.t / 0.35, 0.0, 1.0))) if q.t < 0.35 else to
				var b := Basis(Vector3.UP, hub.yaw) * Basis(Vector3.RIGHT, hub.pitch * 0.6) * Basis(Vector3.BACK, bank * 0.7)
				if q.what < 2:
					b = b * Basis(Vector3.UP, 0.5)
				q.node.transform = Transform3D(b, q.at - (b * Vector3(0, 0.9, 0) if q.what == 2 else Vector3.ZERO))
				if _spark <= 0.0:
					fire.burst(q.at, 0.13)
				# it burns, and it does not burn up while he holds it
				q.node.set_instance_shader_parameter("burnt", minf(q.t * 0.4, 0.55))
			FALLS:
				q.t += dt
				q.v.y -= 11.0 * dt
				q.v *= 1.0 - 0.35 * dt
				q.v += fire.wind * 0.1 * dt
				q.at += q.v * dt
				q.node.transform = Transform3D(q.node.basis.orthonormalized() * Basis.from_euler(q.spin * dt), q.at)
				if _spark <= 0.0:
					fire.burst(q.at, 0.16)
				var low := Set.height(q.at.x, q.at.z)
				if Set.surface(q.at.x, q.at.z) == 1 and q.at.y < Set.WATER + 0.1:
					hub.ear.at("steam", q.at, 0.6)
					q.state = GONE
					q.node.visible = false
				elif q.at.y < low + 0.25:
					q.at.y = low + 0.25
					_lands(q)
				elif q.t > 0.12:
					for c in fire.around(q.at, 0.7):
						if fire.state[c] == Fire.WHOLE:
							_lands(q)
							break
			BURNS:
				q.t += dt
				q.node.set_instance_shader_parameter("burnt", clampf(0.55 + q.t * 0.05, 0.0, 1.0))
				if int(q.t * 3.0) != int((q.t - dt) * 3.0) and q.t < 9.0:
					fire.touch(q.at, 4.4, 0.45)
				if q.t > 11.0:
					q.state = GONE
					q.node.visible = false
		if q == shining or q.shine > 0.0:
			q.shine = move_toward(q.shine, 1.0 if q == shining else 0.0, dt * 3.0)
			q.node.set_instance_shader_parameter("shine", q.shine)
	if _spark <= 0.0:
		_spark = 0.22


# Where it lands, a new fire starts.
func _lands(q: Thing) -> void:
	q.state = BURNS
	q.t = 0.0
	fire.burst(q.at, 0.8)
	hub.ear.at("strike", q.at, 0.45, 1.25)
	for c in fire.around(q.at, 3.6):
		fire.warm(c, 2.6, q.at)


# The Phoenix brings these back too.
func mend(p: Vector3, reach: float, all: bool, dt: float) -> void:
	for q: Thing in things:
		if q.state == HERE:
			if q.back < 1.0:
				q.back = minf(q.back + dt * 0.7, 1.0)
				q.node.transform = q.home.scaled_local(Vector3.ONE * maxf(smoothstep(0.0, 1.0, q.back), 0.01)) if q.back < 1.0 else q.home
			q.node.visible = _stands(q)
		elif all or q.home.origin.distance_to(p) < reach:
			_put_home(q)
			q.back = 0.0


# ---------------------------------------------------------------- every frame

func step(dt: float) -> void:
	_become(dt)
	var was := ready_
	ready_ = not on and hub.act == hub.PLAY and (hub.size >= NEED or ready_ and hub.size > NEED * 0.85)
	if ready_ and not was:
		hub.ear.at("ready", hub.pos, 0.6)
	_carry(dt)


func draw(dt: float) -> void:
	_clock += dt
	var calm := 1.0 if hub.still() else 0.0
	ready_k = move_toward(ready_k, 1.0 if ready_ and form_t > PARTS else 0.0, dt * 0.9)
	omen.visible = ready_k > 0.01
	if omen.visible:
		omen.position = hub.pos + Vector3.UP * 0.5
		omen_mat.set_shader_parameter("size", lerpf(5.0, 9.0, pow(hub.big(), 0.5)))
		omen_mat.set_shader_parameter("clock", hub.look.flick)
		omen_mat.set_shader_parameter("strength", ready_k * (0.72 + 0.28 * sin(_clock * (1.5 if calm else 2.6))))
	if morph > 0.0:
		var s := span()
		var diving := pilot.dive_t > 0.0 and on
		bird.fold = lerpf(bird.fold, 0.80 if diving else (0.22 * smoothstep(20.0, 32.0, pilot.speed) if on else 0.0), minf(dt * 5.0, 1.0))
		var effort := clampf(0.25 + pilot.flap * 0.9 + maxf(-pilot.pitch * -1.0, 0.0) * 0.8, 0.0, 1.0)
		var glide := smoothstep(-0.2, 0.5, sin(_clock * 0.9) + effort * 1.6 - 0.4)
		bird.amp = lerpf(bird.amp, (1.0 - bird.fold) * lerpf(0.08, 0.95, glide) if form_t > FORMS * 0.8 or not on else 1.0, minf(dt * 3.0, 1.0))
		var was := _flap
		_flap += dt * TAU * lerpf(1.35, 2.1, effort) * (0.75 if calm else 1.0)
		if on and bird.amp > 0.35 and floorf((was - 1.6) / TAU) != floorf((_flap - 1.6) / TAU):
			hub.ear.at("beat", hub.pos, 0.20 + 0.30 * bird.amp)
		bird.beat = _flap
		bird.claw = lerpf(bird.claw, 1.0 if held or shining and shining.at.distance_to(hub.pos) < TAKES * 0.7 else 0.0, minf(dt * 5.0, 1.0))
		bird.spread = lerpf(bird.spread, 0.25 + 0.5 * absf(pilot.turn_vel) + 0.4 * float(pilot.speed < 13.0), minf(dt * 4.0, 1.0))
		bank = lerpf(bank, clampf(pilot.turn_vel * maxf(pilot.speed, 12.0) * 0.050, -1.15, 1.15), minf(dt * 5.0, 1.0))
		bird.bank = bank
		bird.tail_pitch = lerpf(bird.tail_pitch, clampf(-pilot.pitch * 0.3, -0.3, 0.3), minf(dt * 4.0, 1.0))
		var b := Basis(Vector3.UP, hub.yaw) * Basis(Vector3.RIGHT, hub.pitch * (1.0 if on else 0.6)) * Basis(Vector3.BACK, bank)
		bird.transform = Transform3D(b.scaled(Vector3.ONE * s), hub.pos)
		bird.show_it(hub.look.flick, -hub.vel * 0.075 + Vector3.UP * 0.7, calm)
	else:
		bird.form = 0.0
		bird.visible = false
	_burning_things()


func _burning_things() -> void:
	var any: bool = held != null or hub.water.aflame() > 0.0 or things.any(func(q: Thing) -> bool: return q.state in [FALLS, BURNS])
	if not any and not _torches_on:
		return
	_torches_on = any
	var rows := PackedFloat32Array()
	for q: Thing in things:
		if q.state in [HELD, FALLS, BURNS] and rows.size() < 12 * 16:
			var k := minf(q.t * 2.5, 1.0) if q.state == HELD else (1.0 if q.state == FALLS else clampf((11.0 - q.t) / 4.0, 0.0, 1.0))
			for i in 2:
				rows.append_array(hub.look._row(q.at + (hub.vel * -0.012 if q.state == HELD else Vector3.ZERO), k * (1.0 - 0.3 * i), 0.31 * i + 0.17 * q.what, 1.7 if q.state != BURNS else 2.4, 0.0))
	for at: Vector3 in hub.water.flames():
		if rows.size() < 16 * 16:
			rows.append_array(hub.look._row(at, hub.water.aflame(), rows.size() * 0.013, 3.0, 0.0))
	while rows.size() < 16 * 16:
		rows.append_array(hub.look._row(Vector3(0, -900, 0), 0.0, 0.0, 0.0, 0.0))
	torches.buffer = rows
	torch_mat.set_shader_parameter("clock", hub.look.flick)
	torch_mat.set_shader_parameter("quiet", 1.0 if hub.still() else 0.0)
	var v: Vector3 = hub.vel if held else Vector3.ZERO
	torch_mat.set_shader_parameter("lean", -v * 0.030)


# Places on him in the world, for the sparks that become his feathers.
func shape(n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var t := Transform3D((Basis(Vector3.UP, hub.yaw) * Basis(Vector3.RIGHT, hub.pitch)).scaled(Vector3.ONE * span()), hub.pos)
	for i in n:
		out.append(t * (bird.points[(i * 37) % bird.points.size()] as Vector3))
	return out
