extends Camera3D

# Coordinates in metres. The tour enters the actual workshop along the road graph.
var focus := Vector3(0,1.1,0)
var distance := 9.0
var pitch := .38
var yaw := 0.15
var elapsed := -1.0
var subject: Node3D
var route := Curve3D.new()
var sight := Curve3D.new()
var bench_tour := false
var portrait_subject: Node3D
var clearance:=SphereShape3D.new()
var probe:=PhysicsShapeQueryParameters3D.new()

func _ready() -> void:
	clearance.radius=.105
	probe.shape=clearance
	probe.collision_mask=1


func activate(at: Vector3) -> void:
	portrait_subject = null
	fov = 54
	focus = at
	elapsed = -1
	make_current()
	orbit()


func set_orbit_center(at: Vector3) -> void:
	portrait_subject=null
	elapsed=-1
	var offset:=global_position-at
	if offset.length()<.12: return
	focus=at
	distance=offset.length()
	yaw=atan2(offset.x,offset.z)
	pitch=asin(clampf(offset.y/distance,-1,1))

func orbit() -> void:
	var dir := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var dest := focus + dir*distance
	probe.transform=Transform3D(Basis.IDENTITY,focus)
	probe.motion=dest-focus
	var space:=get_world_3d().direct_space_state
	var limit:=space.cast_motion(probe)
	if limit.size()==2 and limit[0]<1.:
		dest=focus+probe.motion*maxf(.0,limit[0]-.002)
	var ray := PhysicsRayQueryParameters3D.create(focus,dest+dir*.09,1)
	ray.hit_from_inside=true
	var hit := space.intersect_ray(ray)
	if not hit.is_empty():
		var safe:=maxf(.015,focus.distance_to(hit.position)-.135)
		dest=focus+dir*safe
	global_position = dest
	global_position.y = maxf(global_position.y,0.22)
	if global_position.distance_to(focus)>.04: look_at(focus)


func tour(actor: Node3D) -> void:
	portrait_subject = null
	fov = 54
	subject = actor
	elapsed = 0
	make_current()
	route.clear_points()
	sight.clear_points()
	var stand := actor.camera_anchor() as Vector3
	bench_tour = actor.at_bench
	var positions := [Vector3(-.48,6.73,20.65),Vector3(-.25,3.9,18.4),Vector3(.35,1.7,15.7),
		Vector3(.18,1.61,6),Vector3(.12,1.7,-2),Vector3(-.35,1.72,-8.5),stand+Vector3(2.1,1.50,.68)]
	var aims := [Vector3(.26,1.24,1.9),Vector3(.58,1.19,3.1),Vector3(.39,1.53,2.1),
		Vector3(-1.6,1.32,-5),stand+Vector3.UP*1.1,stand+Vector3.UP*1.23,stand+Vector3(.14,1.24,0)]
	for i in positions.size():
		var a: Vector3 = (positions[mini(i+1,positions.size()-1)]-positions[maxi(0,i-1)])*.15
		var b: Vector3 = (aims[mini(i+1,aims.size()-1)]-aims[maxi(0,i-1)])*.15
		route.add_point(positions[i],-a,a)
		sight.add_point(aims[i],-b,b)
	sample_tour(0)


func sample_tour(t: float) -> void:
	if not is_instance_valid(subject): return
	if t <= 8:
		var fraction := clampf(t/8,0,1)
		var cursor := fraction*(route.point_count-1)
		var i := mini(int(cursor),route.point_count-2)
		global_position = route.sample(i,cursor-i)
		look_at(sight.sample(i,cursor-i))
		return
	var at: Vector3 = subject.camera_anchor()
	var u := smoothstep(9.6,18.,t)
	var angle := atan2(.68,2.1)+TAU*u
	var r := lerpf(2.207,1.04,smoothstep(8.,10.5,t))
	var portrait := smoothstep(8.,9.4,t)*(1.0-smoothstep(10.,11.6,t))
	var target := at+Vector3(.14 if bench_tour else 0.0,lerpf(1.24,1.29,smoothstep(9,11,t))+.23*portrait,0)
	var eye := at+Vector3(cos(angle)*r,1.5+sin(u*PI)*.21+.12*portrait,sin(angle)*r)
	var detail := smoothstep(18.,21.,t)
	var work_target := at+Vector3(.39,1.01,0)
	focus = target.lerp(work_target if bench_tour else at+Vector3.UP*1.55,detail)
	var close := at+Vector3(.98,1.54,.32)
	eye = eye.lerp(close,detail)
	var diff := eye-focus
	distance = diff.length()
	pitch = asin(diff.y/distance)
	yaw = atan2(diff.x,diff.z)
	orbit()


func portrait(actor: Node3D) -> void:
	elapsed = -1
	portrait_subject = actor.performer
	var rig: Skeleton3D = portrait_subject.skeleton
	var head:=rig.get_bone_global_pose(rig.find_bone("head"))
	focus=rig.to_global(head*Vector3(0,.025,.075))
	var pose: Basis=rig.global_basis*head.basis.orthonormalized()
	var space:=get_world_3d().direct_space_state
	# A shelf can cover the mouth even when the ray to the eyes is clear.
	for radius: float in [.96,.72,.57]:
		for angle: float in [-.235,.32,-.63,.68,-.98,1.0]:
			var offset:=pose*Vector3(sin(angle),.04,cos(angle)).normalized()*radius
			var eye:=focus+offset
			if eye.y<.22: continue
			var visible_face:=true
			for marker: Vector3 in [Vector3(0,-.038,.021),Vector3(-.052,.016,0),Vector3(.052,.016,0)]:
				var ray:=PhysicsRayQueryParameters3D.create(focus+pose*marker,eye,1)
				if not space.intersect_ray(ray).is_empty():
					visible_face=false
					break
			if visible_face:
				fov=30.0 if is_equal_approx(radius,.96) else rad_to_deg(2.*atan(.96*tan(deg_to_rad(15.))/radius))
				distance=radius
				yaw=atan2(offset.x,offset.z)
				pitch=asin(clampf(offset.y/radius,-1.,1.))
				make_current()
				follow_face()
				return
	# A user can still orbit out of a confined service bay.
	distance=.65
	fov=44
	yaw=atan2(pose.z.x,pose.z.z)
	pitch=.05
	make_current()
	follow_face()


func follow_face() -> void:
	var rig: Skeleton3D = portrait_subject.skeleton
	var head := rig.get_bone_global_pose(rig.find_bone("head"))
	focus = rig.to_global(head * Vector3(0,.025,.075))
	orbit()


func _process(delta: float) -> void:
	if current and is_instance_valid(portrait_subject): follow_face()
	if current and elapsed>=0:
		elapsed += delta
		sample_tour(elapsed)
		if elapsed>=22: elapsed=-1


func navigate(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			elapsed=-1
			distance=clampf(distance*(0.85 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.18),.55,42)
			orbit()
			return true
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			elapsed=-1
			yaw -= event.relative.x*.006
			pitch=clampf(pitch+event.relative.y*.006,-.36,1.43)
		elif event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			portrait_subject = null
			elapsed=-1
			var shift: Vector3=(-global_basis.x*event.relative.x+Vector3.FORWARD.rotated(Vector3.UP,yaw)*event.relative.y)*distance*.0018
			probe.transform=Transform3D(Basis.IDENTITY,focus)
			probe.motion=shift
			var hit:=get_world_3d().direct_space_state.cast_motion(probe)
			focus+=shift*(hit[0] if hit.size()==2 else 0.)
			focus.y=maxf(focus.y,.18)
		else: return false
		orbit()
		return true
	return false
