@tool
extends Node3D

const P := preload("res://world/village/parts.gd")
const Yard = preload("res://world/village/yard.gd")
var distant_materials: Array[ShaderMaterial]=[]
const BARK := Color("#786346")
const LEAF := Color("#577b42")
const BAMBOO := Color("#a18d60")


func _ready() -> void:
	Yard.furnish(self)
	preload("res://world/village/garden.gd").plant(self)
	for clump in [[Vector3(-14.9,0,-14.),5.7,513], [Vector3(13,0,14),4.8,268],
			[Vector3(-12.9,0,23.),6.4,732], [Vector3(12.6,0,-30),5.4,981]]:
		preload("res://world/village/bamboo.gd").clump(self,clump[0],clump[1],clump[2])
	for point: Vector3 in [
		Vector3(-8, 6.6, 14), Vector3(-16, 7.5, 8), Vector3(11.4, 7.2, 16.9),
		Vector3(13, 6.5, 2.7), Vector3(17, 8, -13), Vector3(-5, 6.8, -17),
		Vector3(2.9, 8.2, -22), Vector3(-18, 7.2, -6), Vector3(20, 7.8, 19),
	]:
		Yard.object(self,Yard.Palm,Vector3(point.x,0,point.z),point.y,point.x,"Pohon kelapa","Pohon kelapa tumbuh di tepi jalan dan pematang desa.",true)
	rice_field()
	irrigation()
	fences()
	distant_trees()
	village_sign()
	var pole := Vector3(3.25, 0, -2.6)
	P.beam(self, pole, pole + Vector3.UP * 5.3, 0.052, Color("#706852"))
	P.box(self, pole + Vector3(0.62, 5.02, 0), Vector3(1.24, 0.38, 0.025), Color("#bb3c32"))
	P.box(self, pole + Vector3(0.62, 4.64, 0), Vector3(1.24, 0.38, 0.025), Color("#ebe2c9"))


func village_sign() -> void:
	var board := StaticBody3D.new()
	add_child(board)
	board.position = Vector3(-3.11, 0, 8.21)
	Yard.tag(board,"Papan Desa Lembah","Penanda jalan masuk desa di sisi sawah.")
	board.rotation.y = 0.12
	for side: float in [-0.89, 0.89]:
		P.beam(board, Vector3(side, 0, 0), Vector3(side, 1.68, 0), 0.07, BARK)
	P.box(board, Vector3(0, 1.31, 0), Vector3(2.13, 0.59, 0.11), Color("#405c51"))
	P.collider(board, Vector3(0, 1.31, 0), Vector3(2.13, 0.59, 0.11))
	P.sign_text(board, "DESA LEMBAH", Vector3(0, 1.32, 0.067), 0.25)


func triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal.y < 0:
		normal = -normal
	for vertex: Vector3 in [a, b, c]:
		tool.set_color(color)
		tool.set_normal(normal)
		tool.add_vertex(vertex)


func leaf_surface() -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.vertex_color_use_as_albedo = true
	surface.vertex_color_is_srgb = true
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.roughness = 0.98
	return surface


func rice_field() -> void:
	var crop := SurfaceTool.new()
	crop.begin(Mesh.PRIMITIVE_TRIANGLES)
	crop.set_material(leaf_surface())
	var rng := RandomNumberGenerator.new()
	rng.seed=719
	for i in 18:
		var angle := i*2.399+rng.randf_range(-.18,.18)
		var axis := Vector3(cos(angle),0,sin(angle))
		var width := rng.randf_range(.007,.014)
		var across := Vector3(-axis.z,0,axis.x)*width
		var length := rng.randf_range(.38,.69)
		var spread := rng.randf_range(.096,.236)
		var base := axis*rng.randf_range(.0,.035)
		var previous := base
		var edge := across*.52
		var tint := Color("#477133").lerp(Color("#9b9d48"),rng.randf_range(.0,.64))
		for j in range(1,6):
			var t := j/5.0
			var at := base+axis*spread*t*t+Vector3.UP*length*(1.68*t-.80*t*t)
			var wide := across*pow(sin(PI*t),.66) if j<5 else Vector3.ZERO
			triangle(crop,previous-edge,previous+edge,at+wide,tint.darkened(.18*(1.-t)))
			if j<5: triangle(crop,previous-edge,at+wide,at-wide,tint)
			previous=at
			edge=wide
		if i%4==0:
			for grain in 6:
				var u:=grain/6.
				var stalk:=previous+axis*(.009+u*.065)+Vector3.DOWN*.086*u*u
				var kernel:=Vector3.UP*.014-across*.46
				triangle(crop,stalk,stalk+kernel+across*.46,stalk+kernel-across*.46,Color("#9a9147"))
	var mesh := crop.commit()
	for center: Vector3 in [Vector3(-10.8, 0, 8.5), Vector3(-27.35, 0, 16),
			Vector3(-19.1, 0, 8.5), Vector3(-19.1, 0, 16),Vector3(-27.35,0,8.5),Vector3(-27.35,0,1),Vector3(-35.65,0,8.5),Vector3(-35.65,0,1)]:
		var earth:=preload("res://world/village/materials/berm.tres")
		var dyke:=P.box(self,center+Vector3.UP*.064,Vector3(8.27,.125,7.46),Color.WHITE)
		dyke.material_override=earth
		var water := P.box(self, center + Vector3.UP * 0.125, Vector3(7.85, 0.025, 7.05), Color("#586852"))
		water.material_override=preload("res://world/village/materials/sawah.tres")
		var bank:=StaticBody3D.new()
		add_child(bank)
		Yard.tag(bank,"Ladang padi","Petak sawah berair. Sari dan Joko bekerja di pematang.")
		P.collider(bank,center+Vector3.UP*.08,Vector3(8.1,.12,7.3))
		var plants := MultiMesh.new()
		plants.transform_format = MultiMesh.TRANSFORM_3D
		plants.mesh = mesh
		plants.instance_count = 17 * 15
		for row in range(15):
			for col in range(17):
				var origin := Vector3((col - 8) * 0.46, 0.13, (row - 7) * 0.47)
				origin.x+=sin(row*.9+col*1.1)*.085
				origin.z+=cos(col*1.5+row)*.056
				var basis := Basis(Vector3.UP, row * 1.27 + col * 2.67).scaled(Vector3.ONE*(.85+.26*absf(sin(row+.8*col))))
				plants.set_instance_transform(row * 17 + col, Transform3D(basis, origin))
		var patch := MultiMeshInstance3D.new()
		patch.multimesh = plants
		patch.position = center
		add_child(patch)


func fences() -> void:
	for start: Vector3 in [Vector3(-5.8, 0, 5.2), Vector3(-5.8, 0, 14.0), Vector3(4.4, 0, -17.0)]:
		var body := StaticBody3D.new()
		add_child(body)
		Yard.tag(body,"Pagar bambu","Palang bambu mengapit pematang dan pekarangan.")
		for i in range(4):
			var base := start + Vector3.BACK * 1.6 * i
			P.beam(self, base, base + Vector3.UP * 1.03, 0.06, BAMBOO)
		for height: float in [0.40, 0.82]:
			P.beam(self, start + Vector3.UP * height, start + Vector3(0, height, 4.8), 0.044, BAMBOO)
		P.collider(body, start + Vector3(0, 0.51, 2.4), Vector3(0.14, 1.02, 4.9))


func distant_trees() -> void:
	var canopy := preload("res://world/village/foliage/canopy.glb")
	var verge := preload("res://world/village/foliage/verge.glb")
	var rng := RandomNumberGenerator.new()
	rng.seed = 391
	for grove in 12:
		var angle := TAU*(grove+rng.randf_range(-.25,.25))/12.
		var radius := rng.randf_range(33,47)
		var center := Vector3(cos(angle)*radius,-.08,sin(angle)*radius)
		for i in rng.randi_range(1,4):
			var site := center + Vector3(rng.randf_range(-4.8,4.8),0,rng.randf_range(-3.8,3.8))
			if i==0 and grove%3==1:
				Yard.object(self,Yard.Palm,site,rng.randf_range(7.8,10.5),angle,"Kelapa kebun","Kelapa dewasa di belakang permukiman.",true)
				continue
			var tree := canopy.instantiate() as Node3D
			tree.add_child(preload("res://world/village/foliage/daun-jauh.glb").instantiate())
			add_child(tree)
			tree.position=site
			tree.rotation.y=rng.randf_range(0,TAU)
			var size := rng.randf_range(1.65,3.06)
			tree.scale *= Vector3(rng.randf_range(.83,1.24),rng.randf_range(.88,1.33),1.)*size
	for pos: Vector3 in [Vector3(-9.7,0,20.1),Vector3(17,0,-2),Vector3(5.3,0,-4),Vector3(-13,0,1.8),Vector3(-6.65,0,18.1),Vector3(-6.72,0,-2.90),Vector3(10.4,0,3.4)]:
		var tree := canopy.instantiate() as Node3D
		tree.add_child(preload("res://world/village/foliage/daun-dekat.glb").instantiate())
		add_child(tree)
		tree.position = pos
		var size := rng.randf_range(1.48,2.07)
		tree.scale *= size*Vector3(rng.randf_range(.83,1.19),rng.randf_range(.88,1.16),rng.randf_range(.86,1.12))
		tree.rotation.y = pos.x
		var trunk:=StaticBody3D.new()
		add_child(trunk)
		trunk.position=pos
		Yard.tag(trunk,"Pohon peneduh","Pohon berdaun lebar di pekarangan desa.")
		P.collider(trunk,Vector3.UP*1.65,Vector3(.57,3.3,.57))
	for i in 60:
		var patch := verge.instantiate() as Node3D
		add_child(patch)
		var x := rng.randf_range(2.45,3.8)*(-1 if i%2 else 1)
		var z := rng.randf_range(-24,23)
		if absf(z)<2.0 or absf(z-9)<1.8 or absf(z+11)<1.8: z+=3.7
		patch.position=Vector3(x,0,z)
		patch.scale *= rng.randf_range(.75,1.6)
		patch.rotation.y=rng.randf_range(0,TAU)
	build_hills()

func build_hills() -> void:
	for layer in 3:
		var mesh := SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		var terrain:=ShaderMaterial.new()
		terrain.shader=preload("res://world/village/materials/perbukitan.gdshader")
		terrain.set_shader_parameter("grove",preload("res://world/village/materials/tajuk-bukit.webp"))
		terrain.set_shader_parameter("far_layer",float(layer))
		distant_materials.append(terrain)
		mesh.set_material(terrain)
		var noise := FastNoiseLite.new()
		noise.seed=173+17*layer
		noise.frequency=.015
		var rings: Array[PackedVector3Array]=[]
		for j in 25:
			var ring:=PackedVector3Array()
			var r:=62.+j*2.35+layer*42.
			for i in 385:
				var a:=TAU*i/384
				var x:=r*cos(a)
				var z:=r*sin(a)
				var envelope:=pow(sin(PI*j/24.),1.8) if j<24 else 0.
				var h:=-2.+envelope*(8.+layer*6.1+noise.get_noise_2d(x,z)*10.4+3.9*sin(4*a+.7*layer)+1.2*sin(13*a+.44*layer))
				ring.append(Vector3(x,h,z))
			rings.append(ring)
		for j in 25:
			for i in 385:
				var v:=rings[j][i]
				var tone:=clampf(.42+.36*noise.get_noise_2d(v.x*3.,v.z*3.)+layer*.06,0.,1.)
				var c:=Color("#234940").lerp(Color("#547778"),tone)
				mesh.set_color(c)
				mesh.set_uv(Vector2(v.x,v.z)*.11)
				# Tangents on the continuous surface smooth the ridge at every heading.
				var across:=rings[j][(i+1)%384]-rings[j][(i+383)%384]
				var along:=rings[mini(24,j+1)][i]-rings[maxi(0,j-1)][i]
				mesh.set_normal(across.cross(along).normalized())
				mesh.add_vertex(v)
		for j in 24:
			for i in 384:
				var k:=j*385+i
				for index in [k,k+385,k+386,k,k+386,k+1]: mesh.add_index(index)
		P.place(self,mesh.commit(),Vector3.ZERO,null)
		if layer<2: ridge_forest(rings,layer)

# Small distant crowns share geometry; their bases follow the very same ridge vertices.
func ridge_forest(rings: Array[PackedVector3Array], layer: int) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=3751+layer
	var clusters:=MultiMesh.new()
	clusters.transform_format=MultiMesh.TRANSFORM_3D
	clusters.use_colors=true
	var sample:=preload("res://world/village/foliage/tajuk.glb").instantiate()
	var mesh: Mesh=sample.find_children("*","MeshInstance3D",true,false)[0].mesh
	sample.free()
	clusters.mesh=mesh
	clusters.instance_count=610 if layer==0 else 730
	for i in clusters.instance_count:
		var row:=rng.randi_range(6,17)
		var col:=rng.randi_range(0,383)
		var point:=rings[row][col].lerp(rings[row][col+1],rng.randf())
		point=point.lerp(rings[row+1][col],rng.randf())
		var scale_factor:=rng.randf_range(.64,1.21)
		var basis:=Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(1.,rng.randf_range(.75,1.15),1.)*scale_factor)
		clusters.set_instance_transform(i,Transform3D(basis,point-Vector3.UP*(scale_factor*1.75)))
		clusters.set_instance_color(i,Color("#91aba2").lerp(Color("#c5d0b4"),rng.randf()))
	var strip:=MultiMeshInstance3D.new()
	strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.multimesh=clusters
	strip.material_override=distant_materials[layer]
	add_child(strip)

func irrigation() -> void:
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(preload("res://world/village/materials/berm.tres"))
	var water:=SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	water.set_material(preload("res://world/village/materials/sawah.tres"))
	var previous:=PackedVector3Array()
	for i in 73:
		var z:=2.35+.25*i
		var x:=-2.59+.14*sin(.47*z)+.045*sin(2.7*z)
		var bank:=.105+.045*absf(sin(2.12*z))
		var contour:=PackedVector3Array([Vector3(x-.40,.005,z),Vector3(x-.29,bank,z),Vector3(x-.14,.022,z),Vector3(x+.12,.022,z),Vector3(x+.21,bank*.8,z),Vector3(x+.33,.006,z)])
		if i>0:
			for j in 5:
				var target:=water if j==2 else mesh
				var norm:=(contour[j]-previous[j]).cross(previous[j+1]-previous[j]).normalized()
				for at: Vector3 in [previous[j],previous[j+1],contour[j+1],previous[j],contour[j+1],contour[j]]:
					target.set_normal(norm)
					target.set_uv(Vector2(at.x,at.z))
					target.add_vertex(at)
		previous=contour
	P.place(self,mesh.commit(),Vector3.ZERO,null)
	P.place(self,water.commit(),Vector3.ZERO,null)
