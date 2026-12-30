extends Node
## Backlot 9: a film set of a whole city, on the last night, and you are the fire. This file keeps the
## place: it builds it the first time you come, flies you, feeds you, and turns the film back.
## The other places never call into this file; everything it changes about the world is put back when
## you leave.

const Set := preload("res://lot_set.gd")
const Look := preload("res://lot_look.gd")
const Fire := preload("res://lot_fire.gd")
const Swarm := preload("res://lot_swarm.gd")
const Edge := preload("res://edge.gd")
const Falls := preload("res://lot_falls.gd")
const Water := preload("res://lot_water.gd")
const Magic := preload("res://lot_magic.gd")
const Ear := preload("res://lot_sound.gd")
const Far := preload("res://lot_far.gd")
const NAME := "Backlot 9"
const LABELS := {"golden hour": "deep blue night", "blue dusk": "last light", "storm coming": "warm haze", "first snow": "all the stars"}
const BASE := {
	"zenith": Color(0.020, 0.036, 0.105), "mid": Color(0.050, 0.082, 0.190), "horizon": Color(0.135, 0.150, 0.270),
	"sun": Color(0.52, 0.64, 1.0), "cloud_lit": Color(0.14, 0.17, 0.28), "cloud_dark": Color(0.035, 0.045, 0.085),
	"cover": 0.22, "elev": 38.0, "az": 210.0, "glow": 0.10, "fog": 0.0011, "deep": Color(0.02, 0.03, 0.05),
	"light": 0.16, "wind": 0.2, "snow": false, "storm": false, "bird": Color(0.01, 0.01, 0.014), "stars": 0.85, "fill": 0.62,
}
const MOODS := {
	"golden hour": {},
	"blue dusk": {"zenith": Color(0.035, 0.045, 0.14), "mid": Color(0.15, 0.10, 0.22), "horizon": Color(0.52, 0.24, 0.20), "cover": 0.34, "cloud_lit": Color(0.40, 0.20, 0.24),
		"sun": Color(0.72, 0.62, 0.92), "stars": 0.45, "fill": 0.70},
	"storm coming": {"zenith": Color(0.045, 0.040, 0.075), "mid": Color(0.12, 0.09, 0.12), "horizon": Color(0.30, 0.19, 0.15), "cover": 0.45, "cloud_lit": Color(0.24, 0.16, 0.16),
		"fog": 0.0020, "stars": 0.35, "sun": Color(0.80, 0.66, 0.60), "fill": 0.66},
	"first snow": {"zenith": Color(0.008, 0.014, 0.050), "mid": Color(0.020, 0.034, 0.095), "horizon": Color(0.060, 0.075, 0.150), "cover": 0.0, "stars": 1.4, "light": 0.10, "fill": 0.52, "fog": 0.0008},
}

const HINT := "A and D turn, W and S climb or dive.   Shift faster, Ctrl stays and burns harder.   Space: the big breath.   Z rewinds.   Right drag looks around.   Esc to stop."
const PAD := "Left stick steers, right stick looks around.   RT faster, LT stays and burns harder.   A: the big breath.   Left on the D-pad rewinds.   B to stop."
const SPARKS := 13000.0  # how many sparks you are when you are as big as you can be
const TAKES := ["just burn", "take one", "take two", "take three"]
const START := Vector3(3.4, 4.6, 100.6)
const LIMIT := Set.LIMIT - 5.0
const HIGH := 165.0
const FILM := [0.0, 240.0, 300.0, 330.0]  # seconds of film in the camera for each take
const BACK := 10.0  # the whole city un-burns in this many seconds
enum { WATCH, PLAY, CLAP, SHOT, LAST, REWIND }

var m: Node3D
var here := false
var built := false
var made: RefCounted
var fire: RefCounted
var look: Node3D
var swarm: RefCounted
var falls: RefCounted
var water: Node3D
var magic: Node3D
var ear: Node
var hud: Control
var root := Node3D.new()
var _kept := {}

# the film
var act := WATCH
var act_t := 0.0
var take := 1  # nought is "just burn"
var next_take := 1
var best := 0.0
var best_take := [0.0, 0.0, 0.0, 0.0]
var secrets := {}  # every one that was ever found
var end_t := 0.0  # how long the film got
var moment := 0.0  # when it was at its best
var moment_at := Vector3.ZERO
var reel := PackedVector3Array()  # where you were, ten times a second
var reel_size := PackedFloat32Array()
var thrill := PackedFloat32Array()  # how much happened in each second
var thrill_at := PackedVector3Array()
var rewinds := 0
var still_after := 0.0

# you
var playing := false
var pos := START
var yaw := 0.0
var pitch := 0.0
var speed := 0.0
var vel := Vector3.ZERO
var turn_v := 0.0
var steer := Vector2.ZERO
var size := 1.0  # how many sparks you are, 1 to SPARKS
var food := 0.0
var lift := 0.0
var wet := 0.0
var breath := -1.0  # the big breath: seconds since it began
var breath_rest := 0.0
var ring: Array = []  # what the ring still has to reach: [distance, cell]
var ring_r := 0.0
var ring_most := 0.0
var ring_at := Vector3.ZERO
var ring_t := -1.0
var colour_t := 0.0  # you still have the colour of what you ate
var colour := 0
var edge := Edge.new()
var ride := {}  # the self test can fly by itself with this
var zoom := 1.0
var cam_fwd := Vector3.FORWARD
var film_yaw := 0.0

# the wind from the desert
var wind_dir := 0.6
var wind_goal := 0.6
var wind_k := 3.0
var wind_goal_k := 3.0
var _wind_t := 8.0

var me: Node3D
var me_mat := ShaderMaterial.new()
var me_light: OmniLight3D
var ring_mesh: MeshInstance3D
var ring_mat := ShaderMaterial.new()
var far_mat := ShaderMaterial.new()
var _tick := 0.0
var _count_t := 0.0
var _flock_t := 0.0
var _reel_t := 0.0
var _brand_t := 0.0
var _grow_from: Array[Vector3] = []
var _said := {}
var _low := 0.0


func label(key: String) -> String:
	return LABELS.get(key, key)


func palette(key: String) -> Dictionary:
	var p: Dictionary = BASE.duplicate()
	p.merge(MOODS[key], true)
	return p


func still() -> bool:
	return m.calm.less_motion


# You are the fire, or the film is running: either way the bird's keys and the wind belong to it.
func busy() -> bool:
	return here and act != WATCH


func presence() -> String:
	return "playing as the fire" if act != WATCH else "watching the last night"


func build(main: Node3D) -> void:
	m = main
	root.name = "Backlot9"
	root.visible = false
	m.add_child(root)


# The set is built the first time you come, so the game does not start any slower.
func _make() -> void:
	built = true
	made = Set.new()
	made.build()
	fire = made.fire
	look = Look.new()
	root.add_child(look)
	look.build(made)
	Far.build(root, far_mat)
	swarm = Swarm.new()
	swarm.build(root)
	falls = Falls.new()
	falls.build(self)
	water = Water.new()
	root.add_child(water)
	water.build(self)
	magic = Magic.new()
	root.add_child(magic)
	magic.build(self)
	ear = Ear.new()
	add_child(ear)
	ear.build(self)
	_build_me()


func _build_me() -> void:
	me = Node3D.new()
	me_light = OmniLight3D.new()
	ring_mesh = MeshInstance3D.new()
	me_mat.shader = preload("res://shaders/lot_me.gdshader")
	me_mat.render_priority = 6
	var q := MeshInstance3D.new()
	q.mesh = QuadMesh.new()
	q.material_override = me_mat
	q.custom_aabb = AABB(Vector3.ONE * -8.0, Vector3.ONE * 16.0)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	me.add_child(q)
	me_light.light_color = Color(1.0, 0.52, 0.20)
	me_light.shadow_enabled = true
	me_light.shadow_blur = 1.4
	me_light.shadow_bias = 0.10
	me_light.shadow_normal_bias = 1.2
	me_light.omni_attenuation = 1.2
	me_light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	me.add_child(me_light)
	root.add_child(me)
	ring_mat.shader = preload("res://shaders/lot_ring.gdshader")
	ring_mat.render_priority = 5
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	ring_mesh.mesh = pm
	ring_mesh.material_override = ring_mat
	ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring_mesh.visible = false
	root.add_child(ring_mesh)


# ---------------------------------------------------------------- arriving and leaving

func enter(yes: bool) -> void:
	if yes == here:
		return
	if yes and not built:
		_make()
	here = yes
	root.visible = yes
	look.enter(yes)
	var env: Environment = m.env
	if yes:
		for key in ["ambient_light_sky_contribution", "ambient_light_color", "ambient_light_energy", "tonemap_exposure", "glow_intensity", "glow_bloom", "glow_hdr_threshold",
				"fog_aerial_perspective", "fog_sun_scatter", "fog_sky_affect", "adjustment_saturation", "adjustment_contrast"]:
			_kept[key] = env.get(key)
		_kept["ev"] = m.ev
		_kept["phase_t"] = m.phase_t
		_kept["yaw"] = m.yaw
		_kept["cam_h"] = m.cam_h
		_kept["dist"] = m.dist
		_kept["hush"] = m.sound.hush
		_kept["flock"] = m.flock_inst.visible
		env.ambient_light_sky_contribution = 0.7
		env.ambient_light_color = Color(0.32, 0.40, 0.72)
		env.tonemap_exposure = 1.0
		env.glow_intensity = 0.55
		env.glow_bloom = 0.03
		env.glow_hdr_threshold = 1.0
		env.fog_aerial_perspective = 0.6
		env.fog_sun_scatter = 0.0
		env.fog_sky_affect = 0.0
		env.adjustment_saturation = 1.06
		env.adjustment_contrast = 1.05
		m.sun.shadow_enabled = false
		m.sound.hush = true
		m.sound.whoosh = 0.0
		m.sound.chatter = 0.0
		m.sound.gust = 0.0
		# no birds here tonight: nobody at all is on the set
		m.flock_inst.visible = false
		for hawk in m.watching_hawks:
			hawk.visible = false
		take = 1
		next_take = 1
		_clean()
		act = WATCH
		act_t = 0.0
		film_yaw = 0.5
		m._say("the last night on the lot.   %s to be the fire" % ("Start, then take one," if m.pad_active else "Press 1"), 1.2)
	else:
		stop()
		_clean()  # nothing goes on burning when you are somewhere else
		for key in _kept:
			if key in env:
				env.set(key, _kept[key])
		m.ev = _kept.ev
		m.phase_t = _kept.phase_t
		m.yaw = _kept.yaw
		m.cam_h = _kept.cam_h
		m.dist = _kept.dist
		m.sound.hush = _kept.hush
		m.flock_inst.visible = _kept.flock
		for hawk in m.watching_hawks:
			hawk.visible = m.pilot.mode != m.Pilot.HAWK
	ear.enter(yes)


# The whole set as good as new, and the film empty.
func _clean() -> void:
	fire.fresh()
	look.fresh()
	falls.fresh()
	water.fresh()
	magic.fresh()
	water.set_take(take)
	reel = PackedVector3Array()
	reel_size = PackedFloat32Array()
	thrill = PackedFloat32Array()
	thrill_at = PackedVector3Array()
	moment = 0.0
	end_t = 0.0
	still_after = 0.0
	size = 1.0
	food = 0.0
	lift = 0.0
	wet = 0.0
	breath = -1.0
	breath_rest = 0.0
	ring.clear()
	ring_t = -1.0
	colour_t = 0.0
	pos = START
	yaw = 0.0
	pitch = 0.0
	speed = 2.0
	turn_v = 0.0
	steer = Vector2.ZERO
	vel = Vector3.ZERO
	wind_dir = 0.75
	wind_goal = 0.75
	wind_k = 2.6
	wind_goal_k = 2.6
	_wind_t = 9.0
	_tick = 0.0
	_count_t = 0.0
	_flock_t = 0.0
	_reel_t = 0.0
	_brand_t = 0.0
	swarm.place(pos, Vector3.ZERO)
	fire.wind = Vector3(cos(wind_dir), 0, sin(wind_dir)) * wind_k


# ---------------------------------------------------------------- takes

# which: 1 to 3 for the takes, 0 for just burning. If something has burned, the film runs back first.
func play(which := -1) -> void:
	if not here:
		return
	if m.menu.visible:
		m.toggle_menu()
	if which < 0:
		which = take
	next_take = which
	if act == PLAY and which == take and fire.film.is_empty():
		return
	if act in [WATCH, PLAY, CLAP, SHOT, LAST] and not fire.film.is_empty():
		_roll_back()
		return
	if act == REWIND:
		return  # it is already on its way back
	_begin()


func _begin() -> void:
	take = next_take
	_clean()
	act = PLAY
	act_t = 0.0
	playing = true
	zoom = 1.0
	m.look_yaw = 0.0
	m.look_pitch = 0.0
	cam_fwd = forward()
	ear.begin()
	_low = 0.0
	if hud:
		hud.slate(take)
	m.show_ride_hint()
	var words := ["just burn. No water, no hurry", "take one.   One spark, and a quiet night", "take two.   More wind, and the sprinklers are on", "take three.   Everything, and a wild wind"]
	m._say(words[take], 0.8)


# Esc: you let go of the fire and only watch. It goes on burning.
func stop() -> void:
	if act == WATCH:
		return
	if act in [CLAP, SHOT, LAST]:
		fire.seek(end_t)
	if act == REWIND or fire.film.is_empty():
		_clean()
	act = WATCH
	act_t = 0.0
	playing = false
	ring_t = -1.0
	ring.clear()
	var off: Vector3 = m.cam.global_position
	film_yaw = atan2(off.x, off.z)
	m.end_ride_hint()


# Z, left on the D-pad, or the button in the menu.
func rewind() -> void:
	if not here or act == REWIND:
		return
	if m.menu.visible:
		m.toggle_menu()
	if fire.film.is_empty() and act != PLAY:
		return
	if act in [CLAP, SHOT, LAST]:
		pass  # on to the next take, only without the rest of the show
	else:
		next_take = take
	_roll_back()


# Space or A while the film is shown: straight on to the way back.
func skip() -> void:
	if here and not m.menu.visible and (act == SHOT or act == LAST or act == CLAP and act_t > 1.0):
		_roll_back()


func _finish_take() -> void:
	end_t = fire.now
	_score()
	act = CLAP
	act_t = 0.0
	playing = false
	next_take = take + 1 if take < 3 else 1
	_find_moment()
	ear.clap()
	m.show_ride_hint()
	m._say(["", "cut! That was take one", "cut! That was take two", "that's a wrap"][take], 0.6)


func _score() -> void:
	fire.measure()
	if fire.part > best_take[take]:
		best_take[take] = fire.part
	if fire.part > best + 0.0005:
		best = fire.part
		m.save_settings()


func _find_moment() -> void:
	var top := -1.0
	moment = end_t * 0.5
	moment_at = Vector3.ZERO
	for i in thrill.size():
		var sum := 0.0
		for k in range(maxi(i - 1, 0), mini(i + 5, thrill.size())):
			sum += thrill[k]
		if sum > top:
			top = sum
			moment = i
			moment_at = thrill_at[i]


func _roll_back() -> void:
	if act in [CLAP, SHOT, LAST]:
		fire.seek(end_t)
	else:
		end_t = fire.now
		_score()
	act = REWIND
	act_t = 0.0
	playing = false
	rewinds += 1
	ring_t = -1.0
	ring.clear()
	fire.due.clear()
	var off: Vector3 = m.cam.global_position
	film_yaw = atan2(off.x, off.z)
	ear.rewind()
	m.end_ride_hint()


# How much something is worth looking at again.
func excite(much: float) -> void:
	if not thrill.is_empty():
		thrill[-1] += much


func secret(name: String) -> void:
	if magic.found.has(name) or act != PLAY:
		return
	magic.found[name] = true
	var first := not secrets.has(name)
	secrets[name] = true
	if first:
		m.save_settings()
	m._say("%s   ·   %d of %d secrets" % [Magic.NAMES[name], secrets.size(), Magic.NAMES.size()], 0.0)
	ear.chime()


func told(what: String) -> void:
	if act != PLAY or _said.has(what):
		return
	_said[what] = true
	m._say({"tower": "the water tower is down, and the sprinklers run dry", "dry": "the truck is empty and drives home to fill up"}[what], 0.0)


func sound_at(name: String, at: Vector3, loud := 1.0, tone := 1.0) -> void:
	ear.at(name, at, loud, tone)


func rolls(mover: Object) -> void:
	ear.follow("roll", mover)


func flies(mover: Object) -> void:
	ear.follow("whirr", mover)


# ---------------------------------------------------------------- every frame

func step(dt: float) -> void:
	if not here:
		return
	act_t += dt
	match act:
		WATCH, PLAY:
			if act == PLAY or not fire.film.is_empty():
				fire.tick(dt)
			if act == PLAY:
				_fly(dt)
			_burn(dt)
			if act == PLAY:
				_feed(dt)
				_film_ends(dt)
		CLAP:
			# the fire goes on for a moment behind the clapperboard
			if act_t > 2.0:
				act = SHOT
				act_t = 0.0
				_cut_to(maxf(moment - 1.5, 0.0))
		SHOT:
			var t := minf(maxf(moment - 1.5, 0.0) + act_t * 0.62, end_t)
			_show_film(t, dt)
			if act_t > 9.0:
				act = LAST
				act_t = 0.0
				_cut_to(end_t)
		LAST:
			_show_film(end_t, dt)
			if act_t > 3.4:
				_roll_back()
		REWIND:
			var u := clampf(act_t / BACK, 0.0, 1.0)
			# slowly at first, and slowly again when the last things stand up
			var k := u * u * (3.0 - 2.0 * u)
			_show_film(end_t * (1.0 - lerpf(u, k, 0.75)), dt)
			if u >= 1.0:
				if still():
					m.soft_cut()
				fire.seek(-1.0)
				_begin()
	_draw(dt)
	ear.step(dt)


func _cut_to(t: float) -> void:
	m.soft_cut()
	fire.seek(t)
	fire.gather()
	swarm.place(_reel(t), Vector3.ZERO)
	_film_camera(0.0, 2.0)


# Any moment of the film, with the swarm where it was.
func _show_film(t: float, dt: float) -> void:
	fire.seek(t)
	_count_t -= dt
	if _count_t <= 0.0:
		_count_t = 0.15
		fire.gather()
		fire.measure()
	var was := pos
	pos = _reel(t)
	vel = (pos - was) / maxf(dt, 0.001)
	size = _reel_n(t)
	food = 0.0


func _reel(t: float) -> Vector3:
	if reel.size() < 2:
		return START
	var f := clampf(t * 10.0, 0.0, reel.size() - 1.001)
	return reel[int(f)].lerp(reel[int(f) + 1], f - int(f))


func _reel_n(t: float) -> float:
	if reel_size.size() < 2:
		return 1.0
	var f := clampf(t * 10.0, 0.0, reel_size.size() - 1.001)
	return lerpf(reel_size[int(f)], reel_size[int(f) + 1], f - int(f))


# The fire itself, the wind and all that comes of it. It goes on when you only watch.
func _burn(dt: float) -> void:
	_blow(dt)
	if fire.film.is_empty() and act == WATCH:
		# nobody has lit anything: the crew waits, and the film does not run
		look.blow(dt)
		return
	fire.step()
	look.blow(dt)
	fire.caught_now = fire.caught
	fire.caught = []
	water.step(dt)
	magic.step(dt)
	while thrill.size() <= int(fire.now):
		thrill.append(0.0)
		thrill_at.append(pos)
	for c in fire.caught_now:
		thrill[-1] += fire.share[c] * 0.045
		ear.catches(c)
	_count_t -= dt
	if _count_t <= 0.0:
		_count_t = 0.2
		fire.measure()
		fire.check_movers()
	_brand_t -= dt
	if _brand_t <= 0.0 and not fire.live.is_empty():
		_brand_t = 0.55
		_firebrand()


# Something burning high up lets go of a piece, and the wind carries it over the street.
func _firebrand() -> void:
	var r: RandomNumberGenerator = fire.rng
	var c: int = fire.live[r.randi() % fire.live.size()]
	var p: Vector3 = fire.place(c)
	if p.y < 5.0 or fire.wind.length() < 2.0 or fire.power(c) < 0.5:
		return
	var wait := 1.2 + sqrt(p.y) * 0.42
	var down: Vector3 = p + fire.wind * wait * r.randf_range(0.7, 1.35) + Vector3(r.randfn(), 0, r.randfn()) * 1.5
	down.y = Set.height(down.x, down.z) + r.randf_range(0.5, 5.0)
	if Vector2(down.x, down.z).length() > LIMIT:
		return
	fire.later(wait, func() -> void:
		fire.burst(down, 0.3)
		fire.touch(down, 2.4, 0.42))


func _blow(dt: float) -> void:
	_wind_t -= dt
	if _wind_t <= 0.0:
		var r: RandomNumberGenerator = fire.rng
		var wild: float = [0.6, 0.45, 0.7, 1.0][take]
		_wind_t = r.randf_range(14.0, 26.0) * lerpf(1.2, 0.5, wild)
		wind_goal = wind_dir + r.randf_range(-1.0, 1.0) * PI * lerpf(0.35, 0.85, wild)
		wind_goal_k = r.randf_range(0.55, 1.15) * [5.0, 3.6, 6.4, 9.0][take]
	wind_dir = lerp_angle(wind_dir, wind_goal, minf(dt * 0.35, 1.0))
	wind_k = lerpf(wind_k, wind_goal_k, minf(dt * 0.4, 1.0))
	var gust := 1.0 + (0.12 if take < 3 else 0.30) * sin(m.clock * 0.7) * sin(m.clock * 0.31)
	fire.wind = Vector3(cos(wind_dir), 0, sin(wind_dir)) * wind_k * gust


# ---------------------------------------------------------------- being the fire

func forward() -> Vector3:
	return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))


func big() -> float:
	return clampf(size / SPARKS, 0.0, 1.0)


func _asked(dt: float) -> Dictionary:
	if not ride.is_empty():
		return ride
	var want := Vector2.ZERO
	var fast := 0.0
	var slow := 0.0
	var pull := false
	if not m.menu.visible:
		if m.pad_active:
			var st: Vector2 = m._stick(m.pad_walk)
			want = Vector2(st.x, -st.y)
			fast = m.pad_rt_v
			slow = m.pad_lt_v
			pull = m.pad_a
		else:
			want.x = m._key_axis(KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT)
			want.y = m._key_axis(KEY_S, KEY_DOWN, KEY_W, KEY_UP)
			fast = 1.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 0.0
			slow = 1.0 if Input.is_physical_key_pressed(KEY_CTRL) else 0.0
			pull = Input.is_physical_key_pressed(KEY_SPACE)
	steer = Vector2(m._ease_axis(steer.x, want.x, dt * 1.35), m._ease_axis(steer.y, want.y, dt * 1.35))
	return {"steer": steer, "faster": fast, "slower": slow, "breath": pull}


func _fly(dt: float) -> void:
	var a := _asked(dt)
	var s: Vector2 = a.get("steer", Vector2.ZERO)
	var fast: float = a.get("faster", 0.0)
	var slow: float = a.get("slower", 0.0)
	var b := pow(big(), 0.35)
	if a.get("breath", false):
		breathe()
	var want := lerpf(6.5, 10.5, b)
	want = lerpf(want, lerpf(13.0, 21.0, b), fast)
	want = lerpf(want, 1.2, slow * (1.0 - fast))
	if breath >= 0.0:
		want *= 0.35
	speed = lerpf(speed, want, minf(dt * 1.5, 1.0))
	var ground := Set.height(pos.x, pos.z)
	var alt := pos.y - ground
	# turning, with the same soft lag as the bird
	var goal: float = -clampf(s.x, -1.0, 1.0) * lerpf(1.55, 1.25, b) * (0.75 + 0.25 * m.steer_factor())
	var soft := LIMIT * 0.86
	var r := Vector2(pos.x, pos.z).length()
	var swing := 3.2
	if r > soft:
		if absf(s.x) < 0.05:
			goal = clampf(angle_difference(yaw, atan2(pos.x, pos.z)) * 0.8, -0.6, 0.6) * smoothstep(soft, LIMIT, r)
		var held := edge.turn(pos.x, pos.z, yaw, speed * cos(pitch), LIMIT, goal, 1.7)
		if held != goal:
			swing = 6.0
			goal = held
	turn_v = lerpf(turn_v, goal, minf(dt * swing, 1.0))
	yaw = wrapf(yaw + turn_v * dt, -PI, PI)
	var pitch_goal := clampf(s.y, -1.0, 1.0) * 0.72
	pitch = lerpf(pitch, pitch_goal, minf(dt * 2.2, 1.0))
	var v := forward() * speed
	# by itself a fire only climbs so far; to go higher it needs hot air under it
	var free := 13.0 + 16.0 * b
	if v.y > 0.0:
		v.y *= clampf(1.0 - (alt - free) / 9.0, 0.0, 1.0)
	var hot: float = lift
	var top := free + 14.0 + minf(hot, 120.0) * 1.1
	var rise := clampf(hot * 0.11, 0.0, 12.0) * clampf((top - alt) / 14.0, 0.0, 1.0)
	# it only lifts you a little by itself, so you can stay and burn; steer up and it carries you to the stars
	if s.y > 0.0:
		rise *= lerpf(0.12, 1.0, minf(s.y * 1.6, 1.0))
	else:
		rise *= 0.12 * clampf(1.0 + s.y * 3.0, 0.0, 1.0) * clampf((9.0 - alt) / 5.0, 0.0, 1.0)
	v.y += rise
	if hot < 2.0 and alt > 2.5:
		v.y -= 0.5 + 1.3 * smoothstep(free, free + 25.0, alt)
	# the wind takes you along, the smaller and the higher you are the more
	var push := lerpf(0.34, 0.20, b) * lerpf(0.45, 1.5, clampf(alt / 24.0, 0.0, 1.0))
	v += fire.wind * push * (1.0 - 0.6 * slow)
	v = Edge.soften(pos.x, pos.z, v, LIMIT)
	pos += v * dt
	r = Vector2(pos.x, pos.z).length()
	if r > LIMIT:
		pos.x *= LIMIT / r
		pos.z *= LIMIT / r
	var low := maxf(Set.height(pos.x, pos.z), Set.WATER) + 0.9
	if pos.y < low:
		pos.y = low
		pitch = maxf(pitch, 0.0)
	pos.y = minf(pos.y, HIGH)
	vel = v
	_breath(dt)


# The big breath: all of you in tight, then out in a ring. The bigger you are, the bigger the ring.
func breathe() -> void:
	if breath >= 0.0 or breath_rest > 0.0 or act != PLAY:
		return
	breath = 0.0
	ear.at("inhale", pos, lerpf(0.4, 1.0, big()))


func _breath(dt: float) -> void:
	breath_rest = maxf(breath_rest - dt, 0.0)
	if breath >= 0.0:
		breath += dt
		swarm.tight = smoothstep(0.0, 0.5, breath)
		if breath > 0.72:
			breath = -1.0
			breath_rest = 1.5
			swarm.tight = 0.0
			ring_r = 0.0
			ring_most = 7.0 + 40.0 * sqrt(big())
			ring_at = pos
			ring_t = 0.0
			swarm.burst(lerpf(9.0, 30.0, sqrt(big())) * (0.65 if still() else 1.0))
			ear.at("exhale", pos, lerpf(0.45, 1.0, big()), lerpf(1.3, 0.85, big()))
			excite(2.0 + 12.0 * big())
			size = maxf(size * 0.95, 1.0)
			ring.clear()
			for c in fire.around(pos, ring_most):
				var d: Vector3 = fire.mid[c] - pos
				if absf(d.y) < 6.0 + ring_most * 0.35:
					ring.append([Vector2(d.x, d.z).length(), c])
			ring.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	elif swarm.tight > 0.0:
		swarm.tight = maxf(swarm.tight - dt * 4.0, 0.0)
	if ring_t >= 0.0:
		ring_t += dt
		ring_r += dt * (20.0 if still() else 30.0) * (1.05 - 0.6 * ring_r / ring_most)
		while not ring.is_empty() and ring[-1][0] <= ring_r:
			var c: int = ring.pop_back()[1]
			fire.warm(c, lerpf(1.6, 0.5, ring_r / ring_most), ring_at)
		if ring_r >= ring_most:
			ring_t = -1.0
			ring.clear()


# What you eat, what you light, and what makes you small again.
func _feed(dt: float) -> void:
	_tick -= dt
	colour_t = maxf(colour_t - dt, 0.0)
	if _tick <= 0.0:
		_tick += 0.1
		var b := sqrt(big())
		# you
		var fuel: int = fire.touch(pos, 1.9 + 2.4 * b, 0.16 + 0.55 * b)
		# and here and there one of your sparks
		if swarm.n > 12:
			for q in 5:
				fuel += int(fire.touch(swarm.bird(fire.rng.randi() % swarm.n), 1.7, 0.05 + 0.22 * b) > 0)
		lift = fire.updraft(pos)
		var reach := 13.0 + 16.0 * b
		var sum := 0.0
		_grow_from.clear()
		for c in fire.live:
			var d: Vector3 = fire.mid[c] - pos
			var q := d.x * d.x + d.z * d.z + d.y * d.y * 0.35
			if q < reach * reach:
				sum += fire.power(c) * minf(fire.size[c], 7.0)
				if _grow_from.size() < 24:
					_grow_from.append(fire.mid[c])
				elif fire.rng.randf() < 0.2:
					_grow_from[fire.rng.randi() % 24] = fire.mid[c]
				if fire.tint[c] > 0.5 and q < 200.0 and fire.kind[c] != Fire.FILM:
					colour = int(fire.tint[c])
					colour_t = 10.0
		food = sum
		wet = water.wetness(pos)
		# a big fire near you burns harder while you stay
		if speed < 4.0 and act == PLAY:
			for c in fire.around(pos, 5.0 + 5.0 * b):
				fire.warm(c, 0.10 + 0.25 * b, pos)
		var alt := pos.y - Set.height(pos.x, pos.z)
		var under := Set.surface(pos.x, pos.z)
		var gain := food * 0.75 * (1.0 + 2.0 / (1.0 + size * 0.01))
		var lose := 0.004
		if food < 1.0 and fuel == 0:
			lose = 0.020
		if alt < 14.0 and food < 6.0:
			if under == 1:
				lose = 0.17
			elif under == 2:
				lose = 0.09
		lose += wet * 0.34
		if under == 1 and pos.y < 1.6:
			lose += 0.25
		size = clampf(size + (gain * (1.0 - wet) - size * lose) * 0.1, 1.0, SPARKS)
		_low = _low + 0.1 if size < 1.5 else 0.0
		if _low > 45.0 and act == PLAY and fire.film.is_empty():
			_low = 0.0
			m._say("fly into the old scripts on the street, and burn", 0.0)
	_reel_t -= dt
	if _reel_t <= 0.0:
		_reel_t += 0.1
		reel.append(pos)
		reel_size.append(size)
		if not thrill_at.is_empty():
			thrill_at[-1] = pos
	if fire.film.is_empty() and take > 0:
		# nothing burns yet, so the camera has not started
		fire.now = 0.0
		reel = PackedVector3Array([pos])
		reel_size = PackedFloat32Array([size])
		thrill = PackedFloat32Array()
		thrill_at = PackedVector3Array()
		look.fresh()


func _film_ends(dt: float) -> void:
	if take == 0:
		if fire.part > best + 0.02:
			_score()
		return
	still_after = still_after + dt if fire.live.is_empty() and fire.part > 0.85 else 0.0
	if fire.now >= FILM[take] or fire.part > 0.985 or still_after > 4.0:
		_finish_take()


# ---------------------------------------------------------------- drawing

func _draw(dt: float) -> void:
	fire.pose_movers()
	var b := big()
	var live := act in [WATCH, PLAY]
	# the swarm thinks thirty times a second, like the birds
	var many := int(size / SPARKS * swarm.most)
	if size < 400.0:
		many = maxi(many, int(size / 5.0))
	if act == WATCH:
		many = 0
	elif act == REWIND or act == LAST:
		many = mini(many, 420)  # the city is what you look at now
	swarm.head = pos
	swarm.head_v = vel if live else Vector3.ZERO
	swarm.ground_y = maxf(Set.height(pos.x, pos.z), Set.WATER)
	_flock_t += dt
	if _flock_t >= 1.0 / 30.0:
		swarm.grow(many, _grow_from if live else ([] as Array[Vector3]))
		swarm.fly(minf(_flock_t, 0.05))
		_flock_t = 0.0
	if not live:
		# on the film the swarm is carried to where it was
		swarm.node.position += pos - swarm.outside(swarm.center) if act == REWIND else Vector3.ZERO
	var tint: Color = [Color(1.0, 0.42, 0.10), Color(0.16, 1.0, 0.36), Color(0.14, 0.42, 1.0), Color(0.66, 0.20, 1.0), Color(0.62, 0.8, 1.0)][colour]
	var tk := smoothstep(0.0, 3.0, colour_t)
	var sm: ShaderMaterial = swarm.mat
	sm.set_shader_parameter("ahead", _flock_t)
	sm.set_shader_parameter("clock", look.flick)
	sm.set_shader_parameter("close", m.cam.global_position.distance_to(pos) * 0.55 if act == PLAY else 2.0)
	sm.set_shader_parameter("gather", swarm.tight)
	sm.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	sm.set_shader_parameter("tinted", tk)
	sm.set_shader_parameter("quiet", 1.0 if still() else 0.0)
	var glow := Color(1.0, 0.45, 0.12).lerp(tint, tk * 0.85)
	look.swarm_tint = glow
	var shown := act != WATCH
	me.visible = shown
	me.position = pos
	me_mat.set_shader_parameter("clock", look.flick)
	me_mat.set_shader_parameter("size", lerpf(0.34, 1.5, pow(b, 0.4)) * (1.0 + 0.8 * swarm.tight))
	me_mat.set_shader_parameter("tint", Vector3(glow.r, glow.g, glow.b))
	me_mat.set_shader_parameter("quiet", 1.0 if still() else 0.0)
	me_light.light_color = glow.lerp(Color(1.0, 0.6, 0.3), 0.4)
	me_light.light_energy = lerpf(1.1, 5.5, pow(b, 0.5)) * (1.0 + 0.5 * swarm.tight)
	me_light.omni_range = lerpf(13.0, 42.0, pow(b, 0.4))
	me_light.position = Vector3(sin(look.flick * 1.9) * 0.25, 0.7 + 1.2 * b, cos(look.flick * 1.5) * 0.25)
	look.swarm[0] = Vector4(pos.x, pos.y, pos.z, (0.10 + 0.55 * sqrt(b)) if shown else 0.0)
	for i in range(1, 8):
		if swarm.n > 30 and shown:
			var p: Vector3 = swarm.bird((i * swarm.n) / 9)
			look.swarm[i] = Vector4(p.x, p.y, p.z, 0.42 * sqrt(b))
		else:
			look.swarm[i] = Vector4(0, -900, 0, 0)
	ring_mesh.visible = ring_t >= 0.0
	if ring_t >= 0.0:
		ring_mesh.position = ring_at + Vector3.UP * 0.2
		ring_mesh.scale = Vector3.ONE * maxf(ring_r + 2.0, 0.1)
		ring_mat.set_shader_parameter("size", ring_r + 2.0)
		ring_mat.set_shader_parameter("strength", (1.0 - ring_r / ring_most) * (0.5 if still() else 1.0))
		ring_mat.set_shader_parameter("tint", Vector3(glow.r, glow.g, glow.b))
		ring_mat.set_shader_parameter("clock", look.flick)
	water.draw(live)
	magic.draw()
	look.update(dt * (-1.0 if act == REWIND else 1.0), pos if act == PLAY else Vector3(0, -900, 0), still(), m.cam.global_position)


# ---------------------------------------------------------------- the camera

func camera(dt: float) -> void:
	match act:
		PLAY, CLAP: _chase(dt)
		WATCH: _watch(dt)
		_: _film_camera(act_t, dt)


func _chase(dt: float) -> void:
	var snap := dt >= 1.0 or act_t < 0.05 and act == PLAY
	var b := pow(big(), 0.45)
	var d := lerpf(6.5, 29.0, b) * zoom
	var f := forward()
	if snap or cam_fwd.dot(f) > 0.9995:
		cam_fwd = f if snap else cam_fwd.lerp(f, minf(dt * 2.0, 1.0)).normalized()
	else:
		cam_fwd = cam_fwd.slerp(f, minf(dt * 2.0, 1.0)).normalized()
	m._ease_look(dt)
	var flat := Vector2(cam_fwd.x, cam_fwd.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector2(-sin(yaw), -cos(yaw))
	flat = flat.rotated(-m.look_yaw)
	var e := clampf(asin(clampf(cam_fwd.y, -1.0, 1.0)) * 0.4, -0.3, 0.3) - float(m.look_pitch)
	var back := Vector3(flat.x * cos(e), sin(e), flat.y * cos(e))
	var goal := pos - back * d + Vector3.UP * (d * 0.30 + 0.9)
	goal.y = maxf(goal.y, Set.height(goal.x, goal.z) + 1.3)
	var cam: Camera3D = m.cam
	var p := goal if snap else cam.global_position.lerp(goal, minf(dt * 3.4, 1.0))
	p.y = maxf(p.y, Set.height(p.x, p.z) + 1.1)
	cam.global_position = p
	var aim := pos + cam_fwd * d * 0.30 + Vector3.UP * 0.4
	aim = aim.lerp(pos, clampf((absf(m.look_yaw) + absf(m.look_pitch)) * 1.5, 0.0, 1.0))
	var to := aim - p
	var level := Vector2(to.x, to.z).length()
	if to.y < -level * 0.9:
		aim.y = p.y - level * 0.9
	if aim.distance_to(p) > 0.3:
		cam.look_at(aim, Vector3.UP)


# When nobody plays: slowly round the lot. The same mouse and stick as over the marsh.
func _watch(dt: float) -> void:
	var cam: Camera3D = m.cam
	if m.idle > 5.0 and dt < 1.0:
		m.yaw += dt * (0.008 if still() else 0.022)
	var d: float = clampf(m.dist * 1.15, 60.0, 215.0)
	var look_to := Vector3(6, 12, -8)
	var p := look_to + Vector3(sin(m.yaw) * d, clampf(m.cam_h, 6.0, 80.0) * 1.1 + 14.0, cos(m.yaw) * d)
	p.y = maxf(p.y, Set.height(p.x, p.z) + 3.0)
	cam.global_position = p if dt >= 1.0 else cam.global_position.lerp(p, minf(dt * 1.5, 1.0))
	cam.look_at(look_to, Vector3.UP)
	cam.rotate_object_local(Vector3.RIGHT, m.pitch)


# The slow film shot from high above, the last look, and the way back.
func _film_camera(t: float, dt: float) -> void:
	var cam: Camera3D = m.cam
	var slow := 0.4 if still() else 1.0
	var p := Vector3.ZERO
	var to := Vector3.ZERO
	match act:
		SHOT:
			var c := moment_at
			c.y = Set.height(c.x, c.z)
			var a := film_yaw + 0.9 + t * 0.045 * slow
			p = c * 0.75 + Vector3(sin(a) * (92.0 - t * 1.6), 70.0 - t * 1.6, cos(a) * (92.0 - t * 1.6))
			to = c + Vector3.UP * 7.0
		LAST:
			var a := 0.35 + t * 0.03 * slow
			p = Vector3(sin(a) * 175.0, 88.0, cos(a) * 175.0)
			to = Vector3(12, 6, -26)
		REWIND:
			var u := clampf(t / BACK, 0.0, 1.0)
			var k := smoothstep(0.52, 1.0, u) if not still() else 0.0
			var a := 0.45 + t * 0.075 * slow
			p = Vector3(sin(a) * 168.0, 80.0 - 22.0 * u, cos(a) * 168.0)
			to = Vector3(14, 10, -28)
			# and down to where it all begins
			var home := START + Vector3(0.4, 3.4, 7.2)
			p = p.lerp(home, k * k * (3.0 - 2.0 * k))
			to = to.lerp(START + Vector3(0, 0.6, -2.4), k)
	p.y = maxf(p.y, Set.height(p.x, p.z) + 2.0)
	if dt >= 1.0 or act in [SHOT, LAST]:
		cam.global_position = p
	else:
		cam.global_position = cam.global_position.lerp(p, minf(dt * (1.6 + 5.0 * smoothstep(0.60, 1.0, t / BACK)), 1.0))
	if act == REWIND and dt < 1.0:
		var want := cam.global_transform.looking_at(to, Vector3.UP).basis.get_rotation_quaternion()
		cam.global_basis = Basis(cam.global_basis.get_rotation_quaternion().slerp(want, minf(dt * 3.0, 1.0)))
	else:
		cam.look_at(to, Vector3.UP)


# ---------------------------------------------------------------- the light of the night

func apply_sky(p: Dictionary) -> void:
	var env: Environment = m.env
	env.ambient_light_energy = float(p.fill)
	env.fog_light_energy = 0.55
	var gone: float = magic.gone(made.moon_cells) if built else 0.0
	# with the paper moon out of the way the stars dare to come nearer
	m.sky_mat.set_shader_parameter("stars", float(p.stars) * (1.0 + 0.9 * gone))
	m.sun.light_energy = float(p.light)
	var lum: float = clampf(fire.loud / 900.0, 0.0, 1.0)
	# a big fire lights the haze over the whole valley a little
	env.fog_light_color = env.fog_light_color.lerp(Color(0.55, 0.25, 0.14), lum * 0.35)
	far_mat.set_shader_parameter("low", p.horizon)
	far_mat.set_shader_parameter("dark", p.zenith)
	far_mat.set_shader_parameter("blaze", lum)
	look.smoke_mat.set_shader_parameter("night", (p.mid as Color).lerp(p.horizon, 0.4))
