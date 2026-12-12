extends Node
## 3D 交互冒烟测试：
##   - 距离外按 E 不会开始对话
##   - 进入 NPC 的 InteractArea 后提示出现
##   - 范围内按 E 开始对话，并暂停场景树、锁住玩家移动
##   - 结束对话后恢复移动、提示和暂停状态
##
## 运行：godot --headless --path . res://tests/interaction_3d_test.tscn

var _failures: Array[String] = []
var _scene: Node3D



func _ready() -> void:
	var packed: PackedScene = load("res://demo3d/main_3d.tscn")
	_scene = packed.instantiate()
	add_child(_scene)

	await get_tree().process_frame
	await get_tree().create_timer(0.4, true).timeout

	var player: Player3D = _scene._player
	var npc: Npc3D = _scene._npc

	_check(not _scene._in_range, "出生点应在交互范围外")
	_check(not _scene._prompt.visible, "范围外不应显示交谈提示")
	_check(
		absf(player.global_position.y - _scene._world.get_height(
			player.global_position.x, player.global_position.z
		)) < 0.8,
		"玩家应站在地形高度图上"
	)

	# WASD 移动
	var start_z := player.global_position.z
	await _hold_key(KEY_W, 0.25)
	_check(player.global_position.z < start_z - 0.1, "按 W 应让玩家向前移动")
	_check(player._anim != null, "玩家模型应包含 AnimationPlayer")
	_check(player._current_anim == "walk", "移动时应播放 walk 动画")

	await get_tree().create_timer(0.5, true).timeout
	_check(player._current_anim == "idle", "停下后应切回 idle 动画")

	# 简单平台跳跃
	var ground_y := player.global_position.y
	await _hold_key(KEY_SPACE, 0.12)
	await get_tree().create_timer(0.20, true).timeout
	_check(player.global_position.y > ground_y + 0.05, "按空格应跳起")
	await get_tree().create_timer(1.0, true).timeout

	# 距离外按 E：不应开始对话
	await _press_e()
	_check(not DialogueManager.is_busy(), "距离外按 E 不应开始对话")

	# 走到 NPC 面前（测试里直接传送，避免依赖物理移动速度）
	var near := npc.global_position + Vector3(-2.0, 0, 1.8)
	player.global_position = Vector3(
		near.x,
		_scene._world.get_spawn_height(near.x, near.z),
		near.z
	)
	await get_tree().create_timer(0.5, true).timeout

	_check(_scene._in_range, "靠近后应进入交互范围")
	_check(_scene._prompt.visible, "靠近后应显示交谈提示")
	_check(player.can_move, "对话前玩家应可移动")
	_check(not get_tree().paused, "对话前场景树不应暂停")

	# 范围内按 E：开始对话
	await _press_e()
	await get_tree().create_timer(0.2, true).timeout

	_check(DialogueManager.is_active, "范围内按 E 应开始对话")
	_check(get_tree().paused, "对话期间应暂停场景树")
	_check(not player.can_move, "对话期间应锁住玩家移动")
	_check(not _scene._prompt.visible, "对话期间应隐藏交谈提示")

	# 结束对话
	await DialogueManager.stop_dialogue()
	await get_tree().create_timer(0.3, true).timeout

	_check(not get_tree().paused, "对话结束应恢复场景树")
	_check(player.can_move, "对话结束应恢复玩家移动")
	_check(not DialogueManager.is_busy(), "对话结束不应处于 busy")
	_check(_scene._prompt.visible, "对话结束且仍在范围内时应重新显示提示")

	if _failures.is_empty():
		print("3D INTERACTION TEST PASSED")
		get_tree().quit(0)
	else:
		for failure in _failures:
			printerr("FAIL: ", failure)
		get_tree().quit(1)


func _press_e() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().create_timer(0.1, true).timeout

	var release := InputEventKey.new()
	release.physical_keycode = KEY_E
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().process_frame


func _hold_key(keycode: int, seconds: float) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().create_timer(seconds, true).timeout

	var release := InputEventKey.new()
	release.physical_keycode = keycode
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().create_timer(0.05, true).timeout


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
		printerr("FAIL: ", message)
