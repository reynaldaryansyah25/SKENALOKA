extends "res://agents/budi/performer.gd"

const Props = preload("res://agents/residents/work_props.gd")
const JOBS = {"sari":"ladang","joko":"ladang","wati":"kios","dewi":"gudang","agus":"gudang"}
const DURATION = {"sari":4.8,"joko":4.4,"wati":4.1,"dewi":4.0,"agus":4.6}
# Thumb to little finger, left then right. Each shape seats on its own prop.
const GRIPS = {
	"sari": [[.83,.96,1.07,1.16,1.13], [.78,1.06,1.14,1.20,1.18]],
	"joko": [[.56,.64,.91,1.12,1.21], [.91,.73,.60,.93,1.04]],
	"wati": [[.68,.61,.76,.84,.90], [.78,.55,.68,.82,1.01]],
	"dewi": [[.48,.33,.52,.78,.86], [1.07,.98,.88,1.26,1.29]],
	"agus": [[.35,.86,1.14,1.24,1.17], [.36,.88,1.16,1.20,1.15]],
}
var resident := ""
var item: Node3D
var pencil: Node3D
var targets := [Vector3.ZERO,Vector3.ZERO]
var feet := [Vector3.ZERO,Vector3.ZERO]
var phase := 0.0

func _ready() -> void:
	super()
	item=Props.create(resident)
	add_child(item)
	item.hide()
	if resident=="dewi":
		pencil=Node3D.new()
		add_child(pencil)
		Props.P.beam(pencil,Vector3.ZERO,Vector3(.015,.117,-.021),.0035,Color("#89672e"))
		pencil.hide()

func present(delta: float, travel: float, action: String, _at_bench: bool) -> void:
	if not skeleton: return
	var walking := travel>.00001
	var active: bool = not walking and location_id==JOBS[resident] and (action=="work" or (action=="collect_food" and resident in ["sari","joko","agus","dewi"]) or (action=="buy_food" and resident=="wati"))
	blend=move_toward(blend,1.0 if active else 0.0,delta*5)
	advance_gait(delta,travel)
	if active: clock+=delta*(.91 if village_hour>=18 or village_hour<5 else 1.)
	phase=fmod(clock/DURATION[resident],1.)
	var lift := smoothstep(.16,.53,phase)*(1.-smoothstep(.70,.98,phase))
	var reach := sin(phase*PI)
	var crouch := 0.0
	var bend := 0.0
	var gaze := 0.0
	var offset := Vector3(0,1.05,.29)
	var left := Vector3(.04,0,0)
	var right := Vector3(-.035,0,0)
	item.rotation=Vector3.ZERO
	match resident:
		"sari":
			crouch=.31*(1.-lift)+.06
			bend=.74-.45*lift
			offset=Vector3(0,.54+.48*lift,.32-.055*lift)
		"joko":
			crouch=.08*reach
			bend=.43*reach
			gaze=.23*sin(TAU*phase)
			offset=Vector3(.007,1.00+.18*lift,.30)
			left=Vector3(.003,0,0); right=Vector3(-.032,.12-.045*lift,0)
		"wati":
			gaze=.52*cos(TAU*phase)
			offset=Vector3(-.17+.19*lift,1.26-.25*lift,.32-.08*lift)
			left=Vector3(.051,-.045,0);right=Vector3(-.053,.014,0)
		"dewi":
			offset=Vector3(.04,1.09,.30)
			item.rotation.x=-.47
			gaze=.48*(1.-lift)
			left=Vector3(.102,.002,.022);right=Vector3(-.04+.039*sin(phase*TAU*3),.057,.025+.055*lift)
		"agus":
			crouch=.34*(1.-lift)
			bend=.58-.34*lift
			offset=Vector3(.060*sin(phase*TAU),.55+.51*lift,.35+.038*lift)
			left=Vector3(.203,.100,.018);right=Vector3(-.203,.100,.018)
	# Direct the visible pause within the current job using recorded village time.
	# The renderer cannot choose a destination, consume an item or start a new action.
	if active:
		var glance:=sin(PI*smoothstep(.55,.93,phase))
		if village_hour>=10. and village_hour<16.:
			gaze+=glance*{"sari":-.28,"joko":.21,"wati":-.33,"dewi":.31,"agus":-.24}[resident]
		elif village_hour>=16. and village_hour<18.5:
			gaze+=glance*{"sari":.30,"joko":-.27,"wati":.39,"dewi":-.25,"agus":.19}[resident]
		elif village_hour>=18.5 or village_hour<5.:
			bend+=.075*glance
			gaze*=.73
	for i in skeleton.get_bone_count(): skeleton.reset_bone_pose(i)
	rotation.y=lerp_angle(rotation.y,PI if not active else ({"sari":0.0,"joko":.17,"wati":PI*.5,"dewi":2.12,"agus":-1.97}[resident]-get_parent().rotation.y),minf(1,delta*12))
	var pelvis: Vector3=skeleton.get_bone_rest(joints.hips).origin
	skeleton.set_bone_pose_position(joints.hips,pelvis-Vector3.UP*(crouch*blend+(.014+.055*gait_weight)))
	skeleton.set_bone_pose_rotation(joints.chest,Quaternion(Vector3.RIGHT,bend*blend))
	skeleton.set_bone_pose_rotation(joints.head,Quaternion(Vector3.UP,gaze*blend)*Quaternion(Vector3.RIGHT,(.13+.22*reach)*blend))
	item.visible=blend>.05
	item.position=offset
	if pencil:
		pencil.visible=item.visible
		pencil.position=item.transform*Vector3(right.x+.003,.015,right.z+.012)
	for j in 2:
		var side: String=["L","R"][j]
		var sign_x := 1.0 if j==0 else -1.0
		var swing := sin(stride)*sign_x if walking else 0.
		plant(side,step_target(side))
		feet[j]=skeleton.to_global(point("foot"+side)-Vector3.UP*(rest["foot"+side].y+.003))
		var casual := Vector3(.226*sign_x,.81,.085-swing*.12)
		if action=="eat" and j==1: casual=Vector3(-.085,1.43,.235)
		targets[j]=item.transform*(left if j==0 else right)
		var dir := Vector3(-.17*sign_x,-.78,.60).normalized() if active else Vector3.DOWN
		var dorsal := Vector3(sign_x,.18,.12)
		if resident=="dewi" or resident=="wati":
			dorsal=Vector3(.25,-.85,-.24) if j==0 else Vector3(-.55,.71,.19)
		var reached := arm(side,casual.lerp(targets[j],blend),dir,.25+.59*blend,GRIPS[resident][j],dorsal)
		if active and blend>.001:
			if resident=="agus":
				for digit in range(1,6):
					var rim := Vector3(.18*sign_x,.081,.016+(digit-3)*.017)
					if digit==1: rim=Vector3(.204*sign_x,.057,.067)
					touch_prop(side,digit,item.to_global(rim))
			elif resident=="dewi" and j==1:
				touch_prop(side,1,pencil.to_global(Vector3(.003,.033,-.006)))
				touch_prop(side,2,pencil.to_global(Vector3(.006,.043,-.008)))
			elif resident=="wati":
				var packet_y := -.046 if j==0 else .011
				touch_prop(side,1,item.to_global(Vector3(sign_x*.049,packet_y,.027)))
				touch_prop(side,2,item.to_global(Vector3(sign_x*.048,packet_y+.008,-.026)))
			elif resident=="sari" or resident=="joko":
				var stems: Vector3=left if j==0 else right
				stems.x *= .65
				touch_prop(side,1,item.to_global(stems+Vector3(0,0,.010)))
				touch_prop(side,2,item.to_global(stems+Vector3(0,.011,-.010)))
		if j==0: left_contact=skeleton.to_global(reached)
		else: right_contact=skeleton.to_global(reached)

func touch_prop(side: String, digit: int, contact: Vector3) -> void:
	var prefix := "f%d" % digit
	var start := point(prefix+"1"+side)
	var bend := point(prefix+"2"+side)-start
	var target := point(prefix+"3"+side).lerp(skeleton.to_local(contact),blend)
	place_digit(side,digit,target,bend.normalized())
