class_name Player
extends Node
## Base class for anything that drives a Vehicle3D (human, AI, later network).
## Tracks race state: lap, time, checkpoints. The vehicle is a child of this node.

signal lap_completed(player: Player, lap: int)
signal race_finished(player: Player)

@export var player_name := "Player"
@export var vehicle: Vehicle3D

var lap := 0                # completed laps
var race_time := 0.0
var finished := false
@export var racing := false         # set true by the Level when the countdown ends
var next_checkpoint := 1    # index 0 = finish line; cars spawn just past it


func _ready() -> void:
	add_to_group("players")
	if vehicle == null:  # allow placing a car as child in the editor
		for c in get_children():
			if c is Vehicle3D:
				vehicle = c
				break


func _physics_process(delta: float) -> void:
	if racing and not finished:
		race_time += delta


func set_vehicle(v: Vehicle3D) -> void:
	if vehicle and vehicle != v:
		vehicle.queue_free()
	vehicle = v
	if v.get_parent() == null:
		add_child(v)


## Called by the Level when this player's car enters checkpoint `index`.
## Checkpoints must be passed in order, so shortcuts don't count.
func pass_checkpoint(index: int, checkpoint_count: int, total_laps: int) -> void:
	if finished or not racing or index != next_checkpoint:
		return
	next_checkpoint = (index + 1) % checkpoint_count
	if index == 0:  # crossed the finish line after all other checkpoints
		lap += 1
		lap_completed.emit(self, lap)
		if lap >= total_laps:
			finished = true
			race_finished.emit(self)
