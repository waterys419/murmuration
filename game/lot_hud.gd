extends Control
## In Backlot 9: how much of the city has burned, and the best so far. Everything else is told with
## pictures: at the beginning a small sign with the keys, and when something new is possible, its key and
## what it does. They go away by themselves.

const PALE := Color(1.0, 0.94, 0.80, 0.92)
const DARK := Color(0.10, 0.06, 0.04, 0.55)
const GOLD := Color(1.0, 0.78, 0.42)

# half of each bird; the other half is its mirror
const HAWK := [Vector2(0, -15), Vector2(3.5, -11), Vector2(4, -6), Vector2(15, -11), Vector2(28, -6), Vector2(33, 1), Vector2(24, -1), Vector2(17, 2), Vector2(8, 3), Vector2(4.5, 6), Vector2(8, 16), Vector2(0, 13)]
const PHOENIX := [Vector2(0, -19), Vector2(2.4, -16), Vector2(2.6, -7), Vector2(12, -15), Vector2(25, -15), Vector2(33, -7), Vector2(27, -7), Vector2(26, -2), Vector2(18, 0), Vector2(9, 3), Vector2(4, 5), Vector2(10, 21), Vector2(5, 17), Vector2(3, 24), Vector2(0, 18)]

var lot: Node
var italic: Font
var count := Label.new()
var small := Label.new()
var sign_t := 99.0  # since the sign with the keys went up
var sign_long := 0.0
var shown := 0  # how often it has been there
var used := {}  # what you have done already needs no picture any more
var hints := {}  # the pictures that are up just now, and how clearly


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for q in [[count, 40, Vector2(84, 26)], [small, 20, Vector2(86, 76)]]:
		var l: Label = q[0]
		l.position = q[2]
		if italic:
			l.add_theme_font_override("font", italic)
		l.add_theme_font_size_override("font_size", q[1])
		l.add_theme_color_override("font_color", PALE)
		l.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.04, 0.62))
		l.add_theme_constant_override("outline_size", 9)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
	small.modulate.a = 0.75
	visible = false


# A night begins.
func begin(_night: int) -> void:
	shown += 1
	sign_t = 0.0
	sign_long = 9.0 if shown == 1 else (4.0 if shown < 4 else 0.0)


# The sign once more: the keys have changed, or the menu was open.
func again() -> void:
	sign_t = 0.0
	sign_long = 6.0


# What the sign shows: what you can do as the one you are.
func keys_now() -> Array:
	if lot.act == lot.PHOENIX:
		return ["fly", "fast", "stay", "song"]
	if lot.act != lot.PLAY:
		return []
	if lot.hawk.on:
		return ["fly", "fast", "stay", "take", "hawk", "phoenix"]
	return ["fly", "fast", "stay", "breath", "hawk", "phoenix"]


func did(what: String) -> void:
	used[what] = used.get(what, 0) + 1


func _process(dt: float) -> void:
	var on: bool = lot.here and lot.built and not lot.m.menu.visible and (lot.act != lot.WATCH or lot.fire.ever > 0)
	visible = on
	if not on:
		return
	sign_t += dt
	count.text = "%d %%" % int(floorf(lot.fire.part * 100.0 + 0.001))
	var line := ""
	if lot.best > 0.0:
		line = "best %d %%" % int(floorf(lot.best * 100.0 + 0.001))
	if lot.act == lot.PLAY:
		line += ("   ·   " if line != "" else "") + lot.NIGHTS[lot.night]
	small.text = line
	var wants := wanted()
	for key: String in ["hawk", "take", "drop", "phoenix", "song"]:
		hints[key] = move_toward(hints.get(key, 0.0), 1.0 if key == wants else 0.0, dt * 1.4)
	queue_redraw()


# The one picture that helps just now.
func wanted() -> String:
	if lot.act == lot.PHOENIX:
		return "song" if used.get("song", 0) < 1 and lot.act_t > 2.0 else ""
	if lot.act != lot.PLAY or sign_t < sign_long:
		return ""
	if lot.hawk.on:
		if lot.hawk.held:
			return "drop" if used.get("drop", 0) < 2 and lot.hawk.held.t > 1.0 else ""
		if lot.hawk.shining:
			return "take" if used.get("take", 0) < 2 else ""
	elif lot.hawk.ready_:
		return "hawk" if used.get("hawk", 0) < 2 else ""
	return "phoenix" if lot.fire.part > 0.6 and used.get("phoenix", 0) < 2 else ""


func _draw() -> void:
	# beside the number a small flame, that stands taller the more there is, or a feather
	var at := Vector2(52, 62.0)
	if lot.act in [lot.HUSH, lot.PHOENIX, lot.FOLD]:
		_bird(PHOENIX, at + Vector2(0, -2), 0.78, GOLD)
	else:
		var k: float = 0.8 + 0.5 * lot.fire.part
		for q in 2:
			var ink: Color = DARK if q == 0 else PALE
			var fat := 1.8 if q == 0 else 0.0
			var body := PackedVector2Array()
			for p: Vector2 in [Vector2(0, -26), Vector2(6, -14), Vector2(12, -4), Vector2(13, 6), Vector2(8, 14), Vector2(0, 17), Vector2(-8, 14), Vector2(-13, 6), Vector2(-11, -4), Vector2(-6, -8), Vector2(-4, -16)]:
				body.append(at + Vector2(p.x, p.y * k) + p.normalized() * fat)
			draw_colored_polygon(body, ink)
		draw_circle(at + Vector2(0, 7), 4.6, Color(0.30, 0.13, 0.05, 0.5))
	var pad: bool = lot.m.pad_active
	var up := smoothstep(0.4, 1.4, sign_t) * (1.0 - smoothstep(sign_long - 1.6, sign_long, sign_t)) if sign_long > 0.0 else 0.0
	var row := keys_now()
	if up > 0.01 and not row.is_empty():
		_row(row, up, pad)
	for key: String in hints:
		if hints[key] > 0.01:
			_row([key], hints[key] * (1.0 - up), pad)


# ---------------------------------------------------------------- the small pictures

const KEYS := {"fly": ["W A S D", "L"], "fast": ["Shift", "RT"], "stay": ["Ctrl", "LT"], "breath": ["Space", "A"], "hawk": ["E", "up"], "phoenix": ["Z", "left"], "take": ["Q", "X"], "drop": ["Q", "X"], "song": ["Space", "A"]}
const CELL := 112.0

func _row(what: Array, a: float, pad: bool) -> void:
	var w := CELL * what.size() + 28.0
	var o := Vector2(size.x * 0.5 - w * 0.5, size.y - 158.0)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.035, 0.05, 0.46 * a)
	back.set_corner_radius_all(18)
	draw_style_box(back, Rect2(o, Vector2(w, 112.0)))
	for i in what.size():
		var c := o + Vector2(14.0 + CELL * (i + 0.5), 40.0)
		_what(what[i], c, a)
		_key(KEYS[what[i]][1 if pad else 0], c + Vector2(0, 47.0), a, pad)


func _what(what: String, c: Vector2, a: float) -> void:
	var ink := Color(PALE, a)
	var gold := Color(GOLD, a)
	match what:
		"fly":
			for q in 4:
				var d := Vector2.UP.rotated(q * PI * 0.5)
				_arrow(c + d * 7.0, c + d * 21.0, ink)
		"fast":
			for q in 3:
				var x := -14.0 + 12.0 * q
				draw_polyline(PackedVector2Array([c + Vector2(x, -11), c + Vector2(x + 10, 0), c + Vector2(x, 11)]), Color(ink, a * (0.45 + 0.27 * q)), 3.4, true)
		"stay":
			draw_circle(c, 6.0, gold)
			draw_arc(c, 13.0, 0.0, TAU, 32, Color(ink, 0.75 * a), 2.4, true)
		"breath", "song":
			if what == "song":
				_bird(PHOENIX, c, 0.42, gold)
			else:
				draw_circle(c, 4.5, gold)
			for q in 2:
				draw_arc(c, 19.0 + 8.0 * q, 0.0, TAU, 40, Color(ink, a * (0.85 - 0.35 * q)), 2.6 - 0.6 * q, true)
		"hawk": _bird(HAWK, c, 0.95, gold)
		"phoenix": _bird(PHOENIX, c, 0.95, gold)
		"take", "drop":
			# a burning branch, and which way it goes
			var y := 6.0 if what == "take" else -8.0
			draw_polyline(PackedVector2Array([c + Vector2(-20, y + 3), c + Vector2(-6, y), c + Vector2(20, y - 3)]), Color(0.86, 0.62, 0.40, a), 4.0, true)
			draw_polyline(PackedVector2Array([c + Vector2(-2, y), c + Vector2(8, y - 10)]), Color(0.86, 0.62, 0.40, a), 3.0, true)
			for q in 3:
				var f := c + Vector2(-12 + 12 * q, y - 3)
				draw_colored_polygon(PackedVector2Array([f + Vector2(-3, 0), f + Vector2(0, -9), f + Vector2(3, 0)]), gold)
			if what == "take":
				_arrow(c + Vector2(0, -6), c + Vector2(0, -23), ink)
			else:
				_arrow(c + Vector2(0, 0), c + Vector2(0, 20), ink)


func _arrow(a: Vector2, b: Vector2, ink: Color) -> void:
	var d := (b - a).normalized()
	draw_line(a, b - d * 4.0, ink, 3.0, true)
	draw_colored_polygon(PackedVector2Array([b, b - d * 8.0 + d.orthogonal() * 5.5, b - d * 8.0 - d.orthogonal() * 5.5]), ink)


func _bird(half: Array, c: Vector2, k: float, ink: Color) -> void:
	var body := PackedVector2Array()
	for p: Vector2 in half:
		body.append(c + p * k)
	for i in range(half.size() - 2, 0, -1):
		body.append(c + Vector2(-half[i].x, half[i].y) * k)
	draw_colored_polygon(body, ink)


func _key(name_: String, c: Vector2, a: float, pad: bool) -> void:
	var font: Font = ThemeDB.fallback_font
	var px := 15
	if pad and name_ in ["up", "left"]:
		# the cross of the controller, with one arm lit
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var lit := d == (Vector2.UP if name_ == "up" else Vector2.LEFT)
			draw_rect(Rect2(c + d * 9.0 - Vector2(4.5, 4.5), Vector2(9, 9)), Color(GOLD if lit else PALE, a * (1.0 if lit else 0.35)))
		draw_rect(Rect2(c - Vector2(4.5, 4.5), Vector2(9, 9)), Color(PALE, 0.35 * a))
		return
	var w := maxf(font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 16.0, 28.0)
	var cap := StyleBoxFlat.new()
	cap.bg_color = Color(0.10, 0.08, 0.10, 0.70 * a)
	cap.border_color = Color(PALE, 0.65 * a)
	cap.set_border_width_all(2)
	cap.set_corner_radius_all(13 if pad else 6)
	draw_style_box(cap, Rect2(c - Vector2(w * 0.5, 13), Vector2(w, 26)))
	draw_string(font, c + Vector2(-w * 0.5, 5.5), name_, HORIZONTAL_ALIGNMENT_CENTER, w, px, Color(PALE, a))
