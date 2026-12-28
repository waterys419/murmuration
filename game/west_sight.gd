extends Control
## Where the sheriff points: a small ring with a dot, and one short tick for each shot he has left.
## In the top left corner, how many birds he has shot since you became him, and the best there ever was.

const PALE := Color(1.0, 0.94, 0.80, 0.92)
const DARK := Color(0.10, 0.06, 0.04, 0.55)

var law: Node
var count := Label.new()
var best := Label.new()
var bonus := Label.new()
var italic: Font  # the slanted letters the rest of the game uses
var _seen := 0
var _swell := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for q in [[count, 40, Vector2(84, 26)], [best, 20, Vector2(86, 76)], [bonus, 32, Vector2.ZERO]]:
		var l: Label = q[0]
		l.position = q[2]
		if italic:
			l.add_theme_font_override("font", italic)
		l.add_theme_font_size_override("font_size", q[1])
		l.add_theme_color_override("font_color", PALE)
		l.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.04, 0.45))
		l.add_theme_constant_override("outline_size", 7)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
	best.modulate.a = 0.75
	bonus.hide()


func _process(dt: float) -> void:
	var show_: bool = law.on and not law.m.menu.visible
	if show_ != visible:
		visible = show_
		if not show_:
			count.text = ""
			best.text = ""
	bonus.visible = show_ and law.hit_age < law.FLOAT_TIME and law._birds.size() > 1
	if not bonus.visible:
		bonus.text = ""
	if show_:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not law.m.test_mode:
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		var shown: int = law.shown_hits()
		if bonus.visible:
			var t: float = law.hit_age / law.FLOAT_TIME
			bonus.text = "x%d" % law._birds.size()
			bonus.modulate = Color(1.0, 0.86, 0.52, 1.0 - smoothstep(0.52, 1.0, t))
			var at: Vector2 = law.hit_spot * size
			at.x += 34.0 if at.x < size.x - 100.0 else -86.0
			at.y += (64.0 if at.y < 100.0 else -32.0) - 50.0 * t
			bonus.position = at.clamp(Vector2.ZERO, (size - bonus.size).max(Vector2.ZERO))
		if shown != _seen:
			_swell = 1.0 if shown > _seen else 0.0
			_seen = shown
		_swell = maxf(_swell - dt * 1.6, 0.0)
		count.text = str(shown)
		best.text = "best %d" % law.best
		best.visible = law.best > 0
		queue_redraw()


func _draw() -> void:
	var c: Vector2 = law.spot * size
	var dark := DARK
	var pale := PALE
	# a small starling beside the number; it opens its wings a little when the number grows
	var at := Vector2(50, 56)
	var up := smoothstep(0.0, 1.0, _swell) * 5.0
	for k in 2:
		var ink: Color = dark if k == 0 else pale
		var fat := 1.6 if k == 0 else 0.0
		var body := PackedVector2Array()
		for q: Vector2 in [Vector2(0, -13), Vector2(4, -6), Vector2(20, -8 - up), Vector2(27, 1 - up), Vector2(12, 1), Vector2(5, 6), Vector2(4, 14), Vector2(0, 11),
				Vector2(-4, 14), Vector2(-5, 6), Vector2(-12, 1), Vector2(-27, 1 - up), Vector2(-20, -8 - up), Vector2(-4, -6)]:
			body.append(at + q + q.normalized() * fat)
		draw_colored_polygon(body, ink)
	draw_arc(c, 15.0, 0.0, TAU, 40, dark, 4.5, true)
	draw_arc(c, 15.0, 0.0, TAU, 40, pale, 2.0, true)
	draw_circle(c, 3.6, dark)
	draw_circle(c, 2.2, pale)
	for k in law.SHOTS:
		var d := Vector2.UP.rotated(TAU * k / law.SHOTS)
		var full: bool = k < law.left
		if law.loading > 0.0:
			full = k < int((1.0 - law.loading / law.LOAD) * law.SHOTS)
		if full:
			draw_circle(c + d * 24.0, 4.0, dark)
			draw_circle(c + d * 24.0, 2.6, pale)
