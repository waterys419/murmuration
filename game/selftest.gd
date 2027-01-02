extends Node
const Lake := preload("res://lake.gd")
const LakeBirds := preload("res://lake_birds.gd")
## Headless check: steps through every sky, the falcon, wind, roost and a new evening.

var m: Node
var t := 0.0
var step_us: Array = []
var frames := 0
var log_lines: Array = []
var failures := 0


func _ready() -> void:
	m = get_parent()
	_run()


func _p(s: String) -> void:
	print("[selftest] ", s)


func _wait(sec: float) -> void:
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _check_west() -> void:
	await load("res://west_test.gd").new().run(self)


func _check_moon() -> void:
	await load("res://moon_test.gd").new().run(self)


func _check_edges() -> void:
	load("res://edge_test.gd").new().run(self)


func _check_backlot() -> void:
	await load("res://lot_test.gd").new().run(self)


func _stats(tag: String) -> void:
	var f: Flock = m.flock
	var us := Time.get_ticks_usec()
	f.step(1.0 / 60.0)
	var el := Time.get_ticks_usec() - us
	var minp := Vector3(1e9, 1e9, 1e9)
	var maxp := -minp
	var bad := 0
	var rad := 0.0
	var live := 0
	for i in f.n:
		if f.landed[i] == 1:
			continue
		var p := Vector3(f.px[i], f.py[i], f.pz[i])
		if not p.is_finite():
			bad += 1
			continue
		minp = minp.min(p); maxp = maxp.max(p)
		rad += p.distance_to(f.center)
		live += 1
	var spd := Vector3(f.vx[0], f.vy[0], f.vz[0]).length()
	_p("%s: n=%d landed=%d center=%s size=%s avgdist=%.1f speed0=%.1f act=%.2f step_ms=%.2f falcon=%d ev=%.2f phase=%d nonfinite=%d" % [
		tag, f.n, f.landed_count, str(f.center.round()), str((maxp - minp).round()), rad / maxf(live, 1), spd, f.activity, el / 1000.0, m.falcon.state, m.ev, m.phase, bad])
	if bad > 0:
		failures += 1


func _check_presence(state: String) -> void:
	var expected := {
		"details": m.place + " · " + m.sky_name(), "state": state, "timestamps": {"start": Presence.started_at},
		"assets": {"large_image": "https://raw.githubusercontent.com/waterys419/murmuration/master/art/logo-512.png", "large_text": "Murmuration"},
	}
	var valid := Presence.last_activity == expected
	if Presence.DISCORD_APP_ID.is_empty():
		valid = valid and Presence.client == null and not Presence.is_processing()
	else:
		valid = valid and Presence.client != null and Presence.client.app_id == Presence.DISCORD_APP_ID
		valid = valid and Presence.client._wanted_activity == expected
	if not valid:
		_p("FAIL presence: " + str(expected))
		failures += 1


func _check_delayed_presence() -> void:
	if DisplayServer.get_name() != "headless":
		return
	var delayed := preload("res://discord_presence.gd").new()
	delayed._app_id = "headless-test"
	delayed._addon_path = "res://missing_presence_test.gd"
	add_child(delayed)
	delayed.update_activity("first snow", "night")
	delayed._addon_path = delayed.ADDON
	delayed._process(19.0)
	if delayed.client != null:
		_p("FAIL presence retried early"); failures += 1
	delayed._process(1.0)
	if delayed.client == null or delayed.client._wanted_activity != delayed.last_activity:
		_p("FAIL deferred presence"); failures += 1
	delayed.queue_free()


func _pad_check(ok: bool, label: String) -> void:
	if not ok:
		_p("FAIL controller " + label)
		failures += 1


func _button(index: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(index: JoyButton) -> void:
	_button(index, true)
	_button(index, false)


func _axis(index: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = index
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


# Traverse the layout by actual D-pad events, including wrapped toggle rows.
func _check_menu_routes() -> void:
	var first: Control = m.menu_controls[0]
	var reached := [first]
	var index := 0
	while index < reached.size():
		var control: Control = reached[index]
		index += 1
		for direction in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			if control is HSlider and direction in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
				continue
			control.grab_focus()
			_tap(direction)
			var target := get_viewport().gui_get_focus_owner()
			if target != null and not reached.has(target):
				reached.append(target)
	var shown := 0
	for control in m.menu_controls:
		if control.is_visible_in_tree():
			shown += 1
	_pad_check(reached.size() == shown, "menu routes %d/%d" % [reached.size(), shown])
	first.grab_focus()


# The second page: everything on it can be reached, B goes back to the first page, and so does Esc.
func _check_settings_page() -> void:
	var was := get_viewport().gui_get_focus_owner()
	m.settings_btn.pressed.emit()
	await get_tree().process_frame
	_pad_check(m.settings_page.visible and not m.main_page.visible and m.settings_btn.has_focus(), "settings page")
	var reached: Array = [m.settings_btn]
	var index := 0
	while index < reached.size():
		for direction in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			if reached[index] is HSlider and direction in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
				continue
			reached[index].grab_focus()
			_tap(direction)
			var target := get_viewport().gui_get_focus_owner()
			if target != null and not reached.has(target):
				reached.append(target)
		index += 1
	var shown: int = m.menu_controls.filter(func(c): return c.is_visible_in_tree()).size()
	_pad_check(reached.size() == shown, "settings routes %d/%d" % [reached.size(), shown])
	_tap(JOY_BUTTON_B)
	_pad_check(m.menu.visible and m.main_page.visible and not m.settings_page.visible, "B back to the first page")
	# the keyboard: the first arrow shows where you are, the next one walks, Enter chooses, Esc goes back
	var here: String = m.place
	_menu_key(KEY_DOWN)
	_pad_check(m.key_nav and not m.pad_active and m.place_buttons[here].has_focus(), "arrow keys start here")
	_menu_key(KEY_DOWN)
	_menu_key(KEY_DOWN)
	_pad_check(m.sky_buttons.values().has(get_viewport().gui_get_focus_owner()), "arrow keys walk")
	m.settings_btn.grab_focus()
	_menu_key(KEY_ENTER)
	_pad_check(m.settings_page.visible, "Enter chooses")
	_menu_key(KEY_ESCAPE)
	_pad_check(m.menu.visible and m.main_page.visible, "Esc goes back one step")
	# the whole menu fits in the window, also after the longer page
	await get_tree().process_frame
	await get_tree().process_frame
	var view: Vector2 = get_viewport().get_visible_rect().size
	_pad_check(m.menu.size.x * m.menu.scale.x <= view.x and m.menu.size.y * m.menu.scale.y <= view.y, "menu fits")
	m._use_pad(true)
	was.grab_focus()


func _menu_key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _check_city() -> void:
	_pad_check(m.rooftops.visible and not m.marsh.visible and m.city_mirror.visible and not m.marsh_mirror.visible, "city scenery")
	_pad_check(m.city_mirror.mesh == m.rooftops.mesh and m.rooftops.mesh.get_aabb().end.y > 60, "reflected skyline")
	_check_presence("flying as the wind")
	var daytime: float = m.city_mat.get_shader_parameter("dusk")
	m.ev = 1.0
	m.flash = 0.85
	m._apply_sky(0.0)
	_pad_check(m.city_mat.get_shader_parameter("dusk") > daytime and m.city_mat.get_shader_parameter("lightning") > 0.8, "windows and lightning")
	_pad_check(absf(m.sound._bell(0.05,196.0)) > absf(m.sound._bell(10.0,196.0)), "bell decay")
	m.ev = 0.0
	m.flash = 0.0
	m.set_sky("storm coming")
	m._apply_sky(4.0)
	_pad_check(m.rain.emitting and m.wet > 0.9 and m.sound.city, "rain and bells")
	m.set_sky(m.ORDER.front())
	m._apply_sky(4.0)
	m.falcon.call_now(m.flock)
	_pad_check(m.falcon.pos == m.City.PERCH, "tower launch")
	m.falcon.state = Falcon.AWAY
	m.falcon.timer = 20.0
	m.start_roost()
	m.phase_t = 46.0
	var f: Flock = m.flock
	for i in 180:
		m._update_phase(0.05)
		f.step(0.05)
		if f.landed_count > f.n / 2:
			break
	_pad_check(f.landed_count > 0 and f.roost_c == m.City.GROVE, "pine descent")
	m.phase_t = 101.0
	m._update_phase(0.05)
	_check_presence("flying as the wind")
	_pad_check(f.landed_count == f.n and f.py[0] > 20.0, "pine roost")
	m.set_place(m.MARSH)
	_pad_check(f.py[0] < 5.0 and not m.rain.visible and m.marsh_mirror.visible, "switch at night")
	m.set_place(m.CITY)
	m.new_evening()
	_pad_check(f.py[0] > 20.0 and f.landed_count == 0, "pine takeoff")
	m._update_phase(6.0)
	m.set_place(m.MARSH)
	m.set_sky("first snow")
	m._apply_sky(5.0)
	_pad_check(m.snow.emitting and m.settled > 0.0 and not m.sound.city, "marsh snowfall")
	m.set_sky(m.ORDER.front())
	m._apply_sky(5.0)
	_pad_check(not m.snow.emitting and is_zero_approx(m.settled), "snow thaw")
	_p("place checks complete")


func _lake_check(ok: bool, label: String) -> void:
	if not ok:
		_p("FAIL lake " + label)
		failures += 1


func _memory() -> Array:
	return [OS.get_static_memory_usage(), Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)]


func _draws() -> int:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)


func _check_lake() -> void:
	var f: Flock = m.flock
	var button: Button = m.place_buttons.get(m.LAKE)
	_lake_check(button != null and button.text == m.LAKE and button.get_parent() == m.place_buttons[m.CITY].get_parent(), "button beside the others")
	m.set_place(m.MARSH)
	var marsh_wind: float = m.water_mat.get_shader_parameter("wind")
	button.pressed.emit()
	_lake_check(m.place == m.LAKE and button.button_pressed and not m.place_buttons[m.MARSH].button_pressed, "button press")
	_lake_check(m.lake.visible and m.lake_mirror.visible and not m.marsh.visible and not m.rooftops.visible and not m.city_mirror.visible, "scenery")
	var same := true
	_lake_check(m.lake_mirror.get_child_count() == m.lake.get_child_count() - 3, "reflection children")
	for i in m.lake_mirror.get_child_count():
		var a: Node = m.lake.get_child(i)
		var b: Node = m.lake_mirror.get_child(i)
		if a is MeshInstance3D:
			same = same and a.mesh == b.mesh
		elif a is MultiMeshInstance3D:
			same = same and a.multimesh == b.multimesh
	_lake_check(same, "reflection shares meshes")
	_check_presence("flying as the wind")
	_lake_check(m.sound.lake and not m.sound.city, "lake sound")
	_lake_check(absf(m.sound._loon(1.0)) > 0.0 and m.sound._loon(5.0) == 0.0 and absf(m.sound._loon(1.2)) < 0.05, "loon call")
	_lake_check(m.water_mat.get_shader_parameter("wind") < marsh_wind, "calm water")

	# far ranges: layered, paler further away, uneven ridges
	var built := Lake.new()
	built.build()
	var box: AABB = built.mountain_mesh.get_aabb()
	_lake_check(box.end.y > 450.0 and box.end.y < 760.0 and box.end.x < 2120.0 and box.position.x > -2120.0, "ranges inside the water plane %s" % str(box))
	var paler := true
	for i in range(1, Lake.RANGES.size()):
		var near: Color = Lake.RANGES[i - 1][3]
		var far: Color = Lake.RANGES[i][3]
		paler = paler and far.get_luminance() > near.get_luminance() and far.b >= far.r
	_lake_check(paler, "ranges paler and bluer")
	for layer in Lake.RANGES.size():
		var lo: float = Lake.RANGES[layer][1]
		var hi: float = Lake.RANGES[layer][2]
		var h := PackedFloat32Array()
		for k in 720:
			h.append(built._ridge(layer, TAU * k / 720.0, lo, hi))
		var mean := 0.0
		for v in h:
			mean += v
		mean /= h.size()
		var spread := 0.0
		for v in h:
			spread += (v - mean) * (v - mean)
		spread = sqrt(spread / h.size())
		# compare every 30 degree window with every other one: no copies
		var worst := INF
		for a in range(0, 720, 20):
			for b in range(a + 60, 720, 20):
				var diff := 0.0
				for k in 60:
					diff += absf(h[(a + k) % 720] - h[(b + k) % 720])
				worst = minf(worst, diff / 60.0)
		_lake_check(spread > (hi - lo) * 0.1 and worst > (hi - lo) * 0.03, "ridge %d uneven (spread %.0f, closest window %.1f)" % [layer, spread, worst])

	# pines: on land, in groups of mixed height, never a row of copies
	var trees: Array = built.trees
	var wet_feet := 0
	var tallest := 0.0
	var shortest := INF
	var grove := 0
	for tr in trees:
		var o: Vector3 = tr[0]
		var on_island := Vector2(o.x - Lake.ISLAND.x, o.z - Lake.ISLAND.z).length() < Lake.ISLAND_R
		if on_island and o.y + tr[1] > Lake.ROOST.y:
			grove += 1
		if not on_island and Vector2(o.x, o.z).length() < Lake.shore_radius(atan2(o.z, o.x)):
			wet_feet += 1
		tallest = maxf(tallest, tr[1])
		shortest = minf(shortest, tr[1])
	_lake_check(trees.size() > 4500 and wet_feet == 0, "pines on land (%d, %d in water)" % [trees.size(), wet_feet])
	_lake_check(tallest / shortest > 1.8, "mixed heights %.1f to %.1f" % [shortest, tallest])
	_lake_check(grove >= 15, "island grove %d" % grove)
	var gaps := PackedFloat32Array()
	for i in range(0, mini(trees.size(), 3000), 7):
		var best := INF
		for j in range(0, mini(trees.size(), 3000)):
			if i != j:
				best = minf(best, (trees[i][0] as Vector3).distance_to(trees[j][0]))
		gaps.append(best)
	gaps.sort()
	_lake_check(gaps[gaps.size() / 10] < gaps[gaps.size() * 9 / 10] * 0.5, "uneven spacing")

	# the camera keeps out of the island trees
	m.focus = Lake.ISLAND + Vector3(0, 20, 0)
	m.yaw = 0.0
	m._place_camera(2.0)
	var cp: Vector3 = m.cam.global_position
	_lake_check(Vector2(cp.x - Lake.ISLAND.x, cp.z - Lake.ISLAND.z).length() >= Lake.ISLAND_R + 31.0, "camera off the island")

	# weather
	m.set_sky("storm coming")
	m._apply_sky(4.0)
	_lake_check(m.rain.emitting and m.rain.visible and m.sound.rain > 0.5, "rain")
	m.set_sky("first snow")
	m._apply_sky(5.0)
	for i in 30:
		m._apply_sky(1.0)
	_lake_check(m.snow.emitting and m.settled > 0.9 and m.pine_mat.get_shader_parameter("snow") > 0.9 and m.range_mat.get_shader_parameter("snow") > 0.9, "snow on pines and peaks")
	m.set_sky(m.ORDER.front())
	m._apply_sky(5.0)
	for i in 30:
		m._apply_sky(1.0)
	_lake_check(not m.rain.emitting and not m.snow.emitting and m.settled < 0.01, "clear again")
	var day: float = m.shore_mat.get_shader_parameter("dusk")

	# the falcon waits on the dead pine
	m.falcon.state = Falcon.AWAY
	m.falcon.call_now(f)
	_lake_check(m.falcon.pos == Lake.PERCH and Lake.PERCH.y > 25.0, "falcon perch")
	m.falcon.state = Falcon.AWAY
	m.falcon.timer = 20.0

	# roost in the island pines, then switch places at night and back
	m.start_roost()
	m.phase_t = 46.0
	for i in 200:
		m._update_phase(0.05)
		f.step(0.05)
		if f.landed_count > f.n / 2:
			break
	_lake_check(f.landed_count > 0 and f.roost_c == Lake.ROOST, "roost descent")
	m.phase_t = 101.0
	m._update_phase(0.05)
	_check_presence("flying as the wind")
	var into_grove := Vector2(f.px[0] - Lake.ROOST.x, f.pz[0] - Lake.ROOST.z).length() < f.roost_r
	_lake_check(f.landed_count == f.n and is_equal_approx(f.py[0], Lake.ROOST.y + 2.0) and into_grove, "island roost")
	m.ev = 1.0
	m._apply_sky(0.0)
	_lake_check(m.shore_mat.get_shader_parameter("dusk") > day + 0.5, "cabin window at night")
	m.set_place(m.MARSH)
	_lake_check(f.py[0] < 5.0 and not m.lake.visible and not m.rain.visible, "lake to marsh at night")
	m.set_place(m.LAKE)
	m.new_evening()
	_lake_check(f.landed_count == 0 and f.py[0] > Lake.ROOST.y, "island takeoff")
	m._update_phase(6.0)
	m.ev = 0.0

	# memory stays flat while the three places swap many times
	var places := [m.MARSH, m.CITY, m.LAKE]
	var rendered := DisplayServer.get_name() != "headless"
	var draws := {}
	for k in 6:
		m.set_place(places[k % 3])
		await get_tree().process_frame
		if rendered:
			draws[m.place] = await _draws()
	var before := _memory()
	for k in 90:
		m.set_place(places[k % 3])
		m._apply_sky(0.1)
		await get_tree().process_frame
	await _wait(0.3)
	var after := _memory()
	_p("lake memory before %s after %s" % [str(before), str(after)])
	_lake_check(after[0] - before[0] < 512 * 1024 and after[1] <= before[1] + 2 and after[2] <= before[2] and after[3] == before[3], "memory flat over many switches")
	_lake_check(after[4] <= before[4] + 1024 * 1024, "video memory flat")
	if rendered:
		_p("draw calls %s" % str(draws))
		_lake_check(draws[m.LAKE] <= draws[m.CITY] + 6, "draw calls near the city's")
	m.set_place(m.MARSH)
	_lake_check(is_equal_approx(m.water_mat.get_shader_parameter("wind"), marsh_wind) or m.water_mat.get_shader_parameter("wind") >= marsh_wind * 0.9, "marsh water unchanged")
	m.set_sky(m.ORDER.front())
	_p("lake checks complete")


# What lives in the lake: it stays in the lake, it comes when you fly low, it waits for you, and it
# leaves nothing behind in the other places.
func _check_lake_light() -> void:
	var l: RefCounted = m.lake_light
	var was_place: String = m.place
	m.stop_flying()
	m.set_place(m.MARSH)
	l.step(0.1)
	_lake_check(not l.node.visible, "nothing of it in the marsh")
	m.set_process(false)
	m.set_place(m.LAKE)
	var dry := 0
	var jump := 0.0
	var before: Vector2 = l.at
	for i in 1800:
		l.step(1.0 / 20.0)
		jump = maxf(jump, before.distance_to(l.at))
		before = l.at
		if not l._open(l.at, 6.0):
			dry += 1
	_lake_check(l.node.visible and dry == 0 and l.state == l.WANDER, "it swims by itself and keeps to the water, %d times on land" % dry)
	_lake_check(jump < 2.0, "it never jumps, at most %.2f m" % jump)
	_lake_check(not l.birds.on and not l.birds.node.visible, "no light birds before the bloom")
	# fly low across the lake, round and round
	m.start_flying(m.Pilot.BIRD)
	var p: RefCounted = m.pilot
	var seen := {}
	var early_birds := false
	var a := 0.0
	dry = 0
	for i in 3600:
		a += 13.0 / 110.0 / 30.0
		p.pos = Vector3(cos(a) * 110.0 - 40.0, 5.0, sin(a) * 110.0 + 30.0)
		p.yaw = atan2(-sin(a), cos(a))
		if l.state == l.RING and l.t > 8.0:
			p.pos = Vector3(l.heart.x, 5.0, l.heart.y)
		l.step(1.0 / 30.0)
		seen[l.state] = true
		if l.state != l.BLOOM and l.birds.on:
			early_birds = true
		if not l._open(l.at, 6.0):
			dry += 1
		if l.state == l.BLOOM and l.t > 3.0:
			break
	_lake_check(seen.has(l.FOLLOW) and seen.has(l.RING), "it comes, and then it waits for you: %s" % str(seen.keys()))
	_lake_check(l.found == 1 and l.bloom > 0.5 and m.msg.text == l.SAY, "you find it, and it opens")
	_lake_check(dry == 0, "still never on land, %d" % dry)
	_lake_check(m.sound.notes.size() <= m.sound.MAX_VOICES, "only a few notes at once")
	_lake_check(not early_birds and l.birds.on and l.birds.node.visible, "light birds start only in the bloom")
	_lake_check(l.birds.node.multimesh != null and l.birds.node.multimesh.instance_count == LakeBirds.BIRDS * (1 + LakeBirds.SPARKS) and l.birds.node.get_child_count() == 0 and l.birds.mat.shader != null, "one MultiMesh and one shader for all light birds")
	_lake_check(LakeBirds.climb(0.0) <= 0.11 and LakeBirds.climb(2.0) > 2.0 and LakeBirds.climb(LakeBirds.RISE_T) >= 30.0 and LakeBirds.TOP >= 30.0 and LakeBirds.TOP <= 40.0, "they rise above the water to about 34 m")
	m.stop_flying()
	m.sound.notes.clear()
	var mid_flight := false
	var lit := 0.0
	var lit_early: float = l.birds.glow
	for i in 620:
		l.step(1.0 / 10.0)
		if l.birds.on and l.birds.clock > 10.0:
			mid_flight = true
		if l.birds.on and l.birds.reach > 40.0:
			lit = maxf(lit, float(m.bird_mat.get_shader_parameter("catch_glow")))
	_lake_check(lit_early == 0.0 and lit > 0.9, "the real flock catches the light when they come close, and not before")
	_lake_check(float(m.bird_mat.get_shader_parameter("catch_glow")) == 0.0 and float(m.bird_mat_m.get_shader_parameter("catch_glow")) == 0.0, "and it is dark again at the end")
	_lake_check(mid_flight and not l.birds.on and not l.birds.node.visible, "they fly with the flock, then fade out")
	var quiet: bool = not m.sound.notes.is_empty()
	for n in m.sound.notes:
		quiet = quiet and n[3] <= 0.4
	_lake_check(quiet, "their notes stay soft and no more than a few")
	for i in 900:
		l.step(1.0 / 10.0)
	_lake_check(l.state == l.WANDER and l.bloom == 0.0 and l.trust < 0.1, "then it goes its own way again")
	# calm mode: fewer birds, slower, no spiral; they end too, and leaving the lake hides them
	m.calm.less_motion = true
	l.birds.start(l.heart, true)
	l.step(0.1)
	var bm: ShaderMaterial = l.birds.mat
	_lake_check(l.birds.on and l.birds.node.visible and is_equal_approx(float(bm.get_shader_parameter("density")), LakeBirds.CALM_DENSITY) and float(bm.get_shader_parameter("spiral")) == 0.0 and float(bm.get_shader_parameter("speed")) < 1.0 and float(bm.get_shader_parameter("flap")) < 1.0, "calm: fewer, slower, no spiral")
	_lake_check(LakeBirds.total(true) > LakeBirds.total(false) and LakeBirds.total(true) <= 62.0, "calm takes a little longer")
	for i in 620:
		l.step(0.1)
	_lake_check(not l.birds.on and not l.birds.node.visible, "calm birds end too")
	l.birds.start(l.heart, true)
	l.step(0.1)
	_lake_check(l.birds.on and l.birds.node.visible, "they are out before leaving")
	m.set_place(m.CITY)
	l.step(0.1)
	_lake_check(not l.birds.on and not l.birds.node.visible, "hidden after leaving the lake")
	m.set_place(m.LAKE)
	l.step(0.1)
	_lake_check(not l.birds.on and not l.birds.node.visible, "they do not restart on their own")
	m.calm.less_motion = false
	m.set_place(m.CITY)
	l.step(0.1)
	_lake_check(not l.node.visible, "nothing of it over the rooftops")
	_lake_check(not l.birds.node.visible, "nothing of the light birds over the rooftops")
	m.sound.notes.clear()
	m.set_place(was_place)
	m.set_process(true)


func _check_controller() -> void:
	var start_yaw: float = m.yaw
	var start_h: float = m.cam_h
	_axis(JOY_AXIS_LEFT_X, 0.1)
	m._move_pad(0.1)
	_pad_check(m.yaw == start_yaw and not m.pad_active, "deadzone")
	_axis(JOY_AXIS_LEFT_X, 0.8)
	_axis(JOY_AXIS_LEFT_Y, 0.6)
	m._move_pad(0.1)
	_pad_check(m.yaw < start_yaw and m.cam_h > start_h and m.hint.text == m.PAD_HINT, "walk and hints")
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	var walked: float = m.yaw
	_axis(JOY_AXIS_RIGHT_X, -0.9)
	_axis(JOY_AXIS_RIGHT_Y, -0.6)
	m._move_pad(0.1)
	_pad_check(m.yaw > walked and m.pitch > 0.0, "look")
	_button(JOY_BUTTON_A, true)
	await get_tree().process_frame
	_pad_check(m.flock.wind_on, "A wind")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_button(JOY_BUTTON_A, false)
	await get_tree().process_frame
	_pad_check(m.flock.wind_on, "RT wind")
	m._pad_connection_changed(0, false)
	await get_tree().process_frame
	_pad_check(not m.flock.wind_on and m.pad_look == Vector2.ZERO and not m.pad_active, "disconnect")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	m.yaw = start_yaw
	m.cam_h = start_h
	m.pitch = 0.0
	_tap(JOY_BUTTON_LEFT_SHOULDER)
	_pad_check(m.preset == m.ORDER.back(), "previous sky")
	_tap(JOY_BUTTON_RIGHT_SHOULDER)
	_pad_check(m.preset == m.ORDER.front(), "next sky")
	_tap(JOY_BUTTON_START)
	await _wait(0.15)
	_pad_check(m.menu.visible and m.menu_controls[0].has_focus(), "Start focus")
	_check_menu_routes()
	_tap(JOY_BUTTON_DPAD_RIGHT)
	await get_tree().process_frame
	_pad_check(m.menu_controls[1].has_focus(), "D-pad")
	_tap(JOY_BUTTON_A)
	await get_tree().process_frame
	_pad_check(m.place == m.CITY and not m.pad_a, "menu A place")
	_check_city()
	# the quiet places are the second row, and under them are the skies
	_tap(JOY_BUTTON_DPAD_DOWN)
	_pad_check(get_viewport().gui_get_focus_owner() == m.place_buttons[m.WONDER], "calm row")
	_tap(JOY_BUTTON_DPAD_DOWN)
	await get_tree().process_frame
	_pad_check(m.sky_buttons.values().has(get_viewport().gui_get_focus_owner()), "sky row")
	m.sky_buttons[m.ORDER[1]].grab_focus()
	_tap(JOY_BUTTON_A)
	_pad_check(m.preset == m.ORDER[1], "menu A sky")
	_axis(JOY_AXIS_LEFT_Y, 1.0)
	await _wait(0.1)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_pad_check(m.sky_fly.is_ancestor_of(get_viewport().gui_get_focus_owner()), "stick navigation")
	await _check_settings_page()
	_tap(JOY_BUTTON_DPAD_DOWN)
	_pad_check(get_viewport().gui_get_focus_owner() is HSlider, "slider row")
	var knob: HSlider = get_viewport().gui_get_focus_owner()
	var old: float = knob.value
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_pad_check(knob.value > old, "slider")
	_tap(JOY_BUTTON_DPAD_LEFT)
	_tap(JOY_BUTTON_B)
	_pad_check(not m.menu.visible and not m.menu_controls[0].has_focus(), "B back")
	_tap(JOY_BUTTON_B)
	_pad_check(not m.menu.visible, "B in game")
	_tap(JOY_BUTTON_START)
	_tap(JOY_BUTTON_START)
	_pad_check(not m.menu.visible, "Start close")
	m.set_sky(m.ORDER.front())
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2.ONE
	get_viewport().push_input(motion)
	_pad_check(m.hint.text == m.MOUSE_HINT, "mouse hints")
	_p("controller checks complete")


func _run() -> void:
	_check_delayed_presence()
	await _wait(1.0)
	if "--calmtest" in OS.get_cmdline_user_args():
		await _check_calm()
		_p("calm tests done; failures=%d" % failures)
		get_tree().quit(1 if failures > 0 else 0)
		return
	if "--flytest" in OS.get_cmdline_user_args():
		await _fly_tests()
		_p("fly tests done; failures=%d" % failures)
		get_tree().quit(1 if failures > 0 else 0)
		return
	if "--laketest" in OS.get_cmdline_user_args():
		await _check_lake_light()
		_p("lake light tests done; failures=%d" % failures)
		get_tree().quit(1 if failures > 0 else 0)
		return
	if "--dancetest" in OS.get_cmdline_user_args():
		failures += await load("res://dance_test.gd").new().run(self)
		_p("dance tests done; failures=%d" % failures)
		get_tree().quit(1 if failures > 0 else 0)
		return
	if "--westtest" in OS.get_cmdline_user_args():
		await _check_west()
		_p("west tests done; failures=%d" % failures)
		get_tree().quit(1 if failures > 0 else 0)
		return
	var comet := "--cometest" in OS.get_cmdline_user_args()
	if comet or "--roundtest" in OS.get_cmdline_user_args():
		if comet:
			await load("res://comet_test.gd").new().run(self)
		else:
			load("res://round_test.gd").new().run(self)
		m.stop_flying()
		m.set_place(m.MARSH)
		m.music.stop()
		m.place_music.stop()
		await _wait(0.4)
		_p("%s tests done; failures=%d" % ["comet" if comet else "round",failures])
		get_tree().quit(int(failures > 0))
		return
	if "--moontest" in OS.get_cmdline_user_args():
		await _check_moon()
		_p("moon tests done; failures=%d" % failures)
		get_tree().quit(1 if failures > 0 else 0)
		return
	if "--lottest" in OS.get_cmdline_user_args():
		await _check_backlot()
		_p("backlot tests done; failures=%d" % failures)
		get_tree().quit(1 if failures > 0 else 0)
		return
	if "--edgetest" in OS.get_cmdline_user_args():
		_check_edges()
		_p("edge tests done; failures=%d" % failures)
		get_tree().quit(1 if failures > 0 else 0)
		return
	await _check_controller()
	await _check_lake()
	await _check_lake_light()
	if not "--short" in OS.get_cmdline_user_args():  # these five can also run by themselves, side by side
		await _check_calm()
		await _check_west()
		await _check_moon()
		_check_edges()
		await _check_backlot()
	_stats("start")
	_check_presence("flying as the wind")
	for name in m.ORDER:
		m.set_sky(name)
		_check_presence("flying as the wind")
		await _wait(2.5)
		_stats("sky " + name)
		_dump("sky_" + name.replace(" ", "_"))
	m.set_sky("golden hour")
	# timing at the largest flock
	m.flock.set_count(Flock.MAXN)
	var tot := 0
	for k in 60:
		var us := Time.get_ticks_usec()
		m.flock.step(1.0 / 60.0)
		tot += Time.get_ticks_usec() - us
	_p("huge flock step avg ms=%.2f" % (tot / 60.0 / 1000.0))
	m.flock.set_count(int(lerpf(1200.0, Flock.MAXN, 0.5)))
	tot = 0
	for k in 60:
		var us := Time.get_ticks_usec()
		m.flock.step(1.0 / 60.0)
		tot += Time.get_ticks_usec() - us
	_p("default flock step avg ms=%.2f" % (tot / 60.0 / 1000.0))
	# falcon
	m.falcon.call_now(m.flock)
	var struck := false
	var end := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		if m.falcon.just_struck:
			struck = true
			_p("falcon struck at %s, waves=%d" % [str(m.falcon.pos.round()), m.flock.waves.size()])
			await _wait(0.4)
			_dump("falcon_a")
			await _wait(0.8)
			_dump("falcon_b")
			break
	if not struck:
		_p("FAIL falcon never reached the flock"); failures += 1
	await _wait(2.0)
	_stats("after falcon")
	# wind
	m.mouse = get_viewport().get_visible_rect().size * 0.5
	m.lhold = true
	await _wait(2.0)
	_stats("wind held")
	_dump("wind")
	m.lhold = false
	await _wait(1.0)
	# the menu buttons
	m.toggle_menu()
	await _wait(0.3)
	_check_text(m.ui)
	m.toggle_menu()
	m.sound.set_on(true)
	await _wait(1.0)
	m.sound.set_on(false)
	# roost
	m.start_roost()
	_check_presence("flying as the wind")
	var r_end := Time.get_ticks_msec() + 120000
	var last := -1
	while Time.get_ticks_msec() < r_end and m.phase == m.ROOST:
		await _wait(5.0)
		if m.flock.landed_count != last:
			last = m.flock.landed_count
			_stats("roosting")
			_dump("roost_%s" % char(97 + mini(m.flock.landed_count * 8 / maxi(m.flock.n, 1), 9)))
	_stats("after roost")
	if m.phase != m.NIGHT:
		_p("FAIL roost did not finish"); failures += 1
	_check_presence("flying as the wind")
	m.new_evening()
	_check_presence("flying as the wind")
	await _wait(6.0)
	_stats("new evening")
	_dump("new_evening")
	if m.flock.landed_count > 0:
		_p("FAIL birds still in reeds"); failures += 1
	await _clip_test()
	await _fly_tests()
	_p("frames rendered loop ok; failures=%d" % failures)
	get_tree().quit(1 if failures > 0 else 0)


# ---------------------------------------------------------------- wind, settings and flying

func _fly_check(ok: bool, label: String) -> void:
	if not ok:
		_p("FAIL fly " + label)
		failures += 1


func _mouse_button(down: bool, at: Vector2, double := false, index := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = down
	e.double_click = double
	e.position = at
	e.global_position = at
	get_viewport().push_input(e)


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		get_viewport().push_input(e)


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func _check_settings() -> void:
	var path: String = m.settings_path
	_fly_check(path != m.SETTINGS, "self test keeps its own settings file")
	_fly_check(not m.cursor_scares and not m.cursor_btn.button_pressed, "cursor off by default")
	# a file from before there was a version: whatever it says, the cursor starts off
	var old := ConfigFile.new()
	old.set_value("settings", "cursor_avoid", true)
	old.set_value("clips", "enabled", false)
	old.save(path)
	m.cursor_scares = false
	m.load_settings()
	_fly_check(not m.cursor_scares, "old settings without a version")
	old.set_value("settings", "version", 1)
	old.save(path)
	m.load_settings()
	_fly_check(not m.cursor_scares, "old settings version one")
	var clip_only := ConfigFile.new()
	clip_only.set_value("clips", "enabled", true)
	clip_only.save(path)
	m.load_settings()
	_fly_check(not m.cursor_scares, "a clip only settings file")
	# turning it on in the menu is kept, and the other lines in the file stay
	m.cursor_btn.button_pressed = true
	var back := ConfigFile.new()
	back.load(path)
	_fly_check(m.cursor_scares and back.get_value("settings", "cursor_avoid") == true and back.get_value("settings", "version") == m.SETTINGS_VERSION and back.get_value("clips", "enabled") == true, "menu choice saved")
	m.cursor_scares = false
	m.load_settings()
	_fly_check(m.cursor_scares, "saved choice comes back")
	m.cursor_btn.button_pressed = false
	m.load_settings()
	_fly_check(not m.cursor_scares, "turned off again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_p("settings checks complete")


func _check_wind() -> void:
	var f: Flock = m.flock
	var size := get_viewport().get_visible_rect().size
	m.lhold = false
	m.puff = 0.0
	await _wait(0.6)
	# moving the mouse over them does nothing
	for k in 40:
		var e := InputEventMouseMotion.new()
		var at := size * Vector2(0.2 + k * 0.015, 0.5 + sin(k * 0.3) * 0.2)
		e.position = at
		e.global_position = at
		e.relative = Vector2(8, 3)
		get_viewport().push_input(e)
		await get_tree().process_frame
		if f.cursor_on or f.wind_on:
			break
	_fly_check(not f.cursor_on and not f.wind_on and m.mouse_idle < 1.0, "hovering does nothing")
	# with the menu option on, the old avoid-the-cursor comes back
	m.cursor_scares = true
	var e2 := InputEventMouseMotion.new()
	e2.position = size * 0.5
	e2.relative = Vector2(3, 0)
	get_viewport().push_input(e2)
	await _frames(2)
	_fly_check(f.cursor_on and not f.wind_on, "cursor option")
	m.cursor_scares = false
	await _frames(2)
	_fly_check(not f.cursor_on, "cursor option off")
	# a quick click is one short puff
	var toggles: int = m.full_toggles
	m.flock.gust = 0.0
	_mouse_button(true, size * 0.5)
	await _frames(1)
	_mouse_button(false, size * 0.5)
	await _frames(1)
	_fly_check(f.wind_on and f.gust >= 25.0, "click puffs")
	await _wait(0.6)
	_fly_check(not f.wind_on, "puff stops")
	# quick clicks never switch full screen
	_mouse_button(true, size * 0.5)
	_mouse_button(false, size * 0.5)
	_mouse_button(true, size * 0.5, true)
	_mouse_button(false, size * 0.5)
	await _frames(2)
	_fly_check(m.full_toggles == toggles, "double click is not full screen")
	_key(KEY_F)
	_fly_check(m.full_toggles == toggles + 1, "F for full screen")
	_key(KEY_F)
	await _wait(0.6)
	# holding blows for as long as it is held
	_mouse_button(true, size * 0.5)
	var held := true
	var t_end := Time.get_ticks_msec() + 1200
	while Time.get_ticks_msec() < t_end:
		await get_tree().process_frame
		held = held and f.wind_on
	_fly_check(held and f.gust > 40.0, "hold blows")
	_mouse_button(false, size * 0.5)
	await _wait(0.6)
	_fly_check(not f.wind_on and not m.lhold, "letting go stops")
	_p("wind checks complete")


func _fly_steps(k: int, dt := 1.0 / 60.0) -> float:
	# fly by hand, k frames, and return how close the camera came to going under
	var f: Flock = m.flock
	var g: RefCounted = m.grounds[m.place]
	var cam_low := INF
	for i in k:
		m._fly(dt)
		if m.pilot.mode == m.Pilot.HAWK:
			m.falcon.step(dt, f)
			f.falcon_pos = m.falcon.pos
			f.falcon_vel = m.falcon.vel
		if i % 2 == 0:
			f.step(dt * 2.0)
		m._chase_camera(dt)
		var cp: Vector3 = m.cam.global_position
		cam_low = minf(cam_low, cp.y - g.height(cp.x, cp.z))
	return cam_low


func _check_hero_pose(hero: Node3D, kind: int) -> void:
	var p := preload("res://pilot.gd").new()
	p.start(kind, Vector3(3, 6, 9), Vector3.FORWARD * p.TUNE[kind].cruise)
	hero.fly(p, 0.0)
	var glide: Transform3D = hero.hand[1].transform
	var shoulder: Transform3D = hero.arm[1].transform
	_fly_check(hero.triangles > 1000 and hero.triangles <= 15000, "detailed hero within triangle budget")
	_fly_check(glide.origin.y > shoulder.origin.y, "gliding wings rise slightly")
	p.flap = 1.0
	hero.fly(p, 0.08)
	_fly_check(hero.arm[1].transform != shoulder and hero.hand[1].transform != glide, "shoulder and wrist beat")
	var tip: Basis = hero.arm[1].basis.inverse() * hero.hand[1].basis
	_fly_check(not tip.is_equal_approx(shoulder.basis.inverse() * glide.basis), "wrist lags shoulder")
	var fan: Basis = hero.tail[0].basis
	p.flap = 0.0
	p.speed = p.TUNE[kind].slow
	hero.fly(p, 0.1)
	_fly_check(not fan.is_equal_approx(hero.tail[0].basis), "braking spreads tail")
	p.bank = 0.65
	hero.fly(p, 0.1)
	_fly_check(hero.head.basis != Basis.IDENTITY, "bank stabilises head")
	if kind == p.HAWK:
		p.dive_t = 0.7
		hero.fly(p, 0.3)
		_fly_check(hero.hand[1].position.x < glide.origin.x * 0.6, "dive tucks wrist")
		p.dive_t = 0.0
		hero.fly(p, 0.3)
		_fly_check(hero.hand[1].transform.is_equal_approx(glide), "wings reopen after dive")
	p.vel = Vector3.DOWN
	hero.fly(p, 0.01)
	_fly_check(hero.basis.is_finite() and not is_zero_approx(hero.basis.determinant()), "wall slide keeps heading")
	var mirrored: bool = hero.transform == hero.reflection.transform
	for i in hero.get_child_count():
		var part: MeshInstance3D = hero.get_child(i)
		var other: MeshInstance3D = hero.reflection.get_child(i)
		mirrored = mirrored and part.mesh == other.mesh and part.transform == other.transform
	_fly_check(mirrored and hero.reflection.global_position.y == -p.pos.y, "mirror uses identical pose and geometry")


func _check_controlled(kind: int) -> void:
	var bird: bool = kind == m.Pilot.BIRD
	var hawk: bool = kind == m.Pilot.HAWK
	_fly_check(m.pilot_inst.visible == bird and m.pilot_inst.reflection.visible == bird, "starling only when piloted")
	_fly_check(m.pilot_hawk.visible == hawk and m.pilot_hawk.reflection.visible == hawk, "peregrine only when piloted")
	for inst in m.watching_hawks:
		_fly_check(inst.visible != hawk and inst.multimesh == m.falcon.mm, "watching hawk and mirror switch back")


func _check_fly_bird() -> void:
	var f: Flock = m.flock
	m.set_place(m.MARSH)
	var n0 := f.n
	_key(KEY_1)
	var p: RefCounted = m.pilot
	_fly_check(p.mode == m.Pilot.BIRD and f.ctrl >= 0 and f.ctrl < f.n and m.pilot_inst.visible, "key one takes a bird")
	_check_presence("flying as the brightest star")
	_check_controlled(m.Pilot.BIRD)
	var took: int = f.ctrl
	m.lhold = true
	await _frames(2)
	_fly_check(not f.wind_on, "no wind while flying")
	_fly_check(m.wind_cue.arcs.is_empty() or m.wind_cue.arcs[-1].age > 0.0, "no new wind arcs while flying")
	var cue: Control = m.WindCue.new()
	cue.blow(true, Vector2(50, 50), 0.0, 0.02)
	var small: float = cue.arcs[0].power
	for i in 60:
		cue.blow(true, Vector2(50, 50), 1.0, 0.02)
	_fly_check(cue.arcs.size() <= cue.MOST and cue.arcs[-1].power > small * 2.0, "wind arcs grow with the hold")
	for i in 60:
		cue.blow(false, Vector2(50, 50), 0.0, 0.02)
	_fly_check(cue.arcs.is_empty() and not cue.visible, "wind arcs fade after letting go")
	cue.free()
	m.lhold = false
	_fly_check(m.hint.text == m._fly_hint_text() and m.hint.text.contains("middle click") and not m.hint.text.is_empty(), "controls line")
	f.step(1.0 / 30.0)
	var b := took * 16
	_fly_check(is_zero_approx(f.buf[b + 12]) and is_zero_approx(f.buf[b + 13]) and is_zero_approx(f.buf[b + 14]), "its flock copy is hidden")
	m.fly_override = {"steer": Vector2(0.1, 0.0)}
	var start: Vector3 = p.pos
	var cam_low := _fly_steps(240)
	_fly_check(p.pos.distance_to(start) > 30.0 and p.lowest >= -0.001 and cam_low >= 1.5, "flies (moved %.0f, low %.2f, camera %.2f)" % [p.pos.distance_to(start), p.lowest, cam_low])
	# the camera sits softly behind
	var to_bird: Vector3 = p.pos - m.cam.global_position
	_fly_check(to_bird.length() < m.fly_dist[m.Pilot.BIRD] * 2.0 and to_bird.normalized().dot(p.forward()) > 0.5, "camera behind")
	# the neighbours fly along with it
	var near := 0
	var along := 0.0
	for i in f.n:
		if i == f.ctrl or f.landed[i] == 1:
			continue
		var q := Vector3(f.px[i], f.py[i], f.pz[i])
		if q.distance_to(p.pos) < 18.0:
			near += 1
			along += Vector3(f.vx[i], f.vy[i], f.vz[i]).normalized().dot(p.vel.normalized())
	_fly_check(near >= 3 and along / maxf(near, 1) > 0.6, "neighbours fly along (%d, %.2f)" % [near, along / maxf(near, 1)])
	# wheel moves the camera in and out
	var d0: float = m.fly_dist[m.Pilot.BIRD]
	_mouse_button(true, Vector2.ZERO, false, MOUSE_BUTTON_WHEEL_UP)
	_fly_check(m.fly_dist[m.Pilot.BIRD] < d0, "wheel distance")
	m.fly_dist[m.Pilot.BIRD] = d0
	# W, S and Space
	m.fly_override = {"faster": 1.0}
	_fly_steps(120)
	var fast: float = p.speed
	m.fly_override = {"slower": 1.0}
	_fly_steps(150)
	var slow: float = p.speed
	var y0: float = p.pos.y
	m.fly_override = {"up": true}
	_fly_steps(90)
	_fly_check(fast > 20.0 and slow < 9.0 and p.pos.y > y0 + 3.0, "faster %.1f slower %.1f flap up %.1f" % [fast, slow, p.pos.y - y0])
	m.fly_override = {}
	# give it back with key zero
	var at: Vector3 = p.pos
	_key(KEY_0)
	_fly_check(p.mode == m.Pilot.NONE and f.ctrl == -1 and not m.pilot_inst.visible, "key zero gives it back")
	_check_controlled(m.Pilot.NONE)
	_fly_check(Vector3(f.px[took], f.py[took], f.pz[took]).is_equal_approx(at) and f.landed[took] == 0 and f.n == n0, "it rejoins where it was")
	f.step(1.0 / 30.0)
	_fly_check(Vector3(f.buf[b + 12], f.buf[b + 13], f.buf[b + 14]).length() > 1.0, "drawn in the flock again")
	# Esc and the menu button also work
	m.start_flying(m.Pilot.BIRD)
	_key(KEY_ESCAPE)
	_fly_check(p.mode == m.Pilot.NONE and not m.menu.visible, "Esc goes back to watching")
	var fly_button: Button = null
	for c in m.menu.find_children("*", "Button", true, false):
		if c.text == "fly as the brightest star":
			fly_button = c
	_fly_check(fly_button != null, "menu button")
	if fly_button:
		m.toggle_menu()
		fly_button.pressed.emit()
		_fly_check(p.mode == m.Pilot.BIRD and not m.menu.visible, "menu button flies")
	# F9 still saves while flying, and the controller's clip button too
	var saving: bool = m.clips.enabled
	m.clips.enabled = false
	m.msg.text = ""
	_key(KEY_F9)
	_fly_check(m.msg.text != "" and p.mode == m.Pilot.BIRD, "F9 while flying")
	m.msg.text = ""
	_tap(JOY_BUTTON_Y)
	_fly_check(m.msg.text != "" and p.mode == m.Pilot.BIRD, "Y while flying")
	m.clips.enabled = saving
	# the controller: stick steers, triggers, B back
	_axis(JOY_AXIS_LEFT_X, 0.9)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	var yaw0: float = p.yaw
	_fly_steps(120)
	_fly_check(angle_difference(yaw0, p.yaw) < -0.3 and p.speed > 14.0 and m.hint.text == m.FLY_HINTS[m.Pilot.BIRD][1], "stick steers, RT faster")
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_tap(JOY_BUTTON_B)
	_fly_check(p.mode == m.Pilot.NONE and f.ctrl == -1, "B goes back")
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2.ONE
	get_viewport().push_input(motion)
	_p("bird checks complete")


func _hold(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _level_start(p: RefCounted) -> void:
	p.pos = Vector3(0, 70, 0)
	p.yaw = 0.0
	p.pitch = 0.0
	p.turn_vel = 0.0
	p.speed = m.Pilot.TUNE[p.mode].cruise
	m.fly_steer = Vector2.ZERO
	m._chase_camera(1.0)


func _turned(p: RefCounted, frames: int) -> float:
	var y0: float = p.yaw
	var total := 0.0
	var last: float = p.yaw
	for k in frames:
		m._fly(1.0 / 60.0)
		total += angle_difference(last, p.yaw)
		last = p.yaw
	return total


# Keys steer, gently. The mouse never steers. Right drag only moves the camera.
func _check_fly_keys() -> void:
	var p: RefCounted = m.pilot
	m.set_place(m.MARSH)
	m.fly_override = {}
	m.start_flying(m.Pilot.BIRD)
	_level_start(p)
	var size := get_viewport().get_visible_rect().size
	# moving the mouse all over the screen gives no turn and no climb
	var yaw0: float = p.yaw
	for k in 90:
		var e := InputEventMouseMotion.new()
		var at := size * Vector2(0.03 + 0.94 * k / 90.0, 0.1 + 0.8 * fmod(k * 0.37, 1.0))
		e.position = at
		e.global_position = at
		e.relative = Vector2(30, -20)
		get_viewport().push_input(e)
		m._fly(1.0 / 60.0)
	_fly_check(not m.pad_active and absf(angle_difference(yaw0, p.yaw)) < 0.0001 and absf(p.turn_vel) < 0.0001 and absf(p.pitch) < 0.001 and m.fly_steer == Vector2.ZERO, "mouse movement alone does not steer")
	# holding a turn key turns, gently
	_level_start(p)
	_hold(KEY_RIGHT, true)
	var held := _turned(p, 180)
	_hold(KEY_RIGHT, false)
	_fly_check(held < -1.0 and held > -3.6 and absf(p.pitch) < 0.05, "holding right turns (%.2f in three seconds)" % held)
	# a short tap is a small correction
	_level_start(p)
	_hold(KEY_D, true)
	var tap := _turned(p, 6)
	_hold(KEY_D, false)
	tap += _turned(p, 180)
	_fly_check(tap < -0.002 and tap > held * 0.08, "a short tap turns only a little (%.3f)" % tap)
	# W climbs to about twenty five degrees, Shift speeds up, Ctrl slows down
	_level_start(p)
	_hold(KEY_W, true)
	_hold(KEY_SHIFT, true)
	_turned(p, 180)
	var climb: float = p.pitch
	var fast: float = p.speed
	_hold(KEY_W, false)
	_hold(KEY_SHIFT, false)
	_hold(KEY_CTRL, true)
	_turned(p, 240)
	var slow: float = p.speed
	_hold(KEY_CTRL, false)
	_fly_check(climb > 0.3 and climb < m.Pilot.MAX_PITCH + 0.02 and fast > 18.0 and slow < 9.0, "W climbs %.2f, Shift %.1f, Ctrl %.1f" % [climb, fast, slow])
	# no key held: it levels out and glides straight at cruise speed
	p.pitch = 0.4
	p.turn_vel = 0.9
	m.fly_steer = Vector2(0.8, 0.8)
	_turned(p, 360)
	_fly_check(absf(p.pitch) < 0.03 and absf(p.turn_vel) < 0.02 and m.fly_steer == Vector2.ZERO and absf(p.speed - m.Pilot.TUNE[m.Pilot.BIRD].cruise) < 1.0, "no input returns to level flight (pitch %.3f turn %.3f)" % [p.pitch, p.turn_vel])
	# right drag looks around, and never changes where it flies (camera mode one: it returns behind)
	m.set_camera_stays(false)
	_level_start(p)
	for k in 30:
		m._fly(1.0 / 60.0)
		m._chase_camera(1.0 / 60.0)
	var heading: Vector3 = p.forward()
	yaw0 = p.yaw
	_mouse_button(true, size * 0.5, false, MOUSE_BUTTON_RIGHT)
	for k in 30:
		var e := InputEventMouseMotion.new()
		e.position = size * 0.5
		e.relative = Vector2(30, 6)
		get_viewport().push_input(e)
		m._fly(1.0 / 60.0)
		m._chase_camera(1.0 / 60.0)
	var side: float = (p.pos - m.cam.global_position).normalized().dot(p.forward())
	_fly_check(absf(angle_difference(yaw0, p.yaw)) < 0.0001 and p.forward().is_equal_approx(heading) and absf(m.look_yaw) > 1.0 and side < 0.6, "right drag moves only the camera (look %.2f, camera %.2f)" % [m.look_yaw, side])
	_mouse_button(false, size * 0.5, false, MOUSE_BUTTON_RIGHT)
	for k in 300:
		m._fly(1.0 / 60.0)
		m._chase_camera(1.0 / 60.0)
	var behind: float = (p.pos - m.cam.global_position).normalized().dot(p.forward())
	_fly_check(absf(m.look_yaw) < 0.05 and behind > 0.8, "camera drifts back behind (%.2f)" % behind)
	m.set_camera_stays(true)
	# the sensitivity slider is kept, and a quicker setting turns faster
	m.steer_slider.value = 1.0
	_level_start(p)
	_hold(KEY_D, true)
	var quick := _turned(p, 60)
	_hold(KEY_D, false)
	var cfg := ConfigFile.new()
	cfg.load(m.settings_path)
	m.steer_sense = 0.3
	m.load_settings()
	_fly_check(is_equal_approx(m.steer_sense, 1.0) and is_equal_approx(float(cfg.get_value("settings", "steer_sense", 0.0)), 1.0), "sensitivity saved")
	m.steer_slider.value = 0.3
	_level_start(p)
	_hold(KEY_D, true)
	var gentle := _turned(p, 60)
	_hold(KEY_D, false)
	_fly_check(quick < gentle * 1.5 and gentle < 0.0, "quick steering turns faster (%.2f against %.2f)" % [quick, gentle])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(m.settings_path))
	m.stop_flying()
	_p("key steering: held %.2f, tap %.3f, climb %.2f, gentle %.2f, quick %.2f" % [held, tap, climb, gentle, quick])
	_p("key steering checks complete")


func _right_drag(size: Vector2, moves: int) -> void:
	_mouse_button(true, size * 0.5, false, MOUSE_BUTTON_RIGHT)
	for k in moves:
		var e := InputEventMouseMotion.new()
		e.position = size * 0.5
		e.relative = Vector2(30, 6)
		get_viewport().push_input(e)
		m._fly(1.0 / 60.0)
		m._chase_camera(1.0 / 60.0)
	_mouse_button(false, size * 0.5, false, MOUSE_BUTTON_RIGHT)


func _camera_steps(frames: int, g: RefCounted) -> Array:
	# returns [lowest camera height over the ground, biggest jump in one frame]
	var low := INF
	var jump := 0.0
	var last: Vector3 = m.cam.global_position
	for k in frames:
		m._fly(1.0 / 60.0)
		m._chase_camera(1.0 / 60.0)
		var cp: Vector3 = m.cam.global_position
		low = minf(low, cp.y - g.height(cp.x, cp.z))
		jump = maxf(jump, cp.distance_to(last))
		last = cp
	return [low, jump]


# The two camera modes: it returns behind the bird, or it stays where you put it.
func _check_camera_modes() -> void:
	var p: RefCounted = m.pilot
	var size := get_viewport().get_visible_rect().size
	DirAccess.remove_absolute(ProjectSettings.globalize_path(m.settings_path))
	m.set_place(m.MARSH)
	m.fly_override = {}
	_fly_check(m.camera_stays and m.camera_btn.button_pressed and m.menu_controls.has(m.camera_btn), "camera stays by default, switch in the menu")
	m.start_flying(m.Pilot.BIRD)
	_level_start(p)
	var g: RefCounted = m.grounds[m.place]
	# stays: after a right drag, five seconds of flying and turning keep the angle
	_right_drag(size, 30)
	var kept: float = m.look_yaw
	m.fly_override = {"steer": Vector2(0.4, 0.0)}
	var yaw0: float = p.yaw
	var r := _camera_steps(300, g)
	var side: float = (p.pos - m.cam.global_position).normalized().dot(p.forward())
	var near: float = p.pos.distance_to(m.cam.global_position)
	_fly_check(absf(kept) > 1.0 and is_equal_approx(m.look_yaw, kept) and side < 0.6 and absf(angle_difference(yaw0, p.yaw)) > 0.5, "stays where I put it (look %.2f, camera %.2f)" % [m.look_yaw, side])
	_fly_check(near < m.fly_dist[m.Pilot.BIRD] * 2.0 and r[0] >= 1.5, "still follows the bird (%.1f away, %.2f over the ground)" % [near, r[0]])
	m.fly_override = {}
	# a middle click brings it back behind, smoothly
	_mouse_button(true, size * 0.5, false, MOUSE_BUTTON_MIDDLE)
	_mouse_button(false, size * 0.5, false, MOUSE_BUTTON_MIDDLE)
	r = _camera_steps(180, g)
	var behind: float = (p.pos - m.cam.global_position).normalized().dot(p.forward())
	_fly_check(is_zero_approx(m.look_yaw) and behind > 0.8 and r[1] < 1.5, "middle click centres smoothly (%.2f, biggest step %.2f)" % [behind, r[1]])
	# the right stick looks around too, the way you push it, and never steers
	yaw0 = p.yaw
	_axis(JOY_AXIS_RIGHT_X, 0.9)
	r = _camera_steps(45, g)
	var right: Vector3 = p.forward().cross(Vector3.UP)
	var turned: float = (-m.cam.global_basis.z).dot(right)
	_fly_check(m.look_yaw < -0.8 and turned > 0.4 and r[1] < 1.5 and absf(angle_difference(yaw0, p.yaw)) < 0.001, "right stick looks right, the bird flies on (look %.2f, view %.2f)" % [m.look_yaw, turned])
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	kept = m.look_yaw
	_axis(JOY_AXIS_RIGHT_Y, -0.9)
	_camera_steps(20, g)
	_fly_check(m.look_pitch < -0.2 and is_equal_approx(m.look_yaw, kept), "right stick up looks up (%.2f)" % m.look_pitch)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	_axis(JOY_AXIS_RIGHT_X, -0.9)
	r = _camera_steps(240, g)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_fly_check(absf(m.look_yaw) <= PI and r[0] > 1.0 and r[1] < 1.5, "right stick goes all the way round (biggest step %.2f)" % r[1])
	kept = m.look_yaw
	m.calm.drifting = true
	_axis(JOY_AXIS_RIGHT_X, 0.9)
	_camera_steps(5, g)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_fly_check(m.calm.drifting and m.look_yaw != kept, "looking around does not stop the drift")
	m.calm.drifting = false
	_button(JOY_BUTTON_RIGHT_STICK, true)
	_button(JOY_BUTTON_RIGHT_STICK, false)
	_camera_steps(240, g)
	_fly_check(is_zero_approx(m.look_yaw) and is_zero_approx(m.look_pitch), "clicking the right stick centres (%.2f)" % m.look_yaw)
	m._use_pad(false)
	# switching the mode while flying works at once
	_right_drag(size, 30)
	kept = m.look_yaw
	m.camera_btn.button_pressed = false
	_camera_steps(30, g)
	_fly_check(not m.camera_stays and absf(m.look_yaw) < absf(kept) * 0.8, "mode change while flying")
	m.camera_btn.button_pressed = true
	# the choice is saved and loads again; a file from before it existed still loads, as stays
	m.set_camera_stays(false)
	var cfg := ConfigFile.new()
	cfg.load(m.settings_path)
	m.camera_stays = true
	m.load_settings()
	_fly_check(cfg.get_value("settings", "camera_stays", true) == false and not m.camera_stays, "returns mode saved and loaded")
	var old := ConfigFile.new()
	old.set_value("settings", "version", 2)
	old.set_value("settings", "cursor_avoid", false)
	old.set_value("settings", "steer_sense", 0.3)
	old.save(m.settings_path)
	m.load_settings()
	_fly_check(m.camera_stays and is_equal_approx(m.steer_sense, 0.3), "older settings load, camera stays")
	m.set_camera_stays(true)
	m.load_settings()
	_fly_check(m.camera_stays, "stays mode saved and loaded")
	# switching starling and hawk keeps the angle; a fresh start begins behind
	m.look_yaw = 1.2
	m.look_pitch = 0.3
	m.start_flying(m.Pilot.HAWK)
	_fly_check(is_equal_approx(m.look_yaw, 1.2) and is_equal_approx(m.look_pitch, 0.3), "angle kept from starling to hawk")
	m.start_flying(m.Pilot.BIRD)
	_fly_check(is_equal_approx(m.look_yaw, 1.2), "angle kept from hawk to starling")
	m.stop_flying()
	m.start_flying(m.Pilot.BIRD)
	_fly_check(m.look_yaw == 0.0 and m.look_pitch == 0.0, "fresh start behind the bird")
	# the mouse still never steers, in either mode
	_level_start(p)
	for k in 60:
		var e := InputEventMouseMotion.new()
		e.position = size * Vector2(0.1 + k / 70.0, 0.3)
		e.relative = Vector2(25, -15)
		get_viewport().push_input(e)
		m._fly(1.0 / 60.0)
	_fly_check(absf(p.turn_vel) < 0.0001 and absf(p.pitch) < 0.001, "mouse never steers")
	# never into a building: beside the old tower, looking back toward it
	m.stop_flying()
	m.set_place(m.CITY)
	m.start_flying(m.Pilot.BIRD)
	g = m.grounds[m.place]
	p.pos = m.City.TOWER + Vector3(12, 22, 0)
	p.yaw = -PI * 0.5  # flying away from the tower, so behind is the tower
	p.pitch = 0.0
	p.turn_vel = 0.0
	m.fly_dist[m.Pilot.BIRD] = 14.0
	m.look_yaw = 0.0
	m.look_pitch = 0.0
	m.fly_override = {"slower": 1.0}
	m._chase_camera(1.0)
	var blocked := 0
	for k in 60:
		m._fly(1.0 / 60.0)
		m._chase_camera(1.0 / 60.0)
		var cp: Vector3 = m.cam.global_position
		for j in range(3, 9):
			var q: Vector3 = p.pos.lerp(cp, j / 8.0)
			if q.y < g.height(q.x, q.z) - 0.01:
				blocked += 1
	_fly_check(blocked == 0, "camera never behind a wall (%d)" % blocked)
	m.fly_dist[m.Pilot.BIRD] = 6.0
	m.fly_override = {}
	m.stop_flying()
	m.set_place(m.MARSH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(m.settings_path))
	_p("camera mode checks complete")


func _check_fly_hawk() -> void:
	var f: Flock = m.flock
	var fa: Falcon = m.falcon
	var p: RefCounted = m.pilot
	m.set_place(m.MARSH)
	fa.auto = true
	fa.state = Falcon.AWAY
	fa.timer = 0.0
	var n0 := f.n
	var landed0 := f.landed_count
	_key(KEY_2)
	_fly_check(p.mode == m.Pilot.HAWK and fa.controlled and not m.pilot_inst.visible, "key two takes the hawk")
	_check_presence("flying as the hawk")
	_check_controlled(m.Pilot.HAWK)
	# fly at the flock and dive through it
	var waves_seen := 0
	var struck := false
	var dodge_max := 0.0
	var reached := INF
	for k in 420:
		var to: Vector3 = f.center - p.pos
		var turn := angle_difference(p.yaw, atan2(-to.x, -to.z))
		m.fly_override = {"steer": Vector2(clampf(-turn * 2.0, -1, 1), clampf(to.y / maxf(Vector2(to.x, to.z).length(), 1.0) * 2.0, -1, 1)),
			"dive": k > 200 and to.length() < 70.0, "faster": 1.0}
		var w0 := f.waves.size()
		var last_t: float = f.waves.back().w if w0 > 0 else -1.0
		m._fly(1.0 / 60.0)
		fa.step(1.0 / 60.0, f)
		struck = struck or fa.just_struck
		f.falcon_pos = fa.pos
		f.falcon_vel = fa.vel
		m.wave_cool -= 1.0 / 60.0
		if (p.dive_t > 0.0 or p.speed > 24.0) and m.wave_cool <= 0.0 and fa.pos.distance_to(f.center) < 50.0:
			f.add_wave(fa.pos)
			m.wave_cool = 0.6
		if f.waves.size() > w0 or (w0 > 0 and f.waves.back().w != last_t):
			waves_seen += 1
		if k % 2 == 0:
			f.step(1.0 / 30.0)
			dodge_max = maxf(dodge_max, f.activity)
		reached = minf(reached, p.pos.distance_to(f.center))
	_fly_check(fa.state != Falcon.STOOP and fa.state != Falcon.PASS and not struck and fa.controlled, "no hunting of its own")
	_fly_check(reached < 40.0 and waves_seen > 0 and dodge_max > 0.25, "the flock reacts (came within %.0f, waves %d, stir %.2f)" % [reached, waves_seen, dodge_max])
	var finite := true
	for i in f.n:
		finite = finite and is_finite(f.px[i] + f.py[i] + f.pz[i])
	_fly_check(f.n == n0 and f.landed_count == landed0 and finite and p.lowest >= -0.001, "no bird hurt")
	m.fly_override = {}
	# give it back: it climbs away, then hunts on its own again
	_tap(JOY_BUTTON_B)
	_fly_check(p.mode == m.Pilot.NONE and not fa.controlled and fa.state == Falcon.CLIMB, "hawk given back")
	_check_presence("flying as the wind")
	_check_controlled(m.Pilot.NONE)
	for k in 600:
		fa.step(1.0 / 30.0, f)
	_fly_check(fa.state == Falcon.AWAY and fa.auto, "goes away, hunting on")
	fa.timer = 0.0
	fa.step(1.0 / 30.0, f)
	_fly_check(fa.hunting(), "hunts again by itself")
	fa.state = Falcon.AWAY
	fa.timer = 20.0
	_p("hawk checks complete")


# Every place: the land and things on it are where the meshes are, and you cannot fly through them.
func _check_fly_ground() -> void:
	var places := {m.MARSH: [], m.CITY: [], m.LAKE: []}
	# courses: [start, yaw facing, steer, dive]
	places[m.MARSH] = [[Vector3(0, 30, 0), 0.0, Vector2(0, -1), false],
		[Vector3(200, 6, 0), -PI * 0.5, Vector2(0, -0.2), false],
		[Vector3(-180, 30, 150), PI * 0.75, Vector2(0.1, -0.6), true],
		[Vector3(0, 40, 300), PI, Vector2(0, 0), false]]
	places[m.CITY] = [[Vector3(0, 30, 0), 0.0, Vector2(0, -1), false],
		[Vector3(-20, 9, -150), PI * 0.5, Vector2(0, -0.3), false],
		[Vector3(-60, 30, -170), PI * 0.8, Vector2(0, -0.1), false],
		[Vector3(30, 18, 60), -PI * 0.5, Vector2(0.05, -0.5), true],
		[Vector3(0, 7, 120), 0.0, Vector2(0, -0.2), false]]
	places[m.LAKE] = [[Vector3(0, 30, 0), 0.0, Vector2(0, -1), false],
		[Vector3(30, 9, -60), -PI * 0.5, Vector2(0, -0.2), false],
		[Vector3(200, 12, 0), -PI * 0.5, Vector2(0, -0.1), false],
		[Vector3(0, 30, 420), PI, Vector2(0, -0.2), true],
		[Vector3(-120, 20, 60), 2.1, Vector2(0, -0.1), false]]
	for where in places:
		m.set_place(where)
		var g: RefCounted = m.grounds[where]
		var worst := INF
		var cam_low := INF
		for kind in [m.Pilot.BIRD, m.Pilot.HAWK]:
			m.start_flying(kind)
			var p: RefCounted = m.pilot
			for c in places[where]:
				p.pos = c[0]
				p.pos.y = maxf(p.pos.y, g.height(p.pos.x, p.pos.z) + 2.0)
				p.yaw = c[1]
				p.pitch = 0.0
				p.lowest = INF
				m.fly_override = {"steer": c[2], "dive": c[3], "faster": 1.0 if c[3] else 0.0}
				m._chase_camera(1.0)
				cam_low = minf(cam_low, _fly_steps(360))
				worst = minf(worst, p.lowest)
			# straight out to the edge: turned back gently, never past it
			p.pos = Vector3(0, 40, 0)
			p.yaw = 0.3
			p.pitch = 0.0
			m.fly_override = {"faster": 1.0}
			var far := 0.0
			for k in 5400:
				m._fly(1.0 / 30.0)
				far = maxf(far, Vector2(p.pos.x, p.pos.z).length())
			_fly_check(far <= g.limit + 0.01 and Vector2(p.pos.x, p.pos.z).length() < g.limit and p.pos.y <= g.ceiling, "%s edge %.0f of %.0f" % [where, far, g.limit])
			m.fly_override = {}
			m.stop_flying()
		_fly_check(worst >= -0.001 and cam_low >= 1.5, "%s never through the ground (closest %.3f, camera %.2f)" % [where, worst, cam_low])
	m.set_place(m.MARSH)
	_check_ground_matches()
	_p("ground checks complete")


func _below(g: RefCounted, v: Vector3, tol: float) -> bool:
	return g.height(v.x, v.z) < v.y - tol


# The height map must cover the real meshes: test their triangles, trees and houses.
func _check_ground_matches() -> void:
	var meshes := {m.CITY: [m.rooftops.mesh], m.LAKE: [], m.MARSH: []}
	for c in m.lake.get_children():
		if c is MeshInstance3D and c.mesh is ArrayMesh:
			meshes[m.LAKE].append(c.mesh)
	for c in m.marsh.get_children():
		if c is MeshInstance3D and c.mesh is ArrayMesh and c.position.y > 0.3:
			meshes[m.MARSH].append(c.mesh)
	for where in meshes:
		var g: RefCounted = m.grounds[where]
		var lift := 0.35 if where == m.MARSH else 0.0
		var checked := 0
		var bad := 0
		var worst := 0.0
		for mesh: ArrayMesh in meshes[where]:
			var arr := mesh.surface_get_arrays(0)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var tris := (idx.size() if idx.size() > 0 else v.size()) / 3
			var step := maxi(1, tris / 20000)
			for t in range(0, tris, step):
				var a: Vector3
				var b: Vector3
				var c: Vector3
				if idx.size() > 0:
					a = v[idx[t * 3]]; b = v[idx[t * 3 + 1]]; c = v[idx[t * 3 + 2]]
				else:
					a = v[t * 3]; b = v[t * 3 + 1]; c = v[t * 3 + 2]
				for q in [a, b, c, (a + b + c) / 3.0]:
					q.y += lift
					if absf(q.x) > g.limit or absf(q.z) > g.limit:
						continue
					checked += 1
					var miss: float = q.y - g.height(q.x, q.z)
					if miss > 0.5:
						bad += 1
						worst = maxf(worst, miss)
		_fly_check(checked > 1000 and bad * 1000 <= checked, "%s height map covers the meshes (%d of %d points above it, worst %.2f)" % [where, bad, checked, worst])
	# every lake pine top
	var built := Lake.new()
	built.build()
	var g2: RefCounted = m.grounds[m.LAKE]
	var low_trees := 0
	for tr in built.trees:
		var o: Vector3 = tr[0]
		if Vector2(o.x, o.z).length() < g2.limit and _below(g2, o + Vector3(0, tr[1], 0), 0.2):
			low_trees += 1
	_fly_check(low_trees == 0, "every lake pine is solid (%d not)" % low_trees)


func _check_songs() -> void:
	var first: AudioStream = m.music.stream
	var ok: bool = m.songs.size() == m.SONGS.size() and first == m.songs[0]
	for song in m.songs:
		ok = ok and song.get_length() > 60.0 and not song.loop
	m._next_song()
	ok = ok and m.music.stream == m.songs[1]
	m._next_song()
	ok = ok and m.music.stream == first
	if not ok:
		_p("FAIL songs do not take turns"); failures += 1
	# a place's own song fades in and out, and the switch in the menu quiets both
	# (a player only remembers being paused while it plays, so both play here)
	var was: String = m.place
	m.music.play()
	for key in m.PLACE_SONGS:
		var path: String = m._place_song_path(key)
		if key == m.MOON and path == "":
			# last fallback if no song is found: a few held notes, which follow the music switch
			m.place = key
			m._mix_music(m.MUSIC_FADE * 0.5)
			ok = m.moon.ear.held.playing and absf(m.place_mix - 0.5) < 0.01 and not m.music.stream_paused
			m._mix_music(m.MUSIC_FADE)
			ok = ok and m.place_mix == 1.0 and m.music.stream_paused and m.moon.ear.held.playing
			m.music_on = false
			m._mix_music(0.1)
			ok = ok and not m.moon.ear.held.playing
			m.music_on = true
			m.place = m.MARSH
			m._mix_music(m.MUSIC_FADE * 2.0)
			ok = ok and m.place_mix == 0.0 and not m.moon.ear.held.playing and not m.music.stream_paused
			m.place = was
			if not ok:
				_p("FAIL the held notes of the ringed moon"); failures += 1
			continue
		if path == "" and key == m.LOT:
			# its song is still to come: until then the others wait outside and come back when you leave
			m.place = key
			m._mix_music(m.MUSIC_FADE * 0.5)
			ok = absf(m.place_mix - 0.5) < 0.01 and m.place_music.stream == null
			m._mix_music(m.MUSIC_FADE)
			ok = ok and m.place_mix == 1.0 and m.music.stream_paused and not m.moon.ear.held.playing
			m.place = m.MARSH
			m._mix_music(m.MUSIC_FADE * 2.0)
			ok = ok and m.place_mix == 0.0 and m.place_music.stream == null and not m.music.stream_paused
			m.place = was
			if not ok:
				_p("FAIL the quiet of Backlot 9"); failures += 1
			continue
		var switched := false
		if m.music.stream and path == m.music.stream.resource_path:
			# already playing in the normal round: keep it on music, never double it on place_music
			m.place = key
			m._mix_music(m.MUSIC_FADE * 0.5)
			ok = m.place_mix == 0.0 and m.place_music.stream == null and not m.place_music.playing
			ok = ok and not m.music.stream_paused and is_equal_approx(m.music.volume_db, m.MUSIC_DB) and not m.moon.ear.held.playing
			m._next_song()
			ok = ok and m.music.stream == first
			m.music_on = false
			m._mix_music(0.1)
			ok = ok and m.music.stream_paused
			m.music_on = true
			m._mix_music(0.1)
			ok = ok and not m.music.stream_paused
			# arriving from another place's song fades cleanly back into music
			m.place = m.WEST
			m._mix_music(m.MUSIC_FADE * 2.0)
			m.place_music.play()
			m.place = key
			m._mix_music(m.MUSIC_FADE * 0.5)
			ok = ok and absf(m.place_mix - 0.5) < 0.01 and not m.music.stream_paused
			m._mix_music(m.MUSIC_FADE)
			ok = ok and m.place_mix == 0.0 and m.place_music.stream == null and not m.music.stream_paused and is_equal_approx(m.music.volume_db, m.MUSIC_DB)
			m.place = m.MARSH
			m._mix_music(m.MUSIC_FADE)
			ok = ok and m.place_mix == 0.0 and m.place_music.stream == null and not m.music.stream_paused
			if not ok:
				_p("FAIL the song of " + key + " when already playing"); failures += 1
			m._next_song()
			m.music.play()
			switched = true
		ok = path != "" and ResourceLoader.exists(path)
		m.place = key
		m._mix_music(m.MUSIC_FADE * 0.5)
		m.place_music.play()
		ok = ok and m.place_music.stream != null and m.place_music.stream.loop and m.place_music.stream.get_length() > 60.0
		ok = ok and absf(m.place_mix - 0.5) < 0.01 and not m.music.stream_paused
		m._mix_music(m.MUSIC_FADE)
		ok = ok and m.place_mix == 1.0 and m.music.stream_paused and is_equal_approx(m.place_music.volume_db, m.MUSIC_DB)
		m.music_on = false
		m._mix_music(0.1)
		ok = ok and m.music.stream_paused and m.place_music.stream_paused
		m.music_on = true
		m.place = m.MARSH
		m._mix_music(m.MUSIC_FADE * 2.0)
		ok = ok and m.place_mix == 0.0 and m.place_music.stream == null and not m.music.stream_paused and is_equal_approx(m.music.volume_db, m.MUSIC_DB)
		ok = ok and not first.loop
		if switched:
			m._next_song()
			m.music.play()
		m.place = was
		if not ok:
			_p("FAIL the song of " + key); failures += 1
	m.music.stop()


func _check_landing() -> void:
	const DT := 1.0 / 60.0
	for where in [m.MARSH, m.CITY, m.LAKE]:
		m.set_place(where)
		var g: RefCounted = m.grounds[where]
		for kind in [m.Pilot.BIRD, m.Pilot.HAWK]:
			m.start_flying(kind)
			var p: RefCounted = m.pilot
			var l: RefCounted = p.landing
			var hero: Node3D = m.pilot_inst if kind == m.Pilot.BIRD else m.pilot_hawk
			var label := "%s bird %s " % [where, kind]
			p.start(kind, Vector3(0, 32, 0), Vector3.FORWARD * 16)
			m.fly_override = {"steer": Vector2.ZERO}
			_key(KEY_L)
			_fly_check(l.state == l.APPROACH, label + "approach")
			_key(KEY_D)
			_fly_check(l.state == l.AIR, label + "steer cancels")
			if kind == m.Pilot.HAWK:
				_tap(JOY_BUTTON_X)
			else:
				_key(KEY_L)
			var braking := false
			for i in 2400:
				m._fly(DT)
				if l.state == l.REST:
					break
				if l.flare > 0.5 and p.flap > 0.2:
					braking = true
			var at: Vector3 = p.pos
			var floor_y: float = g.support(at)
			var feet: float = at.y - l.scale * (0.44 if kind == m.Pilot.HAWK else 0.34)
			_fly_check(braking and l.state == l.REST and floor_y > g.water and absf(feet - floor_y) < 0.001, label + "brake and land on solid ground")
			for i in 60:
				m._fly(DT)
			var head: Transform3D = hero.head.transform
			var toes := INF
			for v: Vector3 in hero.legs.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				toes = minf(toes, (hero.legs.global_transform * v).y)
			_fly_check(absf(toes - floor_y) < 0.01, label + "feet touch the perch")
			for i in 90:
				m._fly(DT)
			_fly_check(hero.legs.visible and hero.hand[1].position.x < 0.4 and l.folded == 1.0 and head != hero.head.transform, label + "folded and looking around")
			# standing on the ground must not push the camera into the bird, straight behind or looked around
			var kept_look := Vector2(m.look_yaw, m.look_pitch)
			for turn in [0.0, 1.6]:
				m.look_yaw = turn
				m._chase_camera(1.0)
				var gap: float = m.cam.global_position.distance_to(p.pos) / (1.75 * l.scale)
				_fly_check(gap > 0.35 and gap < 2.5, label + "camera beside the standing bird (%.2f)" % gap)
			m.look_yaw = kept_look.x
			m.look_pitch = kept_look.y
			_fly_check(at == p.pos and p.vel == Vector3.ZERO, label + "rest without drift")
			var yaw: float = p.yaw
			m.fly_override = {"steer": Vector2.RIGHT}
			for i in 30:
				m._fly(DT)
			_fly_check(at == p.pos and is_equal_approx(yaw - p.yaw, 0.6), label + "turn in place")
			m.fly_override = {"steer": Vector2.ZERO}
			if where == m.MARSH:
				_key(KEY_W)
			elif where == m.LAKE:
				_key(KEY_SPACE)
			elif kind == m.Pilot.BIRD:
				_key(KEY_L)
			else:
				_tap(JOY_BUTTON_X)
			m._fly(DT)
			_fly_check(l.state == l.LAUNCH and p.flap > 0.9, label + "takeoff")
			for i in 60:
				m._fly(DT)
			_fly_check(l.state == l.AIR and not hero.legs.visible and p.pos.y > floor_y + 3.0, label + "back in flight")
			m.fly_override = {}
			m.stop_flying()
	# changing place while standing goes on at flying speed
	for kind in [m.Pilot.BIRD, m.Pilot.HAWK]:
		m.set_place(m.LAKE)
		m.start_flying(kind)
		m.fly_override = {"steer": Vector2.ZERO}
		m._land_button()
		for i in 2400:
			m._fly(DT)
			if m.pilot.landing.state == m.pilot.landing.REST:
				break
		_fly_check(m.pilot.speed == 0.0, "standing before the place change %s" % kind)
		m.set_place(m.MARSH)
		var slow: float = m.pilot.TUNE[kind].slow
		_fly_check(m.pilot.speed >= slow and m.pilot.vel.length() >= slow and m.pilot.landing.state == m.pilot.landing.AIR, "a new place from a perch goes on flying %s" % kind)
		m.fly_override = {}
		m.stop_flying()
	# a mouse button let go outside the window
	m.lhold = true
	m.rdrag = true
	m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_fly_check(not m.lhold and not m.rdrag, "losing focus lets go of the mouse")
	m.set_place(m.MARSH)
	_p("landing checks complete")


func _fly_tests() -> void:
	m.phase = m.FLY
	m.ev = 0.0
	_check_settings()
	await _check_wind()
	_check_controlled(m.Pilot.NONE)
	var cluster: Mesh = m.flock.mm.mesh
	_check_hero_pose(m.pilot_inst, m.Pilot.BIRD)
	_check_hero_pose(m.pilot_hawk, m.Pilot.HAWK)
	await _check_fly_bird()
	_check_fly_keys()
	_check_camera_modes()
	await _check_fly_hawk()
	_fly_check(cluster == m.flock.mm.mesh and cluster.get_faces() == Meshes.bird_cluster(Flock.CLUSTER).get_faces(), "flock keeps original mesh")
	await _check_fly_ground()
	_check_songs()
	_check_landing()
	# speed: the full flock with a bird of yours among it
	m.flock.set_count(Flock.MAXN)
	for k in 30:
		m.flock.step(1.0 / 30.0)
	var watch := 0
	var fly := 0
	for round_ in 12:
		m.stop_flying()
		for k in 10:
			var us := Time.get_ticks_usec()
			m.flock.step(1.0 / 60.0)
			watch += Time.get_ticks_usec() - us
		m.start_flying(m.Pilot.BIRD)
		for k in 10:
			m._fly(1.0 / 60.0)
			var us := Time.get_ticks_usec()
			m.flock.step(1.0 / 60.0)
			fly += Time.get_ticks_usec() - us
	_p("huge flock step avg ms watching=%.2f flying=%.2f" % [watch / 120000.0, fly / 120000.0])
	m.stop_flying()
	m.flock.set_count(int(lerpf(1200.0, Flock.MAXN, m.count_k)))


func _clip_check(ok: bool, label: String) -> void:
	if not ok:
		_p("FAIL clip " + label)
		failures += 1


func _clip_test() -> void:
	var c: Node = m.clips
	c.enabled = false
	c._clear()
	var size := Vector2i(1280, 720)
	_clip_check(c._scaled_size(Vector2i(3840, 2160)) == size, "4K downscale")
	_clip_check(c._scaled_size(Vector2i(3840, 1080)) == Vector2i(1280, 360), "wide")
	_clip_check(c._scaled_size(Vector2i.ZERO) == Vector2i.ZERO, "minimized")
	c.output_size = size
	c.reads[0] = 1
	c._accept(PackedByteArray(), 0, 0.0, size)
	_clip_check(c.reads.is_empty() and c.jobs.is_empty(), "failed read slot")
	var block := PackedByteArray()
	block.resize(1024 * 1024)
	for i in 80:
		c._store([i, 0.0, block, 1280, 720])
	_clip_check(c.frame_bytes == c.MAX_BYTES and c.frames.size() == 64, "byte bound")
	c.enabled = true
	c.paused = true
	var before: float = c.clock
	c._process(600.0)
	_clip_check(c.clock == before and c.frames.size() == 64, "ten minute pause")
	c.paused = false
	c.enabled = false
	var small := ImageTexture.create_from_image(Image.create(640, 480, false, Image.FORMAT_RGBA8))
	c._prepare(small)
	c._store([81, 0.0, block, 1280, 720])
	_clip_check(c.frames.is_empty() and c.frame_bytes == 0 and c.capture.size == Vector2i(640, 480), "resize and late frame")
	c._memory_ok(1024 * 1024 * 1024)
	_clip_check(c.stopped and not c.enabled and not c.capture, "low memory")
	c.stopped = false
	c.output_size = size
	var us := Time.get_ticks_usec()
	for k in 372:
		while c.jobs.size() >= c.MAX_IN_FLIGHT:
			await get_tree().process_frame
		var img := Image.create(1280, 720, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.9, 0.6, 0.4))
		img.fill_rect(Rect2i(100 + k % 90 * 10, 400, 200, 200), Color(0.05, 0.05, 0.08))
		c.reads[k] = Time.get_ticks_msec()
		c._accept(img.get_data(), k, k / 24.0, size)
	while not c.jobs.is_empty():
		await get_tree().process_frame
	_clip_check(c.frames.size() == 360 and c.frames.front()[0] == 12 and c.frames.back()[0] == 371, "15 second ring")
	_p("clip pipeline per frame ms=%.1f" % ((Time.get_ticks_usec() - us) / 372000.0))
	var res := []
	c.saved.connect(func(ok, path): res.append([ok, path]), CONNECT_ONE_SHOT)
	var us2 := Time.get_ticks_usec()
	_tap(JOY_BUTTON_Y)
	_p("save call blocked ms=%.1f" % ((Time.get_ticks_usec() - us2) / 1000.0))
	var end := Time.get_ticks_msec() + 20000
	while res.is_empty() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	if res.is_empty() or not res[0][0]:
		_p("FAIL clip not saved"); failures += 1
	else:
		_p("clip saved: %s bytes=%d" % [res[0][1], FileAccess.open(res[0][1], FileAccess.READ).get_length()])
	c.enabled = false


func _dump(tag: String) -> void:
	var dir := OS.get_environment("MURMUR_DUMP")
	if dir == "":
		return
	var f: Flock = m.flock
	var fa := FileAccess.open(dir + "/" + tag + ".txt", FileAccess.WRITE)
	var c: Camera3D = m.cam
	var b := c.global_basis
	fa.store_line("%f %f %f %f %f %f %f %f %f %f %f %f %f" % [c.global_position.x, c.global_position.y, c.global_position.z, b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, c.fov])
	fa.store_line("%f %f %f" % [m.falcon.pos.x, m.falcon.pos.y, m.falcon.pos.z])
	for i in f.n:
		if f.landed[i] == 0:
			fa.store_line("%.2f %.2f %.2f %.2f %.2f %.2f %.2f" % [f.px[i], f.py[i], f.pz[i], f.vx[i], f.vy[i], f.vz[i], f.bank[i]])
	fa.close()


func _check_text(n: Node) -> void:
	var bad := RegEx.create_from_string("[0-9]")
	var words := ["fps", "boid", "algorithm", "vector", "parameter", "neighbor radius", "cohesion", "alignment", "separation", "velocity", "simulation", "frame"]
	var texts: Array = []
	_collect(n, texts)
	for s: String in texts:
		if bad.search(s) and s != m.LOT:  # the film lot is called that
			_p("FAIL digit in text: " + s); failures += 1
		for w in words:
			if s.to_lower().contains(w):
				_p("FAIL jargon in text: " + s); failures += 1
	_p("checked %d visible texts" % texts.size())
	for s in texts:
		print("   text| ", s)


func _collect(n: Node, out: Array) -> void:
	if n is Label or n is Button:
		if n.text != "":
			out.append(n.text)
	if n is Control and n.tooltip_text != "":
		out.append(n.tooltip_text)
	for c in n.get_children():
		_collect(c, out)


# ---------------------------------------------------------------- the calm places

func _calm_check(ok: bool, label: String) -> void:
	if not ok:
		_p("FAIL calm " + label)
		failures += 1


func _calm_places() -> Array:
	var out := []
	for where in m.Calm.PLACES:
		if m.grounds.has(where):
			out.append(where)
	return out


func _check_calm() -> void:
	var c: Node = m.calm
	var f: Flock = m.flock
	m.stop_flying()
	m.set_place(m.MARSH)
	m.set_sky(m.ORDER.front())
	var old_labels := {}
	for k in m.sky_buttons:
		old_labels[k] = m.sky_buttons[k].text
	var places := _calm_places()
	_calm_check(places.size() >= 1, "at least one calm place")
	for where: String in places:
		var label := where + " "
		var button: Button = m.place_buttons.get(where)
		_calm_check(button != null and button.text == where and button.get_parent() != m.place_buttons[m.MARSH].get_parent(), label + "button on the calm row")
		button.pressed.emit()
		_calm_check(m.place == where and button.button_pressed and not m.place_buttons[m.MARSH].button_pressed, label + "button press")
		_calm_check(not m.marsh.visible and not m.rooftops.visible and not m.lake.visible, label + "old scenery hidden")
		_calm_check(m.env.sky.sky_material == c.sky_mat and c.place == where, label + "calm sky")
		_calm_check(m.sound.calm == where and not m.sound.city and not m.sound.lake, label + "own sounds")
		_calm_check(m.drift_btn.visible, label + "drift button shown")
		# each sky button is a calm mood of this place
		var moods := []
		for k in m.ORDER:
			moods.append(m.sky_buttons[k].text)
			_calm_check(m.sky_buttons[k].text == c.label(where, k) and m.sky_buttons[k].text != k, label + "mood label " + k)
		_check_presence("flying as the wind")
		# nothing hunts, nothing storms, nothing flashes
		m.falcon.state = Falcon.AWAY
		_calm_check(not m.falcon.auto and m.falcon_btn.disabled, label + "falcon stays away")
		for b in m.menu.find_children("*", "Button", true, false):
			if b.text == "call the falcon":
				b.pressed.emit()
		_calm_check(m.falcon.state == Falcon.AWAY, label + "calling the falcon does nothing")
		for k in m.ORDER:
			m.set_sky(k)
			var pal: Dictionary = c.palette(where, k)
			_calm_check(not pal.storm, label + "no storm in " + k)
		m.set_sky("storm coming")
		var flashes := 0.0
		for i in 400:
			m._process(0.05)
			flashes = maxf(flashes, m.flash)
		_calm_check(flashes == 0.0 and not m.rain.emitting and m.sound.rain == 0.0, label + "no lightning or rain")
		m.set_sky(m.ORDER.front())
		# flying as the hawk stays peaceful: the flock neither flees nor ripples away from it
		m.start_flying(m.Pilot.HAWK)
		m.pilot.pos = f.center + Vector3(0, 0, 10)
		m.pilot.dive_t = 1.0
		var waves := f.waves.size()
		for i in 20:
			m._process(0.05)
			m.pilot.pos = f.center + Vector3(0, 0, 10)
			m.pilot.dive_t = 1.0
		_calm_check(f.waves.size() == waves and f.falcon_pos.x > 1e5, label + "the hawk you fly frightens no one")
		m.stop_flying()
		# breathing: about six slow breaths a minute, turned down by less motion
		c.less_motion = false
		var lo := 1.0
		var hi := -1.0
		var crossings := 0
		var last: float = c.breath
		for i in 1200:
			c.step(0.05)
			lo = minf(lo, c.breath)
			hi = maxf(hi, c.breath)
			if signf(c.breath) != signf(last):
				crossings += 1
			last = c.breath
		_calm_check(hi > 0.95 and lo < -0.95 and crossings >= 11 and crossings <= 13 and is_equal_approx(f.breath, c.breath), label + "breathing six times a minute (%d)" % crossings)
		c.less_motion = true
		hi = 0.0
		for i in 220:
			c.step(0.05)
			hi = maxf(hi, absf(c.breath))
		_calm_check(hi <= 0.31 and hi > 0.2, label + "less motion breathes softly")
		c.less_motion = false
		# low birds leave a wake; high birds do not
		var g: RefCounted = m.grounds[where]
		var base: float = f.roost_c.y
		var kept_y := f.py.duplicate()
		for i in f.n:
			f.py[i] = base + 300.0  # everyone else high up, out of the way
		f.px[0] = 10.0; f.pz[0] = 14.0; f.py[0] = base + 3.0; f.landed[0] = 0
		f.vx[0] = 12.0; f.vz[0] = 0.0
		f.px[1] = -100.0; f.pz[1] = -100.0; f.py[1] = base + 90.0; f.landed[1] = 0
		var cell := func(x: float, z: float) -> int:
			return (int((z + c.WAKE_HALF) * c.WAKE_INV) * c.WAKE_N + int((x + c.WAKE_HALF) * c.WAKE_INV)) * 4
		m.clock += 1.0
		c._wake_odd = 0
		c.after_flock()
		_calm_check(c.wake_data[cell.call(10.0, 14.0)] > m.clock - 0.5 and c.wake_data[cell.call(10.0, 14.0) + 2] > 0.0, label + "a low bird wakes the place below (%.2f, %.2f, %s)" % [c.wake_data[cell.call(10.0, 14.0)], m.clock, str(f.roost_c)])
		_calm_check(c.wake_data[cell.call(-100.0, -100.0)] < m.clock - 0.5, label + "a high bird does not")
		f.py = kept_y
		# sound follows height
		m.cam.global_position = Vector3(20, g.height(20, 20) + 2.0, 20)
		c.step(0.01)
		var low_h: float = m.sound.height
		m.cam.global_position = Vector3(20, g.height(20, 20) + 90.0, 20)
		c.step(0.01)
		_calm_check(low_h < 0.1 and m.sound.height > 0.95, label + "sound opens up with height")
		# roost and night make sense here
		m.start_roost()
		_calm_check(m.msg.text == c.ROOST_SAY[where], label + "roost words")
		m.phase_t = 46.0
		for i in 240:
			m._update_phase(0.05)
			f.step(0.05)
			if f.landed_count > f.n / 2:
				break
		_calm_check(f.landed_count > 0 and f.roost_c == c.roost_site(), label + "roost descent")
		m.phase_t = 101.0
		m._update_phase(0.05)
		_calm_check(f.landed_count == f.n and m.msg.text == c.NIGHT_SAY[where], label + "night words")
		_check_presence("flying as the wind")
		m.new_evening()
		m._update_phase(6.0)
		m.ev = 0.0
		_calm_check(f.landed_count == 0, label + "lift off at dawn")
		# just drift: the bird flies itself, slowly and safely, until you steer
		m.start_drift()
		_calm_check(m.pilot.mode == m.Pilot.BIRD and c.drifting, label + "drift starts")
		var start: Vector3 = m.pilot.pos
		var lowest := INF
		var furthest := 0.0
		var fastest := 0.0
		var went := 0.0
		for i in 60 * 40:
			m._fly(1.0 / 60.0)
			var p: Vector3 = m.pilot.pos
			lowest = minf(lowest, p.y - g.height(p.x, p.z))
			furthest = maxf(furthest, Vector2(p.x, p.z).length())
			went = maxf(went, p.distance_to(start))  # it may come round again to where it began
			if i > 180:
				fastest = maxf(fastest, m.pilot.speed)
		_calm_check(c.drifting and went > 40.0, label + "drift travels (%.0f)" % went)
		_calm_check(lowest > 0.5 and furthest < g.limit * 0.8 and fastest < m.Pilot.TUNE[m.Pilot.BIRD].cruise, label + "drift stays slow, low and inside (%.1f, %.0f, %.1f)" % [lowest, furthest, fastest])
		_hold(KEY_A, true)
		m._fly(1.0 / 60.0)
		_hold(KEY_A, false)
		_calm_check(not c.drifting and m.pilot.mode == m.Pilot.BIRD, label + "steering takes the bird back")
		# a very soft rumble on wingbeats, only when wanted
		m.pad_active = true
		c.rumble = true
		var before: int = c.rumbles
		m.fly_override = {"steer": Vector2.ZERO, "up": true}
		for i in 120:
			m._fly(1.0 / 60.0)
			c.step(1.0 / 60.0)
		var beats: int = c.rumbles - before
		c.rumble = false
		before = c.rumbles
		for i in 120:
			m._fly(1.0 / 60.0)
			c.step(1.0 / 60.0)
		_calm_check(beats >= 4 and beats <= 12 and c.rumbles == before, label + "rumble on wingbeats (%d), off when switched off" % beats)
		m.pad_active = false
		c.rumble = true
		m.fly_override = {}
		m.stop_flying()
		_check_text(m.ui)
	# the meadow: fireflies, and rings with quiet notes on the pond
	if places.has(m.MEADOW):
		m.set_place(m.MEADOW)
		_calm_check(c.fireflies.emitting and c.fireflies.amount >= 500 and c.meadow.visible and c.meadow_mirror.visible, "meadow fireflies")
		_calm_check(m.water_plane.visible and m.mirror_flock[0].visible, "meadow pond reflects")
		m.start_flying(m.Pilot.BIRD)
		var pond: Vector3 = c.Meadow.POND
		m.pilot.pos = pond + Vector3(-10, 1.6, 0)
		m.pilot.yaw = -PI / 2.0
		m.pilot.pitch = 0.0
		m.fly_override = {"steer": Vector2.ZERO}
		var notes_before: int = c.notes_played.size()
		for i in 120:
			m.clock += 1.0 / 60.0
			m.pilot.pos += Vector3(0.25, 0, 0)
			c.step(1.0 / 60.0)
		_calm_check(c.ripples.size() >= 2 and int(m.water_mat.get_shader_parameter("ripple_count")) == c.ripples.size(), "skimming the pond leaves rings (%d)" % c.ripples.size())
		var fresh: Array = c.notes_played.slice(notes_before)
		var in_scale := not fresh.is_empty()
		for n in fresh:
			in_scale = in_scale and c.NOTES.has(n[1])
		_calm_check(in_scale and fresh.size() == c.ripples.size(), "each ring plays one note from the scale")
		var gaps_ok := true
		for i in range(1, fresh.size()):
			gaps_ok = gaps_ok and fresh[i][0] - fresh[i - 1][0] >= 0.44
		_calm_check(gaps_ok, "notes never crowd together")
		for i in 12:
			m.sound.note(440.0)
		_calm_check(m.sound.notes.size() <= m.sound.MAX_VOICES, "at most a few notes ring at once")
		m.fly_override = {}
		m.stop_flying()
		m.sound.notes.clear()
	if places.has(m.WONDER):
		_check_wonder()
	# the snowy forest: frozen pond, slow snow, northern lights that move slowly, snow puffs
	if places.has(m.FOREST):
		var Forest: GDScript = c.Forest
		var pm: ParticleProcessMaterial = m.snow.process_material
		var marsh_life: float = m.snow.lifetime
		var marsh_fall: float = pm.gravity.y
		m.set_place(m.FOREST)
		m.set_sky(m.ORDER.front())
		m._apply_sky(1.0)
		_calm_check(c.forest.visible and m.water_plane.visible and float(m.water_mat.get_shader_parameter("ice")) == 1.0, "frozen pond")
		_calm_check(m.snow.emitting and pm.gravity.y > marsh_fall * 0.7 and m.snow.lifetime > marsh_life, "slow snowfall")
		_calm_check(float(c.sky_mat.get_shader_parameter("aurora")) > 0.5, "northern lights")
		c.less_motion = false
		var t0: float = c.aurora_time
		for i in 100:
			c.step(0.05)
		var moved: float = c.aurora_time - t0
		c.less_motion = true
		t0 = c.aurora_time
		for i in 100:
			c.step(0.05)
		var moved_less: float = c.aurora_time - t0
		c.less_motion = false
		_calm_check(moved > 4.9 and moved < 5.1 and moved_less < moved * 0.35, "northern lights move slowly, slower with less motion")
		# a hard sideways rush of the flock only leans the lights a little, and slowly
		var lean0: float = c.aurora_lean
		f.center += Vector3(40, 0, 0)
		c.step(0.05)
		_calm_check(absf(c.aurora_lean - lean0) < 0.02, "the lights lean slowly")
		for i in 200:
			f.center += Vector3(0.6, 0, 0)
			c.step(0.05)
		_calm_check(c.aurora_lean > 0.3 and c.aurora_lean <= 1.0, "the lights lean with the flock")
		# snow falls from a pine when a bird passes close
		var b: RefCounted = c.built_forest
		var tree: int = c._roost_trees[0]
		var foot: Vector3 = b.trees[tree][0]
		var top: float = foot.y + float(b.trees[tree][1])
		var puffs0: int = c.puffs
		# the crown nearest that spot may belong to a taller neighbour: that one lets its snow go
		var near_tree: int = b.tree_near(Vector3(foot.x, top + 1.0, foot.z))
		_calm_check(near_tree >= 0, "a crown found under the bird")
		tree = maxi(near_tree, 0)
		c._tree_puffed[tree] = -100.0
		c._puff_last = -100.0
		var kept_forest_y := f.py.duplicate()
		for i in f.n:
			f.py[i] = 400.0
		f.px[0] = foot.x; f.pz[0] = foot.z; f.py[0] = top + 1.0; f.landed[0] = 0
		m.clock += 1.0
		c._wake_odd = 0
		c.after_flock()
		_calm_check(c.puffs > puffs0 and absf(c._tree_puffed[tree] - m.clock) < 0.5, "a pine lets its snow go (%d, %.2f, %.2f)" % [c.puffs - puffs0, c._tree_puffed[tree], m.clock])
		var first: float = c._tree_puffed[tree]
		m.clock += 1.0
		c._wake_odd = 0
		c.after_flock()
		_calm_check(c._tree_puffed[tree] == first, "not again straight away")
		f.py = kept_forest_y
		_calm_check(b.tree_near(Vector3(foot.x, top + 40.0, foot.z)) == -1, "high birds pass without a puff")
		# the clearing is open snow you can land on, and landing sends up a little snow
		m.start_flying(m.Pilot.BIRD)
		var l: RefCounted = m.pilot.landing
		var g: RefCounted = m.grounds[m.FOREST]
		m.pilot.start(m.Pilot.BIRD, Vector3(60, g.height(60, 60) + 20.0, 60), Vector3.FORWARD * 12)
		m.fly_override = {"steer": Vector2.ZERO}
		m._land_button()
		var landed_puff := false
		var before_land: int = c.puffs
		for i in 2400:
			m.clock += 1.0 / 60.0
			m._fly(1.0 / 60.0)
			c.step(1.0 / 60.0)
			if l.state == l.REST:
				c.step(1.0 / 60.0)
				landed_puff = c.puffs > before_land
				break
		_calm_check(l.state == l.REST and landed_puff, "landing in the snow sends up a puff")
		m.fly_override = {}
		m.stop_flying()
		m.set_place(m.MARSH)
		_calm_check(m.snow.lifetime == marsh_life and pm.gravity.y == marsh_fall and float(m.water_mat.get_shader_parameter("ice")) == 0.0, "marsh snow and water as before")
	# landing works in every calm place, on firm ground
	for where in places:
		m.set_place(where)
		m.start_flying(m.Pilot.BIRD)
		var g: RefCounted = m.grounds[where]
		var l: RefCounted = m.pilot.landing
		m.pilot.start(m.Pilot.BIRD, Vector3(30, g.height(30, -20) + 25.0, -20), Vector3.FORWARD * 12)
		m.fly_override = {"steer": Vector2.ZERO}
		m._land_button()
		for i in 2400:
			m._fly(1.0 / 60.0)
			if l.state == l.REST:
				break
		var at: Vector3 = m.pilot.pos
		_calm_check(l.state == l.REST and g.support(at) > g.water, where + " land and perch")
		m.fly_override = {}
		m.stop_flying()
	# settings are kept
	m.less_btn.button_pressed = true
	m.rumble_btn.button_pressed = false
	var cfg := ConfigFile.new()
	cfg.load(m.settings_path)
	_calm_check(cfg.get_value("settings", "less_motion") == true and cfg.get_value("settings", "rumble") == false, "less motion and rumble saved")
	m.less_btn.button_pressed = false
	m.rumble_btn.button_pressed = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(m.settings_path))
	# the old places are just as they were
	m.set_place(m.MARSH)
	var labels_back := true
	for k in m.sky_buttons:
		labels_back = labels_back and m.sky_buttons[k].text == old_labels[k]
	_calm_check(labels_back and m.env.sky.sky_material == m.sky_mat and f.lift == 46.0 and f.floor_h == 14.0 and is_zero_approx(f.breath), "marsh as before")
	_calm_check(m.water_plane.visible and m.mirror_flock[0].visible and not m.drift_btn.visible and m.falcon.auto and not m.falcon_btn.disabled, "marsh water, reflection and falcon as before")
	_calm_check(int(m.water_mat.get_shader_parameter("ripple_count")) == 0 and m.sound.calm == "", "marsh pond and sound as before")
	# memory stays flat while all six places swap many times
	var all := [m.MARSH, m.CITY, m.LAKE] + places
	for k in all.size() * 2:
		m.set_place(all[k % all.size()])
		await get_tree().process_frame
	var mem_before := _memory()
	for k in 120:
		m.set_place(all[k % all.size()])
		m._apply_sky(0.1)
		m.calm.step(0.05)
		await get_tree().process_frame
	await _wait(0.3)
	var mem_after := _memory()
	_p("calm memory before %s after %s" % [str(mem_before), str(mem_after)])
	_calm_check(mem_after[0] - mem_before[0] < 512 * 1024 and mem_after[1] <= mem_before[1] + 2 and mem_after[2] <= mem_before[2] and mem_after[3] == mem_before[3], "memory flat over many switches")
	m.set_place(m.MARSH)
	m.set_sky(m.ORDER.front())
	m.ev = 0.0
	m.phase = m.FLY
	_p("calm checks complete")


# ---------------------------------------------------------------- the winter wonderland

func _check_wonder() -> void:
	var c: Node = m.calm
	m.set_place(m.WONDER)
	_calm_check(c.wonder.visible and not c.meadow.visible and not c.forest.visible and not m.water_plane.visible, "wonderland scenery, with its own ice")
	_calm_check(m.sun.shadow_enabled, "wonderland long shadows")
	var words := []
	for k in m.ORDER:
		words.append(m.sky_buttons[k].text)
	_calm_check(words == ["pink evening", "blue hour", "falling snow", "starry Christmas night"], "wonderland moods")
	m.set_sky("storm coming")
	m._apply_sky(5.0)
	_calm_check(m.snow.emitting and m.snow.lifetime > 20.0, "snow falls slowly in its own mood")
	m.set_sky(m.ORDER.front())
	m._apply_sky(5.0)
	_calm_check(not m.snow.emitting, "and stops in the pink evening")
	# the watching camera stands on the snow, never under it
	var g: RefCounted = m.grounds[m.WONDER]
	var lowest := INF
	for i in 24:
		m.yaw = TAU * i / 24.0
		m._place_camera(1.0)
		var at: Vector3 = m.cam.global_position
		lowest = minf(lowest, at.y - g.height(at.x, at.z))
	_calm_check(lowest > 4.0, "the camera stays above the snow (%.1f)" % lowest)
	# landing on the made places: a roof, a lamp, the big tree
	_calm_check(g.perches.size() > 60, "plenty of places to sit (%d)" % g.perches.size())
	m.start_flying(m.Pilot.BIRD)
	var l: RefCounted = m.pilot.landing
	m.fly_override = {"steer": Vector2.ZERO}
	for want: Array in [["a roof", 0], ["a lamp", c.built_wonder.village.perches.size()], ["the big tree", 0]]:
		var best := Vector3.INF
		for q: Vector3 in g.perches:
			var flat := Vector2(q.x, q.z).length()
			var fits: bool = {"a roof": flat > 30.0 and q.y > 12.0, "a lamp": flat > 20.0 and flat < 34.0 and q.y > 7.5 and q.y < 10.0, "the big tree": flat < 9.0 and q.y > 14.0}[want[0]]
			if fits:
				best = q
				break
		var out := Vector3(best.x, 0, best.z).normalized()
		m.pilot.start(m.Pilot.BIRD, best + out * 22.0 + Vector3.UP * 7.0, -out * 12.0)
		m._land_button()
		_calm_check(l.state == l.APPROACH and g.perches.has(l.target - Vector3.UP * 0.34), "heading for a perch near " + want[0])
		for i in 1500:
			m._fly(1.0 / 60.0)
			if l.state == l.REST:
				break
		_calm_check(l.state == l.REST and m.pilot.pos.distance_to(best) < 14.0, "landed on %s (%s, %s)" % [want[0], str(m.pilot.pos), str(best)])
		if want[0] == "the big tree":
			var rung: int = c.bells
			c._bell_wait = 0.0
			c.cheer = 0.0
			for i in 40:
				c.step(0.05)
			_calm_check(c.cheer > 0.9 and c.bells == rung + 1, "the big tree glows and rings once")
	m.fly_override = {}
	m.stop_flying()
	for i in 100:
		c.step(0.05)
	_calm_check(c.cheer == 0.0, "and settles again")
	var glow0: float = c.glow_time
	c.less_motion = true
	c.step(0.05)
	_calm_check(c.glow_time - glow0 < 0.02 and m.snow.amount_ratio < 0.5, "less motion calms the lights and the snow")
	c.less_motion = false
	# Santa walks, then flies one slow round and comes back to the same place
	var folk: Node3D = c.folk
	var far_off := Vector3(0, 1e6, 0)
	folk.state = folk.WALK
	folk.strolled = 0.0
	folk.along = 0.0
	folk.step(0.0, far_off)
	var trips: int = folk.flights
	var highest := 0.0
	var fastest := 0.0
	var home: Vector3 = folk.sleigh.position
	var lowest_deer := INF
	for i in 5000:
		folk.step(0.05, far_off)
		var at: Vector3 = folk.sleigh.position
		highest = maxf(highest, at.y)
		fastest = maxf(fastest, folk.speed)
		if folk.state == folk.FLY:
			lowest_deer = minf(lowest_deer, at.y - g.height(at.x, at.z))
		if folk.flights > trips and folk.state == folk.ALIGHT:
			break
	_calm_check(folk.flights == trips + 1 and folk.state == folk.ALIGHT and highest > 45.0 and fastest < 12.5, "Santa flies one slow round (%.0f, %.1f)" % [highest, fastest])
	_calm_check(folk.sleigh.position.distance_to(home) < 1.0 and lowest_deer > -1.5, "and lands where he started (%.1f, %.1f)" % [folk.sleigh.position.distance_to(home), lowest_deer])
	# elves: they keep moving, carry presents, stay on the ice, and wave at a low bird
	_calm_check(folk.elves.size() >= 12, "elves at home")
	var was := []
	for i in folk.elves.size():
		was.append(folk.elves[i].pos)
	var on_ice := true
	var moved_elves := 0
	for k in 400:
		folk.step(0.05, far_off)
		for i in folk.elves.size():
			if folk.elves[i].do == "skate":
				var q: Vector3 = folk.elves[i].pos
				on_ice = on_ice and c.Wonder.pond_edge(q.x, q.z) < -1.0
	for i in folk.elves.size():
		if folk.elves[i].pos.distance_to(was[i]) > 0.5:
			moved_elves += 1
		_calm_check(folk.elves[i].wave == 0.0, "no wave without a bird")
	_calm_check(moved_elves >= 6 and on_ice, "elves carry and skate (%d)" % moved_elves)
	for i in 30:
		folk.step(0.05, folk.elves[8].pos + Vector3(0, 6, 3))
	_calm_check(folk.elves[8].wave == 1.0, "an elf waves at a low bird")
	# ride along on the sack of presents
	folk.state = folk.FLY
	folk.along = 250.0
	folk.speed = 11.0
	folk.step(0.05, far_off)
	m.start_flying(m.Pilot.BIRD)
	m.pilot.start(m.Pilot.BIRD, folk.seat().origin + Vector3(6, 5, 6), Vector3.FORWARD * 12.0)
	m._land_button()
	for i in 200:
		folk.step(1.0 / 60.0, far_off)
		m._fly(1.0 / 60.0)
	_calm_check(l.state == l.REST and m.pilot.pos.distance_to(folk.seat().origin) < 1.0 and folk.airborne() > 0.9, "riding on the sleigh")
	m._land_button()
	_calm_check(l.state == l.LAUNCH and not l.seat.is_valid(), "and off again")
	m.stop_flying()
	# the flock goes to roost all over the big tree
	_calm_check(m.flock.perch_at.size() > 300, "boughs to roost on")
	m.set_place(m.MARSH)
	_calm_check(m.flock.perch_at.is_empty() and m.snow.amount_ratio == 1.0, "roost and snow as before")
	_calm_check(not c.wonder.visible and not m.sun.shadow_enabled, "wonderland put away")
