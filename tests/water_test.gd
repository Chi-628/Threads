extends Node


func _ready() -> void:
	var main = load("res://demo3d/main_3d.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.2, true).timeout

	main._water_active = true
	main._water_count = 0
	main._objective_override = "目标：去湖边取水（0/2）"
	main._update_objective()
	var before: String = main._objective.text

	main._water_count = 1
	main._refresh_water_objective()
	var after: String = main._objective.text
	print("water_before=", before, " water_after=", after)

	if not after.contains("1/2"):
		printerr("WATER TEST FAIL: 第一次取水后目标没有变成 1/2")
		get_tree().quit(1)
		return

	print("WATER TEST PASSED")
	get_tree().quit(0)
