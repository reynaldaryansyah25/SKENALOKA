extends Node3D

const P = preload("res://world/village/parts.gd")
const CENTRE := Vector3(0, 0.915, 0.425)
const BOLT := Vector3(-0.052, 0.989, 0.407)
var wheel := Node3D.new()
var wrench := Node3D.new()
var grip := Vector3.ZERO
var brace := Vector3.ZERO


func material(color: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


func ring(parent: Node3D, centre: Vector3, radius: float, section: float, surface: Material) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - section
	mesh.outer_radius = radius + section
	mesh.rings = 80
	mesh.ring_segments = 12
	P.place(parent, mesh, centre, surface)


func rod(parent: Node3D, a: Vector3, b: Vector3, r: float, surface: Material, sides := 12) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = a.distance_to(b)
	mesh.radial_segments = sides
	mesh.rings = 0
	var n := P.place(parent, mesh, (a+b)*0.5, surface)
	n.quaternion = Quaternion(Vector3.UP, (b-a).normalized())


func _ready() -> void:
	var iron := material(Color("#63615a"), 0.48, 0.76)
	var steel := material(Color("#bbbdba"), 0.34, 0.77)
	var scratches:=FastNoiseLite.new()
	scratches.frequency=.17
	var finish:=NoiseTexture2D.new()
	finish.width=128
	finish.height=128
	finish.noise=scratches
	finish.as_normal_map=true
	finish.seamless=true
	steel.normal_enabled=true
	steel.normal_texture=finish
	steel.normal_scale=.115
	var wood := Color("#91704e")
	for i in range(5):
		var top := P.box(self, Vector3((i-2)*0.187,0.843,0.50),Vector3(0.183,0.052,0.77), wood.lightened(0.025*i))
		top.material_override = preload("res://world/village/materials/boards.tres")
	for x: float in [-0.39,0.39]:
		for z: float in [0.24,0.83]:
			P.box(self,Vector3(x,0.414,z),Vector3(0.055,0.83,0.055),Color("#494742"))
		P.box(self,Vector3(x,0.33,0.54),Vector3(.045,.045,.64),wood)
	var cuts := FastNoiseLite.new()
	cuts.frequency = .095
	var rubber := material(Color("#292724"),.83)
	var grain := NoiseTexture2D.new()
	grain.width=128
	grain.height=128
	grain.seamless=true
	grain.as_normal_map=true
	grain.noise=cuts
	rubber.normal_enabled=true
	rubber.normal_texture=grain
	rubber.normal_scale=.42
	add_child(wheel)
	wheel.position = CENTRE
	ring(wheel,Vector3.ZERO,0.258,0.039,rubber)
	tread(rubber)
	ring(wheel,Vector3.UP*.028,.266,.002,rubber)
	ring(wheel,Vector3.UP*.032,.254,.0018,rubber)
	ring(wheel,Vector3.UP*0.006,0.218,0.012,iron)
	ring(wheel,Vector3.UP*0.021,0.223,0.005,steel)
	rod(wheel,Vector3.DOWN*.032,Vector3.UP*.052,.067,iron,40)
	for i in 32:
		var a := TAU*i/32
		var d := Vector3(cos(a),0,sin(a))
		var n := Vector3(cos(a+0.43),0,sin(a+0.43))
		rod(wheel,n*.06+Vector3.UP*(.035 if i%2==0 else -.015),d*.218,.0029,steel,6)
	for i in 6:
		var axis := Vector3(cos(i*TAU/6),0,sin(i*TAU/6))
		rod(wheel,axis*.049+Vector3.UP*.049,axis*.049+Vector3.UP*.065,.009,steel,6)
	for h in [.042,.055]:
		ring(wheel,Vector3.UP*h,.064,.004,steel)
	rod(wheel,Vector3.UP*.054,Vector3.UP*.067,.024,iron,20)
	ring(wheel,Vector3.UP*.068,.022,.005,steel)
	rod(self,BOLT-Vector3.UP*.035,BOLT,.013,steel,6)
	add_child(wrench)
	wrench.position = BOLT
	ring(wrench, Vector3.ZERO, .019, .006, steel)
	var handle := P.box(wrench,Vector3(-.102,0,0),Vector3(.177,.009,.016),Color.WHITE)
	handle.material_override = steel
	for s: float in [-1,1]:
		rod(wrench,Vector3(-.187,0,0),Vector3(-.202,0,s*.015),.008,steel)
		rod(wrench,Vector3(-.202,0,s*.015),Vector3(-.221,0,s*.016),.007,steel)
	pose(0,true)


func pose(t: float, working: bool) -> void:
	var u := fmod(t,3.6)/3.6
	var phase := fmod(minf(u,.72)/.36,1.0)
	var turn := -.23+.63*(smoothstep(.04,.50,phase)-smoothstep(.57,.96,phase))
	wrench.position.y = BOLT.y+.009*sin(smoothstep(.56,.97,phase)*PI)
	wrench.rotation.y = turn
	wrench.visible = working
	wheel.rotation.y = smoothstep(.73,.99,u)*TAU
	grip = wrench.position + Basis(Vector3.UP,turn)*Vector3(-.146,.016,0)
	var a := -0.27 + smoothstep(.72,.90,u)*.45 - smoothstep(.90,1,u)*.45
	brace = CENTRE + Vector3(cos(a)*.254,.047,sin(a)*.254)

# Distal pads rest against opposite faces of the steel handle or the rubber tyre.
# Project the posed digit onto the actual moving prop in its own local coordinates.
func fingertip(side: String, digit: int, posed: Vector3) -> Vector3:
	if side=="R":
		var at:=wrench.to_local(posed)
		var sign_z:=1.0 if digit==1 else -1.0
		return wrench.to_global(Vector3(clampf(at.x,-.184,-.067),.002,sign_z*.011))
	var angle:=atan2(brace.z-CENTRE.z,brace.x-CENTRE.x)
	# The pads fan tangentially across the near quadrant instead of folding into
	# the axle. The thumb rests on the inside wall, the other digits outside.
	var offset: float=[-.045,-.16,-.22,-.26,-.29][digit-1]
	var radial:=Vector3(cos(angle+offset),0,sin(angle+offset))
	var arc:=1.89 if digit==1 else .76
	return to_global(CENTRE+radial*(.258+.042*cos(arc))+Vector3.UP*.042*sin(arc))

# Shallow, staggered chevrons follow the curved shoulder of the tyre.
func tread(rubber: Material) -> void:
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(rubber)
	for j in 100:
		for row in 4:
			var side:=(row-1.5)*.61
			for corner: Vector2 in [Vector2(0,0),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(0,1),Vector2(1,1)]:
				var angle:=TAU*(j+.43*corner.x+.24*corner.y*signf(side)+.31*posmod(row,2))/100.
				var arc:=side+(corner.y-.5)*.52
				var radial:=Vector3(cos(angle),0,sin(angle))
				var n:=radial*cos(arc)+Vector3.UP*sin(arc)
				mesh.set_normal(n)
				mesh.set_uv(Vector2(angle,arc))
				mesh.add_vertex(radial*.258+n*(.0396+.0018*corner.y))
	var tread_mesh:=MeshInstance3D.new()
	tread_mesh.mesh=mesh.commit()
	wheel.add_child(tread_mesh)
