extends Node3D
## One rotating nucleus, one mesh of tapered flames and one batch of orbiting ice.
var w: Node
var core: MeshInstance3D
var ice := ShaderMaterial.new()
var fire := ShaderMaterial.new()
var ions := ShaderMaterial.new()
var chips: MultiMesh
var clock := 0.0
var power := 0.0
var whole := 1.0
var dust := 0.0

func build(place: Node, strip: Mesh) -> void:
	w = place
	ice.shader = preload("res://shaders/comet_ice.gdshader")
	fire.shader = preload("res://shaders/comet_fire.gdshader")
	ions.shader = preload("res://shaders/comet_ion.gdshader")
	ions.set_shader_parameter("sun", w.world.SUN_DIR.normalized())
	core = w._show(w.world.rock(2,58,0.12),ice,self)
	w._show(strip,ions,self)
	var shards: Mesh = w.world._cluster([[Vector3.DOWN*0.5,Vector3.UP,1.0,0.25]])
	chips = MultiMesh.new()
	chips.transform_format = MultiMesh.TRANSFORM_3D
	chips.mesh = shards
	chips.instance_count = 18
	chips.custom_aabb = AABB(-Vector3.ONE*16,Vector3.ONE*32)
	w._show_many(chips,ice,self)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 21:
		var dir := Vector3.RIGHT.rotated(Vector3.BACK,i*2.39996)
		for j in 8:
			for k in 5:
				for q in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
					var u: float = (j+q.x)/8.0
					var a: float = TAU*(k+q.y)/5.0
					st.set_uv(Vector2(u,i/21.0))
					st.add_vertex(dir*(1.36+0.15*sin(i*4.1))+Vector3(cos(a),sin(a),0)*0.33*(1.0-u)+Vector3.BACK*(u-0.46))
	w._show(st.commit(),fire,self).custom_aabb = chips.custom_aabb

func pose(p,dt: float) -> void:
	transform = Transform3D(p.attitude(),p.pos)
	clock += dt*(0.38 if w.still() else 1.0)
	power = smoothstep(3,27,p.speed)
	var age: float = w.garden.age
	var spread := sin(PI*age*0.5)
	whole = 1.0-smoothstep(0,0.19,age)+smoothstep(1.34,2,age)
	ice.set_shader_parameter("power",power + (1.0-smoothstep(0,0.24,age))*(0.3 if w.still() else 1.9))
	core.basis = Basis(Vector3(1,2,1).normalized(),clock*0.37).scaled(Vector3.ONE*(1.66*whole+0.01))
	ice.set_shader_parameter("glow",w.glow)
	fire.set_shader_parameter("clock",clock)
	fire.set_shader_parameter("power",power)
	fire.set_shader_parameter("glow",whole*w.glow)
	ions.set_shader_parameter("glow",whole*w.glow)
	for i in chips.instance_count:
		var a := i*2.39996+clock*(0.51+0.04*(i%6))
		var at := Vector3(cos(a),sin(a),0.48*sin(a*3+i))*(1.88+0.28*cos(i*5.6))
		if age<2:
			var up: Vector3 = p.globe.frame.y
			var out: Vector3 = p.globe.frame.x.rotated(up,i*2.39996)
			var arc: Vector3 = out*(4+3*cos(i*5)+w.garden.strength*3)+up*(1.5+2*sin(i))
			at += basis.inverse()*arc*spread*(0.46 if w.still() else 1.0)
		var size := 0.19+0.12*sin(i*6.7)+spread*0.58
		chips.set_instance_transform(i,Transform3D(Basis(Vector3.FORWARD,a*2).scaled(Vector3.ONE*size),at))
	dust += dt*(22+48*power)*whole if not w.m.moon_less_dust and p.speed>2 else 0.0
	while dust >= 1:
		dust -= 1
		var angle: float = w.play.rng.randf_range(0,TAU)
		var side := basis.x.rotated(basis.z,angle)*float(w.play.rng.randf_range(0.38,1.65))
		w.play.spark(position+side,side*0.6+basis.z*2,Color("c7edff"),w.play.rng.randf_range(0.11,0.25),1.85,0.2,1.65)
