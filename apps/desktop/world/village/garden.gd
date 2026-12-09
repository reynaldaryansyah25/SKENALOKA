@tool
extends RefCounted

const P=preload("res://world/village/parts.gd")

# One instanced shrub geometry, with independent orientations of leaves and bracts.
static func triangle(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	for p in [a,b,c]:
		mesh.set_color(tint)
		mesh.add_vertex(p)

static func shrub(seed_value: int, flowering: bool) -> ArrayMesh:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var surface:=StandardMaterial3D.new()
	surface.cull_mode=BaseMaterial3D.CULL_DISABLED
	surface.vertex_color_use_as_albedo=true
	surface.vertex_color_is_srgb=true
	surface.roughness=.86
	mesh.set_material(surface)
	for i in 48:
		var az:=rng.randf_range(0,TAU)
		var direction:=Vector3(cos(az),0,sin(az))
		var base:=Vector3.ZERO
		var spread:=rng.randf_range(.31,.70)
		var height:=rng.randf_range(.46,1.12)
		for j in 7:
			var u:=(j+1)/7.
			var end:=direction*spread*pow(u,1.45)+Vector3.UP*(height*u)
			var side:=Vector3(direction.z,0,-direction.x)*lerpf(.009,.003,u)
			triangle(mesh,base-side,base+side,end,Color("#776850"))
			base=end
			for k in 2:
				var heading:=az+(-1.0 if k==0 else 1.0)*rng.randf_range(.40,1.6)
				var out:=Vector3(cos(heading),rng.randf_range(-.18,.73),sin(heading))
				var spine:=end+out*rng.randf_range(.065,.129)
				var tip:=spine+(spine-end)*.78+Vector3.DOWN*.015
				var wide:=Vector3(-out.z,0,out.x)*rng.randf_range(.025,.044)
				var tint:=Color("#294a20").lerp(Color("#81904b"),rng.randf_range(.15,.91))
				var pink:=flowering and j>4 and (i%5 in [1,2])
				if pink: tint=Color("#a43952").lerp(Color("#cf728b"),rng.randf())
				triangle(mesh,end,spine+wide,spine+Vector3.UP*.013,tint)
				triangle(mesh,end,spine+Vector3.UP*.013,spine-wide,tint.lightened(.025))
				triangle(mesh,spine+wide,tip,spine+Vector3.UP*.013,tint)
				triangle(mesh,spine+Vector3.UP*.013,tip,spine-wide,tint.lightened(.025))
	mesh.generate_normals()
	return mesh.commit()

static func plant(parent: Node3D) -> void:
	var greens:=shrub(53,false)
	var flowers:=shrub(91,true)
	for site: Vector3 in [Vector3(-4.1,0,16.8),Vector3(-4.4,0,15.9),Vector3(-4.6,0,15.2),Vector3(-4.52,0,14.4),Vector3(-5.1,0,13.6),Vector3(-7.2,0,12.4),Vector3(-8.3,0,12.4),Vector3(4.75,0,12.32),Vector3(5.48,0,12.59),Vector3(6.18,0,12.54),Vector3(6.89,0,12.7),Vector3(6.94,0,6.12),Vector3(7.7,0,5.9),Vector3(-8.15,0,-3.6),Vector3(-15.1,0,-4.7),Vector3(13.5,0,-4.45)]:
		var flower:=sin(site.z*2.41)>.1
		var instance:=P.place(parent,flowers if flower else greens,site,null)
		instance.rotation.y=site.z
		instance.scale*=.92+.4*absf(sin(site.x))
	# Low bank vegetation breaks up the repeated rows in the paddy without covering
	# the walking lane. Instance the scanned grass together to limit draw calls.
	var verge:=preload("res://world/village/foliage/verge.glb").instantiate()
	var sample: MeshInstance3D=verge.find_children("*","MeshInstance3D",true,false)[0]
	var cover:=MultiMesh.new()
	cover.transform_format=MultiMesh.TRANSFORM_3D
	cover.mesh=sample.mesh
	cover.instance_count=148
	var rng:=RandomNumberGenerator.new()
	rng.seed=899
	for i in cover.instance_count:
		var z:=rng.randf_range(2.8,19.7)
		var x:=-2.59+.14*sin(.47*z)+.045*sin(2.7*z)+(-.40 if i%3 else .32)+rng.randf_range(-.12,.12)
		var spread:=rng.randf_range(.24,.70)
		var basis:=Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3(spread,.68*spread,spread))
		cover.set_instance_transform(i,Transform3D(basis,Vector3(x,.035,z)))
	var bank:=MultiMeshInstance3D.new()
	bank.multimesh=cover
	parent.add_child(bank)
	verge.free()
	var start:=Vector3(3.8,0,14.4)
	for i in 3:
		var foot:=start+Vector3(.27*i,0,-14*i)
		P.beam(parent,foot,foot+Vector3(.09,5.9,-.02),.068,Color("#61584b"))
		P.box(parent,foot+Vector3.UP*5.64,Vector3(.85,.078,.081),Color("#565246"))
		if i==2: break
		for line_i in 2:
			var anchor:=foot+Vector3(-.25+.54*line_i,5.78,0)
			var prev:=anchor
			for seg in 8:
				var f:=(seg+1)/8.
				var next:=anchor+Vector3(.27*f,-.34*sin(PI*f),-14*f)
				P.beam(parent,prev,next,.010,Color("#393931"))
				prev=next
