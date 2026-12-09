@tool
extends RefCounted

const P = preload("res://world/village/parts.gd")
const Wood = preload("res://world/village/materials/boards.tres")
const Cow = preload("res://world/village/objects/sapi.glb")
const Banana = preload("res://world/village/foliage/pisang.glb")
const Palm = preload("res://world/village/foliage/kelapa.glb")
const Banyan = preload("res://world/village/objects/beringin.glb")
const Motor = preload("res://world/village/objects/motor.glb")
const Cart = preload("res://world/village/objects/gerobak.glb")

static func tag(body: Node3D, title: String, detail: String) -> void:
	body.set_meta("title",title)
	body.set_meta("detail",detail)

static func object(parent: Node3D, scene: PackedScene, at: Vector3, height: float, yaw: float, title: String, detail: String, trunk := false) -> StaticBody3D:
	var body:=StaticBody3D.new()
	parent.add_child(body)
	body.position=at
	body.rotation.y=yaw
	tag(body,title,detail)
	var art:=scene.instantiate() as Node3D
	body.add_child(art)
	var mesh:=art.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var bounds:=mesh.get_aabb()
	var factor := height/bounds.size.y
	art.scale*=factor
	art.position.y-=bounds.position.y*factor
	if trunk:
		P.collider(body,Vector3(0,height*.38,0),Vector3(.39,height*.76,.39))
		var crown:=Area3D.new()
		crown.collision_layer=4; crown.collision_mask=0
		body.add_child(crown)
		tag(crown,title,detail)
		var c:=CollisionShape3D.new()
		var shape:=SphereShape3D.new()
		shape.radius=minf(bounds.size.x*factor*.38,height*.26)
		c.position.y=height*.77;c.shape=shape
		crown.add_child(c)
	else:
		P.collider(body,Vector3.UP*height*.48,bounds.size*factor*Vector3(.87,.94,.87))
	return body

static func furnish(parent: Node3D) -> void:
	# Wati reaches the open front of the rack from the customer aisle.
	var shelf:=StaticBody3D.new()
	parent.add_child(shelf)
	shelf.position=Vector3(5.29,0,9.53)
	tag(shelf,"Rak teh warung","Kemasan teh sebelum diserahkan di meja layanan Wati.")
	for z: float in [-.34,.34]:
		for x: float in [-.09,.16]:
			P.box(shelf,Vector3(x,.70,z),Vector3(.025,1.40,.029),Color.WHITE).material_override=Wood
	for y: float in [.72,1.08,1.40]:
		P.box(shelf,Vector3(.032,y,0),Vector3(.34,.018,.75),Color.WHITE).material_override=Wood
		for z: float in [-.27,-.15,.24]:
			var kind:=posmod(roundi((z+y)*18),3)
			preload("res://world/village/warung_goods.gd").place(shelf,Vector3(.035,y+.01,z),Vector3(.108,.153,.068),kind,-PI*.5)

	P.collider(shelf,Vector3(.035,.70,0),Vector3(.27,1.40,.73))
	var pallet:=StaticBody3D.new()
	parent.add_child(pallet)
	pallet.position=Vector3(10.13,0,-4.57)
	tag(pallet,"Alas peti gudang","Tempat Agus mengambil dan menurunkan peti.")
	for x: float in [-.19,.19]:
		for z: float in [-.14,.14]:
			P.box(pallet,Vector3(x,.195,z),Vector3(.049,.39,.052),Color.WHITE).material_override=Wood
	for i in 4:
		P.box(pallet,Vector3(-.18+i*.12,.403,0),Vector3(.115,.037,.37),Color.WHITE).material_override=Wood
	P.collider(pallet,Vector3(0,.399,0),Vector3(.49,.041,.36))
	for data in [[Vector3(8.2,0,15.1),3.6,.9],[Vector3(-5.9,0,20.7),4.2,.3],[Vector3(-14.,0,3.),3.1,2.8],[Vector3(15.,0,-6.),3.9,1.7],[Vector3(15.,0,9.1),3.6,4.0],[Vector3(-16.,0,-8.9),3.8,3.2]]:
		object(parent,Banana,data[0],data[1],data[2],"Rumpun pisang","Daun pisang menaungi tepi pekarangan. Tandan tumbuh di bawah tajuk.",true)
	object(parent,Banyan,Vector3(-15.9,0,-1.8),6.3,1.8,"Beringin pekarangan","Pohon peneduh berakar gantung di sisi rumah barat.",true)
	object(parent,Banyan,Vector3(17.,0,14.),7.0,.65,"Beringin tepi desa","Tajuk pohon membentang di belakang warung.",true)
	object(parent,Cart,Vector3(3.1,0,5.8),.97,.38,"Gerobak hasil kebun","Gerobak kayu untuk membawa panen ke warung.")
	object(parent,Motor,Vector3(-5.35,0,-13.05),1.06,.68,"Motor bengkel","Motor bebek diparkir di samping meja kerja Budi.")
	object(parent,Cow,Vector3(-4.65,0,19.1),1.38,-.86,"Sapi pekarangan","Sapi berbulu cokelat berdiri di samping palung. Pagar bambu membatasi kandangnya.")
	var pen:=StaticBody3D.new()
	parent.add_child(pen); pen.position=Vector3(-5.30,0,20.55)
	tag(pen,"Kandang sapi","Naungan bambu, palung kayu dan pekarangan ternak.")
	for x: float in [-1.38,1.38]:
		for z: float in [-.33,1.56]:
			P.beam(pen,Vector3(x,0,z),Vector3(x,2.14,z),.064,Color("#87714f"))
		P.beam(pen,Vector3(x,.65,-.36),Vector3(x,.65,1.6),.045,Color("#ad8c55"))
	var roof:=P.box(pen,Vector3(0,2.11,.55),Vector3(3.4,.10,2.52),Color.WHITE)
	roof.material_override=Wood;roof.rotation.x=-.15
	P.collider(pen,Vector3(0,2.11,.55),Vector3(3.4,.12,2.52))
	for z: float in [-.43,-.07]:
		P.box(pen,Vector3(0,.56,z),Vector3(1.7,.22,.035),Color.WHITE).material_override=Wood
	for x: float in [-.78,.78]:
		P.box(pen,Vector3(x,.33,-.25),Vector3(.07,.49,.37),Color.WHITE).material_override=Wood
	P.collider(pen,Vector3(0,.45,-.25),Vector3(1.74,.51,.40))
