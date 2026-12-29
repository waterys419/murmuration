extends Node
## Backlot 9: a film set of a whole city, on the last night, and you are the fire. This file keeps the
## place: it builds it the first time you come, flies you, feeds you, and turns the film back.
## The other places never call into this file; everything it changes about the world is put back when
## you leave.

const Set := preload("res://lot_set.gd")
const Look := preload("res://lot_look.gd")
const Fire := preload("res://lot_fire.gd")
const Swarm := preload("res://lot_swarm.gd")
const Edge := preload("res://edge.gd")
const NAME := "Backlot 9"
const LABELS := {"golden hour": "deep blue night", "blue dusk": "last light", "storm coming": "warm haze", "first snow": "all the stars"}
const BASE := {
	"zenith": Color(0.020, 0.036, 0.105), "mid": Color(0.050, 0.082, 0.190), "horizon": Color(0.135, 0.150, 0.270),
	"sun": Color(0.52, 0.64, 1.0), "cloud_lit": Color(0.14, 0.17, 0.28), "cloud_dark": Color(0.035, 0.045, 0.085),
	"cover": 0.22, "elev": 38.0, "az": 210.0, "glow": 0.10, "fog": 0.0011, "deep": Color(0.02, 0.03, 0.05),
	"light": 0.16, "wind": 0.2, "snow": false, "storm": false, "bird": Color(0.01, 0.01, 0.014), "stars": 0.85, "fill": 0.62,
}
const MOODS := {
	"golden hour": {},
	"blue dusk": {"zenith": Color(0.035, 0.045, 0.14), "mid": Color(0.15, 0.10, 0.22), "horizon": Color(0.52, 0.24, 0.20), "cover": 0.34, "cloud_lit": Color(0.40, 0.20, 0.24),
		"sun": Color(0.72, 0.62, 0.92), "stars": 0.45, "fill": 0.70},
	"storm coming": {"zenith": Color(0.045, 0.040, 0.075), "mid": Color(0.12, 0.09, 0.12), "horizon": Color(0.30, 0.19, 0.15), "cover": 0.45, "cloud_lit": Color(0.24, 0.16, 0.16),
		"fog": 0.0020, "stars": 0.35, "sun": Color(0.80, 0.66, 0.60), "fill": 0.66},
	"first snow": {"zenith": Color(0.008, 0.014, 0.050), "mid": Color(0.020, 0.034, 0.095), "horizon": Color(0.060, 0.075, 0.150), "cover": 0.0, "stars": 1.4, "light": 0.10, "fill": 0.52, "fog": 0.0008},
}

var m: Node3D
var here := false
var built := false
var made: RefCounted
var fire: RefCounted
var look: Node3D
var swarm: RefCounted
var root := Node3D.new()
var _kept := {}

# you
var playing := false
var pos := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var speed := 0.0
var vel := Vector3.ZERO
var turn_v := 0.0
var size := 1.0  # how many sparks you are, 1 to FULL
const FULL := 13000.0


func label(key: String) -> String:
	return LABELS.get(key, key)


func palette(key: String) -> Dictionary:
	var p: Dictionary = BASE.duplicate()
	p.merge(MOODS[key], true)
	return p


func build(main: Node3D) -> void:
	m = main
	root.name = "Backlot9"
	root.visible = false
	m.add_child(root)


func still() -> bool:
	return m.calm.less_motion


func _make() -> void:
	built = true
	made = Set.new()
	made.build()
	fire = made.fire
	look = Look.new()
	root.add_child(look)
	look.build(made)
	swarm = Swarm.new()
	swarm.build(root)
