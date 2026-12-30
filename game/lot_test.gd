extends RefCounted
## Self test of Backlot 9: the fire spreads and stops, the last spark never goes out, the film brings
## back everything exactly, you never get stuck and never leave the lot, and nothing of it is left
## when you go somewhere else. Run by selftest.gd, or alone with --lottest (and --lotpart=1 to 6).

const Set := preload("res://lot_set.gd")
const Fire := preload("res://lot_fire.gd")
const DT := 1.0 / 30.0

var t: Node  # the self test
var m: Node
var lot: Node
var fire: RefCounted
var goal := Vector3.ZERO
var goal_t := 0.0


func ok(yes: bool, label: String) -> void:
	if not yes:
		t._p("FAIL backlot " + label)
		t.failures += 1


func run(from: Node) -> void:
	t = from
	m = t.m
	lot = m.lot
	var was_auto: bool = m.auto_evening
	m.auto_evening = false
	m.stop_flying()
	if m.menu.visible:
		m.toggle_menu()
	m.set_place(m.CITY)
	m.set_place(m.MARSH)
	m.set_sky(m.ORDER.front())
	seed(77)
	var part := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lotpart="):
			part = int(a.get_slice("=", 1))
	if part in [0, 1]:
		_doors()
		await _menu()
		_memory()
	_arrive()
	if part in [0, 2]:
		_spreads()
		_kinds()
		_last_spark()
	if part in [0, 3]:
		_film(1, 60.0)
		_film(3, 75.0)
	if part in [0, 4]:
		_edges()
		_no_stick()
	if part in [0, 5]:
		_falls()
		_water()
		_secrets()
	if part in [0, 6]:
		_takes()
		_calm()
	_gone()
	m.set_place(m.MARSH)
	m.set_sky(m.ORDER.front())
	m.auto_evening = was_auto
	t._p("backlot checks complete")


func _arrive() -> void:
	m.set_place(m.LOT)
	fire = lot.fire


func _go(seconds: float, ride: Dictionary) -> void:
	lot.ride = ride
	for i in int(seconds / DT):
		m.idle = 0.0
		m._process(DT)


func _fresh(take: int) -> void:
	lot.stop()
	lot._clean()
	lot.act = lot.WATCH
	lot.ride = {"slower": 1.0}
	lot.play(take)


# Somebody who plays: to what has not burned yet, and a big breath now and then.
func _play(seconds: float) -> void:
	for i in int(seconds / DT):
		goal_t -= DT
		if goal_t <= 0.0 or lot.pos.distance_to(goal) < 5.0:
			goal_t = 5.0
			var bd := INF
			for k in 120:
				var c: int = randi_range(1, fire.count - 1)
				if fire.state[c] == Fire.BURNING or fire.state[c] == Fire.ASHES or fire.share[c] <= 0.0:
					continue
				var far: float = fire.mid[c].distance_to(lot.pos)
				if far < bd:
					bd = far
					goal = fire.mid[c]
		var d: Vector3 = goal - lot.pos
		var off := angle_difference(lot.yaw, atan2(-d.x, -d.z))
		lot.ride = {"steer": Vector2(clampf(-off * 1.6, -1.0, 1.0), clampf(d.y / 6.0, -1.0, 1.0)), "faster": 1.0 if d.length() > 22.0 else 0.0, "breath": randf() < DT * 0.15}
		m.idle = 0.0
		m._process(DT)


func _tree(from: Node) -> int:
	var n := 1
	for c in from.get_children():
		n += _tree(c)
	return n


# ---------------------------------------------------------------- 1: the way in and out, and what is remembered

# Everything about the picture and the sound that this place touches, as it is somewhere else.
func _world() -> Dictionary:
	var d := {}
	for i in 60:
		m._apply_sky(1.0)
	for q in m.env.get_property_list():
		if q.usage & PROPERTY_USAGE_STORAGE and q.type in [TYPE_FLOAT, TYPE_BOOL, TYPE_INT, TYPE_COLOR]:
			d["env " + q.name] = m.env.get(q.name)
	d["sun"] = [m.sun.light_energy, m.sun.shadow_enabled, m.sun.light_color, m.sun.visible]
	d["sky"] = m.env.sky.sky_material
	d["water"] = m.water_plane.visible
	d["flock"] = m.flock_inst.visible
	d["hush"] = m.sound.hush
	d["cam"] = [m.cam.fov, m.cam.near, m.cam.far]
	d["acts"] = m.bird_acts.visible
	d["row"] = m.lot_row.visible
	d["music"] = m._place_song_path()
	for key in ["stars", "zenith", "mid", "horizon", "cover"] if d.sky == m.sky_mat else []:
		d["sky " + key] = m.sky_mat.get_shader_parameter(key)
	return d


func _same(a: Dictionary, b: Dictionary, label: String) -> void:
	for key in a:
		var x: Variant = a[key]
		var y: Variant = b[key]
		var fine: bool = typeof(x) == typeof(y)
		if fine:
			if x is float:
				fine = absf(x - y) < 0.002 + absf(x) * 0.002
			elif x is Color:
				fine = Vector4(x.r - y.r, x.g - y.g, x.b - y.b, x.a - y.a).length() < 0.006
			else:
				fine = x == y
		ok(fine, "%s: %s was %s and is now %s" % [label, key, x, y])


func _doors() -> void:
	ok(not lot.here and not lot.root.visible, "is not there before you come")
	ok(not m.grounds.has(m.LOT), "has no ground for birds")
	for home: String in [m.MARSH, m.CITY, m.LAKE, m.MEADOW, m.WEST, m.MOON]:
		m.set_place(home)
		var was := _world()
		var night: float = m.ev
		var phase: int = m.phase
		m.set_place(m.LOT)
		ok(lot.here and lot.root.visible and m.place == m.LOT, "opens from " + home)
		ok(not m.flock_inst.visible and not m.water_plane.visible and not m.falcon.auto, "has no birds, no falcon and no marsh water in it")
		lot.ride = {}
		lot.play(3)
		_go(2.0, {"slower": 1.0})
		ok(m._presence_state() == "playing as the fire", "tells Discord that you play as the fire")
		m.set_place(home)
		ok(not lot.here and not lot.root.visible and lot.act == lot.WATCH, "closes when you go to " + home)
		ok(m.ev == night and m.phase == phase, "leaves the evening as it was in " + home)
		_same(was, _world(), home + " after the film set")
	for key in m.ORDER:
		m.set_place(m.LOT)
		m.set_sky(key)
		for i in 60:
			m._apply_sky(1.0)
		ok(m.sky_name() == lot.LABELS[key], "has a name of its own for " + key)
		var mid: Color = m.sky_mat.get_shader_parameter("mid")
		ok(mid.b > mid.r * 0.9 and mid.get_luminance() < 0.2, "it is night under " + key)
	m.set_sky(m.ORDER.front())
	# the birds' keys do no harm here
	m.start_flying(1)
	ok(m.pilot.mode == 0 and lot.act == lot.PLAY, "the key for the bird makes you the fire")
	m.start_roost()
	m.start_drift()
	ok(m.pilot.mode == 0, "nobody drifts or sleeps here")
	lot.stop()
	m.set_place(m.MARSH)


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	m._unhandled_input(e)


func _menu() -> void:
	m.set_place(m.LOT)
	ok(m.lot_row.visible and not m.bird_acts.visible, "shows its own row in the menu")
	m.toggle_menu()
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	var words: Array[String] = []
	for b in m.lot_row.get_children():
		if b is Button:
			words.append(b.text)
	ok(words == (["take one", "take two", "take three", "just burn", "rewind"] as Array[String]), "its row reads %s" % [words])
	var view: Vector2 = m.get_viewport().get_visible_rect().size
	ok(m.menu.size.x * m.menu.scale.x <= view.x and m.menu.size.y * m.menu.scale.y <= view.y + 1.0, "the menu still fits on the screen")
	m.toggle_menu()
	_key(KEY_1)
	ok(lot.act == lot.PLAY and lot.take == 1, "key 1 starts take 1")
	_go(4.0, {"slower": 1.0})
	for c in lot.made.first_cells:
		lot.fire.light(c, lot.pos)
	_go(1.0, {"slower": 1.0})
	_key(KEY_L)
	ok(m.pilot.mode == 0 and lot.act == lot.PLAY, "key L does nothing here")
	_key(KEY_Z)
	ok(lot.act == lot.REWIND, "key Z runs the film back")
	_go(lot.BACK + 0.5, {"slower": 1.0})
	ok(lot.act == lot.PLAY and lot.take == 1, "and the same take begins again")
	_key(KEY_2)
	if lot.act == lot.REWIND:  # something had caught already, so the film goes back first
		_go(lot.BACK + 0.2, {"slower": 1.0})
	ok(lot.act == lot.PLAY and lot.take == 0, "key 2 just burns")
	_key(KEY_0)
	ok(lot.act == lot.WATCH, "key 0 stops")
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	lot.play(1)
	for c in lot.made.first_cells:
		lot.fire.light(c, lot.pos)
	_go(0.5, {"slower": 1.0})
	pad.button_index = JOY_BUTTON_DPAD_LEFT
	m._input(pad)
	ok(lot.act == lot.REWIND, "left on the D-pad runs the film back")
	pad.button_index = JOY_BUTTON_B
	m._input(pad)
	ok(lot.act == lot.WATCH, "B stops")
	m.set_place(m.MARSH)
	ok(not m.lot_row.visible and m.bird_acts.visible, "takes its row away again")


func _memory() -> void:
	var path: String = m.settings_path
	m.settings_path = "user://lot_old.cfg"
	# what an older version wrote: nothing about this place, and something of everything else
	var old := ConfigFile.new()
	m.save_settings()
	old.load(m.settings_path)
	if old.has_section("backlot"):
		old.erase_section("backlot")
	old.set_value("west", "best", 9)
	old.save(m.settings_path)
	lot.best = 0.4
	m.load_settings()
	ok(lot.best == 0.0 and lot.secrets.is_empty(), "old settings know nothing about it, and that is fine")
	ok(m.west_best == 9 and m.west.law.best == 9, "old best scores still load")
	m.save_settings()
	var now := ConfigFile.new()
	now.load(m.settings_path)
	ok(not now.has_section("backlot"), "nothing is written before something has burned")
	for part in old.get_sections():
		for key in old.get_section_keys(part):
			ok(now.has_section_key(part, key) and now.get_value(part, key) == old.get_value(part, key), "keeps %s / %s as it was" % [part, key])
	lot.best = 0.61
	lot.secrets = {"moon": true}
	m.save_settings()
	lot.best = 0.0
	lot.secrets = {}
	m.load_settings()
	ok(absf(lot.best - 0.61) < 0.001 and lot.secrets.has("moon"), "remembers your best and the secrets you found")
	lot.best = 0.0
	lot.secrets = {}
	m.lot_best = 0.0
	m.lot_secrets = {}
	m.west.law.best = 0
	m.west_best = 0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(m.settings_path))
	m.settings_path = path


# ---------------------------------------------------------------- 2: burning

func _spreads() -> void:
	_fresh(1)
	ok(fire.live.is_empty() and fire.part == 0.0 and lot.size == 1.0, "a take begins with one spark and nothing burning")
	# one front on Main Street, and nobody helps
	lot.pos = Vector3(0, 60, -200)
	fire.light(lot.made.first_cells[0], Vector3(0, 2, 100))
	var most := 0
	var many := 0
	for i in 40:
		_go(1.0, {"slower": 1.0})
		lot.pos = Vector3(0, 60, -200)
		most = maxi(most, fire.live.size())
	for c in range(1, fire.count):
		many += int(fire.state[c] != Fire.WHOLE)
	ok(most >= 3 and many >= 5, "one small fire lights what is near it (%d burned, %d at once)" % [many, most])
	ok(many < fire.count * 0.6, "and does not take the whole lot by itself (%d of %d)" % [many, fire.count])
	# it stops when there is nothing left within reach
	var s := 0
	while not fire.live.is_empty() and s < 400:
		_go(2.0, {"slower": 1.0})
		lot.pos = Vector3(0, 60, -200)
		s += 2
	ok(fire.live.is_empty(), "every fire goes out by itself in the end (%d s)" % s)
	fire.measure()
	var part: float = fire.part
	_go(5.0, {"slower": 1.0})
	ok(fire.part == part and part < 1.0, "and what is out stays out")
	for c in range(1, fire.count):
		if fire.state[c] == Fire.ASHES and fire.now - fire.on[c] < fire.life[c] - 0.01:
			ok(false, "a cell burned down before its time")
			break
	# ashes do not burn twice, and wet things not at once
	var ash := 0
	for c in range(1, fire.count):
		if fire.state[c] == Fire.ASHES:
			ash = c
			break
	fire.warm(ash, 100.0, fire.mid[ash])
	ok(ash > 0 and fire.state[ash] == Fire.ASHES, "ashes do not burn twice")


func _kinds() -> void:
	# paper is quick, wood is slow, film is quickest
	var life := {}
	var n := {}
	for c in range(1, fire.count):
		life[fire.kind[c]] = life.get(fire.kind[c], 0.0) + fire.life[c]
		n[fire.kind[c]] = n.get(fire.kind[c], 0) + 1
	for k in life:
		life[k] /= n[k]
	ok(life[Fire.PAPER] < life[Fire.CANVAS] and life[Fire.CANVAS] < life[Fire.CARD] and life[Fire.CARD] < life[Fire.WOOD], "paper, canvas, card and wood burn slower and slower")
	ok(n.has(Fire.PALM) and n.has(Fire.COLOUR) and n.has(Fire.FILM) and n.has(Fire.POWDER), "there are palms, paint, film reels and fireworks")
	# a strip of film races, wood creeps
	_fresh(1)
	lot.pos = Vector3(0, 60, -200)
	var reel := PackedInt32Array()
	for c in range(1, fire.count):
		if fire.kind[c] == Fire.FILM:
			reel.append(c)
	fire.light(reel[0], fire.mid[reel[0]])
	_go(4.0, {"slower": 1.0})
	var ran := 0.0
	for c in reel:
		if fire.state[c] != Fire.WHOLE:
			ran = maxf(ran, fire.mid[c].distance_to(fire.mid[reel[0]]))
	ok(ran > 12.0, "fire races along the film (%.0f m in 4 s)" % ran)
	# paint colours the swarm for a while
	_fresh(1)
	for c in range(1, fire.count):
		if fire.kind[c] == Fire.COLOUR:
			fire.light(c, fire.mid[c])
			lot.pos = fire.mid[c] + Vector3(0, 2, 0)
			break
	_go(1.5, {"slower": 1.0})
	ok(lot.colour_t > 0.0 and lot.colour > 0, "burning paint colours you")
	_fresh(1)
	ok(lot.colour_t == 0.0, "and it does not last for ever")


func _last_spark() -> void:
	_fresh(3)
	lot.size = 900.0
	var low := INF
	# over the open water, with nothing to eat, for two minutes
	for i in 120:
		lot.pos = Vector3(-196, 1.2, 40)
		_go(1.0, {"slower": 1.0})
		low = minf(low, lot.size)
	ok(low >= 1.0 and lot.size >= 1.0 and lot.size < 2.0, "over the water you shrink to the last spark, and no further (%.2f)" % lot.size)
	ok(lot.act == lot.PLAY, "and the game goes on")
	ok(lot.me.visible and lot.me_light.light_energy > 0.0, "the last spark can be seen")
	# in the rain, in the flood and in the jet, all at once
	lot.water.break_tower(Vector3.ZERO, Vector3.FORWARD)
	for i in 40:
		lot.pos = Vector3(-9.0, 1.0, -10.0)
		_go(0.5, {"slower": 1.0})
		low = minf(low, lot.size)
	ok(low >= 1.0 and lot.act == lot.PLAY, "no water ever puts out the last spark")
	# and from one spark everything can begin again
	_fresh(3)
	lot.size = 1.0
	lot.pos = fire.mid[lot.made.first_cells[0]]
	_go(12.0, {"slower": 1.0})
	ok(not fire.live.is_empty() and lot.size > 5.0, "one spark is enough to begin again (%.0f)" % lot.size)


# ---------------------------------------------------------------- 3: the film runs back

func _film(take: int, seconds: float) -> void:
	_fresh(take)
	var clean: int = fire.print_of()
	var at := []
	for i in int(seconds / 7.5):
		_play(7.5)
		fire.pose_movers()
		at.append([fire.now, fire.print_of(), fire.live.size()])
	ok(fire.film.size() > 60, "take %d: something burned (%d things on the film)" % [take, fire.film.size()])
	# to any moment, there and back again
	for round_ in 2:
		for i in range(at.size() - 1, -1, -1):
			fire.seek(at[i][0])
			fire.pose_movers()
			fire.gather()
			ok(fire.print_of() == at[i][1] and fire.live.size() == at[i][2], "take %d: the film shows second %.0f exactly as it was" % [take, at[i][0]])
		fire.seek(at[-1][0])
	fire.pose_movers()
	ok(fire.print_of() == at[-1][1], "take %d: and forwards again to the end" % take)
	# and in every picture while the ring of the big breath runs out
	var wrong := 0
	lot.breath_rest = 0.0
	fire.gather()
	for i in 70:
		_go(DT * 1.01, {"slower": 1.0, "breath": i == 0})
		fire.pose_movers()
		var then: float = fire.now
		var was: int = fire.print_of()
		_go(DT * 1.01, {"slower": 1.0})
		var later: float = fire.now
		fire.seek(then)
		fire.pose_movers()
		wrong += int(fire.print_of() != was)
		fire.seek(later)
		fire.pose_movers()
	ok(wrong == 0, "take %d: the film is right in every picture while the ring runs (%d are not)" % [take, wrong])
	# now the whole show
	lot._finish_take()
	var saw := {}
	var back := 0.0
	var steps := 0
	var before: float = fire.part
	var jump := 0.0
	while lot.act != lot.PLAY and steps < 60 * 30:
		saw[lot.act] = true
		if lot.act == lot.REWIND:
			back += DT
			jump = maxf(jump, fire.part - before)
		before = fire.part
		_go(DT * 1.01, {"slower": 1.0})
		steps += 1
	ok(saw.has(lot.CLAP) and saw.has(lot.SHOT) and saw.has(lot.LAST) and saw.has(lot.REWIND), "take %d: clapperboard, best moment, last look, and the way back" % take)
	ok(back > 8.0 and back < 12.0, "take %d: the city stands again after about ten seconds (%.1f)" % [take, back])
	ok(jump < 0.02, "take %d: it only ever un-burns on the way back" % take)
	ok(lot.act == lot.PLAY and lot.take == (take + 1 if take < 3 else 1), "take %d: and the next one begins" % take)
	fire.pose_movers()
	ok(fire.print_of() == clean, "take %d: everything is back exactly as it was" % take)
	ok(fire.live.is_empty() and fire.part == 0.0 and fire.film.is_empty(), "take %d: nothing is burning any more" % take)
	var still := true
	for mv in fire.movers:
		still = still and mv.at >= Fire.NEVER and not mv.asked
	ok(still, "take %d: everything that fell stands again" % take)
	ok(fire.due.is_empty(), "take %d: and nothing is still to come" % take)


# ---------------------------------------------------------------- 4: the edge

func _inside(label: String) -> bool:
	var p: Vector3 = lot.pos
	var c: Vector3 = m.cam.global_position
	if not (p.is_finite() and c.is_finite()):
		ok(false, label + ": is somewhere that is not a place")
		return false
	if Vector2(p.x, p.z).length() > lot.LIMIT + 0.01 or p.y > lot.HIGH + 0.01 or p.y < Set.height(p.x, p.z):
		ok(false, label + ": left the lot at %s" % p)
		return false
	if c.y < Set.height(c.x, c.z) + 0.2 or Vector2(c.x, c.z).length() > lot.LIMIT + 45.0:
		ok(false, label + ": the camera left at %s" % c)
		return false
	return true


func _edges() -> void:
	# straight out in every direction, fast, small and big, and never letting go
	for k in 18:
		_fresh(0)
		lot.yaw = TAU * k / 18.0
		lot.size = 1.0 if k % 2 else 13000.0
		var alive := true
		var last := Vector3.INF
		var stuck := 0
		for i in 22:
			_go(1.0, {"steer": Vector2(0, [0.0, 1.0, -1.0][k % 3]), "faster": 1.0})
			alive = alive and _inside("flying out, way %d" % k)
			stuck = stuck + 1 if last.distance_to(lot.pos) < 1.0 else 0
			last = lot.pos
			ok(stuck < 3, "way %d: stuck at %s" % [k, lot.pos])
			if not alive or stuck >= 3:
				break


func _no_stick() -> void:
	# wild steering, with a fire under it and a wild wind
	_fresh(3)
	for q in 12:
		var a := randf() * TAU
		for c in fire.around(Vector3(cos(a), 0, sin(a)) * randf_range(20.0, 160.0) + Vector3.UP * 3.0, 9.0):
			fire.light(c, fire.mid[c])
	var still := 0.0
	for i in 120:
		var was: Vector3 = lot.pos
		_go(0.75, {"steer": Vector2(randf_range(-1, 1), randf_range(-1, 1)), "faster": randf(), "slower": 0.0, "breath": randf() < 0.2})
		if not _inside("wild flying"):
			break
		still = still + 0.75 if was.distance_to(lot.pos) < 0.5 else 0.0
		ok(still < 4.0, "wild flying: stuck at %s" % lot.pos)
	# into every hard corner there is, and out again
	for p: Vector3 in [Vector3(-219, 1, 0), Vector3(0, 0, 221), Vector3(156, 0, 156), Vector3(25, 30, -149), Vector3(-160, -1, 60), Vector3(134, 2, -22), Vector3(50, 5, -76)]:
		lot.pos = p
		lot.yaw = randf() * TAU
		_go(0.5, {"faster": 1.0})
		var from: Vector3 = lot.pos
		var far := 0.0
		for i in 8:
			_go(0.75, {"faster": 1.0})
			far = maxf(far, from.distance_to(lot.pos))
		ok(_inside("corner %s" % p) and far > 8.0, "gets away from %s (%.0f m)" % [p, far])
	# the swarm stays with you
	_fresh(1)
	lot.size = 13000.0
	for i in 10:
		lot.size = 13000.0
		_go(1.0, {"faster": 1.0, "steer": Vector2(0.4, 0.2)})
	var far_off := 0
	for i in lot.swarm.n:
		var b: Vector3 = lot.swarm.bird(i)
		if not b.is_finite() or b.distance_to(lot.pos) > 70.0:
			far_off += 1
	ok(lot.swarm.n > 1500 and far_off < lot.swarm.n * 0.02, "the swarm flies with you (%d of %d are far away)" % [far_off, lot.swarm.n])
	ok(lot.swarm.n <= lot.swarm.most, "and it is never too big for the computer")


# ---------------------------------------------------------------- 5: what falls, the water, the secrets

func _find(name: String) -> Object:
	for mv in fire.movers:
		if mv.name == name:
			return mv
	ok(false, "has no " + name)
	return null


func _burn_legs(mv: Object) -> void:
	for c in mv.legs:
		fire.light(c, fire.mid[c])


func _falls() -> void:
	# the first letter takes the others with it
	_fresh(1)
	lot.pos = Vector3(-150, 60, 0)
	_burn_legs(lot.made.letters[0])
	_go(60.0, {"slower": 1.0})
	ok(lot.falls.chain >= 7, "light the first letter and they fall like dominoes (%d)" % lot.falls.chain)
	# one in the middle does not
	_fresh(1)
	lot.pos = Vector3(-150, 60, 0)
	_burn_legs(lot.made.letters[4])
	_go(9.0, {"slower": 1.0})
	ok(lot.made.letters[0].at >= Fire.NEVER, "light a wrong one and the first still stands")
	# the towers
	_fresh(1)
	lot.pos = Vector3(-150, 60, 0)
	_burn_legs(_find("tower 0"))
	_go(75.0, {"slower": 1.0})
	ok(lot.falls.towers_down >= 5, "the towers fall one into the next (%d)" % lot.falls.towers_down)
	# what rolls stays on the lot
	for name in ["donut", "wheel"]:
		_fresh(1)
		lot.pos = Vector3(-150, 60, 0)
		var mv: Object = _find(name)
		mv.asked = true
		mv.start.call(mv)
		ok(mv.path.size() > 20 and mv.path[0].distance_to(mv.path[-1]) > 25.0, "the %s rolls away (%.0f m)" % [name, mv.path[0].distance_to(mv.path[-1])])
		for p: Vector3 in mv.path:
			if Vector2(p.x, p.z).length() > Set.LIMIT or not p.is_finite():
				ok(false, "the %s rolls off the lot" % name)
				break
	# he waves
	_fresh(1)
	lot.pos = Vector3(-60, 30, -40)
	for c in lot.made.gorilla_cells:
		fire.light(c, fire.mid[c])
	_go(6.0, {"slower": 1.0})
	var arm: Object = _find("arm")
	ok(arm.at < Fire.NEVER, "the gorilla's motors start and he waves")


func _water() -> void:
	for take in 4:
		_fresh(take)
		ok(lot.water.rain == (take >= 2) and lot.water.driving == (take == 3), "take %d has the right water in it" % take)
	# a sprinkler puts something out
	_fresh(2)
	lot.pos = Vector3(-150, 60, 0)
	for s: Vector3 in lot.made.sprinklers:
		for c in fire.around(s, 5.0):
			if fire.kind[c] == Fire.WOOD:
				fire.light(c, fire.mid[c])
	_go(18.0, {"slower": 1.0})
	ok(lot.water.stopped > 3, "the sprinklers put things out (%d)" % lot.water.stopped)
	var steam := 0
	for c in range(1, fire.count):
		steam += int(fire.state[c] == Fire.WET)
	ok(steam > 0, "and they are wet")
	# burn the legs of the water tower: it falls, the street is flooded, the sprinklers are dry
	_burn_legs(lot.made.water_tower)
	_go(30.0, {"slower": 1.0})
	ok(lot.water.flood_at < Fire.NEVER, "the water tower falls when its legs burn")
	ok(not lot.water.sprinkles(0, fire.now) and not lot.water.sprinkles(1, fire.now + 8.0), "then the sprinklers run dry")
	ok(lot.water.flooded(Vector3(0, 1, -30)), "and Main Street is flooded")
	_go(45.0, {"slower": 1.0})
	ok(not lot.water.flooded(Vector3(0, 1, -30)), "but not for ever")
	# the truck goes where it burns most, and home when it is empty
	_fresh(3)
	lot.pos = Vector3(-150, 60, 0)
	var from: Vector2 = lot.water.at
	for c in fire.around(Vector3(0, 4, 30), 22.0):
		fire.light(c, fire.mid[c])
	var near := INF
	for i in 24:
		_go(1.0, {"slower": 1.0})
		near = minf(near, lot.water.at.distance_to(Vector2(0, 30)))
		ok(Vector2(lot.water.at).length() < Set.LIMIT, "the water truck stays on the lot")
	ok(near < 40.0 and from.distance_to(lot.water.at) > 20.0, "the water truck drives to the biggest fire (%.0f m)" % near)
	lot.water.tank = 0.0
	_go(45.0, {"slower": 1.0})
	ok(lot.water.trips >= 1, "and drives back to fill up")


func _secrets() -> void:
	_fresh(0)
	var made: RefCounted = lot.made
	var had: Dictionary = lot.secrets.duplicate()
	lot.secrets = {}
	lot.pos = Vector3(-150, 60, 0)
	for list: PackedInt32Array in [made.lantern_cells, made.popcorn, made.piano, made.moon_cells]:
		for c in list:
			fire.light(c, fire.mid[c])
	_burn_legs(made.saucer)
	_go(26.0, {"slower": 1.0})
	lot.pos = made.model_at + Vector3.UP * 0.5
	_go(3.0, {"slower": 1.0})
	for name: String in lot.magic.NAMES:
		ok(lot.magic.found.has(name) and lot.secrets.has(name), "secret found: " + name)
	lot.secrets = had
	ok(not FileAccess.file_exists("res://music/backlot-9.mp3") or lot.ear.own_song != null or m._place_song() != null, "the place for its song works")
	ok(m._place_song_path() == "" or m._place_song_path().ends_with("backlot-9.mp3"), "and it waits for a song of its own")


# ---------------------------------------------------------------- 6: takes, the breath, less motion

func _takes() -> void:
	# the film ends by itself
	_fresh(2)
	for c in lot.made.first_cells:
		fire.light(c, fire.mid[c])
	_go(1.0, {"slower": 1.0})
	fire.now = lot.FILM[2] - 0.5
	_go(1.0, {"slower": 1.0})
	ok(lot.act == lot.CLAP, "the clapperboard falls when the film is full")
	ok(lot.best > 0.0 or fire.part < 0.001, "and counts what burned")
	lot.stop()
	# just burn never ends
	_fresh(0)
	for c in lot.made.first_cells:
		fire.light(c, fire.mid[c])
	fire.now = 5000.0
	_go(3.0, {"slower": 1.0})
	ok(lot.act == lot.PLAY and not lot.water.rain and not lot.water.driving, "just burn has no water and no end")
	# the film clock does not start before something burns
	_fresh(1)
	lot.pos = Vector3(0, 40, 30)
	_go(6.0, {"slower": 1.0})
	ok(fire.now == 0.0, "the camera waits for the first flame")
	# bigger, wider
	var ring := []
	for s in [1.0, 1500.0, 13000.0]:
		_fresh(0)
		lot.size = s
		lot.breathe()
		_go(0.9, {"slower": 1.0})
		ring.append(lot.ring_most)
	ok(ring[0] > 3.0 and ring[1] > ring[0] * 1.4 and ring[2] > ring[1] * 1.4, "the bigger you are, the bigger the ring (%s)" % [ring])
	# hot air carries you up
	_fresh(0)
	lot.size = 4000.0
	lot.pos = Vector3(0, 8, 40)
	_go(6.0, {"steer": Vector2(0.6, 1.0)})
	var cold: float = lot.pos.y
	_fresh(0)
	for c in fire.around(Vector3(0, 6, 30), 34.0):
		fire.light(c, fire.mid[c])
	_go(3.0, {"slower": 1.0})
	lot.size = 4000.0
	lot.pos = Vector3(0, 8, 40)
	_go(6.0, {"steer": Vector2(0.6, 1.0)})
	ok(lot.pos.y > cold + 6.0, "a big fire carries you higher (%.0f, and %.0f without)" % [lot.pos.y, cold])
	# with the wind you are quicker than against it
	var way := []
	for s in [1.0, -1.0]:
		_fresh(0)
		lot.pos = Vector3(0, 6, 0)
		lot.wind_dir = 0.0
		lot.wind_goal = 0.0
		lot.wind_k = 8.0
		lot.wind_goal_k = 8.0
		lot._wind_t = 99.0
		lot.yaw = -PI * 0.5 * s
		_go(3.0, {})
		way.append(absf(lot.pos.x))
	ok(way[0] > way[1] * 1.3 and way[1] > 3.0, "with the wind you are quick, against it you work (%s)" % [way])
	# not too much of anything
	var lamps := 0
	var dark := 0
	for c: Light3D in lot.root.find_children("*", "Light3D", true, false):
		lamps += 1
		dark += int(c.shadow_enabled)
	ok(lamps <= 20 and dark <= 4, "there are only a few real lights (%d, and %d with shadows)" % [lamps, dark])


func _calm() -> void:
	var was: bool = m.calm.less_motion
	m.calm.less_motion = true
	_fresh(1)
	for c in fire.around(Vector3(0, 6, 60), 16.0):
		fire.light(c, fire.mid[c])
	_go(3.0, {"slower": 1.0})
	ok(lot.look.set_mat.get_shader_parameter("quiet") == 1.0, "less motion calms the flames")
	var shake := 0.0
	var last: Vector3 = m.cam.global_position
	var step := Vector3.ZERO
	_go(3.0, {"slower": 1.0})
	last = m.cam.global_position
	for i in 60:
		_go(DT * 1.01, {"slower": 1.0})
		var now: Vector3 = m.cam.global_position - last
		if i > 1:
			shake = maxf(shake, (now - step).length())
		step = now
		last = m.cam.global_position
	ok(shake < 0.06, "the camera never shakes (%.3f)" % shake)
	m.calm.less_motion = was


# ---------------------------------------------------------------- and nothing is left

func _gone() -> void:
	var sound: bool = m.sound.on
	m.sound.set_on(true)
	_fresh(0)
	for c in fire.around(Vector3(0, 6, 40), 40.0):
		fire.light(c, fire.mid[c])
	_go(4.0, {"steer": Vector2(0.4, 0.0)})
	ok(fire.live.size() > 30 and lot.ear.loud_now() > 0, "a big fire is burning before you leave")
	m.set_place(m.MARSH)
	ok(fire.live.is_empty() and fire.film.is_empty() and fire.part == 0.0 and fire.due.is_empty(), "nothing keeps burning after you go")
	var clock: float = fire.now
	_go(2.0, {})
	ok(fire.now == clock and fire.live.is_empty(), "and it does not go on where you cannot see it")
	ok(lot.ear.loud_now() == 0, "nothing of it is heard any more")
	ok(m._presence_state() != "playing as the fire", "Discord knows that you left")
	var lamps := 0
	for c: Light3D in lot.root.find_children("*", "Light3D", true, false):
		lamps += int(c.is_visible_in_tree())
	ok(lamps == 0, "no lamp of it shines anywhere else")
	m.set_place(m.LOT)
	ok(fire.live.is_empty() and lot.act == lot.WATCH, "and when you come back, the whole set stands")
	m.set_place(m.MARSH)
	m.sound.set_on(sound)
	lot.ride = {}
