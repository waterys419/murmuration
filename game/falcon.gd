extends RefCounted
class_name Falcon
## A peregrine that hunts on its own: circles high, stoops through the flock, climbs away.

enum { AWAY, CIRCLE, STOOP, PASS, CLIMB }

var state := AWAY
var perch := Vector3.ZERO
var pos := Vector3(400, 140, 300)
var vel := Vector3(-10, 0, 0)
var bank := 0.0
var timer := 12.0
var swoops := 0
var aim_i := 0
var auto := true
var rng := RandomNumberGenerator.new()
var mm: MultiMesh
var buf := PackedFloat32Array()
var just_struck := false
var started := false
var controlled := false  # the player is flying it: no hunting of its own until they let go


func _init() -> void:
	rng.randomize()
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Meshes.falcon()
	mm.instance_count = 1
	mm.custom_aabb = AABB(Vector3(-2000, -400, -2000), Vector3(4000, 800, 4000))
	buf.resize(16)
	buf[0] = 1.0; buf[5] = 1.0; buf[10] = 1.0
	timer = rng.randf_range(14.0, 24.0)


func call_now(f: Flock) -> void:
	if controlled:
		return
	if state == AWAY or state == CIRCLE or state == CLIMB:
		if state == AWAY:
			pos = f.center + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * 160.0 + Vector3(0, 70, 0)
			if perch != Vector3.ZERO:
				pos = perch
			vel = (f.center - pos).normalized() * 18.0
		state = CIRCLE
		timer = 1.5
		swoops = rng.randi_range(2, 3)
		started = true


func hunting() -> bool:
	return state != AWAY


# The player takes the falcon. If it was away, it arrives from the sky beside the flock.
func take(f: Flock) -> void:
	if state == AWAY:
		var side := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		if side == Vector3.ZERO:
			side = Vector3.BACK
		pos = f.center + side * 90.0 + Vector3(0, 30, 0)
		vel = (f.center - pos).normalized() * 17.0
	controlled = true
	state = CIRCLE


# The player lets go: it climbs away, then hunts again on its own as before.
func release() -> void:
	if not controlled:
		return
	controlled = false
	state = CLIMB
	swoops = 1
	timer = rng.randf_range(4.0, 6.0)


func step(dt: float, f: Flock) -> void:
	just_struck = false
	started = false
	if controlled:
		_write(vel)  # main moves it and sets its bank
		return
	timer -= dt
	var c := f.center
	var want := vel
	var top := 18.0
	var turn := 14.0
	match state:
		AWAY:
			pos = Vector3(1e5, 1e5, 1e5)
			if f.roosting:
				timer = maxf(timer, 6.0)
			if auto and timer <= 0.0:
				call_now(f)
			else:
				_write(Vector3.ZERO)
				return
		CIRCLE:
			var off := pos - c
			off.y = 0.0
			var r := off.length() + 0.01
			var tang := Vector3(-off.z, 0, off.x) / r
			var radial := off / r
			want = (tang * 1.0 + radial * (130.0 - r) * 0.02).normalized() * 18.0
			want.y = (c.y + 65.0 - pos.y) * 0.5
			if timer <= 0.0:
				state = STOOP
				aim_i = rng.randi_range(0, maxi(f.n - 1, 0))
				if f.landed[aim_i] == 1:
					aim_i = 0
		STOOP:
			var tp := Vector3(f.px[aim_i], f.py[aim_i], f.pz[aim_i])
			var tv := Vector3(f.vx[aim_i], f.vy[aim_i], f.vz[aim_i])
			var d := tp - pos
			var lead := d.length() / 40.0
			var aim := tp + tv * lead
			want = (aim - pos).normalized() * 42.0
			top = 42.0
			turn = 45.0
			if d.length() < 14.0 or (d.dot(vel) < 0.0 and d.length() < 60.0) or timer < -8.0:
				state = PASS
				timer = 1.6
				just_struck = true
		PASS:
			top = 34.0
			want = vel.normalized() * 34.0
			if timer <= 0.0:
				state = CLIMB
				timer = rng.randf_range(4.0, 6.0)
		CLIMB:
			var away := pos - c
			away.y = 0.0
			want = (away.normalized() * 0.6 + Vector3(0, 0.8, 0)).normalized() * 22.0
			top = 22.0
			if timer <= 0.0:
				swoops -= 1
				if swoops > 0 and not f.roosting:
					state = CIRCLE
					timer = rng.randf_range(2.0, 4.0)
				else:
					state = AWAY
					timer = rng.randf_range(28.0, 50.0)
					_write(Vector3.ZERO)
					return
	var dv := want - vel
	var lim := turn * dt
	if dv.length() > lim:
		dv = dv.normalized() * lim
	var old := vel
	vel += dv
	if vel.length() > top * 1.05:
		vel = vel.normalized() * lerpf(vel.length(), top, minf(dt * 2.0, 1.0))
	pos += vel * dt
	if pos.y < f.roost_c.y + 6.0:
		pos.y = f.roost_c.y + 6.0
		vel.y = absf(vel.y)
	var hl := Vector2(vel.x, vel.z).length() + 0.01
	var lat := ((vel - old) / maxf(dt, 0.001)).dot(Vector3(-vel.z, 0, vel.x) / hl)
	bank = lerpf(bank, clampf(lat * 0.06, -1.1, 1.1), minf(dt * 4.0, 1.0))
	_write(vel)


func _write(v: Vector3) -> void:
	buf[3] = pos.x; buf[7] = pos.y; buf[11] = pos.z
	buf[12] = v.x; buf[13] = v.y; buf[14] = v.z; buf[15] = bank
	RenderingServer.multimesh_set_buffer(mm.get_rid(), buf)
