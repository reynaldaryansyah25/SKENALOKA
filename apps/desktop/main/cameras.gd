extends Node3D

signal mode_changed(caption: String)
signal resident_picked(id: String)
signal place_picked(title: String, detail: String)
var tactical = preload("res://main/tactical.gd").new()

const WALK_SPEED := 3.2
const LOOK_SENSITIVITY := 0.0025

@onready var explorer: CharacterBody3D = $Explorer
@onready var eyes: Camera3D = $Explorer/Eyes
@onready var pivot: Node3D = $Follow
@onready var spring: SpringArm3D = $Follow/SpringArm3D
@onready var chase: Camera3D = $Follow/SpringArm3D/Camera3D
@onready var villager: Node3D = get_node_or_null("../Villager")
var mode_caption := "Jelajah"
var following := false
var orbit_yaw := 0.0
var target_name := "Sari"


func _ready() -> void:
	add_child(tactical)
	tactical.fov = 54
	tactical.near = .055
	eyes.make_current()


func set_caption(caption: String) -> void:
	mode_caption = caption
	mode_changed.emit(caption)


func explore() -> void:
	following=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	eyes.make_current()
	set_caption("Jelajah")

func follow_selected() -> void:
	if not is_instance_valid(villager): return
	following=true
	orbit_yaw=0
	pivot.global_position=villager.camera_anchor()+Vector3.UP*1.23
	pivot.rotation.y=villager.rotation.y
	chase.make_current()
	set_caption("Mengikuti " + target_name)

func rooftops() -> void:
	following = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tactical.global_position = Vector3(-0.48,6.73,20.65)
	var at := Vector3(0.26,1.24,1.9)
	tactical.set_orbit_center(at)
	tactical.activate(at)
	set_caption("Taktis")


func enter_tactical() -> void:
	if tactical.current and mode_caption == "Taktis": return
	following = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tactical.activate(villager.camera_anchor()+Vector3.UP if villager else Vector3.UP)
	set_caption("Taktis")


func toggle_tactical() -> void:
	if tactical.current:
		explore()
	else:
		enter_tactical()


func tour_budi() -> void:
	var budi = get_node_or_null("../Residents/warga-04")
	if not budi: return
	following = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tactical.tour(budi)
	set_caption("Taktis - Budi")


func portrait_budi() -> void:
	var budi = get_node_or_null("../Residents/warga-04")
	if not budi or not budi.performer: return
	following = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tactical.portrait(budi)
	set_caption("Potret Budi")


func portrait_selected() -> void:
	if villager and not get_parent().get("selected_id") in ["",null] and villager.get("performer"):
		following=false
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		tactical.portrait(villager)
		set_caption("Potret " + target_name)
	else: portrait_budi()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_T:
			toggle_tactical()
			return
		if event.keycode == KEY_B:
			tour_budi()
			return
		if event.keycode == KEY_P:
			portrait_selected()
			return
	if tactical.current and tactical.navigate(event): return
	if event.is_action_pressed(&"change_camera"):
		if not is_instance_valid(villager):
			return
		following = not following
		if following:
			orbit_yaw = 0.0
			pivot.global_position = villager.camera_anchor() + Vector3.UP * 1.23
			pivot.rotation.y = villager.rotation.y
			chase.make_current()
		else:
			eyes.make_current()
		set_caption("Mengikuti " + target_name if following else "Jelajah")
	elif event.is_action_pressed(&"route_debug"):
		$"../Village/Roads".toggle_debug()
	elif event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var camera := get_viewport().get_camera_3d()
		var pixel: Vector2 = get_viewport().get_visible_rect().size / 2 if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else event.position
		var origin := camera.project_ray_origin(pixel)
		var ray := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(pixel) * 80, 5)
		ray.collide_with_areas = true
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.has("collider") and hit.collider.has_meta("agent_id"):
			if tactical.current: tactical.set_orbit_center(hit.collider.global_position+Vector3.UP*.28)
			resident_picked.emit(hit.collider.get_meta("agent_id"))
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			return
		if hit.has("collider") and hit.collider.has_meta("title"):
			if tactical.current: tactical.set_orbit_center(hit.position+hit.normal*.18)
			place_picked.emit(hit.collider.get_meta("title"),hit.collider.get_meta("detail"))
			return
		if not tactical.current: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		turn(-event.screen_relative * LOOK_SENSITIVITY)


func turn(angles: Vector2) -> void:
	if following:
		orbit_yaw = wrapf(orbit_yaw + angles.x, -PI, PI)
		spring.rotation.x = clampf(spring.rotation.x + angles.y, -1.0, 0.18)
	else:
		explorer.rotate_y(angles.x)
		eyes.rotation.x = clampf(eyes.rotation.x + angles.y, -1.25, 1.25)


func set_target(actor: Node3D, display_name: String) -> void:
	villager = actor
	target_name = display_name
	if following and actor != null:
		set_caption("Mengikuti " + display_name)
	elif actor == null:
		following = false
		eyes.make_current()
		set_caption("Jelajah")


func _physics_process(delta: float) -> void:
	if tactical.current: return
	var look := Input.get_vector(&"look_right", &"look_left", &"look_down", &"look_up")
	turn(look * 1.65 * delta)
	if following:
		pivot.global_position = villager.camera_anchor() + Vector3.UP * 1.23
		pivot.rotation.y = lerp_angle(pivot.rotation.y, villager.rotation.y + orbit_yaw,
			1.0 - exp(-7.0 * delta))
		return
	var move := Input.get_vector(&"walk_left", &"walk_right", &"walk_forward", &"walk_back")
	var direction := explorer.basis * Vector3(move.x, 0, move.y)
	var speed := WALK_SPEED * (1.7 if Input.is_action_pressed(&"walk_fast") else 1.0)
	explorer.velocity.x = direction.x * speed
	explorer.velocity.z = direction.z * speed
	explorer.velocity.y -= 9.8 * delta
	explorer.move_and_slide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
