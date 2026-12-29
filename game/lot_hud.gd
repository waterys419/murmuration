extends Control
## In Backlot 9: how much of the city has burned, and the best so far. Between two takes the
## clapperboard falls shut, and while the film runs you look at it as a film.

const PALE := Color(1.0, 0.94, 0.80, 0.92)
const DARK := Color(0.10, 0.06, 0.04, 0.55)

var lot: Node
var italic: Font
var count := Label.new()
var small := Label.new()
var tape := Label.new()
var _bar := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for q in [[count, 40, Vector2(84, 26)], [small, 20, Vector2(86, 76)], [tape, 24, Vector2.ZERO]]:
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


func slate(_take: int) -> void:
	_bar = 0.0


static func clock(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


func _process(dt: float) -> void:
	var on: bool = lot.here and lot.built and not lot.m.menu.visible and (lot.act != lot.WATCH or not lot.fire.film.is_empty())
	visible = on
	if not on:
		return
	var showing: bool = lot.act in [lot.SHOT, lot.LAST, lot.REWIND]
	_bar = move_toward(_bar, 1.0 if showing else 0.0, dt * 1.6)
	count.text = "%d %%" % int(floorf(lot.fire.part * 100.0 + 0.001))
	var line := ""
	if lot.best > 0.0:
		line = "best %d %%" % int(floorf(lot.best * 100.0 + 0.001))
	if lot.act in [lot.PLAY, lot.CLAP]:
		if lot.take > 0:
			line += ("   ·   " if line != "" else "") + "%s   ·   %s of film" % [lot.TAKES[lot.take], clock(maxf(lot.FILM[lot.take] - lot.fire.now, 0.0))]
		else:
			line += ("   ·   " if line != "" else "") + "just burn"
	small.text = line
	tape.visible = showing
	if showing:
		tape.text = {lot.SHOT: "the best moment", lot.LAST: "", lot.REWIND: "%s   " % clock(lot.fire.now)}[lot.act]
		tape.position = Vector2(size.x - tape.size.x - 86.0, 14.0 + _down())
	count.position.y = 26.0 + _down()
	small.position.y = 76.0 + _down()
	queue_redraw()


# The words move down out of the way of the black bar.
func _down() -> float:
	return size.y * 0.085 * smoothstep(0.0, 1.0, _bar)


func _draw() -> void:
	# a small flame beside the number; it stands taller the more there is
	var at := Vector2(52, 62.0 + _down())
	var k: float = 0.8 + 0.5 * lot.fire.part
	for q in 2:
		var ink: Color = DARK if q == 0 else PALE
		var fat := 1.8 if q == 0 else 0.0
		var body := PackedVector2Array()
		for p: Vector2 in [Vector2(0, -26), Vector2(6, -14), Vector2(12, -4), Vector2(13, 6), Vector2(8, 14), Vector2(0, 17), Vector2(-8, 14), Vector2(-13, 6), Vector2(-11, -4), Vector2(-6, -8), Vector2(-4, -16)]:
			body.append(at + Vector2(p.x, p.y * k) + p.normalized() * fat)
		draw_colored_polygon(body, ink)
	draw_circle(at + Vector2(0, 7), 4.6, Color(0.30, 0.13, 0.05, 0.5))
	if _bar > 0.0:
		_film_frame()
	if lot.act == lot.CLAP:
		_clapper(lot.act_t)


# Black bars and a row of holes along both: you are looking at a strip of film.
func _film_frame() -> void:
	var h := size.y * 0.085 * smoothstep(0.0, 1.0, _bar)
	var black := Color(0.015, 0.012, 0.012, 1.0)
	draw_rect(Rect2(0, 0, size.x, h), black)
	draw_rect(Rect2(0, size.y - h, size.x, h), black)
	var step := 58.0
	var run := fposmod(lot.fire.now * 34.0, step) if lot.act != lot.LAST else 0.0
	var hole := Color(0.55, 0.50, 0.42, 0.30)
	var x := -step - run
	while x < size.x + step:
		for y in [h * 0.28, size.y - h * 0.72]:
			draw_rect(Rect2(x, y, step * 0.42, h * 0.44), hole)
		x += step
	if lot.act == lot.REWIND:
		var c := Vector2(size.x - 62.0, h + 32.0)
		for i in 2:
			var o := c + Vector2(i * 17.0 - 8.0, 0)
			draw_colored_polygon(PackedVector2Array([o + Vector2(-8, 0), o + Vector2(8, -10), o + Vector2(8, 10)]), PALE)


func _clapper(t: float) -> void:
	var font: Font = italic if italic else ThemeDB.fallback_font
	var w := minf(size.x * 0.36, 560.0)
	var h := w * 0.62
	var drop := 1.0 - pow(1.0 - clampf(t / 0.42, 0.0, 1.0), 3.0)
	var away := smoothstep(1.55, 2.0, t)
	var o := Vector2(size.x * 0.5 - w * 0.5, lerpf(-h * 1.4, size.y * 0.5 - h * 0.40, drop) + away * size.y * 0.12)
	var fade := 1.0 - away
	var board := Color(0.055, 0.052, 0.058, 0.97 * fade)
	var chalk := Color(0.94, 0.91, 0.84, 0.95 * fade)
	draw_rect(Rect2(o + Vector2(5, 8), Vector2(w, h)), Color(0, 0, 0, 0.35 * fade))
	draw_rect(Rect2(o, Vector2(w, h)), board)
	_stripes(o + Vector2(0, 0), 0.0, w, h * 0.13, chalk, board)
	# the upper stick stands open and then falls shut
	var shut := pow(clampf((t - 0.42) / 0.20, 0.0, 1.0), 2.0)
	_stripes(o + Vector2(0, -2), -0.42 * (1.0 - shut), w, -h * 0.13, chalk, board)
	var y := o.y + h * 0.34
	for row: Array in [["BACKLOT 9", 0.150, 0.0], [lot.TAKES[lot.take], 0.120, 0.21], ["%d %% burned" % int(lot.fire.part * 100.0), 0.120, 0.40]]:
		var px := int(h * float(row[1]))
		draw_string(font, Vector2(o.x + w * 0.07, y + h * float(row[2])), row[0], HORIZONTAL_ALIGNMENT_LEFT, w * 0.86, px, chalk)
		draw_line(Vector2(o.x + w * 0.06, y + h * float(row[2]) + h * 0.05), Vector2(o.x + w * 0.94, y + h * float(row[2]) + h * 0.05), Color(chalk, 0.25 * fade), 1.5)


func _stripes(at: Vector2, turn: float, w: float, h: float, a: Color, b: Color) -> void:
	draw_set_transform(at, turn)
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), b)
	var n := 7
	for i in n:
		var x := w * i / n
		var s := w / n
		var lean := s * 0.42
		var x1 := minf(x + lean, w)
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + s * 0.5, 0), Vector2(minf(x1 + s * 0.5, w), h), Vector2(x1, h)]), a)
	draw_set_transform(Vector2.ZERO, 0.0)
