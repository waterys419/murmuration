extends RefCounted
## Self test of the ringed moon: its menu, its skies, everyone you can fly as, a view that stays
## level, and above all that nothing outside of it changes. Run by selftest.gd.

const Pilot := preload("res://pilot.gd")
const World := preload("res://moon_world.gd")
const DT := 1.0 / 60.0
const ALL := [Pilot.BIRD, Pilot.STAR, Pilot.ICE_COMET, Pilot.SURPRISE]
const WHO := {Pilot.BIRD: "starlight", Pilot.STAR: "star", Pilot.ICE_COMET: "ice comet", Pilot.SURPRISE: "the fourth"}

var t: Node  # the self test
var m: Node
var w: Node
var worst := {}
var _last_cam := Vector3.INF
var _slid := 0.0


func ok(yes: bool, label: String) -> void:
	if not yes:
		t._p("FAIL moon " + label)
		t.failures += 1


func run(from: Node) -> void:
	t = from
	m = t.m
	w = m.moon
	var was_auto: bool = m.auto_evening
	m.auto_evening = false
	m.stop_flying()
	if m.menu.visible:
		m.toggle_menu()
	m.set_place(m.CITY)
	m.set_place(m.MARSH)
	m.set_sky(m.ORDER.front())
	m.ev = 0.0
	# everyone awake and in the air, whatever was tried before
	m.phase = m.FLY
	m.phase_t = 0.0
	m.flock.lift_off()
	m.flock.set_count(3120)
	# all of it, or only a part with --moonpart=1 to 5, so that they can run side by side
	var part := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--moonpart="):
			part = int(a.get_slice("=", 1))
	if part in [0, 1]:
		_doors()
		_moods()
		await _menu()
		_watching()
		_switches()
	if part in [0, 2]:
		_level(ALL.slice(0, 2))
		_star()
		_stone()
	if part in [0, 3]:
		_level(ALL.slice(2, 4))
		_birds()
		_fourth()
	if part in [0, 4]:
		_edges()
		_rocks()
		_secrets()
		_roost()
		_sounds()
		await _memory()
	if part in [0, 5]:
		_song()
		_surprises()
		_trail()
		_calm_play()
	m.fly_override = {}
	m.stop_flying()
	m.set_place(m.MARSH)
	m.set_sky(m.ORDER.front())
	m.auto_evening = was_auto
	t._p("moon checks complete")


func _calm_down() -> void:
	for i in 40:
		m._apply_sky(1.0)


func _enter() -> void:
	m.fly_override = {}
	m.stop_flying()
	m.set_place(m.MARSH)
	m.set_place(m.MOON)
	_calm_down()


func _step(k: int, dt := DT) -> void:
	for i in k:
		m._process(dt)


func _fly_as(kind: int, at := Vector3(0, 70, 120), yaw := 0.0) -> void:
	m.stop_flying()
	m.fly_override = {"steer": Vector2.ZERO}
	m.fly_by_moon(kind)
	var p: RefCounted = m.pilot
	p.pos = at
	w.flight.begin(p,Vector3.FORWARD.rotated(Vector3.UP,yaw))
	p.yaw = 0.0
	p.pitch = 0.0
	p.turn_vel = 0.0
	p.speed = Pilot.TUNE[kind].cruise
	p._update_vel()
	m.chase_fwd = p.forward()
	m._write_pilot()
	m._chase_camera(10.0)


# ---------------------------------------------------------------- coming and going

func _world() -> Dictionary:
	var out := {}
	for thing in [["env", m.env], ["sun", m.sun]]:
		for q in thing[1].get_property_list():
			if q.usage & PROPERTY_USAGE_STORAGE and q.type in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_COLOR, TYPE_VECTOR3]:
				out[thing[0] + "." + q.name] = thing[1].get(q.name)
	var f: Flock = m.flock
	for key in ["lift", "floor_h", "roost_c", "roost_r", "perch_at", "follow", "roam", "hurry", "org", "n"]:
		out["flock." + key] = f.get(key)
	for key in ["marsh", "rooftops", "lake", "city_mirror", "marsh_mirror", "lake_mirror", "water_plane", "rain", "snow", "dust_row", "ride_btn", "sky_fly", "moon_fly"]:
		out[key] = m.get(key).visible
	for i in m.mirror_flock.size():
		out["mirror %d" % i] = m.mirror_flock[i].visible
	out["town"] = m.west.town.visible
	out["sky"] = m.env.sky.sky_material
	out["birds"] = m.flock_inst.material_override
	out["ground"] = m.grounds[m.place]
	out["fov"] = m.cam.fov
	out["near"] = m.cam.near
	out["far"] = m.cam.far
	out["dist"] = m.dist
	out["cam_h"] = m.cam_h
	out["falcon"] = m.falcon.auto
	for part: MeshInstance3D in m.pilot_inst._parts:
		out["bird part"] = part.material_override
	for k in m.sky_buttons:
		out["label " + k] = m.sky_buttons[k].text
	return out


func _doors() -> void:
	ok(not w.root.visible and not w.dust.emitting and not m.moon_fly.visible, "hidden at first")
	for where in [m.MARSH, m.CITY, m.LAKE, m.MEADOW, m.WONDER, m.FOREST, m.WEST]:
		m.set_place(where)
		_calm_down()
		var before := _world()
		var button: Button = m.place_buttons[m.MOON]
		ok(button.text == "the ringed moon", "its button")
		button.pressed.emit()
		ok(m.place == m.MOON and w.here and w.root.visible and button.button_pressed, "its button, from " + where)
		_calm_down()
		for key in ["marsh", "rooftops", "lake", "city_mirror", "marsh_mirror", "lake_mirror", "water_plane", "rain", "dust_row", "ride_btn", "sky_fly"]:
			ok(not m.get(key).visible, key + " hidden by the moon")
		ok(not m.mirror_flock[0].visible and not m.west.town.visible and not m.west.out_there.visible, "no mirror and no town")
		ok(m.env.sky.sky_material == w.sky_mat and m.flock_inst.material_override == w.star_bird_mat, "its own sky and birds")
		ok(not m.env.fog_enabled and not m.falcon.auto and m.moon_fly.visible, "no fog, no falcon")
		ok(not m.snow.emitting, "no snow")
		for c in m.moon_toggles:
			ok(c.visible, "its switches")
		for kind in ALL:
			_fly_as(kind)
			m.fly_override = {"steer": Vector2(0.4, 0.3), "up": true}
			_step(25)
		m.moon_less_glow = not m.moon_less_glow
		w.settle()
		m.moon_less_glow = not m.moon_less_glow
		m.fly_override = {}
		m.set_place(where)
		ok(m.pilot.mode == Pilot.NONE, "flying ends when you leave")
		_calm_down()
		ok(not w.here and not w.root.visible and not w.dust.emitting, "gone again")
		var after := _world()
		for key in before:
			var a = before[key]
			var b = after[key]
			var same: bool = a == b
			if a is float:
				same = absf(a - b) < 0.0005 * maxf(1.0, absf(a))
			elif a is Color:
				same = a.is_equal_approx(b) or Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < 0.002
			elif a is Vector3:
				same = a.distance_to(b) < 0.001
			ok(same, "%s not put back in %s: %s, was %s" % [key, where, str(b).left(60), str(a).left(60)])
		for kind in [Pilot.STAR, Pilot.ICE_COMET, Pilot.SURPRISE]:
			m.start_flying(kind)
			m.fly_by_moon(kind)
			ok(m.pilot.mode == Pilot.NONE, "only by the moon can you be " + WHO[kind])
		m.set_place(m.MARSH)


func _moods() -> void:
	_enter()
	var names := []
	for sky in m.ORDER:
		m.set_sky(sky)
		_calm_down()
		names.append(m.sky_buttons[sky].text)
		ok(m.sky_name() == names.back(), "sky name")
		var p: Dictionary = w.palette(sky)
		ok(not p.storm and not p.snow and p.light == 0.0, "no storm and no snow")
		for i in 60:
			m._process(0.2)
			ok(m.flash == 0.0 and not m.rain.visible and not m.snow.emitting, "nothing flashes or falls")
		ok(m.env.glow_intensity <= 0.7, "glow")
	ok(names == ["amber rings", "aurora tide", "rose nebula", "still starlight"], "its skies: " + str(names))
	m.set_sky(m.ORDER.front())


# ---------------------------------------------------------------- the menu

# Like the self test's own text check, but it keeps what it read to itself.
func _plain(n: Node, label: String) -> void:
	var texts := []
	t._collect(n, texts)
	var digit := RegEx.create_from_string("[0-9]")
	for s: String in texts:
		ok(digit.search(s) == null, label + ": a digit")
		for word in ["fps", "boid", "algorithm", "vector", "parameter", "velocity", "simulation", "frame", "mesh", "shader"]:
			ok(not s.to_lower().contains(word), label + ": jargon")


func _menu() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(m.settings_path))
	m.save_settings()
	var cfg := ConfigFile.new()
	cfg.load(m.settings_path)
	m.moon_surprise_found = false
	m.moon_less_dust = false
	m.moon_less_glow = false
	var was := {}
	for s in cfg.get_sections():
		for k in cfg.get_section_keys(s):
			was[s + "/" + k] = cfg.get_value(s, k)
	_enter()
	m.show_moon_menu()
	var buttons: Array = m.moon_fly.get_children()
	ok(buttons.size() == 4 and buttons[0].text == "fly as starlight" and buttons[1].text == "fly as a star" and buttons[2].text == "fly as an ice comet", "who you can be")
	var hidden: Button = buttons[3]
	ok(hidden.text == "???" and hidden.tooltip_text == "", "the last one is a secret")
	var said := hidden.text
	_plain(m.ui, "before")
	t._button(JOY_BUTTON_START, true)
	t._button(JOY_BUTTON_START, false)
	ok(m.menu.visible, "menu opens")
	await t._wait(0.2)
	t._check_menu_routes()
	hidden.pressed.emit()
	ok(m.moon_surprise_found and m.pilot.mode == Pilot.SURPRISE and not m.menu.visible, "the secret opens")
	ok(hidden.text != said and hidden.text.length() > 6 and hidden.text == w.fourth_name(), "and has a name now")
	_plain(m.ui, "after")
	m.toggle_menu()
	m._use_pad(true)
	m._set_menu_focus()
	await t._wait(0.2)
	t._check_menu_routes()
	m.toggle_menu()
	m._use_pad(false)
	var now := ConfigFile.new()
	now.load(m.settings_path)
	for key in was:
		if not key.begins_with("moon/"):
			ok(now.get_value(key.get_slice("/", 0), key.get_slice("/", 1)) == was[key], "a setting changed: " + key)
	for s in now.get_sections():
		for k in now.get_section_keys(s):
			ok(was.has(s + "/" + k) or s == "moon", "a new setting: " + s + "/" + k)
	ok(now.get_value("moon", "surprise_found", false) == true, "it is remembered")
	# the number keys
	for k in 4:
		m.stop_flying()
		var e := InputEventKey.new()
		e.physical_keycode = KEY_1 + k
		e.keycode = KEY_1 + k
		e.pressed = true
		m._unhandled_input(e)
		ok(m.pilot.mode == ALL[k], "number key for " + WHO[ALL[k]])
	m.stop_flying()
	for k in 4:
		m._use_pad(k % 2 == 1)
		_fly_as(ALL[k])
		ok(m.hint.text.replace(", middle click centres", "") == w.hint(ALL[k], k % 2 == 1), "a hint for " + WHO[ALL[k]])
		_plain(m.ui, "hints")
	m._use_pad(false)
	m.stop_flying()


# ---------------------------------------------------------------- the view

func _look_level(label: String) -> void:
	var c: Camera3D = m.cam
	var up: Vector3 = w.flight.frame.y if m.pilot.mode != Pilot.NONE else Vector3.UP
	worst.roll = maxf(worst.get("roll", 0.0), absf(c.global_basis.x.dot(up)))
	if absf(c.global_basis.x.dot(up)) >= 0.001 or c.h_offset != 0.0 or c.v_offset != 0.0 or m.flash != 0.0 or c.global_basis.y.dot(up) <= 0.0:
		ok(false, "the view is not level: " + label)
	if w.earth.position != Vector3(0, 195, -1350) or w.root.position != Vector3.ZERO or w.earth.rotation != Vector3.ZERO:
		ok(false, "the Earth moved: " + label)
	if not c.global_position.is_finite():
		ok(false, "the camera is lost: " + label)


func _watching() -> void:
	_enter()
	for k in 24:
		m.yaw = TAU * k / 24.0
		m._place_camera(10.0)
		_look_level("watching")
	m.yaw = 0.0
	m._place_camera(10.0)
	var see: Vector2 = m.cam.unproject_position(w.earth.position)
	var room: Vector2 = m.cam.get_viewport().get_visible_rect().size
	ok(not m.cam.is_position_behind(w.earth.position) and absf(see.x / room.x - 0.5) < 0.2 and see.y > 0.0, "the Earth is there when you arrive: " + str(see / room))
	# left alone, it turns very slowly, and with less motion not at all
	m.idle = 10.0
	var a: float = m.yaw
	_step(60)
	ok(absf(m.yaw - a) < 0.02 and absf(m.yaw - a) > 0.005, "a slow turn when left alone")
	var was: bool = m.calm.less_motion
	m.calm.less_motion = true
	a = m.yaw
	m.idle = 10.0
	_step(60)
	ok(m.yaw == a, "no turning with less motion")
	m.calm.less_motion = was


# Hard steering every way, for a good while, as each of them.
func _level(who: Array) -> void:
	_enter()
	for kind in who:
		_fly_as(kind)
		m._chase_camera(10.0)
		_last_cam = m.cam.global_position
		var faces: Basis = m.cam.global_basis
		var turned := 0.0
		var hop := 0.0
		for way: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1), Vector2(-1, -1)]:
			for i in 300:
				m.fly_override = {"steer": way, "faster": 1.0 if i > 150 else 0.0, "up": i % 120 < 4}
				m._process(DT)
				_look_level(WHO[kind])
				if absf(m.pilot.pitch) > PI/2+0.0001:
					ok(false, "too steep: " + WHO[kind])
				var c: Camera3D = m.cam
				hop = maxf(hop, c.global_position.distance_to(_last_cam))
				turned = maxf(turned, faces.z.angle_to(c.global_basis.z))
				_last_cam = c.global_position
				faces = c.global_basis
		t._p("moon view as %s: furthest hop %.2f m, fastest turn %.2f a second, tilt %.5f" % [WHO[kind], hop, turned / DT, worst.roll])
		ok(hop < 1.2, "the camera jumps: " + WHO[kind])
		ok(turned / DT < 1.4, "the camera turns too fast: " + WHO[kind])


# ---------------------------------------------------------------- staying inside

func _edges() -> void:
	_enter()
	for kind in ALL:
		var radius: float = Pilot.TUNE[kind].radius
		var far := 0.0
		var high := 0.0
		var low := 1e9
		for k in 6:
			var a := TAU * k / 6.0 + 0.2
			_fly_as(kind, Vector3(-sin(a) * 120.0, 80, -cos(a) * 120.0), a)
			for i in 900:
				# outward, and up on every other flight; downward on the rest
				m.fly_override = {"steer": Vector2(0, 1.0 if k % 2 == 0 else -1.0), "faster": 1.0}
				m._fly(DT)
				var p: Vector3 = m.pilot.pos
				far = maxf(far,p.distance_to(w.flight.CENTER))
				high = maxf(high, w.flight.clearance(p))
				low = minf(low,w.flight.clearance(p)-radius)
		t._p("moon edge as %s: furthest %.1f, highest %.1f, closest to the ground %.2f" % [WHO[kind], far, high, low])
		ok(far <= w.flight.OUTER+0.01 and high > 145.5 and low >= -0.1, "the edge holds " + WHO[kind])


# Straight at crystals, rocks and wrecks: always round them, never through, never stuck.
func _rocks() -> void:
	_enter()
	for kind in ALL:
		var radius: float = Pilot.TUNE[kind].radius
		var deepest := 0.0
		var stuck := 0
		var tried := 0
		for q in range(0, w.world.solids.size(), maxi(1, w.world.solids.size() / 40)):
			var s: Array = w.world.solids[q]
			var mid: Vector3 = s[0]
			var a := q * 1.7
			var from: Vector3 = mid + Vector3(sin(a), 0, cos(a)) * (float(s[1]) + radius + 14.0)
			if Vector2(from.x, from.z).length() > 215.0 or from.y < w.ground.height(from.x, from.z) + radius:
				continue
			tried += 1
			_fly_as(kind, from, a)
			for i in 200:
				m._fly(DT)
				deepest = maxf(deepest, float(s[1]) + radius - m.pilot.pos.distance_to(mid))
			if m.pilot.pos.distance_to(from) < 9.0:
				stuck += 1
		t._p("moon rocks as %s: %d tried, deepest %.2f, stuck %d" % [WHO[kind], tried, deepest, stuck])
		ok(tried > 12 and deepest < 0.6, "through a rock as " + WHO[kind])
		ok(stuck <= tried / 12, "stuck on a rock as " + WHO[kind])


# ---------------------------------------------------------------- each of them

func _star() -> void:
	_enter()
	_fly_as(Pilot.STAR)
	_step(20)
	var energy := func() -> float: return w.land_mat.get_shader_parameter("star_energy")
	var quiet: float = energy.call()
	ok(w.actors.star.visible and quiet > 0.5, "the star lights the moon")
	var chords: int = w.ear.heard.chord
	m.fly_override = {"up": true}
	var top := 0.0
	for i in 60:
		m._process(DT)
		top = maxf(top, energy.call())
		ok(is_finite(energy.call()), "a sound number for its light")
	ok(top > quiet * 1.6 and w.ear.heard.chord == chords + 1, "it shines on the button: %.2f to %.2f" % [quiet, top])
	_step(120)
	ok(w.ear.heard.chord == chords + 1, "holding the button does not repeat it")
	m.fly_override = {"steer": Vector2.ZERO}
	_step(120)
	ok(absf(energy.call() - quiet) < 0.02, "and settles again")
	m.stop_flying()
	_step(2)
	ok(not w.actors.star.visible and energy.call() == 0.0, "no light once you stop")
	# birds come round when it calls
	_step(600)
	_fly_as(Pilot.STAR, m.flock.center)
	var f: Flock = m.flock
	var near := func() -> int:
		var k := 0
		for i in f.n:
			if (w.flight.sky*Vector3(f.px[i], f.py[i], f.pz[i])).distance_to(m.pilot.pos) < 40.0:
				k += 1
		return k
	m.fly_override = {"slower": 1.0}
	_step(2)
	m.fly_override = {"up": true, "slower": 1.0}
	_step(240)
	ok(near.call() > 900, "birds gather round the star: %d" % near.call())


func _stone() -> void:
	_enter()
	var home: Vector3 = w.stone_at[0]
	var puffs: int = w.actors.puffed
	_fly_as(Pilot.ICE_COMET, home + Vector3(0, 0, 12), 0.0)
	_step(1)
	var hit := false
	var fastest := 0.0
	_last_cam = m.cam.global_position
	var hop := 0.0
	for i in 180:
		m.fly_override = {"steer": Vector2.ZERO, "faster": 1.0}
		m._process(DT)
		_look_level("a bump")
		hop = maxf(hop, m.cam.global_position.distance_to(_last_cam))
		_last_cam = m.cam.global_position
		fastest = maxf(fastest, w.stone_vel[0].length())
		hit = hit or w.stone_vel[0].length() > 0.1
	ok(hit and fastest > 2.5 and w.stone_at[0].distance_to(home) > 1.5, "a boulder moves on: %.1f, %.1f m" % [fastest, w.stone_at[0].distance_to(home)])
	ok(w.actors.puffed > puffs and hop < 1.2 and w.ear.heard.bump > 0, "a puff and no jolt: %.2f" % hop)
	m.stop_flying()
	var far := 0.0
	for i in 60 * 60:
		w._move_stones(DT)
		far = maxf(far, w.stone_at[0].distance_to(home))
	ok(far < 60.0 and w.stone_at[0].distance_to(home) < 1.0, "and finds its way home: %.2f m off, at most %.1f" % [w.stone_at[0].distance_to(home), far])
	_fly_as(Pilot.ICE_COMET)
	_step(30)
	var v: float = m.pilot.speed
	m.fly_override = {"up": true}
	_step(60)
	ok(m.pilot.speed > v + 3.0 and w.ear.heard.shove > 0, "a push on the button")
	m.fly_override = {"steer": Vector2.ZERO}
	_step(300)
	ok(absf(m.pilot.speed - 10.5) < 0.8, "and back to an easy pace")


func _birds() -> void:
	_enter()
	_step(20)
	var any := false
	for q in range(3, w.actors.streak_buf.size(), 16):
		any = any or w.actors.streak_buf[q] != 0.0
	ok(any and w.actors.streak_mm.visible_instance_count > 300, "trails behind the birds")
	# crowd some of those that can be stars in a picture
	var f: Flock = m.flock
	var at := Vector3(0, 90, 40)
	var hop: int = maxi(1, f.n / 96)
	for k in 96:
		var i: int = k * hop
		f.px[i] = 500.0 + k * 40.0
		f.landed[i] = 0
	for k in 12:
		var i: int = k * hop
		var a := TAU * k / 12.0
		f.px[i] = at.x + sin(a) * 7.5
		f.py[i] = at.y + cos(a * 3.0)
		f.pz[i] = at.z + cos(a) * 7.5
	w.actors.links.clear()
	for k in 6:
		w.actors._constellations()
	ok(w.actors.line_count >= 6 and w.actors.line_count <= 260, "birds near each other are joined: %d" % w.actors.line_count)
	_enter()
	_step(120)
	ok(w.actors.line_count >= 6 and w.actors.line_count <= 260, "lines in the flock: %d" % w.actors.line_count)
	# landing on the rim of a crater
	var landed := 0
	for spot: Vector3 in w.world.perches.slice(0, 6):
		_fly_as(Pilot.BIRD, spot + Vector3(0, 7, 16), 0.0)
		m.pilot.landing.toggle(m.pilot, w.ground)
		for i in 900:
			m._process(DT)
			_look_level("landing")
			if m.pilot.landing.state == m.pilot.landing.REST:
				landed += 1
				break
		var p: Vector3 = m.pilot.pos
		ok(p.y >= w.ground.support(p) - 0.05 and absf(w.flight.clearance(p)-w.flight.feet(m.pilot))<0.03, "sits on the ground")
	ok(landed == 6, "lands on the rims: %d of six" % landed)
	m.fly_override = {"up": true}
	_step(30)
	ok(m.pilot.landing.state == m.pilot.landing.AIR and m.pilot.gentle == Pilot.MOON_BIRD or m.pilot.landing.state != m.pilot.landing.REST, "and takes off again")
	m.fly_override = {}
	m.stop_flying()


# The fourth one keeps to the same promises as the others, and to its own.
func _fourth() -> void:
	_enter()
	var it: Node3D = w.actors.fourth
	ok(not it.visible, "the fourth is hidden until asked for")
	_fly_as(Pilot.SURPRISE)
	_step(30)
	ok(it.visible and it.position.distance_to(m.pilot.pos) < 0.01, "the fourth is where you are")
	ok(it.triangles <= 2200 and it.triangles > 500, "the fourth is light: %d" % it.triangles)
	var drawn := 0
	for c in it.get_children():
		if c is GeometryInstance3D:
			drawn += 1
			ok(c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow")
	ok(drawn <= 4, "the fourth is few parts: %d" % drawn)
	var pts: PackedVector3Array = it.constellation_points()
	ok(pts.size() == 16, "the fourth's own points")
	for q in pts:
		ok(q.is_finite() and q.distance_to(m.pilot.pos) < 10.0, "near it")
	var guide: Dictionary = it.flock_guide()
	ok(guide.points.size() > 0 and guide.pull > 0.0 and guide.radius >= 16.0, "the fourth leads the flock")
	var ring: Dictionary = it.ring_effect_source()
	ok(ring.active and ring.radius == 34.0 and ring.pos.distance_to(m.pilot.pos) < 0.01, "the fourth and the rings")
	var s: Dictionary = it.sound_params()
	ok(s.a >= 0.0 and s.a <= 1.0 and s.b >= 0.0 and s.b <= 1.0, "the fourth's sound")
	var marks: int = w._trail_i
	var calls: int = w.ear.heard.deep
	var notes: int = w.ear.heard.glass
	_step(60 * 15)
	ok(w._trail_i != marks or w.trail[0].w > 0.0, "marks in the rings")
	ok(w.ear.heard.deep > calls and w.ear.heard.glass > notes, "the fourth is heard")
	var bright := 0.0
	m.fly_override = {"up": true}
	for i in 60:
		m._process(DT)
		bright = maxf(bright, it.glow_up)
	ok(bright > 0.5, "its button")
	m.fly_override = {"steer": Vector2(1, 0)}
	var most := 0.0
	for i in 240:
		m._process(DT)
		most = maxf(most, absf(it.lean))
		_look_level("the fourth, turning")
	ok(most > 0.05 and most <= 0.345, "it leans a little: %.2f" % most)
	var us := Time.get_ticks_usec()
	for i in 300:
		it.step(DT, m.pilot, false, false)
	var each := (Time.get_ticks_usec() - us) / 300.0
	t._p("moon fourth step %.0f us, parts %d, triangles %d" % [each, drawn, it.triangles])
	m.fly_override = {}
	m.stop_flying()
	_step(2)
	ok(not it.visible and not it.ring_effect_source().active, "the fourth goes when you stop")


# ---------------------------------------------------------------- switches and secrets

func _switches() -> void:
	_enter()
	var box := func(k: int) -> BaseButton:
		var c: Node = m.moon_toggles[k]
		return c if c is BaseButton else c.find_children("*", "BaseButton", true, false)[0]
	for k in 2:
		box.call(k).button_pressed = true
	ok(m.moon_less_dust and m.moon_less_glow, "the two switches")
	ok(w.dust.amount_ratio <= 0.3, "less dust")
	ok(m.env.glow_intensity <= 0.25, "less glow")
	var cfg := ConfigFile.new()
	cfg.load(m.settings_path)
	ok(cfg.get_value("moon", "less_dust", false) and cfg.get_value("moon", "less_glow", false), "both are remembered")
	m.moon_less_dust = false
	m.moon_less_glow = false
	m.load_settings()
	ok(m.moon_less_dust and m.moon_less_glow, "and read again")
	m.set_place(m.MARSH)
	_calm_down()
	m.set_place(m.MOON)
	ok(m.env.glow_intensity <= 0.25 and w.dust.amount_ratio <= 0.3, "still so on the next visit")
	for k in 2:
		box.call(k).button_pressed = false
	ok(w.dust.amount_ratio == 1.0 and m.env.glow_intensity > 0.5 and not m.moon_less_dust, "and back")


func _secrets() -> void:
	_enter()
	# hovering over the middle crater
	_fly_as(Pilot.BIRD, Vector3(0, 27, 0))
	var notes: int = w.ear.heard.note
	var lit := 0.0
	for i in 60 * 7:
		m.pilot.pos = Vector3(sin(i * 0.02) * 5.0, 27, cos(i * 0.02) * 5.0)
		m.pilot.speed = 6.0
		w._secrets(DT)
		if i == int(60 * 3.5):
			ok(w.sing[1] > 0.5 and w.ear.heard.note > notes, "the singing crater wakes")
		for k in range(1, 8):
			lit = maxf(lit, w.sing[k])
	ok(w.sing[7] > 0.4 and w.ear.heard.note >= notes + 7, "all seven sing")
	# a wish on a comet
	w._move_comets(DT)
	for i in 3:
		w.comet_wish[i] = 0.0
	var wishes: int = w.wishes
	m.pilot.pos = w.comets[0].position + Vector3(0, 6, 0)
	w._move_comets(DT)
	ok(w.wishes == wishes + 1 and w.comet_wish[0] > 7.0, "a wish on a comet")
	w._move_comets(DT)
	ok(w.wishes == wishes + 1, "one wish at a time")
	for i in w.comets.size():
		for a in 60:
			var at: Vector3 = w.comet_spot(i, TAU * a / 60.0)
			ok(w.flight.clearance(at) > 6.0 and Vector2(at.x, at.z).length() < 215.0, "comets stay clear")
	# the lamp in the old wreck
	_fly_as(Pilot.STAR, w.world.lanterns[0] + Vector3(0, 10, 10))
	for i in 180:
		w._secrets(DT)
	ok(w.lamp[1] > 0.8, "the old lamp wakes")
	m.stop_flying()
	for i in 60 * 22:
		w._secrets(DT)
	ok(w.lamp[1] < 0.05, "and sleeps again")


func _roost() -> void:
	_enter()
	m.start_roost()
	for i in 60 * 45:
		m._process(1.0 / 30.0)
		if m.flock.landed_count >= m.flock.n:
			break
	ok(m.flock.landed_count > m.flock.n * 0.9, "the birds sleep among the crystals: %d of %d" % [m.flock.landed_count, m.flock.n])
	var under := 0
	for i in range(0, m.flock.n, 7):
		if m.flock.landed[i] == 1 and m.flock.py[i] < w.ground.height(m.flock.px[i], m.flock.pz[i]) - 0.5:
			under += 1
	ok(under == 0, "none inside the ground: %d" % under)
	m.new_evening()
	_step(5)


# ---------------------------------------------------------------- rocks and crystals that sing

# Puts whoever is flying somewhere and lets only the singing and the surprises go on.
func _be(at: Vector3, k := 1) -> void:
	m.pilot.pos = at
	for i in k:
		w.play.step(DT)


func _rested() -> void:
	_be(Vector3(0, 400, 0), 60 * 26)


func _song() -> void:
	_enter()
	_fly_as(Pilot.BIRD)
	var play: Node3D = w.play
	# D, E, G, A and B: any of them goes with any other, in any order
	var good := [2, 4, 7, 9, 11]
	for f: float in play.NOTES + w.ear.GLASS_NOTES + [w.ear.DROP, w.ear.PLUCK]:
		var half := 69.0 + 12.0 * log(f / 440.0) / log(2.0)
		ok(absf(half - roundf(half)) < 0.05 and int(roundf(half)) % 12 in good, "%.1f fits the song" % f)
	ok(play.pitch(0) == play.NOTES[0], "Golden Hour: played as written")
	ok(play.singers.size() == w.world.crystals.size() + w.world.boulders.size() and play.singers.size() > 80, "%d of them can sing" % play.singers.size())
	var hues := {}
	for s: Dictionary in play.singers:
		hues[play.colour(s.note)] = true
		ok(s.note >= 0 and s.note < play.NOTES.size(), "each has a note")
	ok(hues.size() == 5, "one colour for each of the five notes: %d" % hues.size())
	_rested()
	# come close to one crystal
	var one: Dictionary = play.singers[9]
	var glyphs: int = play.glyphs
	var sung: int = play.sung
	var heard: int = w.ear.heard.sing
	var near: Vector3 = one.at + Vector3.UP * (one.room + play.NEAR + 6.0)
	_be(near, 10)
	ok(one.lit == 0.0, "it waits until you are close")
	near = one.at + Vector3.UP * (one.room + 3.0)
	var top := 0.0
	var jump := 0.0
	var was := 0.0
	for i in 40:
		_be(near)
		jump = maxf(jump, absf(one.lit - was))
		was = one.lit
		top = maxf(top, one.lit)
	ok(play.sung > sung and w.ear.heard.sing > heard, "it sings when you come close")
	ok(play.glyphs >= glyphs + 2, "notes float up: %d" % (play.glyphs - glyphs))
	ok(top > 0.6, "it lights up: %.2f" % top)
	ok(jump < 0.12, "it swells and does not flash: %.3f in one frame" % jump)
	var c: Color = play.colour(one.note)
	var q: Array = w.world.crystals[one.crystal]
	_be(near)
	var shown: Color = play.halo_mm.get_instance_custom_data(9) if DisplayServer.get_name() != "headless" else Color(c.r, c.g, c.b, one.lit)
	ok(absf(shown.r - c.r) + absf(shown.g - c.g) + absf(shown.b - c.b) < 0.02, "in the colour of its note")
	# staying there does not set it off again; leaving and coming back does
	_be(near, 60 * 8)
	ok(one.lit < 0.05, "and goes out again")
	var before: float = one.t
	_be(near, 60 * 20)
	ok(one.t >= before, "it does not nag while you stay")
	_rested()
	one.t = 99.0
	_be(near, 20)
	ok(one.t < 1.0, "it sings again when you come back")
	# and the loose rocks as well
	_rested()
	var k: int = w.world.crystals.size() + 4
	var rock: Dictionary = play.singers[k]
	_be(w.stone_at[4] + Vector3.UP * (rock.room + 3.0), 40)
	ok(w.stone_lit[4] > 0.5, "a loose rock lights up too: %.2f" % w.stone_lit[4])
	# the star calls and the ones close by answer
	_rested()
	_fly_as(Pilot.STAR, Vector3(0, 40, 0))
	sung = play.sung
	play.answer(Vector3(0, 40, 0))
	_be(Vector3(0, 40, 0), 200)
	ok(play.sung - sung >= 7, "the crystals answer the star: %d" % (play.sung - sung))
	# nobody flies: one sings by itself now and then
	m.stop_flying()
	sung = play.sung
	for i in 60 * 40:
		play.step(1.0 / 60.0)
	ok(play.sung - sung >= 2 and play.sung - sung <= 12, "now and then one by itself: %d in 40 s" % (play.sung - sung))


func _surprises() -> void:
	_enter()
	_fly_as(Pilot.BIRD)
	var play: Node3D = w.play
	var seen: Dictionary = play.seen
	_rested()
	# through the arch: all twelve, one after the other
	var out := Vector3(World.ARCH.x, 0, World.ARCH.z).normalized()
	var way := Vector3(-out.z, 0, out.x)
	var mid: Vector3 = World.ARCH + Vector3.UP * 1.0
	var was: int = seen.arch
	var sung: int = play.sung
	for i in 90:
		_be(mid + way * (i * 0.3 - 13.5))
	ok(seen.arch == was + 1, "the arch notices you")
	_be(mid + way * 14.0, 120)
	ok(play.sung - sung >= 12, "all of it sings: %d" % (play.sung - sung))
	# through the veil of dust
	_rested()
	was = seen.ripple
	for i in 60:
		_be(Vector3(190, World.RING_Y + 3.0 - i * 0.1, 0))
	ok(seen.ripple == was + 1 and w.ear.heard.drop > 0, "a ring runs out in the veil")
	# low over a crater, by a wreck, up to a crystal adrift
	_rested()
	was = seen.crater
	var c: Array = World.CRATERS[3]
	_be(Vector3(c[0], w.world.height_at(c[0], c[1]) + 8.0, c[1]), 5)
	ok(seen.crater == was + 1, "a crater says hello")
	was = seen.wreck
	_be(World.W2 + Vector3.UP * 12.0, 5)
	ok(seen.wreck == was + 1 and w.ear.heard.ship > 0, "the wreck answers")
	was = seen.lights
	_be(play.singers[20].at + Vector3.UP * (play.singers[20].room + 4.0), 5)
	ok(seen.lights > was, "lights wake round a crystal in the ice")
	# touching something, and slipping past
	_rested()
	was = seen.touch
	play.touch(Vector3(1, 0, 0), Vector3.ZERO)
	play.touch(Vector3(1, 0, 0.1), Vector3.ZERO)
	ok(seen.touch == was + 1 and w.ear.heard.tok > 0, "one sound for one touch")
	was = seen["pass"]
	m.pilot.speed = 14.0
	play.passing(Vector3(50, 0, 0), 2.0)
	ok(seen["pass"] == was + 1 and w.ear.heard.swish > 0, "a breath of air when you slip past")
	ok(play._later.size() < 14 and w.ear._plucks.size() < 14, "no notes pile up")


func _trail() -> void:
	_enter()
	var play: Node3D = w.play
	var life := {}
	var many := {}
	for how in ["slower", "faster"]:
		_fly_as(Pilot.STAR, Vector3(0, 90, 0))
		m.fly_override = {"steer": Vector2.ZERO, how: 1.0}
		_step(60 * 4)
		var sparks: int = play.sparks
		_step(60)
		life[how] = w.actors.trail_life
		many[how] = play.sparks - sparks
	ok(life.faster > life.slower * 1.4, "faster is longer: %.1f and %.1f seconds" % [life.slower, life.faster])
	ok(many.faster > many.slower and many.faster > 100, "more sparkles: %d and %d in a second" % [many.slower, many.faster])
	ok(many.faster * 4.6 < play.SPARKS, "there are enough of them")
	var spiral: int = play.seen.spiral
	var curls: int = play.curls
	m.fly_override = {"steer": Vector2.ZERO}
	_step(120)
	ok(play.seen.spiral == spiral and play.curls > curls, "curls roll off, no spiral straight ahead")
	m.fly_override = {"steer": Vector2(1, 0)}
	_step(120)
	ok(play.seen.spiral > spiral, "a sharp turn throws off a spiral")
	_look_level("in the trail")
	m.stop_flying()


# "less motion" calms all of the new things as well, and the switch for sound silences them.
func _calm_play() -> void:
	_enter()
	var play: Node3D = w.play
	var was: bool = m.calm.less_motion
	var got := {}
	for calm in [false, true]:
		m.calm.less_motion = calm
		_fly_as(Pilot.STAR, Vector3(0, 90, 0))
		m.fly_override = {"steer": Vector2(1, 0), "faster": 1.0}
		var a := [play.sparks, play.curls, play.seen.spiral]
		_step(180)
		got[calm] = [play.sparks - a[0], play.curls - a[1], play.seen.spiral - a[2]]
		ok(play.spark_mat.get_shader_parameter("sway") == (0.12 if calm else 1.0), "sparkles sway less")
		ok(w.actors.swirl_mat.get_shader_parameter("swirl") == (0.2 if calm else 1.0), "the trail winds less")
	ok(got[true][0] < got[false][0] * 0.4 and got[true][1] < got[false][1] * 0.5 and got[true][2] == 0, "less of everything: %s and %s" % [got[false], got[true]])
	m.calm.less_motion = was
	m.stop_flying()


# ---------------------------------------------------------------- sound

func _sounds() -> void:
	_enter()
	var bus: int = AudioServer.get_bus_index("Ringed Moon")
	var on: bool = m.sound.on
	m.sound.on = false
	w.ear.step(DT)
	ok(bus > 0 and AudioServer.is_bus_mute(bus), "silent when sound is off")
	m.sound.on = true
	w.ear.step(DT)
	ok(not AudioServer.is_bus_mute(bus) and w.ear.air.playing and m.sound.hush, "its own air, and none of the marsh")
	for kind in ALL:
		_fly_as(kind)
		for i in 120:
			w.ear.step(DT)
		for who in w.ear.hums:
			ok(w.ear.hums[who].playing == (who == kind), "a hum for " + WHO[who])
	ok(w.ear._queue.size() < 12, "no notes pile up")
	m.stop_flying()
	m.set_place(m.MARSH)
	ok(AudioServer.is_bus_mute(bus) and not w.ear.air.playing and not m.sound.hush, "quiet when you leave")
	for who in w.ear.hums:
		ok(not w.ear.hums[who].playing, "no hum when you leave")
	m.sound.on = on
	for file in DirAccess.get_files_at("res://moon_sounds"):
		if not file.ends_with(".wav") and not file.ends_with(".wav.import"):
			continue
		var s: AudioStreamWAV = load("res://moon_sounds/" + file.trim_suffix(".import"))
		var play := s.instantiate_playback()
		play.start()
		var top := 0.0
		for q: Vector2 in play.mix_audio(1.0, mini(int(s.get_length() * 44100.0), 400000)):
			top = maxf(top, maxf(absf(q.x), absf(q.y)))
		ok(top > 0.2 and top < 0.95, "a clean sound: %s %.2f" % [file, top])


# ---------------------------------------------------------------- many visits

func _memory() -> void:
	var tree: SceneTree = t.get_tree()
	var tour := [m.MARSH, m.CITY, m.LAKE, m.MEADOW, m.WONDER, m.FOREST, m.WEST, m.MOON]
	for i in 24:
		m.set_place(tour[i % 8])
		if m.place == m.MOON:
			m.fly_by_moon(ALL[(i / 8) % 4])
		m._process(DT)
		await tree.process_frame
	m.set_place(m.MARSH)
	await t._wait(0.3)
	var before: Array = t._memory()
	for i in 120:
		m.set_place(tour[i % 8])
		if m.place == m.MOON:
			m.fly_by_moon(ALL[(i / 8) % 4])
		m._process(DT)
		await tree.process_frame
	m.set_place(m.MARSH)
	await t._wait(0.3)
	var after: Array = t._memory()
	t._p("moon memory before %s after %s" % [str(before), str(after)])
	ok(after[0] - before[0] < 512 * 1024 and after[1] <= before[1] + 4 and after[3] == before[3], "memory flat over many visits")
