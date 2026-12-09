extends Node

## Koreografi visual lokal untuk Phase 1. Tidak memiliki run atau tick simulasi.
const STOPS: Array[StringName] = [&"ladang", &"bengkel", &"gudang", &"kios"]
const SPEED_MPS := 1.35
const REST_SECONDS := 1.6

@onready var roads = $"../Village/Roads"
@onready var villager = $"../Villager"
var path: PackedVector3Array
var next_point := 1
var destination := 0
var at_rest := 0.0


func _ready() -> void:
	path = roads.path_between(&"selatan", STOPS[0])
	villager.position = path[0]


func _physics_process(delta: float) -> void:
	var sample: Vector3 = villager.position
	if at_rest > 0:
		at_rest -= delta
		if at_rest <= 0:
			var origin := STOPS[destination]
			destination = (destination + 1) % STOPS.size()
			path = roads.path_between(origin, STOPS[destination])
			next_point = 1
	else:
		sample = sample.move_toward(path[next_point], SPEED_MPS * delta)
		if sample.is_equal_approx(path[next_point]):
			next_point += 1
			if next_point == path.size():
				at_rest = REST_SECONDS
	villager.present_position(sample, delta)
