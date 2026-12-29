extends RefCounted
## A plain carpenter's kit for the film set: boards, beams, flats and hoops, and an alphabet drawn with
## a few straight strokes. Every point knows which piece of the set it belongs to (its cell), so the
## shader can look up when that piece caught fire, and which moving part it hangs on.
##
## UV: material, one extra number. UV2: a pattern in metres. CUSTOM0: cell, mover, a number of its own,
## and how far it sinks when it has burned out.

# materials for lot_set.gdshader
enum { PAINT, PLANK, CANVAS, CARD, BEAM, METAL, NEON, WINDOW, LEAF, FILM, STONE, PAPER, BULB, SAND, RUBBER }

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var u1 := PackedVector2Array()
var u2 := PackedVector2Array()
var own := PackedFloat32Array()
var idx := PackedInt32Array()

var xf := Transform3D.IDENTITY
var col := Color.WHITE
var mat := PAINT
var extra := 0.0
var cell := 0
var mover := 0
var number := 0.0
var sink := 0.0
var fire: RefCounted  # keeps the cells; each point makes its cell a little bigger
var lo := Vector3.INF
var hi := -Vector3.INF
var shines := []  # neon and lit windows: [place, colour, cell, how bright], for the light map


func paint(color: Color, material := PAINT, ex := 0.0) -> void:
	col = color
	mat = material
	extra = ex


# From here on, everything belongs to a new cell of this kind. Gives its number.
func piece(kind: int, share := 1.0) -> int:
	cell = fire.add(kind, mover, share)
	return cell


func inert() -> void:
	cell = 0


func point(p: Vector3, nn: Vector3, uv := Vector2.ZERO) -> int:
	var w := xf * p
	v.append(w)
	n.append((xf.basis * nn).normalized())
	c.append(col)
	u1.append(Vector2(mat, extra))
	u2.append(uv)
	own.append(cell)
	own.append(mover)
	own.append(number)
	own.append(sink)
	lo = lo.min(w)
	hi = hi.max(w)
	if cell > 0:
		fire.stretch(cell, w)
	return v.size() - 1


# Four corners in order round the edge, seen from the side the normal points to.
func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, size := Vector2.ONE, at := Vector2.ZERO) -> void:
	var nn := (b - a).cross(e - a).normalized()
	var k := point(a, nn, at)
	point(b, nn, at + Vector2(size.x, 0))
	point(d, nn, at + size)
	point(e, nn, at + Vector2(0, size.y))
	for i: int in ([0, 2, 1, 0, 3, 2] if xf.basis.determinant() > 0.0 else [0, 1, 2, 0, 2, 3]):
		idx.append(k + i)


# A box, centred at c0, with sharp edges. sides: which faces to make, as bits +x -x +y -y +z -z.
func box(c0: Vector3, size: Vector3, sides := 0b110111) -> void:
	var h := size * 0.5
	for axis in 3:
		for s in 2:
			if not (sides >> (axis * 2 + s)) & 1:
				continue
			var u := Vector3.ZERO
			var w := Vector3.ZERO
			var o := Vector3.ZERO
			o[axis] = h[axis] * (1.0 if s == 0 else -1.0)
			var ua := 2 if axis == 0 else 0
			var wa := 2 if axis == 1 else 1
			u[ua] = h[ua]
			w[wa] = h[wa]
			if u.cross(w).dot(o) < 0.0:
				u = -u
			# long boards show their grain along their length
			var uv := Vector2(size[ua], size[wa])
			quad(c0 + o - u - w, c0 + o + u - w, c0 + o + u + w, c0 + o - u + w, uv, Vector2(c0[ua] - h[ua], c0[wa] - h[wa]))


# A square beam from a to b.
func beam(a: Vector3, b: Vector3, w: float, h := 0.0) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	var keep := xf
	xf = keep * Transform3D(Basis.looking_at(d.normalized(), up), (a + b) * 0.5)
	box(Vector3.ZERO, Vector3(w, h if h > 0.0 else w, d.length()), 0b001111)
	xf = keep


# A round bar along a path, no caps.
func tube(path: Array, r: float, seg := 6, r2 := -1.0) -> void:
	var first := v.size()
	var k := path.size()
	var side := Vector3.ZERO
	var run := 0.0
	for i in k:
		var t: Vector3 = (path[mini(i + 1, k - 1)] - path[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - t * side.dot(t)).normalized()
		var up := t.cross(side)
		if i > 0:
			run += (path[i] as Vector3).distance_to(path[i - 1])
		var rr := r if r2 < 0.0 else lerpf(r, r2, float(i) / (k - 1))
		for j in seg + 1:
			var a := TAU * j / seg
			var d := side * cos(a) + up * sin(a)
			point(path[i] + d * rr, d, Vector2(run, a * rr))
	_weave(first, k, seg + 1)


func _weave(first: int, rows: int, cols: int) -> void:
	for j in rows - 1:
		for i in cols - 1:
			var a := first + j * cols + i
			_tri(a, a + 1, a + cols)
			_tri(a + 1, a + cols + 1, a + cols)


func _tri(a: int, b: int, d: int) -> void:
	var x := (v[b] - v[a]).cross(v[d] - v[a])
	if x.length_squared() < 1e-12:
		return
	idx.append(a)
	if x.dot(n[a] + n[b] + n[d]) > 0.0:
		idx.append(d)
		idx.append(b)
	else:
		idx.append(b)
		idx.append(d)


# Turned round the upright axis: Vector2(radius, height) from bottom to top.
func lathe(profile: Array, seg := 12) -> void:
	var first := v.size()
	var k := profile.size()
	for i in k:
		var a: Vector2 = profile[maxi(i - 1, 0)]
		var b: Vector2 = profile[mini(i + 1, k - 1)]
		var d := (b - a).normalized()
		for j in seg + 1:
			var th := TAU * j / seg
			var out := Vector3(cos(th), 0, sin(th))
			point(out * float(profile[i].x) + Vector3.UP * float(profile[i].y), out * d.y - Vector3.UP * d.x, Vector2(th * maxf(profile[i].x, 0.3), profile[i].y))
	_weave(first, k, seg + 1)


# A ring lying round the z axis. fn(angle) may change the colour as it goes round.
func ring(big: float, small: float, seg := 24, round_ := 10, squash := 1.0) -> void:
	var first := v.size()
	for i in seg + 1:
		var a := TAU * i / seg
		var out := Vector3(cos(a), sin(a), 0)
		for j in round_ + 1:
			var b := TAU * j / round_
			var nn := out * cos(b) + Vector3.BACK * sin(b)
			point(out * (big + small * cos(b)) + Vector3.BACK * small * sin(b) * squash, nn, Vector2(a * big, b * small))
	_weave(first, seg + 1, round_ + 1)


# A flat disc facing +z, both sides. from..to in turns.
func disc(r: float, seg := 20, z := 0.0, both := true) -> void:
	for s in (2 if both else 1):
		var nn := Vector3.BACK if s == 0 else Vector3.FORWARD
		var k := point(Vector3(0, 0, z), nn, Vector2.ZERO)
		for i in seg + 1:
			var a := TAU * i / seg
			var p := Vector3(cos(a) * r, sin(a) * r, z)
			point(p, nn, Vector2(p.x, p.y))
		for i in seg:
			_tri(k, k + 1 + i, k + 2 + i)


# A flat of cloth, card or boards, w wide and h tall, standing on y = 0 and looking along +z. It is
# cut in cells, so the fire has to walk across it. holes: Rect2 that stay open.
func flat(w: float, h: float, nx: int, ny: int, kind: int, color: Color, material: int, share := 1.0, ex := 0.0, back := true, y0 := 0.0) -> Array[int]:
	var made: Array[int] = []
	var cw := w / nx
	var ch := h / ny
	for j in ny:
		for i in nx:
			made.append(piece(kind, share))
			paint(color, material, ex)
			var x0 := -w * 0.5 + i * cw
			var y := y0 + j * ch
			quad(Vector3(x0, y, 0), Vector3(x0 + cw, y, 0), Vector3(x0 + cw, y + ch, 0), Vector3(x0, y + ch, 0), Vector2(cw, ch), Vector2(x0, y))
			if back:
				paint(BARE, PLANK if material == PLANK or material == PAINT else material, 0.0)
				quad(Vector3(x0 + cw, y, -0.12), Vector3(x0, y, -0.12), Vector3(x0, y + ch, -0.12), Vector3(x0 + cw, y + ch, -0.12), Vector2(cw, ch), Vector2(x0, y))
	return made


const BARE := Color(0.62, 0.48, 0.33)

# ---------------------------------------------------------------- letters

# Each letter stands on a field 4 wide and 6 tall. Every stroke is a row of points.
const ABC := {
	"A": ["00 26 40", "12 32"], "B": ["00 06 36 45 44 33 03", "33 42 41 30 00"], "C": ["45 36 16 05 01 10 30 41"],
	"D": ["00 06 26 44 42 20 00"], "E": ["40 00 06 46", "03 33"], "F": ["00 06 46", "03 33"], "G": ["45 36 16 05 01 10 30 41 43 23"],
	"H": ["00 06", "40 46", "03 43"], "I": ["20 26"], "J": ["46 41 30 10 01"], "K": ["00 06", "46 03 40"], "L": ["06 00 40"],
	"M": ["00 06 23 46 40"], "N": ["00 06 40 46"], "O": ["10 01 05 16 36 45 41 30 10"], "P": ["00 06 36 45 44 33 03"],
	"Q": ["10 01 05 16 36 45 41 30 10", "22 40"], "R": ["00 06 36 45 44 33 03", "23 40"], "S": ["45 36 16 05 04 13 33 42 41 30 10 01"],
	"T": ["20 26", "06 46"], "U": ["06 01 10 30 41 46"], "V": ["06 20 46"], "W": ["06 10 23 30 46"], "X": ["00 46", "06 40"],
	"Y": ["06 23 46", "23 20"], "Z": ["06 46 00 40"], "0": ["10 01 05 16 36 45 41 30 10"], "1": ["15 26 20"], "2": ["05 16 36 45 44 00 40"],
	"3": ["05 16 36 45 44 33 13", "33 42 41 30 10 01"], "7": ["06 46 10"], "9": ["01 10 30 41 45 36 16 05 04 13 33 44"], "8": ["13 04 05 16 36 45 44 33 13 02 01 10 30 41 42 33"],
	"-": ["13 33"], "!": ["26 22", "21 20"], ":": ["24 25", "21 22"], "&": ["40 05 16 25 24 02 01 10 20 42"],
}


# The strokes of a letter, in metres, with its bottom left corner at nought.
static func strokes(letter: String, tall: float) -> Array:
	var out := []
	var k := tall / 6.0
	for line: String in ABC.get(letter, []):
		var pts := []
		for q in line.split(" "):
			pts.append(Vector3(int(q[0]) * k, int(q[1]) * k, 0))
		out.append(pts)
	return out


static func width(words: String, tall: float) -> float:
	return (words.length() * 5.4 - 1.4) * tall / 6.0


# Glass tubes, or flat painted strokes with boards = true. Centred, standing on y.
func words(text: String, at: Vector3, tall: float, thick: float, boards := false) -> void:
	var x := at.x - width(text, tall) * 0.5
	for ch in text:
		for line: Array in strokes(ch, tall):
			var path := []
			for p: Vector3 in line:
				path.append(p + Vector3(x, at.y, at.z))
			if boards:
				for i in path.size() - 1:
					var d: Vector3 = (path[i + 1] - path[i]).normalized() * thick * 0.35
					var s := Vector3(-d.y, d.x, 0).normalized() * thick * 0.5
					quad(path[i] - d - s, path[i + 1] + d - s, path[i + 1] + d + s, path[i] - d + s)
			else:
				tube(path, thick, 5)
		x += 5.4 * tall / 6.0
	if not boards:
		shine(at + Vector3(0, tall * 0.5, 0.6), 0.10 * width(text, tall) * tall / 6.0)


func shine(at: Vector3, bright: float) -> void:
	shines.append([xf * at, col, cell, bright])


func mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u1
	a[Mesh.ARRAY_TEX_UV2] = u2
	a[Mesh.ARRAY_CUSTOM0] = own
	a[Mesh.ARRAY_INDEX] = idx
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return made


func clear() -> void:
	v = PackedVector3Array(); n = PackedVector3Array(); c = PackedColorArray()
	u1 = PackedVector2Array(); u2 = PackedVector2Array(); own = PackedFloat32Array(); idx = PackedInt32Array()
	lo = Vector3.INF
	hi = -Vector3.INF
