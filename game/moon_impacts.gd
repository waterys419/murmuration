extends RefCounted
## Both meshes sample the same three-dimensional field. Distances are chords
## in metres, so a bowl can straddle either edge of a patch or the cap.
const R := 160.0
const SEAM := asin(155.0/R)
const DP := (PI-SEAM)/112
var noise := FastNoiseLite.new()
var bowls := []
var rim_normals := PackedVector3Array()

func _init() -> void:
	noise.seed = 613
	noise.frequency = 0.026
	noise.fractal_octaves = 3
	# Cross the old join at different angles, leaving some broad uplands.
	for c in [[0.13,0.25,22.0],[0.72,0.31,15.0],[1.08,0.18,21.0],
			[1.92,0.26,29.0],[2.66,0.21,12.0],[3.12,0.29,22.0],
			[3.55,0.17,18.0],[4.38,0.23,25.0],[4.91,0.32,16.0],
			[5.37,0.20,19.0],[5.87,0.29,11.0]]:
		var xz := sqrt(1.0-c[1]*c[1])
		bowls.append([Vector3(xz*cos(c[0]),c[1],xz*sin(c[0]))*R,c[2]])

# Height above the original sphere, and a feathered border between the
# silver uplands and the blue basalt. Keep the old terrain at both ends.
func sample_at(d: Vector3) -> Vector2:
	var value := _field(d)
	# Bound the grade where the meridian spacing changes from 5 to 2.6 m.
	# Keep the relief on the shared row itself and round off steep shoulders.
	if absf(d.y-cos(SEAM)) < 0.052:
		var arc := R*absf(acos(d.y)-SEAM)
		var at := Vector3(d.x,0,d.z).normalized()*sin(SEAM)+Vector3.UP*cos(SEAM)
		var h := _field(at).x
		var step := arc*0.265
		value.x = clampf(value.x,h-step,h+step)
	return value

func _field(d: Vector3) -> Vector2:
	var p := d*R
	var drift := noise.get_noise_3dv(p*0.42)
	var rock := noise.get_noise_3dv(p)
	var mix_in := smoothstep(-0.14,0.15,d.y+0.08*drift)*(1.0-smoothstep(0.41,0.65,d.y+0.08*drift))
	var h := (rock*6.2+drift*4.0+noise.get_noise_3dv(p*2.7)*1.15)*mix_in
	for c in bowls:
		var r: float = c[1]
		var dist := p.distance_squared_to(c[0])
		if dist > 2.56*r*r: continue
		var t := sqrt(dist)/r + rock*0.065
		var wall := (t-1.0)/0.23
		h = h*lerpf(0.25,1.0,smoothstep(0.46,1.15,t)) + r*(0.097*exp(-wall*wall)-0.175*(1.0-smoothstep(0.33,0.98,t)))
	var colour := 1.0-smoothstep(-0.19,0.50,d.y+drift*0.42+rock*0.18)
	return Vector2(h,colour)
