extends Node

## 一次性验证：从出生点按住 W，是否能沿地形走到 NPC 面前。


func _ready() -> void:
	var packed: PackedScene = load("res://demo3d/main_3d.tscn")
	var scene: Node3D = packed.instantiate()
	add_child(scene)
	await get_tree().create_timer(1.0, true).timeout

	var player: Player3D = scene._player
	var npc: Npc3D = scene._npc
	var start := player.global_position
	print("start=", start, " npc=", npc.global_position)

	var event := InputEventKey.new()
	event.physical_keycode = KEY_W
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().create_timer(21.0, true).timeout
	var release := InputEventKey.new()
	release.physical_keycode = KEY_W
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().create_timer(0.5, true).timeout

	var end := player.global_position
	var distance := Vector2(end.x - npc.global_position.x, end.z - npc.global_position.z).length()
	print("end=", end, " distance=", distance, " in_range=", scene._in_range,
		" ground=", scene._world.get_height(end.x, end.z))
	print("ROUTE ", "PASS" if distance < 4.0 else "FAIL")
	get_tree().quit(0 if distance < 4.0 else 1)
