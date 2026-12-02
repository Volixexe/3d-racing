class_name RaceUI
extends CanvasLayer
## HUD (lap, position, time, speed), countdown and results panel.
## Built in code, so no scene is needed: the Level creates it.

var menu_scene := ""

var _hud: Label
var _center: Label
var _results: PanelContainer
var _results_text: Label


func _ready() -> void:
	_hud = Label.new()
	_hud.position = Vector2(20, 20)
	_hud.add_theme_font_size_override("font_size", 24)
	add_child(_hud)

	_center = Label.new()
	_center.add_theme_font_size_override("font_size", 72)
	_center.set_anchors_preset(Control.PRESET_CENTER)
	_center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_center.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_center)

	_results = PanelContainer.new()
	_results.set_anchors_preset(Control.PRESET_CENTER)
	_results.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_results.grow_vertical = Control.GROW_DIRECTION_BOTH
	_results.visible = false
	add_child(_results)

	var box := VBoxContainer.new()
	_results.add_child(box)
	_results_text = Label.new()
	_results_text.add_theme_font_size_override("font_size", 28)
	box.add_child(_results_text)
	var back := Button.new()
	back.text = "Back to menu"
	back.pressed.connect(func(): get_tree().change_scene_to_file(menu_scene))
	box.add_child(back)


func show_countdown(time_left: float) -> void:
	if time_left > 0.0:
		_center.text = str(ceili(time_left))
	else:
		_center.text = "GO!"
		get_tree().create_timer(1.0).timeout.connect(func(): _center.text = "")


func update_hud(p: Player, position: int, count: int, total_laps: int) -> void:
	_hud.text = "Lap %d/%d\nPos %d/%d\n%s\n%d km/h" % [
		mini(p.lap + 1, total_laps), total_laps,
		position, count,
		format_time(p.race_time),
		int(p.vehicle.speed() * 3.6),
	]


func show_results(standings: Array[Player]) -> void:
	var lines: Array[String] = ["RESULTS", ""]
	for i in standings.size():
		var p := standings[i]
		lines.append("%d.  %s   %s" % [i + 1, p.player_name,
				format_time(p.race_time) if p.finished else "DNF"])
	_results_text.text = "\n".join(lines)
	_results.visible = true
	_hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


static func format_time(t: float) -> String:
	return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]
