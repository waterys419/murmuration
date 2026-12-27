extends Control
## Where the sheriff points: a small ring with a dot, and one short tick for each shot he has left.

var law: Node


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_dt: float) -> void:
	var show_: bool = law.on and not law.m.menu.visible
	if show_ != visible:
		visible = show_
	if show_:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not law.m.test_mode:
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		queue_redraw()


func _draw() -> void:
	var c: Vector2 = law.spot * size
	var dark := Color(0.10, 0.06, 0.04, 0.55)
	var pale := Color(1.0, 0.94, 0.80, 0.92)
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
