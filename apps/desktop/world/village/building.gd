@tool
extends StaticBody3D

const P := preload("res://world/village/parts.gd")
const ROOF := preload("res://world/village/roof.gdshader")
const WOOD := Color("#694c36")
const FRAMES := Color("#473c31")
const STONE := Color("#958d79")

@export_enum("Rumah", "Kios", "Gudang", "Bengkel") var kind := 0
@export var plaster := Color("#e1c798")
@export var roof_color := Color("#aa5740")
@export var plan := Vector2(5.4,4.2)
@export var hipped_roof := false
@export var roof_rise := 1.32
@export_enum("Kapur", "Papan", "Gedek", "Roster") var facade := 0
@export var entrance_x := 0.0
@export var porch_fraction := 1.0


func _ready() -> void:
	set_meta("title", ["Rumah desa","Warung Sari","Gudang pangan","Bengkel Jaya"][kind])
	set_meta("detail", ["Rumah berteras di Desa Lembah.", "Kios pangan tempat Wati melayani pembeli.", "Tempat penyimpanan pangan desa.", "Bengkel tempat Budi menyetel dan menguji roda."][kind])
	if kind==0:
		set_meta("title",String(name).to_snake_case().replace("_"," ").capitalize())
		set_meta("detail", "Rumah beratap %s. %s" % ["limasan" if hipped_roof else "pelana",
			["Dinding kapur dan jendela krepyak menghadap teras.","Dinding papan bertumpu pada kaki pasangan batu.",
			"Panel gedek diapit bilah kayu di atas kaki dinding kapur.","Lubang angin terakota menerangi serambi."][facade]])
	var width := 6.4 if kind == 2 else plan.x
	var depth := plan.y
	var eave := 3.05
	P.box(self, Vector3(0, 0.13, 0.2), Vector3(width + 0.35, 0.26, depth + 0.9), STONE)
	var wall := ShaderMaterial.new()
	wall.shader=preload("res://world/village/materials/limewash.gdshader")
	wall.set_shader_parameter("plaster_map",preload("res://world/village/materials/plastered_wall_04_diffuse.jpg"))
	wall.set_shader_parameter("weathering",preload("res://world/village/materials/kapur-terkelupas.webp"))
	wall.set_shader_parameter("plaster_normal",preload("res://world/village/materials/plastered_wall_04_nor_gl.jpg"))
	wall.set_shader_parameter("pigment",Color.WHITE.lerp(plaster,.65))
	if kind in [1,3]:
		# Open service bay with actual side walls, reveals and a recessed rear wall.
		var aperture := 3.8 if kind == 3 else 3.35
		var pier := (width-aperture)*.5
		for side: int in [-1,1]:
			P.box(self,Vector3(side*(width*.5-.095),1.62,0),Vector3(.19,2.8,depth),plaster).material_override=wall
			P.box(self,Vector3(side*(width-pier)*.5,1.62,depth*.5-.10),Vector3(pier,2.8,.20),plaster).material_override=wall
		P.box(self,Vector3(0,2.80,depth*.5-.1),Vector3(aperture,.44,.2),plaster).material_override=wall
		P.box(self,Vector3(0,1.62,-depth*.5+.10),Vector3(width,2.8,.2),plaster).material_override=wall
		P.box(self,Vector3(0,2.99,0),Vector3(width,.095,depth),WOOD).material_override=preload("res://world/village/materials/boards.tres")
	else:
		var walls := P.box(self, Vector3(0, 1.62, 0), Vector3(width, 2.8, depth), plaster)
		walls.material_override = preload("res://world/village/materials/boards.tres") if facade==1 else wall
		if kind==0 and facade in [1,2]:
			add_cladding(width,depth,facade)
	P.collider(self, Vector3(0, 1.53, 0), Vector3(width, 3.06, depth))
	P.collider(self, Vector3(0, 0.13, 0.2), Vector3(width + 0.35, 0.26, depth + 0.9))
	var roof := Node3D.new()
	add_child(roof)
	roof.scale.y = roof_rise/1.32
	roof.position.y = eave*(1.0-roof.scale.y)
	var hip_roof := hipped_roof or kind==1
	var gable := PrismMesh.new()
	gable.size = Vector3(depth, 1.32, width)
	if not hip_roof: P.place(roof, gable, Vector3(0, eave + 0.63, 0), P.material(plaster)).rotation.y = PI / 2
	var run := depth / 2 + 0.46
	var pitch := atan2(1.32, depth / 2)
	for side: int in [-1, 1]:
		var panel := P.box(roof, Vector3(0, 4.37 - tan(pitch) * run / 2, side * run / 2),
			Vector3(width + 0.8, 0.13, run / cos(pitch)), roof_color)
		panel.visible=not hip_roof
		panel.position.y-=.069
		panel.rotation.x = pitch * side
		panel.material_override = preload("res://world/village/materials/tiles.tres")
		preload("res://world/village/tile_courses.gd").lay(roof,width+.8,run/cos(pitch),pitch,side,roof_color,hip_roof)
		P.box(roof, Vector3(0, 4.37 - tan(pitch) * run, side * run),
			Vector3(width + 0.82, 0.16, 0.10), WOOD)
	var ridge := (width+.8)*.5-run if hip_roof else width*.5+.45
	preload("res://world/village/tile_courses.gd").ridge(roof,Vector3(-ridge,4.46,0),Vector3(ridge,4.46,0),.132)
	if hip_roof:
		for end: int in [-1,1]:
			var hip:=Node3D.new()
			roof.add_child(hip)
			hip.position.x=ridge*end
			hip.rotation.y=end*PI*.5
			preload("res://world/village/tile_courses.gd").lay(hip,2*run,run/cos(pitch),pitch,1,roof_color,true)
			for corner: int in [-1,1]:
				preload("res://world/village/tile_courses.gd").ridge(roof,Vector3(end*ridge,4.45,0),Vector3(end*(ridge+run),4.45-run*tan(pitch),corner*run),.12)
	var front := depth / 2 + 0.015
	if kind == 3:
		var bounce := OmniLight3D.new()
		bounce.position = Vector3(0,2.45,4.80)
		bounce.light_color = Color("#ffeddb")
		bounce.light_energy = .65
		bounce.omni_range = 4.0
		add_child(bounce)
	if kind == 0:
		door(entrance_x, front, 0.95)
		for side: float in [-1., 1.]:
			var bay := absf(side*width*.5 - entrance_x)-.56
			if bay>1.48: shutters(entrance_x+side*(.56+bay*.52),front+.028)
		if facade==3:
			for column in 6:
				var x := (column-2.5)*.22 + (.96 if entrance_x<=0 else -.96)
				P.box(self,Vector3(x,2.54,front+.034),Vector3(.219,.177,.069),Color("#b17956"))
				P.box(self,Vector3(x,2.54,front+.075),Vector3(.137,.092,.018),Color("#41382b"))
	else:
		var opening := 3.8 if kind == 3 else 3.35
		if kind == 2:
			P.box(self, Vector3(0, 1.37, front), Vector3(opening, 2.15, 0.09), FRAMES)
		if kind == 1:
			kiosk_counter(front)
		elif kind == 2:
			door(0.0, front + 0.08, 2.7)
			for j in 2:
				for i in 4-j:
					sack(Vector3(-2.47+.30*i+.12*j,.48+.30*j,front+.43+.10*sin(i)),i+4*j)
		else:
			workshop(front-.67)
		var titles := ["", "WARUNG  SARI", "GUDANG  PANGAN", "BENGKEL  JAYA"]
		P.box(self, Vector3(0, 2.46, front + 1.61), Vector3(opening + 0.42, 0.42, 0.14), FRAMES).material_override=preload("res://world/village/materials/boards.tres")
		P.sign_text(self, titles[kind], Vector3(0, 2.46, front + 1.69), 0.27)
	# Teras beratap dengan tiang. Tapak layanan ada di sisi luar teras.
	var porch_width := width*porch_fraction
	var porch_x := clampf(entrance_x,-(width-porch_width)*.5,(width-porch_width)*.5)
	var porch_size := Vector3(porch_width + 0.12, 0.10, 1.72)
	var porch := P.box(self, Vector3(porch_x, 2.56, front + 0.78), porch_size, roof_color.lightened(0.08))
	porch.material_override = preload("res://world/village/materials/boards.tres")
	if kind in [1,3] or facade in [1,3]: preload("res://world/village/joinery.gd").zinc(self,porch_width+.28,porch.position)
	porch.rotation.x = 0.16
	P.collider(self, porch.position, porch_size).rotation.x = porch.rotation.x
	for side: int in [-1, 1]:
		var base := Vector3(porch_x+(porch_width * 0.5 - 0.12) * side, 0, front + 1.48)
		P.beam(self, base, base + Vector3.UP * 2.48, 0.065, WOOD)
		if kind==0 and facade in [1,2]:
			P.beam(self,base+Vector3.UP*1.90,base+Vector3(-side*.39,2.41,0),.047,WOOD)
		P.collider(self, base + Vector3.UP * 1.24, Vector3(0.14, 2.48, 0.14))
		# Jendela samping terlihat dari persimpangan.
		var side_wall := Node3D.new()
		add_child(side_wall)
		side_wall.position = Vector3(side * (width * 0.5 + 0.012), 0, 0)
		side_wall.rotation.y = side * PI / 2
		var wood:=preload("res://world/village/materials/boards.tres")
		P.box(side_wall,Vector3(0,1.65,-.004),Vector3(1.53,1.13,.10),Color("#302e26"))
		for x in [-.76,0.,.76]:
			P.box(side_wall,Vector3(x,1.65,.058),Vector3(.075,1.19,.085),FRAMES).material_override=wood
		for h in [1.09,2.21]:
			P.box(side_wall,Vector3(0,h,.064),Vector3(1.64,.078,.11),FRAMES).material_override=wood
		var faded:=wood.duplicate() as StandardMaterial3D
		faded.albedo_color=Color("#758878") if kind%2==0 else Color("#a68b6b")
		for half in [-1.,1.]:
			for slat in 8:
				var board:=P.box(side_wall,Vector3(.38*half,1.17+slat*.132,.089),Vector3(.66,.135,.042),WOOD)
				board.rotation.x=-.41
				board.material_override=faded
		P.box(side_wall,Vector3(0,1.049,.115),Vector3(1.70,.069,.23),STONE).material_override=wood



func add_cladding(width: float, depth: float, style: int) -> void:
	var wood := preload("res://world/village/materials/boards.tres")
	if style==2:
		var woven := StandardMaterial3D.new()
		woven.albedo_texture=preload("res://world/village/materials/anyaman-warung.webp")
		woven.albedo_color=Color("#b79c78")
		woven.uv1_triplanar=true
		woven.uv1_scale=Vector3(.8,.8,.8)
		woven.roughness=.95
		P.box(self,Vector3(0,1.84,0),Vector3(width+.015,2.28,depth+.015),WOOD).material_override=woven
		for x: float in [-width*.5,0.,width*.5]:
			for side: float in [-1.,1.]:
				P.box(self,Vector3(x,1.85,side*depth*.5),Vector3(.085,2.31,.067),WOOD).material_override=wood
	for y: float in [.61,2.92]:
		P.box(self,Vector3(0,y,0),Vector3(width+.064,.083,depth+.064),WOOD).material_override=wood
	if style==1:
		P.box(self,Vector3(0,.39,0),Vector3(width+.052,.45,depth+.052),STONE)

func shutters(x: float, z: float) -> void:
	preload("res://world/village/joinery.gd").shutters(self,x,z)
	P.box(self, Vector3(x, 1.62, z), Vector3(1.24, 1.17, 0.10), FRAMES)
	for side in [-1, 1]:
		P.box(self, Vector3(x + side * 0.29, 1.62, z + 0.07),
			Vector3(0.51, 0.99, 0.07), Color("#647e70"))


func door(x: float, z: float, width: float) -> void:
	P.box(self, Vector3(x, 1.31, z), Vector3(width + 0.15, 2.2, 0.10), FRAMES)
	P.box(self, Vector3(x, 1.27, z + 0.07), Vector3(width, 2.07, 0.08), WOOD).material_override=preload("res://world/village/materials/boards.tres")
	for i in range(1, 5):
		P.box(self, Vector3(x - width / 2 + width * i / 5, 1.27, z + 0.115),
			Vector3(0.023, 2.05, 0.02), FRAMES)


func kiosk_counter(z: float) -> void:
	var boards = preload("res://world/village/materials/boards.tres")
	var goods = preload("res://world/village/warung_goods.gd")
	for x: float in [-1.83,1.83]:
		for dz: float in [.48,1.10]:
			P.box(self,Vector3(x,.36,z+dz),Vector3(.085,.72,.085),WOOD).material_override = boards
	for i in 4:
		P.box(self,Vector3(0,.74,z+.47+i*.19),Vector3(3.90,.065,.186),WOOD).material_override = boards
	for x: float in [-1.80,1.80]:
		P.box(self,Vector3(x,.22,z+1.38),Vector3(.085,.44,.18),WOOD)
	P.box(self,Vector3(0,.47,z+1.38),Vector3(3.87,.075,.28),WOOD).material_override = boards
	var paint:=StandardMaterial3D.new()
	paint.albedo_texture=preload("res://world/village/materials/papan-warung.webp")
	paint.roughness=.86
	paint.normal_enabled=true
	paint.normal_texture=preload("res://world/village/materials/brown_planks_03_nor_gl.jpg")
	paint.normal_scale=.43
	for j in 6:
		var slat:=P.box(self,Vector3(-1.42+j*.567,.64,z+.22),Vector3(.56,.75,.50),Color.WHITE)
		slat.material_override=paint
	P.box(self,Vector3(0,1.052,z+.22),Vector3(3.54,.075,.64),WOOD).material_override=boards
	for level in 3:
		var h:=.67+level*.45
		P.box(self,Vector3(0,h,z-.73),Vector3(3.42,.052,.38),WOOD).material_override=boards
		for i in 11:
			var x:=-1.44+i*.28
			var kind:=(i+level*3)%4
			var high:=.19+.083*absf(sin(i*1.73+level))
			goods.place(self,Vector3(x,h+.027,z-.68),Vector3(.19,high,.15),kind,.32*sin(i*4.1))
	for i in 7:
		var kind:=4 if i in [0,6] else 3
		var wide:=.32 if kind==4 else .185
		goods.place(self,Vector3(-1.42+i*.46,1.091,z+.24),Vector3(wide,.18 if kind==4 else .253,wide),kind,float(i)*.7)
	# Sachet strips hang individually under the lintel in front of the darker shelves.
	for i in 8:
		var x:=-1.38+i*.175
		P.beam(self,Vector3(x,2.62,z+.16),Vector3(x,2.43,z+.16),.003,Color("#7b7154"))
		for j in 3:
			goods.place(self,Vector3(x,2.40-j*.118,z+.17),Vector3(.113,.132,.039),(i+j)%3,.15*sin(i))


func workshop(z: float) -> void:
	var wood = preload("res://world/village/materials/boards.tres")
	P.box(self,Vector3(0,1.64,z+.07),Vector3(3.15,1.25,.10),WOOD).material_override = wood
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#b3aaa0")
	metal.roughness=.49
	metal.metallic=.51
	for i in 7:
		var x := -1.29+i*.18
		var top := 2.12-float(i%2)*.04
		var circle := TorusMesh.new()
		circle.outer_radius=.045
		circle.inner_radius=.027
		circle.rings=16
		circle.ring_segments=6
		P.place(self,circle,Vector3(x,top,z+.165),metal).rotation.x=PI/2
		var length := .18+.023*i
		var handle := P.box(self,Vector3(x,top-length*.52,z+.167),Vector3(.028,length,.013),Color.WHITE)
		handle.material_override=metal
		for side: int in [-1,1]:
			P.beam(self,Vector3(x,top-length,z+.167),Vector3(x+side*.024,top-length-.043,z+.167),.009,Color("#95958e"))
	P.box(self, Vector3(0, .94, z + .27), Vector3(3.6,.12,.59),WOOD).material_override=wood
	for i in 6:
		var jar:=CylinderMesh.new()
		jar.bottom_radius=.079 if i%2 else .058
		jar.top_radius=jar.bottom_radius
		jar.height=.14+.03*(i%3)
		jar.radial_segments=16
		jar.rings=0
		P.place(self,jar,Vector3(.38+i*.185,1.0+jar.height/2,z+.28),P.material(Color("#787263").darkened(i*.057)))
	for x: float in [1.0,1.55]:
		var tire := TorusMesh.new()
		tire.inner_radius = 0.24
		tire.outer_radius = 0.32
		tire.rings = 32
		tire.ring_segments = 10
		P.place(self, tire, Vector3(x, 0.58, z + 0.20), P.material(Color("#353632"))).rotation.x = 1.44

func sack(at: Vector3, index: int) -> void:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fibre:=StandardMaterial3D.new()
	fibre.albedo_color=Color("#c3ac83").darkened(.044*(index%3))
	fibre.roughness=.96
	fibre.albedo_texture=preload("res://world/village/materials/plastered_wall_04_diffuse.jpg")
	tool.set_material(fibre)
	var bands: Array[PackedVector3Array]=[]
	for j in 9:
		var band:=PackedVector3Array()
		var h:=j/8.
		var r:=.5+.54*pow(sin(PI*h),.45)
		for i in 33:
			var a:=TAU*i/32.
			var crease:=1.+.057*sin(8*a+index+h*3.)+.03*sin(13*a-h*4.)
			band.append(Vector3(.21*cos(a)*r*crease,(h-.5)*.36,.32*sin(a)*r*crease))
		bands.append(band)
	for j in 8:
		for i in 32:
			for k: Vector2i in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i,j+1),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				tool.set_uv(Vector2(k.x/32.,k.y/8.));tool.add_vertex(bands[k.y][k.x])
	tool.generate_normals()
	var bag:=P.place(self,tool.commit(),at,null)
	bag.rotation.y=.36*sin(index*2.4)
	P.box(self,at+Vector3.UP*.179,Vector3(.22,.015,.30),Color("#ae9b75"))
