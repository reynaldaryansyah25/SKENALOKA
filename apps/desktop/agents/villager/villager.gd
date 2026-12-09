extends Node3D

## Presenter visual. Sumber sampel dapat diganti saat integrasi Python.
@onready var animation: AnimationPlayer = $AnimationPlayer
@onready var rig: Node3D = $Rig
@onready var left_sole: Marker3D = $Rig/LeftLeg/Knee/Sole
@onready var right_sole: Marker3D = $Rig/RightLeg/Knee/Sole


var performer
var at_bench := false


func _ready() -> void:
	animation.mixer_applied.connect(plant_support_foot)


func plant_support_foot() -> void:
	if animation.current_animation == &"walk":
		var lowest := minf(left_sole.global_position.y, right_sole.global_position.y)
		rig.position.y += global_position.y - lowest


func camera_anchor() -> Vector3:
	return to_global(Vector3(rig.position.x, 0, rig.position.z))


func present_position(sample: Vector3, delta: float, activity: String = "idle") -> void:
	var travel := sample - position
	position = sample
	if performer: performer.present(delta, travel.length(), activity, at_bench)
	if travel.length_squared() < 0.0000001:
		var clip := &"activity" if activity in ["eat", "work", "buy_food", "collect_food"] else &"idle"
		if animation.current_animation != clip:
			animation.play(clip, 0.12)
		return
	var heading := atan2(-travel.x, -travel.z)
	rotation.y = rotate_toward(rotation.y, heading, delta * 6.0)
	if animation.current_animation != &"walk":
		animation.play(&"walk", 0.12)
