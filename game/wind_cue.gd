extends Control
# What the wind looks like: thin soft arcs that open out from the pointer while it blows and
# fade within a second. A click draws a small one; the longer the hold, the wider they open.

const LIFE := 0.95
const EVERY := 0.17
const MOST := 7

var arcs: Array[Dictionary] = []
var wait := 0.0
var turn := 0.0


func blow(on: bool, at: Vector2, strength: float, dt: float) -> void:
	for a in arcs:
		a.age += dt
	while not arcs.is_empty() and arcs[0].age >= LIFE:
		arcs.pop_front()
	wait = maxf(wait - dt, 0.0)
	if on and wait == 0.0 and arcs.size() < MOST:
		wait = EVERY
		turn = fmod(turn + 2.4, TAU)
		arcs.append({"at": at, "age": 0.0, "power": clampf(strength, 0.25, 1.0), "turn": turn})
	visible = not arcs.is_empty()
	if visible:
		queue_redraw()


func clear() -> void:
	arcs.clear()
	visible = false


func _draw() -> void:
	for a in arcs:
		var t: float = a.age / LIFE
		var open := 1.0 - (1.0 - t) * (1.0 - t)
		var radius: float = 14.0 + (34.0 + 110.0 * a.power) * open
		var alpha: float = (0.16 + 0.26 * a.power) * sin(PI * minf(t * 1.6 + 0.2, 1.0))
		for k in 2:
			var from: float = a.turn + PI * k + 0.7 * open
			# a dark edge under the light one, so it reads on bright and dark skies alike
			draw_arc(a.at + Vector2(0, 1.5), radius, from, from + 1.5, 28, Color(0.05, 0.06, 0.12, alpha * 0.45), 4.0, true)
			draw_arc(a.at, radius, from, from + 1.5, 28, Color(1.0, 0.97, 0.92, alpha), 2.0, true)
