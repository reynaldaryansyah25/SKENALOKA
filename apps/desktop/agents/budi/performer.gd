extends Node3D

const Person := preload("res://agents/budi/budi.glb")
var model: PackedScene = Person
var location_id := ""
var village_hour := 6.5
var skeleton: Skeleton3D
var joints := {}
var rest := {}
var flex_axes := {}
const REST_CURL := [.32, .65, .80, .95, 1.09]
var clock := 0.0
var stride := 0.0
const STRIDE_LENGTH := 1.06
var gait_weight := 0.0
var blend := 0.0
var station
var left_contact := Vector3.ZERO
var right_contact := Vector3.ZERO


func _ready() -> void:
	var mesh := model.instantiate()
	add_child(mesh)
	skeleton = mesh.find_children("*","Skeleton3D",true,false)[0]
	for i in skeleton.get_bone_count():
		var bone := String(skeleton.get_bone_name(i))
		joints[bone] = i
		rest[bone] = skeleton.get_bone_global_rest(i).origin
	for side: String in ["L", "R"]:
		var sign_x := 1.0 if side == "L" else -1.0
		for digit in range(1, 6):
			var prefix := "f%d" % digit
			var along: Vector3 = rest[prefix+"3"+side] - rest[prefix+"1"+side]
			var toward: Vector3 = rest["f31"+side] - rest["f11"+side] if digit == 1 else Vector3(-sign_x,-.50,-.50)
			flex_axes[prefix+side] = along.cross(toward).normalized()


func point(bone: String) -> Vector3:
	return skeleton.get_bone_global_pose(joints[bone]).origin


func aim(bone: String, child: String, toward: Vector3) -> void:
	var i: int = joints[bone]
	var par := skeleton.get_bone_parent(i)
	var parent_basis := skeleton.get_bone_global_pose(par).basis.orthonormalized()
	var line: Vector3 = rest[child] - rest[bone]
	var target := parent_basis.inverse() * (toward - point(bone))
	if target.length_squared() > 0.000001:
		skeleton.set_bone_pose_rotation(i,Quaternion(line.normalized(),target.normalized()))


func arm(side: String, contact: Vector3, direction: Vector3, curl: float,
		grip: Array = REST_CURL, dorsal := Vector3.ZERO) -> Vector3:
	var shoulder := "upperarm"+side
	var elbow := "forearm"+side
	var hand := "hand"+side
	var finger := "f31"+side
	var tip_offset: float = rest[hand].distance_to(rest[finger])
	var wrist := contact - direction * tip_offset
	var start := point(shoulder)
	var forward := (wrist-start).normalized()
	var upper: float = rest[elbow].distance_to(rest[shoulder])
	var lower: float = rest[hand].distance_to(rest[elbow])
	var d := clampf(start.distance_to(wrist),.02,upper+lower-.0002)
	var along := (d*d+upper*upper-lower*lower)/(2*d)
	var pole := Vector3(1 if side=="L" else -1,-.64,-.72).slide(forward).normalized()
	var mid := start+forward*along+pole*sqrt(maxf(0,upper*upper-along*along))
	aim(shoulder,elbow,mid)
	aim(elbow,hand,wrist)
	aim(hand,finger,point(hand)+direction)
	if dorsal.length_squared()>.0001:
		var axis := (point(finger)-point(hand)).normalized()
		var back: Vector3=(rest["f21"+side]-rest["f51"+side]).cross(rest["f33"+side]-rest[finger]).normalized()
		if (side=="L") != (back.x>0): back=-back
		var current_back := (skeleton.get_bone_global_pose(joints[hand]).basis*back).slide(axis)
		var desired_back := dorsal.slide(axis)
		if current_back.length_squared()>.001 and desired_back.length_squared()>.001:
			var turn := current_back.signed_angle_to(desired_back,axis)*blend
			var local_axis := skeleton.get_bone_global_pose(joints[elbow]).basis.inverse()*axis
			var hand_pose := skeleton.get_bone_pose_rotation(joints[hand])
			skeleton.set_bone_pose_rotation(joints[hand],Quaternion(local_axis.normalized(),turn)*hand_pose)
	for f in range(1,6):
		for n in range(1,4):
			var axis: Vector3 = flex_axes["f%d%s" % [f,side]]
			var amount := curl * lerpf(REST_CURL[f-1],grip[f-1],blend) * float([.77, 1.03, .61][n-1])
			skeleton.set_bone_pose_rotation(joints["f%d%d%s"%[f,n,side]],Quaternion(axis,amount))
	return point(finger)


func plant(side: String, at: Vector3) -> void:
	var thigh := "thigh"+side
	var shin := "shin"+side
	var ankle := "foot"+side
	var start := point(thigh)
	var d := start.distance_to(at)
	var forward := (at-start).normalized()
	var upper: float = rest[thigh].distance_to(rest[shin])
	var lower: float = rest[shin].distance_to(rest[ankle])
	d=clampf(d,.02,upper+lower-.0001)
	var along := (d*d+upper*upper-lower*lower)/(2*d)
	var knee := start + forward*along+Vector3.BACK.slide(forward).normalized()*sqrt(maxf(0,upper*upper-along*along))
	aim(thigh,shin,knee)
	aim(shin,ankle,at)
	skeleton.set_bone_pose_rotation(joints[ankle],skeleton.get_bone_global_pose(joints[shin]).basis.orthonormalized().get_rotation_quaternion().inverse())

# The support ankle travels backward in body space by the exact distance the
# root advances. During swing it returns smoothly while clearing the ground.
func advance_gait(delta: float, travel: float) -> void:
	stride=fposmod(stride+travel*TAU/STRIDE_LENGTH,TAU)
	gait_weight=move_toward(gait_weight,1. if travel>.00001 else 0.,delta*8.)

func step_target(side: String) -> Vector3:
	var foot: Vector3=rest["foot"+side]
	foot.x-=.083 if side=="L" else -.083
	var t:=fposmod(stride/TAU+(.5 if side=="R" else 0.),1.)
	var halfstep:=STRIDE_LENGTH*.25
	if t<.5:
		foot.z+=gait_weight*halfstep*(1.-4.*t)
	else:
		var u:=2.*t-1.
		foot.z+=gait_weight*halfstep*(-1.+2.*smoothstep(0.,1.,u))
		foot.y+=gait_weight*.078*sin(PI*u)*sin(PI*u)
	return foot

func grip_surface(side: String) -> void:
	for digit in range(1,6):
		var prefix := "f%d"%digit
		var distal := prefix+"3"+side
		var contact: Vector3=station.fingertip(side,digit,skeleton.to_global(point(distal)))
		place_digit(side,digit,skeleton.to_local(contact),Vector3.UP)

func place_digit(side: String, digit: int, target: Vector3, bend: Vector3) -> void:
	var prefix := "f%d"%digit
	var base := prefix+"1"+side
	var middle := prefix+"2"+side
	var distal := prefix+"3"+side
	var start := point(base)
	var line := (target-start).normalized()
	var upper: float=rest[base].distance_to(rest[middle])
	var lower: float=rest[middle].distance_to(rest[distal])
	var d:=clampf(start.distance_to(target),absf(upper-lower)+.0001,upper+lower-.0001)
	var along := (d*d+upper*upper-lower*lower)/(2.*d)
	var arch:=bend.slide(line).normalized()
	var joint:=start+line*along+arch*sqrt(maxf(0.,upper*upper-along*along))
	aim(base,middle,joint)
	aim(middle,distal,target)

func present(delta: float, travel: float, action: String, at_bench: bool) -> void:
	if not skeleton: return
	var working := action=="work" and at_bench and travel<0.00001
	blend = move_toward(blend,1.0 if working else 0.0,delta*5.0)
	clock += delta * (.91 if village_hour>=18.5 or village_hour<5. else 1.) if working else 0.0
	advance_gait(delta,travel)
	var walk := 1.0 if travel>.00001 else 0.0
	# Imported meshes face +Z while the village presenter's forward direction is -Z.
	rotation.y = lerp_angle(rotation.y, PI*0.5-get_parent().rotation.y if at_bench and not walk else PI, minf(1,delta*15))
	for i in skeleton.get_bone_count():
		skeleton.reset_bone_pose(i)
	skeleton.set_bone_pose_rotation(joints.chest,Quaternion(Vector3.RIGHT, .30*blend))
	var pelvis:=skeleton.get_bone_rest(joints.hips).origin
	skeleton.set_bone_pose_position(joints.hips,pelvis-Vector3.UP*(.014+.055*gait_weight))
	var inspection := smoothstep(1.8,2.5,fmod(clock,3.2))*(1.-smoothstep(2.6,3.2,fmod(clock,3.2)))
	var look := -.11 if village_hour>=10. and village_hour<16. else (.14 if village_hour>=16. else 0.)
	skeleton.set_bone_pose_rotation(joints.head,Quaternion(Vector3.UP,look*inspection*blend)*Quaternion(Vector3.RIGHT,(.04+.14*sin(clock*1.7))*blend))
	if station and at_bench: station.pose(clock,working)
	for side in ["L","R"]:
		var sign_x := 1.0 if side=="L" else -1.0
		var swing := sin(stride)*sign_x*walk
		plant(side,step_target(side))
		var casual := Vector3(sign_x*.232, .80, .095+ swing*.15)
		if not walk and action=="eat" and side=="R":
			casual = Vector3(-.05,1.41,.245)
		elif not walk and action in ["buy_food","collect_food"]:
			casual = Vector3(sign_x*.20,1.04,.33)
		var target := casual
		if blend>0.0 and station:
			var dst: Vector3 = station.brace if side=="L" else station.grip
			target = casual.lerp(skeleton.to_local(station.to_global(dst)),blend)
		var dir := Vector3(sign_x*.04,-.99,.06).lerp(Vector3(-sign_x*.22,-.79,.56).normalized(),blend).normalized()
		var reached := arm(side,target,dir,lerpf(.18,1.02 if side=="R" else .52,blend))
		if blend>.99 and working: grip_surface(side)
		if side=="L": left_contact=skeleton.to_global(reached)
		else: right_contact=skeleton.to_global(reached)
	if station and not at_bench: station.wrench.visible=false
