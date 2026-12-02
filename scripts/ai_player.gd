class_name AIPlayer
extends Player
## Computer driver: follows the track's Path3D, brakes before corners
## based on how tight they are, and reverses out when stuck.

@export var lane_offset := 0.0         # m left (+) / right (-) of the center line
@export var steer_gain := 1.5
@export var look_ahead_min := 4.0      # m ahead when slow
@export var look_ahead_time := 0.5     # s ahead at current speed
@export var max_speed := 40.0          # m/s on straights
@export var max_lateral_accel := 8.0   # grip in corners: higher = faster, more sliding
@export var brake_decel := 10.0        # how hard it can brake (m/s²): lower = brakes earlier
@export var scan_distance := 80.0      # m ahead to look for corners

var track: Path3D

var _stuck_time := 0.0
var _reverse_time := 0.0


func set_track(t: Path3D) -> AIPlayer:
	track = t
	return self


func _physics_process(delta: float) -> void:
	super(delta)
	if track == null or not racing or finished:
		vehicle.reset_controls(delta)
		if finished:
			vehicle.apply_brake(vehicle.max_brake)
		return

	var length := track.curve.get_baked_length()
	var offset := track.curve.get_closest_offset(track.to_local(vehicle.global_position))
	var angle := _angle_to_target(offset, length)

	# stuck: reverse for a moment
	if _reverse_time > 0.0:
		_reverse_time -= delta
		vehicle.apply_brake(0.0)
		vehicle.accelerate(-vehicle.max_engine_force * 0.6)
		vehicle.steer(-angle * steer_gain)
		return
	_stuck_time = _stuck_time + delta if vehicle.speed() < 1.0 else 0.0
	if _stuck_time > 2.0:
		_stuck_time = 0.0
		_reverse_time = 1.5
		return

	vehicle.steer(angle * steer_gain)

	# speed control: brake if faster than the upcoming corners allow
	var target := _target_speed(offset, length)
	var speed := vehicle.speed()
	if speed > target:
		vehicle.accelerate(0.0)
		vehicle.apply_brake(clampf((speed - target) / 5.0, 0.0, 1.0) * vehicle.max_brake)
	else:
		vehicle.apply_brake(0.0)
		vehicle.accelerate(vehicle.max_engine_force)


## Angle to a point ahead on the track; + = target to the left.
func _angle_to_target(offset: float, length: float) -> float:
	var dist := maxf(look_ahead_min, vehicle.speed() * look_ahead_time)
	var xf := track.curve.sample_baked_with_rotation(fposmod(offset + dist, length), true)
	var target := track.to_global(xf.origin + xf.basis.x * lane_offset)
	var local := vehicle.global_basis.inverse() * (target - vehicle.global_position)
	return atan2(local.x, local.z)  # car faces +Z, so +X is its left


## Fastest speed that still lets the car make every corner within scan_distance.
func _target_speed(offset: float, length: float) -> float:
	var step := 4.0
	var best := max_speed
	var prev := _dir_at(offset, length)
	var d := step
	while d <= scan_distance:
		var dir := _dir_at(offset + d, length)
		var turn := prev.angle_to(dir)
		prev = dir
		if turn > 0.001:
			var radius := step / turn
			var v_corner := sqrt(max_lateral_accel * radius)
			var dist_to_corner := d - step
			# speed we can have now and still brake down to v_corner in time
			best = minf(best, sqrt(v_corner * v_corner + 2.0 * brake_decel * dist_to_corner))
		d += step
	return best


## Horizontal direction of the track at an offset.
func _dir_at(o: float, length: float) -> Vector3:
	var a := track.curve.sample_baked(fposmod(o, length), true)
	var b := track.curve.sample_baked(fposmod(o + 1.0, length), true)
	var dir := b - a
	dir.y = 0.0
	return dir.normalized()
