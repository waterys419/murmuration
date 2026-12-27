extends RefCounted
## The soft end of every place. Nobody sees a wall: the nearer the edge, the less of your speed can
## still point outward, so you come round and slide along it. Birds, the horse, the sheriff and
## everyone by the moon use the same few sums. Headings are as everywhere: 0 looks along -Z.


# The heading that looks straight out from the middle.
static func outward(x: float, z: float) -> float:
	return atan2(-x, -z)


# How far from straight out you have to be heading, in radians: 0 while there is room, a right angle at the edge.
static func lean(room: float, speed: float, firm: float) -> float:
	return acos(clampf(maxf(room, 0.0) * firm / maxf(speed, 0.5), 0.0, 1.0))


var side := 0.0  # which way round you are being brought: 1 for left, -1 for right, 0 for not at all


# The turning you asked for (radians a second, to the left), or as much more as the edge needs.
# brisk is the fastest it may bring you round.
func turn(x: float, z: float, heading: float, speed: float, limit: float, asked: float, brisk: float) -> float:
	var r := sqrt(x * x + z * z)
	if r < 1.0 or speed < 0.05:
		return asked
	var need := lean(limit - r, speed, brisk * 0.42)
	if need <= 0.0:
		side = 0.0
		return asked
	# one way round, and it stays with it, so that nobody can hang there nose to the edge
	var off := angle_difference(outward(x, z), heading)
	if side == 0.0 or absf(off) > 1.2:
		side = signf(off) if absf(off) > 0.03 else (signf(asked) if asked != 0.0 else 1.0)
	var carry := speed * absf(sin(off)) / r  # the edge itself bends away under you
	return side * maxf(asked * side, minf(carry + (need - off * side) * 2.6, brisk + carry))


# What is left of a speed once the part of it that points outward has been softened.
static func soften(x: float, z: float, v: Vector3, limit: float) -> Vector3:
	var r := sqrt(x * x + z * z)
	if r < 1.0:
		return v
	var out := (v.x * x + v.z * z) / r
	var most := maxf(limit - r, 0.0) * 1.2
	if out <= most:
		return v
	var less := (out - most) / r
	return Vector3(v.x - x * less, v.y, v.z - z * less)
