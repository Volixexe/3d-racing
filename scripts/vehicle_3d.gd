class_name Vehicle3D
extends VehicleBody3D
## Any car in the game. Holds the car's limits and exposes a small control API
## that players (human or AI) call. Attach to the root of every car scene.

@export var vehicle_name := "Vehicle"
@export var max_steering_angle := 0.5  # radians (~29°)
@export var max_engine_force := 800.0
@export var max_brake := 10.0

@export_group("Handbrake / Drift")
@export var handbrake_force := 15.0
@export var drift_grip := 1.0          # rear wheel_friction_slip while sliding
@export var straight_angle := 5.0      # deg: below this the drift ends (full grip)
@export var slide_angle := 25.0        # deg: above this the rear stays at drift_grip
@export var min_drift_speed := 3.0     # m/s: below this the drift always ends
@export var drift_assist := 0.0        # extra yaw while drifting (arcade), try 0.5-2

var _rear_wheels: Array[VehicleWheel3D] = []
var _rear_grip := {}                   # wheel -> original friction
var _drifting := false

func _ready() -> void:
	add_to_group("vehicles")
	for w: VehicleWheel3D in find_children("*", "VehicleWheel3D"):
		if not w.use_as_steering:
			_rear_wheels.append(w)
			_rear_grip[w] = w.wheel_friction_slip



func accelerate(amount: float) -> void:
	engine_force = clampf(amount, -max_engine_force, max_engine_force)


func steer(angle: float) -> void:
	steering = clampf(angle, -max_steering_angle, max_steering_angle)


func apply_brake(amount: float) -> void:
	brake = clampf(amount, 0.0, max_brake)


## Let go of all pedals; steering eases back to center.
func reset_controls(delta: float) -> void:
	engine_force = 0.0
	brake = 0.0
	steering = lerpf(steering, 0.0, 1.0 - exp(-10.0 * delta))


## VehicleBody3D drives along its local +Z axis.
func forward() -> Vector3:
	return global_basis.z


func speed() -> float:
	return linear_velocity.length()

## Slip angle at the rear axle in degrees: 0 = rolling straight, 90 = fully sideways.
func slip_angle() -> float:
	if _rear_wheels.is_empty():
		return 0.0
	var rear := Vector3.ZERO
	for w in _rear_wheels:
		rear += w.global_position
	rear /= _rear_wheels.size()
	# velocity of the rear axle, including the car's rotation
	var v := linear_velocity + angular_velocity.cross(rear - global_position)
	var local := global_basis.inverse() * v
	return rad_to_deg(atan2(absf(local.x), absf(local.z)))


func is_drifting() -> bool:
	return _drifting


## Call every physics frame AFTER accelerate()/apply_brake(),
## because the body's brake overwrites the per-wheel brake.
func set_handbrake(on: bool, steer_input: float, _delta: float) -> void:
	var angle := slip_angle()
	if on and speed() > min_drift_speed:
		_drifting = true
	elif angle < straight_angle or speed() < min_drift_speed:
		_drifting = false

	# 0 = full grip, 1 = drift grip
	var slide := 0.0
	if on:
		slide = 1.0
	elif _drifting:
		slide = smoothstep(straight_angle, slide_angle, angle)

	for w in _rear_wheels:
		var normal: float = _rear_grip[w]
		w.wheel_friction_slip = lerpf(normal, drift_grip, slide)
		if on:
			w.brake = handbrake_force

	if drift_assist > 0.0 and _drifting and speed() > 5.0:
		apply_torque(global_basis.y * steer_input * drift_assist * mass)
