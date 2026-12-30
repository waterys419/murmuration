extends RefCounted
## The fire on the film set. The set is cut in a few thousand pieces, the cells. Each cell keeps the
## moment it caught fire, and everything you see (scorch, flames, smoke, sparks, what falls and what
## rolls) is worked out from that moment and from the clock of the night.
## Nothing of the set itself is ever changed. So the Phoenix can mend it piece by piece: a cell that is
## mended forgets that it ever burned, and what fell goes back the way it came. When she is done, every
## number is again what it was before the first spark, exactly.

enum { PAPER, CANVAS, CARD, WOOD, PALM, COLOUR, FILM, POWDER, TUFT }
enum { WHOLE, BURNING, ASHES, WET, MENDING }

const NEVER := 1.0e6
# how long it burns, how much heat it takes to catch, how fast the fire walks across it (m/s),
# how much heat it gives, how far that reaches (m), how much smoke, how tall the flames are (m)
const KINDS := {
	PAPER: [1.5, 0.12, 7.5, 1.5, 3.4, 0.25, 2.2],
	CANVAS: [2.8, 0.26, 5.0, 1.5, 4.4, 0.5, 3.4],
	CARD: [8.0, 0.7, 1.7, 1.15, 4.4, 0.9, 2.3],
	WOOD: [24.0, 1.35, 0.95, 1.0, 4.8, 1.0, 3.0],
	PALM: [12.0, 0.75, 4.5, 1.3, 5.2, 0.7, 4.0],
	COLOUR: [10.0, 0.6, 3.0, 1.4, 5.0, 0.8, 3.6],
	FILM: [1.9, 0.02, 30.0, 1.4, 2.6, 0.2, 1.7],
	POWDER: [15.0, 0.3, 3.0, 1.4, 5.0, 0.6, 3.6],
	TUFT: [4.0, 0.3, 3.0, 0.8, 2.8, 0.2, 0.9],
}
const HOLD := 11.0  # metres: how coarse the box of cells is that neighbours are looked for in
const WIDE := 64  # cells in one row of the texture
const ROOM := 16  # numbers for each cell in it
const MEND := 2.4  # seconds for the light to go over one piece; the same number stands in lot_state.gdshaderinc
const GREEN := 7.0  # and so long after it began, the last little leaf is gone

var count := 1  # cell nought never burns
var kind := PackedByteArray([0])
var mover := PackedInt32Array([0])
var share := PackedFloat32Array([0.0])  # how much of the city it is
var tint := PackedFloat32Array([0.0])  # a colour of its own for what burns: 0 for fire, 1 to 4 for paint
var lo := PackedVector3Array([Vector3.ZERO])
var hi := PackedVector3Array([Vector3.ZERO])
var mid := PackedVector3Array()
var size := PackedFloat32Array()
var life := PackedFloat32Array()  # from the first flame to the last, across the whole cell
var group := PackedInt32Array([0])  # which part of the set it belongs to
var group_now := 0
var tint_now := 0.0

var state := PackedByteArray()
var on := PackedFloat32Array()  # when it caught
var off := PackedFloat32Array()  # when water put it out
var lit := PackedVector3Array()  # where on it the fire started
var walk := PackedFloat32Array()
var heat := PackedFloat32Array()
var heat_t := PackedFloat32Array()
var wet := PackedFloat32Array()  # until when it is too wet to burn
var seen := PackedFloat32Array()  # when it last warmed its neighbours

var near_at := PackedInt32Array()
var near := PackedInt32Array()
var near_k := PackedFloat32Array()
var near_d := PackedVector3Array()
var _boxes := {}

var now := 0.0
var live := PackedInt32Array()  # the cells that are burning
var _turn := 0
var ashes := 0.0  # how much has burned right down
var whole := 1.0
var part := 0.0  # 0 to 1: how much of the city has burned
var ever := 0  # how many cells have caught, for the tests
var asleep := false  # the Phoenix is here: nothing burns on and nothing catches
var mend_at := PackedFloat32Array()  # when the light began to mend it
var mend_from := PackedVector3Array()  # and where on it
var burned := PackedFloat32Array()  # how much of the city was gone with it when she came
var mending := PackedInt32Array()
var green := PackedInt32Array()  # whole again, but there are still leaves where the ashes were
var due: Array = []  # [time, Callable]: what is about to happen
var wind := Vector3.ZERO
var loud := 0.0  # how big the fire is altogether
var rng := RandomNumberGenerator.new()

var movers: Array = []
var data := PackedFloat32Array()
var tex: ImageTexture
var rows := 0
var move_data := PackedFloat32Array()
var move_tex: ImageTexture
var _dirty := true
var _moved := true
var caught: Array = []  # what has just caught, for the sounds and the sparks: [cell, place]
var caught_now: Array = []  # the same, for this one frame
var bursts: Array = []  # [time, place, colour, size, 1 for a round shell]


# ---------------------------------------------------------------- making it

func add(what: int, on_mover: int, how_much: float) -> int:
	kind.append(what)
	mover.append(on_mover)
	share.append(how_much)
	tint.append(tint_now)
	lo.append(Vector3.INF)
	hi.append(-Vector3.INF)
	group.append(group_now)
	count += 1
	return count - 1


func stretch(i: int, p: Vector3) -> void:
	lo[i] = lo[i].min(p)
	hi[i] = hi[i].max(p)


func add_mover(m: Mover) -> int:
	movers.append(m)
	m.id = movers.size()  # nought is what stands still
	return m.id


func finish() -> void:
	mid.resize(count); size.resize(count); life.resize(count)
	whole = 0.0
	for i in count:
		if i == 0 or not lo[i].is_finite():
			lo[i] = Vector3(0, -500, 0)
			hi[i] = Vector3(0, -500, 0)
			share[i] = 0.0
		mid[i] = (lo[i] + hi[i]) * 0.5
		var s := hi[i] - lo[i]
		size[i] = s.length()
		share[i] *= clampf(s.x * s.y + s.y * s.z + s.x * s.z, 1.0, 60.0)
		var k: Array = KINDS[kind[i]]
		life[i] = float(k[0]) + size[i] / float(k[2])
		whole += share[i]
		var b := _box(mid[i])
		if i > 0:
			if not _boxes.has(b):
				_boxes[b] = PackedInt32Array()
			_boxes[b].append(i)
	_find_neighbours()
	state.resize(count); on.resize(count); off.resize(count); lit.resize(count); walk.resize(count)
	heat.resize(count); heat_t.resize(count); wet.resize(count); seen.resize(count)
	mend_at.resize(count); mend_from.resize(count); burned.resize(count)
	rows = ceili(float(count) / WIDE)
	data.resize(rows * WIDE * ROOM)
	for i in count:
		var q := i * ROOM
		data[q + 2] = float(KINDS[kind[i]][0])
		data[q + 3] = kind[i]
		data[q + 8] = mover[i]
		data[q + 9] = tint[i]
		data[q + 10] = size[i]
		data[q + 11] = life[i]
	move_data.resize((movers.size() + 1) * 16)
	tex = ImageTexture.create_from_image(Image.create_from_data(WIDE * ROOM / 4, rows, false, Image.FORMAT_RGBAF, data.to_byte_array()))
	move_tex = ImageTexture.create_from_image(Image.create_from_data(4, movers.size() + 1, false, Image.FORMAT_RGBAF, move_data.to_byte_array()))
	_write_mover(0, Transform3D.IDENTITY)
	fresh()


func _box(p: Vector3) -> Vector3i:
	return Vector3i((p / HOLD).floor())


static func _gap(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3) -> float:
	var d := (a0 - b1).max(b0 - a1).max(Vector3.ZERO)
	return d.length()


func _find_neighbours() -> void:
	near_at.resize(count + 1)
	var sides: Array[Vector3i] = []
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				sides.append(Vector3i(x, y, z))
	for i in count:
		near_at[i] = near.size()
		if i == 0:
			continue
		var reach: float = KINDS[kind[i]][4]
		var b := _box(mid[i])
		var a0 := lo[i]
		var a1 := hi[i]
		var c0 := mid[i]
		var far := reach + size[i] * 0.5
		for s in sides:
			var list: PackedInt32Array = _boxes.get(b + s, PackedInt32Array())
			for j in list:
				if j == i:
					continue
				var d := mid[j] - c0
				var most := far + size[j] * 0.5
				if d.x > most or d.x < -most or d.z > most or d.z < -most or d.y > most or d.y < -most:
					continue
				var g := _gap(a0, a1, lo[j], hi[j])
				if g < reach:
					near.append(j)
					near_k.append((1.0 - g / reach) * clampf(1.0 + d.y * 0.12, 0.45, 1.8))
					near_d.append(d.normalized())
	near_at[count] = near.size()


# Everything as it was before the first spark.
func fresh() -> void:
	for i in count:
		mend_at[i] = NEVER
		mend_from[i] = Vector3.ZERO
		_new(i)
	for m: Mover in movers:
		_home(m)
	now = 0.0
	live = PackedInt32Array()
	ashes = 0.0
	part = 0.0
	ever = 0
	loud = 0.0
	asleep = false
	mending = PackedInt32Array()
	green = PackedInt32Array()
	due.clear()
	caught.clear()
	caught_now.clear()
	bursts.clear()
	rng.seed = 911
	push()


# One cell as good as new.
func _new(i: int) -> void:
	state[i] = WHOLE
	on[i] = NEVER
	off[i] = NEVER
	lit[i] = Vector3.ZERO
	walk[i] = 1.0
	heat[i] = 0.0
	heat_t[i] = 0.0
	wet[i] = -1.0
	seen[i] = 0.0
	burned[i] = 0.0
	_write(i)


func _home(m: Mover) -> void:
	m.at = NEVER
	m.back = NEVER
	m.asked = false
	m.moved = false
	m.settled = false
	_write_mover(m.id, Transform3D.IDENTITY)


func _write(i: int) -> void:
	var q := i * ROOM
	data[q] = on[i]
	data[q + 1] = off[i]
	data[q + 4] = lit[i].x
	data[q + 5] = lit[i].y
	data[q + 6] = lit[i].z
	data[q + 7] = walk[i]
	data[q + 12] = mend_from[i].x
	data[q + 13] = mend_from[i].y
	data[q + 14] = mend_from[i].z
	data[q + 15] = mend_at[i]
	_dirty = true


func _write_mover(i: int, t: Transform3D) -> void:
	var q := i * 16
	var b := t.basis
	var o := t.origin
	for k in 3:
		move_data[q + k * 4] = b.x[k]
		move_data[q + k * 4 + 1] = b.y[k]
		move_data[q + k * 4 + 2] = b.z[k]
		move_data[q + k * 4 + 3] = o[k]
	_moved = true


func push() -> void:
	if _dirty:
		tex.update(Image.create_from_data(WIDE * ROOM / 4, rows, false, Image.FORMAT_RGBAF, data.to_byte_array()))
		_dirty = false
	if _moved:
		move_tex.update(Image.create_from_data(4, movers.size() + 1, false, Image.FORMAT_RGBAF, move_data.to_byte_array()))
		_moved = false


# ---------------------------------------------------------------- burning

# from: where the flame came from. The fire walks across the cell from the point nearest to it.
func light(i: int, from: Vector3) -> bool:
	if i <= 0 or asleep or state[i] == BURNING or state[i] == ASHES or state[i] == MENDING or wet[i] > now:
		return false
	if state[i] == WET:
		# it carries on where the water stopped it
		on[i] = now - (off[i] - on[i])
	else:
		on[i] = now
		lit[i] = from.clamp(lo[i], hi[i])
		walk[i] = float(KINDS[kind[i]][2])
		ever += 1
	off[i] = NEVER
	state[i] = BURNING
	seen[i] = now
	live.append(i)
	_write(i)
	caught.append(i)
	return true


func quench(i: int, seconds: float) -> bool:
	if i <= 0 or asleep:
		return false
	wet[i] = maxf(wet[i], now + seconds)
	heat[i] = 0.0
	if state[i] != BURNING:
		return false
	off[i] = now
	state[i] = WET
	var k := live.find(i)
	if k >= 0:
		live.remove_at(k)
	_write(i)
	return true


# How hard a burning cell burns just now, 0 to 1.
func power(i: int) -> float:
	var a := now - on[i]
	var l := life[i]
	return minf(a / minf(0.25 * l, 1.6) + 0.15, 1.0) * clampf((l - a) / (l * 0.4), 0.0, 1.0)


# Give some heat to a cell; when it has had enough, it catches.
func warm(i: int, much: float, from: Vector3) -> void:
	var s := state[i]
	if asleep or s == BURNING or s == ASHES or wet[i] > now:
		return
	heat[i] = maxf(heat[i] - (now - heat_t[i]) * 0.10, 0.0) + much
	heat_t[i] = now
	if heat[i] >= float(KINDS[kind[i]][1]):
		light(i, from)


# Where a cell is now: some of them have fallen over or are rolling down the street.
func place(i: int) -> Vector3:
	var m := mover[i]
	if m == 0 or movers[m - 1].at >= NEVER:
		return mid[i]
	return movers[m - 1].pose(movers[m - 1].age(now)) * mid[i]


# Every cell that has something within r of p.
func around(p: Vector3, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var a := _box(p - Vector3.ONE * (r + 4.0))
	var b := _box(p + Vector3.ONE * (r + 4.0))
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				for i in _boxes.get(Vector3i(x, y, z), PackedInt32Array()):
					var m := mover[i]
					if m > 0 and movers[m - 1].at < NEVER:
						continue
					if _gap(lo[i], hi[i], p, p) < r:
						out.append(i)
	for m: Mover in movers:
		if m.at < NEVER:
			var t := m.pose(m.age(now))
			for i in m.cells:
				if (t * mid[i]).distance_to(p) < r + size[i] * 0.4:
					out.append(i)
	return out


# Touch everything near p. Gives how many of them burn or could burn.
func touch(p: Vector3, r: float, much: float) -> int:
	var fuel := 0
	for i in around(p, r):
		if state[i] == ASHES:
			continue
		fuel += 1
		if state[i] != BURNING:
			warm(i, much, p)
	return fuel


# How hot the air is over a place: rising air for whoever flies there.
func updraft(p: Vector3) -> float:
	var sum := 0.0
	for i in live:
		var d := mid[i]
		var x := d.x - p.x
		var z := d.z - p.z
		var q := x * x + z * z
		if q < 700.0 and p.y > d.y - 4.0:
			sum += power(i) * minf(size[i], 7.0) / (1.0 + q * 0.012)
	return sum


# The clock goes on first, before anything else in a picture, so that whatever catches in this picture
# also belongs to it.
func tick(dt: float) -> void:
	now += dt


func step() -> void:
	# a part of the fire each time, so that a big one costs no more than a small one
	var k := live.size()
	var todo := mini(k, maxi(24, k / 7))
	for q in todo:
		if live.is_empty():
			break
		_turn = _turn + 1 if _turn + 1 < live.size() else 0
		_spread(live[_turn])
	while not due.is_empty() and due[0][0] <= now:
		var what: Array = due.pop_front()
		(what[1] as Callable).call()


func _spread(i: int) -> void:
	var pass_ := now - seen[i]
	seen[i] = now
	if now - on[i] >= life[i]:
		state[i] = ASHES
		ashes += share[i]
		live.remove_at(live.find(i))
		return
	if asleep:
		return  # it only glows to its end
	var gives := float(KINDS[kind[i]][3]) * power(i) * minf(pass_, 0.6)
	if gives <= 0.0:
		return
	var from := mid[i]
	if mover[i] > 0 and movers[mover[i] - 1].at < NEVER:
		return  # it is on its way somewhere: what it lands on is another matter
	var wx := wind.x * 0.13
	var wz := wind.z * 0.13
	for q in range(near_at[i], near_at[i + 1]):
		var j := near[q]
		var s := state[j]
		if s == BURNING or s == ASHES:
			continue
		var d := near_d[q]
		var k := near_k[q] * clampf(1.0 + d.x * wx + d.z * wz, 0.25, 2.6)
		warm(j, gives * k, from)


func later(seconds: float, what: Callable) -> void:
	var t := now + seconds
	var i := due.size()
	while i > 0 and due[i - 1][0] > t:
		i -= 1
	due.insert(i, [t, what])


func burst(p: Vector3, big: float, colour := 0.0, shell := 0.0) -> void:
	bursts.append([now, p, colour, big, shell])


# How much of the city has burned. The part of a burning cell that is already gone counts too.
func measure() -> void:
	var sum := ashes
	loud = 0.0
	for i in live:
		sum += share[i] * clampf((now - on[i]) / life[i], 0.0, 1.0)
		loud += power(i) * minf(size[i], 7.0)
	if asleep:
		loud = 0.0
	for i in mending:
		sum += burned[i] * (1.0 - mended(i))
	var now_ := clampf(sum / whole, 0.0, 1.0)
	part = minf(part, now_) if asleep and part > 0.0 else now_  # with her it only ever gets less


# ---------------------------------------------------------------- what falls, rolls and flies

# Set something going.
func go(m: Mover) -> void:
	if m.at < NEVER:
		return
	m.at = now


# A thing falls or lets go when enough of what holds it has burned.
func check_movers() -> void:
	for m: Mover in movers:
		if m.asked or m.legs.is_empty():
			continue
		var gone := 0.0
		for i in m.legs:
			if state[i] == ASHES:
				gone += 1.0
			elif state[i] == BURNING:
				gone += clampf((now - on[i]) / life[i], 0.0, 1.0)
			elif state[i] == WET:
				gone += clampf((off[i] - on[i]) / life[i], 0.0, 1.0)
		if gone >= m.need * m.legs.size():
			m.asked = true
			if m.start.is_valid():
				m.start.call(m)
			else:
				go(m)


func pose_movers() -> void:
	for m: Mover in movers:
		if m.back < NEVER and now - m.back >= m.back_long:
			_home(m)
		var a := m.age(now)
		if m.at >= NEVER:
			if m.moved:
				m.moved = false
				_write_mover(m.id, Transform3D.IDENTITY)
			continue
		if m.moved and a > m.long and m.settled and m.back >= NEVER:
			continue
		m.moved = true
		m.settled = a > m.long
		_write_mover(m.id, m.pose(minf(a, m.long)) if a > 0.0 else Transform3D.IDENTITY)


class Mover:
	enum { TOPPLE, ROLL, SWING, FLY }
	var id := 0
	var name := ""
	var how := TOPPLE
	var at := NEVER
	var asked := false
	var moved := false
	var settled := false
	var legs := PackedInt32Array()  # the cells that hold it
	var cells := PackedInt32Array()  # all its cells
	var need := 0.6
	var start := Callable()
	var long := 4.0  # seconds until it lies still
	# going home: when it began, how long it takes, and how far it had come
	var back := NEVER
	var back_long := 1.0
	var back_age := 0.0
	# falling over
	var pivot := Vector3.ZERO
	var dir := Vector3.FORWARD
	var most := PI * 0.5
	var time := 3.0
	var tall := 10.0
	var hook := 0.0  # the angle where it leans on the next one for a moment
	var slide := Vector3.ZERO  # and then it slides this far, falling on its face
	var slide_from := 0.0
	var slide_time := 2.4
	# rolling: where its middle is every tenth of a second, and which way it is heading
	var path := PackedVector3Array()
	var heading := PackedFloat32Array()
	var tilt := PackedFloat32Array()
	var round_ := 1.0
	var rest_yaw := 0.0
	# swinging about the pivot
	var axis := Vector3.RIGHT
	var wide := 0.5
	var rate := 2.0
	var lift := 0.0
	var tail := 1.0e9

	# How far along its way it is, in seconds since it let go. On the way home the same way backwards.
	func age(now: float) -> float:
		if at >= NEVER:
			return 0.0
		if back >= NEVER:
			return now - at
		var u := clampf((now - back) / back_long, 0.0, 1.0)
		return back_age * (1.0 - u * u * (3.0 - 2.0 * u))

	func angle(a: float) -> float:
		var u := a / time
		if u >= 1.0:
			var b := a - time
			return most * (1.0 - 0.045 * absf(sin(b * 6.0)) * exp(-b * 3.2))
		# it leans and groans, and then it comes down
		var x := 0.04 * smoothstep(0.0, 0.45, u) + 0.96 * pow(clampf((u - 0.3) / 0.7, 0.0, 1.0), 2.5)
		if hook > 0.0:
			var h := hook / most
			if x > h:
				x = h + (x - h) * lerpf(0.25, 1.0, (x - h) / (1.0 - h))
		return most * x

	func pose(a: float) -> Transform3D:
		if a <= 0.0:
			return Transform3D.IDENTITY
		match how:
			TOPPLE:
				var b := Basis(Vector3.UP.cross(dir).normalized(), angle(a))
				var t := Transform3D(b, pivot - b * pivot)
				if slide != Vector3.ZERO and a > slide_from:
					var u := clampf((a - slide_from) / slide_time, 0.0, 1.0)
					var face := Basis(Vector3.RIGHT, 1.12 * u * u)
					var foot := pivot + Vector3.DOWN * 0.9
					var go := slide * u * u * (3.0 - 2.0 * u)
					go.y = slide.y * u * u * (3.0 - 2.0 * u)
					t = Transform3D(face, foot - face * foot + go) * t
				return t
			ROLL, FLY:
				var f := minf(a * 10.0, path.size() - 1.001)
				var i := int(f)
				var u := f - i
				var p := path[i].lerp(path[i + 1], u)
				var yaw := lerp_angle(heading[i], heading[i + 1], u)
				var lean := lerpf(tilt[i], tilt[i + 1], u)
				var b := Basis(Vector3.UP, yaw - rest_yaw) * Basis(Vector3.RIGHT, lean)
				if how == ROLL:
					b = b * Basis(Vector3.BACK, -rolled[i] - (rolled[i + 1] - rolled[i]) * u)
				else:
					b = b * Basis(Vector3.UP, rolled[i] + (rolled[i + 1] - rolled[i]) * u)
				return Transform3D(b, p - b * pivot)
			SWING:
				var k := smoothstep(0.0, 1.4, a) * (1.0 - smoothstep(tail - 2.0, tail, a))
				var b := Basis(axis, (lift + sin(a * rate) * wide) * k)
				return Transform3D(b, pivot - b * pivot)
		return Transform3D.IDENTITY

	var rolled := PackedFloat32Array()  # how far round it has turned, in radians

	# When a falling thing reaches an angle.
	func when(angle_: float) -> float:
		return time * (0.3 + 0.7 * pow(clampf((angle_ / most - 0.04) / 0.96, 0.0, 1.0), 0.4))


# ---------------------------------------------------------------- the Phoenix mends it

# Every fire goes to sleep where it is. What burns still glows to its end, but nothing more catches,
# and nothing that was about to happen happens.
func sleep() -> void:
	asleep = true
	due.clear()


# Everything she still has to mend.
func hurt() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in range(1, count):
		if state[i] != WHOLE and state[i] != MENDING:
			out.append(i)
	return out


# The light reaches a cell: from where, and in how many seconds.
func mend(i: int, from: Vector3, wait := 0.0) -> bool:
	var s := state[i]
	if i <= 0 or s == WHOLE or s == MENDING:
		return false
	burned[i] = 0.0
	if s == ASHES:
		ashes -= share[i]
		burned[i] = share[i]
	elif s == BURNING:
		burned[i] = share[i] * clampf((now - on[i]) / life[i], 0.0, 1.0)
		live.remove_at(live.find(i))
	state[i] = MENDING
	var m := mover[i]
	if m > 0 and movers[m - 1].at < NEVER:
		from = movers[m - 1].pose(movers[m - 1].age(now)).affine_inverse() * from
	mend_from[i] = from.clamp(lo[i], hi[i])
	mend_at[i] = now + wait
	_write(i)
	mending.append(i)
	return true


# How far the light has gone over it, 0 to 1.
func mended(i: int) -> float:
	return smoothstep(0.0, 1.0, (now - mend_at[i]) / MEND) if state[i] == MENDING else float(state[i] == WHOLE)


# What fell goes home.
func call_home(m: Mover, seconds: float, wait := 0.0) -> bool:
	if m.at >= NEVER or m.back < NEVER:
		return false
	m.back_age = minf(now - m.at, m.long)
	m.back = now + wait
	m.back_long = seconds
	return true


func step_mending() -> void:
	var k := mending.size() - 1
	while k >= 0:
		var i := mending[k]
		if now >= mend_at[i] + MEND + size[i] * 0.10:
			_new(i)
			mending[k] = mending[-1]
			mending.resize(mending.size() - 1)
			green.append(i)
		k -= 1
	k = green.size() - 1
	while k >= 0:
		var i := green[k]
		if now >= mend_at[i] + GREEN:
			mend_at[i] = NEVER
			mend_from[i] = Vector3.ZERO
			_write(i)
			green[k] = green[-1]
			green.resize(green.size() - 1)
		k -= 1
	if live.is_empty() and mending.is_empty() and ashes < whole * 1.0e-6:
		ashes = 0.0  # what is left over from adding and taking away


# Is the whole city as it was?
func all_whole() -> bool:
	return live.is_empty() and mending.is_empty() and ashes == 0.0 and state.count(WHOLE) == count and movers.all(func(m: Mover) -> bool: return m.at >= NEVER)


# One long number for everything that can be seen of the set, so a test can compare two moments.
func print_of() -> int:
	return hash([data.to_byte_array(), move_data.to_byte_array(), state, roundf(ashes)])
