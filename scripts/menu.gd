extends Control
## Minimal main menu: one button per level. Attach to a full-rect Control.

@export var levels: Array[String] = ["res://levels/level_1.tscn"]


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(box)

	var title := Label.new()
	title.text = "RACING"
	title.add_theme_font_size_override("font_size", 64)
	box.add_child(title)

	for path in levels:
		var b := Button.new()
		b.text = path.get_file().get_basename().capitalize()
		b.pressed.connect(get_tree().change_scene_to_file.bind(path))
		box.add_child(b)

	var quit := Button.new()
	quit.text = "Quit"
	quit.pressed.connect(get_tree().quit)
	box.add_child(quit)
