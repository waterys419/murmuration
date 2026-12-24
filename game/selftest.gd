extends Node
const Lake := preload("res://lake.gd")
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
		"details": m.place + " · " + m.preset, "state": state, "timestamps": {"start": Presence.started_at},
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
	_pad_check(reached.size() == m.menu_controls.size(), "menu routes %d/%d" % [reached.size(), m.menu_controls.size()])
	first.grab_focus()


func _check_city() -> void:
	_pad_check(m.rooftops.visible and not m.marsh.visible and m.city_mirror.visible and not m.marsh_mirror.visible, "city scenery")
	_pad_check(m.city_mirror.mesh == m.rooftops.mesh and m.rooftops.mesh.get_aabb().end.y > 60, "reflected skyline")
	_check_presence("flying")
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
	_check_presence("night")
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
	_check_presence("flying")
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
	_check_presence("night")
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
	_tap(JOY_BUTTON_DPAD_DOWN)
	await get_tree().process_frame
	_pad_check(m.sky_buttons.values().has(get_viewport().gui_get_focus_owner()), "sky row")
	m.sky_buttons[m.ORDER[1]].grab_focus()
	_tap(JOY_BUTTON_A)
	_pad_check(m.preset == m.ORDER[1], "menu A sky")
	_axis(JOY_AXIS_LEFT_Y, 1.0)
	await _wait(0.1)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_pad_check(get_viewport().gui_get_focus_owner() is HSlider, "stick navigation")
	var old: float = m.restless
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_pad_check(m.restless > old, "slider")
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
	await _check_controller()
	await _check_lake()
	_stats("start")
	_check_presence("flying")
	for name in m.ORDER:
		m.set_sky(name)
		_check_presence("flying")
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
	_check_presence("roosting")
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
	_check_presence("night")
	m.new_evening()
	_check_presence("dawn")
	await _wait(6.0)
	_stats("new evening")
	_dump("new_evening")
	if m.flock.landed_count > 0:
		_p("FAIL birds still in reeds"); failures += 1
	await _clip_test()
	_p("frames rendered loop ok; failures=%d" % failures)
	get_tree().quit(1 if failures > 0 else 0)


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
		if bad.search(s):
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
