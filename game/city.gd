extends RefCounted
## One seeded skyline mesh shared by the city and its river reflection.

const GROVE := Vector3(73, 21, -31)
const TOWER := Vector3(-87, 0, -201)
const PERCH := TOWER + Vector3(0, 61, 0)
const STONE := Color(0.50, 0.38, 0.26)
const TRIM := Color(0.72, 0.59, 0.42)
const BRONZE := Color(0.105, 0.16, 0.145)
const BARK := Color(0.10, 0.055, 0.035)
enum { PLAIN, WALL, TILE, MASONRY, LAMP, COPPER }
var rng := RandomNumberGenerator.new()
var st := SurfaceTool.new()
# what a bird you fly cannot pass through: boxes [min x, min z, max x, max z, top, roof inset, height]
# and rounds [x, z, radius, top]
var boxes := []
var rounds := []


# Clockwise corners. UV counts bays and floors, UV2 identifies finish and facade.
func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, finish := PLAIN, span := Vector2.ONE) -> void:
	st.set_color(col)
	st.set_uv2(Vector2(finish, rng.randf() * 90.0))
	st.set_normal((d - a).cross(b - a).normalized())
	st.set_uv(Vector2.ZERO)
	st.add_vertex(a)
	st.set_uv(Vector2(0, span.y))
	st.add_vertex(b)
	st.set_uv(span)
	st.add_vertex(c)
	st.add_vertex(c)
	st.set_uv(Vector2(span.x, 0))
	st.add_vertex(d)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(a)


# A box, hipped roof or pyramid, anchored at the base.
func _block(p: Vector3, size: Vector3, col: Color, finish := PLAIN, inset := 0.0) -> void:
	var h := Vector3.UP * size.y
	var x := Vector3.RIGHT * size.x * 0.5
	var z := Vector3.BACK * size.z * 0.5
	var tx := Vector3.RIGHT * maxf(x.x - inset, 0.01)
	var tz := Vector3.BACK * maxf(z.z - inset, 0.01)
	boxes.append([p.x - x.x, p.z - z.z, p.x + x.x, p.z + z.z, p.y + size.y, inset, size.y])
	var bays := Vector2(maxf(1, roundf(size.x / 3.2)), maxf(1, roundf(size.y / 3.5)))
	var ends := Vector2(maxf(1, roundf(size.z / 3.2)), bays.y)
	for sign_ in [-1.0, 1.0]:
		var a := x * float(sign_)
		var b := z * float(sign_)
		var u := tx * float(sign_)
		var v := tz * float(sign_)
		_face(p+b-a, p+h+v-u, p+h+v+u, p+b+a, col, finish, bays)
		_face(p+a+b, p+h+u+v, p+h+u-v, p+a-b, col, finish, ends)
	_face(p+h-tx+tz, p+h-tx-tz, p+h+tx-tz, p+h+tx+tz, col, PLAIN if finish == WALL else finish)


func _rad(a: float) -> Vector3:
	return Vector3(sin(a), 0, cos(a))


func _ring(p: Vector3, q: Vector3, r: float, top: float, col: Color, n := 12, finish := PLAIN) -> void:
	rounds.append([(p.x + q.x) * 0.5, (p.z + q.z) * 0.5, maxf(r, top) + Vector2(q.x - p.x, q.z - p.z).length() * 0.5, maxf(p.y, q.y)])
	for i in n:
		var u := _rad(TAU * i / n)
		var v := _rad(TAU * (i + 1) / n)
		_face(p + u*r, q + u*top, q + v*top, p + v*r, col, finish)


func _dome(p: Vector3, r: float) -> void:
	var drum := p + Vector3.UP * r * 1.24
	_ring(p, drum, r, r, STONE, 24, MASONRY)
	var spring := drum + Vector3.UP * r * 0.52
	_ring(drum, spring, r * 0.91, r * 0.91, TRIM, 24, WALL)
	for level: Vector3 in [drum, spring]:
		_ring(level, level + Vector3.UP, r * 1.04, r * 1.04, TRIM, 24)
	for i in 12:
		var offset := _rad(TAU * i / 12) * r * 0.91
		_ring(drum + offset, spring + offset, 0.62, 0.52, TRIM, 6)
	var a := spring + Vector3.UP
	var radius := r
	for j in range(1, 10):
		var angle := j * 1.43 / 9.0
		var b := spring + Vector3.UP * (1 + sin(angle) * r * 1.21)
		var width := r * cos(angle)
		_ring(a, b, radius, width, BRONZE, 36, COPPER)
		for i in 12:
			var dir := _rad(TAU * i / 12)
			_ring(a + dir*radius, b + dir*width, 0.18, 0.18, STONE, 4)
		a = b
		radius = width
	_ring(a, a + Vector3.UP*5, 2.4, 2.4, TRIM, 8, WALL)
	_ring(a + Vector3.UP*5, a + Vector3.UP*8, 3.0, 0.1, BRONZE, 12, COPPER)
	_block(a + Vector3.UP*8, Vector3(0.35, 3, 0.35), TRIM)
	_block(a + Vector3.UP*10, Vector3(2, 0.3, 0.3), TRIM)


func _tower(p: Vector3, h: float) -> void:
	var base := p + Vector3.UP * (h - 19)
	_block(p, Vector3(10,h-19,10), Color(0.40,0.19,0.085), MASONRY)
	for i in 4:
		_block(p + Vector3.UP*(h-19)*i/4.0, Vector3(10.5,0.65,10.5), STONE)
	for tier in 2:
		_block(base, Vector3(11,0.8,11), TRIM)
		for i in 4:
			var pos := base + _rad(PI*0.25 + PI*0.5*i) * 5.8
			_block(pos, Vector3(1.6,6,1.6), STONE)
		_ring(base + Vector3.UP, base + Vector3.UP*4, 2, 1, BRONZE, 10, COPPER)
		base += Vector3.UP*6
	_block(base, Vector3(11.6,0.8,11.6), TRIM)
	_block(base + Vector3.UP*0.8, Vector3(12,6.2,12), Color(0.45,0.105,0.04), TILE, 6)


func _pine(p: Vector3, height: float) -> void:
	var fork := p + Vector3.UP * height * 0.56
	_ring(p, fork, 0.62, 0.34, BARK, 7)
	for i in 7:
		var dir := _rad(i*2.4) * height * 0.28
		var crown := p + dir + Vector3.UP * (height + rng.randf_range(-1.2, 0.6))
		var elbow := fork + dir * 0.7 + Vector3.UP * 2.5
		_ring(fork, elbow, 0.31, 0.2, BARK, 5)
		_ring(elbow, crown, 0.2, 0.09, BARK, 5)
		var green := Color(0.036,0.075,0.044) * rng.randf_range(0.6,1.35)
		var r := height * rng.randf_range(0.22,0.32)
		_ring(crown - Vector3.UP*2.7, crown, 0.1, r, green, 8)
		_ring(crown, crown + Vector3.UP*1.9, r, r*0.68, green, 8)
		_ring(crown + Vector3.UP*1.9, crown + Vector3.UP*2.5, r*0.68, 0.0, green, 8)


func _bridge(z: float) -> void:
	# Masonry spandrels and projecting voussoirs over three open arches.
	for i in 4:
		var pier := Vector3(i*28-42,0,z)
		_block(pier, Vector3(4,9,10), STONE, MASONRY)
		for side: int in [-1,1]:
			var foot := pier + Vector3.BACK * side * 5
			_ring(foot, foot + Vector3.UP*5, 2.1, 1.7, STONE, 8, MASONRY)
			_block(foot + Vector3.UP*10, Vector3(0.3,2.7,0.3), BRONZE)
			_block(foot + Vector3.UP*12.7, Vector3(0.65,0.95,0.65), TRIM, LAMP)
			_block(foot + Vector3.UP*13.65, Vector3(0.9,0.5,0.9), BRONZE, PLAIN, 0.45)
	for sign_: int in [-1, 1]:
		# Stairs from deck level down to the river walk.
		for j in 16:
			_block(Vector3(sign_ * (47.25 + j * 0.5),4,z), Vector3(0.5,6.0-j*0.375,10), STONE)
	for i in 3:
		var center := Vector3(i*28-28,1,z)
		var depth := Vector3.BACK*5
		for j in 20:
			var t := PI*j/20
			var u := PI*(j+1)/20
			var a := Vector3(cos(t)*12,sin(t)*6.5,0)
			var b := Vector3(cos(u)*12,sin(u)*6.5,0)
			_face(center+a-depth, center+a+depth, center+b+depth, center+b-depth, STONE.darkened(0.45))
			for side: int in [-1,1]:
				var c := center + depth*side
				var left := b if side == 1 else a
				var right := a if side == 1 else b
				_face(c+left, c+Vector3(left.x,8,0), c+Vector3(right.x,8,0), c+right, STONE, MASONRY)
				c.z += side*0.08
				_face(c+left,c+left*1.09,c+right*1.09,c+right,TRIM.darkened(0.12*(j%2)))
	_block(Vector3(0,9,z), Vector3(94,1,10.6), TRIM)
	for side: int in [-1,1]:
		_block(Vector3(0,10,z+side*4.9), Vector3(94,1,0.65), STONE, MASONRY)
		_block(Vector3(0,11,z+side*4.9), Vector3(94,0.18,0.8), TRIM)


func _house(p: Vector3, far: bool) -> void:
	var w := rng.randf_range(14,19)
	var d := rng.randf_range(14,19)
	var h := rng.randi_range(2,5) * 3.4
	var plaster := Color(0.85,0.64,0.39).lerp(Color(0.42,0.22,0.14), rng.randf())
	_block(p, Vector3(w,h,d), plaster, WALL)
	var eaves := p + Vector3.UP*h
	var tile := Color(0.55,0.125,0.045).lerp(Color(0.26,0.055,0.02),rng.randf())
	_block(eaves, Vector3(w+1,3,d+1), tile, TILE, minf(w,d)*0.49)
	if not far:
		_block(eaves - Vector3.UP*0.45, Vector3(w+0.6,0.45,d+0.6), TRIM)
		var chimney := eaves + Vector3(w*0.25,0,d*0.27)
		_block(chimney, Vector3(1.1,3.6,1.1), STONE)
		_block(chimney + Vector3.UP*3.6, Vector3(1.5,0.4,1.5), tile)


func build() -> ArrayMesh:
	rng.seed = 7318
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1,1]:
		# the banks reach the edge of the water, so flying high never shows where the town stops
		_block(Vector3(side*1071,0,0),Vector3(2058,4,4200),STONE,MASONRY)
		_block(Vector3(side*43,4,0),Vector3(2.4,0.6,4200),TRIM)
		for row in 19:
			for j in range(-21,22):
				var p := Vector3(side*(64+row*21),4,j*21+rng.randf_range(-1,1))
				if p.distance_to(GROVE) < 43 or (row == 0 and absi(j) in [0,4,11]):
					continue
				if p.length() > 230:
					p.y += (p.length()-230)*0.045
					_block(Vector3(p.x,4,p.z),Vector3(20,p.y-4,20),STONE)
				_house(p, p.length() > 250)
		for j in range(-13,14):
			if absi(j) not in [5,14]:
				_pine(Vector3(50*side,4,j*17),rng.randf_range(10,17))
	for i in 16:
		var root := GROVE + _rad(2.4*i) * sqrt(i) * 6.0
		_pine(Vector3(root.x,4,root.z), rng.randf_range(16,19))
	for z in [-240,-84,84,240]:
		_bridge(z)
	for p: Vector3 in [Vector3(69,0,-221),Vector3(-215,0,-78),Vector3(205,0,137),Vector3(-122,0,211)]:
		_dome(p, rng.randf_range(18,24))
	_tower(TOWER, 61)
	_tower(Vector3(172,0,-150), 48)
	_tower(Vector3(-202,0,106), 52)
	_tower(Vector3(86,0,246), 64)
	return st.commit()
