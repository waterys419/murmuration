extends SceneTree
## Draws the painted words of Dry Feather once and keeps their shapes in west_signs.res, so the
## town looks the same on every machine: godot --headless --path . -s res://tools_signs.gd

const WORDS := ["GENERAL STORE", "DRY GOODS", "SALOON", "WHISKEY", "MARSHAL", "BARBER", "HOTEL", "ASSAY", "FEED",
	"LAUNDRY", "BLACKSMITH", "LIVERY STABLE", "BANK", "LAND OFFICE", "TAILOR", "DOCTOR", "DRY FEATHER",
	"RAILROAD", "CROSSING", "DRY FEATHER & WESTERN", "SHERIFF", "7"]


func _initialize() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Serif"])
	font.font_weight = 700
	var out := ArrayMesh.new()
	for w in WORDS:
		var tm := TextMesh.new()
		tm.font = font
		tm.font_size = 64
		tm.depth = 0.0
		tm.curve_step = 1.5
		tm.pixel_size = 1.0
		tm.text = w
		var a := tm.get_mesh_arrays()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for p in v:
			lo = lo.min(p)
			hi = hi.max(p)
		var mid := (lo + hi) * 0.5
		var k := 1.0 / (hi.y - lo.y)
		for i in v.size():
			# narrow letters, one unit tall, about their own middle
			v[i] = Vector3((v[i].x - mid.x) * k * 0.86, (v[i].y - mid.y) * k, 0)
		var keep := []
		keep.resize(Mesh.ARRAY_MAX)
		keep[Mesh.ARRAY_VERTEX] = v
		keep[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, keep)
		out.surface_set_name(out.get_surface_count() - 1, w)
		print(w, " triangles ", (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
	print("west_signs.res ", error_string(ResourceSaver.save(out, "res://west_signs.res", ResourceSaver.FLAG_COMPRESS)))
	quit()
