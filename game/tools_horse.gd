extends SceneTree
## Draws the horse again and keeps him in horse.res, and the sheriff in sheriff.res: godot --headless --path . -s res://tools_horse.gd


func _initialize() -> void:
	var t := Time.get_ticks_msec()
	var err := ResourceSaver.save(load("res://horse.gd").new().build(), "res://horse.res", ResourceSaver.FLAG_COMPRESS)
	print("horse.res ", error_string(err), " in ms ", Time.get_ticks_msec() - t)
	err = ResourceSaver.save(load("res://sheriff.gd").new().build(), "res://sheriff.res", ResourceSaver.FLAG_COMPRESS)
	print("sheriff.res ", error_string(err), " in ms ", Time.get_ticks_msec() - t)
	quit()
