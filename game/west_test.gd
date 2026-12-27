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
	_doors_open_and_shut()
	_town()
	_switching()
	_gaits()
	_jump_and_rear()
	_walls()
	_camera()
	_dust()
	_storm()
	_sounds()
	_alone()
	_flock()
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
	ok(w.riding and m._presence_state().contains("No Name"), "H gets on")
	m._process(DT)
	t._key(KEY_H)
	ok(not w.riding and m.pilot.mode == m.Pilot.NONE, "H gets off, back to watching")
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
	m.ride_btn.pressed.emit()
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
	var h: Node3D = w.horse
	var bad := 0
	var worst := 0.0
	var at := Vector3.ZERO
	var far := 0.0
	var boards := 0
	var starts := [Vector3(0, 0, -5), Vector3(8, 0, -60), Vector3(-10.6, 0, -20), Vector3(10.6, 0, -40), Vector3(22, 0, -135), Vector3(0, 0, 30), Vector3(-4, 0, -90), Vector3(14, 0, 0)]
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
	ok(e.heard.whistle > n.whistle, "a far train (%d)" % (e.heard.whistle - n.whistle))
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
