extends RefCounted

const P = preload("res://world/village/parts.gd")
const Timber = preload("res://world/village/materials/boards.tres")

static func leaf(parent: Node3D, start: Vector3, tip: Vector3, width: float, tint: Color) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := P.material(tint).duplicate() as StandardMaterial3D
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.set_material(mat)
	var left := Vector3(width,0,width*.3)
	var mid := start.lerp(tip,.60)+Vector3.UP*.03
	for p: Vector3 in [start,mid-left,mid+Vector3.BACK*.007,start,mid+Vector3.BACK*.007,mid+left,mid-left,tip,mid+Vector3.BACK*.007,mid+Vector3.BACK*.007,tip,mid+left]:
		mesh.add_vertex(p)
	mesh.generate_normals()
	P.place(parent,mesh.commit(),Vector3.ZERO,null)

static func create(role: String) -> Node3D:
	var prop := Node3D.new()
	match role:
		"sari","joko":
			for j in (15 if role=="sari" else 4):
				var a := 2.4*j
				var root := Vector3(cos(a)*.024,-.05,sin(a)*.024)
				var end := root+Vector3(cos(a)*.08,.19+.08*absf(sin(a)),sin(a)*.09)
				P.beam(prop,root,end,.0024,Color("#719339"))
				leaf(prop,root+Vector3.UP*.07,end+Vector3(.024,.026,.01),.011,Color("#729534").lightened(.07*(j%3)))
				if role=="sari": P.beam(prop,root,root+Vector3(cos(a)*.021,-.055,sin(a)*.018),.0018,Color("#876e49"))
		"wati":
			preload("res://world/village/warung_goods.gd").place(prop,Vector3(0,-.085,0),Vector3(.113,.17,.055),0,0.)

		"dewi":
			P.box(prop,Vector3.ZERO,Vector3(.21,.018,.28),Color("#895f37")).material_override=Timber
			P.box(prop,Vector3(0,.012,0),Vector3(.19,.004,.252),Color("#ded4ae"))
			P.box(prop,Vector3(0,.018,.107),Vector3(.073,.009,.019),Color("#837f6d"))
			for i in 8: P.box(prop,Vector3(.005,.0145,.070-i*.019),Vector3(.15,.001,.0014),Color("#8f8773"))
		"agus":
			for i in 4: P.box(prop,Vector3(-.146+i*.098,-.103,0),Vector3(.093,.018,.27),Color.WHITE).material_override=Timber
			for side: float in [-1,1]:
				for z: float in [-.12,.12]: P.box(prop,Vector3(side*.182,0,z),Vector3(.027,.215,.027),Color.WHITE).material_override=Timber
				for level in 3:
					P.box(prop,Vector3(0,-.078+level*.072,side*.136),Vector3(.39,.059,.015),Color.WHITE).material_override=Timber
					P.box(prop,Vector3(side*.19,-.078+level*.072,0),Vector3(.014,.059,.27),Color.WHITE).material_override=Timber
	return prop
