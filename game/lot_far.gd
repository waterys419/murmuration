extends RefCounted
## What lies beyond the fence of Backlot 9: dark hills all round, and the small lights of a valley where
## everybody sleeps. Nothing there burns, and you never get there.

static func build(parent: Node3D, mat: ShaderMaterial) -> void:
	mat.shader = preload("res://shaders/lot_far.gdshader")
	var noise := FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 0.9
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var rings := [290.0, 340.0, 420.0, 540.0, 720.0, 960.0, 1300.0, 1800.0, 2600.0]
	var highs := [0.0, -2.0, -6.0, -8.0, 26.0, 62.0, 105.0, 190.0, 300.0]
	var seg := 144
	for r in rings.size():
		for i in seg + 1:
			var a := TAU * i / seg
			var d := Vector2(cos(a), sin(a))
			var h := 0.0
			if r > 3:
				h = float(highs[r]) * (0.35 + 0.9 * absf(noise.get_noise_2d(d.x * 3.0 + r * 7.0, d.y * 3.0)) + 0.55 * noise.get_noise_2d(d.x * 9.0 + r * 3.0, d.y * 9.0))
			else:
				h = highs[r]
			v.append(Vector3(d.x * rings[r], h, d.y * rings[r]))
			n.append(Vector3.UP)
	for r in rings.size() - 1:
		for i in seg:
			var a := r * (seg + 1) + i
			for q in [a, a + 1, a + seg + 1, a + 1, a + seg + 2, a + seg + 1]:
				idx.append(q)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Far"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
