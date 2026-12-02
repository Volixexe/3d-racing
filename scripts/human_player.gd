class_name HumanPlayer
extends Player
## Keyboard/mouse player with an orbit camera.
## Scene: HumanPlayer (Node, this script)
##          └ origin (Node3D)          - follows the car, rotates left/right
##              └ pivot (Node3D)       - rotates up/down
##                  └ Camera3D         - place at about (0, 2, -6)

@export var debug := true
var _debug_timer := 0.0

@export var mouse_sensitivity := 0.2
@export var steer_speed := 2.5        # rad/s
@export var camera_return_delay := 1.5  # s without mouse input before camera swings behind car

@onready var origin: Node3D = $origin
@onready var pivot: Node3D = $origin/pivot
@onready var camera: Camera3D = $origin/pivot/Camera3D

var _mouse_idle := 0.0


func _ready() -> void:
	super()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	snap_camera()


## Put the camera straight behind the car (call after moving the car).
func snap_camera() -> void:
	origin.global_position = vehicle.global_position
	origin.rotation.y = vehicle.global_rotation.y


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE \
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
				else Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		origin.rotate_y(deg_to_rad(-event.relative.x * mouse_sensitivity))
		pivot.rotation.x = clampf(
				pivot.rotation.x + deg_to_rad(event.relative.y * mouse_sensitivity), -0.6, 0.4)
		_mouse_idle = 0.0


func _physics_process(delta: float) -> void:
	super(delta)
	if debug:
		_debug_print(delta)
	_update_camera(delta)

	if not racing or finished:
		vehicle.reset_controls(delta)
		if finished:
			vehicle.apply_brake(vehicle.max_brake)
		return

	var handbrake := Input.is_action_pressed("Handbrake")
	var throttle := Input.get_axis("Backward", "Forward")
	var steer_input := Input.get_axis("Right", "Left")
	var forward_speed := vehicle.linear_velocity.dot(vehicle.forward())
	# pressing against the direction of travel brakes first, then reverses
	if throttle != 0.0 and signf(throttle) != signf(forward_speed) and absf(forward_speed) > 1.0:
		vehicle.accelerate(0.0)
		vehicle.apply_brake(vehicle.max_brake)
	else:
		vehicle.accelerate(throttle * vehicle.max_engine_force)
		vehicle.apply_brake(0.0)
	
	var target := steer_input * vehicle.max_steering_angle
	vehicle.steer(move_toward(vehicle.steering, target, steer_speed * delta))
	vehicle.set_handbrake(handbrake, steer_input, delta)


func _update_camera(delta: float) -> void:
	origin.global_position = vehicle.global_position
	_mouse_idle += delta
	if _mouse_idle > camera_return_delay:
		var t := 1.0 - exp(-3.0 * delta)
		origin.rotation.y = lerp_angle(origin.rotation.y, vehicle.global_rotation.y, t)
		pivot.rotation.x = lerpf(pivot.rotation.x, 0.0, t)
	var target := vehicle.global_position + Vector3.UP
	if not camera.global_position.is_equal_approx(target):
		camera.look_at(target)
		
func _debug_print(delta: float) -> void:
	_debug_timer += delta
	if _debug_timer < 0.5:
		return
	_debug_timer = 0.0

	var contact := 0
	var traction := 0
	for w in vehicle.find_children("*", "VehicleWheel3D"):
		if w.is_in_contact():
			contact += 1
		if w.use_as_traction:
			traction += 1

	print("racing=%s finished=%s | input throttle=%.2f steer=%.2f | engine=%.0f brake=%.1f steering=%.2f | speed=%.1f | wheels contact=%d traction=%d" % [
		racing, finished,
		Input.get_axis("Backward", "Forward"), Input.get_axis("Right", "Left"),
		vehicle.engine_force, vehicle.brake, vehicle.steering,
		vehicle.speed(),
		contact, traction,
	])
