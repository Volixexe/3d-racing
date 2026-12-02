class_name Level
extends Node3D
## Runs a race: spawns players, countdown, checkpoints/laps, standings, results.
## Scene: Level (Node3D, this script)
##          ├ Track (Path3D, closed loop)  └ CSGPolygon3D (mode Path, use_collision on)
##          ├ Checkpoints (Node3D)  └ 0_Finish, 1_..., 2_... (Area3D + CollisionShape3D, in driving order)
##          ├ SpawnPoints (Marker3D nodes in group "spawn_points", just past the finish line)
##          └ ground, sky, trees...

signal race_started
signal race_over(standings: Array[Player])

@export var track: Path3D
@export var total_laps := 3
@export var countdown := 3.0
@export var human_scene: PackedScene     # HumanPlayer.tscn
@export var ai_scene: PackedScene        # AIPlayer.tscn
@export var vehicle_scenes: Array[PackedScene] = []  # car scenes with Vehicle3D root
@export var ai_count := 3
@export_file("*.tscn") var menu_scene := "res://menu.tscn"

var checkpoints: Array[Area3D] = []
var players: Array[Player] = []
var human: Player
var ui: RaceUI

var _countdown_left := 0.0
var _start_offset := 0.0   # track offset of the finish line
var _over := false


func _ready() -> void:
	ui = RaceUI.new()
	ui.menu_scene = menu_scene
	add_child(ui)

	checkpoints.assign($Checkpoints.get_children())
	_start_offset = track.curve.get_closest_offset(track.to_local(checkpoints[0].global_position))
	for i in checkpoints.size():
		checkpoints[i].body_entered.connect(_on_checkpoint_entered.bind(i))

	_spawn_players()
	_countdown_left = countdown


func _spawn_players() -> void:
	var spawns := get_tree().get_nodes_in_group("spawn_points")
	spawns.sort_custom(func(a, b): return a.name < b.name)
	var count := mini(1 + ai_count, spawns.size())

	for i in count:
		var p: Player = (human_scene if i == 0 else ai_scene).instantiate()
		var v: Vehicle3D = vehicle_scenes[i % vehicle_scenes.size()].instantiate()

		# place the car before it enters the tree; +Z (its nose) along the track
		var pos := (spawns[i] as Node3D).global_position
		v.transform = Transform3D(Basis.looking_at(-get_track_direction(pos), Vector3.UP), pos)

		p.player_name = "You" if i == 0 else "CPU %d" % i
		p.set_vehicle(v)
		var ai := p as AIPlayer
		if ai:
			ai.set_track(track)
			ai.lane_offset = (i % 3 - 1) * 1.5  # spread AIs over the road
		p.race_finished.connect(_on_player_finished)
		add_child(p)
		players.append(p)

	human = players[0]


func _physics_process(delta: float) -> void:
	if _countdown_left > 0.0:
		_countdown_left -= delta
		ui.show_countdown(_countdown_left)
		if _countdown_left <= 0.0:
			for p in players:
				p.racing = true
			race_started.emit()

	if not _over:
		ui.update_hud(human, get_standings().find(human) + 1, players.size(), total_laps)


func _on_checkpoint_entered(body: Node3D, index: int) -> void:
	var p := body.get_parent() as Player
	if body is Vehicle3D and p:
		p.pass_checkpoint(index, checkpoints.size(), total_laps)


func _on_player_finished(p: Player) -> void:
	# end when the human finishes (AIs still racing count as DNF) or everyone is done
	if _over:
		return
	if p == human or players.all(func(x): return x.finished):
		_over = true
		var standings := get_standings()
		ui.show_results(standings)
		race_over.emit(standings)


## Players sorted by race position.
func get_standings() -> Array[Player]:
	var list: Array[Player] = players.duplicate()
	list.sort_custom(_is_ahead)
	return list


func _is_ahead(a: Player, b: Player) -> bool:
	if a.finished != b.finished:
		return a.finished
	if a.finished:
		return a.race_time < b.race_time
	return _progress(a) > _progress(b)


## Total distance along the track: full laps + position on the current lap.
func _progress(p: Player) -> float:
	var length := track.curve.get_baked_length()
	var offset := track.curve.get_closest_offset(track.to_local(p.vehicle.global_position))
	return p.lap * length + fposmod(offset - _start_offset, length)


## Direction the track runs at a world position.
func get_track_direction(at: Vector3) -> Vector3:
	var curve := track.curve
	var offset := curve.get_closest_offset(track.to_local(at))
	var a := track.to_global(curve.sample_baked(offset, true))
	var b := track.to_global(curve.sample_baked(fposmod(offset + 0.5, curve.get_baked_length()), true))
	return (b - a).normalized()
