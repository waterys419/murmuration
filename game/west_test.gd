extends RefCounted
## Self test of Dry Feather: the town, the dust, the horse, and above all that nothing outside of
## it changes. Run by selftest.gd.

const West := preload("res://west.gd")
const Dust := preload("res://west_dust.gd")
const DT := 1.0 / 60.0

var t: Node  # the self test
var m: Node
var w: Node
var rng := RandomNumberGenerator.new()


func ok(yes: bool, label: String) -> void:
	if not yes:
		t._p("FAIL west " + label)
		t.failures += 1


func run(from: Node) -> void:
	t = from
	m = t.m
	w = m.west
	rng.seed = 4
	var was_auto: bool = m.auto_evening
	m.auto_evening = false
	m.stop_flying()
	m.set_place(m.CITY)
	m.set_place(m.MARSH)
	m.set_sky(m.ORDER.front())
	m.ev = 0.0
	# everyone awake and in the air, whatever was tried before
	m.phase = m.FLY
	m.phase_t = 0.0
	m.flock.lift_off()
	m.flock.set_count(3120)
	# all of it, or only a third with --westpart=1 to 3, so that they can run side by side
	var part := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--westpart="):
			part = int(a.get_slice("=", 1))
	if part in [0, 1]:
		_doors_open_and_shut()
		_town()
		_switching()
		_gaits()
		_jump_and_rear()
		_train()
		_driving()
	if part in [0, 2]:
		_walls()
		_camera()
		_dust()
		_storm()
		_shooting()
		_aiming()
		_counting()
		_solid_rocks()
	if part in [0, 3]:
		_sounds()
		_alone()
		_flock()
		_sheriff()
		_settings()
		_roost()
		await _memory()
	m.set_place(m.MARSH)
	m.set_sky(m.ORDER.front())
	m.auto_evening = was_auto
	t._p("west checks complete")


# Everything in the world that Dry Feather could have touched, as text.
func _world() -> Dictionary:
	var out := {}
	for thing in [["env", m.env], ["sun", m.sun]]:
		for q in thing[1].get_property_list():
			if q.usage & PROPERTY_USAGE_STORAGE and q.type in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_COLOR, TYPE_VECTOR3]:
				out[thing[0] + "." + q.name] = thing[1].get(q.name)
	var f: Flock = m.flock
	for key in ["lift", "floor_h", "roost_c", "roost_r", "perch_at", "follow", "roam", "hurry", "org", "n"]:
		out["flock." + key] = f.get(key)
	for key in ["marsh", "rooftops", "lake", "city_mirror", "marsh_mirror", "lake_mirror", "water_plane", "rain"]:
		out[key] = m.get(key).visible
	out["sky"] = m.env.sky.sky_material
	out["ground"] = m.grounds[m.place]
	out["near"] = m.cam.near
	out["far"] = m.cam.far
	out["fov"] = m.cam.fov
	for k in m.sky_buttons:
		out["label " + k] = m.sky_buttons[k].text
	return out


func _calm_down() -> void:
	for i in 40:
		m._apply_sky(1.0)


# Go to each other place, look at everything, spend a while in Dry Feather, come back, look again.
func _doors_open_and_shut() -> void:
	ok(not w.town.visible and not w.out_there.visible, "hidden at first")
	ok(not m.dust_row.visible and not m.ride_btn.visible, "its menu rows hidden elsewhere")
	for where in [m.MARSH, m.CITY, m.LAKE, m.MEADOW, m.WONDER, m.FOREST]:
		m.set_place(where)
		_calm_down()
		var before := _world()
		var button: Button = m.place_buttons[m.WEST]
		button.pressed.emit()
		ok(m.place == m.WEST and button.button_pressed and w.here and w.town.visible, "its button, from " + where)
		ok(not m.marsh.visible and not m.rooftops.visible and not m.lake.visible and not m.water_plane.visible, "other scenery hidden")
		ok(m.dust_row.visible and m.ride_btn.visible, "its menu rows")
		w.dust.call_storm()
		w.start_ride()
		w.ride = {"want": Vector2(0.2, 1), "pace": 2}
		for i in 500:
			w.step(0.1)
			m._apply_sky(0.1)
		ok(w.dust.storm > 0.5, "a storm while away")
		m.set_place(where)
		_calm_down()
		ok(not w.riding and not w.town.visible and not w.out_there.visible, "gone again")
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
		w.dust.storm = 0.0
		w.dust._storm_t = 0.0
		m.set_place(m.MARSH)
	w.ride = {}


func _enter() -> void:
	m.set_place(m.MARSH)
	m.set_place(m.WEST)
	w.dust.storms = false
	w.dust.storm = 0.0
	w.dust._storm_t = 0.0
	w.set_dust(Dust.LOTS, false)
	w.ride = {}


func _town() -> void:
	_enter()
	var words := {}
	for k in m.sky_buttons:
		words[m.sky_buttons[k].text] = true
		m.set_sky(k)
		m._apply_sky(5.0)
		ok(not m.rain.emitting and not m.snow.emitting, "no rain or snow in " + w.label(k))
	ok(words.size() == 4 and words.has("dust storm"), "its own names for the skies")
	m.set_sky(m.ORDER.front())
	_calm_down()
	w.dust._storm_t = 0.0
	w.dust.storm = 0.0
	# the birds' map of the place covers the town, and there is street to land on
	var g: RefCounted = m.grounds[m.WEST]
	var checked := 0
	var over := 0
	var worst := 0.0
	var at := Vector3.ZERO
	for piece: Mesh in w.west.pieces:
		var v: PackedVector3Array = piece.get_faces()
		for i in range(0, v.size(), 5):
			var q := West.to_world(v[i])
			if q.y < 3.0:
				continue
			checked += 1
			var top := 0.0
			for o: Vector2 in [Vector2.ZERO, Vector2(1.3, 0), Vector2(-1.3, 0), Vector2(0, 1.3), Vector2(0, -1.3)]:
				top = maxf(top, g.height(q.x + o.x, q.z + o.y))
			if top < q.y - 1.2:
				over += 1
				if q.y - top > worst:
					worst = q.y - top
					at = v[i]
	t._p("town points above the birds' map: %d of %d, worst %.1f at %s" % [over, checked, worst, str(at)])
	ok(checked > 1000 and over * 30 < checked, "the birds' map covers the houses")
	var street := West.to_world(Vector3(0, 0, -40))
	ok(g.height(street.x, street.z) < 0.3, "an open street")
	ok(w.west.perches.size() > 2000, "room for the flock to roost (%d)" % w.west.perches.size())


func _switching() -> void:
	_enter()
	ok(not w.riding, "you arrive as you were")
	t._key(KEY_H)
	ok(w.riding and Presence.last_activity.get("state") == "riding the horse with no name", "H gets on")
	m._process(DT)
	t._key(KEY_H)
	ok(not w.riding and m.pilot.mode == m.Pilot.NONE and Presence.last_activity.get("state") == "flying as the wind", "H gets off, back to watching")
	for kind in [m.Pilot.BIRD, m.Pilot.HAWK]:
		m.start_flying(kind)
		t._key(KEY_H)
		ok(w.riding and m.pilot.mode == m.Pilot.NONE, "from the sky to the saddle")
		m._process(DT)
		t._key(KEY_H)
		ok(not w.riding and m.pilot.mode == kind, "and back to the same bird")
		t._key(KEY_H)
		t._key(KEY_0)
		ok(not w.riding and m.pilot.mode == m.Pilot.NONE, "0 leaves for watching")
	t._tap(JOY_BUTTON_BACK)
	ok(w.riding, "Back on a controller gets on")
	t._tap(JOY_BUTTON_BACK)
	ok(not w.riding, "and off")
	m._use_pad(false)
	m.ride_btn.get_child(0).pressed.emit()
	ok(w.riding, "the menu button")
	t._key(KEY_1)
	ok(not w.riding and m.pilot.mode == m.Pilot.BIRD, "1 from the saddle flies")
	m.stop_flying()
	m.set_place(m.LAKE)
	t._key(KEY_H)
	ok(not w.riding, "H does nothing elsewhere")
	# held keys drive him
	_enter()
	w.start_ride()
	w.horse.put(Vector3(0, 0, 0), 0.0)
	for keys in [[KEY_W], [KEY_W, KEY_SHIFT]]:
		for k in keys:
			t._hold(k, true)
		for i in 240:
			w.step(DT)
		for k in keys:
			t._hold(k, false)
		if keys.size() == 1:
			ok(absf(w.horse.speed - 3.9) < 0.3, "W trots (%.1f)" % w.horse.speed)
		else:
			ok(w.horse.speed > 8.0, "W with Shift gallops (%.1f)" % w.horse.speed)
	w.stop_ride()


func _go(want: Vector2, pace: int, sec: float) -> void:
	w.ride = {"want": want, "pace": pace}
	for i in int(sec / DT):
		w.step(DT)
		w.camera(DT)


# He takes time to get going and room to stop, and his hooves never slide.
func _gaits() -> void:
	_enter()
	w.start_ride()
	var h: Node3D = w.horse
	var said := ""
	for row in [[0, 1.7, 0.02], [1, 3.9, 0.03], [2, 10.4, 0.05]]:
		h.put(Vector3(0, 0, 10), 0.0)
		_go(Vector2.ZERO, 0, 0.5)
		h.slip = 0.0
		h.stretch = 0.0
		var took := 0.0
		w.ride = {"want": Vector2(0, 1), "pace": row[0]}
		while h.speed < row[1] * 0.95 and took < 12.0:
			w.step(DT)
			took += DT
		_go(Vector2(0, 1), row[0], 1.5)
		var from: Vector3 = h.pos
		var stop := 0.0
		w.ride = {"want": Vector2.ZERO, "pace": 0}
		while h.speed > 0.05 and stop < 14.0:
			w.step(DT)
			stop += DT
		var room: float = from.distance_to(h.pos)
		said += " %.1f m/s in %.1f s, stops in %.1f m, slip %.3f, reach %.3f;" % [row[1], took, room, h.slip, h.stretch]
		ok(took > 0.7 and took < 8.0, "takes time to reach pace %d (%.1f s)" % [row[0], took])
		ok(h.slip < row[2] and h.stretch < 0.06, "hooves stay where they are put, pace %d (%.3f, %.3f)" % [row[0], h.slip, h.stretch])
	t._p("gaits:" + said)
	h.put(Vector3(0, 0, 0), 0.0)
	_go(Vector2(0, -1), 1, 3.0)
	ok(h.speed < -0.4 and h.pos.z > 0.5, "backs up")
	h.put(Vector3(0, 0, 0), 0.0)
	h.slip = 0.0
	_go(Vector2(1, 0), 1, 4.0)
	ok(absf(angle_difference(0.0, h.yaw)) > 1.0 and Vector2(h.pos.x, h.pos.z).length() < 1.5 and h.slip < 0.03, "turns where he stands (%.2f)" % h.slip)
	_go(Vector2.ZERO, 0, 2.0)


func _jump_and_rear() -> void:
	var h: Node3D = w.horse
	h.put(Vector3(0, 0, 0), 0.0)
	_go(Vector2(0, 1), 2, 4.0)
	t._key(KEY_SPACE)
	var top := 0.0
	var air := 0.0
	for i in 150:
		w.step(DT)
		top = maxf(top, h.air_y if h.in_air else 0.0)
		air += DT if h.in_air else 0.0
	ok(top > 0.7 and top < 2.2 and air > 0.35 and air < 1.4 and not h.in_air, "jumps (%.2f m, %.2f s)" % [top, air])
	_go(Vector2.ZERO, 0, 5.0)
	t._key(KEY_R)
	var up := 0.0
	var where: Vector3 = h.pos
	for i in 330:
		w.step(DT)
		up = maxf(up, h.rear_k)
	ok(up > 0.9 and h.rear_k < 0.05 and h.rear_t < 0.0 and h.pos.distance_to(where) < 0.6, "rears up and comes down (%.2f)" % up)
	t._p("jump %.2f m high, %.2f s in the air" % [top, air])


# Ride about blindly for minutes: never through a wall, never out of the world.
func _walls() -> void:
	_enter()
	w.start_ride()
	var h: Node3D = w.horse
	var bad := 0
	var worst := 0.0
	var at := Vector3.ZERO
	var far := 0.0
	var boards := 0
	var starts := [Vector3(0, 0, -5), Vector3(8, 0, -60), Vector3(-10.6, 0, -20), Vector3(10.6, 0, -40), Vector3(22, 0, -135), Vector3(0, 0, 30), Vector3(-4, 0, -90), Vector3(14, 0, 0), Vector3(-100, 0, 0), Vector3(120, 0, -120), Vector3(40, 0, 95)]
	for from: Vector3 in starts:
		h.put(w.west.push_out(from, 0.9, 0.0), rng.randf() * TAU)
		for leg in 14:
			w.ride = {"want": Vector2(rng.randf_range(-1, 1), 1.0 if rng.randf() < 0.85 else -1.0), "pace": rng.randi() % 3}
			if rng.randf() < 0.3:
				w.jump()
			for i in 90:
				w.step(1.0 / 40.0)
				if h.in_air:
					continue
				var out: Vector3 = w.west.push_out(h.pos, 0.3, 0.0)
				var into := Vector2(out.x - h.pos.x, out.z - h.pos.z).length()
				if into > worst:
					worst = into
					at = h.pos
				bad += 1 if into > 0.06 else 0
				boards += 1 if w.west.floor_at(h.pos.x, h.pos.z).y > 0.5 else 0
			var out_w := West.to_world(h.pos)
			far = maxf(far, Vector2(out_w.x, out_w.z).length())
	ok(bad == 0, "never inside a wall (%d times, %.2f m at %s)" % [bad, worst, str(at)])
	ok(boards > 20, "rides on the boards too")
	h.put(Vector3(0, 0, 60), PI)
	_go(Vector2(0, 1), 2, 45.0)
	var end := West.to_world(h.pos)
	ok(maxf(far, Vector2(end.x, end.z).length()) <= w.LIMIT + 1.0, "never past the edge")


# No bounce, no lean, no whipping round. This is what keeps it easy on the stomach.
func _camera() -> void:
	_enter()
	w.start_ride()
	var h: Node3D = w.horse
	h.put(Vector3(0, 0, 0), 0.0)
	w.ride_dist = 10.4
	w.camera(1.0)
	var last_yaw: float = w.cam_yaw
	var last_turn := 0.0
	var fastest := 0.0
	var sharpest := 0.0
	var tilt := 0.0
	var last: Vector3 = m.cam.global_position
	var up_speed := 0.0
	var lurch := 0.0
	var inside := 0
	for leg in 40:
		var roll := rng.randf()
		w.ride = {"want": Vector2(rng.randf_range(-1, 1), 1.0 if roll < 0.8 else -1.0), "pace": rng.randi() % 3}
		if roll < 0.3:
			w.jump()
		elif roll > 0.85:
			w.rear()
		for i in 120:
			w.step(DT)
			w.camera(DT)
			var rate: float = angle_difference(last_yaw, w.cam_yaw) / DT
			fastest = maxf(fastest, absf(rate))
			sharpest = maxf(sharpest, absf(rate - last_turn) / DT)
			last_turn = rate
			last_yaw = w.cam_yaw
			tilt = maxf(tilt, absf(m.cam.global_basis.x.y))
			var p: Vector3 = m.cam.global_position
			up_speed = maxf(up_speed, absf(p.y - last.y) / DT)
			lurch = maxf(lurch, p.distance_to(last) / DT)
			last = p
			if w.west.push_out(West.to_town(p), 0.02, West.to_town(p).y).distance_to(West.to_town(p)) > 0.03:
				inside += 1
	t._p("riding camera: turns %.2f rad/s at most, eased by %.1f rad/s2, tilt %.4f, up and down %.2f/s, moves %.0f/s, in a wall %d frames" % [fastest, sharpest, tilt, up_speed, lurch, inside])
	ok(fastest <= 1.15 and sharpest < 12.0, "turns softly")
	ok(tilt < 0.0005, "always level")
	ok(up_speed < 6.0, "no bounce")
	ok(lurch < 34.0, "no lurch")
	ok(inside < 90, "stays out of the walls")
	# at a steady gallop, a jump does not move the picture up or down at all
	h.put(Vector3(0, 0, 40), 0.0)
	w.camera(1.0)
	_go(Vector2(0, 1), 2, 3.0)
	w.jump()
	var lo := INF
	var hi := -INF
	for i in 120:
		w.step(DT)
		w.camera(DT)
		lo = minf(lo, m.cam.global_position.y)
		hi = maxf(hi, m.cam.global_position.y)
	ok(hi - lo < 0.02, "a jump leaves the picture still (%.3f)" % (hi - lo))


func _dust() -> void:
	_enter()
	w.start_ride()
	var h: Node3D = w.horse
	var made := []
	for level in 4:
		m.dust_buttons[level].pressed.emit()
		ok(w.dust_level == level and w.dust.level == level, "dust button %d" % level)
		ok(m.env.volumetric_fog_enabled == (level >= Dust.SOME), "beams of light at %d" % level)
		h.put(Vector3(0, 0, 0), 0.0)
		_go(Vector2(0, 1), 2, 1.0)
		_go(Vector2(0, 1), 2, 3.0)
		made.append(w.dust._puffs.visible_instance_count)
	ok(made[0] == 0 and made[1] < made[2] and made[2] < made[3], "each level has more dust %s" % str(made))
	h.put(Vector3(0, 0, 30), 0.0)
	_go(Vector2(0, 1), 2, 4.0)
	var was: int = w.dust.made
	_go(Vector2(0, 1), 2, 3.0)
	var fast: int = w.dust.made - was
	was = w.dust.made
	h.put(Vector3(0, 0, 0), 0.0)
	_go(Vector2(0, 1), 0, 3.0)
	ok(fast > (w.dust.made - was) * 2, "a gallop raises more (%d) than a walk (%d)" % [fast, w.dust.made - was])
	w.stop_ride()
	# a low flock stirs it up
	var f: Flock = m.flock
	was = w.dust.made
	for i in f.n:
		f.px[i] = rng.randf_range(-12, 12)
		f.pz[i] = rng.randf_range(-60, 60)
		f.py[i] = rng.randf_range(2.0, 6.0)
		f.landed[i] = 0
	for i in 60:
		w.after_flock()
	ok(w.dust.made - was > 20, "low wings raise dust (%d)" % (w.dust.made - was))
	# devils and tumbleweeds are about, and keep out of the houses
	var seen := 0
	var stuck := 0
	for i in 3000:
		w.dust.step(0.05, m.cam.global_position)
		seen += 1 if w.dust.devils[0].k > 0.5 else 0
		for d in w.dust.weeds:
			var p := West.to_town(d.at)
			if w.west.push_out(p, 0.1, p.y).distance_to(p) > 0.25:
				stuck += 1
	ok(seen > 600, "dust devils come by (%d)" % seen)
	ok(stuck < 60, "tumbleweeds go round the houses (%d)" % stuck)


# It rolls in, it passes, and the street can always be seen.
func _storm() -> void:
	_enter()
	var d: Node3D = w.dust
	d.storms = true
	d._storm_wait = 1.0
	var thickest := 0.0
	var front := false
	var time := 0.0
	var began := -1.0
	var ended := -1.0
	while time < 160.0:
		w.step(0.1)
		m._apply_sky(0.1)
		time += 0.1
		thickest = maxf(thickest, m.env.fog_density)
		front = front or d.wall.visible
		if d.storm > 0.9 and began < 0.0:
			began = time
		if began > 0.0 and ended < 0.0 and d.storm < 0.02:
			ended = time
	var seen := exp(-thickest * 40.0 * West.SCALE)
	t._p("storm: here after %.0f s, gone after %.0f s, %.0f%% still seen at 40 m, %.0f%% at 100 m" % [began, ended, seen * 100.0, pow(seen, 2.5) * 100.0])
	ok(front and began > 10.0 and ended > began + 30.0, "a storm rolls in and passes")
	ok(seen > 0.35, "you can see where you are going")
	w.set_dust(Dust.NONE, false)
	d.call_storm()
	for i in 400:
		w.step(0.1)
	ok(d.storm == 0.0 and not d.wall.visible, "no storms with the dust off")
	d.storms = false
	w.set_dust(Dust.LOTS, false)


func _sounds() -> void:
	_enter()
	m.sound.on = true
	w.start_ride()
	var h: Node3D = w.horse
	var e: Node = w.ear
	var n: Dictionary = e.heard.duplicate()
	h.put(Vector3(0, 0, -30), 0.0)
	_go(Vector2(0, 1), 1, 3.0)
	ok(e.heard.dirt > n.dirt + 6 and e.heard.wood == n.wood, "hooves on dirt")
	# the gun: never the same shot twice running
	var before := -1
	var kinds := {}
	for k in 40:
		e.shot(Vector3.ZERO)
		ok(e.last_shot != before, "another sound each time")
		before = e.last_shot
		kinds[before] = true
	ok(kinds.size() >= 3 and e.kept["shot_0"].get_length() > 3.0, "%d different shots, with an echo" % kinds.size())
	for p in e.bangs:
		p.stop()
	n = e.heard.duplicate()
	h.put(Vector3(-11.05, 0, 6.0), 0.0)
	_go(Vector2(0, 1), 0, 4.0)
	ok(e.heard.wood > n.wood + 3, "hooves on wood (%d)" % (e.heard.wood - n.wood))
	ok(e.dirt[0] != e.wood[0], "two kinds of hoof sound")
	h.put(Vector3(-6.5, 0, -10.5), 0.0)
	_go(Vector2.ZERO, 0, 6.0)
	ok(e.piano_k > 0.95 and e.duck() < 0.2 and not e.piano.stream_paused, "the piano by the saloon, and the song steps back")
	h.put(Vector3(0, 0, -105), 0.0)
	w.camera(1.0)
	_go(Vector2.ZERO, 0, 8.0)
	ok(e.piano_k < 0.02 and e.duck() > 0.97, "no piano at the far end")
	n = e.heard.duplicate()
	h.put(Vector3(0, 0, -30), 0.0)
	w.camera(1.0)
	w.ride = {"want": Vector2.ZERO, "pace": 0}
	for i in 3000:
		w.step(0.1)
	ok(e.heard.whistle > n.whistle and e.heard.whistle - n.whistle < 7, "the train whistles, but not too often (%d in five minutes)" % (e.heard.whistle - n.whistle))
	ok(e.heard.chuff > n.chuff + 200 and e.heard.boot > n.boot + 40, "the engine puffs, boots walk")
	ok(e.heard.creak > n.creak + 5, "signs creak (%d)" % (e.heard.creak - n.creak))
	w.stop_ride()
	m.start_flying(m.Pilot.BIRD)
	m.pilot.pos = w.bell.global_position + Vector3(3, 0, 0)
	w.step(DT)
	ok(e.heard.bell > n.bell, "the church bell rings when a bird goes by")
	m.stop_flying()
	# the town's own song
	var song: AudioStream = m._place_song()
	ok(song != null and song.loop and song.resource_path.ends_with("high-prairie.mp3") and absf(song.get_length() - 89.0) < 3.0, "High Prairie is the town's song")
	m.set_place(m.MARSH)
	ok(m._place_song() == null and e.duck() == 1.0, "and nobody else's")
	ok(AudioServer.is_bus_mute(e.bus) and not e.wind.playing, "quiet once you leave")
	m.sound.on = false


# With nobody on his back he goes about by himself.
func _alone() -> void:
	_enter()
	var h: Node3D = w.horse
	h.put(Vector3(1, 0, 3), 0.4)
	w.going = false
	w.rest = 1.0
	var went := 0.0
	var still := 0.0
	var ate := 0.0
	var bad := 0
	var box := Rect2(h.pos.x, h.pos.z, 0, 0)
	var last: Vector3 = h.pos
	h.slip = 0.0
	for i in 40 * 420:
		w._wander(1.0 / 40.0)
		h.step(1.0 / 40.0)
		h.steps.clear()
		went += last.distance_to(h.pos)
		last = h.pos
		box = box.expand(Vector2(h.pos.x, h.pos.z))
		still += 1.0 / 40.0 if absf(h.speed) < 0.05 else 0.0
		ate += 1.0 / 40.0 if h.graze > 0.5 else 0.0
		if w.west.push_out(h.pos, 0.3, 0.0).distance_to(h.pos) > 0.06:
			bad += 1
	t._p("alone for seven minutes: walked %.0f m, stood %.0f s, ate or drank %.0f s, over %s, slip %.3f" % [went, still, ate, str(box), h.slip])
	ok(went > 80.0 and still > 60.0 and ate > 15.0, "wanders, rests, eats and drinks")
	ok(box.position.x > -30.0 and box.end.x < 30.0 and box.position.y > -125.0 and box.end.y < 60.0 and bad == 0, "stays about town")
	ok(h.slip < 0.04, "walks without sliding (%.3f)" % h.slip)


# At a gallop the birds keep overhead, and off his back they go home.
func _flock() -> void:
	_enter()
	var f: Flock = m.flock
	f.reset_flock() if f.has_method("reset_flock") else null
	for i in 200:
		w.step(0.04)
		f.step(0.04)
		w.after_flock()
	w.start_ride()
	var h: Node3D = w.horse
	h.put(Vector3(0, 0, -40), 0.0)
	var far := 0.0
	var kept := 0.0
	var n := 0
	for i in 1200:
		w.ride = {"want": Vector2(0.0 if i % 400 < 300 else 0.6, 1), "pace": 2}
		w.step(0.04)
		f.step(0.04)
		w.after_flock()
		if i > 200:
			var at := West.to_world(h.pos)
			var d := Vector2(f.center.x - at.x, f.center.z - at.z).length()
			far = maxf(far, d)
			kept += d
			n += 1
	var low := 0
	for i in f.n:
		if not Vector3(f.px[i], f.py[i], f.pz[i]).is_finite():
			low += 1
	t._p("flock at a gallop: %.0f from the horse, %.0f at most" % [kept / n, far])
	ok(kept / n < 75.0 and far < 160.0 and low == 0, "the flock follows overhead")
	w.stop_ride()
	for i in 900:
		w.step(0.04)
		f.step(0.04)
		w.after_flock()
	ok(Vector2(f.center.x, f.center.z).length() < 130.0 and f.follow.length() < 1.0, "and comes home (%.0f)" % Vector2(f.center.x, f.center.z).length())


# Round the loop, a call at the depot, and never into anybody.
func _train() -> void:
	_enter()
	var tr: Node3D = w.train
	var h: Node3D = w.horse
	var law: Node3D = w.law.man
	h.put(Vector3(0, 0, 0), 0.0)
	tr.at = 100.0
	tr.wait = 0.0
	var stops := 0
	var went := 0.0
	var fastest := 0.0
	var hardest := 0.0
	var last: float = tr.speed
	var off := 0.0
	var time := 0.0
	while went < West.rail_length() * 2.05 and time < 420.0:
		var was: float = tr.at
		tr.step(0.05, [h.pos, law.pos])
		time += 0.05
		went += fposmod(tr.at - was, West.rail_length())
		fastest = maxf(fastest, tr.speed)
		hardest = maxf(hardest, absf(tr.speed - last) / 0.05)
		last = tr.speed
		if tr.calls.has("stop"):
			stops += 1
			var c: Vector3 = (tr.cars[2].pos + tr.cars[3].pos) * 0.5
			ok(absf(c.x - 33.0) < 9.0 and absf(c.z - West.TRACK) < 0.5, "the coaches stand at the platform (%.0f)" % c.x)
		tr.calls.clear()
		for c in tr.cars:
			off = maxf(off, absf(West.rail_gap(c.pos)))
	t._p("train: twice round in %.0f s, %d calls at the depot, %.1f m/s at most, never more than %.2f m off the rails, speed changes %.1f" % [time, stops, fastest, off, hardest])
	ok(stops == 2 and fastest > 6.0 and hardest < 9.0 and off < 0.6, "goes round and calls at the depot")
	# somebody stands on the rails, at a road, on a bend, and right behind the depot
	for at in [200.0, 340.0, 520.0, 5.0]:
		tr.at = fposmod(at - 70.0, West.rail_length())
		tr.speed = tr.FAST
		tr.wait = 0.0
		var on: Vector3 = West.rail_at(at)[0]
		var least := INF
		for i in 1200:
			tr.step(DT, [on])
			var nose: Vector3 = tr.cars[0].pos + tr.cars[0].dir * 5.0
			least = minf(least, nose.distance_to(on))
		ok(least > 1.0 and tr.speed < 0.05, "stops for somebody at %.0f (%.1f m short, %.2f m/s)" % [at, least, tr.speed])
		var here: float = tr.at
		for i in 400:
			tr.step(DT, [])
		ok(fposmod(tr.at - here, West.rail_length()) > 2.0, "and goes on when they are gone")
	# walk into the side of it: you stay outside
	var bad := 0
	for i in 400:
		var c: Dictionary = tr.cars[i % 5]
		var p: Vector3 = c.pos + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
		var q: Vector3 = w.west.push_out(p, 0.4, 0.0)
		if w.west.push_out(q, 0.35, 0.0).distance_to(q) > 0.4:
			bad += 1
	ok(bad < 8, "its sides are solid (%d)" % bad)
	# birds pass over it
	ok(tr.top_at(tr.cars[2].pos) > 4.0 and tr.top_at(tr.cars[2].pos + Vector3(20, 0, 20)) == 0.0, "birds know how high it is")
	ok(w.desert.plants > 1500 and w.west.wild.size() > 80, "a desert with things in it (%d)" % w.desert.plants)
	# the horse has eyes, outside his skin on both sides
	var mesh: ArrayMesh = w.horse.skin_node.mesh
	var a := mesh.surface_get_arrays(1)
	var skin := mesh.surface_get_arrays(0)
	var eyes := [0, 0]
	var out := [0.0, 0.0]
	for i in a[Mesh.ARRAY_VERTEX].size():
		if roundi(a[Mesh.ARRAY_TEX_UV][i].x) == 12:
			var v: Vector3 = a[Mesh.ARRAY_VERTEX][i]
			var s := 0 if v.x < 0.0 else 1
			eyes[s] += 1
			out[s] = maxf(out[s], absf(v.x))
	var face := 0.0
	for v: Vector3 in skin[Mesh.ARRAY_VERTEX]:
		if absf(v.z + 1.158) < 0.02 and absf(v.y - 1.848) < 0.02:
			face = maxf(face, absf(v.x))
	ok(eyes[0] > 200 and eyes[1] > 200 and minf(out[0], out[1]) > face + 0.012, "the horse has two eyes that show (%.3f, %.3f, skin %.3f)" % [out[0], out[1], face])


# Alone he makes his rounds; when you are him he walks, runs and stays out of the walls.
func _sheriff() -> void:
	_enter()
	var law: Node = w.law
	var man: Node3D = law.man
	var went := 0.0
	var still := 0.0
	var bad := 0
	var seen := {}
	var last: Vector3 = man.pos
	w.horse.put(Vector3(4, 0, -20), 0.0)
	man.stretch = 0.0  # only these five minutes count, not what you did with him before
	for i in 40 * 300:
		law.step(1.0 / 40.0)
		went += last.distance_to(man.pos)
		last = man.pos
		still += 1.0 / 40.0 if absf(man.speed) < 0.05 else 0.0
		seen[law._goal] = true
		if w.west.push_out(man.pos, 0.2, 0.0).distance_to(man.pos) > 0.05:
			bad += 1
	t._p("sheriff alone for five minutes: walked %.0f m, stood %.0f s, %d places, in a wall %d, boots short by %.3f" % [went, still, seen.size(), bad, man.stretch])
	ok(went > 80.0 and still > 60.0 and seen.size() > 4 and bad == 0, "walks his rounds")
	ok(man.stretch < 0.05, "his boots stay where he puts them (%.3f)" % man.stretch)
	# G and the pad, from anything to anything
	t._key(KEY_G)
	ok(law.on and w.busy() and Presence.last_activity.get("state") == "playing as the sheriff", "G makes you the sheriff")
	m._process(DT)
	t._key(KEY_H)
	ok(not law.on and w.riding, "H from there gets you on the horse")
	t._key(KEY_G)
	ok(law.on and not w.riding, "and G back")
	t._key(KEY_G)
	ok(not w.busy() and m.pilot.mode == m.Pilot.NONE, "G again ends it")
	m.start_flying(m.Pilot.BIRD)
	t._key(KEY_G)
	ok(law.on and m.pilot.mode == m.Pilot.NONE, "from the sky")
	t._key(KEY_G)
	ok(m.pilot.mode == m.Pilot.BIRD, "and back to the bird")
	m.stop_flying()
	t._tap(JOY_BUTTON_DPAD_UP)
	ok(law.on, "up on the D-pad")
	t._tap(JOY_BUTTON_B)
	ok(not w.busy(), "B ends it")
	m._use_pad(false)
	m.ride_btn.get_child(1).pressed.emit()
	ok(law.on, "the menu button")
	# a turn ends where you let go: neither he nor the camera sweeps on
	for side: float in [-1.0, 1.0]:
		man.put(Vector3(0, 0, -5), 0.0)
		law.camera(1.0)
		for i in roundi(1.0 / DT):
			law.control = {"want": Vector2(side, 1), "spot": Vector2(0.5, 0.4)}
			law.step(DT)
			law.camera(DT)
		var let_go: float = law.cam_yaw
		law.control = {"want": Vector2(0, 1), "spot": Vector2(0.5, 0.4)}
		for i in roundi(1.5 / DT):
			law.step(DT)
			law.camera(DT)
		var on_by := absf(angle_difference(let_go, law.cam_yaw))
		t._p("the sheriff's camera after a turn: %.1f degrees on" % rad_to_deg(on_by))
		ok(on_by < deg_to_rad(9.0), "the camera stops when he does")
	# walking about, blindly
	man.stretch = 0.0
	var top := 0.0
	var last_yaw: float = law.cam_yaw
	var spin := 0.0
	var rise := 0.0
	var roll := 0.0
	var eye: Vector3 = m.cam.global_position
	for leg in 60:
		if leg % 12 == 0:
			man.put(w.west.push_out([Vector3(0, 0, -5), Vector3(-10.6, 0, -20), Vector3(12, 0, -70), Vector3(-90, 0, -60), Vector3(0, 0, 40)][leg / 12], 0.5, 0.0), rng.randf() * TAU)
			law.camera(1.0)
			eye = m.cam.global_position
			last_yaw = law.cam_yaw
		law.control = {"want": Vector2(rng.randf_range(-1, 1), 1.0 if rng.randf() < 0.8 else -1.0), "run": rng.randf() < 0.5, "spot": Vector2(0.5, 0.4)}
		for i in 90:
			law.step(DT)
			law.camera(DT)
			top = maxf(top, man.speed)
			spin = maxf(spin, absf(angle_difference(last_yaw, law.cam_yaw)) / DT)
			last_yaw = law.cam_yaw
			rise = maxf(rise, absf(m.cam.global_position.y - eye.y) / DT)
			eye = m.cam.global_position
			roll = maxf(roll, absf(m.cam.global_basis.x.y))
			if w.west.push_out(man.pos, 0.2, 0.0).distance_to(man.pos) > 0.05:
				bad += 1
	t._p("being the sheriff: %.1f m/s at most, camera turns %.2f rad/s, up and down %.2f/s, in a wall %d, boots short by %.3f" % [top, spin, rise, bad, man.stretch])
	ok(top > 4.0 and bad == 0, "runs, and never through a wall (%d)" % bad)
	ok(spin < 1.2 and rise < 5.0 and roll < 0.0005, "a calm camera")
	ok(man.stretch < 0.09, "no sliding boots (%.3f)" % man.stretch)
	w.stop_ride()
	law.control = {}


# A bird he could hit from here, as it is drawn, with nothing in the way: [which, which of its few, where].
func _clear_bird(from := 0.0, which := -1) -> Array:
	var f: Flock = m.flock
	var o: Vector3 = m.cam.global_position
	var view: Vector2 = m.get_viewport().get_visible_rect().size
	var here := Rect2(0.1, 0.04, 0.8, 0.66)  # this part of the picture
	var out := []
	var near := 1e9
	for i in f.n:
		var mid := Vector3(f.px[i], f.py[i], f.pz[i])
		var far := mid.distance_to(o)
		if far < from or far > near + 4.0 or far > 200.0 or m.cam.is_position_behind(mid) or not here.has_point(m.cam.unproject_position(mid) / view):
			continue
		var few := f.drawn(i, m.clock, m.sim_acc)
		for b in few.size():
			var p := few[b]
			var d := p.distance_to(o)
			if d > near or which >= 0 and b != which or m.cam.is_position_behind(p):
				continue
			if not here.has_point(m.cam.unproject_position(p) / view):
				continue
			var wall: Dictionary = w.ground.landing_mesh.intersect_ray(o, (p - o).normalized())
			if not wall.is_empty() and o.distance_to(wall.position) < d + 3.0:
				continue
			near = d
			out = [i, b, p]
	return out


# He turns and looks up to where the birds are, as anybody would, and gives them a moment.
func _face_flock() -> void:
	var law: Node = w.law
	var to: Vector3 = m.flock.center - m.cam.global_position
	law.man.put(law.man.pos, atan2(-to.x, -to.z))
	m.look_yaw = 0.0
	m.look_pitch = clampf(0.05 - atan2(to.y, Vector2(to.x, to.z).length()), -0.85, 0.35)
	law.camera(1.0)
	for i in 20:
		w.step(0.04)
		m.flock.step(0.04)
		law.camera(0.04)


# The way you do it: a real mouse and a real click, a real stick and trigger. The pointer goes to a bird
# as it is drawn and shoots within the same frame, near and far, and every hit counts.
func _aiming() -> void:
	_enter()
	var f: Flock = m.flock
	var law: Node = w.law
	law.control = {}
	t._key(KEY_G)
	law.man.put(Vector3(0, 0, 0), 0.0)
	law.camera(1.0)
	for i in 300:
		w.step(0.04)
		f.step(0.04)
		law.camera(0.04)
	var port: Viewport = m.get_viewport()
	var view: Vector2 = port.get_visible_rect().size
	var got := {"mouse": [0, 0], "stick": [0, 0]}
	var looked := 0
	var counted := true
	for how: String in got:
		var tried := 0
		var vain := 0
		while tried < 16 and looked < 160:
			looked += 1
			for i in 9:  # a shot takes a moment
				w.step(0.04)
				f.step(0.04)
				law.camera(0.04)
			if law.left == 0 or law.loading > 0.0:
				continue
			# one close by, one further off and one far off by turns, as long as there are some
			var best := _clear_bird([0.0, 45.0, 75.0][tried % 3] if vain < 4 else 0.0, tried % Flock.CLUSTER)
			if best.is_empty():
				vain += 1
				_face_flock()
				continue
			vain = 0
			var at: Vector2 = m.cam.unproject_position(best[2])
			var before: int = law.hits
			if how == "mouse":
				var e := InputEventMouseMotion.new()
				e.position = at
				port.push_input(e, true)
				for down in [true, false]:
					var c := InputEventMouseButton.new()
					c.button_index = MOUSE_BUTTON_LEFT
					c.position = at
					c.pressed = down
					port.push_input(c, true)
			else:
				t._axis(JOY_AXIS_RIGHT_X, 0.0)
				law.spot = at / view
				t._axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
				t._axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
			tried += 1
			got[how][1] += 1
			got[how][0] += int(law.hits > before)
			counted = counted and law.hits - before == Flock.CLUSTER
	t._p("aiming: mouse %d of %d, stick %d of %d" % [got.mouse[0], got.mouse[1], got.stick[0], got.stick[1]])
	for how: String in got:
		ok(got[how][1] == 16 and got[how][0] == 16, "%s: every shot at a bird in the open hits (%d of %d)" % [how, got[how][0], got[how][1]])
	ok(counted and law.hits == Flock.CLUSTER * (got.mouse[0] + got.stick[0]), "and every hit is counted")
	m._use_pad(false)
	m.look_pitch = 0.0
	w.stop_ride()


# Aim, shoot, feathers, a scattered flock, and all of them back again.
func _shooting() -> void:
	_enter()
	var f: Flock = m.flock
	var law: Node = w.law
	var whole: int = f.n
	w.start_law()
	law.man.put(Vector3(0, 0, 0), 0.0)
	law.camera(1.0)
	for i in 300:
		w.step(0.04)
		f.step(0.04)
		w.after_flock()
		law.camera(0.04)
	var hits := 0
	var tried := 0
	var looked := 0
	var moved := 0.0
	while tried < 12 and looked < 60:
		looked += 1
		if law.left == 0 or law.loading > 0.0:
			for i in 60:
				w.step(0.04)
				f.step(0.04)
				law.camera(0.04)  # the camera follows him while he loads, as it does in the game
			continue
		var best := _clear_bird()
		if best.is_empty():
			_face_flock()
			continue
		var at: Vector2 = m.cam.unproject_position(best[2]) / m.get_viewport().get_visible_rect().size
		law.control = {"spot": at}
		law.spot = at
		var n := f.n
		var eye: Transform3D = m.cam.global_transform
		var hit: bool = law.shoot()
		tried += 1
		if hit:
			hits += 1
			ok(f.n == n - 1 and f.mm.visible_instance_count == f.n, "one cluster fewer")
		ok(not law.shoot(), "one shot at a time")
		law.camera(DT)
		moved = maxf(moved, eye.origin.distance_to(m.cam.global_position) + eye.basis.z.distance_to(m.cam.global_basis.z))
		for i in 12:
			w.step(0.04)
			f.step(0.04)
			law.camera(0.04)
	t._p("shooting: %d hits of %d shots, %d birds still to come back" % [hits, tried, law.owed])
	ok(tried == 12 and hits == tried, "a shot at a bird hits it (%d of %d)" % [hits, tried])
	m.look_pitch = 0.0
	ok(moved < 0.35, "no kick in the picture (%.3f)" % moved)
	ok(law.owed > 0 or f.n == whole, "they are owed")
	var bad := 0
	for i in 2600:
		w.step(0.04)
		f.step(0.04)
	for i in f.n:
		bad += 0 if Vector3(f.px[i], f.py[i], f.pz[i]).is_finite() else 1
	ok(f.n == whole and law.owed == 0 and bad == 0, "the flock is whole again (%d of %d)" % [f.n, whole])
	# leave with some still away: the next place has the whole flock at once
	law._take(3)
	law._take(5)
	ok(f.n == whole - 2, "two away")
	m.set_place(m.LAKE)
	ok(f.n == whole and f.mm.visible_instance_count == whole, "all of them in the next place")
	ok(not law.shoot(), "no shooting there")


# You at the throttle: it only goes one way, keeps its speed, slows for bends, whistles and rings,
# stops where you like and never for the depot, and it still never runs into anybody.
func _driving() -> void:
	_enter()
	var tr: Node3D = w.train
	var h: Node3D = w.horse
	h.put(Vector3(0, 0, -40), 0.0)
	m.start_flying(m.Pilot.BIRD)
	t._key(KEY_T)
	ok(w.driving and tr.driven and w.busy() and m.pilot.mode == m.Pilot.NONE and Presence.last_activity.get("state") == "driving the train", "T puts you in the engine")
	t._key(KEY_H)
	ok(w.riding and not w.driving and not tr.driven, "H from there gets you on the horse")
	t._key(KEY_T)
	ok(w.driving and not w.riding, "and T back")
	t._key(KEY_G)
	ok(w.law.on and not w.driving, "G makes you the sheriff")
	t._key(KEY_T)
	t._key(KEY_T)
	ok(not w.busy() and m.pilot.mode == m.Pilot.BIRD, "T again gives you your bird back")
	m.stop_flying()
	t._tap(JOY_BUTTON_DPAD_DOWN)
	ok(w.driving, "down on the D-pad")
	var heard: Dictionary = w.ear.heard.duplicate()
	w.ear.whistle.stop()
	t._tap(JOY_BUTTON_A)
	t._tap(JOY_BUTTON_X)
	ok(w.ear.heard.whistle == heard.whistle + 1 and w.ear.heard.get("ring", 0) == heard.get("ring", 0) + 1, "A whistles and X rings")
	t._tap(JOY_BUTTON_LEFT_STICK)
	ok(w.in_cab, "the left stick clicks into the cab")
	for i in 60:
		w.step(DT)
		w.camera(DT)
	var c: Dictionary = tr.cars[0]
	ok(m.cam.global_position.distance_to(West.to_world(c.pos)) < 10.0 and absf(m.cam.global_basis.x.y) < 0.0005, "the eye is at the cab, and level")
	t._tap(JOY_BUTTON_LEFT_STICK)
	m.pad_rt_v = 1.0
	tr.speed = 2.0
	tr._aim = 2.0
	for i in 60:
		w.step(DT)
	ok(tr.speed > 2.8, "RT goes faster (%.1f)" % tr.speed)
	m.pad_rt_v = 0.0
	m.pad_lt_v = 1.0
	for i in 200:
		w.step(DT)
	ok(tr.speed == 0.0, "LT brakes to a stand")
	m.pad_lt_v = 0.0
	t._tap(JOY_BUTTON_B)
	ok(not w.busy(), "B gets off")
	m._use_pad(false)
	m.ride_btn.get_child(2).pressed.emit()
	ok(w.driving, "the menu button")
	heard = w.ear.heard.duplicate()
	w.ear.whistle.stop()
	t._key(KEY_SPACE)
	t._key(KEY_B)
	ok(w.ear.heard.whistle == heard.whistle + 1 and w.ear.heard.get("ring", 0) == heard.get("ring", 0) + 1, "Space whistles and B rings")
	t._key(KEY_C)
	ok(w.in_cab, "C for the cab")
	t._key(KEY_C)
	# held keys: faster, then it keeps its speed, then it brakes, and it never goes backward
	tr.at = 20.0
	tr.speed = 0.0
	tr.take_over()
	t._hold(KEY_W, true)
	for i in 300:
		w.step(DT)
	t._hold(KEY_W, false)
	var fast: float = tr.speed
	for i in 120:
		w.step(DT)
	ok(fast > 5.0 and absf(tr.speed - fast) < 0.2, "W gathers speed and it keeps it (%.1f, %.1f)" % [fast, tr.speed])
	t._hold(KEY_S, true)
	var was: float = tr.at
	var back := 0.0
	for i in 600:
		var before: float = tr.at
		w.step(DT)
		back = maxf(back, fposmod(before - tr.at, West.rail_length()) if tr.at < before else 0.0)
	t._hold(KEY_S, false)
	ok(tr.speed == 0.0 and back == 0.0 and tr.at != was, "S brakes to a stand, and never goes backward")
	# twice round, flat out: past the depot without a stop, slower in the bends, and a calm picture
	w.drive = {"go": 1.0}
	tr.at = 100.0
	var went := 0.0
	var top := 0.0
	var bend := 0.0
	var stood := 0.0
	var spin := 0.0
	var sharp := 0.0
	var last_spin := 0.0
	var roll := 0.0
	var rise := 0.0
	var inside := 0
	w.camera(1.0)
	var eye: Vector3 = m.cam.global_position
	var yaw: float = w.cam_yaw
	h.put(Vector3(0, 0, -40), 0.0)
	for lap in 2:
		if lap == 1:
			w.switch_cab()
			eye = m.cam.global_position
			yaw = w.cam_yaw
			last_spin = 0.0
		went = 0.0
		var i := 0
		while went < West.rail_length() and i < 12000:
			i += 1
			var before: float = tr.at
			w.step(DT)
			w.camera(DT)
			went += fposmod(tr.at - before, West.rail_length())
			top = maxf(top, tr.speed)
			if absf(tr._bend_at(tr.at)) > 0.001 and absf(tr._bend_at(tr.at - 12.0)) > 0.001:
				bend = maxf(bend, tr.speed)
			if lap == 1 and tr.speed < 0.5:
				stood += DT
			var rate: float = angle_difference(yaw, w.cam_yaw) / DT
			spin = maxf(spin, absf(rate))
			sharp = maxf(sharp, absf(rate - last_spin) / DT)
			last_spin = rate
			yaw = w.cam_yaw
			roll = maxf(roll, absf(m.cam.global_basis.x.y))
			rise = maxf(rise, absf(m.cam.global_position.y - eye.y) / DT)
			eye = m.cam.global_position
			if lap == 0 and tr.top_at(West.to_town(eye), 0.3) * West.SCALE > eye.y:
				inside += 1
	t._p("driving: %.1f m/s at most, %.1f in the bends, stood still %.0f s, camera turns %.2f rad/s eased by %.1f, up and down %.2f/s, inside a coach %d" % [top, bend, stood, spin, sharp, rise, inside])
	ok(top > 11.0 and top <= tr.TOP + 0.01 and bend < tr.BENDS + 0.4 and stood == 0.0, "past the depot unless you brake, and easy round the bends")
	ok(spin < 0.6 and sharp < 8.0 and roll < 0.0005 and rise < 6.0 and inside == 0, "a calm picture from the engine")
	# somebody on the rails: he stops however hard you push
	var hit := 0
	for at in [200.0, 340.0, 520.0, 5.0]:
		tr.at = fposmod(at - 66.0, West.rail_length())
		tr.speed = tr.TOP
		tr.take_over()
		var on: Vector3 = West.rail_at(at)[0]
		var least := INF
		var hard := 0.0
		for i in 1500:
			tr.throttle = 1.0
			var v: float = tr.speed
			tr.step(DT, [on])
			hard = maxf(hard, (v - tr.speed) / DT)
			least = minf(least, (tr.cars[0].pos + tr.cars[0].dir * 5.0).distance_to(on))
		if least < 1.0 or tr.speed > 0.05:
			hit += 1
		ok(hard < 9.0, "without a jerk (%.1f)" % hard)
	ok(hit == 0, "never runs anybody over, flat out (%d)" % hit)
	# he steps out right in front of it: it stands still on the spot rather than touch him
	tr.at = 200.0
	tr.speed = tr.TOP
	tr.take_over()
	var close: Vector3 = West.rail_at(209.0)[0]
	for i in 200:
		tr.throttle = 1.0
		tr.step(DT, [close])
	ok((tr.cars[0].pos + tr.cars[0].dir * 4.9).distance_to(close) > 0.3 and tr.speed == 0.0, "not even at the last moment")
	# getting off gives it back to its timetable, wherever it is
	w.drive = {}
	for from in [100.0, tr.depot() - 12.0, tr.depot(), tr.depot() + 3.0]:
		if not w.driving:
			w.start_train()
		tr.at = fposmod(from, West.rail_length())
		tr.speed = tr.TOP if from != tr.depot() else 0.0
		tr.wait = 0.0
		tr.calls.clear()
		w.stop_ride()
		var calls := 0
		var jolt := 0.0
		var time := 0.0
		while calls == 0 and time < 260.0:
			var v: float = tr.speed
			tr.step(0.05, [])
			jolt = maxf(jolt, absf(v - tr.speed) / 0.05)
			time += 0.05
			calls += tr.calls.count("stop")
			tr.calls.clear()
		ok(not tr.driven and calls == 1 and tr.wait > 0.0 and jolt < 9.0, "calls at the depot again from %.0f (after %.0f s, %.1f)" % [from, time, jolt])
	ok(not w.busy(), "and you are out")


# The number in the corner: from nothing each time, and the best is kept.
func _counting() -> void:
	_enter()
	var law: Node = w.law
	law.best = 0
	w.start_law()
	ok(law.hits == 0 and law.best == 0, "starts at nothing")
	var sight: Control = m.ui.find_children("*", "Control", true, false).filter(func(n): return n.get_script() == w.Sight)[0]
	var f: Flock = m.flock
	var shot := 0
	var tries := 0
	var view: Vector2 = m.get_viewport().get_visible_rect().size
	law.man.put(Vector3(0, 0, 0), 0.0)
	law.camera(1.0)
	while shot < 3 and tries < 200:
		tries += 1
		for i in 12:
			w.step(0.04)
			f.step(0.04)
			law.camera(0.04)
		for i in f.n:
			var p := Vector3(f.px[i], f.py[i], f.pz[i])
			if m.cam.is_position_behind(p) or p.distance_to(m.cam.global_position) > 200.0:
				continue
			var q: Vector2 = m.cam.unproject_position(p) / view
			if q.x > 0.1 and q.x < 0.9 and q.y > 0.02 and q.y < 0.7:
				law.control = {"spot": q}
				law.spot = q
				if law.shoot():
					shot += 1
					for beat in 3:
						if beat > 0:
							law.step(law.BEAT)
						sight._process(DT)
						ok(sight.count.text == str(shot * 3 - 2 + beat), "one tick per bird")
						ok(sight.bonus.visible and sight.bonus.text == "x3", "a floating triple")
						ok(is_equal_approx(w.ear.small.back().pitch_scale, 0.9 + 0.18 * beat), "rising puffs")
						if shot == 1:
							ok(law._falls.filter(func(b): return b.visible).size() == beat + 1, "one more tumble")
				break
	sight._process(0.1)
	ok(shot == 3 and law.hits == 9 and law.best == 9, "counts every bird (%d, %d)" % [shot, law.hits])
	ok(sight.visible and sight.count.text == "9" and sight.best.text == "best 9", "and shows it")
	ok(Presence.last_activity.state == "playing as the sheriff · 9 birds", "Discord counts the same birds")
	law.shoot()
	w.stop_ride()
	sight._process(0.1)
	ok(not sight.visible, "only while you are the sheriff")
	ok(sight.bonus.text.is_empty() and not sight.bonus.visible, "no multiplier text in other places")
	ok(law._falls.all(func(b): return not b.visible), "no leftover birds")
	w.start_law()
	sight._process(0.1)
	ok(law.hits == 0 and law.best >= 9 and sight.count.text == "0", "from nothing the next time, and the best stays")
	law._score(1)
	ok(law.hits == 1 and Presence.last_activity.state.ends_with("1 bird"), "a single bird counts once")
	law.control = {}
	w.stop_ride()
	m.west_best = 0
	law.best = 0
	m.load_settings()
	ok(law.best >= 9, "the best is kept with the settings (%d)" % law.best)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(m.settings_path))
	m.west_best = 0
	law.best = 0


# Every rock is drawn from its outside. Turned inside out you look through the near wall at the far one.
func _solid_rocks() -> void:
	var seen := 0
	for node in w.out_there.find_children("*", "MeshInstance3D", true, false) + w.town.find_children("*", "MultiMeshInstance3D", true, false):
		if node.material_override != w.desert.rock_mat:
			continue
		var mesh: Mesh = node.mesh if node is MeshInstance3D else node.multimesh.mesh
		var box := mesh.get_aabb()
		if box.size.x > 2000.0:
			continue  # the ring of mountains has no middle
		seen += 1
		var f := mesh.get_faces()
		var out := 0
		var all := 0
		var mid := box.get_center()
		for i in range(0, f.size(), 3):
			var n := (f[i + 2] - f[i]).cross(f[i + 1] - f[i])
			if n.length() < 0.000001:
				continue
			all += 1
			out += 1 if n.dot((f[i] + f[i + 1] + f[i + 2]) / 3.0 - mid) > 0.0 else 0
		ok(out > all * 0.9, "a rock is solid from outside (%d of %d)" % [out, all])
	ok(seen > 25, "all the rocks looked at (%d)" % seen)


func _settings() -> void:
	var path: String = m.settings_path
	ok(path != m.SETTINGS, "the test keeps its own settings")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	m.west_dust_chosen = false
	m.save_settings()
	var cfg := ConfigFile.new()
	cfg.load(path)
	ok(not cfg.has_section_key("settings", "west_dust"), "nothing new is saved until you choose")
	m.set_west_dust(1)
	cfg.load(path)
	ok(cfg.get_value("settings", "west_dust") == 1, "your dust is kept")
	m.west_dust = 3
	m.load_settings()
	ok(m.west_dust == 1, "and comes back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	m.west_dust_chosen = false
	m.west_dust = 3
	w.chose_dust = false
	w.set_dust(Dust.LOTS, false)
	m.show_dust()


func _roost() -> void:
	_enter()
	var f: Flock = m.flock
	m.start_roost()
	m.phase_t = 101.0
	m._update_phase(0.05)
	var high := 0
	var clear_ := 0
	for i in f.n:
		high += 1 if f.py[i] > 1.2 else 0
		clear_ += 1 if absf(f.px[i]) < 120.0 and absf(f.pz[i]) < 190.0 else 0
	ok(f.landed_count == f.n and high > f.n * 0.9 and clear_ == f.n, "they roost on roofs and rails (%d of %d)" % [high, f.n])
	m.ev = 1.0
	m._apply_sky(0.0)
	ok(m.sky_mat.get_shader_parameter("stars") > 0.8, "stars over the town")
	m.new_evening()
	m._update_phase(6.0)
	m.ev = 0.0
	ok(f.landed_count == 0, "and take off again")


func _memory() -> void:
	var tree: SceneTree = t.get_tree()
	for i in 4:
		m.set_place(m.WEST if i % 2 == 0 else m.MARSH)
		await tree.process_frame
	var before: Array = t._memory()
	for i in 60:
		m.set_place(m.WEST if i % 2 == 0 else m.MARSH)
		if m.place == m.WEST:
			w.start_ride()
		m._apply_sky(0.1)
		w.step(0.1)
		await tree.process_frame
	m.set_place(m.MARSH)
	await t._wait(0.3)
	var after: Array = t._memory()
	t._p("west memory before %s after %s" % [str(before), str(after)])
	ok(after[0] - before[0] < 512 * 1024 and after[1] <= before[1] + 4 and after[3] == before[3], "memory flat over many visits")
