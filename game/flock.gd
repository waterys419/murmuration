extends RefCounted
class_name Flock
## The starlings. Each simulated agent is drawn as a small cluster of birds.

const MAXN := 6000
const CLUSTER := 3
const CELL := 6.0
const INV_CELL := 1.0 / 6.0
const GX := 80
const GY := 34
const GZ := 80
const GXY := GX * GY
const MINX := -240.0
const MINY := -6.0
const MINZ := -240.0
const HOME := Vector3(0.0, 46.0, 0.0)

var n := 3200
var px := PackedFloat32Array()
var py := PackedFloat32Array()
var pz := PackedFloat32Array()
var vx := PackedFloat32Array()
var vy := PackedFloat32Array()
var vz := PackedFloat32Array()
var bank := PackedFloat32Array()
var spd := PackedFloat32Array()
var dive := PackedFloat32Array()
var bkt := PackedInt32Array()
var bw := PackedFloat32Array()
var landed := PackedByteArray()
var buf := PackedFloat32Array()

var cnt := PackedFloat32Array()
var sx := PackedFloat32Array()
var sy := PackedFloat32Array()
var sz := PackedFloat32Array()
var qx := PackedFloat32Array()
var qy := PackedFloat32Array()
var qz := PackedFloat32Array()
var touched := PackedInt32Array()

var mm: MultiMesh
var t := 0.0
var restless := 0.4
var center := HOME
var spread := 30.0
var activity := 0.0
var target := HOME
const NB := 6
var btx := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var bty := PackedFloat32Array([46, 46, 46, 46, 46, 46])
var btz := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var lag := 0.2
var lag_goal := 0.2
var mood_t := 0.0
var mood := 0
var swirl := 0.0
var swirl_goal := 0.0
var path_phase := Vector3(0.0, 1.3, 2.1)

# threats and forces (set by the world each frame)
var falcon_pos := Vector3(1e6, 1e6, 1e6)
var falcon_vel := Vector3.ZERO
var cursor_on := false
var ray_o := Vector3.ZERO
var ray_d := Vector3.FORWARD
var wind_on := false
var wind_dir := Vector3.ZERO
var gust := 0.0
var waves: Array = []  # each: Vector4(x, y, z, start)
# one bird you fly yourself: it is not moved here, but the others still see it, and those near it keep it company
var ctrl := -1
var ctrl_pos := Vector3.ZERO
var ctrl_vel := Vector3.ZERO

# roosting
var roosting := false
var roost_prog := 0.0
const REEDS := Vector3(60.0, 0.0, -40.0)
var roost_c := REEDS
var roost_r := 42.0
var _beside: Array[Vector4] = []  # how the few birds of one group sit beside each other
var landed_count := 0
var perch_at := PackedVector3Array()  # if a place has them, each bird settles at a point of its own
# How high the flock roams above its roost ground, and how low it dips. The calm places fly lower.
var lift := 46.0
var sky_floor := -INF
var floor_h := 14.0
# A slow swell of how far apart they keep, from -1 to 1. Zero leaves them as they always were.
var breath := 0.0
# In Dry Feather it can keep over a rider: where it gathers, how widely it roams, how much faster it
# may fly to keep up, and where its grid of neighbours stands. At rest these change nothing.
var follow := Vector3.ZERO
var roam := 1.0
var hurry := 1.0
var org := Vector3.ZERO

# turn impulses that ripple through the flock on their own
var imp_pos := Vector3.ZERO
var imp_t := 0.0
var imp_sign := 1.0
var imp_next := 3.0

var rng := RandomNumberGenerator.new()
const JMASK := 16383
var jitter := PackedFloat32Array()


func _init() -> void:
	rng.seed = 20261223
	px.resize(MAXN); py.resize(MAXN); pz.resize(MAXN)
	vx.resize(MAXN); vy.resize(MAXN); vz.resize(MAXN)
	bank.resize(MAXN); spd.resize(MAXN); dive.resize(MAXN)
	landed.resize(MAXN)
	bkt.resize(MAXN); bw.resize(MAXN)
	for i in MAXN:
		var g := fmod(i * 0.6180339, 1.0) * (NB - 1.0)
		bkt[i] = mini(int(g), NB - 2)
		bw[i] = g - bkt[i]
	var cells := GX * GY * GZ
	cnt.resize(cells); sx.resize(cells); sy.resize(cells); sz.resize(cells)
	qx.resize(cells); qy.resize(cells); qz.resize(cells)
	touched.resize(MAXN)
	jitter.resize(JMASK + 3)
	var jr := RandomNumberGenerator.new()
	jr.seed = 99
	for k in jitter.size():
		jitter[k] = jr.randf() - 0.5
	buf.resize(MAXN * 16)
	for i in MAXN:
		var b := i * 16
		buf[b] = 1.0; buf[b + 5] = 1.0; buf[b + 10] = 1.0
		spd[i] = rng.randf_range(0.9, 1.1)
		dive[i] = rng.randf()
		_spawn(i, HOME, 30.0)
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Meshes.bird_cluster(CLUSTER)
	_beside = Meshes.beside(mm.mesh, CLUSTER)
	mm.instance_count = MAXN
	mm.custom_aabb = AABB(Vector3(-600, -300, -600), Vector3(1200, 600, 1200))
	mm.visible_instance_count = n
	_write_all()


func _spawn(i: int, c: Vector3, r: float) -> void:
	var d := Vector3(rng.randfn(), rng.randfn() * 0.35, rng.randfn())
	px[i] = c.x + d.x * r
	py[i] = maxf(c.y + d.y * r, 8.0)
	pz[i] = c.z + d.z * r
	var a := rng.randf() * TAU * 0.15
	vx[i] = cos(a) * 11.0
	vy[i] = 0.0
	vz[i] = sin(a) * 11.0
	landed[i] = 0
	bank[i] = 0.0


func set_count(m: int) -> void:
	m = clampi(m, 400, MAXN)
	if m > n:
		for i in range(n, m):
			var j := rng.randi_range(0, maxi(n - 1, 0))
			px[i] = px[j] + rng.randf_range(-3, 3)
			py[i] = py[j] + rng.randf_range(-2, 2)
			pz[i] = pz[j] + rng.randf_range(-3, 3)
			vx[i] = vx[j]; vy[i] = vy[j]; vz[i] = vz[j]
			landed[i] = landed[j]
	n = m
	mm.visible_instance_count = n
	_recount_landed()


func _recount_landed() -> void:
	landed_count = 0
	for i in n:
		landed_count += landed[i]


func scatter() -> void:
	for i in n:
		if landed[i] == 1:
			continue
		var a := rng.randf() * TAU
		vx[i] = cos(a) * 16.0
		vz[i] = sin(a) * 16.0
		vy[i] = rng.randf_range(-3.0, 6.0)


# Hand one flying bird to the player. Returns its index, or -1 if there is none to give.
func take(near: Vector3) -> int:
	release()
	var best := -1
	var best_d := INF
	var pool := mini(n, 400)  # always inside the smallest flock, so it never disappears
	for i in pool:
		if landed[i] == 1:
			continue
		var d := Vector3(px[i], py[i], pz[i]).distance_squared_to(near)
		if d < best_d:
			best_d = d
			best = i
	if best < 0 and pool > 0:
		# everyone is asleep: one wakes up and lifts off the roost
		best = 0
		landed[0] = 0
		px[0] = roost_c.x; py[0] = roost_c.y + 4.0; pz[0] = roost_c.z
		vx[0] = 0.0; vy[0] = 4.0; vz[0] = -9.0
		_recount_landed()
	ctrl = best
	if best >= 0:
		ctrl_pos = Vector3(px[best], py[best], pz[best])
		ctrl_vel = Vector3(vx[best], vy[best], vz[best])
		var b := best * 16
		buf[b + 12] = 0.0; buf[b + 13] = 0.0; buf[b + 14] = 0.0
		RenderingServer.multimesh_set_buffer(mm.get_rid(), buf)
	return best


# Give the bird back: it carries on from where you left it, as one of the flock again.
func release() -> void:
	if ctrl < 0:
		return
	var i := ctrl
	ctrl = -1
	px[i] = ctrl_pos.x; py[i] = maxf(ctrl_pos.y, maxf(sky_floor,roost_c.y + 2.0)); pz[i] = ctrl_pos.z
	var v := ctrl_vel
	if v.length() < 4.0:
		v = Vector3(0, 0, -10)
	vx[i] = v.x; vy[i] = v.y; vz[i] = v.z
	landed[i] = 0
	var b := i * 16
	buf[b + 3] = px[i]; buf[b + 7] = py[i]; buf[b + 11] = pz[i]
	buf[b + 12] = v.x; buf[b + 13] = v.y; buf[b + 14] = v.z
	_recount_landed()
	RenderingServer.multimesh_set_buffer(mm.get_rid(), buf)


func set_roost(site: Vector3) -> void:
	var rise := site.y - roost_c.y
	roost_c = site
	roost_r = 23.0 if site.y > 0.0 else 42.0
	for i in n:
		if landed[i] == 1:
			px[i] = site.x
			py[i] = site.y + 2.0
			pz[i] = site.z
			vx[i] = 0.0
			vy[i] = 0.0
			vz[i] = 0.0
		else:
			py[i] = maxf(site.y + 4.0, py[i] + rise)
	center.y += rise
	for k in NB:
		bty[k] += rise
	_write_all()


func lift_off() -> void:
	roosting = false
	roost_prog = 0.0
	for i in n:
		if landed[i] == 1:
			landed[i] = 0
			px[i] = roost_c.x + rng.randfn() * roost_r * 0.4
			pz[i] = roost_c.z + rng.randfn() * roost_r * 0.4
			py[i] = roost_c.y + rng.randf_range(2.5, 4.0)
		var a := rng.randf() * TAU
		vx[i] = cos(a) * 6.0
		vz[i] = sin(a) * 6.0
		vy[i] = rng.randf_range(7.0, 12.0)
	landed_count = 0
	target = roost_c + Vector3(0, 40, 0)
	for k in NB:
		btx[k] = target.x; bty[k] = target.y; btz[k] = target.z


func land_everyone() -> void:
	for i in n:
		if landed[i] == 0 and i != ctrl:
			landed[i] = 1
			py[i] = roost_c.y + 2.0
			px[i] = roost_c.x
			pz[i] = roost_c.z
			vx[i] = 0.0
			vy[i] = 0.0
			vz[i] = 0.0
			var b := i * 16
			buf[b + 12] = 0.0; buf[b + 13] = 0.0; buf[b + 14] = 0.0
	_recount_landed()
	RenderingServer.multimesh_set_buffer(mm.get_rid(), buf)


# One bird of the list is drawn as a few that keep close together. Where each of them is in the
# picture, worked out just as shaders/bird.gdshader does it. clock and ahead: as given to that shader.
func drawn(i: int, clock: float, ahead: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var o := Vector3(px[i], py[i], pz[i])
	var v := Vector3(vx[i], vy[i], vz[i])
	var sp := v.length()
	if sp < 0.001:
		return out
	var f := v / sp
	var r := f.cross(Vector3.UP)
	r = r.normalized() if r.length() > 0.0001 else Vector3.RIGHT
	var u := r.cross(f)
	var roll := bank[i]
	for w in waves:
		var age: float = t - w.w
		if age > 0.0 and age < 4.0:
			var dd: float = o.distance_to(Vector3(w.x, w.y, w.z)) - age * 32.0
			roll += exp(-dd * dd / 30.0) * 1.35 * (1.0 - age / 4.0)
	var r2 := r * cos(roll) + u * sin(roll)
	var u2 := u * cos(roll) - r * sin(roll)
	for q in _beside:
		var off := Vector3(q.x, q.y, q.z) + Vector3(sin(clock * 0.9 + q.w * 31.0), sin(clock * 1.3 + q.w * 17.0) * 0.5, sin(clock * 0.7 + q.w * 23.0)) * 0.35
		out.append(o + r2 * off.x + u2 * off.y + f * (off.z + sp * ahead))
	return out


func add_wave(p: Vector3) -> void:
	for w in waves:
		if t - w.w < 0.6 and Vector3(w.x, w.y, w.z).distance_to(p) < 25.0:
			return
	waves.append(Vector4(p.x, p.y, p.z, t))
	while waves.size() > 4:
		waves.pop_front()


func step(dt: float) -> void:
	dt = minf(dt, 1.0 / 20.0)
	t += dt
	_update_target(dt)
	var ci := ctrl if ctrl < n else -1
	if ci >= 0:
		px[ci] = ctrl_pos.x; py[ci] = ctrl_pos.y; pz[ci] = ctrl_pos.z
		vx[ci] = ctrl_vel.x; vy[ci] = ctrl_vel.y; vz[ci] = ctrl_vel.z
		landed[ci] = 0
	var lpx := px; px = PackedFloat32Array()
	var lpy := py; py = PackedFloat32Array()
	var lpz := pz; pz = PackedFloat32Array()
	var lvx := vx; vx = PackedFloat32Array()
	var lvy := vy; vy = PackedFloat32Array()
	var lvz := vz; vz = PackedFloat32Array()
	var lbank := bank; bank = PackedFloat32Array()
	var lcnt := cnt; cnt = PackedFloat32Array()
	var lsx := sx; sx = PackedFloat32Array()
	var lsy := sy; sy = PackedFloat32Array()
	var lsz := sz; sz = PackedFloat32Array()
	var lqx := qx; qx = PackedFloat32Array()
	var lqy := qy; qy = PackedFloat32Array()
	var lqz := qz; qz = PackedFloat32Array()
	var ltouch := touched; touched = PackedInt32Array()
	var lbuf := buf; buf = PackedFloat32Array()
	var lland := landed; landed = PackedByteArray()
	var lspd := spd
	var ldive := dive

	var nn := n
	var min_x := MINX + org.x
	var min_z := MINZ + org.z
	var i := 0
	var tc := 0
	# --- bin everyone into the grid
	while i < nn:
		if lland[i] == 0:
			var ix := clampi(int((lpx[i] - min_x) * INV_CELL), 1, GX - 2)
			var iy := clampi(int((lpy[i] - MINY) * INV_CELL), 1, GY - 2)
			var iz := clampi(int((lpz[i] - min_z) * INV_CELL), 1, GZ - 2)
			var idx := ix + iy * GX + iz * GXY
			if lcnt[idx] == 0.0:
				ltouch[tc] = idx
				tc += 1
			lcnt[idx] += 1.0
			lsx[idx] += lvx[i]; lsy[idx] += lvy[i]; lsz[idx] += lvz[i]
			lqx[idx] += lpx[i]; lqy[idx] += lpy[i]; lqz[idx] += lpz[i]
		i += 1

	var base := lerpf(10.5, 15.5, restless) * hurry
	var ka := lerpf(2.2, 3.4, restless)
	var amax := lerpf(28.0, 46.0, restless)
	var jit := lerpf(1.5, 6.0, restless)
	var dens := 4.0 * (1.0 + breath * 0.14)
	var lbx := btx
	var lbk := bkt
	var lbw := bw
	var tt := t
	var lby := bty
	var lbz := btz
	var r0 := lerpf(26.0, 34.0, float(nn) / MAXN) * lerpf(1.0, 0.55, clampf(lag, 0.0, 1.0))
	var inv_r0 := 1.0 / r0
	var sw := swirl
	var fpx := falcon_pos.x
	var fpy := falcon_pos.y
	var fpz := falcon_pos.z
	var fvl := falcon_vel.length()
	var fdx := 0.0
	var fdy := 0.0
	var fdz := 0.0
	if fvl > 0.1:
		fdx = falcon_vel.x / fvl; fdy = falcon_vel.y / fvl; fdz = falcon_vel.z / fvl
	var fr := 26.0 + fvl * 0.35
	var fr2 := fr * fr * 2.6
	var cur := cursor_on
	var rox := ray_o.x
	var roy := ray_o.y
	var roz := ray_o.z
	var rdx := ray_d.x
	var rdy := ray_d.y
	var rdz := ray_d.z
	var wnd := wind_on
	var wdx := wind_dir.x * gust
	var wdy := wind_dir.y * gust
	var wdz := wind_dir.z * gust
	var imp := imp_t > 0.0
	var ipx := imp_pos.x
	var ipy := imp_pos.y
	var ipz := imp_pos.z
	var isg := imp_sign * 22.0
	var wv: Array[Vector4] = []
	for w in waves:
		var age: float = t - w.w
		if age > 0.0 and age < 3.0:
			wv.append(Vector4(w.x, w.y, w.z, age * 32.0))
	var has_wv := not wv.is_empty()
	var ease_s := minf(dt * 2.0, 1.0)
	var ground2 := maxf(sky_floor,roost_c.y + 2.0)
	var ease_b := minf(dt * 6.0, 1.0)
	# a long table of small random nudges, read from a new place each step (cheaper than calling randf for every bird)
	var ljt := jitter
	var jo := rng.randi() & JMASK
	var roost := roosting
	var rp := roost_prog
	var ground := roost_c.y
	var fh := maxf(floor_h,sky_floor + 8 - ground)
	var rcx := roost_c.x
	var rcz := roost_c.z
	var rr := roost_r
	var spots := perch_at
	var spot_n := spots.size()
	var cxs := 0.0
	var cys := 0.0
	var czs := 0.0
	var acts := 0.0
	var live := 0
	var lc := landed_count
	var cpx := ctrl_pos.x
	var cpy := ctrl_pos.y
	var cpz := ctrl_pos.z
	var cvx := ctrl_vel.x
	var cvy := ctrl_vel.y
	var cvz := ctrl_vel.z
	var csp := ctrl_vel.length()
	var has_c := ci >= 0

	i = 0
	while i < nn:
		if lland[i] == 1:
			i += 1
			continue
		if i == ci:
			# drawn on its own; here it only lends its heading to the neighbours
			var bc := i * 16
			lbuf[bc + 3] = cpx; lbuf[bc + 7] = cpy; lbuf[bc + 11] = cpz
			lbuf[bc + 12] = 0.0; lbuf[bc + 13] = 0.0; lbuf[bc + 14] = 0.0
			i += 1
			continue
		var x := lpx[i]
		var y := lpy[i]
		var z := lpz[i]
		var ux := lvx[i]
		var uy := lvy[i]
		var uz := lvz[i]
		var gfx := (x - min_x) * INV_CELL
		var gfy := (y - MINY) * INV_CELL
		var gfz := (z - min_z) * INV_CELL
		var ix := clampi(int(gfx), 1, GX - 2)
		var iy := clampi(int(gfy), 1, GY - 2)
		var iz := clampi(int(gfz), 1, GZ - 2)
		var idx := ix + iy * GX + iz * GXY
		var ox := 1 if gfx - ix > 0.5 else -1
		var oy := GX if gfy - iy > 0.5 else -GX
		var oz := GXY if gfz - iz > 0.5 else -GXY
		var i1 := idx + ox
		var i2 := idx + oy
		var i3 := idx + oz
		var c0 := lcnt[idx]
		var c1 := lcnt[i1]
		var c2 := lcnt[i2]
		var c3 := lcnt[i3]
		var ct := c0 + c1 + c2 + c3
		var inv := 1.0 / ct
		var mvx := (lsx[idx] + lsx[i1] + lsx[i2] + lsx[i3]) * inv
		var mvy := (lsy[idx] + lsy[i1] + lsy[i2] + lsy[i3]) * inv
		var mvz := (lsz[idx] + lsz[i1] + lsz[i2] + lsz[i3]) * inv
		var mpx := (lqx[idx] + lqx[i1] + lqx[i2] + lqx[i3]) * inv
		var mpy := (lqy[idx] + lqy[i1] + lqy[i2] + lqy[i3]) * inv
		var mpz := (lqz[idx] + lqz[i1] + lqz[i2] + lqz[i3]) * inv

		# copy the neighbours' heading
		var ax := (mvx - ux) * ka
		var ay := (mvy - uy) * ka * 0.8
		var az := (mvz - uz) * ka
		# crowding: spread out where it is packed, close in where it is thin
		var dl := dens + 2.4 * sin(x * 0.035 + tt * 0.5) * sin(z * 0.03 - tt * 0.37 + y * 0.02)
		var pr := (ct * 0.25 - dl) / dl
		if pr > 0.0:
			var ps := minf(pr, 3.0) * 1.6
			ax += (x - mpx) * ps + (0.25 if ox > 0 else -0.25) * (c0 - c1)
			ay += (y - mpy) * ps * 0.7 + (0.18 if oy > 0 else -0.18) * (c0 - c2)
			az += (z - mpz) * ps + (0.25 if oz > 0 else -0.25) * (c0 - c3)
		else:
			var cs := -pr * 1.2
			ax += (mpx - x) * cs
			ay += (mpy - y) * cs
			az += (mpz - z) * cs

		# keep the player company: those close by fall in beside it and stop heading for the flock's own goal
		var near_c := 0.0
		if has_c:
			var kx_ := cpx - x
			var kz_ := cpz - z
			var ky_ := cpy - y
			var k2 := kx_ * kx_ + ky_ * ky_ + kz_ * kz_ if kx_ < 18.0 and kx_ > -18.0 else 999.0
			if k2 < 324.0:
				var kd_ := sqrt(k2) + 0.01
				near_c = 1.0 - kd_ * 0.0556
				var al := 5.5 * near_c
				ax += (cvx - ux) * al
				ay += (cvy - uy) * al * 0.75
				az += (cvz - uz) * al
				var pull := ((kd_ - 6.0) * 0.9 * near_c if kd_ > 6.0 else (kd_ - 6.0) * 3.0) / kd_
				ax += kx_ * pull
				ay += ky_ * pull * 0.6
				az += kz_ * pull

		var dd := ldive[i]
		var hx0 := x - rcx
		var hz0 := z - rcz
		var spiral := roost and (dd < rp or (y < ground + 12.0 and dd < rp * 2.5 and hx0 * hx0 + hz0 * hz0 < rr * rr * 1.4))
		if spiral and spot_n > 0:
			# each bird heads for its own bough
			var home: Vector3 = spots[i % spot_n]
			var qx1 := home.x - x
			var qy1 := home.y - y
			var qz1 := home.z - z
			var qd := sqrt(qx1 * qx1 + qy1 * qy1 + qz1 * qz1) + 0.01
			var go := clampf(qd * 1.2, 4.0, 11.0) / qd
			ax = ax * 0.15 + (qx1 * go - ux) * 3.0
			ay = ay * 0.15 + (qy1 * go - uy) * 3.0
			az = az * 0.15 + (qz1 * go - uz) * 3.0
			if qd < 1.7:
				lland[i] = 1
				lc += 1
				lpx[i] = home.x; lpy[i] = home.y; lpz[i] = home.z
				lvx[i] = 0.0; lvy[i] = 0.0; lvz[i] = 0.0
				var b1 := i * 16
				lbuf[b1 + 3] = home.x; lbuf[b1 + 7] = home.y; lbuf[b1 + 11] = home.z
				lbuf[b1 + 12] = 0.0; lbuf[b1 + 13] = 0.0; lbuf[b1 + 14] = 0.0
				i += 1
				continue
		elif spiral:
			# spiral down to the local canopy
			var hx := x - rcx
			var hz := z - rcz
			var hr := sqrt(hx * hx + hz * hz) + 0.01
			var fr_ := 3.0 + (y - ground) * 0.42
			var tgx := -hz / hr
			var tgz := hx / hr
			var pull := (hr - fr_) * 0.9
			var dvx := tgx * 10.0 - hx / hr * pull
			var dvz := tgz * 10.0 - hz / hr * pull
			var dvy := -5.0 - 7.0 * clampf((rp - dd) * 4.0, 0.0, 1.0)
			ax = ax * 0.25 + (dvx - ux) * 3.0
			ay = ay * 0.25 + (dvy - uy) * 3.0
			az = az * 0.25 + (dvz - uz) * 3.0
			if y < ground + 4.0 and hr < rr:
				lland[i] = 1
				lc += 1
				lpy[i] = ground + 2.0
				lvx[i] = 0.0; lvy[i] = 0.0; lvz[i] = 0.0
				var b0 := i * 16
				lbuf[b0 + 7] = ground + 2.0
				lbuf[b0 + 12] = 0.0; lbuf[b0 + 13] = 0.0; lbuf[b0 + 14] = 0.0
				i += 1
				continue
		else:
			# the whole flock roams and turns around its moving gathering point
			var bk_ := lbk[i]
			var w_ := lbw[i]
			var gx := lbx[bk_] + (lbx[bk_ + 1] - lbx[bk_]) * w_ - x
			var gy := lby[bk_] + (lby[bk_ + 1] - lby[bk_]) * w_ - y
			var gz := lbz[bk_] + (lbz[bk_ + 1] - lbz[bk_]) * w_ - z
			var gh := sqrt(gx * gx + gz * gz) + 0.01
			var gd := sqrt(gh * gh + gy * gy)
			var over := gd * inv_r0 - 1.0
			if over > 0.0:
				var gs := minf(over * over * 9.0 + over * 4.0, amax) / gd
				if near_c > 0.0:
					gs *= 1.0 - near_c * 0.95
				ax += gx * gs
				ay += gy * gs * 0.6
				az += gz * gs
			if near_c > 0.0:
				var keep := 1.0 - near_c
				ay += gy * 0.08 * keep
				ax += -gz / gh * sw * keep
				az += gx / gh * sw * keep
			else:
				ay += gy * 0.08
				ax += -gz / gh * sw
				az += gx / gh * sw

		# soft floor and ceiling
		if spiral:
			pass
		elif y < ground + fh:
			ay += (ground + fh - y) * 2.5
		elif y > 120.0:
			ay -= (y - 120.0) * 1.5

		# falcon: dodge sideways out of its path
		var ex := x - fpx
		var ey := y - fpy
		var ez := z - fpz
		var e2 := ex * ex + ey * ey + ez * ez
		if e2 < fr2:
			var ed := sqrt(e2) + 0.01
			var al := ex * fdx + ey * fdy + ez * fdz
			var qx_ := ex - fdx * al
			var qy_ := ey - fdy * al
			var qz_ := ez - fdz * al
			var ql := sqrt(qx_ * qx_ + qy_ * qy_ + qz_ * qz_) + 0.01
			var fs := maxf(1.0 - ed / (fr * 1.6), 0.0)
			fs = fs * fs * 140.0
			ax += (qx_ / ql * 0.8 + ex / ed * 0.4) * fs
			ay += (qy_ / ql * 0.8 + ey / ed * 0.4) * fs * 0.7
			az += (qz_ / ql * 0.8 + ez / ed * 0.4) * fs
			acts += fs * 0.02

		if cur or wnd:
			var wx := x - rox
			var wy := y - roy
			var wz := z - roz
			var along := wx * rdx + wy * rdy + wz * rdz
			if along > 0.0:
				var bx := wx - rdx * along
				var by := wy - rdy * along
				var bz := wz - rdz * along
				var b2 := bx * bx + by * by + bz * bz
				if cur and b2 < 400.0:
					var bl := sqrt(b2) + 0.01
					var cs2 := (1.0 - bl / 20.0) * 70.0 / bl
					ax += bx * cs2; ay += by * cs2; az += bz * cs2
				if wnd and b2 < 2500.0:
					var wsf := (1.0 - sqrt(b2) / 50.0) * 1.0
					ax += wdx * wsf; ay += wdy * wsf; az += wdz * wsf

		if imp:
			var jx := x - ipx
			var jy := y - ipy
			var jz := z - ipz
			if jx * jx + jy * jy + jz * jz < 196.0:
				ax += -uz * isg * 0.08
				az += ux * isg * 0.08

		if has_wv:
			for w: Vector4 in wv:
				var kx := x - w.x
				var ky := y - w.y
				var kz := z - w.z
				var kd := sqrt(kx * kx + ky * ky + kz * kz) + 0.01
				var band := kd - w.w
				if band > -6.0 and band < 6.0:
					var push := (1.0 - absf(band) / 6.0) * 9.0 / kd
					ax += kx * push; ay += ky * push * 0.5; az += kz * push

		var jr := (jo + i * 3) & JMASK
		ax += ljt[jr] * jit
		ay += ljt[jr + 1] * jit * 0.5
		az += ljt[jr + 2] * jit

		var a2 := ax * ax + ay * ay + az * az
		var lim := amax * (2.5 if e2 < fr2 else 1.0)
		if a2 > lim * lim:
			var sc := lim / sqrt(a2)
			ax *= sc; ay *= sc; az *= sc
		ux += ax * dt
		uy += ay * dt
		uz += az * dt
		var s := sqrt(ux * ux + uy * uy + uz * uz) + 0.001
		var want := base * lspd[i]
		if e2 < fr2:
			want *= 1.35
		if near_c > 0.0:
			want = lerpf(want, csp * 0.98, near_c)
		var ns := s + (want - s) * ease_s
		var sr := ns / s
		ux *= sr; uy *= sr; uz *= sr
		# lean into turns
		var hl := sqrt(ux * ux + uz * uz) + 0.001
		var lat := (ax * -uz + az * ux) / hl
		var bk := lbank[i]
		bk += (clampf(lat * 0.045, -1.25, 1.25) - bk) * ease_b
		lbank[i] = bk
		x += ux * dt
		y = maxf(y + uy * dt, ground2)
		z += uz * dt
		lpx[i] = x; lpy[i] = y; lpz[i] = z
		lvx[i] = ux; lvy[i] = uy; lvz[i] = uz
		var b := i * 16
		lbuf[b + 3] = x; lbuf[b + 7] = y; lbuf[b + 11] = z
		lbuf[b + 12] = ux; lbuf[b + 13] = uy; lbuf[b + 14] = uz; lbuf[b + 15] = bk
		cxs += x; cys += y; czs += z
		acts += sqrt(a2)
		live += 1
		i += 1

	# clear only the cells we used
	var j := 0
	while j < tc:
		var c := ltouch[j]
		lcnt[c] = 0.0
		lsx[c] = 0.0; lsy[c] = 0.0; lsz[c] = 0.0
		lqx[c] = 0.0; lqy[c] = 0.0; lqz[c] = 0.0
		j += 1

	px = lpx; py = lpy; pz = lpz
	vx = lvx; vy = lvy; vz = lvz
	bank = lbank
	cnt = lcnt; sx = lsx; sy = lsy; sz = lsz; qx = lqx; qy = lqy; qz = lqz
	touched = ltouch
	landed = lland
	buf = lbuf
	landed_count = lc
	if live > 0:
		var nc := Vector3(cxs, cys, czs) / live
		center = center.lerp(nc, minf(dt * 2.0, 1.0))
		activity = lerpf(activity, acts / live / amax, minf(dt * 3.0, 1.0))
	RenderingServer.multimesh_set_buffer(mm.get_rid(), buf)


func _update_target(dt: float) -> void:
	mood_t -= dt
	if mood_t <= 0.0:
		mood = rng.randi_range(0, 4)
		mood_t = rng.randf_range(9.0, 18.0) * lerpf(1.3, 0.6, restless)
		match mood:
			0:
				swirl_goal = 0.0; lag_goal = 0.15
			1:
				swirl_goal = rng.randf_range(5.0, 9.0); lag_goal = 0.35
			2:
				swirl_goal = -rng.randf_range(5.0, 9.0); lag_goal = 0.35
			3:
				swirl_goal = rng.randf_range(-2.0, 2.0); lag_goal = rng.randf_range(0.9, 1.4)
			4:
				swirl_goal = rng.randf_range(-6.0, 6.0); lag_goal = rng.randf_range(0.6, 0.9)
	swirl = lerpf(swirl, swirl_goal, minf(dt * 0.6, 1.0))
	lag = lerpf(lag, lag_goal if not roosting else 0.2, minf(dt * 0.25, 1.0))
	var sp := lerpf(0.10, 0.2, restless)
	path_phase += Vector3(0.83, 0.61, 1.0) * dt * sp
	var home := Vector3(HOME.x, lift, HOME.z) + Vector3.UP * roost_c.y
	home += follow
	if roosting:
		home = roost_c + Vector3(0, 34.0 - roost_prog * 14.0, 0)
	var reach := 70.0 * roam if not roosting else 28.0
	for k in NB:
		var ph := path_phase - Vector3.ONE * (lag * k / (NB - 1.0))
		var goal := home + Vector3(
			sin(ph.x) * reach + sin(ph.z * 2.3) * reach * 0.35,
			sin(ph.y * 1.7) * 12.0 + sin(ph.x * 3.1) * 5.0,
			sin(ph.y + 0.9) * reach * 0.8 + cos(ph.x * 1.9) * reach * 0.3)
		var f := minf(dt * 0.8, 1.0)
		btx[k] = lerpf(btx[k], goal.x, f)
		bty[k] = lerpf(bty[k], goal.y, f)
		btz[k] = lerpf(btz[k], goal.z, f)
	target = Vector3(btx[0], bty[0], btz[0])
	# spontaneous turns at the edge of the flock
	imp_t -= dt
	imp_next -= dt
	if imp_next <= 0.0 and n > 0:
		imp_next = rng.randf_range(2.0, 6.0) * lerpf(1.6, 0.6, restless)
		var j := rng.randi_range(0, n - 1)
		if landed[j] == 0:
			imp_pos = Vector3(px[j], py[j], pz[j])
			imp_t = 0.7
			imp_sign = 1.0 if rng.randf() < 0.5 else -1.0


func _write_all() -> void:
	for i in MAXN:
		var b := i * 16
		buf[b + 3] = px[i]; buf[b + 7] = py[i]; buf[b + 11] = pz[i]
		buf[b + 12] = vx[i]; buf[b + 13] = vy[i]; buf[b + 14] = vz[i]; buf[b + 15] = 0.0
		if i == ctrl:
			buf[b + 12] = 0.0; buf[b + 13] = 0.0; buf[b + 14] = 0.0
	RenderingServer.multimesh_set_buffer(mm.get_rid(), buf)
