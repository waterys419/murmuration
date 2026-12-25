extends RefCounted
## Where the solid things are in each place, so a bird you fly slides over them instead of through.
## Land is read back from the same vertex grids the meshes were made from. Trees, houses,
## rocks and the cabin go into a coarse height grid made once, when the places are built.

const CELL := 2.0
const INV_CELL := 1.0 / CELL

# One polar surface: rows of rings (inner to outer), each ring seg + 1 points round the circle.
class Polar:
	var c := Vector2.ZERO
	var seg := 0
	var rows := 0
	var rad := PackedFloat32Array()  # rows * (seg + 1)
	var hgt := PackedFloat32Array()
	var lift := 0.0

	func _init(grid: Array, center := Vector2.ZERO, y_lift := 0.0) -> void:
		c = center
		lift = y_lift
		rows = grid.size()
		seg = (grid[0] as Array).size() - 1
		for row: Array in grid:
			for p in row:
				var v: Vector3 = p[0] if p is Array else p
				rad.append(Vector2(v.x - c.x, v.z - c.y).length())
				hgt.append(v.y)

	# Height of the surface at x, z, or -INF where it does not reach.
	func height(x: float, z: float) -> float:
		var dx := x - c.x
		var dz := z - c.y
		var r := sqrt(dx * dx + dz * dz)
		var th := fposmod(atan2(dz, dx), TAU)
		var fs := th / TAU * seg
		var si := mini(int(fs), seg - 1)
		var u := fs - si
		var w := seg + 1
		var r_lo := lerpf(rad[si], rad[si + 1], u)
		if r < r_lo:
			return -INF
		var ri := 0
		var r_hi := 0.0
		while ri < rows - 1:
			r_hi = lerpf(rad[(ri + 1) * w + si], rad[(ri + 1) * w + si + 1], u)
			if r <= r_hi:
				break
			r_lo = r_hi
			ri += 1
		if ri >= rows - 1:
			return -INF
		var v := (r - r_lo) / maxf(r_hi - r_lo, 0.001)
		var a := hgt[ri * w + si]
		var b := hgt[ri * w + si + 1]
		var cc := hgt[(ri + 1) * w + si]
		var d := hgt[(ri + 1) * w + si + 1]
		# the meshes split every quad along the same diagonal, from b to c
		if u + v <= 1.0:
			return a + (b - a) * u + (cc - a) * v + lift
		return d + (cc - d) * (1.0 - u) + (b - d) * (1.0 - v) + lift


var surfaces: Array[Polar] = []
var water := 0.0
var half := 0.0
var n := 0
var top := PackedFloat32Array()
var limit := 600.0  # how far out you may fly before you are turned back
var ceiling := 200.0


func _init(extent: float, fly_limit: float, fly_ceiling: float) -> void:
	half = extent
	limit = fly_limit
	ceiling = fly_ceiling
	n = int(extent * 2.0 * INV_CELL)
	top.resize(n * n)
	top.fill(-1000.0)


func add_surface(grid: Array, center := Vector2.ZERO, lift := 0.0) -> void:
	surfaces.append(Polar.new(grid, center, lift))


func _cells(lo: float, hi: float) -> Vector2i:
	return Vector2i(clampi(int(floorf((lo + half) * INV_CELL)), 0, n - 1), clampi(int(floorf((hi + half) * INV_CELL)), 0, n - 1))


# A solid box from the ground up to y, over the given corners. With an inset its top is a
# hipped roof: y along the ridge, falling by rise to the edges over the inset.
func add_box(min_x: float, min_z: float, max_x: float, max_z: float, y: float, inset := 0.0, rise := 0.0) -> void:
	if max_x < -half or min_x > half or max_z < -half or min_z > half:
		return
	var cx := _cells(min_x, max_x)
	var cz := _cells(min_z, max_z)
	for j in range(cz.x, cz.y + 1):
		var row := j * n
		var ez := 0.0
		if inset > 0.0:
			var wz := -half + (j + 0.5) * CELL
			ez = minf(wz - min_z, max_z - wz) + CELL * 0.5
		for i in range(cx.x, cx.y + 1):
			var h := y
			if inset > 0.0:
				var wx := -half + (i + 0.5) * CELL
				var edge := minf(minf(wx - min_x, max_x - wx) + CELL * 0.5, ez)
				h = y - rise * (1.0 - clampf(edge / inset, 0.0, 1.0))
			if top[row + i] < h:
				top[row + i] = h


# A round thing: flat on top, or a cone that is y at the middle and y - drop at its rim.
func add_round(x: float, z: float, r: float, y: float, drop := 0.0) -> void:
	if x + r < -half or x - r > half or z + r < -half or z - r > half:
		return
	var reach := r + CELL * 0.71
	var cx := _cells(x - reach, x + reach)
	var cz := _cells(z - reach, z + reach)
	for j in range(cz.x, cz.y + 1):
		var wz := -half + (j + 0.5) * CELL - z
		var row := j * n
		for i in range(cx.x, cx.y + 1):
			var wx := -half + (i + 0.5) * CELL - x
			var d := sqrt(wx * wx + wz * wz) - CELL * 0.71
			if d > r:
				continue
			var h := y - drop * maxf(d, 0.0) / r
			if top[row + i] < h:
				top[row + i] = h


# Any other solid shape: top_at(x, z) gives its height there, or -INF beside it.
func add_shape(x: float, z: float, r: float, top_at: Callable) -> void:
	var cx := _cells(x - r, x + r)
	var cz := _cells(z - r, z + r)
	for j in range(cz.x, cz.y + 1):
		for i in range(cx.x, cx.y + 1):
			var h: float = top_at.call(-half + (i + 0.5) * CELL, -half + (j + 0.5) * CELL)
			top[j * n + i] = maxf(top[j * n + i], h)


# The highest solid thing at x, z: land, things on it, or the water.
func height(x: float, z: float) -> float:
	var h := water
	for s in surfaces:
		h = maxf(h, s.height(x, z))
	var i := int(floorf((x + half) * INV_CELL))
	var j := int(floorf((z + half) * INV_CELL))
	if i >= 0 and j >= 0 and i < n and j < n:
		h = maxf(h, top[j * n + i])
	return h


# The collision cells deliberately overhang walls and roofs. Use the actual
# triangles for feet, including the marsh mesh's small lift above the water.
var landing_mesh: TriangleMesh
var landing_lift := 0.0
var perches: Array[Vector3] = []  # places made for landing on: roofs, lamps, boughs


func set_landing_mesh(mesh: ArrayMesh, lift := 0.0) -> void:
	landing_mesh = mesh.generate_triangle_mesh()
	landing_lift = lift


func support(at: Vector3) -> float:
	if not landing_mesh:
		return -INF
	var hit := landing_mesh.intersect_ray(Vector3(at.x, ceiling + 5.0, at.z), Vector3.DOWN)
	if hit.is_empty():
		return -INF
	return hit.position.y + landing_lift


func perch_height(at: Vector3, scale: float) -> float:
	if height(at.x, at.z) <= water:
		return -INF
	var y := support(at)
	if y < water + 0.12 or y > ceiling - 8.0:
		return -INF
	# Reject the edge of a roof, a sharp ridge or a steep slope. Check in
	# every direction because the bird can turn on the spot after landing.
	for i in 8:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8)
		var near := at + dir * (0.24 * scale)
		var foot := support(near)
		if foot <= water or absf(foot - y) > scale * 0.058:
			return -INF
		var far := at + dir * (0.78 * scale)
		if support(far) > y + 0.17 * scale or height(far.x, far.z) > y + 0.20 * scale:
			return -INF
		# Instanced pines are absent from the triangle mesh but present in
		# the flight grid. Leave room for the wings to open on departure.
		var edge := at + dir * (1.43 * scale)
		if height(edge.x, edge.z) > y + 0.46 * scale:
			return -INF
	return y if height(at.x, at.z) <= y + 0.105 * scale else -INF
