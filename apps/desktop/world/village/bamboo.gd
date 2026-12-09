@tool
extends RefCounted

const P := preload("res://world/village/parts.gd")
const Yard := preload("res://world/village/yard.gd")

# Batch a complete clump into one mesh. Culms bow away from the centre;
# secondary twigs and paired leaves grow at nodes on the upper half.
static func clump(parent: Node3D, at: Vector3, height: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.89
	mesh.set_material(mat)
	for i in rng.randi_range(10,16):
		var az := rng.randf_range(0,TAU)
		var out := Vector3(cos(az),0,sin(az))
		var start := out*rng.randf_range(.05,.48)
		var h := height*rng.randf_range(.59,1.)
		var lean := rng.randf_range(.48,1.7)
		var radius := rng.randf_range(.027,.054)
		var stem := Color("#526249").lerp(Color("#a49c62"),rng.randf())
		for j in 15:
			var u := j/15.
			var v := (j+1)/15.
			var a := start+Vector3.UP*(h*u)+out*(lean*u*u)
			var b := start+Vector3.UP*(h*v)+out*(lean*v*v)
			var r := radius*(1.-.65*u)
			for side in 5:
				var edge := Vector3(cos(TAU*side/5.),0,sin(TAU*side/5.))*r
				var next := edge.rotated(Vector3.UP,-TAU/5.)
				face(mesh,a+edge,b+edge,b+next,stem)
				face(mesh,a+edge,b+next,a+next,stem)
				face(mesh,b+edge*1.12,b+next*1.12,b+edge-Vector3.UP*.025,stem.lightened(.16))
			if j<6: continue
			var twig := out.rotated(Vector3.UP,rng.randf_range(-1.4,1.4))
			var end := b+twig*rng.randf_range(.51,1.09)+Vector3.UP*rng.randf_range(.18,.56)
			var across := Vector3(-twig.z,0,twig.x)
			face(mesh,b-across*.014,b+across*.014,end,stem)
			for k in 13:
				var axis := twig.rotated(Vector3.UP,rng.randf_range(-1.15,1.15))
				var base := b.lerp(end,(k+1)/13.)
				var tip := base+axis*rng.randf_range(.20,.41)+Vector3.DOWN*rng.randf_range(.08,.25)
				var mid := base.lerp(tip,.4)+Vector3.UP*.033
				var wide := Vector3(-axis.z,0,axis.x)*rng.randf_range(.018,.035)
				var leaf := Color("#365437").lerp(Color("#93a158"),rng.randf())
				face(mesh,base,mid+wide,tip,leaf)
				face(mesh,base,tip,mid-wide,leaf.darkened(.09))
	mesh.generate_normals()
	var body := StaticBody3D.new()
	parent.add_child(body)
	body.position=at
	var title := "Rumpun bambu"
	var detail := "Buluh beruas tumbuh bergerombol. Batang tua melengkung di atas rebung muda."
	Yard.tag(body,title,detail)
	P.place(body,mesh.commit(),Vector3.ZERO,null)
	P.collider(body,Vector3.UP*height*.35,Vector3(.85,height*.7,.85))
	var crown := Area3D.new()
	crown.collision_layer=4
	crown.collision_mask=0
	body.add_child(crown)
	Yard.tag(crown,title,detail)
	var collider := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius=1.25
	collider.shape=shape
	collider.position=Vector3.UP*height*.7
	crown.add_child(collider)

static func face(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	for vertex: Vector3 in [a,b,c]:
		mesh.set_color(tint)
		mesh.add_vertex(vertex)
